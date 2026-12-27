//! 融合 attention 内核（score_softmax / out_from_p / softmax_out）与 AttnCore 对拍 + 加速对照。
#![cfg(feature = "gpu")]

use std::time::Instant;
use trit_gpu::attn_core::AttnCore;
use trit_gpu::attn_fused::{FusedAttn, FusedAttnConfig, FusedForward};
use trit_gpu::matmul_wf32::Wf32Gpu;

fn rand_vec(n: usize, seed: usize, amp: f32) -> Vec<f32> {
    (0..n)
        .map(|i| {
            let h = (i * 37 + seed * 101) % 53;
            (h as f32 / 53.0 - 0.5) * amp
        })
        .collect()
}

fn assert_close(got: &[f32], want: &[f32], ctx: &str) {
    assert_eq!(
        got.len(),
        want.len(),
        "{ctx} 长度 got={} want={}",
        got.len(),
        want.len()
    );
    let scale = want.iter().map(|v| v.abs()).fold(1.0f32, f32::max);
    for (i, (g, w)) in got.iter().zip(want).enumerate() {
        assert!(
            g.is_finite() && (g - w).abs() <= scale * 2e-4,
            "{ctx} i={i} got={g} want={w} scale={scale}"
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
fn fused_forward_matches_attn_core() {
    let Some(gpu) = Wf32Gpu::new() else {
        eprintln!("无 GPU adapter，跳过");
        return;
    };
    for (bh, seq, d, causal) in [
        (2usize, 6usize, 4usize, false),
        (2, 6, 4, true),
        (1, 17, 8, false),
        (2, 33, 16, true),
    ] {
        let n = bh * seq * d;
        let q = rand_vec(n, 1, 1.0);
        let k = rand_vec(n, 2, 1.0);
        let v = rand_vec(n, 3, 0.5);
        let mut core = AttnCore::new(gpu.device(), gpu.queue(), bh, seq, d);
        core.set_causal(causal);
        let o_ref = core.forward(&q, &k, &v);
        let p_ref = core.probs();
        let cfg = FusedAttnConfig::compact(bh, seq, d).with_causal(causal);
        let fa = FusedAttn::new(&gpu, cfg);
        fa.upload_qkv(&q, &k, &v);
        let (p, o) = fa.run(FusedForward::ScoreSoftmaxOut);
        let ctx = format!("score_softmax+out bh={bh} seq={seq} d={d} causal={causal}");
        assert_close(&p, &p_ref, &format!("{ctx} P"));
        assert_close(&o, &o_ref, &format!("{ctx} O"));
        if causal {
            let mut leak = 0f32;
            for b in 0..bh {
                for i in 0..seq {
                    for j in (i + 1)..seq {
                        leak = leak.max(p[b * seq * seq + i * seq + j].abs());
                    }
                }
            }
            assert_eq!(leak, 0.0, "{ctx} 因果上三角必须精确 0");
        }
        // softmax_out：给定 AttnCore 算出的原始 S，只比 O（P 不参与该路径）。
        let s_raw = core.scores_raw();
        fa.set_scores(&s_raw);
        let (_p2, o2) = fa.run(FusedForward::ScoresSoftmaxOut);
        assert_close(&o2, &o_ref, &format!("{ctx} softmax_out O"));
    }
}

#[test]
fn fused_attention_handles_strided_layout() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    let (bh, seq, d) = (2usize, 9usize, 8usize);
    let row_stride = d + 3;
    let bh_stride = seq * row_stride + 5;
    let big = (bh - 1) * bh_stride + (seq - 1) * row_stride + d;
    let q = rand_vec(big, 11, 1.0);
    let k = rand_vec(big, 12, 1.0);
    let v = rand_vec(big, 13, 0.5);
    let core = AttnCore::with_strides(gpu.device(), gpu.queue(), bh, seq, d, row_stride, bh_stride);
    let o_ref = core.forward(&q, &k, &v);
    let p_ref = core.probs();
    let mut cfg = FusedAttnConfig::compact(bh, seq, d);
    cfg.row_stride = row_stride;
    cfg.bh_stride = bh_stride;
    let fa = FusedAttn::new(&gpu, cfg);
    fa.upload_qkv(&q, &k, &v);
    let (p, o_raw) = fa.run(FusedForward::ScoreSoftmaxOut);
    assert_close(&p, &p_ref, "strided P");
    assert_eq!(o_raw.len(), big);
    assert_close(&compact_o(&o_raw, &cfg), &o_ref, "strided O");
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
fn fused_attention_speed_vs_three_dispatch_core() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    let (bh, seq, d) = (4usize, 128usize, 32usize);
    let n = bh * seq * d;
    let q = rand_vec(n, 21, 1.0);
    let k = rand_vec(n, 22, 1.0);
    let v = rand_vec(n, 23, 0.5);
    let mut core = AttnCore::new(gpu.device(), gpu.queue(), bh, seq, d);
    core.set_causal(true);
    let o_ref = core.forward(&q, &k, &v);
    let pick = core.probs();
    let fa = FusedAttn::new(&gpu, FusedAttnConfig::compact(bh, seq, d).with_causal(true));
    fa.upload_qkv(&q, &k, &v);
    let (p, o) = fa.run(FusedForward::ScoreSoftmaxOut);
    assert_close(&p, &pick, "bench P");
    assert_close(&o, &o_ref, "bench O");
    let t_core = best_ms(5, || {
        let o = core.forward(&q, &k, &v);
        assert!(!o.is_empty());
    });
    let t_fused = best_ms(5, || {
        let (p, o) = fa.run(FusedForward::ScoreSoftmaxOut);
        assert!(!p.is_empty() && !o.is_empty());
    });
    let s_raw = core.scores_raw();
    fa.set_scores(&s_raw);
    let t_softmax_out = best_ms(5, || {
        let (_p, o) = fa.run(FusedForward::ScoresSoftmaxOut);
        assert!(!o.is_empty());
    });
    println!(
        "attention bh={bh} seq={seq} d={d} causal | AttnCore 3-dispatch {t_core:.3} ms | fused score_softmax+out {t_fused:.3} ms | softmax_out {t_softmax_out:.3} ms"
    );
    assert!(t_core > 0.0 && t_fused > 0.0 && t_softmax_out > 0.0);
}
