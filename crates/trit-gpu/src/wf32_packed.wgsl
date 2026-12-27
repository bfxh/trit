// WF32 打包三值内核：
// 1) `packed8`：权重按 2-bit 码打包（每 u32 装 16 个 trit，code: 0=0, 1=+1, 2=-1），
//    每线程算 8 列，激活用行主序 [k][n] 以便 vec4 连续装载；整字全 0 时 `continue` 跳过。
// 2) `sparse_list`：主机（或量化器）压缩出的每行非零索引表（idx = k<<1 | sign），
//    只遍历非零项；激活是与 WF32 一致的列主序 [n][kpad]。
// 两内核与 `matmul_wf32` 的双导轨内核逐元素等价（f32 累加顺序不同，容差 1e-4）。

struct PackedParams {
    m: u32,
    n: u32,
    k: u32,
    words: u32,
    words16: u32,
    pad0: u32,
    pad1: u32,
    pad2: u32,
};

@group(0) @binding(0) var<storage, read> a_packed: array<u32>;
@group(0) @binding(1) var<storage, read> b_act: array<f32>;
@group(0) @binding(2) var<storage, read_write> out: array<f32>;
@group(0) @binding(3) var<uniform> p: PackedParams;
@group(0) @binding(4) var<storage, read> idx: array<u32>;
@group(0) @binding(5) var<storage, read> row_ptr: array<u32>;

@compute @workgroup_size(64)
fn packed8(@builtin(global_invocation_id) gid: vec3<u32>) {
    let tid = gid.x;
    let cols8 = (p.n + 7u) / 8u;
    if (tid >= p.m * cols8) {
        return;
    }
    let row = tid / cols8;
    let col0 = (tid % cols8) * 8u;
    var acc: array<f32, 8>;
    let full8 = col0 + 8u <= p.n;
    for (var w = 0u; w < p.words16; w = w + 1u) {
        let code_word = a_packed[row * p.words16 + w];
        if (code_word == 0u) {
            continue;
        }
        let base_k = w * 16u;
        for (var t = 0u; t < 16u; t = t + 1u) {
            let code = (code_word >> (2u * t)) & 3u;
            if (code == 0u || code == 3u) {
                continue;
            }
            let kk = base_k + t;
            if (kk >= p.k) {
                break;
            }
            let v = select(-1.0, 1.0, code == 1u);
            if (full8) {
                let off = kk * p.n + col0;
                let b0 = vec4<f32>(b_act[off], b_act[off + 1u], b_act[off + 2u], b_act[off + 3u]);
                let b1 = vec4<f32>(b_act[off + 4u], b_act[off + 5u], b_act[off + 6u], b_act[off + 7u]);
                acc[0] = acc[0] + v * b0.x;
                acc[1] = acc[1] + v * b0.y;
                acc[2] = acc[2] + v * b0.z;
                acc[3] = acc[3] + v * b0.w;
                acc[4] = acc[4] + v * b1.x;
                acc[5] = acc[5] + v * b1.y;
                acc[6] = acc[6] + v * b1.z;
                acc[7] = acc[7] + v * b1.w;
            } else {
                for (var c = 0u; c < 8u; c = c + 1u) {
                    let col = col0 + c;
                    if (col < p.n) {
                        acc[c] = acc[c] + v * b_act[kk * p.n + col];
                    }
                }
            }
        }
    }
    for (var c = 0u; c < 8u; c = c + 1u) {
        let col = col0 + c;
        if (col < p.n) {
            out[row * p.n + col] = acc[c];
        }
    }
}

@compute @workgroup_size(64)
fn sparse_list(@builtin(global_invocation_id) gid: vec3<u32>) {
    let tid = gid.x;
    if (tid >= p.m * p.n) {
        return;
    }
    let row = tid / p.n;
    let col = tid % p.n;
    let start = row_ptr[row];
    let end = row_ptr[row + 1u];
    let kpad = p.words * 32u;
    let base = col * kpad;
    var acc = 0.0;
    for (var i = start; i < end; i = i + 1u) {
        let e = idx[i];
        let kk = e >> 1u;
        let s = select(-1.0, 1.0, (e & 1u) == 1u);
        acc = acc + s * b_act[base + kk];
    }
    out[row * p.n + col] = acc;
}