//! `trit-count` 的四值 GPU 穷举器：逐项枚举 `ValueMode` 的完整输入域，
//! 复用 `trit_gpu::multivalue` 的双轨打包、GPU 内核、计数内核与 CPU 参考真值表。
//!
//! 运行：
//! `cargo run -p trit-count --features gpu --example gpu_multivalue_exhaustive`

use std::time::Instant;

use trit_belnap::B4;
use trit_gpu::multivalue::{
    B4Counts, B4Op, MultiValueGpu, ValueMode, count_b4, pack_b4, reference_b4, unpack_b4,
};

const BELNAP4: [B4; 4] = [B4::N, B4::F, B4::T, B4::B];
const KLEENE3: [B4; 3] = [B4::N, B4::F, B4::T];
const CLASSICAL2: [B4; 2] = [B4::F, B4::T];
const OPS: [B4Op; 9] = [
    B4Op::Not,
    B4Op::And,
    B4Op::Or,
    B4Op::Implies,
    B4Op::Equiv,
    B4Op::Xor,
    B4Op::Consensus,
    B4Op::Gullibility,
    B4Op::Conflation,
];
const MODES: [ValueMode; 3] = [
    ValueMode::Belnap4,
    ValueMode::Kleene3,
    ValueMode::Classical2,
];

fn domain(mode: ValueMode) -> &'static [B4] {
    match mode {
        ValueMode::Belnap4 => &BELNAP4,
        ValueMode::Kleene3 => &KLEENE3,
        ValueMode::Classical2 => &CLASSICAL2,
    }
}

fn inputs(op: B4Op, dom: &[B4]) -> (Vec<B4>, Vec<B4>) {
    if op.is_unary() {
        (dom.to_vec(), Vec::new())
    } else {
        let mut a = Vec::with_capacity(dom.len() * dom.len());
        let mut b = Vec::with_capacity(dom.len() * dom.len());
        for &x in dom {
            for &y in dom {
                a.push(x);
                b.push(y);
            }
        }
        (a, b)
    }
}

struct Report {
    cases: usize,
    words: usize,
    mismatches: usize,
    escaped: usize,
    counts: B4Counts,
    counts_match: bool,
    witness: Option<(B4, B4, B4)>,
    outputs: Vec<B4>,
}

fn evaluate(gpu: &MultiValueGpu, op: B4Op, mode: ValueMode) -> Report {
    let dom = domain(mode);
    let (a, b) = inputs(op, dom);
    let got = gpu.b4_apply(op, mode, &a, &b).expect("b4_apply");
    assert_eq!(got.len(), a.len(), "GPU 输出长度");
    let want: Vec<B4> = if op.is_unary() {
        a.iter().map(|&x| reference_b4(op, mode, x, x)).collect()
    } else {
        a.iter()
            .zip(&b)
            .map(|(&x, &y)| reference_b4(op, mode, x, y))
            .collect()
    };
    let mismatches = got.iter().zip(&want).filter(|(g, w)| g != w).count();
    let escaped = got.iter().filter(|v| !dom.contains(v)).count();
    let witness = a
        .iter()
        .zip(b.iter().chain(std::iter::repeat(&B4::N)))
        .zip(&got)
        .find(|((_, _), out)| !dom.contains(out))
        .map(|((&x, &y), &out)| (x, y, out));
    let counts = count_b4(&got);
    let counts_match = gpu.b4_counts(&got) == counts;
    let (at, af) = pack_b4(&a);
    let words = at.len();
    assert_eq!(unpack_b4(&at, &af, a.len()), a, "pack_b4 往返");
    Report {
        cases: a.len(),
        words,
        mismatches,
        escaped,
        counts,
        counts_match,
        witness,
        outputs: got,
    }
}

fn main() {
    let start = Instant::now();
    let gpu = MultiValueGpu::new().expect("需要可用 GPU adapter");
    let raw = gpu.uses_raw_resident();
    let mut total_cases = 0usize;
    let mut total_mismatches = 0usize;
    let mut total_escape_ops = 0usize;
    for mode in MODES {
        let mut closed_ops = 0usize;
        for op in OPS {
            let report = evaluate(&gpu, op, mode);
            assert_eq!(
                report.mismatches, 0,
                "GPU/CPU 真值表不一致：{mode:?} {op:?}"
            );
            assert!(report.counts_match, "GPU/CPU 计数不一致：{mode:?} {op:?}");
            assert_eq!(report.outputs.len(), report.cases);
            total_cases += report.cases;
            total_mismatches += report.mismatches;
            if report.escaped == 0 {
                closed_ops += 1;
            } else {
                total_escape_ops += 1;
            }
            let witness = report
                .witness
                .map(|(a, b, out)| format!(" witness=({a},{b})->{out}"))
                .unwrap_or_default();
            println!(
                "{mode:?} {op:?}: cases={} words={} N/F/T/B={}/{}/{}/{} escaped={}{}",
                report.cases,
                report.words,
                report.counts.n,
                report.counts.f,
                report.counts.t,
                report.counts.b,
                report.escaped,
                witness
            );
        }
        println!(
            "{mode:?} closure: {closed_ops}/{} ops closed within domain",
            OPS.len()
        );
    }
    assert_eq!(total_mismatches, 0);
    // Belnap4 对四种值总闭合；Kleene3/Classical2 下越界只来自非格运算，需逐项可见。
    println!(
        "GPU multivalue exhaustive: cases={total_cases} mismatches={total_mismatches} \
         escaping_modes_ops={total_escape_ops} raw_resident={raw} elapsed={:.2}ms",
        start.elapsed().as_secs_f64() * 1000.0
    );
}
