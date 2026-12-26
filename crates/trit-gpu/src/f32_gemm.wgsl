//! 训练侧 dW 用 f32×f32 GEMM：`C[m][n] = Σ_k A[m][k]·B[k][n]`。
//! 三个入口：`main` 一线程一输出（参考实现）、`main_tiled` 16×16 分块、
//! `main_tile64` 64×64 分块 / 每线程 4×4。

struct Params {
    m: u32,
    n: u32,
    k: u32,
    pad: u32,
}

@group(0) @binding(0) var<storage, read> a: array<f32>;
@group(0) @binding(1) var<storage, read> b: array<f32>;
@group(0) @binding(2) var<storage, read_write> out: array<f32>;
@group(0) @binding(3) var<uniform> params: Params;

var<workgroup> tsa: array<f32, 256>;
var<workgroup> tsb: array<f32, 256>;

/// 参考实现：一线程一输出。A/B 行主序，B 不转置。
@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
    let index = gid.x;
    if (index >= params.m * params.n) {
        return;
    }
    let row = index / params.n;
    let col = index % params.n;
    var acc = 0.0;
    for (var kk = 0u; kk < params.k; kk = kk + 1u) {
        acc = acc + a[row * params.k + kk] * b[kk * params.n + col];
    }
    out[index] = acc;
}

/// 16×16 分块：一个 workgroup 算一片 16×16 输出，A/B 各暂存 16×16 到共享内存。
/// k 维按 16 步进，步内复用共享内存，全局读次数降到原来的 1/16。
@compute @workgroup_size(16, 16)
fn main_tiled(
    @builtin(workgroup_id) wid: vec3<u32>,
    @builtin(local_invocation_id) lid: vec3<u32>,
) {
    let row = wid.y * 16u + lid.y;
    let col = wid.x * 16u + lid.x;
    let tile = lid.y * 16u + lid.x;
    var acc = 0.0;
    let nk = (params.k + 15u) / 16u;
    for (var kt = 0u; kt < nk; kt = kt + 1u) {
        let ka = kt * 16u + lid.x;
        let kb = kt * 16u + lid.y;
        var va = 0.0;
        if (row < params.m && ka < params.k) {
            va = a[row * params.k + ka];
        }
        var vb = 0.0;
        if (kb < params.k && col < params.n) {
            vb = b[kb * params.n + col];
        }
        tsa[tile] = va;
        tsb[tile] = vb;
        workgroupBarrier();
        for (var t = 0u; t < 16u; t = t + 1u) {
            acc = acc + tsa[lid.y * 16u + t] * tsb[t * 16u + lid.x];
        }
        workgroupBarrier();
    }
    if (row < params.m && col < params.n) {
        out[row * params.n + col] = acc;
    }
}

// ---- 64×64 分块，每线程 4×4 个输出 ----
//
// 旧 16×16 版每个线程只算一个输出：每 16 次乘加就要过两次 barrier，
// 每次乘加要从共享内存搬两个操作数（2 次共享读 / 1 次 FMA）。
// 现在一个 workgroup 出 64×64，线程算 4×4：每个共享操作数摊到 4 次乘加上，
// barrier 数量按 k 步进不变但每次乘加对应的同步开销降到 1/16。

// 补边是必须的：b 片原本按 64 步长存，64 是 32 的倍数，16 个 t 全落在同一 bank，
// 每次读都是 16 路冲突（q/k/v/o 只有 713 GFLOP/s 而 w1 能到 1590 就是它）。
// b 步长取 65、a 步长取 17，两者对 32 取模都不重复。
var<workgroup> a64: array<f32, 1088>; // 64 行 × 17（补 1）
var<workgroup> b64: array<f32, 1040>; // 16 行 × 65（补 1）

