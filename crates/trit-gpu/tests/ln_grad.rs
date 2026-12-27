//! LayerNorm 三重校验：CPU f64 解析 vs 中心差分、GPU vs CPU、以及归一化本身的恒等式。
//!
//! 三个可学/可导的入口都要验：`x`、`gain`、`beta`。其中 `beta` 的梯度最容易被写错
//! （只跟 dy 有关，和归一化无关），所以单独断言 `dbeta` 等于按列求和。

#![cfg(feature = "gpu")]

use trit_gpu::ln::LayerNorm;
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

struct Fwd {
    y: Vec<f64>,
    xh: Vec<f64>,
}

fn ln_fwd_ref(x: &[f64], gain: &[f64], bias: &[f64], rows: usize, d: usize, eps: f64) -> Fwd {
    let n = d as f64;
    let mut y = vec![0.0; rows * d];
    let mut xh = vec![0.0; rows * d];
    for r in 0..rows {
        let base = r * d;
        let mu = x[base..base + d].iter().sum::<f64>() / n;
        let var = x[base..base + d]
            .iter()
            .map(|v| (v - mu) * (v - mu))
            .sum::<f64>()
            / n;
        let rstd = 1.0 / (var + eps).sqrt();
        for i in 0..d {
            let t = (x[base + i] - mu) * rstd;
            xh[base + i] = t;
            y[base + i] = t * gain[i] + bias[i];
        }
    }
    Fwd { y, xh }
}

fn ln_bwd_ref(
    x: &[f64],
    gain: &[f64],
    dy: &[f64],
    rows: usize,
    d: usize,
    eps: f64,
) -> (Vec<f64>, Vec<f64>, Vec<f64>) {
    let n = d as f64;
    let f = ln_fwd_ref(x, gain, &vec![0.0; d], rows, d, eps);
    let mut dx = vec![0.0; rows * d];
    let mut dgamma = vec![0.0; d];
    let mut dbeta = vec![0.0; d];
    for r in 0..rows {
        let base = r * d;
        let mu = x[base..base + d].iter().sum::<f64>() / n;
        let var = x[base..base + d]
            .iter()
            .map(|v| (v - mu) * (v - mu))
            .sum::<f64>()
            / n;
        let rstd = 1.0 / (var + eps).sqrt();
        let mut s1 = 0.0;
        let mut s2 = 0.0;
        for i in 0..d {
            let dxh = dy[base + i] * gain[i];
            s1 += dxh;
            s2 += dxh * f.xh[base + i];
        }
        let dvar = -0.5 * s2 * rstd * rstd;
        let dmu = -rstd * s1;
        for i in 0..d {
            let dxh = dy[base + i] * gain[i];
            dx[base + i] = dxh * rstd + dvar * 2.0 * f.xh[base + i] / (n * rstd) + dmu / n;
            dgamma[i] += dy[base + i] * f.xh[base + i];
            dbeta[i] += dy[base + i];
        }
    }
    (dx, dgamma, dbeta)
}

fn worst(a: &[f64], b: &[f64]) -> (f64, f64) {
    let m = b.iter().map(|x| x.abs()).fold(0.0f64, f64::max).max(1e-6);
    let mut sr = 0.0f64;
    let mut am = 0.0f64;
    for (x, y) in a.iter().zip(b) {
        let t = (x - y).abs();
        if t > am {
            am = t;
        }
        if t / m > sr {
            sr = t / m;
        }
    }
    (sr, am)
}

fn loss_of(y: &[f64], g: &[f64]) -> f64 {
    y.iter().zip(g).map(|(a, b)| a * b).sum()
}

