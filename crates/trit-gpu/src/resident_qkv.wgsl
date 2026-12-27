// Q/K/V 投影输出一次派发写成 heads 布局：三份 GEMM 输出均为 [d][t]，
// 按各自 scale 逐通道缩放后转成 [head][t][dh]，替代三趟独立 bridge 派发。

struct QkvShape {
    t: u32,
    d: u32,
    dh: u32,
    _pad: u32,
};

@group(0) @binding(0) var<uniform> p: QkvShape;
@group(0) @binding(1) var<storage, read> qs: array<f32>;
@group(0) @binding(2) var<storage, read> ks: array<f32>;
@group(0) @binding(3) var<storage, read> vs: array<f32>;
@group(0) @binding(4) var<storage, read_write> qd: array<f32>;
@group(0) @binding(5) var<storage, read_write> kd: array<f32>;
@group(0) @binding(6) var<storage, read_write> vd: array<f32>;
@group(0) @binding(7) var<storage, read> qsc: array<f32>;
@group(0) @binding(8) var<storage, read> ksc: array<f32>;
@group(0) @binding(9) var<storage, read> vsc: array<f32>;

@compute @workgroup_size(128)
fn qkv(@builtin(global_invocation_id) g: vec3<u32>) {
    let span = p.t * p.d;
    let i = g.x;
    if i >= span * 3u {
        return;
    }
    let which = i / span;
    let local = i - which * span;
    let token = local / p.d;
    let j = local - token * p.d;
    let dt = j * p.t + token;
    let head = ((j / p.dh) * p.t + token) * p.dh + (j % p.dh);
    if which == 0u {
        qd[head] = qs[dt] * qsc[j];
    } else if which == 1u {
        kd[head] = ks[dt] * ksc[j];
    } else {
        vd[head] = vs[dt] * vsc[j];
    }
}