@compute @workgroup_size(16, 16)
fn main_tile64(
    @builtin(workgroup_id) wid: vec3<u32>,
    @builtin(local_invocation_id) lid: vec3<u32>,
) {
    let tx = lid.x;
    let ty = lid.y;
    let tid = ty * 16u + tx;
    let row0 = wid.y * 64u;
    let col0 = wid.x * 64u;

    var acc0 = vec4<f32>(0.0, 0.0, 0.0, 0.0);
    var acc1 = vec4<f32>(0.0, 0.0, 0.0, 0.0);
    var acc2 = vec4<f32>(0.0, 0.0, 0.0, 0.0);
    var acc3 = vec4<f32>(0.0, 0.0, 0.0, 0.0);

    let nk = (params.k + 15u) / 16u;
    for (var kt = 0u; kt < nk; kt = kt + 1u) {
        let k0 = kt * 16u;

        // A 片：64×16，256 个线程各搬 4 个。
        for (var idx = tid; idx < 1024u; idx = idx + 256u) {
            let r = idx / 16u;
            let c = idx % 16u;
            let gr = row0 + r;
            let gk = k0 + c;
            var v = 0.0;
            if (gr < params.m && gk < params.k) {
                v = a[gr * params.k + gk];
            }
            a64[r * 17u + c] = v;
        }
        // B 片：16×64。
        for (var idx = tid; idx < 1024u; idx = idx + 256u) {
            let r = idx / 64u;
            let c = idx % 64u;
            let gk = k0 + r;
            let gc = col0 + c;
            var v = 0.0;
            if (gk < params.k && gc < params.n) {
                v = b[gk * params.n + gc];
            }
            b64[r * 65u + c] = v;
        }
        workgroupBarrier();

        let bc = tx * 4u;
        for (var t = 0u; t < 16u; t = t + 1u) {
            let bv = vec4<f32>(
                b64[t * 65u + bc],
                b64[t * 65u + bc + 1u],
                b64[t * 65u + bc + 2u],
                b64[t * 65u + bc + 3u],
            );
            acc0 = acc0 + vec4<f32>(a64[(ty * 4u) * 17u + t]) * bv;
            acc1 = acc1 + vec4<f32>(a64[(ty * 4u + 1u) * 17u + t]) * bv;
            acc2 = acc2 + vec4<f32>(a64[(ty * 4u + 2u) * 17u + t]) * bv;
            acc3 = acc3 + vec4<f32>(a64[(ty * 4u + 3u) * 17u + t]) * bv;
        }
        workgroupBarrier();
    }

    let c0 = col0 + tx * 4u;
    let r0 = row0 + ty * 4u;
    if (c0 + 0u < params.n) {
        if (r0 + 0u < params.m) { out[(r0) * params.n + c0] = acc0.x; }
        if (r0 + 1u < params.m) { out[(r0 + 1u) * params.n + c0] = acc1.x; }
        if (r0 + 2u < params.m) { out[(r0 + 2u) * params.n + c0] = acc2.x; }
        if (r0 + 3u < params.m) { out[(r0 + 3u) * params.n + c0] = acc3.x; }
    }
    if (c0 + 1u < params.n) {
        if (r0 + 0u < params.m) { out[(r0) * params.n + c0 + 1u] = acc0.y; }
        if (r0 + 1u < params.m) { out[(r0 + 1u) * params.n + c0 + 1u] = acc1.y; }
        if (r0 + 2u < params.m) { out[(r0 + 2u) * params.n + c0 + 1u] = acc2.y; }
        if (r0 + 3u < params.m) { out[(r0 + 3u) * params.n + c0 + 1u] = acc3.y; }
    }
    if (c0 + 2u < params.n) {
        if (r0 + 0u < params.m) { out[(r0) * params.n + c0 + 2u] = acc0.z; }
        if (r0 + 1u < params.m) { out[(r0 + 1u) * params.n + c0 + 2u] = acc1.z; }
        if (r0 + 2u < params.m) { out[(r0 + 2u) * params.n + c0 + 2u] = acc2.z; }
        if (r0 + 3u < params.m) { out[(r0 + 3u) * params.n + c0 + 2u] = acc3.z; }
    }
    if (c0 + 3u < params.n) {
        if (r0 + 0u < params.m) { out[(r0) * params.n + c0 + 3u] = acc0.w; }
        if (r0 + 1u < params.m) { out[(r0 + 1u) * params.n + c0 + 3u] = acc1.w; }
        if (r0 + 2u < params.m) { out[(r0 + 2u) * params.n + c0 + 3u] = acc2.w; }
        if (r0 + 3u < params.m) { out[(r0 + 3u) * params.n + c0 + 3u] = acc3.w; }
    }
}