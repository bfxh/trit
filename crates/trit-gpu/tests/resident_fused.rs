//! 常驻前向图接入融合内核（LnProjPack + FusedAttn）后的真机回归。
//!
//! 大形状（T=128, D=512, F=1376, H=8）曾暴露 `attn_fused.wgsl` 的共享内存竞态：
//! `red[0]` 读完 `mx` 后没有 barrier 就被下一阶段覆写，workgroup 调度错拍时产生 NaN。
//! 这里锁住该回归：resident 融合前向必须与主机分段参考逐元素一致且全部有限。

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
fn resident_fused_matches_host_reference_at_large_shape() {
    let Some(gpu) = Wf32Gpu::new() else {
        println!("没有可用 GPU，跳过");
        return;
    };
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
    assert!(want.iter().all(|v| v.is_finite()));
    // 连续多轮：共享内存竞态只在 workgroup 调度错拍时偶发，重复跑更稳。
    for round in 0..4 {
        let got = b.forward(&x, &p).y;
        close(&got, &want, &format!("forward r{round}"));
        let inf = b.infer(&x, &p);
        close(&inf, &want, &format!("infer r{round}"));
    }
}
