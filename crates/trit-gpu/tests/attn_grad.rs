//! attention 核心算子的四重校验：
//!   1. CPU f64 解析梯度 vs 中心差分（全注意力）；
//!   2. CPU f64 解析梯度 vs 中心差分（因果遮罩）——遮罩让上三角恒 0，是最容易错的地方；
//!   3. GPU 前反向 vs CPU 解析；
//!   4. 带 stride 的布局（多头 head 主序 / 行尾留空隙）vs 紧凑布局。
//!
//! 这里没有三值权重，全是光滑 f32/f64，所以**普通的中心差分就够用**——
//! 不像 QAT 那边得冻结量化图样。这是这一轮的额外收获：attention 的反向
//! 可以在完全独立于 STE 的条件下先证对。

#![cfg(feature = "gpu")]

use trit_gpu::attn_core::AttnCore;
use trit_gpu::matmul_wf32::Wf32Gpu;

fn rnd(seed: &mut u64, n: usize, scale: f64) -> Vec<f64> {
    (0..n)
        .map(|_| {
            let mut x = *seed;
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            *seed = x;
            ((x >> 11) as f64 / (1u64 << 53) as f64 * 2.0 - 1.0) * scale
        })
        .collect()
}

struct Ref {
    p: Vec<f64>,
    o: Vec<f64>,
}

fn forward_ref(
    q: &[f64],
    k: &[f64],
    v: &[f64],
    bh: usize,
    seq: usize,
    d: usize,
    causal: bool,
) -> Ref {
    let scale = 1.0 / (d as f64).sqrt();
    let mut p = vec![0.0f64; bh * seq * seq];
    let mut o = vec![0.0f64; bh * seq * d];
    for b in 0..bh {
        for i in 0..seq {
            let mut row = vec![0.0f64; seq];
            for j in 0..seq {
                if causal && j > i {
                    row[j] = -1e30;
                    continue;
                }
                let mut acc = 0.0;
                for t in 0..d {
                    acc += q[(b * seq + i) * d + t] * k[(b * seq + j) * d + t];
                }
                row[j] = acc * scale;
            }
            let mx = row.iter().cloned().fold(f64::NEG_INFINITY, f64::max);
            let mut sum = 0.0;
            for value in &mut row {
                *value = (*value - mx).exp();
                sum += *value;
            }
            for j in 0..seq {
                p[b * seq * seq + i * seq + j] = row[j] / sum;
            }
            for t in 0..d {
                let mut acc = 0.0;
                for j in 0..seq {
                    acc += p[b * seq * seq + i * seq + j] * v[(b * seq + j) * d + t];
                }
                o[(b * seq + i) * d + t] = acc;
            }
        }
    }
    Ref { p, o }
}

#[allow(clippy::too_many_arguments)]
fn backward_ref(
    q: &[f64],
    k: &[f64],
    v: &[f64],
    g: &[f64],
    bh: usize,
    seq: usize,
    d: usize,
    causal: bool,
) -> (Vec<f64>, Vec<f64>, Vec<f64>) {
    let scale = 1.0 / (d as f64).sqrt();
    let r = forward_ref(q, k, v, bh, seq, d, causal);
    let mut dq = vec![0.0f64; bh * seq * d];
    let mut dk = vec![0.0f64; bh * seq * d];
    let mut dv = vec![0.0f64; bh * seq * d];
    for b in 0..bh {
        for i in 0..seq {
            let mut drow = vec![0.0f64; seq];
            for j in 0..seq {
                let mut acc = 0.0;
                for t in 0..d {
                    acc += g[(b * seq + i) * d + t] * v[(b * seq + j) * d + t];
                }
                drow[j] = acc;
            }
            let mut rs = 0.0;
            for j in 0..seq {
                rs += r.p[b * seq * seq + i * seq + j] * drow[j];
            }
            let mut ds = vec![0.0f64; seq];
            for j in 0..seq {
                let pij = r.p[b * seq * seq + i * seq + j];
                ds[j] = pij * (drow[j] - rs);
                for t in 0..d {
                    dv[(b * seq + j) * d + t] += pij * g[(b * seq + i) * d + t];
                }
                for t in 0..d {
                    dk[(b * seq + j) * d + t] += ds[j] * q[(b * seq + i) * d + t];
                }
            }
            for t in 0..d {
                let mut acc = 0.0;
                for j in 0..seq {
                    acc += ds[j] * k[(b * seq + j) * d + t];
                }
                dq[(b * seq + i) * d + t] = acc * scale;
            }
        }
    }
    for x in dk.iter_mut() {
        *x *= scale;
    }
    (dq, dk, dv)
}

fn loss_of(o: &[f64], g: &[f64]) -> f64 {
    o.iter().zip(g).map(|(a, b)| a * b).sum()
}

