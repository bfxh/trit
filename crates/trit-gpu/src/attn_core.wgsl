// 单头、无 mask 的 attention 核心算子，全部 f32。
//
// 布局（都按 bh 分块，bh = 独立序列数）：
//   q/k/v/o/dq/dk/dv : [bh][seq][d]
//   s/p/dp/ds        : [bh][seq][seq]
//
// 这一版的目的是把数学写对并可验证，不是快：每个内核都是“一个线程负责一个输出
// 元素，顺序循环归约维”。分块、共享内存、flash 式的片上重算是后面的事。
//
// 九个内核：
//   scores  S = scale * Q·K^T
//   softmax P = softmax(S)（逐行）
//   out     O = P·V
//   dp      dP = dO·V^T
//   dv      dV = P^T·dO
//   ds      dS = P * (dP - rowsum(P*dP))
//   dq      dQ = scale * dS·K
//   dk      dK = scale * dS^T·Q
//
// 注意：WGSL 全局命名空间里入口函数和 storage 变量同名会冲突，
// 所以缓冲一律加 g_ 前缀（dp/ds/dq/dk/dv 都既是入口名又是缓冲名）。

// 多头的做法：head 之间没有交互，所以 bh 直接取 batch×head。
// 需要的唯一约定是**布局必须是 head 主序**：`[head][batch][seq][dh]`，
// 这样 bh = head*batch + b 时步长恰好是常数，内核不用知道 head 的存在。
// 若权重把 Q/K/V 存成 `[batch][seq][head*dh]`（行内混着各头），
// 得先做一次 stride 拷贝——那是投影内核的活，不在这里。
struct Params {
    bh: u32,
    seq: u32,
    d: u32,
    causal: u32,
    row_stride: u32,
    bh_stride: u32,
    _pad0: u32,
    _pad1: u32,
    scale: f32,
    _pad2: f32,
    _pad3: f32,
    _pad4: f32,
};

@group(0) @binding(0) var<uniform> prm: Params;
@group(0) @binding(1) var<storage, read> g_q: array<f32>;
@group(0) @binding(2) var<storage, read> g_k: array<f32>;
@group(0) @binding(3) var<storage, read> g_v: array<f32>;
@group(0) @binding(4) var<storage, read_write> g_s: array<f32>;
@group(0) @binding(5) var<storage, read_write> g_p: array<f32>;
@group(0) @binding(6) var<storage, read_write> g_o: array<f32>;
@group(0) @binding(7) var<storage, read> g_do: array<f32>;
@group(0) @binding(8) var<storage, read_write> g_dq: array<f32>;
@group(0) @binding(9) var<storage, read_write> g_dk: array<f32>;
@group(0) @binding(10) var<storage, read_write> g_dv: array<f32>;
@group(0) @binding(11) var<storage, read_write> g_dp: array<f32>;
@group(0) @binding(12) var<storage, read_write> g_ds: array<f32>;

fn xyz(t: u32) -> vec3<u32> {
    let dd = prm.d;
    let sq = prm.seq;
    let x = t % dd;
    let y = (t / dd) % sq;
    let z = t / (dd * sq);
    return vec3<u32>(x, y, z);
}

fn i3(bh: u32, i: u32, j: u32) -> u32 {
    return bh * prm.bh_stride + i * prm.row_stride + j;
}

fn i2(bh: u32, i: u32, j: u32) -> u32 {
    return bh * prm.seq * prm.seq + i * prm.seq + j;
}

@compute @workgroup_size(64)
fn scores(@builtin(global_invocation_id) gid: vec3<u32>) {
    let t = gid.x;
    if (t >= prm.bh * prm.seq * prm.seq) {
        return;
    }
    let j = t % prm.seq;
    let i = (t / prm.seq) % prm.seq;
    let bh = t / (prm.seq * prm.seq);
    var acc: f32 = 0.0;
    for (var dt: u32 = 0u; dt < prm.d; dt = dt + 1u) {
        acc = acc + g_q[i3(bh, i, dt)] * g_k[i3(bh, j, dt)];
    }
    var v = acc * prm.scale;
    // 因果遮罩：j > i 直接压成 -1e30。softmax 里减 max 后 exp 得 0，
    // 不碰分母以外的任何路径；每行至少有一个 j <= i，不会整行被遮。
    if (prm.causal == 1u && j > i) {
        v = -1e30;
    }
    g_s[i2(bh, i, j)] = v;
}

