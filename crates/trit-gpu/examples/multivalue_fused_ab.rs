//! Equiv/Xor/Consensus 融合内核 vs 三次独立 GPU 调用的交替 A/B 读数。
//!
//! 运行：`cargo run --release -p trit-gpu --features gpu --example multivalue_fused_ab`

use std::time::Instant;

use trit_belnap::B4;
use trit_gpu::device_id;
use trit_gpu::multivalue::fused::{B4FusedGpu, reference_fused};
use trit_gpu::multivalue::{B4Op, MultiValueGpu, ValueMode};

const ALL4: [B4; 4] = [B4::N, B4::F, B4::T, B4::B];

fn median(samples: &mut [f64]) -> f64 {
    samples.sort_by(|a, b| a.total_cmp(b));
    samples[samples.len() / 2]
}

fn main() {
    let opened = device_id::open(0, wgpu::Features::empty()).expect("需要可用 GPU adapter");
    let seq = MultiValueGpu::from_device(opened.device.clone(), opened.queue.clone());
    let fused = B4FusedGpu::from_device(opened.device, opened.queue);
    let rounds = 11usize;
    let warmup = 3usize;
    println!(
        "fused A/B: Belnap4 Equiv+Xor+Consensus vs 3x b4_apply (interleaved {rounds} rounds, median us)"
    );
    for &len in &[4096usize, 65536, 1_048_576] {
        let a: Vec<B4> = (0..len).map(|i| ALL4[(i * 3 + i / 5) % 4]).collect();
        let b: Vec<B4> = (0..len).map(|i| ALL4[(i * 7 + 1) % 4]).collect();
        let fused_once = fused.apply(ValueMode::Belnap4, &a, &b).expect("fused");
        let want = reference_fused(ValueMode::Belnap4, &a, &b).expect("reference");
        assert_eq!(fused_once, want, "len={len} fused mismatch");
        let seq_once = [
            seq.b4_apply(B4Op::Equiv, ValueMode::Belnap4, &a, &b)
                .expect("equiv"),
            seq.b4_apply(B4Op::Xor, ValueMode::Belnap4, &a, &b)
                .expect("xor"),
            seq.b4_apply(B4Op::Consensus, ValueMode::Belnap4, &a, &b)
                .expect("consensus"),
        ];
        assert_eq!(fused_once.equiv, seq_once[0]);
        assert_eq!(fused_once.xor, seq_once[1]);
        assert_eq!(fused_once.consensus, seq_once[2]);

        let mut seq_us = Vec::with_capacity(rounds);
        let mut fused_us = Vec::with_capacity(rounds);
        for round in 0..warmup + rounds {
            let run_seq = || {
                let start = Instant::now();
                for op in [B4Op::Equiv, B4Op::Xor, B4Op::Consensus] {
                    let out = seq.b4_apply(op, ValueMode::Belnap4, &a, &b).expect("seq");
                    assert_eq!(out.len(), len);
                }
                start.elapsed().as_secs_f64() * 1e6
            };
            let run_fused = || {
                let start = Instant::now();
                let out = fused.apply(ValueMode::Belnap4, &a, &b).expect("fused");
                assert_eq!(out.equiv.len(), len);
                start.elapsed().as_secs_f64() * 1e6
            };
            let (s, f) = if round % 2 == 0 {
                (run_seq(), run_fused())
            } else {
                let f = run_fused();
                (run_seq(), f)
            };
            if round >= warmup {
                seq_us.push(s);
                fused_us.push(f);
            }
        }
        let seq_med = median(&mut seq_us);
        let fused_med = median(&mut fused_us);
        println!(
            "len={len:>7} seq3_median_us={seq_med:>9.1} fused_median_us={fused_med:>9.1} \
             speedup={:.2}x mismatches=0",
            seq_med / fused_med.max(0.001)
        );
    }
}