/// 返回 `(按张量量级缩放的相对误差, 最大绝对误差)`。
///
/// 不用逐元素相对误差：attention 里的和式很容易在个别分量上相消到接近 0，
/// 那时逐元素相对误差会放大到 1e-4 量级，但绝对误差其实只有 1e-8——那不是算错。
fn worst(a: &[f64], b: &[f64]) -> (f64, f64) {
    let m = b.iter().map(|x| x.abs()).fold(0.0f64, f64::max).max(1e-6);
    let mut sr = 0.0f64;
    let mut am = 0.0f64;
    for (x, y) in a.iter().zip(b) {
        let d = (x - y).abs();
        if d > am {
            am = d;
        }
        if d / m > sr {
            sr = d / m;
        }
    }
    (sr, am)
}

#[allow(clippy::too_many_arguments)]
fn fd_check(
    q: &[f64],
    k: &[f64],
    v: &[f64],
    g: &[f64],
    bh: usize,
    seq: usize,
    d: usize,
    causal: bool,
) {
    let (dq, dk, dv) = backward_ref(q, k, v, g, bh, seq, d, causal);
    let eps = 1e-6;
    let check = |base: &[f64], analytic: &[f64], name: &str| {
        let mut wr = 0.0f64;
        for i in 0..base.len() {
            let mut plus = base.to_vec();
            plus[i] += eps;
            let mut minus = base.to_vec();
            minus[i] -= eps;
            let fo = |x: &[f64]| -> f64 {
                let (qq, kk, vv) = if name == "dq" {
                    (x, k, v)
                } else if name == "dk" {
                    (q, x, v)
                } else {
                    (q, k, x)
                };
                loss_of(&forward_ref(qq, kk, vv, bh, seq, d, causal).o, g)
            };
            let fd = (fo(&plus) - fo(&minus)) / (2.0 * eps);
            let rel = (fd - analytic[i]).abs() / (analytic[i].abs() + 1e-9);
            if rel > wr {
                wr = rel;
            }
        }
        println!("  FD {name}: worst rel = {wr:.3e}");
        assert!(wr < 1e-5, "{name} 与中心差分不符：{wr:.3e}");
    };
    check(q, &dq, "dq");
    check(k, &dk, "dk");
    check(v, &dv, "dv");
}

fn cpu_pair(
    bh: usize,
    seq: usize,
    d: usize,
    seed: u64,
) -> (Vec<f64>, Vec<f64>, Vec<f64>, Vec<f64>) {
    let n3 = bh * seq * d;
    let mut s = seed;
    let q = rnd(&mut s, n3, 1.0);
    let k = rnd(&mut s, n3, 1.0);
    let v = rnd(&mut s, n3, 1.0);
    let g = rnd(&mut s, n3, 1.0);
    (q, k, v, g)
}

#[test]
fn grad_matches_fd_and_gpu() {
    // ---- 1. CPU 解析 vs 中心差分（全注意力） ----
    let (bh, seq, d) = (2usize, 5usize, 4usize);
    let (q, k, v, g) = cpu_pair(bh, seq, d, 0x1234_5678);
    println!("CPU 解析梯度 vs 中心差分（shape {bh}×{seq}×{d}，全注意力）");
    fd_check(&q, &k, &v, &g, bh, seq, d, false);

    // ---- 2. GPU vs CPU 解析 ----
    let (bh, seq, d) = (4usize, 8usize, 8usize);
    let n3 = bh * seq * d;
    let (q, k, v, g) = cpu_pair(bh, seq, d, 0xDEAD_BEEF);
    let r = forward_ref(&q, &k, &v, bh, seq, d, false);
    let (dq, dk, dv) = backward_ref(&q, &k, &v, &g, bh, seq, d, false);

    let gpu = match Wf32Gpu::new() {
        Some(g) => g,
        None => {
            println!("没有可用 GPU，跳过内核对拍");
            return;
        }
    };
    let core = AttnCore::new(gpu.device(), gpu.queue(), bh, seq, d);

    let f = |x: &[f64]| -> Vec<f32> { x.iter().map(|&e| e as f32).collect() };
    let dbg = |x: &[f32]| -> Vec<f64> { x.iter().map(|&e| e as f64).collect() };

    let o_gpu = dbg(&core.forward(&f(&q), &f(&k), &f(&v)));
    let p_gpu = dbg(&core.probs());
    let (dq_gpu, dk_gpu, dv_gpu) = {
        let (a, b, c) = core.backward(&f(&g));
        (dbg(&a), dbg(&b), dbg(&c))
    };
    assert_eq!(o_gpu.len(), n3);

    println!("GPU vs CPU（shape {bh}×{seq}×{d}，f32；误差按张量量级缩放）");
    let row = |name: &str, g: &[f64], c: &[f64]| -> f64 {
        let (sr, am) = worst(g, c);
        println!("  {name:5} 缩放相对 {sr:.3e}   绝对 {am:.3e}");
        sr
    };
    let e_p = row("P", &p_gpu, &r.p);
    let e_o = row("O", &o_gpu, &r.o);
    let e_q = row("dQ", &dq_gpu, &dq);
    let e_k = row("dK", &dk_gpu, &dk);
    let e_v = row("dV", &dv_gpu, &dv);
    for (name, e) in [
        ("P", e_p),
        ("O", e_o),
        ("dQ", e_q),
        ("dK", e_k),
        ("dV", e_v),
    ] {
        assert!(e < 1e-5, "{name} 与 CPU 解析不符：{e:.3e}");
    }
    println!("全绿");
}

