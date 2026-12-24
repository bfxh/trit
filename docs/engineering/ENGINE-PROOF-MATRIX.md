# 引擎语义安全包：证明覆盖矩阵

> 由 `python3 scripts/lean_engine_matrix.py --write-doc` 从
> `scripts/lean_engine_matrix.json` 生成；CI 用 `--verify` 检查本文件与矩阵一致。
> 覆盖口径：Lean 模型层 refinement + 纯规格隔离 + 规格反向变异 + 公理审计，
> 以及可选 Rust 代码级锚点（Kani 有界证明 / 有界语法穷举差分测试）；
> 改动受保护证明面时仍受 `scripts/proof_touch_guard.py` 的 `[lean]` / `[kani]` 域守卫。

| 覆盖项 | 引擎路径 | 纯规格 Spec | 证明模块 / refinement | 规格反向变异 | 公理策略 | Rust 代码级锚点 |
|---|---|---|---|---|---|---|
| **trit-core::bulk::TriVec::and_assign**<br>`tri-vec-and-assign` | `crates/trit-core/src/bulk.rs` | `lean/TritFormal/Spec/BulkSpec.lean` | `lean/TritFormal/BulkRefines.lean`<br>`andAssign_refines` | `bulk-spec-bochvar-to-k3`<br>`bulk-spec-kleene-to-b3`<br>`bulk-proof-wrong-alg` | `classical-choice` | — |
| **trit-core::bulk::TriVec::or_assign**<br>`tri-vec-or-assign` | `crates/trit-core/src/bulk.rs` | `lean/TritFormal/Spec/BulkOrSpec.lean` | `lean/TritFormal/BulkOrRefines.lean`<br>`orAssign_refines` | `bulk-or-spec-bochvar-to-k3`<br>`bulk-or-proof-wrong-alg` | `classical-choice` | — |
| **trit-core::bulk::TriVec::not**<br>`tri-vec-not` | `crates/trit-core/src/bulk.rs` | `lean/TritFormal/Spec/BulkNotSpec.lean` | `lean/TritFormal/BulkNotRefines.lean`<br>`not_refines` | `bulk-not-spec-knot-to-identity` | `classical-choice` | — |
| **trit-core::bulk::TriVec::{to_bools, count_unknowns, PartialEq}**<br>`tri-vec-query-api` | `crates/trit-core/src/bulk.rs` | `lean/TritFormal/Spec/BulkQuerySpec.lean` | `lean/TritFormal/BulkQueryRefines.lean`<br>`query_refines` | `bulk-query-spec-to-bools-always-false`<br>`bulk-query-spec-count-unknown-plus-one`<br>`bulk-query-spec-eq-weakens-value`<br>`bulk-query-proof-drop-tail-zero` | `classical-choice` | — |
| **trit-eval::eval_bitwise**<br>`trit-eval-bitwise` | `crates/trit-eval/src/eval.rs` | `lean/TritFormal/Spec/EvalSpec.lean` | `lean/TritFormal/EvalRefines.lean`<br>`evalBit_refines` | `eval-spec-equiv-drops-symmetry`<br>`eval-proof-wrong-or-op` | `classical-choice` | — |
| **trit-ir::passes::ConstantFold**<br>`trit-ir-constant-fold` | `crates/trit-ir/src/passes.rs` | `lean/TritFormal/Spec/IrPassSpec.lean` | `lean/TritFormal/IrPassRefines.lean`<br>`fold_refines` | `ir-pass-spec-size-strict`<br>`ir-pass-proof-wrong-alg` | `classical-choice` | `test` `constant_fold_refines_model`<br>`crates/trit-ir/tests/ir_code_anchor.rs`<br>`kani` `eval_op_matches_lean_model`<br>`crates/trit-ir/kani/proofs.rs` |
| **trit-ir::passes::Cse**<br>`trit-ir-cse` | `crates/trit-ir/src/passes.rs` | `lean/TritFormal/Spec/IrPassSpec.lean` | `lean/TritFormal/IrPassRefines.lean`<br>`cse_refines` | `ir-pass-spec-size-strict`<br>`ir-pass-proof-wrong-alg` | `classical-choice` | `test` `cse_refines_model`<br>`crates/trit-ir/tests/ir_code_anchor.rs` |
| **trit-eval::simplify**<br>`trit-eval-simplify` | `crates/trit-eval/src/simplify.rs` | `lean/TritFormal/Spec/SimplifySpec.lean` | `lean/TritFormal/SimplifyRefines.lean`<br>`simplifyWith_refines` | `simplify-spec-size-implies-true`<br>`simplify-proof-wrong-implies-k3` | `classical-choice` | — |
| **trit-ir::passes::Simplify**<br>`trit-ir-simplify` | `crates/trit-ir/src/passes.rs` | `lean/TritFormal/Spec/SimplifySpec.lean` | `lean/TritFormal/SimplifyRefines.lean`<br>`irSimplify_refines` | `simplify-spec-size-implies-true`<br>`simplify-proof-wrong-implies-k3` | `classical-choice` | `test` `simplify_refines_model`<br>`crates/trit-ir/tests/ir_code_anchor.rs` |
| **trit-ir::Ir::from_expr**<br>`trit-ir-from-expr` | `crates/trit-ir/src/lib.rs` | `lean/TritFormal/Spec/IrEvalSpec.lean` | `lean/TritFormal/IrEvalRefines.lean`<br>`irCompile_refines` | `ir-eval-spec-size-to-lt`<br>`ir-eval-proof-wrong-direction` | `classical-choice` | `test` `from_expr_and_eval_match_lean_model`<br>`crates/trit-ir/tests/ir_code_anchor.rs` |
| **trit-ir::Ir::from_expr + Ir::eval**<br>`trit-ir-eval` | `crates/trit-ir/src/lib.rs` | `lean/TritFormal/Spec/IrEvalSpec.lean` | `lean/TritFormal/IrEvalRefines.lean`<br>`irEval_refines` | `ir-eval-spec-size-to-lt`<br>`ir-eval-proof-wrong-direction` | `classical-choice` | `test` `from_expr_and_eval_match_lean_model`<br>`crates/trit-ir/tests/ir_code_anchor.rs`<br>`kani` `ir_eval_matches_lean_model`<br>`crates/trit-ir/kani/proofs.rs` |
| **trit-ops::pack::pack_row**<br>`trit-ops-pack-row` | `crates/trit-ops/src/pack.rs` | `lean/TritFormal/Spec/PackRowSpec.lean` | `lean/TritFormal/PackRowRefines.lean`<br>`packRow_refines` | `packrow-spec-pos-set-wrong-rail`<br>`packrow-proof-wrong-rail` | `classical-choice` | — |
| **trit-ops::simd::MASK_LUT**<br>`trit-ops-mask-lut` | `crates/trit-ops/src/simd.rs` | `lean/TritFormal/Spec/MaskLutSpec.lean` | `lean/TritFormal/MaskLutRefines.lean`<br>`maskLut_refines` | `mask-lut-spec-invert-polarity`<br>`mask-lut-proof-wrong-rows` | `classical-choice` | — |
| **trit-ops::pack::Rail::from_planes**<br>`trit-ops-rail-from-planes` | `crates/trit-ops/src/pack.rs` | `lean/TritFormal/Spec/RailSpec.lean` | `lean/TritFormal/RailRefines.lean`<br>`fromPlanes_refines` | `rail-spec-no-overlap-true`<br>`rail-proof-wrong-overlap` | `classical-choice` | — |
| **trit-ops::pack::Trytes (from_trits / to_trits / from_codes)**<br>`trit-ops-trytes-codec` | `crates/trit-ops/src/pack.rs` | `lean/TritFormal/Spec/TrytesSpec.lean` | `lean/TritFormal/TrytesRefines.lean`<br>`trytes_refines` | `trytes-spec-states-242`<br>`trytes-proof-wrong-length` | `classical-choice` | — |
| **trit-ops::pack::Rail::from_trits / Rail::to_trits**<br>`trit-ops-rail-bits` | `crates/trit-ops/src/pack.rs` | `lean/TritFormal/Spec/RailBitsSpec.lean` | `lean/TritFormal/RailBitsRefines.lean`<br>`railBits_refines` | `railbits-spec-neg-bit-wrong-polarity`<br>`railbits-proof-wrong-rail-polarity` | `classical-choice` | — |
| **trit-ops::pack::Rail::dot / Rail::dot_scalar**<br>`trit-ops-rail-dot` | `crates/trit-ops/src/pack.rs` | `lean/TritFormal/Spec/RailDotSpec.lean` | `lean/TritFormal/RailDotRefines.lean`<br>`railDot_refines` | `raildot-spec-positive-negative-swap`<br>`raildot-proof-wrong-empty-dirty-guard` | `classical-choice` | — |
| **trit-core::bulk::TriVec::{try_from_binary, from_bools, from_ternary, try_get, try_set, try_word}**<br>`tri-vec-constructors-single-point` | `crates/trit-core/src/bulk.rs` | `lean/TritFormal/Spec/BulkApiSpec.lean` | `lean/TritFormal/BulkApiRefines.lean`<br>`bulkApi_refines` | `bulk-api-spec-tail-true`<br>`bulk-api-proof-lane-direction` | `classical-choice` | — |
| **trit-eval::eval / eval_within + Assignment set/get**<br>`trit-eval-scalar-entry` | `crates/trit-eval/src/eval.rs`<br>`crates/trit-core/src/ast.rs` | `lean/TritFormal/Spec/EvalEntrySpec.lean` | `lean/TritFormal/EvalEntryRefines.lean`<br>`evalEntry_refines` | `eval-entry-spec-lookup-misses-value`<br>`eval-entry-proof-within-value-unknown` | `classical-choice` | — |
| **trit-ir::passes::Pipeline::{run, run_verified}**<br>`trit-ir-pipeline-orchestration` | `crates/trit-ir/src/passes.rs` | `lean/TritFormal/Spec/PipelineSpec.lean` | `lean/TritFormal/PipelineRefines.lean`<br>`foldSimplifyPipeline_refines` | `pipeline-spec-report-length-off-by-one`<br>`pipeline-proof-swap-trans` | `classical-choice` | — |

三件套明细（正例 / 反例 / 加固）见 `scripts/lean_engine_matrix.json` 与各证明模块尾部标记；
规格隔离与 `--spec-mutation` 由 `.github/workflows/lean.yml` 运行。

## 尚未覆盖的引擎面（pending，只减不增）

- （无）
