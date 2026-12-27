// LayerNorm（对最后一维做归一化，带 gain/bias），前向 + 反向，全 f32。
//
// 布局：x/y/xh/dx 为 [rows][d]，gain/bias/dgamma/dbeta 为 [d]，rstd 为 [rows]。
//
// 三个内核：
//   ln_fwd        一行一线程：求 mean/var → rstd → xh（归一化后、未乘 gain）→ y
//   ln_bwd_dx     一行一线程：由 dy 求 dx（dvar/dmu 都在这行内归约出来）
//   ln_bwd_param  d 个线程，每列跨行累加 dgamma/dbeta
//
// 为什么要留 xh：反向的 dx 需要 Σ dxh·xh 与 (x−mu)，用 xh 反推 (x−mu)=xh/rstd
// 可以省一次 mean 重算，也省一个缓冲。

struct LnParams {
    rows: u32,
    d: u32,
    _p0: u32,
    _p1: u32,
    eps: f32,
    _p2: f32,
    _p3: f32,
    _p4: f32,
};

@group(0) @binding(0) var<uniform> prm: LnParams;
@group(0) @binding(1) var<storage, read> g_x: array<f32>;
@group(0) @binding(2) var<storage, read> g_gain: array<f32>;
@group(0) @binding(3) var<storage, read> g_bias: array<f32>;
@group(0) @binding(4) var<storage, read_write> g_xh: array<f32>;
@group(0) @binding(5) var<storage, read_write> g_rstd: array<f32>;
@group(0) @binding(6) var<storage, read_write> g_y: array<f32>;

// 一行一个线程的版本在 D=512 时只有 `rows` 个线程、每股串行 3×d 次，
// 128 行只够铺两个工作组（18 个 SM）——实测 0.5 ms，纯粹是并行度不够。
// 改成一行一个工作组：64 个线程分摊 d，workgroup 内做树形归约。
var<workgroup> red: array<f32, 64>;
var<workgroup> mu_w: array<f32, 1>;

@compute @workgroup_size(64)
fn ln_fwd(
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

    // 第一遍：求 mean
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

    // 第二遍：求 Σ(x−mu)²（两遍法，比 E[x²]−mu² 稳）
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

    // 第三遍：写 xh 与 y
    var k: u32 = t;
    loop {
        if (k >= prm.d) { break; }
        let xh = (g_x[base + k] - mu) * rstd;
        g_xh[base + k] = xh;
        g_y[base + k] = xh * g_gain[k] + g_bias[k];
        k = k + 64u;
    }
}

// 独立的三组缓冲，避免和 ln_bwd_dx 抢同一个 binding。
@group(0) @binding(7) var<storage, read> g_dy: array<f32>;
@group(0) @binding(8) var<storage, read_write> g_dx: array<f32>;
@group(0) @binding(9) var<storage, read_write> g_dgamma: array<f32>;
@group(0) @binding(10) var<storage, read_write> g_dbeta: array<f32>;

@compute @workgroup_size(64)
fn ln_bwd_dx(@builtin(global_invocation_id) gid: vec3<u32>) {
    let r = gid.x;
    if (r >= prm.rows) {
        return;
    }
    let n = f32(prm.d);
    let base = r * prm.d;
    let rstd = g_rstd[r];

    // s1 = Σ dxh，s2 = Σ dxh·xh；两者都在本行内归约，顺序与 CPU 参考同序。
    var s1: f32 = 0.0;
    var s2: f32 = 0.0;
    for (var i: u32 = 0u; i < prm.d; i = i + 1u) {
        let dxh = g_dy[base + i] * g_gain[i];
        s1 = s1 + dxh;
        s2 = s2 + dxh * g_xh[base + i];
    }
    // dvar = Σ dxh·(x−mu)·(−0.5)·rstd³，而 (x−mu) = xh/rstd ⇒ −0.5·s2·rstd²
    let dvar = -0.5 * s2 * rstd * rstd;
    // Σ(x−mu) 理论上是 0，省掉那一项；fp 误差量级远小于本项。
    let dmu = -rstd * s1;

    for (var i: u32 = 0u; i < prm.d; i = i + 1u) {
        let dxh = g_dy[base + i] * g_gain[i];
        let dx = dxh * rstd + dvar * 2.0 * g_xh[base + i] / (n * rstd) + dmu / n;
        g_dx[base + i] = dx;
    }
}

// 一列一线程，跨行累加。行数不大时这样最省；行数上万再换成分块归约。
@compute @workgroup_size(64)
fn ln_bwd_param(@builtin(global_invocation_id) gid: vec3<u32>) {
    let i = gid.x;
    if (i >= prm.d) {
        return;
    }
    var dg: f32 = 0.0;
    var db: f32 = 0.0;
    for (var r: u32 = 0u; r < prm.rows; r = r + 1u) {
        let a = r * prm.d + i;
        dg = dg + g_dy[a] * g_xh[a];
        db = db + g_dy[a];
    }
    g_dgamma[i] = dg;
    g_dbeta[i] = db;
}