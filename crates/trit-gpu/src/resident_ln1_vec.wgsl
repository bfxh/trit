// 原生常驻路径 LN1 向量化：64 线程/行，vec4 读取归一化并写投影激活列。
struct LnPackParams {
    rows: u32,
    d: u32,
    kpad: u32,
    flags: u32,
    eps: f32,
    _p1: f32,
    _p2: f32,
    _p3: f32,
}
@group(0) @binding(0) var<uniform> prm: LnPackParams;
@group(0) @binding(1) var<storage, read> g_x: array<vec4<f32>>;
@group(0) @binding(2) var<storage, read> g_gain: array<vec4<f32>>;
@group(0) @binding(3) var<storage, read> g_bias: array<vec4<f32>>;
@group(0) @binding(4) var<storage, read_write> g_xh: array<f32>;
@group(0) @binding(5) var<storage, read_write> g_rstd: array<f32>;
@group(0) @binding(6) var<storage, read_write> g_y: array<f32>;
@group(0) @binding(7) var<storage, read_write> g_bcol: array<vec4<f32>>;

var<workgroup> redv: array<vec2<f32>, 64>;
var<workgroup> mu_w: array<f32, 1>;

@compute @workgroup_size(64)
fn ln_pack_vec(
    @builtin(workgroup_id) wid: vec3<u32>,
    @builtin(local_invocation_id) lid: vec3<u32>,
) {
    let r = wid.x;
    if (r >= prm.rows) { return; }
    let t = lid.x;
    let n = f32(prm.d);
    let d4 = prm.d >> 2u;
    let kpad4 = prm.kpad >> 2u;
    let base4 = r * d4;
    var acc = vec2<f32>(0.0);
    var i = t;
    loop {
        if (i >= d4) { break; }
        let x = g_x[base4 + i];
        acc = acc + vec2<f32>(x.x + x.y + x.z + x.w, dot(x, x));
        i = i + 64u;
    }
    redv[t] = acc;
    workgroupBarrier();
    var st: u32 = 32u;
    loop {
        if (st == 0u) { break; }
        if (t < st) { redv[t] = redv[t] + redv[t + st]; }
        workgroupBarrier();
        st = st >> 1u;
    }
    if (t == 0u) { mu_w[0] = redv[0].x / n; }
    workgroupBarrier();
    let mu = mu_w[0];
    let vr = max(redv[0].y / n - mu * mu, 0.0);
    let rstd = inverseSqrt(vr + prm.eps);
    let col4 = r * kpad4;
    var k = t;
    loop {
        if (k >= kpad4) { break; }
        if (k < d4) {
            let x = g_x[base4 + k];
            let y = (x - vec4<f32>(mu)) * vec4<f32>(rstd) * g_gain[k] + g_bias[k];
            g_bcol[col4 + k] = y;
        } else {
            g_bcol[col4 + k] = vec4<f32>(0.0);
        }
        k = k + 64u;
    }
}
