#![cfg(all(feature = "gpu", not(target_arch = "wasm32")))]
use trit_gpu::{
    block::Cfg,
    matmul_wf32::Wf32Gpu,
    train_block::{TrainCfg, Trainer},
};

#[test]
fn infer_tracks_each_new_input() {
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
        for step in 0..3 {
            let x: Vec<_> = (0..t * d)
                .map(|i| ((i * 7 + step * 13) % 31) as f32 / 31. - 0.5)
                .collect();
            let got = b.infer(&x, &p);
            let want = b.forward_stages(&x, &p).0.y;
            let scale = want.iter().map(|v| v.abs()).fold(1.0, f32::max);
            for (i, (g, w)) in got.iter().zip(&want).enumerate() {
                assert!(
                    g.is_finite() && (g - w).abs() <= scale * 2e-5,
                    "step {step} y[{i}]: {g} vs {w}"
                );
            }
        }
    }
}
