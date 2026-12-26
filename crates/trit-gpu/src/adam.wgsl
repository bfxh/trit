// AdamW 单步更新。一个元素一线程。
//
// 偏置修正放在主机侧算：lr_eff = lr * sqrt(1 - b2^t) / (1 - b1^t)，
// 于是这里只要 w = w*(1-lr*wd) - lr_eff*m/(sqrt(v)+eps)。注意衰减项用原始 lr。
// 这样省掉 shader 里的 pow，也避开了 f32 pow 的精度和实现差异。

// lr 与 lr_eff 必须分开：权重衰减用的原始学习率，不是偏置修正后的。
struct P {
    n: u32,
    lr: f32,
    lr_eff: f32,
    b1: f32,
    b2: f32,
    eps: f32,
    wd: f32,
    _pad: f32,
};

@group(0) @binding(0) var<uniform> p: P;
@group(0) @binding(1) var<storage, read_write> g_w: array<f32>;
@group(0) @binding(2) var<storage, read> g_g: array<f32>;
@group(0) @binding(3) var<storage, read_write> g_m: array<f32>;
@group(0) @binding(4) var<storage, read_write> g_v: array<f32>;

fn apply_adam(i: u32, gr: f32) {
    let m1 = p.b1 * g_m[i] + (1.0 - p.b1) * gr;
    let v1 = p.b2 * g_v[i] + (1.0 - p.b2) * gr * gr;

    var w = g_w[i];
    w = w * (1.0 - p.lr * p.wd) - p.lr_eff * m1 / (sqrt(v1) + p.eps);

    g_m[i] = m1;
    g_v[i] = v1;
    g_w[i] = w;
}
@compute @workgroup_size(256)
fn adam_step(@builtin(global_invocation_id) gid: vec3u) {
    let i = gid.x;
    if i < p.n { apply_adam(i, g_g[i]); }
}

// The resident trainer binds exactly one scale per row, without padding.
@group(0) @binding(5) var<storage,read> scale: array<f32>;
@compute @workgroup_size(256)
fn adam_projection(@builtin(global_invocation_id) gid: vec3u) {
    let i = gid.x;
    if i >= p.n { return; }
    let width = p.n / arrayLength(&scale);
    apply_adam(i, g_g[i] * scale[i / width]);
}
