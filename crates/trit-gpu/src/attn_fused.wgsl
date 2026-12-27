// Attention 融合内核（单头、无 mask、f32；布局与 attn_core.wgsl 相同）：
//   q/k/v/o : [bh][seq][d]，p/s : [bh][seq][seq]
//
//   score_softmax : 一个 workgroup(64 线程) 负责一行 (bh, i)：Q·K^T → causal mask →
//                   workgroup 归约 max → exp + 归约 sum → 直接写归一化后的 P。
//                   替代 scores + softmax 两个派发，且不写中间 S。
//   out_from_p    : 融合版的 O = P·V（每 workgroup 一行，线程分摊 d 列）。
//   softmax_out   : 读原始 S（[bh][seq][seq]），在 workgroup 内重算 softmax 并乘 V 得 O；
//                   替代 softmax + out 两个派发（S 由外部 scores 产出或 set_scores 灌入）。
//
// 限制：seq <= 1024（workgroup 共享内存 `row` 定长）。超过时由 Host 侧拒绝构造。

const MAX_SEQ: u32 = 1024u;

struct FusedParams {
    bh: u32,
    seq: u32,
    d: u32,
    causal: u32,
    row_stride: u32,
    bh_stride: u32,
    pad0: u32,
    pad1: u32,
    scale: f32,
    pad2: f32,
    pad3: f32,
    pad4: f32,
};

@group(0) @binding(0) var<uniform> fp: FusedParams;
@group(0) @binding(1) var<storage, read> fq: array<f32>;
@group(0) @binding(2) var<storage, read> fk: array<f32>;
@group(0) @binding(3) var<storage, read> fv: array<f32>;
@group(0) @binding(4) var<storage, read_write> f_p: array<f32>;
@group(0) @binding(5) var<storage, read_write> f_o: array<f32>;
@group(0) @binding(6) var<storage, read_write> f_s: array<f32>;

var<workgroup> row: array<f32, 1024>;
var<workgroup> red: array<f32, 64>;

fn fidx(bh: u32, i: u32, j: u32) -> u32 {
    return bh * fp.bh_stride + i * fp.row_stride + j;
}

fn fidx2(bh: u32, i: u32, j: u32) -> u32 {
    return bh * fp.seq * fp.seq + i * fp.seq + j;
}

@compute @workgroup_size(64)
fn score_softmax(
    @builtin(local_invocation_index) lid: u32,
    @builtin(workgroup_id) wid: vec3<u32>,
) {
    let row_id = wid.x;
    if (row_id >= fp.bh * fp.seq) {
        return;
    }
    let i = row_id % fp.seq;
    let bh = row_id / fp.seq;
    let seq = fp.seq;
    let d = fp.d;
    var local_max: f32 = -1e30;
    for (var j = lid; j < seq; j = j + 64u) {
        var acc: f32 = 0.0;
        for (var dt: u32 = 0u; dt < d; dt = dt + 1u) {
            acc = acc + fq[fidx(bh, i, dt)] * fk[fidx(bh, j, dt)];
        }
        var v = acc * fp.scale;
        if (fp.causal == 1u && j > i) {
            v = -1e30;
        }
        row[j] = v;
        local_max = max(local_max, v);
    }
    red[lid] = local_max;
    workgroupBarrier();
    var stride = 32u;
    for (var s = 0u; s < 6u; s = s + 1u) {
        if (lid < stride) {
            red[lid] = max(red[lid], red[lid + stride]);
        }
        workgroupBarrier();
        stride = stride >> 1u;
    }
    let mx = red[0];
    var local_sum: f32 = 0.0;
    for (var j = lid; j < seq; j = j + 64u) {
        let e = exp(row[j] - mx);
        row[j] = e;
        local_sum = local_sum + e;
    }
    red[lid] = local_sum;
    workgroupBarrier();
    stride = 32u;
    for (var s = 0u; s < 6u; s = s + 1u) {
        if (lid < stride) {
            red[lid] = red[lid] + red[lid + stride];
        }
        workgroupBarrier();
        stride = stride >> 1u;
    }
    let inv = 1.0 / red[0];
    for (var j = lid; j < seq; j = j + 64u) {
        f_p[fidx2(bh, i, j)] = row[j] * inv;
    }
}

@compute @workgroup_size(64)
fn out_from_p(
    @builtin(local_invocation_index) lid: u32,
    @builtin(workgroup_id) wid: vec3<u32>,
) {
    let row_id = wid.x;
    if (row_id >= fp.bh * fp.seq) {
        return;
    }
    let i = row_id % fp.seq;
    let bh = row_id / fp.seq;
    for (var c = lid; c < fp.d; c = c + 64u) {
        var acc: f32 = 0.0;
        for (var j = 0u; j < fp.seq; j = j + 1u) {
            acc = acc + f_p[fidx2(bh, i, j)] * fv[fidx(bh, j, c)];
        }
        f_o[fidx(bh, i, c)] = acc;
    }
}

@compute @workgroup_size(64)
fn softmax_out(
    @builtin(local_invocation_index) lid: u32,
    @builtin(workgroup_id) wid: vec3<u32>,
) {
    let row_id = wid.x;
    if (row_id >= fp.bh * fp.seq) {
        return;
    }
    let i = row_id % fp.seq;
    let bh = row_id / fp.seq;
    let seq = fp.seq;
    var local_max: f32 = -1e30;
    for (var j = lid; j < seq; j = j + 64u) {
        local_max = max(local_max, f_s[fidx2(bh, i, j)]);
    }
    red[lid] = local_max;
    workgroupBarrier();
    var stride = 32u;
    for (var s = 0u; s < 6u; s = s + 1u) {
        if (lid < stride) {
            red[lid] = max(red[lid], red[lid + stride]);
        }
        workgroupBarrier();
        stride = stride >> 1u;
    }
    let mx = red[0];
    var local_sum: f32 = 0.0;
    for (var j = lid; j < seq; j = j + 64u) {
        let e = exp(f_s[fidx2(bh, i, j)] - mx);
        row[j] = e;
        local_sum = local_sum + e;
    }
    red[lid] = local_sum;
    workgroupBarrier();
    stride = 32u;
    for (var s = 0u; s < 6u; s = s + 1u) {
        if (lid < stride) {
            red[lid] = red[lid] + red[lid + stride];
        }
        workgroupBarrier();
        stride = stride >> 1u;
    }
    let inv = 1.0 / red[0];
    for (var c = lid; c < fp.d; c = c + 64u) {
        var acc: f32 = 0.0;
        for (var j = 0u; j < seq; j = j + 1u) {
            acc = acc + row[j] * fv[fidx(bh, j, c)];
        }
        f_o[fidx(bh, i, c)] = acc * inv;
    }
}