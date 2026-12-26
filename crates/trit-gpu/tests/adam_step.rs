//! Adam 更新器的验收。
//!
//! 两路各管一件事：
//! 1. `matches_pytorch_formulation`——逐位对上独立参考（PyTorch 的写法：
//!    `step_size = lr/(1-b1^t)`、`denom = sqrt(v)/sqrt(1-b2^t) + eps`），
//!    连 `m`/`v` 一起比，五步，步数跨过 1 让偏置修正真的发挥作用；
//! 2. `descends_on_quadratic`——真去最小化 `0.5*Σ(w-t)^2`，看 loss 掉几个量级，
//!    证明更新方向没搞反、学习率没被吃掉。

#![cfg(feature = "gpu")]

use trit_gpu::adam::Adam;
use trit_gpu::matmul_wf32::Wf32Gpu;

fn rnd(seed: &mut u64, n: usize, scale: f32) -> Vec<f32> {
    (0..n)
        .map(|_| {
            let mut x = *seed;
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            *seed = x;
            ((x >> 11) as f64 / (1u64 << 53) as f64 * 2.0 - 1.0) as f32 * scale
        })
        .collect()
}

fn rel_peak(a: &[f32], b: &[f64]) -> f64 {
    let m = b.iter().map(|x| x.abs()).fold(0.0f64, f64::max).max(1e-12);
    let mut w = 0.0f64;
    for (x, y) in a.iter().zip(b) {
        let d = (*x as f64 - y).abs();
        if d / m > w {
            w = d / m;
        }
    }
    w
}

#[test]
fn matches_pytorch_formulation() {
    let n = 1000usize; // 故意不是 256 的倍数，验越界保护
    let mut s = 0xADA9_1234u64;
    let w0 = rnd(&mut s, n, 1.0);
    let grads: Vec<Vec<f32>> = (0..5).map(|_| rnd(&mut s, n, 0.5)).collect();

    let lr = 3e-3f32;
    let b1 = 0.9f32;
    let b2 = 0.999f32;
    let eps = 1e-8f32;
    let wd = 0.01f32;

    let gpu = match Wf32Gpu::new() {
        Some(g) => g,
        None => {
            println!("没有可用 GPU，跳过");
            return;
        }
    };
    let mut opt = match Adam::new(gpu.device(), gpu.queue(), n, lr, b1, b2, eps, wd) {
        Some(o) => o,
        None => return,
    };

    // 独立参考：PyTorch AdamW 的原式
    let (lf, b1f, b2f, epsf, wdf) = (lr as f64, b1 as f64, b2 as f64, eps as f64, wd as f64);
    let mut wr: Vec<f64> = w0.iter().map(|&e| e as f64).collect();
    let mut mr = vec![0.0f64; n];
    let mut vr = vec![0.0f64; n];

    let mut w = w0.clone();
    for (step, g) in grads.iter().enumerate() {
        w = opt.step(&w, g);

        let t = (step + 1) as f64;
        let bc1 = 1.0 - b1f.powf(t);
        let bc2 = 1.0 - b2f.powf(t);
        let step_size = lf / bc1;
        let bc2_sqrt = bc2.sqrt();
        for i in 0..n {
            let gi = g[i] as f64;
            mr[i] = b1f * mr[i] + (1.0 - b1f) * gi;
            vr[i] = b2f * vr[i] + (1.0 - b2f) * gi * gi;
            let denom = vr[i].sqrt() / bc2_sqrt + epsf;
            wr[i] = wr[i] * (1.0 - lf * wdf) - step_size * mr[i] / denom;
        }

        let e_w = rel_peak(&w, &wr);
        let e_m = rel_peak(&opt.read_m(), &mr);
        let e_v = rel_peak(&opt.read_v(), &vr);
        println!("step {}: w {e_w:.3e}  m {e_m:.3e}  v {e_v:.3e}", step + 1);
        assert!(e_w < 2e-6, "第 {} 步 w 不符：{e_w:.3e}", step + 1);
        assert!(e_m < 2e-6, "第 {} 步 m 不符：{e_m:.3e}", step + 1);
        assert!(e_v < 2e-6, "第 {} 步 v 不符：{e_v:.3e}", step + 1);
    }
    assert_eq!(opt.step_count(), 5);
}

#[test]
fn descends_on_quadratic() {
    let n = 4096usize;
    let mut s = 0x5555_AAAAu64;
    let target = rnd(&mut s, n, 2.0);
    let mut w = vec![0.0f32; n];

    let gpu = match Wf32Gpu::new() {
        Some(g) => g,
        None => {
            println!("没有可用 GPU，跳过");
            return;
        }
    };
    let mut opt = match Adam::new(gpu.device(), gpu.queue(), n, 0.02, 0.9, 0.999, 1e-8, 0.0) {
        Some(o) => o,
        None => return,
    };

    let loss = |w: &[f32]| -> f64 {
        0.5 * w
            .iter()
            .zip(&target)
            .map(|(a, b)| {
                let d = *a as f64 - *b as f64;
                d * d
            })
            .sum::<f64>()
    };

    let l0 = loss(&w);
    for _ in 0..200 {
        let g: Vec<f32> = w.iter().zip(&target).map(|(a, b)| a - b).collect();
        w = opt.step(&w, &g);
    }
    let l1 = loss(&w);
    println!("二次目标：{l0:.6e} -> {l1:.6e}，降了 {:.1} 倍", l0 / l1);
    assert!(l1 < l0 * 1e-4, "没降下来：{l0:.3e} -> {l1:.3e}");
}
