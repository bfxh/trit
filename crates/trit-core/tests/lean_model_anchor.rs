//! `trit-core::bulk::TriVec` 的代码级锚点：把真实 Rust 路径与
//! `BulkSpec` / `BulkOrSpec` / `BulkNotSpec` / `BulkQuerySpec` / `BulkApiSpec`
//! 中的标量模型逐 lane 对拍（有界穷举长度 0..=12 与全部三种代数）。

use trit_core::algebra::Algebra;
use trit_core::bulk::TriVec;
use trit_core::value::Ternary;

fn sample(len: usize, shift: usize) -> Vec<Ternary> {
    (0..len)
        .map(|i| match (i + shift) % 3 {
            0 => Ternary::False,
            1 => Ternary::Unknown,
            _ => Ternary::True,
        })
        .collect()
}

fn mismatched_unknowns(len: usize, shift: usize) -> Vec<Ternary> {
    (0..len)
        .map(|i| match (i + shift) % 4 {
            0 => Ternary::False,
            1 => Ternary::Unknown,
            _ => Ternary::True,
        })
        .collect()
}

#[test]
fn and_assign_refines_model() {
    for len in 0..=12 {
        for alg in Algebra::ALL {
            let left = sample(len, 0);
            let right = sample(len, 1);
            let mut got = TriVec::from_ternary(&left);
            got.and_assign(&TriVec::from_ternary(&right), alg)
                .expect("equal lengths");
            for i in 0..len {
                assert_eq!(
                    got.get(i),
                    alg.and(left[i], right[i]),
                    "and_assign len={len} alg={alg:?} lane={i}"
                );
            }
            assert_eq!(got.len(), len);
        }
    }
}

#[test]
fn or_assign_refines_model() {
    for len in 0..=12 {
        for alg in Algebra::ALL {
            let left = sample(len, 2);
            let right = sample(len, 0);
            let mut got = TriVec::from_ternary(&left);
            got.or_assign(&TriVec::from_ternary(&right), alg)
                .expect("equal lengths");
            for i in 0..len {
                assert_eq!(
                    got.get(i),
                    alg.or(left[i], right[i]),
                    "or_assign len={len} alg={alg:?} lane={i}"
                );
            }
            assert_eq!(got.len(), len);
        }
    }
}

#[test]
fn not_refines_model() {
    for len in 0..=12 {
        for alg in Algebra::ALL {
            let src = mismatched_unknowns(len, 0);
            let mut got = TriVec::from_ternary(&src);
            got.not();
            for (i, &want) in src.iter().enumerate() {
                assert_eq!(
                    got.get(i),
                    alg.not(want),
                    "not len={len} alg={alg:?} lane={i}"
                );
            }
            assert_eq!(got.len(), len);
        }
    }
}

#[test]
fn bulk_query_api_refines_model() {
    for len in 0..=12 {
        let src = mismatched_unknowns(len, 1);
        let mut vec = TriVec::from_ternary(&src);
        assert_eq!(vec.len(), len);
        assert_eq!(vec.is_empty(), len == 0);
        assert_eq!(vec.words(), len.div_ceil(64));
        assert_eq!(
            vec.count_unknowns(),
            src.iter().filter(|t| t.is_unknown()).count()
        );
        assert_eq!(vec.to_bools().is_some(), vec.is_binary());
        assert_eq!(vec.is_binary(), !src.iter().any(|t| t.is_unknown()));
        for (i, &want) in src.iter().enumerate() {
            assert_eq!(vec.try_get(i).unwrap(), want);
        }
        assert!(vec.try_get(len).is_err());
        if len > 0 {
            let new_value = if src[len - 1].is_unknown() {
                Ternary::True
            } else {
                Ternary::Unknown
            };
            vec.try_set(len - 1, new_value).expect("in range");
            assert_eq!(vec.get(len - 1), new_value);
        }
        assert!(vec.try_set(len, Ternary::True).is_err());
        let binary: Vec<bool> = (0..len).map(|i| i % 2 == 0).collect();
        let built = TriVec::from_bools(&binary);
        assert_eq!(built.to_bools().expect("binary"), binary);
        assert_eq!(built.count_unknowns(), 0);
    }
}

#[test]
fn bulk_constructors_refine_model() {
    for len in 0..=12 {
        let src = sample(len, 1);
        let vec = TriVec::from_ternary(&src);
        for (i, &want) in src.iter().enumerate() {
            assert_eq!(vec.get(i), want);
        }
        assert_eq!(vec.len(), len);
        assert_eq!(vec.words(), len.div_ceil(64));

        let binary: Vec<bool> = (0..len).map(|i| i % 3 == 0).collect();
        let from_bools = TriVec::from_bools(&binary);
        assert_eq!(from_bools.to_bools().expect("binary"), binary);

        let mut ones = vec![0u64; len.div_ceil(64)];
        for (i, bit) in binary.iter().enumerate() {
            if *bit {
                ones[i / 64] |= 1u64 << (i % 64);
            }
        }
        let from_binary = TriVec::try_from_binary(ones.clone(), len).expect("canonical");
        assert_eq!(from_binary.to_bools().expect("binary"), binary);
        assert_eq!(TriVec::from_binary(ones, len).len(), len);
    }
    let masked = TriVec::try_from_binary(vec![1u64 << 63], 1).expect("padding is masked");
    assert_eq!(masked.ones(), &[0u64]);
    assert!(TriVec::try_from_binary(vec![0u64], 65).is_err());
}
