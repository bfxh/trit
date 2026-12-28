/-
trit-formal / TritRefines.lean

**`trit-ops::trit` 的隔离 refinement 证明**
（对应 `crates/trit-ops/src/trit.rs` 的平衡三值标量代数）。

证明口径：
- `Tri` 的 3 个构造子逐一对应 Rust `Trit::NEG / ZERO / POS`，`val` 对应
  `Trit::get` 的 `i8` 值；
- `ofInt?` 对应 `Trit::new` 的范围检查；
- 饱和加法、Kleene 运算与 Łukasiewicz 运算通过 3×3 穷举与 `clamp3` 公式
  逐项对拍；Rust 锚点 `crates/trit-ops/tests/lean_trit_anchor.rs` 对每个
  公开方法做真值表断言；
- `signOfInt` 只建模符号分类（正 / 负 / 零），f32 的 NaN / ±0 / 舍入行为
  由 Rust 锚点直接断言 `Trit::sign_of`；
- `fromVT` / `toVT` 与 `Ternary` 双射。
-/

import Init.Omega
import TritFormal.Spec.TritSpec

namespace TritFormal
namespace TritRefines

open TritSpec

theorem trit_new_some_iff (n : Int) (t : Tri) :
    Tri.ofInt? n = some t ↔ t.val = n ∧ -1 ≤ n ∧ n ≤ 1 := by
  cases t <;> simp only [Tri.val, Tri.ofInt?] <;>
    by_cases h1 : n = -1 <;> by_cases h0 : n = 0 <;> by_cases hp : n = 1 <;>
      simp [h1, h0, hp] <;> omega

theorem trit_new_none_iff (n : Int) :
    Tri.ofInt? n = none ↔ n < -1 ∨ 1 < n := by
  unfold Tri.ofInt?
  by_cases h1 : n = -1 <;> by_cases h0 : n = 0 <;> by_cases hp : n = 1 <;>
    simp [h1, h0, hp] <;> omega

theorem trit_clamp_val (x : Int) :
    -1 ≤ (Tri.ofClamped x).val ∧ (Tri.ofClamped x).val ≤ 1 := by
  unfold Tri.ofClamped
  by_cases h : x ≥ 1
  · simp [h, Tri.val]
  · by_cases h2 : x ≤ -1
    · simp [h, h2, Tri.val]
    · simp [h, h2, Tri.val]

theorem trit_clamp_eq (x : Int) (hlo : -1 ≤ x) (hhi : x ≤ 1) :
    (Tri.ofClamped x).val = x := by
  unfold Tri.ofClamped
  by_cases h : x ≥ 1
  · simp [h, Tri.val]; omega
  · by_cases h2 : x ≤ -1
    · simp [h, h2, Tri.val]; omega
    · simp [h, h2, Tri.val]; omega

theorem trit_clamp3_val (x : Int) :
    (Tri.ofClamped x).val = clamp3 x := by
  unfold Tri.ofClamped clamp3
  by_cases h : x ≥ 1
  · simp [h, Tri.val]
  · by_cases h2 : x ≤ -1
    · simp [h, h2, Tri.val]
    · simp [h, h2, Tri.val]

theorem trit_neg_involutive (a : Tri) : Tri.negate (Tri.negate a) = a := by
  cases a <;> decide

theorem trit_neg_val (a : Tri) : (Tri.negate a).val = -a.val := by
  cases a <;> decide

theorem trit_mul_val (a b : Tri) :
    (Tri.mul a b).val = a.val * b.val := by
  cases a <;> cases b <;> decide

theorem trit_mul_comm (a b : Tri) : Tri.mul a b = Tri.mul b a := by
  cases a <;> cases b <;> decide

theorem trit_mul_assoc (a b c : Tri) :
    Tri.mul (Tri.mul a b) c = Tri.mul a (Tri.mul b c) := by
  cases a <;> cases b <;> cases c <;> decide

