// 推理专用 attention（dh=64 特化）：Q/K 共享内存按 vec4 布局装载，
// QK 点积每条 lane 用 16 次 vec4 LDS 代替 64 次标量 LDS；其余保持与通用内核一致。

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
const MAX_QSEQ: u32 = 128u;

var<workgroup> qsh4: array<vec4<f32>, 256>;   // [16 行][16 个 vec4 = 64 维]
var<workgroup> ksh4: array<vec4<f32>, 544>;   // [32 键][17 个 vec4 步长]
var<workgroup> ksh: array<f32, 2080>;        // PV 阶段 V 共享（保持原布局）
var<workgroup> ssh: array<f32, 2048>;        // [16 行][128 键] 分数
var<workgroup> red: array<f32, 512>;         // [16 行][32 lane] 归约

@compute @workgroup_size(256)
fn direct_attn_forward(
    @builtin(local_invocation_index) lid: u32,
    @builtin(workgroup_id) wid: vec3<u32>,
) {
    let bh = wid.y;
    let nblocks = (dp.seq + BR - 1u) / BR;
    let row0 = (nblocks - 1u - wid.x) * BR;
    let seq = dp.seq;
    let r = lid / 32u; let lane = lid % 32u;
    let ra = r; let rb = r + 8u;
    let row_a = row0 + ra; let row_b = row0 + rb;

    // Q tile 一次装载成 vec4：[16 行][16 vec4]，每线程一个 vec4。
    {
        let qr = lid / 16u;
        let qc = (lid % 16u) * 4u;
        var q = vec4<f32>(0.0);
        if (row0 + qr < seq) {
            let base = (bh * seq + row0 + qr) * 64u + qc;
            q = vec4<f32>(tq[base], tq[base + 1u], tq[base + 2u], tq[base + 3u]);
        }
        qsh4[lid] = q;
    }

    let ntiles = (seq + BC - 1u) / BC;
    var nrun = ntiles;
    if (dp.causal == 1u) {
        let max_i = min(row0 + BR - 1u, seq - 1u);
        nrun = min(ntiles, max_i / BC + 1u);
    }
    for (var kt = 0u; kt < nrun; kt = kt + 1u) {
        // K tile 装载：[32 键][17 vec4]，每线程 2 个 vec4。
        for (var t = 0u; t < 2u; t = t + 1u) {
            let idx = lid + t * 256u;
            let kr = idx / 16u;
            let kc = idx % 16u;
            let j = kt * BC + kr;
            var kv = vec4<f32>(0.0);
            if (j < seq) {
                let base = (bh * seq + j) * 64u + kc * 4u;
                kv = vec4<f32>(tk[base], tk[base + 1u], tk[base + 2u], tk[base + 3u]);
            }
            ksh4[kr * 17u + kc] = kv;
        }
        workgroupBarrier();
        let j = kt * BC + lane;
        if (j < seq) {
            var sa = -1e30; var sb = -1e30;
            var a = vec4<f32>(0.0); var b = vec4<f32>(0.0);
            let kbase = lane * 17u;
            for (var dv = 0u; dv < 16u; dv = dv + 1u) {
                let kv = ksh4[kbase + dv];
                a = a + qsh4[ra * 16u + dv] * kv;
                b = b + qsh4[rb * 16u + dv] * kv;
            }
            sa = ((a.x + a.y) + (a.z + a.w)) * dp.scale;
            sb = ((b.x + b.y) + (b.z + b.w)) * dp.scale;
            if (dp.causal == 1u) { if (j > row_a) { sa = -1e30; } if (j > row_b) { sb = -1e30; } }
            ssh[ra * MAX_QSEQ + j] = sa;
            ssh[rb * MAX_QSEQ + j] = sb;
        }
        workgroupBarrier();
    }

    let jend = min(seq, nrun * BC);
    var ma = -1e30; var mb = -1e30;
    for (var j = lane; j < jend; j = j + BC) {
        ma = max(ma, ssh[ra * MAX_QSEQ + j]);
        mb = max(mb, ssh[rb * MAX_QSEQ + j]);
    }
    red[ra * BC + lane] = ma;
    red[rb * BC + lane] = mb;
    workgroupBarrier();
    for (var stride = 16u; stride >= 1u; stride = stride >> 1u) {
        if (lane < stride) {
            red[ra * BC + lane] = max(red[ra * BC + lane], red[ra * BC + lane + stride]);
            red[rb * BC + lane] = max(red[rb * BC + lane], red[rb * BC + lane + stride]);
        }
        workgroupBarrier();
    }
    let mxa = red[ra * BC]; let mxb = red[rb * BC];
    workgroupBarrier();
    var la = 0.0; var lb = 0.0;
    for (var j = lane; j < jend; j = j + BC) {
        let ea = exp(ssh[ra * MAX_QSEQ + j] - mxa);
        let eb = exp(ssh[rb * MAX_QSEQ + j] - mxb);
        ssh[ra * MAX_QSEQ + j] = ea;
        ssh[rb * MAX_QSEQ + j] = eb;
        la = la + ea; lb = lb + eb;
    }
    red[ra * BC + lane] = la;
    red[rb * BC + lane] = lb;
    workgroupBarrier();
    for (var stride = 16u; stride >= 1u; stride = stride >> 1u) {
        if (lane < stride) {
            red[ra * BC + lane] = red[ra * BC + lane] + red[ra * BC + lane + stride];
            red[rb * BC + lane] = red[rb * BC + lane] + red[rb * BC + lane + stride];
        }
        workgroupBarrier();
    }
    let inva = 1.0 / red[ra * BC]; let invb = 1.0 / red[rb * BC];
    let c0 = lane; let c1 = lane + 32u;
    var acc_a0 = 0.0; var acc_a1 = 0.0; var acc_b0 = 0.0; var acc_b1 = 0.0;
    for (var kt = 0u; kt < nrun; kt = kt + 1u) {
        for (var t = 0u; t < 4u; t = t + 1u) {
            let vr = r + t * 8u; let j = kt * BC + vr;
            var v0 = 0.0; var v1 = 0.0;
            if (j < seq) {
                let base = (bh * seq + j) * 64u;
                v0 = tv[base + c0];
                v1 = tv[base + c1];
            }
            ksh[vr * 65u + c0] = v0;
            ksh[vr * 65u + c1] = v1;
        }
        workgroupBarrier();
        let j0 = kt * BC;
        let tmax = min(BC, seq - j0);
        if (tmax == 32u) {
            var a0 = vec4<f32>(0.0); var a1 = vec4<f32>(0.0);
            var b0 = vec4<f32>(0.0); var b1 = vec4<f32>(0.0);
            let sa = ra * MAX_QSEQ + j0; let sb = rb * MAX_QSEQ + j0;
            for (var t = 0u; t < 32u; t = t + 4u) {
                let pa = vec4<f32>(ssh[sa + t], ssh[sa + t + 1u], ssh[sa + t + 2u], ssh[sa + t + 3u]);
                let pb = vec4<f32>(ssh[sb + t], ssh[sb + t + 1u], ssh[sb + t + 2u], ssh[sb + t + 3u]);
                let k0 = t * 65u;
                let v0 = vec4<f32>(ksh[k0 + c0], ksh[k0 + 65u + c0], ksh[k0 + 2u * 65u + c0], ksh[k0 + 3u * 65u + c0]);
                let v1 = vec4<f32>(ksh[k0 + c1], ksh[k0 + 65u + c1], ksh[k0 + 2u * 65u + c1], ksh[k0 + 3u * 65u + c1]);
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
                acc_a0 = acc_a0 + pa * ksh[t * 65u + c0];
                acc_b0 = acc_b0 + pb * ksh[t * 65u + c0];
                acc_a1 = acc_a1 + pa * ksh[t * 65u + c1];
                acc_b1 = acc_b1 + pb * ksh[t * 65u + c1];
            }
        }
        workgroupBarrier();
    }
    acc_a0 = acc_a0 * inva; acc_a1 = acc_a1 * inva;
    acc_b0 = acc_b0 * invb; acc_b1 = acc_b1 * invb;
    let dmodel = dp.bh * 64u;
    let kpad = ((dmodel + 31u) / 32u) * 32u;
    for (var half = 0u; half < 2u; half = half + 1u) {
        let row = select(row_a, row_b, half == 1u);
        if (row < seq) {
            let a0 = select(acc_a0, acc_b0, half == 1u); let a1 = select(acc_a1, acc_b1, half == 1u);
            let base = row * kpad + bh * 64u;
            to[base + c0] = a0;
            to[base + c1] = a1;
            if (bh == 0u) { for (var z = dmodel + lane; z < kpad; z = z + 32u) { to[row * kpad + z] = 0.0; } }
        }
    }
}
