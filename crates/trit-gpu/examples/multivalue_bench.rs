//! 常驻多值路径 vs wgpu 兜底路径的吞吐/延迟基准。
//!
//! 运行：`cargo run --release -p trit-gpu --features gpu --example multivalue_bench`

use std::time::Instant;

use trit_belnap::B4;
use trit_gpu::device_id;
use trit_gpu::multivalue::{B4Op, MultiValueGpu, ValueMode};

const ALL4: [B4; 4] = [B4::N, B4::F, B4::T, B4::B];

fn median(samples: &mut [f64]) -> f64 {
    samples.sort_by(|a, b| a.total_cmp(b));
    samples[samples.len() / 2]
}

fn main() {
    let resident = MultiValueGpu::new().expect("需要可用 GPU adapter");
    println!("resident_raw={}", resident.uses_raw_resident());
    let opened = device_id::open(0, wgpu::Features::empty()).expect("需要可用 GPU adapter");
    let wgpu_path = MultiValueGpu::from_device(opened.device, opened.queue);
    let rounds = 11usize;
    let warmup = 3usize;
    for &len in &[4096usize, 65536, 1_048_576] {
        let a: Vec<B4> = (0..len).map(|i| ALL4[(i * 3 + i / 5) % 4]).collect();
        let b: Vec<B4> = (0..len).map(|i| ALL4[(i * 7 + 1) % 4]).collect();
        let mut raw_us = Vec::with_capacity(rounds);
        let mut wgpu_us = Vec::with_capacity(rounds);
        let raw_once = resident
            .b4_apply(B4Op::Equiv, ValueMode::Belnap4, &a, &b)
            .expect("raw");
        let wgpu_once = wgpu_path
            .b4_apply(B4Op::Equiv, ValueMode::Belnap4, &a, &b)
            .expect("wgpu");
        assert_eq!(raw_once, wgpu_once, "len={len} 路径对拍不一致");
        for round in 0..warmup + rounds {
            let run_raw = || {
                let t = Instant::now();
                let out = resident
                    .b4_apply(B4Op::Equiv, ValueMode::Belnap4, &a, &b)
                    .expect("raw");
                assert_eq!(out.len(), len);
                t.elapsed().as_secs_f64() * 1e6
            };
            let run_wgpu = || {
                let t = Instant::now();
                let out = wgpu_path
                    .b4_apply(B4Op::Equiv, ValueMode::Belnap4, &a, &b)
                    .expect("wgpu");
                assert_eq!(out.len(), len);
                t.elapsed().as_secs_f64() * 1e6
            };
            let (r, w) = if round % 2 == 0 {
                (run_raw(), run_wgpu())
            } else {
                let w = run_wgpu();
                (run_raw(), w)
            };
            if round >= warmup {
                raw_us.push(r);
                wgpu_us.push(w);
            }
        }
        let raw_med = median(&mut raw_us);
        let wgpu_med = median(&mut wgpu_us);
        println!(
            "len={len:>7} raw_median_us={raw_med:>8.1} raw_Melem_s={:.1} wgpu_median_us={wgpu_med:>9.1} \
             speedup={:.2}x mismatches=0",
            len as f64 / raw_med,
            wgpu_med / raw_med.max(0.001)
        );
    }
}
