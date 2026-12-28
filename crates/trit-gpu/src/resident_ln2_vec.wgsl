// 原生常驻路径 LN2 token-major 向量化：64 线程/行，vec4 读写。
struct Ln2TokParams {
    rows: u32,
    d: u32,
    kpad: u32,
    _pad: u32,
    eps: f32,
    _p1: f32,
    _p2: f32,
    _p3: f32,
}
@group(0) @binding(0) var<uniform> prm: Ln2TokParams;
@group(0) @binding(1) var<storage, read> g_x: array<vec4<f32>>;
@group(0) @binding(2) var<storage, read> g_gain: array<vec4<f32>>;
@group(0) @binding(3) var<storage, read> g_bias: array<vec4<f32>>;
@group(0) @binding(4) var<storage, read_write> g_bcol: array<vec4<f32>>;

var<workgroup> xsh: array<vec4<f32>, 256>;
var<workgroup> redv: array<vec2<f32>, 64>;
var<workgroup> mu_w: array<f32, 1>;

@compute @workgroup_size(64)
fn ln2_vec(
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
    var j = t;
    loop {
        if (j >= d4) { break; }
        let x = g_x[base4 + j];
        xsh[j] = x;
        acc = acc + vec2<f32>(x.x + x.y + x.z + x.w, dot(x, x));
        j = j + 64u;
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
            let x = xsh[k];
            let y = (x - vec4<f32>(mu)) * vec4<f32>(rstd) * g_gain[k] + g_bias[k];
            g_bcol[col4 + k] = y;
        } else {
            g_bcol[col4 + k] = vec4<f32>(0.0);
        }
        k = k + 64u;
    }
}
