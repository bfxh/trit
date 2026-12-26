use super::*;
use std::time::Instant;

#[test]
#[ignore = "GPU latency benchmark"]
fn timings() {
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
    let mut times = [[0.; 31]; 3];
    for round in 0..34 {
        for j in 0..3 {
            let mode = (round + j) % 3;
            let start = Instant::now();
            let out = match mode {
                0 => b.forward_stages(&x, &p).0.y,
                1 => b.forward(&x, &p).y,
                _ => b.infer(&x, &p),
            };
            if round >= 3 {
                times[mode][round - 3] = start.elapsed().as_secs_f64() * 1000.;
            }
            close(&out, &want, "y");
        }
    }
    for (name, mut v) in ["reference", "with tape", "infer"].into_iter().zip(times) {
        v.sort_by(f64::total_cmp);
        println!("{name}: median {:.3} ms, p95 {:.3} ms", v[15], v[29]);
    }
}

#[test]
#[ignore = "resident training throughput, including loss drain"]
fn training_timings() {
    let gpu = Wf32Gpu::new().expect("GPU benchmark requires an adapter");
    for (t, d, f) in [(16, 64, 128), (128, 512, 1376)] {
        let cfg = Cfg {
            tokens: t,
            d_model: d,
            d_ff: f,
            heads: 8,
            causal: true,
        };
        let x: Vec<_> = (0..t * d)
            .map(|i| ((i * 37 % 101) as f32 - 50.) * 0.001)
            .collect();
        let y: Vec<_> = x.iter().rev().copied().collect();
        for depth in [0, 1, 4] {
            let mut tr = Trainer::new(&gpu, cfg, &TrainCfg::default(), 7).unwrap();
            let mut times = Vec::new();
            let mut win = (depth > 0).then(|| tr.training_window(depth));
            if let Some(w) = win.as_mut() {
                for round in 0..10 {
                    let now = Instant::now();
                    for _ in 0..12 {
                        if !w.try_submit(&x, &y) {
                            assert!(w.wait_read().is_finite());
                            assert!(w.try_submit(&x, &y));
                        }
                    }
                    while w.pending() > 0 {
                        assert!(w.wait_read().is_finite());
                    }
                    if round > 0 {
                        times.push(now.elapsed().as_secs_f64() * 1e3 / 12.);
                    }
                }
            } else {
                drop(win);
                for round in 0..10 {
                    let now = Instant::now();
                    for _ in 0..12 {
                        assert!(tr.train_step(&x, &y).0.is_finite());
                    }
                    tr.wait_update();
                    if round > 0 {
                        times.push(now.elapsed().as_secs_f64() * 1e3 / 12.);
                    }
                }
            }
            times.sort_by(f64::total_cmp);
            println!(
                "T={t} D={d} F={f} depth={depth}: median {:.3} ms/step, range {:.3}..{:.3}",
                times[4], times[0], times[8]
            );
        }
    }
}
