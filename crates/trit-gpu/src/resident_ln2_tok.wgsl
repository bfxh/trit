// token-major 推理 LN2：O epilogue 已把 scaled O + 残差写入 ln2.x，
// 这里按 [T][D] 连续读取预归一化值，一次归约完成 mean / var，再写 [T][kpad] 归一化结果。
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
@group(0) @binding(1) var<storage, read> g_x: array<f32>;
@group(0) @binding(2) var<storage, read> g_gain: array<f32>;
@group(0) @binding(3) var<storage, read> g_bias: array<f32>;
@group(0) @binding(4) var<storage, read_write> g_bcol: array<f32>;

const MAXD: u32 = 1024u;
var<workgroup> xsh: array<f32, 1024>;
var<workgroup> red: array<f32, 64>;
var<workgroup> mu_w: array<f32, 1>;

@compute @workgroup_size(64)
fn ln2_tok(
    @builtin(workgroup_id) wid: vec3<u32>,
    @builtin(local_invocation_id) lid: vec3<u32>,
) {
    let r = wid.x;
    if (r >= prm.rows) {
        return;
    }
    let t = lid.x;
    let d = prm.d;
    let n = f32(d);
    let base = r * d;
    var acc = 0.0;
    var j = t;
    loop {
        if (j >= d) { break; }
        let xv = g_x[base + j];
        xsh[j] = xv;
        acc = acc + xv;
        j = j + 64u;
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

    var vs = 0.0;
    var k = t;
    loop {
        if (k >= d) { break; }
        let dv = xsh[k] - mu;
        vs = vs + dv * dv;
        k = k + 64u;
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

    let col = r * prm.kpad;
    var c = t;
    loop {
        if (c >= prm.kpad) { break; }
        if (c < d) {
            let xh = (xsh[c] - mu) * rstd;
            g_bcol[col + c] = xh * g_gain[c] + g_bias[c];
        } else {
            g_bcol[col + c] = 0.0;
        }
        c = c + 64u;
    }
}