/-
trit-formal / ShapeRefines.lean

**`trit-ops::shape` 的隔离 refinement 证明**
（对应 `crates/trit-ops/src/shape.rs` 的 `check_gemv_shape`、`check_q4_shape`、
`check_bench_args`、`arg_usize`、`arg_pair`）。

证明口径：
- `check_gemv_shape` 的三条 `assert_eq!` 与 `checked_mul` 等价于
  `gemvShapeOk`（长度逐一匹配且 `rows * cols` 不溢出 64 位 usize）；
- `check_q4_shape` 先检查输出/激活长度与 `cols % 32 = 0`，再按
  `q4Bpr = cols / 32 * 18` 校验权重长度与乘法不溢出；模型返回 `some bpr`
  当且仅当契约成立，返回 `none` 当且仅当契约被破坏；
- `check_bench_args` 只读取首次出现的 `--rows` / `--cols`，逐维检查
  `≤ maxDim`，两者同时出现时检查乘积 `≤ maxCells`；
- 词法解析（`str::parse::<usize>()` 的符号/空白细节）由
  `crates/trit-ops/tests/lean_shape_anchor.rs` 的真实 Rust 断言承接，
  本证明只约束解析成功后的数值守卫。
-/

import TritFormal.Spec.ShapeSpec

namespace TritFormal
namespace ShapeRefines

open ShapeSpec

/-! ### `check_gemv_shape` -/

theorem gemvShapeOkBool_iff (s : GemvShape) :
    gemvShapeOkBool s = true ↔ gemvShapeOk s := by
  simp [gemvShapeOkBool, gemvShapeOk, and_assoc]

/-! ### `check_q4_shape` -/

theorem q4Model_eq_some_iff (s : GemvShape) (v : Nat) :
    checkQ4Model s = some v ↔ q4ShapeOk s ∧ v = q4Bpr s.cols := by
  unfold checkQ4Model q4ShapeOk
  by_cases hpre : s.outLen = s.rows ∧ s.activationLen = s.cols ∧ s.cols % 32 = 0
  · by_cases hcore : s.rows * q4Bpr s.cols ≤ usizeMax ∧
        s.weightLen = s.rows * q4Bpr s.cols
    · simp [hpre, hcore, eq_comm]
    · simp [hpre, hcore]
  · simp [hpre]
    intro hA hB hC _ _ _
    exact absurd ⟨hA, hB, hC⟩ hpre

theorem q4Model_some_iff (s : GemvShape) :
    checkQ4Model s = some (q4Bpr s.cols) ↔ q4ShapeOk s := by
  constructor
  · intro h
    exact ((q4Model_eq_some_iff s (q4Bpr s.cols)).1 h).1
  · intro h
    exact (q4Model_eq_some_iff s (q4Bpr s.cols)).2 ⟨h, rfl⟩

theorem q4Model_none_iff (s : GemvShape) :
    checkQ4Model s = none ↔ ¬ q4ShapeOk s := by
  constructor
  · intro hn hok
    have hs := (q4Model_some_iff s).2 hok
    rw [hn] at hs
    cases hs
  · intro hnot
    cases h : checkQ4Model s with
    | none => rfl
    | some v =>
        have hv := (q4Model_eq_some_iff s v).1 h
        exact False.elim (hnot hv.1)

/-! ### `check_bench_args` -/

theorem dimOk_iff (o : Option Nat) :
    dimOk o = true ↔
      (match o with
       | none => True
       | some v => v ≤ maxDim) := by
  cases o with
  | none => simp [dimOk]
  | some v => simp [dimOk]

theorem benchArgsOk_iff (args : List String) :
    benchArgsOk args = true ↔ benchArgsOkProp args := by
  unfold benchArgsOk benchArgsOkProp
  cases hr : argUsizeModel args "--rows" <;>
    cases hc : argUsizeModel args "--cols" <;>
    simp [dimOk, and_assoc]

/-! ### 主 refinement 定理 -/

theorem shape_refines (g : GemvShape) (args : List String) :
    ShapeRefines g args := by
  refine ⟨gemvShapeOkBool_iff g, q4Model_some_iff g, q4Model_none_iff g,
    benchArgsOk_iff args⟩

/-! ### 证明三件套锚点 -/

/-- 正例锚点：合法 gemv 形状、Q4_0 32 列（每行 18 字节）。 -/
theorem shape_positive :
    gemvShapeOkBool
      { weightLen := 12, rows := 3, cols := 4, activationLen := 4, outLen := 3 } = true ∧
    checkQ4Model
      { weightLen := 36, rows := 2, cols := 32, activationLen := 32, outLen := 2 } = some 18 := by
  decide

/-- 反例锚点：权重长度不匹配、列数非 32 倍数都拒绝。 -/
theorem shape_negative :
    ¬ (gemvShapeOkBool
      { weightLen := 11, rows := 3, cols := 4, activationLen := 4, outLen := 3 } = true) ∧
    checkQ4Model
      { weightLen := 36, rows := 2, cols := 31, activationLen := 31, outLen := 2 } = none := by
  decide

-- @proof-triple positive: shape_positive
-- @proof-triple negative: shape_negative
-- @proof-triple hardened: shape_refines

end ShapeRefines
end TritFormal