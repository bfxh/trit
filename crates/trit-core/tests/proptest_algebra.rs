//! 三套代数的算子性质测试（proptest）。
//!
//! Kani 已在 `trit-core/kani/proofs.rs` 对 `Ternary` 做穷举；这里用性质测试把同一批
//! 定律钉在公开 API 上，并给 `verify.py --engine proptest` 一个可分组的读数：
//! 三个模块名（`kleene` / `lukasiewicz` / `bochvar`）就是三条报告的过滤词。

use proptest::prelude::*;
use trit_core::{Algebra, Ternary};

/// 只生成三个合法下标，避免 `from_index` 越界。
fn arb_ternary() -> impl Strategy<Value = Ternary> {
    (0u8..3).prop_map(|i| Ternary::from_index(usize::from(i)))
}

macro_rules! algebra_laws {
    ($name:ident, $alg:expr) => {
        mod $name {
            use super::*;

            const ALG: Algebra = $alg;

            proptest! {
                #![proptest_config(ProptestConfig { cases: 256, ..ProptestConfig::default() })]

                /// 否定对合：`¬¬a = a`。
                #[test]
                fn not_involution(a in arb_ternary()) {
                    prop_assert_eq!(ALG.not(ALG.not(a)), a);
                }

                /// 与交换。
                #[test]
                fn and_commutes(a in arb_ternary(), b in arb_ternary()) {
                    prop_assert_eq!(ALG.and(a, b), ALG.and(b, a));
                }

                /// 或交换。
                #[test]
                fn or_commutes(a in arb_ternary(), b in arb_ternary()) {
                    prop_assert_eq!(ALG.or(a, b), ALG.or(b, a));
                }

                /// 德摩根：`¬(a ∧ b) = ¬a ∨ ¬b`。
                #[test]
                fn de_morgan(a in arb_ternary(), b in arb_ternary()) {
                    prop_assert_eq!(ALG.not(ALG.and(a, b)), ALG.or(ALG.not(a), ALG.not(b)));
                }

                /// 与幂等：`a ∧ a = a`。
                #[test]
                fn and_idempotent(a in arb_ternary()) {
                    prop_assert_eq!(ALG.and(a, a), a);
                }

                /// 或幂等：`a ∨ a = a`。
                #[test]
                fn or_idempotent(a in arb_ternary()) {
                    prop_assert_eq!(ALG.or(a, a), a);
                }
            }
        }
    };
}

algebra_laws!(kleene, Algebra::Kleene);
algebra_laws!(lukasiewicz, Algebra::Lukasiewicz);
algebra_laws!(bochvar, Algebra::Bochvar);
