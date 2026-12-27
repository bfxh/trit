// 推理专用 LN2：把 O 投影输出（通道主序 [D][T]）按 scale 加回残差，
// 一次读入共享内存完成 mean / var，再按 w1 投影激活布局 [T][kpad] 写出归一化结果。
struct Ln2Params {
    rows: u32,
    d: u32,
    kpad: u32,
    pad0: u32,
    eps: f32,
    _p1: f32,
    _p2: f32,
    _p3: f32,
}

@group(0) @binding(0) var<uniform> prm: Ln2Params;
@group(0) @binding(1) var<storage, read> g_o: array<f32>;
@group(0) @binding(2) var<storage, read> g_res: array<f32>;
@group(0) @binding(3) var<storage, read> g_gain: array<f32>;
@group(0) @binding(4) var<storage, read> g_bias: array<f32>;
@group(0) @binding(5) var<storage, read> g_scale: array<f32>;
@group(0) @binding(6) var<storage, read_write> g_bcol: array<f32>;
@group(0) @binding(7) var<storage, read_write> g_x1: array<f32>;

const MAXD: u32 = 1024u;
var<workgroup> xsh: array<f32, 1024>;
var<workgroup> red: array<f32, 64>;
var<workgroup> mu_w: array<f32, 1>;

@compute @workgroup_size(64)
fn ln2_fused(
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
        let xv = g_res[base + j] + g_o[j * prm.rows + r] * g_scale[j];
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
            let xv = xsh[c];
            g_x1[base + c] = xv;
            let xh = (xv - mu) * rstd;
            g_bcol[col + c] = xh * g_gain[c] + g_bias[c];
        } else {
            g_bcol[col + c] = 0.0;
        }
        c = c + 64u;
    }
}