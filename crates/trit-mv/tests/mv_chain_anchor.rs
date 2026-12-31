//! 有限 Łukasiewicz 链的代数性质——对应 `lean/TritFormal/MvChainRefines.lean`。
//!
//! 仓库内已有 `crates/trit-mv/src/lib_tests.rs` 覆盖这些性质，但只穷举到
//! `n ≤ 6`（`residuum_adjunction_holds_on_chains_up_to_six`）。Lean 侧证的是
//! **任意 n** 的版本，这里把数值读数在更大范围上对齐，让两侧读数一致。
//!
//! 逐条对应：
//!
//! | Lean 定理 | 本文件 |
//! |---|---|
//! | `lukasiewicz_assoc` | `lukasiewicz_is_associative_on_wide_chains` |
//! | `minimum_assoc` | `minimum_is_associative_on_wide_chains` |
//! | `lukasiewicz_adjunction` | `lukasiewicz_residuum_adjunction_on_wide_chains` |
//! | `minimum_adjunction` | `minimum_residuum_adjunction_on_wide_chains` |
//! | `lukasiewicz_dual` | `lukasiewicz_conorm_is_dual_on_wide_chains` |
//! | `drastic_no_residuum` | `drastic_still_has_no_residuum` |
//! | `residuum_le` / `residuum_nonneg` | `residuum_stays_inside_the_chain` |
//!
//! 链内边界（Rust 的 `Chain::check`）：Lean 侧所有定理都带「输入在链内」的前提，
//! 这里对应 Rust 侧链外输入被 `Err` 拒绝。

use trit_mv::{Chain, TNorm};

const KINDS: [TNorm; 4] = [
    TNorm::Minimum,
    TNorm::Lukasiewicz,
    TNorm::Drastic,
    TNorm::NilpotentMinimum,
];

#[test]
fn lukasiewicz_is_associative_on_wide_chains() {
    for n in [1u32, 2, 3, 7, 12, 20] {
        let chain = Chain::new(n).expect("链");
        for x in 0..=n {
            for y in 0..=n {
                for z in 0..=n {
                    let left = chain
                        .t_norm(
                            TNorm::Lukasiewicz,
                            chain.t_norm(TNorm::Lukasiewicz, x, y).unwrap(),
                            z,
                        )
                        .unwrap();
                    let right = chain
                        .t_norm(
                            TNorm::Lukasiewicz,
                            x,
                            chain.t_norm(TNorm::Lukasiewicz, y, z).unwrap(),
                        )
                        .unwrap();
                    assert_eq!(left, right, "Łukasiewicz 结合律：n={n} {x} {y} {z}");
                }
            }
        }
    }
}

#[test]
fn minimum_is_associative_on_wide_chains() {
    for n in [1u32, 2, 3, 7, 12, 20] {
        let chain = Chain::new(n).expect("链");
        for x in 0..=n {
            for y in 0..=n {
                for z in 0..=n {
                    let left = chain
                        .t_norm(
                            TNorm::Minimum,
                            chain.t_norm(TNorm::Minimum, x, y).unwrap(),
                            z,
                        )
                        .unwrap();
                    let right = chain
                        .t_norm(
                            TNorm::Minimum,
                            x,
                            chain.t_norm(TNorm::Minimum, y, z).unwrap(),
                        )
                        .unwrap();
                    assert_eq!(left, right, "Minimum 结合律：n={n} {x} {y} {z}");
                }
            }
        }
    }
}

#[test]
fn lukasiewicz_residuum_adjunction_on_wide_chains() {
    // `t(x,y) ≤ z ⟺ y ≤ R(x,z)`——MV 蕴含的定义性性质。
    for n in [1u32, 2, 3, 7, 12, 20] {
        let chain = Chain::new(n).expect("链");
        for x in 0..=n {
            for y in 0..=n {
                for z in 0..=n {
                    let lhs = chain.t_norm(TNorm::Lukasiewicz, x, y).unwrap() <= z;
                    let r = chain.residuum(TNorm::Lukasiewicz, x, z).unwrap();
                    assert_eq!(lhs, y <= r, "Łukasiewicz 伴随律：n={n} {x} {y} {z}");
                }
            }
        }
    }
}

#[test]
fn minimum_residuum_adjunction_on_wide_chains() {
    for n in [1u32, 2, 3, 7, 12, 20] {
        let chain = Chain::new(n).expect("链");
        for x in 0..=n {
            for y in 0..=n {
                for z in 0..=n {
                    let lhs = chain.t_norm(TNorm::Minimum, x, y).unwrap() <= z;
                    let r = chain.residuum(TNorm::Minimum, x, z).unwrap();
                    assert_eq!(lhs, y <= r, "Minimum 伴随律：n={n} {x} {y} {z}");
                }
            }
        }
    }
}

#[test]
fn lukasiewicz_conorm_is_dual_on_wide_chains() {
    // `t_conorm(x,y) = n - t(n-x, n-y)`——Rust `Chain::t_conorm` 声称的性质。
    for n in [1u32, 2, 3, 7, 12, 20] {
        let chain = Chain::new(n).expect("链");
        for x in 0..=n {
            for y in 0..=n {
                let conorm = chain.t_conorm(TNorm::Lukasiewicz, x, y).unwrap();
                let dual = n - chain.t_norm(TNorm::Lukasiewicz, n - x, n - y).unwrap();
                assert_eq!(conorm, dual, "Łukasiewicz 对偶律：n={n} {x} {y}");
            }
        }
    }
}

#[test]
fn drastic_still_has_no_residuum() {
    // Lean 侧 `drastic_no_residuum` 是零公理的 `rfl`；Rust 侧是结构化错误。
    let chain = Chain::new(5).expect("链");
    for x in 0..=5 {
        for y in 0..=5 {
            assert!(
                chain.residuum(TNorm::Drastic, x, y).is_err(),
                "Drastic 不是左连续，不该有 residuum（{x} {y}）"
            );
        }
    }
}

#[test]
fn residuum_stays_inside_the_chain() {
    // Lean 侧 `residuum_le` / `residuum_nonneg`。
    for n in [1u32, 2, 5, 13] {
        let chain = Chain::new(n).expect("链");
        for kind in KINDS {
            for x in 0..=n {
                for y in 0..=n {
                    let Ok(r) = chain.residuum(kind, x, y) else {
                        continue;
                    };
                    assert!(r <= n, "residuum 应在链内：n={n} {kind:?} {x} {y} -> {r}");
                }
            }
        }
    }
}

#[test]
fn values_outside_the_chain_are_rejected() {
    // Lean 侧所有定理都带「输入在链内」的前提——对应 Rust 的 `Chain::check`。
    let chain = Chain::new(5).expect("链");
    for kind in KINDS {
        assert!(chain.t_norm(kind, 6, 0).is_err(), "链外输入应被拒");
        assert!(chain.t_norm(kind, 0, 6).is_err(), "链外输入应被拒");
        assert!(chain.neg(6).is_err(), "链外输入应被拒");
        assert!(chain.weak_and(6, 0).is_err(), "链外输入应被拒");
        assert!(chain.weak_or(0, 6).is_err(), "链外输入应被拒");
        assert!(chain.t_conorm(kind, 6, 0).is_err(), "链外输入应被拒");
    }
}
