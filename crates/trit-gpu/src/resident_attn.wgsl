// 推理专用 attention：读取 QKV 桥接好的头主序缓冲，跳过 P 落盘与 attn.o 中转，
// 直接按 O 投影输入布局 [T][kpad] 写出。每个线程同时处理两行 Q，复用 K/V 共享读取。
struct DirectParams {
    bh: u32,
    seq: u32,
    d: u32,
    causal: u32,
    pad0: u32,
    pad1: u32,
    pad2: u32,
    pad3: u32,
    scale: f32,
    pad4: f32,
    pad5: f32,
    pad6: f32,
}

@group(0) @binding(0) var<uniform> dp: DirectParams;
@group(0) @binding(1) var<storage, read> tq: array<f32>;
@group(0) @binding(2) var<storage, read> tk: array<f32>;
@group(0) @binding(3) var<storage, read> tv: array<f32>;
@group(0) @binding(4) var<storage, read_write> to: array<f32>;

const BR: u32 = 16u; const BC: u32 = 32u;
const KSTRIDE: u32 = 65u; const MAX_QSEQ: u32 = 128u; const MAX_QD: u32 = 64u;

var<workgroup> qsh: array<f32, 1024>;
var<workgroup> ksh: array<f32, 2080>;
var<workgroup> ssh: array<f32, 2048>;

