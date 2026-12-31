//! 四值融合内核正确性：B4FusedGpu 一次 dispatch 的三路输出与 CPU 参考、逐运算 GPU 路径一致。
#![cfg(feature = "gpu")]

use trit_belnap::B4;
use trit_gpu::multivalue::fused::{B4FusedGpu, reference_fused};
use trit_gpu::multivalue::{B4Op, MultiValueGpu, ValueMode};

const ALL4: [B4; 4] = [B4::N, B4::F, B4::T, B4::B];

#[test]
fn fused_b4_matches_reference_and_sequential_ops() {
    let Some(fused) = B4FusedGpu::new() else {
        println!("没有可用 GPU，跳过融合内核真机对拍");
        return;
    };
    let seq = MultiValueGpu::new();
    for mode in [
        ValueMode::Belnap4,
        ValueMode::Kleene3,
        ValueMode::Classical2,
    ] {
        for len in [1usize, 37, 64, 65, 129] {
            let a: Vec<B4> = (0..len).map(|i| ALL4[(i * 3 + i / 5) % 4]).collect();
            let b: Vec<B4> = (0..len).map(|i| ALL4[(i * 7 + 1) % 4]).collect();
            let got = fused.apply(mode, &a, &b).expect("fused apply");
            let want = reference_fused(mode, &a, &b).expect("reference fused");
            assert_eq!(got, want, "融合输出 vs CPU mode={mode:?} len={len}");
            if let Some(gpu) = &seq {
                let eq = gpu.b4_apply(B4Op::Equiv, mode, &a, &b).expect("equiv");
                let xo = gpu.b4_apply(B4Op::Xor, mode, &a, &b).expect("xor");
                let co = gpu
                    .b4_apply(B4Op::Consensus, mode, &a, &b)
                    .expect("consensus");
                assert_eq!(got.equiv, eq, "equiv 对拍 mode={mode:?} len={len}");
                assert_eq!(got.xor, xo, "xor 对拍 mode={mode:?} len={len}");
                assert_eq!(got.consensus, co, "consensus 对拍 mode={mode:?} len={len}");
            }
        }
        let empty = fused.apply(mode, &[], &[]).expect("empty");
        assert!(empty.equiv.is_empty() && empty.xor.is_empty() && empty.consensus.is_empty());
        let err = fused.apply(mode, &[B4::T], &[B4::T, B4::F]);
        assert!(err.is_err(), "长度不一致应拒绝");
        assert!(reference_fused(mode, &[B4::T], &[B4::T, B4::F]).is_err());
    }
}
