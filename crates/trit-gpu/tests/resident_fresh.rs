//! 常驻前向复用 fresh 位平面后的语义回归：权重更新后必须重新量化。
#![cfg(feature = "gpu")]

use trit_gpu::block::Cfg;
use trit_gpu::matmul_wf32::Wf32Gpu;
use trit_gpu::train_block::{TrainCfg, Trainer};

fn close(a: &[f32], b: &[f32], name: &str) {
    assert_eq!(a.len(), b.len(), "{name} 长度");
    let scale = b.iter().map(|v| v.abs()).fold(1.0, f32::max);
    for (i, (x, y)) in a.iter().zip(b).enumerate() {
        assert!(
            x.is_finite() && y.is_finite() && (x - y).abs() <= scale * 2e-5,
            "{name}[{i}]: {x} vs {y}"
        );
    }
}

#[test]
fn infer_after_train_step_requantizes_weights() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    let cfg = Cfg {
        tokens: 7,
        d_model: 12,
        d_ff: 23,
        heads: 3,
        causal: true,
    };
    let mut tr = Trainer::new(&gpu, cfg, &TrainCfg::default(), 5).unwrap();
    let x: Vec<_> = (0..cfg.tokens * cfg.d_model)
        .map(|i| (i * 11 % 29) as f32 / 29. - 0.5)
        .collect();
    let target: Vec<_> = x.iter().rev().map(|v| v * 0.5).collect();
    let p0 = tr.params();
    let y0 = tr.block().infer(&x, &p0);
    // 第二次同权重 infer 走 fresh 复用，必须与第一次一致。
    close(&tr.block().infer(&x, &p0), &y0, "repeat infer");

    // train_step 更新权重后，直接 infer（不显式 begin_step）必须先重算位平面。
    let (loss, _) = tr.train_step(&x, &target);
    assert!(loss.is_finite());
    let p1 = tr.params();
    let got = tr.block().infer(&x, &p1);
    close(&tr.block().infer(&x, &p1), &got, "repeat infer after step");
    let want = tr.block().forward_stages(&x, &p1).0.y;
    close(&got, &want, "infer after train_step");
    assert!(
        y0.iter().zip(&got).any(|(a, b)| (a - b).abs() > 1e-5),
        "train_step 后权重应已变化"
    );
}