fn qidx(h: u32, tok: u32, c: u32) -> u32 {
    return (h * dp.seq + tok) * dp.d + c;
}
@compute @workgroup_size(256)
fn direct_attn_forward(
    @builtin(local_invocation_index) lid: u32,
    @builtin(workgroup_id) wid: vec3<u32>,
) {
    let bh = wid.y;
    // causal 时高行块工作量更大，反向派发让长块先上 SM，减少尾部空转。
    let nblocks = (dp.seq + BR - 1u) / BR;
    let row0 = (nblocks - 1u - wid.x) * BR;
    let seq = dp.seq; let d = dp.d;
    let r = lid / 32u; let lane = lid % 32u;
    let ra = r; let rb = r + 8u;
    let row_a = row0 + ra; let row_b = row0 + rb;
    // Q tile：头主序 [bh][seq][d] 合并读，一次装载 16 行。
    for (var t = 0u; t < 4u; t = t + 1u) {
        let idx = lid * 4u + t;
        let qr = idx / MAX_QD; let qc = idx % MAX_QD;
        var val = 0.0; if (row0 + qr < seq && qc < d) { val = tq[qidx(bh, row0 + qr, qc)]; }
        qsh[idx] = val;
    }
    let ntiles = (seq + BC - 1u) / BC; var nrun = ntiles;
    if (dp.causal == 1u) {
        let max_i = min(row0 + BR - 1u, seq - 1u);
        nrun = min(ntiles, max_i / BC + 1u);
    }
    for (var kt = 0u; kt < nrun; kt = kt + 1u) {
        for (var t = 0u; t < 4u; t = t + 1u) {
            let kr = r + t * 8u; let j = kt * BC + kr;
            var v0 = 0.0; var v1 = 0.0;
            if (j < seq) {
                if (lane < d) { v0 = tk[qidx(bh, j, lane)]; }
                if (lane + 32u < d) { v1 = tk[qidx(bh, j, lane + 32u)]; }
            }
            ksh[kr * KSTRIDE + lane] = v0;
            ksh[kr * KSTRIDE + lane + 32u] = v1;
        }
        workgroupBarrier();
        let j = kt * BC + lane;
        if (j < seq) {
            var sa = -1e30; var sb = -1e30;
            let qa = ra * MAX_QD; let qb = rb * MAX_QD;
            let kbase = lane * KSTRIDE;
            if (d == 64u) {
                // d=64 热点：同一 K vec4 同时服务两行 Q，共享读取减半。
                var a = vec4<f32>(0.0); var b = vec4<f32>(0.0);
                for (var dt = 0u; dt < 64u; dt = dt + 4u) {
                    let kv = vec4<f32>(ksh[kbase + dt], ksh[kbase + dt + 1u], ksh[kbase + dt + 2u], ksh[kbase + dt + 3u]);
                    a = a + vec4<f32>(qsh[qa + dt], qsh[qa + dt + 1u], qsh[qa + dt + 2u], qsh[qa + dt + 3u]) * kv;
                    b = b + vec4<f32>(qsh[qb + dt], qsh[qb + dt + 1u], qsh[qb + dt + 2u], qsh[qb + dt + 3u]) * kv;
                }
                sa = ((a.x + a.y) + (a.z + a.w)) * dp.scale;
                sb = ((b.x + b.y) + (b.z + b.w)) * dp.scale;
            } else {
                var a = 0.0; var b = 0.0;
                for (var dt = 0u; dt < d; dt = dt + 1u) {
                    let kv = ksh[kbase + dt];
                    a = a + qsh[qa + dt] * kv;
                    b = b + qsh[qb + dt] * kv;
                }
                sa = a * dp.scale; sb = b * dp.scale;
            }
            if (dp.causal == 1u) { if (j > row_a) { sa = -1e30; } if (j > row_b) { sb = -1e30; } }
            if (row_a < seq) { ssh[ra * MAX_QSEQ + j] = sa; }
            if (row_b < seq) { ssh[rb * MAX_QSEQ + j] = sb; }
        }
        workgroupBarrier();
    }

    let jend = min(seq, nrun * BC);
    var ma = -1e30; var mb = -1e30;
    for (var j = lane; j < jend; j = j + BC) {
        ma = max(ma, ssh[ra * MAX_QSEQ + j]);
        mb = max(mb, ssh[rb * MAX_QSEQ + j]);
    }
    qsh[ra * BC + lane] = ma;
    qsh[rb * BC + lane] = mb;
    workgroupBarrier();
    for (var stride = 16u; stride >= 1u; stride = stride >> 1u) {
        if (lane < stride) {
            qsh[ra * BC + lane] = max(qsh[ra * BC + lane], qsh[ra * BC + lane + stride]);
            qsh[rb * BC + lane] = max(qsh[rb * BC + lane], qsh[rb * BC + lane + stride]);
        }
        workgroupBarrier(); }
    let mxa = qsh[ra * BC]; let mxb = qsh[rb * BC];
    workgroupBarrier();
    var la = 0.0; var lb = 0.0;
    for (var j = lane; j < jend; j = j + BC) {
        let ea = exp(ssh[ra * MAX_QSEQ + j] - mxa);
        let eb = exp(ssh[rb * MAX_QSEQ + j] - mxb);
        ssh[ra * MAX_QSEQ + j] = ea;
        ssh[rb * MAX_QSEQ + j] = eb;
        la = la + ea; lb = lb + eb;
    }
    qsh[ra * BC + lane] = la;
    qsh[rb * BC + lane] = lb;
    workgroupBarrier();
    for (var stride = 16u; stride >= 1u; stride = stride >> 1u) {
        if (lane < stride) {
            qsh[ra * BC + lane] = qsh[ra * BC + lane] + qsh[ra * BC + lane + stride];
            qsh[rb * BC + lane] = qsh[rb * BC + lane] + qsh[rb * BC + lane + stride];
        }
        workgroupBarrier(); }
    let inva = 1.0 / qsh[ra * BC]; let invb = 1.0 / qsh[rb * BC];
    // P 保留未归一化指数，O 在末尾乘 inv；省去归一化写回与一次屏障。
    let c0 = lane; let c1 = lane + 32u;
    var acc_a0 = 0.0; var acc_a1 = 0.0; var acc_b0 = 0.0; var acc_b1 = 0.0;
    for (var kt = 0u; kt < nrun; kt = kt + 1u) {
        for (var t = 0u; t < 4u; t = t + 1u) {
            let vr = r + t * 8u; let j = kt * BC + vr;
            var v0 = 0.0; var v1 = 0.0;
            if (j < seq) {
                if (c0 < d) { v0 = tv[qidx(bh, j, c0)]; }
                if (c1 < d) { v1 = tv[qidx(bh, j, c1)]; }
            }
            ksh[vr * MAX_QD + c0] = v0;
            ksh[vr * MAX_QD + c1] = v1;
        }
        workgroupBarrier();
        let j0 = kt * BC;
        let tmax = min(BC, seq - j0);
        if (d == 64u && tmax == 32u) {
            var a0 = vec4<f32>(0.0); var a1 = vec4<f32>(0.0);
            var b0 = vec4<f32>(0.0); var b1 = vec4<f32>(0.0);
            let sa = ra * MAX_QSEQ + j0; let sb = rb * MAX_QSEQ + j0;
            for (var t = 0u; t < 32u; t = t + 4u) {
                let pa = vec4<f32>(ssh[sa + t], ssh[sa + t + 1u], ssh[sa + t + 2u], ssh[sa + t + 3u]);
                let pb = vec4<f32>(ssh[sb + t], ssh[sb + t + 1u], ssh[sb + t + 2u], ssh[sb + t + 3u]);
                let k0 = t * MAX_QD;
                let v0 = vec4<f32>(ksh[k0 + c0], ksh[k0 + MAX_QD + c0], ksh[k0 + 2u * MAX_QD + c0], ksh[k0 + 3u * MAX_QD + c0]);
                let v1 = vec4<f32>(ksh[k0 + c1], ksh[k0 + MAX_QD + c1], ksh[k0 + 2u * MAX_QD + c1], ksh[k0 + 3u * MAX_QD + c1]);
                a0 = a0 + pa * v0; a1 = a1 + pa * v1;
                b0 = b0 + pb * v0; b1 = b1 + pb * v1;
            }
            acc_a0 = acc_a0 + ((a0.x + a0.y) + (a0.z + a0.w));
            acc_a1 = acc_a1 + ((a1.x + a1.y) + (a1.z + a1.w));
            acc_b0 = acc_b0 + ((b0.x + b0.y) + (b0.z + b0.w));
            acc_b1 = acc_b1 + ((b1.x + b1.y) + (b1.z + b1.w));
        } else {
            for (var t = 0u; t < tmax; t = t + 1u) {
                let pa = ssh[ra * MAX_QSEQ + j0 + t];
                let pb = ssh[rb * MAX_QSEQ + j0 + t];
                if (c0 < d) {
                    let kv = ksh[t * MAX_QD + c0];
                    acc_a0 = acc_a0 + pa * kv;
                    acc_b0 = acc_b0 + pb * kv;
                }
                if (c1 < d) {
                    let kv = ksh[t * MAX_QD + c1];
                    acc_a1 = acc_a1 + pa * kv;
                    acc_b1 = acc_b1 + pb * kv;
                }
            }
        }
        workgroupBarrier();
    }
    acc_a0 = acc_a0 * inva; acc_a1 = acc_a1 * inva;
    acc_b0 = acc_b0 * invb; acc_b1 = acc_b1 * invb;
    let dmodel = dp.bh * d;
    let kpad = ((dmodel + 31u) / 32u) * 32u;
    for (var half = 0u; half < 2u; half = half + 1u) {
        let row = select(row_a, row_b, half == 1u);
        if (row < seq) {
            let a0 = select(acc_a0, acc_b0, half == 1u); let a1 = select(acc_a1, acc_b1, half == 1u);
            let base = row * kpad + bh * d;
            if (c0 < d) { to[base + c0] = a0; }
            if (c1 < d) { to[base + c1] = a1; }
            if (bh == 0u) { for (var z = dmodel + lane; z < kpad; z = z + 32u) { to[row * kpad + z] = 0.0; } }
        }
    }
}