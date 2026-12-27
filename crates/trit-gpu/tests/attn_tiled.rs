//! 分块融合 attention 前向（seq ≤ 128 && d ≤ 64 快路径 + d > 64 回退）的边界对拍。
#![cfg(feature = "gpu")]

use trit_gpu::attn_core::AttnCore;
use trit_gpu::attn_fused::{FusedAttn, FusedAttnConfig, FusedForward};
use trit_gpu::matmul_wf32::Wf32Gpu;

fn rand_vec(n: usize, seed: u32, amp: f32) -> Vec<f32> {
    let mut s = seed.wrapping_mul(2654435761).wrapping_add(1);
    (0..n)
        .map(|_| {
            s = s.wrapping_mul(1664525).wrapping_add(1013904223);
            (s >> 8) as f32 / 16777216.0 * 2.0 * amp - amp
        })
        .collect()
}

fn close(a: &[f32], b: &[f32], name: &str) {
    assert_eq!(a.len(), b.len(), "{name} 长度");
    let scale = b.iter().map(|v| v.abs()).fold(1.0, f32::max);
    for (i, (x, y)) in a.iter().zip(b).enumerate() {
        assert!(
            x.is_finite() && y.is_finite() && (x - y).abs() <= scale * 3e-5,
            "{name}[{i}]: {x} vs {y}"
        );
    }
}

fn compact_o(raw: &[f32], cfg: &FusedAttnConfig) -> Vec<f32> {
    let mut out = Vec::with_capacity(cfg.bh * cfg.seq * cfg.d);
    for b in 0..cfg.bh {
        for i in 0..cfg.seq {
            let base = b * cfg.bh_stride + i * cfg.row_stride;
            out.extend_from_slice(&raw[base..base + cfg.d]);
        }
    }
    out
}

#[test]
fn tiled_attention_boundaries_match_attn_core() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    // (bh, seq, d, causal, strided)
    let cases = [
        (8usize, 128usize, 64usize, true, false), // 常驻形状
        (2, 128, 64, false, false),
        (1, 1, 1, false, false),
        (2, 7, 33, true, false),   // seq < 8，d > 32
        (2, 64, 64, true, false),  // 整块边界
        (2, 127, 64, true, false), // seq 非 32 倍数
        (2, 65, 33, true, true),   // 带 stride 的 tiled
        (2, 16, 80, false, false), // d > 64 回退旧内核
    ];
    for (bh, seq, d, causal, strided) in cases {
        let (row_stride, bh_stride) = if strided {
            (d + 5, seq * (d + 5) + 7)
        } else {
            (d, seq * d)
        };
        let big = (bh - 1) * bh_stride + (seq - 1) * row_stride + d;
        let q = rand_vec(big, 31, 1.0);
        let k = rand_vec(big, 32, 1.0);
        let v = rand_vec(big, 33, 0.5);
        let core =
            AttnCore::with_strides(gpu.device(), gpu.queue(), bh, seq, d, row_stride, bh_stride);
        let mut core = core;
        core.set_causal(causal);
        let o_ref = core.forward(&q, &k, &v);
        let p_ref = core.probs();
        let mut cfg = FusedAttnConfig::compact(bh, seq, d).with_causal(causal);
        cfg.row_stride = row_stride;
        cfg.bh_stride = bh_stride;
        let fa = FusedAttn::new(&gpu, cfg);
        fa.upload_qkv(&q, &k, &v);
        let (p, o_raw) = fa.run(FusedForward::ScoreSoftmaxOut);
        let ctx = format!("bh={bh} seq={seq} d={d} causal={causal} strided={strided}");
        close(&p, &p_ref, &format!("{ctx} P"));
        close(&compact_o(&o_raw, &cfg), &o_ref, &format!("{ctx} O"));
        if causal {
            for b in 0..bh {
                for i in 0..seq {
                    for j in (i + 1)..seq {
                        assert_eq!(
                            p[b * seq * seq + i * seq + j],
                            0.0,
                            "{ctx} 因果上三角必须精确 0"
                        );
                    }
                }
            }
        }
    }
}
