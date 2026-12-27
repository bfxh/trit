#![cfg(all(feature = "gpu", not(target_arch = "wasm32")))]
use std::time::Instant;
use trit_gpu::{
    block::Cfg,
    matmul_wf32::Wf32Gpu,
    train_block::{TrainCfg, Trainer},
};

fn close(a: &[f32], b: &[f32], name: &str) {
    assert_eq!(a.len(), b.len());
    let scale = b.iter().map(|v| v.abs()).fold(1.0, f32::max);
    for (i, (x, y)) in a.iter().zip(b).enumerate() {
        assert!(
            x.is_finite() && y.is_finite() && (x - y).abs() <= scale * 2e-5,
            "{name}[{i}]: {x} vs {y}"
        );
    }
}

#[test]
fn infer_into_reuses_output_and_tracks_inputs() {
    let Some(gpu) = Wf32Gpu::new() else { return };
    for (t, d, f, h, causal) in [(7, 12, 23, 3, true), (17, 64, 97, 4, false)] {
        let cfg = Cfg {
            tokens: t,
            d_model: d,
            d_ff: f,
            heads: h,
            causal,
        };
        let tr = Trainer::new(&gpu, cfg, &TrainCfg::default(), 17).unwrap();
        let p = tr.params();
        let b = tr.block();
        let mut reuse = Vec::with_capacity(t * d);
        let cap = reuse.capacity();
        for step in 0..3 {
            let x: Vec<_> = (0..t * d)
                .map(|i| ((i * 7 + step * 13) % 31) as f32 / 31. - 0.5)
                .collect();
            let got = b.infer(&x, &p);
            b.infer_into(&x, &p, &mut reuse);
            assert_eq!(reuse.capacity(), cap, "infer_into must reuse output buffer");
            close(&reuse, &got, "infer_into");
            close(&got, &b.forward_stages(&x, &p).0.y, "infer");
        }
    }
}

#[test]
#[ignore = "GPU latency benchmark"]
fn infer_into_timings() {
    let gpu = Wf32Gpu::new().unwrap();
    let cfg = Cfg {
        tokens: 128,
        d_model: 512,
        d_ff: 1376,
        heads: 8,
        causal: true,
    };
    let tr = Trainer::new(&gpu, cfg, &TrainCfg::default(), 7).unwrap();
    let x: Vec<_> = (0..cfg.tokens * cfg.d_model)
        .map(|i| ((i * 37 % 101) as f32 - 50.) * 0.001)
        .collect();
    let p = tr.params();
    let b = tr.block();
    let want = b.forward_stages(&x, &p).0.y;
    let mut reuse = Vec::with_capacity(cfg.tokens * cfg.d_model);
    let mut times = [[0.; 31]; 2];
    for round in 0..34 {
        // 与 canonical timings 同等的堆/分配扰动，避免纯热循环下 Vec 复用掩盖分配开销。
        let _ref = b.forward_stages(&x, &p).0.y;
        let _tape = b.forward(&x, &p).y;
        for j in 0..2 {
            let mode = (round + j) % 2;
            let start = Instant::now();
            if mode == 0 {
                let out = b.infer(&x, &p);
                if round >= 3 {
                    times[0][round - 3] = start.elapsed().as_secs_f64() * 1000.;
                }
                close(&out, &want, "y");
            } else {
                b.infer_into(&x, &p, &mut reuse);
                if round >= 3 {
                    times[1][round - 3] = start.elapsed().as_secs_f64() * 1000.;
                }
                close(&reuse, &want, "y");
            }
        }
    }
    for (name, mut v) in ["infer (fresh Vec)", "infer_into"].into_iter().zip(times) {
        v.sort_by(f64::total_cmp);
        println!("{name}: median {:.3} ms, p95 {:.3} ms", v[15], v[29]);
    }
}