// 一行一个线程：reduce 维是 j，同一步内顺序累加，结果与 CPU 参考同序。
@compute @workgroup_size(32)
fn softmax(@builtin(global_invocation_id) gid: vec3<u32>) {
    let t = gid.x;
    if (t >= prm.bh * prm.seq) {
        return;
    }
    let i = t % prm.seq;
    let bh = t / prm.seq;
    var mx: f32 = -1e30;
    for (var j: u32 = 0u; j < prm.seq; j = j + 1u) {
        mx = max(mx, g_s[i2(bh, i, j)]);
    }
    var sum: f32 = 0.0;
    for (var j: u32 = 0u; j < prm.seq; j = j + 1u) {
        let e = exp(g_s[i2(bh, i, j)] - mx);
        g_p[i2(bh, i, j)] = e;
        sum = sum + e;
    }
    let inv = 1.0 / sum;
    for (var j: u32 = 0u; j < prm.seq; j = j + 1u) {
        g_p[i2(bh, i, j)] = g_p[i2(bh, i, j)] * inv;
    }
}

@compute @workgroup_size(64)
fn out(@builtin(global_invocation_id) gid: vec3<u32>) {
    let t = gid.x;
    if (t >= prm.bh * prm.seq * prm.d) {
        return;
    }
    let c = xyz(t);
    var acc: f32 = 0.0;
    for (var j: u32 = 0u; j < prm.seq; j = j + 1u) {
        acc = acc + g_p[i2(c.z, c.y, j)] * g_v[i3(c.z, j, c.x)];
    }
    g_o[i3(c.z, c.y, c.x)] = acc;
}

@compute @workgroup_size(64)
fn dp(@builtin(global_invocation_id) gid: vec3<u32>) {
    let t = gid.x;
    if (t >= prm.bh * prm.seq * prm.seq) {
        return;
    }
    let j = t % prm.seq;
    let i = (t / prm.seq) % prm.seq;
    let bh = t / (prm.seq * prm.seq);
    var acc: f32 = 0.0;
    for (var dt: u32 = 0u; dt < prm.d; dt = dt + 1u) {
        acc = acc + g_do[i3(bh, i, dt)] * g_v[i3(bh, j, dt)];
    }
    g_dp[i2(bh, i, j)] = acc;
}

@compute @workgroup_size(64)
fn dv(@builtin(global_invocation_id) gid: vec3<u32>) {
    let t = gid.x;
    if (t >= prm.bh * prm.seq * prm.d) {
        return;
    }
    let c = xyz(t);
    var acc: f32 = 0.0;
    for (var i: u32 = 0u; i < prm.seq; i = i + 1u) {
        acc = acc + g_p[i2(c.z, i, c.y)] * g_do[i3(c.z, i, c.x)];
    }
    g_dv[i3(c.z, c.y, c.x)] = acc;
}

// 逐行：rowsum 必须先算完，所以一行一个线程。
@compute @workgroup_size(32)
fn ds(@builtin(global_invocation_id) gid: vec3<u32>) {
    let t = gid.x;
    if (t >= prm.bh * prm.seq) {
        return;
    }
    let i = t % prm.seq;
    let bh = t / prm.seq;
    var row: f32 = 0.0;
    for (var j: u32 = 0u; j < prm.seq; j = j + 1u) {
        row = row + g_p[i2(bh, i, j)] * g_dp[i2(bh, i, j)];
    }
    for (var j: u32 = 0u; j < prm.seq; j = j + 1u) {
        let a = i2(bh, i, j);
        g_ds[a] = g_p[a] * (g_dp[a] - row);
    }
}

@compute @workgroup_size(64)
fn dq(@builtin(global_invocation_id) gid: vec3<u32>) {
    let t = gid.x;
    if (t >= prm.bh * prm.seq * prm.d) {
        return;
    }
    let c = xyz(t);
    var acc: f32 = 0.0;
    for (var j: u32 = 0u; j < prm.seq; j = j + 1u) {
        acc = acc + g_ds[i2(c.z, c.y, j)] * g_k[i3(c.z, j, c.x)];
    }
    g_dq[i3(c.z, c.y, c.x)] = acc * prm.scale;
}

@compute @workgroup_size(64)
fn dk(@builtin(global_invocation_id) gid: vec3<u32>) {
    let t = gid.x;
    if (t >= prm.bh * prm.seq * prm.d) {
        return;
    }
    let c = xyz(t);
    var acc: f32 = 0.0;
    for (var i: u32 = 0u; i < prm.seq; i = i + 1u) {
        acc = acc + g_ds[i2(c.z, i, c.y)] * g_q[i3(c.z, i, c.x)];
    }
    g_dk[i3(c.z, c.y, c.x)] = acc * prm.scale;
}