theorem trit_mul_one (a : Tri) : Tri.mul a Tri.pos = a := by
  cases a <;> decide

theorem trit_addSat_val (a b : Tri) :
    (Tri.addSat a b).val = clamp3 (a.val + b.val) := by
  cases a <;> cases b <;> decide

theorem trit_addSat_comm (a b : Tri) : Tri.addSat a b = Tri.addSat b a := by
  cases a <;> cases b <;> decide

theorem trit_addSat_pos_pos : Tri.addSat Tri.pos Tri.pos = Tri.pos := by decide
theorem trit_addSat_neg_neg : Tri.addSat Tri.neg Tri.neg = Tri.neg := by decide

theorem trit_kleeneAnd_val (a b : Tri) :
    (Tri.kleeneAnd a b).val = min a.val b.val := by
  cases a <;> cases b <;> decide

theorem trit_kleeneOr_val (a b : Tri) :
    (Tri.kleeneOr a b).val = max a.val b.val := by
  cases a <;> cases b <;> decide

theorem trit_lukAnd_val (a b : Tri) :
    (Tri.lukAnd a b).val = clamp3 (a.val + b.val - 1) := by
  cases a <;> cases b <;> decide

theorem trit_lukOr_val (a b : Tri) :
    (Tri.lukOr a b).val = clamp3 (a.val + b.val + 1) := by
  cases a <;> cases b <;> decide

theorem trit_signOf_pos : signOfInt 7 = Tri.pos := by decide
theorem trit_signOf_neg : signOfInt (-7) = Tri.neg := by decide
theorem trit_signOf_zero : signOfInt 0 = Tri.zero := by decide

theorem trit_toVT_fromVT (v : VT) : toVT (fromVT v) = v := by
  cases v <;> decide

theorem trit_fromVT_toVT (t : Tri) : fromVT (toVT t) = t := by
  cases t <;> decide

theorem trit_core_refines : TritCoreRefines := by
  refine ⟨trit_new_some_iff, trit_new_none_iff, trit_clamp_val, trit_clamp_eq,
    trit_clamp3_val, trit_neg_involutive, trit_neg_val, trit_mul_val,
    trit_mul_comm, trit_mul_assoc, trit_mul_one⟩

theorem trit_order_refines : TritOrderRefines := by
  refine ⟨trit_addSat_val, trit_addSat_comm, trit_addSat_pos_pos,
    trit_addSat_neg_neg, trit_kleeneAnd_val, trit_kleeneOr_val,
    trit_lukAnd_val, trit_lukOr_val, trit_signOf_pos, trit_signOf_neg,
    trit_signOf_zero, trit_toVT_fromVT, trit_fromVT_toVT⟩

theorem trit_refines : TritRefines :=
  ⟨trit_core_refines, trit_order_refines⟩

/-! ### 证明三件套锚点 -/

/-- 正例锚点：三值乘、饱和加、Kleene 交与 Łukasiewicz 运算的典型值。 -/
theorem trit_positive :
    Tri.mul Tri.neg Tri.pos = Tri.neg ∧
    Tri.addSat Tri.pos Tri.pos = Tri.pos ∧
    Tri.kleeneAnd Tri.zero Tri.pos = Tri.zero ∧
    Tri.lukAnd Tri.pos Tri.neg = Tri.neg ∧
    fromVT VT.tru = Tri.pos := by
  decide

/-- 反例锚点：越界构造被拒绝；饱和加法不回绕；乘法不把 `-1 * +1` 变成 `+1`。 -/
theorem trit_negative :
    Tri.ofInt? 2 = none ∧
    Tri.ofInt? (-2) = none ∧
    ¬ (Tri.addSat Tri.pos Tri.pos = Tri.neg) ∧
    Tri.mul Tri.neg Tri.pos ≠ Tri.pos := by
  decide

-- @proof-triple positive: trit_positive
-- @proof-triple negative: trit_negative
-- @proof-triple hardened: trit_refines

end TritRefines
end TritFormal