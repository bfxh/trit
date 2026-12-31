// Belnap FOUR 融合内核：一次 dispatch 从同一对输入轨同时得到 Equiv / Xor / Consensus。
// Xor = NOT Equiv，由 host 交换 Equiv 两轨解包，内核只写 4 条输出轨（减少一半带宽）。

struct Params {
    words: u32,
    op_mode: u32,
    _pad0: u32,
    _pad1: u32,
}

@group(0) @binding(0) var<storage, read> a_t: array<u32>;
@group(0) @binding(1) var<storage, read> a_f: array<u32>;
@group(0) @binding(2) var<storage, read> b_t: array<u32>;
@group(0) @binding(3) var<storage, read> b_f: array<u32>;
@group(0) @binding(4) var<storage, read_write> out: array<u32>;
@group(0) @binding(5) var<uniform> p: Params;

fn normalize_mode(vt: u32, vf: u32, op_mode: u32) -> vec2<u32> {
    if (op_mode == 1u) {
        let conflict = vt & vf;
        return vec2<u32>(vt & ~conflict, vf & ~conflict);
    }
    if (op_mode == 2u) {
        let keep = vt & ~vf;
        return vec2<u32>(keep, ~keep);
    }
    return vec2<u32>(vt, vf);
}

@compute @workgroup_size(64, 1, 1)
fn b4_fused(@builtin(global_invocation_id) gid: vec3<u32>) {
    if (gid.x >= p.words) {
        return;
    }
    let na = normalize_mode(a_t[gid.x], a_f[gid.x], p.op_mode);
    let nb = normalize_mode(b_t[gid.x], b_f[gid.x], p.op_mode);
    // EQUIV 与 b4.wgsl 同一公式，不在 B/N 下做 rails 化简。
    let eq_t = (na.y | nb.x) & (nb.y | na.x);
    let eq_f = (na.x & nb.y) | (nb.x & na.y);
    // CONSENSUS = 知识序 meet：两轨各自 AND。
    let co_t = na.x & nb.x;
    let co_f = na.y & nb.y;
    let i = gid.x;
    let w = p.words;
    out[i] = eq_t;
    out[w + i] = eq_f;
    out[2u * w + i] = co_t;
    out[3u * w + i] = co_f;
}