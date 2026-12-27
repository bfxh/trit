//! LayerNorm + 投影激活打包融合（`LnProjPack`）与 `LayerNorm::forward` 对拍。
#![cfg(feature = "gpu")]

use std::time::Instant;
use trit_gpu::ln::LayerNorm;
use trit_gpu::ln_proj::LnProjPack;
use trit_gpu::matmul_wf32::Wf32Gpu;
use trit_gpu::matmul_wf32_plan::{Wf32Kernel, Wf32Plan};
use trit_gpu::pack_rows;

fn rand_vec(n: usize, seed: usize, amp: f32) -> Vec<f32> {
    (0..n)
        .map(|i| {
            let h = (i * 29 + seed * 17) % 47;
            (h as f32 / 47.0 - 0.5) * amp
        })
        .collect()
}

fn assert_close(got: &[f32], want: &[f32], ctx: &str) {
    assert_eq!(got.len(), want.len(), "{ctx} 长度");
    let scale = want.iter().map(|v| v.abs()).fold(1.0f32, f32::max);
    for (i, (g, w)) in got.iter().zip(want).enumerate() {
        assert!(
            g.is_finite() && (g - w).abs() <= scale * 2e-5,
            "{ctx} i={i} got={g} want={w}"
        );
    }
}

#[test]
fn ln_proj_matches_layernorm_and_pads_zero() {
    let Some(gpu) = Wf32Gpu::new() else {
        eprintln!("无 GPU adapter，跳过");
        return;
    };
    for (rows, d) in [(1usize, 1usize), (5, 12), (7, 33), (3, 64), (2, 100)] {
        let x = rand_vec(rows * d, rows + d, 2.0);
        let gain = rand_vec(d, 3, 1.0);
        let bias = rand_vec(d, 4, 0.2);
        let ln = LayerNorm::new(gpu.device(), gpu.queue(), rows, d);
        let want_y = ln.forward(&x, &gain, &bias);
        let pack = LnProjPack::new(&gpu, rows, d);
        let kpad = pack.kpad();
        assert_eq!(kpad, d.div_ceil(32) * 32);
        pack.upload(&x, &gain, &bias);
        let (y, bcol) = pack.run();
        assert_close(&y, &want_y, &format!("ln rows={rows} d={d}"));
        assert_eq!(bcol.len(), rows * kpad);
        for r in 0..rows {
            assert_close(
                &bcol[r * kpad..r * kpad + d],
                &want_y[r * d..(r + 1) * d],
                &format!("bcol row {r} rows={rows} d={d}"),
            );
            for c in d..kpad {
                assert_eq!(bcol[r * kpad + c], 0.0, "bcol 补零 r={r} c={c}");
            }
        }
    }
}

#[test]
fn packed_ln_output_feeds_wf32_projection() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    let (rows, d, out_dim) = (6usize, 40usize, 9usize);
    let x = rand_vec(rows * d, 5, 2.0);
    let gain = rand_vec(d, 6, 1.0);
    let bias = rand_vec(d, 7, 0.1);
    let w: Vec<i32> = (0..out_dim * d)
        .map(|i| ((i * 5 + 1) % 3) as i32 - 1)
        .collect();
    let pack = LnProjPack::new(&gpu, rows, d);
    pack.upload(&x, &gain, &bias);
    let (y, bcol) = pack.run();
    assert_eq!(bcol.len(), rows * pack.kpad());
    let (ap, an) = pack_rows(&w, d);
    let plan = Wf32Plan::new(&gpu, out_dim, rows, d, &ap, &an, &bcol);
    let got = plan.run(Some(Wf32Kernel::Scalar));
    let mut want = vec![0f32; out_dim * rows];
    for r in 0..out_dim {
        for c in 0..rows {
            want[r * rows + c] = (0..d).map(|kk| w[r * d + kk] as f32 * y[c * d + kk]).sum();
        }
    }
    assert_close(&got, &want, "ln→wf32 projection");
}

fn best_ms(reps: usize, mut f: impl FnMut()) -> f64 {
    f();
    let mut best = f64::INFINITY;
    for _ in 0..reps {
        let t0 = Instant::now();
        f();
        best = best.min(t0.elapsed().as_secs_f64() * 1e3);
    }
    best
}

#[test]
fn ln_proj_speed_vs_separate_layernorm() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    let (rows, d) = (512usize, 128usize);
    let x = rand_vec(rows * d, 9, 2.0);
    let gain = rand_vec(d, 10, 1.0);
    let bias = rand_vec(d, 11, 0.1);
    let ln = LayerNorm::new(gpu.device(), gpu.queue(), rows, d);
    let pack = LnProjPack::new(&gpu, rows, d);
    pack.upload(&x, &gain, &bias);
    let (y1, b1) = pack.run();
    let y2 = ln.forward(&x, &gain, &bias);
    assert_close(&y1, &y2, "bench y");
    let t_ln = best_ms(5, || {
        let y = ln.forward(&x, &gain, &bias);
        assert_eq!(y.len(), rows * d);
    });
    let t_pack = best_ms(5, || {
        let (y, b) = pack.run();
        assert_eq!(y.len(), rows * d);
        assert_eq!(b.len(), rows * pack.kpad());
    });
    println!(
        "LN rows={rows} d={d} | LayerNorm::forward {t_ln:.3} ms | LnProjPack (LN+打包) {t_pack:.3} ms | bcol[0]={}",
        b1[0]
    );
    assert!(t_ln > 0.0 && t_pack > 0.0);
}
