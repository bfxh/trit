// 推理专用 attention：读取 QKV 桥接好的头主序缓冲，跳过 P 落盘与 attn.o 中转，
// 直接按 O 投影输入布局 [T][kpad] 写出。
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

const BR: u32 = 8u;
const BC: u32 = 32u;
const KSTRIDE: u32 = 65u;
const MAX_QSEQ: u32 = 128u;
const MAX_QD: u32 = 64u;

var<workgroup> qsh: array<f32, 512>;
var<workgroup> ksh: array<f32, 2080>;
var<workgroup> ssh: array<f32, 1024>;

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
    let row = row0 + r;
    // Q tile：头主序 [bh][seq][d] 合并读。
    for (var t = 0u; t < 2u; t = t + 1u) {
        let idx = lid * 2u + t;
        let qr = idx / MAX_QD; let qc = idx % MAX_QD;
        var val = 0.0;
        if (row0 + qr < seq && qc < d) {
            val = tq[qidx(bh, row0 + qr, qc)];
        }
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
                if (lane < d) {
                    v0 = tk[qidx(bh, j, lane)];
                }
                if (lane + 32u < d) {
                    v1 = tk[qidx(bh, j, lane + 32u)];
                }
            }
            ksh[kr * KSTRIDE + lane] = v0;
            ksh[kr * KSTRIDE + lane + 32u] = v1;
        }
        workgroupBarrier();
        let j = kt * BC + lane;
        if (row < seq && j < seq) {
            var acc = 0.0;
            let qbase = r * MAX_QD; let kbase = lane * KSTRIDE;
            if (d == 64u) {
                // d=64 热点：vec4 四路累加打断依赖链，共享内存仍按 65 步长无 bank 冲突。
                var a = vec4<f32>(0.0);
                for (var dt = 0u; dt < 64u; dt = dt + 4u) {
                    a = a + vec4<f32>(qsh[qbase + dt], qsh[qbase + dt + 1u], qsh[qbase + dt + 2u], qsh[qbase + dt + 3u])
                        * vec4<f32>(ksh[kbase + dt], ksh[kbase + dt + 1u], ksh[kbase + dt + 2u], ksh[kbase + dt + 3u]);
                }
                acc = (a.x + a.y) + (a.z + a.w);
            } else {
                for (var dt = 0u; dt < d; dt = dt + 1u) {
                    acc = acc + qsh[qbase + dt] * ksh[kbase + dt];
                }
            }
            var s = acc * dp.scale;
            if (dp.causal == 1u && j > row) {
                s = -1e30;
            }
            ssh[r * MAX_QSEQ + j] = s;
        }
        workgroupBarrier();
    }

    let jend = min(seq, nrun * BC);
    var lmax = -1e30;
    if (row < seq) {
        for (var j = lane; j < jend; j = j + BC) {
            lmax = max(lmax, ssh[r * MAX_QSEQ + j]);
        }
    }
    qsh[r * BC + lane] = lmax;
    workgroupBarrier();
    for (var stride = 16u; stride >= 1u; stride = stride >> 1u) {
        if (lane < stride) {
            qsh[r * BC + lane] = max(qsh[r * BC + lane], qsh[r * BC + lane + stride]);
        }
        workgroupBarrier();
    }
    let mx = qsh[r * BC];
    workgroupBarrier();
    var lsum = 0.0;
    if (row < seq) {
        for (var j = lane; j < jend; j = j + BC) {
            let e = exp(ssh[r * MAX_QSEQ + j] - mx);
            ssh[r * MAX_QSEQ + j] = e;
            lsum = lsum + e;
        }
    }
    qsh[r * BC + lane] = lsum;
    workgroupBarrier();
    for (var stride = 16u; stride >= 1u; stride = stride >> 1u) {
        if (lane < stride) {
            qsh[r * BC + lane] = qsh[r * BC + lane] + qsh[r * BC + lane + stride];
        }
        workgroupBarrier();
    }
    let inv = 1.0 / qsh[r * BC];
    // 归一化 P 只留在共享内存；推理不消费 P，不写全局。
    if (row < seq) {
        for (var j = lane; j < jend; j = j + BC) {
            ssh[r * MAX_QSEQ + j] = ssh[r * MAX_QSEQ + j] * inv;
        }
    }
    workgroupBarrier();
    // O = P·V：V 按 32 行 tile 载入 ksh，线程 (r, lane) 负责两列。
    let c0 = lane; let c1 = lane + 32u;
    var acc0 = 0.0; var acc1 = 0.0;
    for (var kt = 0u; kt < nrun; kt = kt + 1u) {
        for (var t = 0u; t < 4u; t = t + 1u) {
            let vr = r + t * 8u; let j = kt * BC + vr;
            var v0 = 0.0; var v1 = 0.0;
            if (j < seq) {
                if (c0 < d) {
                    v0 = tv[qidx(bh, j, c0)];
                }
                if (c1 < d) {
                    v1 = tv[qidx(bh, j, c1)];
                }
            }
            ksh[vr * MAX_QD + c0] = v0;
            ksh[vr * MAX_QD + c1] = v1;
        }
        workgroupBarrier();
        let j0 = kt * BC;
        let tmax = min(BC, seq - j0);
        if (d == 64u && tmax == 32u) {
            var a0 = vec4<f32>(0.0); var a1 = vec4<f32>(0.0);
            let sb = r * MAX_QSEQ + j0;
            for (var t = 0u; t < 32u; t = t + 4u) {
                let p = vec4<f32>(ssh[sb + t], ssh[sb + t + 1u], ssh[sb + t + 2u], ssh[sb + t + 3u]);
                let k0 = t * MAX_QD;
                a0 = a0 + p * vec4<f32>(ksh[k0 + c0], ksh[k0 + MAX_QD + c0], ksh[k0 + 2u * MAX_QD + c0], ksh[k0 + 3u * MAX_QD + c0]);
                a1 = a1 + p * vec4<f32>(ksh[k0 + c1], ksh[k0 + MAX_QD + c1], ksh[k0 + 2u * MAX_QD + c1], ksh[k0 + 3u * MAX_QD + c1]);
            }
            acc0 = acc0 + ((a0.x + a0.y) + (a0.z + a0.w));
            acc1 = acc1 + ((a1.x + a1.y) + (a1.z + a1.w));
        } else {
            for (var t = 0u; t < tmax; t = t + 1u) {
                let pv = ssh[r * MAX_QSEQ + j0 + t];
                if (c0 < d) {
                    acc0 = acc0 + pv * ksh[t * MAX_QD + c0];
                }
                if (c1 < d) {
                    acc1 = acc1 + pv * ksh[t * MAX_QD + c1];
                }
            }
        }
        workgroupBarrier();
    }
    let dmodel = dp.bh * d;
    let kpad = ((dmodel + 31u) / 32u) * 32u;
    if (row < seq) {
        let base = row * kpad + bh * d;
        if (c0 < d) { to[base + c0] = acc0; }
        if (c1 < d) { to[base + c1] = acc1; }
        if (bh == 0u) {
            for (var z = dmodel + lane; z < kpad; z = z + 32u) {
                to[row * kpad + z] = 0.0;
            }
        }
    }
}