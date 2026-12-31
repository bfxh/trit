//! 多值参考表与打包的 CPU 单元验收（不依赖 GPU）。

#![cfg(feature = "gpu")]

use trit_belnap::B4;
use trit_mv::{Chain, TNorm};

use trit_gpu::multivalue::{
    B4Counts, B4Op, ChainOp, ValueMode, count_b4, pack_b4, pack_trits, reference_b4,
    reference_chain, unpack_b4,
};

#[test]
fn packing_roundtrip_and_ternary_matches_dual_rail() {
    let values = [
        B4::N,
        B4::F,
        B4::T,
        B4::B,
        B4::T,
        B4::N,
        B4::B,
        B4::F,
        B4::T,
    ];
    let (t, f) = pack_b4(&values);
    assert_eq!(unpack_b4(&t, &f, values.len()), values);
    let trits = [0, -1, 1, 1, 0, -1, 1, 0, -1];
    let (tt, tf) = pack_trits(&trits);
    let (pt, pf) = trit_gpu::pack_dual_rail(&trits);
    assert_eq!((tt.clone(), tf.clone()), (pt, pf));
    assert_eq!(
        unpack_b4(&tt, &tf, trits.len()),
        [
            B4::N,
            B4::F,
            B4::T,
            B4::T,
            B4::N,
            B4::F,
            B4::T,
            B4::N,
            B4::F
        ]
    );
}

#[test]
fn reference_tables_pin_belnap_kleene_and_classical_boundaries() {
    use B4::{B, F, N, T};
    assert_eq!(reference_b4(B4Op::And, ValueMode::Belnap4, N, B), F);
    assert_eq!(reference_b4(B4Op::Or, ValueMode::Belnap4, N, B), T);
    assert_eq!(reference_b4(B4Op::Xor, ValueMode::Belnap4, B, B), B);
    assert_eq!(reference_b4(B4Op::Equiv, ValueMode::Belnap4, N, B), T);
    assert_eq!(reference_b4(B4Op::Equiv, ValueMode::Belnap4, B, B), B);
    assert_eq!(reference_b4(B4Op::Conflation, ValueMode::Belnap4, N, N), B);
    // K3 在真值函数运算（非/合取/析取/蕴含/等价/异或/共识 meet）下闭包不产生 B；
    // 共轭与轻信 join 会从 (N,N)/(F,T) 生成 B，不属于 K3 闭包。
    let three = [N, F, T];
    for a in three {
        for b in three {
            for op in [
                B4Op::Not,
                B4Op::And,
                B4Op::Or,
                B4Op::Implies,
                B4Op::Equiv,
                B4Op::Xor,
                B4Op::Consensus,
            ] {
                let out = reference_b4(op, ValueMode::Kleene3, a, b);
                assert_ne!(out, B, "K3 关闭于 {op:?}({a:?},{b:?})");
            }
        }
    }
    // 经典二值：非 T 一律归 F。
    assert_eq!(reference_b4(B4Op::Not, ValueMode::Classical2, N, N), T);
    assert_eq!(reference_b4(B4Op::And, ValueMode::Classical2, B, T), F);
    let _ = count_b4(&[N, F, T, B]);
    let counts: B4Counts = count_b4(&[N, N, F, T, B]);
    assert_eq!(
        counts,
        B4Counts {
            n: 2,
            f: 1,
            t: 1,
            b: 1
        }
    );
}

#[test]
fn reference_chain_matches_trit_mv_and_rejects_bad_inputs() {
    let c = Chain::new(2).unwrap();
    assert_eq!(
        reference_chain(c, ChainOp::Neg, TNorm::Minimum, 0, 0).unwrap(),
        2
    );
    assert!(reference_chain(c, ChainOp::Residuum, TNorm::Drastic, 1, 1).is_err());
    assert!(reference_chain(c, ChainOp::WeakAnd, TNorm::Minimum, 3, 0).is_err());
    let c4 = Chain::new(3).unwrap();
    assert_eq!(
        reference_chain(c4, ChainOp::TNorm, TNorm::Lukasiewicz, 2, 3).unwrap(),
        2
    );
}
