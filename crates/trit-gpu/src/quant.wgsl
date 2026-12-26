//! 设备端三值化：`q = clamp(round(w/s), -1, 1)`，按位平面输出。
//!
//! 一个线程负责 **一个字（32 个 trit）**：读 32 个 fp32、逐位判符、拼成 pos/neg 两个 u32。
//! 这样位平面天然是「行主序 × words」，与 `Wf32Plan` 的布局一致，不需要额外重排。
//!
//! 判定必须与 CPU 侧 `pack_ternary` 严格一致：`round(w/s)` 落 `>=0.5` 记 +1、
//! `<=-0.5` 记 −1、其余 0。WGSL 的 `round()` 是 round-half-to-even，与 Rust 的
//! round-half-away-from-zero 在恰好 .5 时不同——所以这里不用 `round`，显式写判定。

struct Params {
    rows: u32,
    cols: u32,
    words: u32,
    pad: u32,
};

@group(0) @binding(0) var<storage, read> w: array<f32>;
@group(0) @binding(1) var<storage, read> s: array<f32>;
@group(0) @binding(2) var<storage, read_write> pos: array<u32>;
@group(0) @binding(3) var<storage, read_write> neg: array<u32>;
@group(0) @binding(4) var<uniform> p: Params;

// round-half-away-from-zero 的显式版本：Rust f32::round 的语义。
fn round_half_away(x: f32) -> f32 {
    if (x >= 0.0) {
        return floor(x + 0.5);
    }
    return ceil(x - 0.5);
}

// 原序：一行一个线程组，线程 (row, word)。
@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
    let index = gid.x;
    if (index >= p.rows * p.words) {
        return;
    }
    let row = index / p.words;
    let word = index % p.words;
    let inv = 1.0 / max(s[row], 1e-8);

    var bp: u32 = 0u;
    var bn: u32 = 0u;
    let base = row * p.cols + word * 32u;
    for (var j = 0u; j < 32u; j = j + 1u) {
        let col = word * 32u + j;
        if (col < p.cols) {
            let t = round_half_away(w[base + j] * inv);
            if (t >= 0.5) {
                bp = bp | (1u << j);
            } else if (t <= -0.5) {
                bn = bn | (1u << j);
            }
        }
    }
    pos[row * p.words + word] = bp;
    neg[row * p.words + word] = bn;
}

// 转置：输出 [cols][words(over rows)]，线程 (col, word)。
@compute @workgroup_size(64)
fn main_t(@builtin(global_invocation_id) gid: vec3<u32>) {
    let index = gid.x;
    if (index >= p.cols * p.words) {
        return;
    }
    let col = index / p.words;
    let word = index % p.words;

    var bp: u32 = 0u;
    var bn: u32 = 0u;
    for (var j = 0u; j < 32u; j = j + 1u) {
        let row = word * 32u + j;
        if (row < p.rows) {
            let t = round_half_away(w[row * p.cols + col] * (1.0 / max(s[row], 1e-8)));
            if (t >= 0.5) {
                bp = bp | (1u << j);
            } else if (t <= -0.5) {
                bn = bn | (1u << j);
            }
        }
    }
    pos[col * p.words + word] = bp;
    neg[col * p.words + word] = bn;
}

// ---------- 一次读取、同时产出原序与转置两组位平面 ----------
//
// 存在的理由：dA 要的是 `W2ᵀ`，前向要的是 `W2`。原先是两个内核各读一遍权重——
// 在 40 K 参数上是白传 32 KB，在 7B 上就是同一个 1.75 GB 位平面搬两趟。
// 这里把两组输出并进一次派发：线程前半段做原序、后半段做转置，两边写的是**不同**
// 的缓冲，所以没有写冲突。

struct DualParams {
    rows: u32,
    cols: u32,
    wn: u32,
    wt: u32,
};

@group(0) @binding(0) var<storage, read> dw: array<f32>;
@group(0) @binding(1) var<storage, read> ds: array<f32>;
@group(0) @binding(2) var<storage, read_write> dpos: array<u32>;
@group(0) @binding(3) var<storage, read_write> dneg: array<u32>;
@group(0) @binding(4) var<storage, read_write> tpos: array<u32>;
@group(0) @binding(5) var<storage, read_write> tneg: array<u32>;
@group(0) @binding(6) var<uniform> dp: DualParams;

@compute @workgroup_size(64)
fn main_dual(@builtin(global_invocation_id) gid: vec3<u32>) {
    let idx = gid.x;
    let n_norm = dp.rows * dp.wn;
    if (idx < n_norm) {
        let row = idx / dp.wn;
        let word = idx % dp.wn;
        let inv = 1.0 / max(ds[row], 1e-8);
        var bp: u32 = 0u;
        var bn: u32 = 0u;
        let base = row * dp.cols + word * 32u;
        for (var j = 0u; j < 32u; j = j + 1u) {
            let col = word * 32u + j;
            if (col < dp.cols) {
                let t = round_half_away(dw[base + j] * inv);
                if (t >= 0.5) {
                    bp = bp | (1u << j);
                } else if (t <= -0.5) {
                    bn = bn | (1u << j);
                }
            }
        }
        dpos[row * dp.wn + word] = bp;
        dneg[row * dp.wn + word] = bn;
    } else {
        let idx2 = idx - n_norm;
        if (idx2 >= dp.cols * dp.wt) {
            return;
        }
        let col = idx2 / dp.wt;
        let word = idx2 % dp.wt;
        var bp: u32 = 0u;
        var bn: u32 = 0u;
        for (var j = 0u; j < 32u; j = j + 1u) {
            let row = word * 32u + j;
            if (row < dp.rows) {
                let t = round_half_away(dw[row * dp.cols + col] * (1.0 / max(ds[row], 1e-8)));
                if (t >= 0.5) {
                    bp = bp | (1u << j);
                } else if (t <= -0.5) {
                    bn = bn | (1u << j);
                }
            }
        }
        tpos[col * dp.wt + word] = bp;
        tneg[col * dp.wt + word] = bn;
    }
}