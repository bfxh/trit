// LayerNorm + 投影输入打包融合内核：
// `ln_pack_fwd` 一行一个 workgroup(64 线程)，与 `ln.wgsl::ln_fwd` 同样的两遍 mean/var 归约，
// 最后一遍同时写：
//   g_y    [rows][d]            —— LayerNorm 输出（行主序）
//   g_bcol [rows][kpad]         —— 紧随其后的 WF32 投影激活布局（列主序每列补齐到 kpad，
//                                  d..kpad 显式补零），替代「写 y → 再拷贝/补零进投影激活」。
// kpad = ceil(d/32)*32。

struct LnPackParams {
    rows: u32,
    d: u32,
    kpad: u32,
    _p0: u32,
    eps: f32,
    _p1: f32,
    _p2: f32,
    _p3: f32,
};

@group(0) @binding(0) var<uniform> prm: LnPackParams;
@group(0) @binding(1) var<storage, read> g_x: array<f32>;
@group(0) @binding(2) var<storage, read> g_gain: array<f32>;
@group(0) @binding(3) var<storage, read> g_bias: array<f32>;
@group(0) @binding(4) var<storage, read_write> g_xh: array<f32>;
@group(0) @binding(5) var<storage, read_write> g_rstd: array<f32>;
@group(0) @binding(6) var<storage, read_write> g_y: array<f32>;
@group(0) @binding(7) var<storage, read_write> g_bcol: array<f32>;

var<workgroup> red: array<f32, 64>;
var<workgroup> mu_w: array<f32, 1>;

@compute @workgroup_size(64)
fn ln_pack_fwd(
    @builtin(workgroup_id) wid: vec3<u32>,
    @builtin(local_invocation_id) lid: vec3<u32>,
) {
    let r = wid.x;
    if (r >= prm.rows) {
        return;
    }
    let t = lid.x;
    let n = f32(prm.d);
    let base = r * prm.d;

    var acc: f32 = 0.0;
    var i: u32 = t;
    loop {
        if (i >= prm.d) { break; }
        acc = acc + g_x[base + i];
        i = i + 64u;
    }
    red[t] = acc;
    workgroupBarrier();
    var st: u32 = 32u;
    loop {
        if (st == 0u) { break; }
        if (t < st) { red[t] = red[t] + red[t + st]; }
        workgroupBarrier();
        st = st >> 1u;
    }
    if (t == 0u) { mu_w[0] = red[0] / n; }
    workgroupBarrier();
    let mu = mu_w[0];

    var vs: f32 = 0.0;
    var j: u32 = t;
    loop {
        if (j >= prm.d) { break; }
        let dv = g_x[base + j] - mu;
        vs = vs + dv * dv;
        j = j + 64u;
    }
    red[t] = vs;
    workgroupBarrier();
    var st2: u32 = 32u;
    loop {
        if (st2 == 0u) { break; }
        if (t < st2) { red[t] = red[t] + red[t + st2]; }
        workgroupBarrier();
        st2 = st2 >> 1u;
    }
    let rstd = inverseSqrt(red[0] / n + prm.eps);
    if (t == 0u) { g_rstd[r] = rstd; }

    var k: u32 = t;
    loop {
        if (k >= prm.d) { break; }
        let xh = (g_x[base + k] - mu) * rstd;
        g_xh[base + k] = xh;
        g_y[base + k] = xh * g_gain[k] + g_bias[k];
        k = k + 64u;
    }

    // 投影激活列（列主序、每列补齐到 kpad）：0..d 写归一化输出，d..kpad 补零。
    let col_base = r * prm.kpad;
    var kc: u32 = t;
    loop {
        if (kc >= prm.kpad) { break; }
        if (kc < prm.d) {
            let xh = (g_x[base + kc] - mu) * rstd;
            g_bcol[col_base + kc] = xh * g_gain[kc] + g_bias[kc];
        } else {
            g_bcol[col_base + kc] = 0.0;
        }
        kc = kc + 64u;
    }
}