//! 帧编解码端到端基准（harness = false，只靠 `std::time` + `std::hint`）。
//!
//! 同一批确定性负载覆盖默认 Golay `[11,6,5]` 与两档扩展 Hamming，
//! 用批量计时多轮取中位，报告 `encode_line` / `decode_line` 的
//! 单次耗时、合计耗时与负载吞吐（MB/s）。每档测量前先断言帧往返正确。
//!
//! ```text
//! cargo bench -p trit-ops --bench frame_codec
//! ```

use std::hint::black_box;
use std::time::Instant;

use trit_ops::{FrameCode, FrameResult, decode_line, encode_line};

const ROUNDS: usize = 5;
const CODES: [FrameCode; 3] = [
    FrameCode::Golay11,
    FrameCode::Hamming13,
    FrameCode::Hamming41,
];
const CASES: [(usize, usize); 4] = [(64, 2_000), (413, 500), (4_096, 100), (65_536, 10)];

fn payload(len: usize) -> Vec<u8> {
    let mut state = 0x9E37_79B9_7F4A_7C15u64 ^ len as u64;
    (0..len)
        .map(|_| {
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            (state >> 24) as u8
        })
        .collect()
}

fn bench_ns(iters: usize, mut op: impl FnMut()) -> f64 {
    op();
    let mut samples = Vec::with_capacity(ROUNDS);
    for _ in 0..ROUNDS {
        let t0 = Instant::now();
        for _ in 0..iters {
            op();
        }
        samples.push(t0.elapsed().as_nanos() as f64 / iters as f64);
    }
    samples.sort_by(|a, b| a.partial_cmp(b).expect("计时值非 NaN"));
    samples[ROUNDS / 2]
}

fn throughput_mb_s(bytes: usize, ns: f64) -> f64 {
    bytes as f64 * 1_000.0 / ns.max(f64::EPSILON)
}

fn main() {
    println!("帧编解码端到端基准（每档 {ROUNDS} 轮取中位）");
    println!(
        "{:<8} {:>8} {:>8} {:>10} {:>10} {:>10} {:>9} {:>9}",
        "code", "bytes", "line", "enc ns", "dec ns", "sum ns", "enc MB/s", "dec MB/s"
    );
    for code in CODES {
        for (len, iters) in CASES {
            let payload = payload(len);
            let line = encode_line(code, &payload);
            match decode_line(&line) {
                FrameResult::Clean(back) => assert_eq!(back, payload, "{code:?} {len}B 往返"),
                other => panic!("{code:?} {len}B 干净帧被拒: {other:?}"),
            }
            let enc_ns = bench_ns(iters, || {
                let out = encode_line(code, black_box(&payload));
                black_box(out);
            });
            let dec_ns = bench_ns(iters, || {
                let out = decode_line(black_box(&line));
                black_box(out);
            });
            let sum_ns = enc_ns + dec_ns;
            println!(
                "{:<8} {:>8} {:>8} {:>10.0} {:>10.0} {:>10.0} {:>9.1} {:>9.1}",
                code.tag(),
                len,
                line.len(),
                enc_ns,
                dec_ns,
                sum_ns,
                throughput_mb_s(len, enc_ns),
                throughput_mb_s(len, dec_ns),
            );
        }
    }
}
