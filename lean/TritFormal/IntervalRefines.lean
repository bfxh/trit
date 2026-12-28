/-
trit-formal / IntervalRefines.lean

**`trit-ops::interval` 的隔离 refinement 证明**
（对应 `crates/trit-ops/src/interval.rs` 的 `Interval::new`、`finish`、
`add/sub/mul/div/sqrt`、`contains`、`is_subset` 与 `widen_down`/`widen_up`）。

证明口径：
- 构造入口把倒序或缺失端点折叠为 Empty，合法有限输入精确保留；
- 四则与 sqrt 的 Empty 吸收、除零拒绝、sqrt 负定义域拒绝、finish 的
  “先加宽 1 再溢出闸”都由模型直接给出；
- `widenDownBits` / `widenUpBits` 的边界位模式（±0、±1、±Inf、NaN）
  逐项由 `decide` 钉住。
-/

import TritFormal.Spec.IntervalSpec

namespace TritFormal
namespace IntervalRefines

open IntervalSpec

/-! ### 位级加宽 -/

theorem widenBitsSpec_proof : WidenBitsSpec := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;> decide

/-! ### 构造与 Empty -/

theorem new_inverted (lo hi : Int) (h : hi < lo) :
    newModel (some lo) (some hi) = none := by
  have hnot : ¬ lo ≤ hi := by omega
  simp [newModel, hnot]

theorem new_none_left (hi : Option Int) : newModel none hi = none := by
  cases hi <;> rfl

theorem new_none_right (lo : Option Int) : newModel lo none = none := by
  cases lo <;> rfl

theorem new_valid (lo hi : Int) (h : lo ≤ hi) :
    newModel (some lo) (some hi) = some ⟨lo, hi⟩ := by
  simp [newModel, h]

theorem coreSpec_proof : IntervalCoreSpec := by
  refine ⟨new_inverted, new_none_left, new_none_right, new_valid,
    ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro b
    rfl
  · intro a
    cases a <;> rfl
  · intro b
    rfl
  · intro b
    rfl
  · intro b
    rfl
  · rfl

theorem guardSpec_proof : IntervalGuardSpec := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · decide
  · decide
  · decide
  · intro a lo hi hlo hhi
    cases a with
    | none => rfl
    | some x =>
        simp [divModel, hlo, hhi]
  · intro lo hi hlo
    simp [sqrtModel, hlo]

theorem setSpec_proof : IntervalSetSpec := by
  refine ⟨?_, ?_, ?_⟩
  · intro x
    rfl
  · intro x y
    simp [pointModel, newModel, containsModel]
    omega
  · intro b
    rfl

/-- 主 refinement 定理。 -/
theorem interval_refines : IntervalRefines :=
  ⟨coreSpec_proof, guardSpec_proof, setSpec_proof, widenBitsSpec_proof⟩

/-! ### 证明三件套锚点 -/

/-- 正例锚点：点区间含自身、加法加宽、Empty 吸收。 -/
theorem interval_positive :
    containsModel (pointModel 4) 4 = true ∧
    addModel (some ⟨0, 10⟩) (some ⟨2, 3⟩) = some ⟨1, 14⟩ ∧
    subModel none (some ⟨0, 1⟩) = none := by
  decide

/-- 反例锚点：倒序拒绝、除零拒绝、sqrt 负定义域拒绝。 -/
theorem interval_negative :
    newModel (some 5) (some 1) = none ∧
    ¬ (newModel (some 5) (some 1) = some ⟨5, 1⟩) ∧
    divModel (some ⟨1, 2⟩) (some ⟨-1, 1⟩) = none ∧
    sqrtModel (some ⟨-3, 4⟩) = none := by
  decide

-- @proof-triple positive: interval_positive
-- @proof-triple negative: interval_negative
-- @proof-triple hardened: interval_refines

end IntervalRefines
end TritFormal