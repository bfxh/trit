// 分块融合 attention 前向快路径（seq <= 128 且 d <= 64）。
//
// 布局与 attn_fused.wgsl 完全一致（q/k/v/o 带 stride；p 紧凑 [bh][seq][seq]）。
// 单个入口 `tiled_attn_forward`：一个 workgroup 负责一个 head 的 8 个查询行，
// 256 线程 = 8 行 × 32 条通道，依次完成
//   1) 载入 Q tile 与 32 行 K tile，算 8×32 分数写入 ssh（因果上三角整块跳过）；
//   2) 共享内存内行 softmax，归一化后的 P 写回全局并留在 ssh；
//   3) 按 32 行 K tile 载入 V tile，用 ssh 里的 P 直接累加 O 的两列（qsh 复用为归约槽）。
// 共享内存峰值 14KB，低于 16KB 默认 workgroup storage 上限。

struct TiledParams {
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

@group(0) @binding(0) var<uniform> fp: TiledParams;
@group(0) @binding(1) var<storage, read> tq: array<f32>;
@group(0) @binding(2) var<storage, read> tk: array<f32>;
@group(0) @binding(3) var<storage, read> tv: array<f32>;
@group(0) @binding(4) var<storage, read_write> tp: array<f32>;
@group(0) @binding(5) var<storage, read_write> to: array<f32>;

const BR: u32 = 8u;
const BC: u32 = 32u;
const KSTRIDE: u32 = 65u;
const MAX_QSEQ: u32 = 128u;
const MAX_QD: u32 = 64u;

var<workgroup> qsh: array<f32, 512>; // 8 × 64（后半复用为行归约槽 8 × 32）
var<workgroup> ksh: array<f32, 2080>; // 32 × 65（K tile 行填充 1，避开共享内存 bank 冲突）
var<workgroup> ssh: array<f32, 1024>; // 8 × 128（分数 → exp → 归一化 P）

fn qidx(bh: u32, i: u32, j: u32) -> u32 {
    return bh * fp.bh_stride + i * fp.row_stride + j;
}

fn pidx(bh: u32, i: u32, j: u32) -> u32 {
    return bh * fp.seq * fp.seq + i * fp.seq + j;
}

@compute @workgroup_size(256)
fn tiled_attn_forward(
    @builtin(local_invocation_index) lid: u32,
    @builtin(workgroup_id) wid: vec3<u32>,
) {
    let bh = wid.y;
    let row0 = wid.x * BR;
    let seq = fp.seq;
    let d = fp.d;
    let r = lid / 32u;
    let lane = lid % 32u;
    let row = row0 + r;

    // Q tile：8 行 × 64 列，每线程 2 个元素。
    for (var t = 0u; t < 2u; t = t + 1u) {
        let idx = lid * 2u + t;
        let qr = idx / MAX_QD;
        let qc = idx % MAX_QD;
        var val = 0.0;
        if (row0 + qr < seq && qc < d) {
            val = tq[qidx(bh, row0 + qr, qc)];
        }
        qsh[idx] = val;
    }

    let ntiles = (seq + BC - 1u) / BC;
    var nrun = ntiles;
    if (fp.causal == 1u) {
        let max_i = min(row0 + BR - 1u, seq - 1u);
        nrun = min(ntiles, max_i / BC + 1u);
    }
    for (var kt = 0u; kt < nrun; kt = kt + 1u) {
        // K tile：32 行 × 64 列，线程 (r, lane) 各搬 4 行 × 2 列（全局合并读、共享内存无冲突写）。
        for (var t = 0u; t < 4u; t = t + 1u) {
            let kr = r + t * 8u;
            let j = kt * BC + kr;
            var v0 = 0.0;
            var v1 = 0.0;
            if (j < seq) {
                if (lane < d) {
                    v0 = tk[qidx(bh, j, lane)];
                }
                if (lane + 32u < d) {
                    v1 = tk[qidx(bh, j, lane + 32u)];
                }
            }
            ksh[kr * KSTRIDE + lane] = v0;
            ksh[kr * KSTRIDE + lane + 32u] = v1;
        }
        workgroupBarrier();
        let j = kt * BC + lane;
        if (row < seq && j < seq) {
            var acc = 0.0;
            let qbase = r * MAX_QD;
            let kbase = lane * KSTRIDE;
            for (var dt = 0u; dt < d; dt = dt + 1u) {
                acc = acc + qsh[qbase + dt] * ksh[kbase + dt];
            }
            var s = acc * fp.scale;
            if (fp.causal == 1u && j > row) {
                s = -1e30;
            }
            ssh[r * MAX_QSEQ + j] = s;
        }
        workgroupBarrier();
    }
    workgroupBarrier();

    // 因果跳过的高位 key 列全部超出本块最大行，softmax 不参与，P 明确写 0。
    let jend = min(seq, nrun * BC);
    var lmax = -1e30;
    if (row < seq) {
        for (var j = lane; j < jend; j = j + BC) {
            lmax = max(lmax, ssh[r * MAX_QSEQ + j]);
        }
    }
    qsh[r * BC + lane] = lmax;
    workgroupBarrier();
    for (var stride = 16u; stride >= 1u; stride = stride >> 1u) {
        if (lane < stride) {
            qsh[r * BC + lane] = max(qsh[r * BC + lane], qsh[r * BC + lane + stride]);
        }
        workgroupBarrier();
    }
    let mx = qsh[r * BC];
    workgroupBarrier();

    var lsum = 0.0;
    if (row < seq) {
        for (var j = lane; j < jend; j = j + BC) {
            let e = exp(ssh[r * MAX_QSEQ + j] - mx);
            ssh[r * MAX_QSEQ + j] = e;
            lsum = lsum + e;
        }
    }
    qsh[r * BC + lane] = lsum;
    workgroupBarrier();
    for (var stride = 16u; stride >= 1u; stride = stride >> 1u) {
        if (lane < stride) {
            qsh[r * BC + lane] = qsh[r * BC + lane] + qsh[r * BC + lane + stride];
        }
        workgroupBarrier();
    }
    let inv = 1.0 / qsh[r * BC];
    if (row < seq) {
        for (var j = lane; j < jend; j = j + BC) {
            let pv = ssh[r * MAX_QSEQ + j] * inv;
            ssh[r * MAX_QSEQ + j] = pv;
            tp[pidx(bh, row, j)] = pv;
        }
        for (var j = jend + lane; j < seq; j = j + BC) {
            ssh[r * MAX_QSEQ + j] = 0.0;
            tp[pidx(bh, row, j)] = 0.0;
        }
    }
    workgroupBarrier();

    // O = P·V：V 按 32 行 tile 载入 ksh，线程 (r, lane) 负责两列。
    let c0 = lane;
    let c1 = lane + 32u;
    var acc0 = 0.0;
    var acc1 = 0.0;
    for (var kt = 0u; kt < ntiles; kt = kt + 1u) {
        for (var t = 0u; t < 4u; t = t + 1u) {
            let vr = r + t * 8u;
            let j = kt * BC + vr;
            var v0 = 0.0;
            var v1 = 0.0;
            if (j < seq) {
                if (lane < d) {
                    v0 = tv[qidx(bh, j, lane)];
                }
                if (lane + 32u < d) {
                    v1 = tv[qidx(bh, j, lane + 32u)];
                }
            }
            ksh[vr * MAX_QD + lane] = v0;
            ksh[vr * MAX_QD + lane + 32u] = v1;
        }
        workgroupBarrier();
        let j0 = kt * BC;
        let tmax = min(BC, seq - j0);
        for (var t = 0u; t < tmax; t = t + 1u) {
            let pv = ssh[r * MAX_QSEQ + j0 + t];
            if (c0 < d) {
                acc0 = acc0 + pv * ksh[t * MAX_QD + c0];
            }
            if (c1 < d) {
                acc1 = acc1 + pv * ksh[t * MAX_QD + c1];
            }
        }
        workgroupBarrier();
    }

    if (row < seq) {
        if (c0 < d) {
            to[qidx(bh, row, c0)] = acc0;
        }
        if (c1 < d) {
            to[qidx(bh, row, c1)] = acc1;
        }
    }
}