//! 原生 Vulkan 常驻命令缓冲快路径回归：多输入、infer_into 复用、权重更新与 tape 回退后的再入。

#![cfg(all(feature = "gpu", not(target_arch = "wasm32")))]

use trit_gpu::{
    block::Cfg,
    matmul_wf32::Wf32Gpu,
    train_block::{TrainCfg, Trainer},
};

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
fn raw_fast_path_tracks_inputs_weights_and_into() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    let cfg = Cfg {
        tokens: 32,
        d_model: 64,
        d_ff: 128,
        heads: 4,
        causal: true,
    };
    let mut tr = Trainer::new(&gpu, cfg, &TrainCfg::default(), 23).unwrap();
    let make_x = |step: usize| -> Vec<f32> {
        (0..cfg.tokens * cfg.d_model)
            .map(|i| ((i * 13 + step * 17) % 41) as f32 / 41. - 0.5)
            .collect()
    };
    let x0 = make_x(0);
    {
        let p = tr.params();
        let b = tr.block();
        let want0 = b.forward_stages(&x0, &p).0.y;
        close(&b.infer(&x0, &p), &want0, "warm infer");
        close(&b.infer(&x0, &p), &want0, "fast infer");
        let mut reuse = Vec::with_capacity(cfg.tokens * cfg.d_model);
        let cap = reuse.capacity();
        for step in 1..4 {
            let x = make_x(step);
            let want = b.forward_stages(&x, &p).0.y;
            close(&b.infer(&x, &p), &want, "infer new input");
            b.infer_into(&x, &p, &mut reuse);
            assert_eq!(reuse.capacity(), cap, "infer_into 应复用输出容量");
            close(&reuse, &want, "infer_into new input");
        }
    }
    let (loss, _) = tr.train_step(&x0, &x0);
    assert!(loss.is_finite());
    let p2 = tr.params();
    let b = tr.block();
    let got = b.infer(&x0, &p2);
    close(
        &got,
        &b.forward_stages(&x0, &p2).0.y,
        "infer after train_step",
    );
    close(&b.forward(&x0, &p2).y, &got, "tape after step");
    close(&b.infer(&x0, &p2), &got, "infer after tape");
}
