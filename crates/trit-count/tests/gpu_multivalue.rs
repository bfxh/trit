//! Feature-gated exactness gate for the FOUR/Kleene/Belnap GPU exhaustive path.
//! Reuses `trit-gpu::multivalue` packing, kernels, count kernel and CPU tables.

#![cfg(feature = "gpu")]

use trit_belnap::B4;
use trit_gpu::multivalue::{
    B4Op, MultiValueGpu, ValueMode, count_b4, pack_b4, reference_b4, unpack_b4,
};

const ALL4: [B4; 4] = [B4::N, B4::F, B4::T, B4::B];
const K3: [B4; 3] = [B4::N, B4::F, B4::T];
const C2: [B4; 2] = [B4::F, B4::T];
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

fn domain(mode: ValueMode) -> &'static [B4] {
    match mode {
        ValueMode::Belnap4 => &ALL4,
        ValueMode::Kleene3 => &K3,
        ValueMode::Classical2 => &C2,
    }
}

fn pairs(op: B4Op, dom: &[B4]) -> (Vec<B4>, Vec<B4>) {
    if op.is_unary() {
        (dom.to_vec(), Vec::new())
    } else {
        let mut a = Vec::new();
        let mut b = Vec::new();
        for &x in dom {
            for &y in dom {
                a.push(x);
                b.push(y);
            }
        }
        (a, b)
    }
}

#[test]
fn gpu_b4_exhaustive_matches_cpu_and_reports_closure() {
    let gpu = MultiValueGpu::new().expect("GPU 穷举器需要 GPU adapter");
    for mode in [
        ValueMode::Belnap4,
        ValueMode::Kleene3,
        ValueMode::Classical2,
    ] {
        let dom = domain(mode);
        for op in OPS {
            let (a, b) = pairs(op, dom);
            let got = gpu.b4_apply(op, mode, &a, &b).expect("b4_apply");
            let want: Vec<B4> = if op.is_unary() {
                a.iter().map(|&x| reference_b4(op, mode, x, x)).collect()
            } else {
                a.iter()
                    .zip(&b)
                    .map(|(&x, &y)| reference_b4(op, mode, x, y))
                    .collect()
            };
            assert_eq!(got, want, "真值表对拍 {mode:?} {op:?}");
            assert_eq!(
                gpu.b4_counts(&got),
                count_b4(&got),
                "计数对拍 {mode:?} {op:?}"
            );
            let escaped = got.iter().filter(|v| !dom.contains(v)).count();
            let closed = !matches!(
                (mode, op),
                (ValueMode::Kleene3, B4Op::Gullibility | B4Op::Conflation)
                    | (ValueMode::Classical2, B4Op::Consensus | B4Op::Gullibility)
            );
            assert_eq!(
                escaped > 0,
                !closed,
                "闭包边界 {mode:?} {op:?}: escaped={escaped}"
            );
        }
    }
    let values: Vec<B4> = (0..37).map(|i| ALL4[i % 4]).collect();
    let (t, f) = pack_b4(&values);
    assert_eq!(unpack_b4(&t, &f, values.len()), values, "双轨打包往返");
}
