//! 多值 GPU 内核验收：Belnap FOUR / Kleene 三值 / 经典二值 + 有限 MV 链。
//! 没有硬件 GPU 时打印跳过（不是通过）。

#![cfg(feature = "gpu")]

use trit_belnap::B4;
use trit_gpu::multivalue::{
    B4Op, ChainOp, MultiValueGpu, ValueMode, count_b4, pack_trits, reference_b4, reference_chain,
    unpack_b4,
};
use trit_mv::{Chain, TNorm};

const ALL_B4: [B4; 4] = [B4::N, B4::F, B4::T, B4::B];

#[test]
fn b4_gpu_matches_cpu_for_all_ops_modes_and_tail_lengths() {
    let Some(gpu) = MultiValueGpu::new() else {
        println!("没有可用 GPU，跳过");
        return;
    };
    let ops = [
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
    let modes = [
        ValueMode::Belnap4,
        ValueMode::Kleene3,
        ValueMode::Classical2,
    ];
    for &mode in &modes {
        for &op in &ops {
            for len in [1usize, 37, 64, 65] {
                let a: Vec<B4> = (0..len)
                    .map(|i| ALL_B4[(i * 3 + i / 5) % ALL_B4.len()])
                    .collect();
                let b: Vec<B4> = (0..len)
                    .map(|i| ALL_B4[(i * 7 + i / 3) % ALL_B4.len()])
                    .collect();
                let got = gpu.b4_apply(op, mode, &a, &b).expect("b4_apply");
                let want: Vec<B4> = a
                    .iter()
                    .zip(&b)
                    .map(|(&x, &y)| reference_b4(op, mode, x, y))
                    .collect();
                assert_eq!(got, want, "op={op:?} mode={mode:?} len={len}");
            }
        }
    }
    let a = vec![B4::N, B4::F, B4::T, B4::B];
    for op in [B4Op::Not, B4Op::Conflation] {
        let got = gpu
            .b4_apply(op, ValueMode::Belnap4, &a, &[])
            .expect("unary");
        let want: Vec<B4> = a
            .iter()
            .map(|&x| reference_b4(op, ValueMode::Belnap4, x, x))
            .collect();
        assert_eq!(got, want, "一元运算 {op:?}");
    }
}

#[test]
fn ternary_and_binary_subsets_stay_closed_through_shared_gpu_rails() {
    let Some(gpu) = MultiValueGpu::new() else {
        println!("没有可用 GPU，跳过");
        return;
    };
    let trits_vals: Vec<i32> = (0..67).map(|i| [-1, 0, 1][(i * 5) % 3]).collect();
    let trits_b: Vec<i32> = (0..67).map(|i| [-1, 0, 1][(i * 7 + 1) % 3]).collect();
    let (at, af) = pack_trits(&trits_vals);
    let (bt, bf) = pack_trits(&trits_b);
    let a = unpack_b4(&at, &af, trits_vals.len());
    let b = unpack_b4(&bt, &bf, trits_b.len());
    for op in [
        B4Op::Not,
        B4Op::And,
        B4Op::Or,
        B4Op::Implies,
        B4Op::Equiv,
        B4Op::Xor,
    ] {
        let got = gpu
            .b4_apply(op, ValueMode::Kleene3, &a, &b)
            .expect("K3 apply");
        let want: Vec<B4> = a
            .iter()
            .zip(&b)
            .map(|(&x, &y)| reference_b4(op, ValueMode::Kleene3, x, y))
            .collect();
        assert_eq!(got, want, "K3 {op:?}");
        assert!(
            got.iter().all(|&v| v != B4::B),
            "Kleene3 结果必须是三值闭包（不能出现 B）：{op:?}"
        );
    }

    let bin_a: Vec<B4> = (0..67)
        .map(|i| if i % 3 == 0 { B4::T } else { B4::F })
        .collect();
    let bin_b: Vec<B4> = (0..67)
        .map(|i| if i % 5 == 0 { B4::T } else { B4::F })
        .collect();
    for op in [B4Op::Not, B4Op::And, B4Op::Or, B4Op::Implies, B4Op::Xor] {
        let got = gpu
            .b4_apply(op, ValueMode::Classical2, &bin_a, &bin_b)
            .expect("binary apply");
        let want: Vec<B4> = bin_a
            .iter()
            .zip(&bin_b)
            .map(|(&x, &y)| {
                let x = x == B4::T;
                let y = y == B4::T;
                let out = match op {
                    B4Op::Not => !x,
                    B4Op::And => x && y,
                    B4Op::Or => x || y,
                    B4Op::Implies => !x || y,
                    B4Op::Xor => x ^ y,
                    _ => unreachable!(),
                };
                if out { B4::T } else { B4::F }
            })
            .collect();
        assert_eq!(got, want, "Classical2 {op:?}");
        assert!(got.iter().all(|&v| v == B4::T || v == B4::F));
    }
}

#[test]
fn b4_counts_kernel_matches_cpu_on_tail_words() {
    let Some(gpu) = MultiValueGpu::new() else {
        println!("没有可用 GPU，跳过");
        return;
    };
    for len in [1usize, 31, 32, 33, 127, 1000] {
        let values: Vec<B4> = (0..len)
            .map(|i| ALL_B4[(i * 11 + i / 7) % ALL_B4.len()])
            .collect();
        assert_eq!(gpu.b4_counts(&values), count_b4(&values), "len={len}");
    }
    assert_eq!(gpu.b4_counts(&[]), count_b4(&[]));
}

#[test]
fn chain_gpu_matches_trit_mv_across_2_3_4_and_multi_value_chains() {
    let Some(gpu) = MultiValueGpu::new() else {
        println!("没有可用 GPU，跳过");
        return;
    };
    for levels in [1u32, 2, 3, 7, 15] {
        let chain = Chain::new(levels).expect("chain");
        let count = 37usize;
        let a: Vec<u32> = (0..count)
            .map(|i| ((i * 5 + 1) % (levels as usize + 1)) as u32)
            .collect();
        let b: Vec<u32> = (0..count)
            .map(|i| ((i * 7 + 2) % (levels as usize + 1)) as u32)
            .collect();
        for op in [
            ChainOp::Neg,
            ChainOp::WeakAnd,
            ChainOp::WeakOr,
            ChainOp::TNorm,
            ChainOp::TConorm,
            ChainOp::Residuum,
        ] {
            for kind in [
                TNorm::Minimum,
                TNorm::Lukasiewicz,
                TNorm::Drastic,
                TNorm::NilpotentMinimum,
            ] {
                if op == ChainOp::Residuum && kind == TNorm::Drastic {
                    assert!(gpu.chain_apply(chain, op, kind, &a, &b).is_err());
                    continue;
                }
                let got = gpu
                    .chain_apply(chain, op, kind, &a, &b)
                    .unwrap_or_else(|e| panic!("levels={levels} {op:?} {kind:?}: {e}"));
                let want: Vec<u32> = a
                    .iter()
                    .zip(&b)
                    .map(|(&x, &y)| reference_chain(chain, op, kind, x, y).expect("reference"))
                    .collect();
                assert_eq!(got, want, "levels={levels} op={op:?} kind={kind:?}");
            }
        }
    }
}

#[test]
fn chain_gpu_rejects_out_of_range_and_mismatched_inputs() {
    let Some(gpu) = MultiValueGpu::new() else {
        println!("没有可用 GPU，跳过");
        return;
    };
    let chain = Chain::new(2).expect("chain");
    assert!(
        gpu.chain_apply(chain, ChainOp::Neg, TNorm::Minimum, &[0, 3], &[])
            .is_err()
    );
    assert!(
        gpu.chain_apply(chain, ChainOp::TNorm, TNorm::Minimum, &[0, 1], &[1])
            .is_err()
    );
    assert_eq!(
        gpu.chain_apply(chain, ChainOp::Neg, TNorm::Minimum, &[0, 1, 2], &[])
            .expect("neg"),
        vec![2, 1, 0]
    );
}
