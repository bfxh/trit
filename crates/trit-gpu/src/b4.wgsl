// Belnap FOUR 双轨位切片内核：32 个四值元素打进一对 u32（truth rail / false rail）。
// 二进制 {F,T} 与三值 {F,T,N} 都是同一个双轨空间的子集，四值只是放开 (1,1)=B。

struct Params {
    words: u32,
    op: u32,
    op_mode: u32,
    _pad: u32,
}

@group(0) @binding(0) var<storage, read> a_t: array<u32>;
@group(0) @binding(1) var<storage, read> a_f: array<u32>;
@group(0) @binding(2) var<storage, read> b_t: array<u32>;
@group(0) @binding(3) var<storage, read> b_f: array<u32>;
@group(0) @binding(4) var<storage, read_write> out_t: array<u32>;
@group(0) @binding(5) var<storage, read_write> out_f: array<u32>;
@group(0) @binding(6) var<uniform> p: Params;

// mode 0 = Belnap4 原样；mode 1 = Kleene3 把冲突 B 归为未知 N；
// mode 2 = Classical2 只保留确定真 T，其余归 F。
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
fn b4_ops(@builtin(global_invocation_id) gid: vec3<u32>) {
    if (gid.x >= p.words) {
        return;
    }
    let na = normalize_mode(a_t[gid.x], a_f[gid.x], p.op_mode);
    let nb = normalize_mode(b_t[gid.x], b_f[gid.x], p.op_mode);
    var out_t_val = 0u;
    var out_f_val = 0u;
    if (p.op == 0u) {
        // NOT：交换两轨
        out_t_val = na.y;
        out_f_val = na.x;
    } else if (p.op == 1u) {
        // AND：t=t1&t2, f=f1|f2
        out_t_val = na.x & nb.x;
        out_f_val = na.y | nb.y;
    } else if (p.op == 2u) {
        // OR：t=t1|t2, f=f1&f2
        out_t_val = na.x | nb.x;
        out_f_val = na.y & nb.y;
    } else if (p.op == 3u) {
        // IMPLIES = NOT a OR b
        out_t_val = na.y | nb.x;
        out_f_val = na.x & nb.y;
    } else if (p.op == 4u) {
        // EQUIV = (a => b) AND (b => a)：注意 B/N 下不能简化成 (a.t&b.t)|(a.f&b.f)
        out_t_val = (na.y | nb.x) & (nb.y | na.x);
        out_f_val = (na.x & nb.y) | (nb.x & na.y);
    } else if (p.op == 5u) {
        // XOR = NOT EQUIV：交换 EQUIV 的两轨
        out_t_val = (na.x & nb.y) | (nb.x & na.y);
        out_f_val = (na.y | nb.x) & (nb.y | na.x);
    } else if (p.op == 6u) {
        // CONSENSUS（知识序 meet）：两轨各自 AND
        out_t_val = na.x & nb.x;
        out_f_val = na.y & nb.y;
    } else if (p.op == 7u) {
        // GULLIBILITY（知识序 join）：两轨各自 OR
        out_t_val = na.x | nb.x;
        out_f_val = na.y | nb.y;
    } else if (p.op == 8u) {
        // CONFLATION：¬f, ¬t
        out_t_val = ~na.y;
        out_f_val = ~na.x;
    }
    out_t[gid.x] = out_t_val;
    out_f[gid.x] = out_f_val;
}

struct CountParams {
    words: u32,
    last_mask: u32,
}

@group(0) @binding(0) var<storage, read> c_t: array<u32>;
@group(0) @binding(1) var<storage, read> c_f: array<u32>;
@group(0) @binding(2) var<storage, read_write> counts: array<atomic<u32>, 4>;
@group(0) @binding(3) var<uniform> cp: CountParams;

@compute @workgroup_size(64, 1, 1)
fn b4_counts(@builtin(global_invocation_id) gid: vec3<u32>) {
    if (gid.x >= cp.words) {
        return;
    }
    let is_last = gid.x + 1u == cp.words;
    let mask = select(0xffffffffu, cp.last_mask, is_last);
    let vt = c_t[gid.x] & mask;
    let vf = c_f[gid.x] & mask;
    let not_t = (~c_t[gid.x]) & mask;
    let not_f = (~c_f[gid.x]) & mask;
    let n_bits = countOneBits(not_t & not_f);
    let f_bits = countOneBits(not_t & vf);
    let t_bits = countOneBits(vt & not_f);
    let b_bits = countOneBits(vt & vf);
    atomicAdd(&counts[0], n_bits);
    atomicAdd(&counts[1], f_bits);
    atomicAdd(&counts[2], t_bits);
    atomicAdd(&counts[3], b_bits);
}