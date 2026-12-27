//! 主库 `TriVec` 的末字 padding 清零对拍：`not` / `and` / `or`（K3·Ł3·B3）。
//!
//! Verus 侧 `bulk/padding.rs` 已证同构的 `last_mask` / `mask_of` 契约；这里直接跑
//! 主库实现，确保 `ones` 与 `unknowns` 两个平面的尾位在所有代数下都为 0。

use trit_core::algebra::Algebra;
use trit_core::{Ternary, TriVec};

fn sample(len: usize, seed: u64) -> Vec<Ternary> {
    let mut x = seed;
    (0..len)
        .map(|_| {
            x = x.wrapping_mul(6364136223846793005).wrapping_add(1);
            match (x >> 32) % 3 {
                0 => Ternary::False,
                1 => Ternary::True,
                _ => Ternary::Unknown,
            }
        })
        .collect()
}

fn last_mask(len: usize) -> u64 {
    match len % 64 {
        0 => u64::MAX,
        r => (1u64 << r) - 1,
    }
}

fn assert_padded(v: &TriVec, len: usize, what: &str) {
    let mask = last_mask(len);
    if let Some(last) = v.ones().last() {
        assert_eq!(last & !mask, 0, "{what}: len={len} ones padding 脏");
    }
    if let Some(planes) = v.unknowns() {
        if let Some(last) = planes.last() {
            assert_eq!(last & !mask, 0, "{what}: len={len} unknowns padding 脏");
        }
    }
}

#[test]
fn tri_vec_padding_is_masked_for_all_ops_and_algebras() {
    for len in [0usize, 1, 3, 63, 64, 65, 130, 257] {
        let mut not_v = TriVec::from_ternary(&sample(len, 17));
        not_v.not();
        assert_padded(&not_v, len, "not");

        let other = TriVec::from_ternary(&sample(len, 29));
        for alg in Algebra::ALL {
            let mut and_v = TriVec::from_ternary(&sample(len, 43));
            and_v.and_assign(&other, alg).unwrap();
            assert_padded(&and_v, len, &format!("and {alg:?}"));

            let mut or_v = TriVec::from_ternary(&sample(len, 59));
            or_v.or_assign(&other, alg).unwrap();
            assert_padded(&or_v, len, &format!("or {alg:?}"));
        }
    }
}

/// 纯二值输入走 `unknowns=None` 分支时，ones 的尾位也必须清零。
#[test]
fn tri_vec_binary_path_padding_is_masked() {
    for len in [1usize, 63, 64, 65, 130] {
        let mut v = TriVec::from_binary(vec![u64::MAX; len.div_ceil(64)], len);
        let other = TriVec::from_binary(vec![u64::MAX; len.div_ceil(64)], len);
        for alg in Algebra::ALL {
            let mut and_v = v.clone();
            and_v.and_assign(&other, alg).unwrap();
            assert_padded(&and_v, len, "binary and");
            let mut or_v = v.clone();
            or_v.or_assign(&other, alg).unwrap();
            assert_padded(&or_v, len, "binary or");
        }
        v.not();
        assert_padded(&v, len, "binary not");
    }
}