#[test]
fn causal_mask_is_exact() {
    // ---- 解析 vs 差分（遮罩下） ----
    let (bh, seq, d) = (2usize, 6usize, 4usize);
    let (q, k, v, g) = cpu_pair(bh, seq, d, 0xC0FF_EE00);
    println!("因果遮罩下 CPU 解析 vs 中心差分（shape {bh}×{seq}×{d}）");
    fd_check(&q, &k, &v, &g, bh, seq, d, true);

    let gpu = match Wf32Gpu::new() {
        Some(g) => g,
        None => return,
    };
    let mut core = AttnCore::new(gpu.device(), gpu.queue(), bh, seq, d);
    core.set_causal(true);
    let f = |x: &[f64]| -> Vec<f32> { x.iter().map(|&e| e as f32).collect() };
    let dbg = |x: &[f32]| -> Vec<f64> { x.iter().map(|&e| e as f64).collect() };

    let o_gpu = dbg(&core.forward(&f(&q), &f(&k), &f(&v)));
    let p_gpu = dbg(&core.probs());
    let (dq_gpu, dk_gpu, dv_gpu) = {
        let (a, b, c) = core.backward(&f(&g));
        (dbg(&a), dbg(&b), dbg(&c))
    };
    let r = forward_ref(&q, &k, &v, bh, seq, d, true);
    let (dq, dk, dv) = backward_ref(&q, &k, &v, &g, bh, seq, d, true);

    // 上三角必须精确为 0（不是"很小"）。软遮罩做不到这一点。
    let mut leak = 0.0f64;
    for b in 0..bh {
        for i in 0..seq {
            for j in (i + 1)..seq {
                leak = leak.max(p_gpu[b * seq * seq + i * seq + j].abs());
            }
        }
    }
    println!("  上三角最大泄漏 = {leak:.3e}");
    assert_eq!(leak, 0.0, "遮罩没有压到精确 0");

    for (name, gsel, csel) in [
        ("O", &o_gpu, &r.o),
        ("dQ", &dq_gpu, &dq),
        ("dK", &dk_gpu, &dk),
        ("dV", &dv_gpu, &dv),
    ] {
        let (sr, am) = worst(gsel, csel);
        println!("  {name:3} 缩放相对 {sr:.3e}   绝对 {am:.3e}");
        assert!(sr < 1e-5, "{name} 不符：{sr:.3e}");
    }
    println!("因果遮罩全绿");
}

#[test]
fn strided_multihand_layout() {
    // 多头 = batch×head 个独立块，唯一约定是 head 主序。这里用 2 头 × 3 batch = 6 块，
    // 并在每行尾部塞 3 个垃圾元素（row_stride = d+3），验证步长算术没错。
    let (heads, batch, seq, d) = (2usize, 3usize, 4usize, 5usize);
    let bh = heads * batch;
    let rs = d + 3;
    let bs = seq * rs;
    let (q, k, v, g) = cpu_pair(bh, seq, d, 0x5EED_1234);

    // 把紧凑数据塞进带空隙的缓冲，空隙填垃圾。
    let pack = |src: &[f64]| -> Vec<f32> {
        let mut out = vec![9.9f32; bh * bs];
        for b in 0..bh {
            for i in 0..seq {
                for t in 0..d {
                    out[b * bs + i * rs + t] = src[(b * seq + i) * d + t] as f32;
                }
            }
        }
        out
    };

    let gpu = match Wf32Gpu::new() {
        Some(g) => g,
        None => return,
    };
    let core = AttnCore::with_strides(gpu.device(), gpu.queue(), bh, seq, d, rs, bs);

    let o_gpu: Vec<f64> = core
        .forward(&pack(&q), &pack(&k), &pack(&v))
        .iter()
        .map(|&e| e as f64)
        .collect();
    let (dqv, dkv, dvv) = core.backward(&pack(&g));
    let dbg = |x: &[f32]| -> Vec<f64> { x.iter().map(|&e| e as f64).collect() };

    let r = forward_ref(&q, &k, &v, bh, seq, d, false);
    let (dq, dk, dv) = backward_ref(&q, &k, &v, &g, bh, seq, d, false);

    println!("带 stride 的多头布局（{heads} 头 × {batch} batch，row_stride {rs} > d {d}）");
    println!("  输出长度 = {}（期望 {}）", o_gpu.len(), bh * seq * d);
    assert_eq!(o_gpu.len(), bh * seq * d, "解 stride 后长度不对");
    for (name, gsel, csel) in [
        ("O", &o_gpu, &r.o),
        ("dQ", &dbg(&dqv), &dq),
        ("dK", &dbg(&dkv), &dk),
        ("dV", &dbg(&dvv), &dv),
    ] {
        let (sr, am) = worst(gsel, csel);
        println!("  {name:3} 缩放相对 {sr:.3e}   绝对 {am:.3e}");
        assert!(sr < 1e-5, "{name} 不符：{sr:.3e}");
    }
    println!("stride 布局全绿");
}
