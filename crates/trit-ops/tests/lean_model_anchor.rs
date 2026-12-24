//! `trit-ops` 的代码级锚点：把真实 Rust 打包/点积路径与
//! `PackRowSpec` / `MaskLutSpec` / `RailSpec` / `TrytesSpec` / `RailBitsSpec` /
//! `RailDotSpec` 的模型逐位对拍。

use trit_ops::Trit;
use trit_ops::pack::{Rail, TRITS_PER_BYTE, TRITS_PER_WORD, Trytes, pack_row};

fn sample(len: usize, shift: usize) -> Vec<Trit> {
    (0..len)
        .map(|i| match (i + shift) % 3 {
            0 => Trit::NEG,
            1 => Trit::ZERO,
            _ => Trit::POS,
        })
        .collect()
}

fn encode_ref(chunk: &[Trit]) -> u8 {
    let mut code = 0usize;
    for (i, t) in chunk.iter().enumerate() {
        code += ((t.get() + 1) as usize) * 3usize.pow(i as u32);
    }
    code as u8
}

#[test]
fn pack_row_refines_model() {
    for len in [0, 1, 2, 5, 63, 64, 65, 127, 128, 129] {
        let trits = sample(len, 1);
        let words = len.div_ceil(TRITS_PER_WORD);
        let mut pos = vec![0u64; words];
        let mut neg = vec![0u64; words];
        pack_row(&trits, &mut pos, &mut neg);
        let mut expected_pos = vec![0u64; words];
        let mut expected_neg = vec![0u64; words];
        for (i, t) in trits.iter().enumerate() {
            let mask = 1u64 << (i % TRITS_PER_WORD);
            match t.get() {
                1 => expected_pos[i / TRITS_PER_WORD] |= mask,
                -1 => expected_neg[i / TRITS_PER_WORD] |= mask,
                _ => {}
            }
        }
        assert_eq!(pos, expected_pos, "pack_row pos len={len}");
        assert_eq!(neg, expected_neg, "pack_row neg len={len}");
        assert!(pos.iter().zip(&neg).all(|(p, n)| p & n == 0));
    }
}

#[test]
fn rail_from_planes_refines_model() {
    for len in [0, 1, 63, 64, 65, 129] {
        let trits = sample(len, 2);
        let rail = Rail::from_trits(&trits);
        assert_eq!(rail.len(), len);
        assert_eq!(rail.words(), len.div_ceil(TRITS_PER_WORD).max(1));
        assert_eq!(rail.to_trits(), trits);
        let rebuilt = Rail::from_planes(rail.pos().to_vec(), rail.neg().to_vec(), len)
            .expect("canonical planes");
        assert_eq!(rebuilt.to_trits(), trits);

        let mut p = rail.pos().to_vec();
        let mut n = rail.neg().to_vec();
        p[0] |= 1;
        n[0] |= 1;
        assert!(Rail::from_planes(p, n, len).is_none(), "overlapping rails");

        let mut bad_len = rail.pos().to_vec();
        bad_len.push(0);
        assert!(Rail::from_planes(bad_len, rail.neg().to_vec(), len).is_none());

        if len > 0 && len % TRITS_PER_WORD != 0 {
            let mut tail = rail.pos().to_vec();
            let last = tail.len() - 1;
            tail[last] |= 1u64 << (len % TRITS_PER_WORD);
            assert!(Rail::from_planes(tail, rail.neg().to_vec(), len).is_none());
        }
    }
}

#[test]
fn trytes_codec_refines_model() {
    for len in 0..=23 {
        let trits = sample(len, 0);
        let packed = Trytes::from_trits(&trits);
        assert_eq!(packed.len(), len);
        assert_eq!(packed.bytes(), len.div_ceil(TRITS_PER_BYTE));
        let mut expected = Vec::new();
        for chunk in trits.chunks(TRITS_PER_BYTE) {
            expected.push(encode_ref(chunk));
        }
        assert_eq!(packed.codes(), expected.as_slice(), "codes len={len}");
        assert!(packed.codes().iter().all(|&b| b < 243));
        assert_eq!(packed.to_trits(), trits, "roundtrip len={len}");
        let rebuilt = Trytes::from_codes(packed.codes().to_vec(), len).expect("valid codes");
        assert_eq!(rebuilt.to_trits(), trits);
    }
    assert!(Trytes::from_codes(vec![243], 1).is_none());
    assert!(Trytes::from_codes(vec![0, 0], 5).is_none());
    assert!(Trytes::from_codes(vec![0], 6).is_none());
}

#[test]
fn rail_bits_refines_model() {
    for len in [0, 1, 2, 64, 65, 130] {
        let trits = sample(len, 1);
        let rail = Rail::from_trits(&trits);
        assert_eq!(rail.is_empty(), len == 0);
        assert_eq!(rail.bytes(), rail.words() * 16);
        assert_eq!(rail.nnz(), trits.iter().filter(|t| t.get() != 0).count());
        let expected_sparsity = if len == 0 {
            0.0
        } else {
            1.0 - rail.nnz() as f64 / len as f64
        };
        assert_eq!(rail.sparsity(), expected_sparsity);
        for (i, t) in trits.iter().enumerate() {
            let bit = 1u64 << (i % TRITS_PER_WORD);
            let p = rail.pos()[i / TRITS_PER_WORD] & bit != 0;
            let n = rail.neg()[i / TRITS_PER_WORD] & bit != 0;
            match t.get() {
                1 => assert!(p && !n),
                -1 => assert!(!p && n),
                _ => assert!(!p && !n),
            }
        }
    }
}

#[test]
fn rail_dot_refines_model() {
    for len in [0, 1, 5, 63, 64, 65, 129] {
        for shift in 0..3 {
            let a = sample(len, shift);
            let b = sample(len, shift + 1);
            let expected: i64 = a
                .iter()
                .zip(&b)
                .map(|(x, y)| (x.get() * y.get()) as i64)
                .sum();
            let ra = Rail::from_trits(&a);
            let rb = Rail::from_trits(&b);
            assert_eq!(ra.dot(&rb), expected, "dot len={len} shift={shift}");
            assert_eq!(
                ra.dot_scalar(&rb),
                expected,
                "dot_scalar len={len} shift={shift}"
            );
        }
    }
}