#[test]
fn ln_grad_is_correct() {
    let eps = 1e-5;
    let (rows, d) = (4usize, 5usize);
    let mut s = 0xF00D_1234u64;
    let x = rnd(&mut s, rows * d, 1.5);
    let gain = rnd(&mut s, d, 0.8);
    let bias = rnd(&mut s, d, 0.3);
    let g = rnd(&mut s, rows * d, 1.0);

    let (dx, dgamma, dbeta) = ln_bwd_ref(&x, &gain, &g, rows, d, eps);

    // ---- 1. CPU 解析 vs 中心差分 ----
    let h = 1e-6;
    let check_x = {
        let mut worst_rel = 0.0f64;
        for i in 0..x.len() {
            let mut p = x.clone();
            p[i] += h;
            let mut m = x.clone();
            m[i] -= h;
            let fd = (loss_of(&ln_fwd_ref(&p, &gain, &bias, rows, d, eps).y, &g)
                - loss_of(&ln_fwd_ref(&m, &gain, &bias, rows, d, eps).y, &g))
                / (2.0 * h);
            let rel = (fd - dx[i]).abs() / (dx[i].abs() + 1e-9);
            if rel > worst_rel {
                worst_rel = rel;
            }
        }
        worst_rel
    };
    let check_param = |which: &str, analytic: &[f64]| -> f64 {
        let mut wr = 0.0f64;
        for i in 0..d {
            let mut gp = gain.clone();
            let mut bp = bias.clone();
            let mut gm = gain.clone();
            let mut bm = bias.clone();
            if which == "gain" {
                gp[i] += h;
                gm[i] -= h;
            } else {
                bp[i] += h;
                bm[i] -= h;
            }
            let fp = loss_of(&ln_fwd_ref(&x, &gp, &bp, rows, d, eps).y, &g);
            let fm = loss_of(&ln_fwd_ref(&x, &gm, &bm, rows, d, eps).y, &g);
            let fd = (fp - fm) / (2.0 * h);
            let rel = (fd - analytic[i]).abs() / (analytic[i].abs() + 1e-9);
            if rel > wr {
                wr = rel;
            }
        }
        wr
    };
    println!("LayerNorm CPU 解析 vs 中心差分（{rows}×{d}）");
    println!("  dx     worst rel = {check_x:.3e}");
    let wg = check_param("gain", &dgamma);
    let wb = check_param("beta", &dbeta);
    println!("  dgamma worst rel = {wg:.3e}");
    println!("  dbeta  worst rel = {wb:.3e}");
    assert!(check_x < 1e-5, "dx 与差分不符：{check_x:.3e}");
    assert!(wg < 1e-5, "dgamma 与差分不符：{wg:.3e}");
    assert!(wb < 1e-5, "dbeta 与差分不符：{wb:.3e}");

    // ---- 2. GPU vs CPU ----
    let gpu = match Wf32Gpu::new() {
        Some(g) => g,
        None => {
            println!("没有可用 GPU，跳过内核对拍");
            return;
        }
    };
    let ln = LayerNorm::new(gpu.device(), gpu.queue(), rows, d);
    let f = |v: &[f64]| -> Vec<f32> { v.iter().map(|&e| e as f32).collect() };
    let dbg = |v: &[f32]| -> Vec<f64> { v.iter().map(|&e| e as f64).collect() };

    let y_gpu = dbg(&ln.forward(&f(&x), &f(&gain), &f(&bias)));
    let xh_gpu = dbg(&ln.normed());
    let (dx_gpu, dg_gpu, db_gpu) = {
        let (a, b, c) = ln.backward(&f(&g));
        (dbg(&a), dbg(&b), dbg(&c))
    };
    let r = ln_fwd_ref(&x, &gain, &bias, rows, d, eps);

    let (e_y, _) = worst(&y_gpu, &r.y);
    let (e_xh, _) = worst(&xh_gpu, &r.xh);
    let (e_dx, _) = worst(&dx_gpu, &dx);
    let (e_dg, _) = worst(&dg_gpu, &dgamma);
    let (e_db, _) = worst(&db_gpu, &dbeta);
    println!("GPU vs CPU（f32，按张量量级缩放）");
    println!(
        "  y  {e_y:.3e}   xh {e_xh:.3e}   dx {e_dx:.3e}   dgamma {e_dg:.3e}   dbeta {e_db:.3e}"
    );
    for (name, e) in [
        ("y", e_y),
        ("xh", e_xh),
        ("dx", e_dx),
        ("dgamma", e_dg),
        ("dbeta", e_db),
    ] {
        assert!(e < 1e-5, "{name} 与 CPU 不符：{e:.3e}");
    }

    // ---- 3. 归一化的恒等式：每行 mean ≈ 0、var ≈ 1 ----
    let mut mx_mean = 0.0f64;
    let mut mx_var = 0.0f64;
    for r_i in 0..rows {
        let row = &xh_gpu[r_i * d..r_i * d + d];
        let mu = row.iter().sum::<f64>() / d as f64;
        let var = row.iter().map(|v| (v - mu) * (v - mu)).sum::<f64>() / d as f64;
        mx_mean = mx_mean.max(mu.abs());
        mx_var = mx_var.max((var - 1.0).abs());
    }
    println!("  每行 |mean| 最大 {mx_mean:.3e}   |var−1| 最大 {mx_var:.3e}");
    assert!(mx_mean < 1e-6 && mx_var < 1e-4, "归一化恒等式不成立");

    // ---- 4. 更大形状跑一遍，确认没有随行数变化的错 ----
    let (rows2, d2) = (32usize, 32usize);
    let mut s2 = 0x0BAD_5EEDu64;
    let x2 = rnd(&mut s2, rows2 * d2, 1.5);
    let g2 = rnd(&mut s2, d2, 0.8);
    let b2 = rnd(&mut s2, d2, 0.3);
    let dy2 = rnd(&mut s2, rows2 * d2, 1.0);
    let ln2 = LayerNorm::new(gpu.device(), gpu.queue(), rows2, d2);
    let y2 = dbg(&ln2.forward(&f(&x2), &f(&g2), &f(&b2)));
    let (dx2, dg2, db2) = {
        let (a, b, c) = ln2.backward(&f(&dy2));
        (dbg(&a), dbg(&b), dbg(&c))
    };
    let r2 = ln_fwd_ref(&x2, &g2, &b2, rows2, d2, eps);
    let (dxr, dgr, dbr) = ln_bwd_ref(&x2, &g2, &dy2, rows2, d2, eps);
    let (a1, _) = worst(&y2, &r2.y);
    let (a2, _) = worst(&dx2, &dxr);
    let (a3, _) = worst(&dg2, &dgr);
    let (a4, _) = worst(&db2, &dbr);
    println!("更大形状 {rows2}×{d2}：y {a1:.3e}  dx {a2:.3e}  dgamma {a3:.3e}  dbeta {a4:.3e}");
    for (name, e) in [("y", a1), ("dx", a2), ("dgamma", a3), ("dbeta", a4)] {
        assert!(e < 1e-4, "{name} 在大形状上不符：{e:.3e}");
    }
    println!("LayerNorm 全绿");
}
