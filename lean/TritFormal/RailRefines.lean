/-
trit-formal / RailRefines.lean

**`trit-ops::pack::Rail::from_planes` 的隔离 refinement**：把 Rust 的三段校验
（字数一致、双导轨不重叠、尾字 padding 清零）建模成 `fromPlanes`，证明
“返回 `some` 当且仅当 `RailSpec.RailFromPlanesRefines` 成立”。

三段校验与 Rust 对应：
1. `pos.len() != neg.len() || pos.len() != len.div_ceil(64).max(1)`；
2. `pos.iter().zip(&neg).any(|(p, n)| p & n != 0)`；
3. `used = len % 64 != 0` 时 `(pos[last] | neg[last]) & (!0u64 << used) != 0`。

边界：`u64` 用 `BitVec 64` 建模，不建模 `Vec<u64>` 堆布局；`from_planes`
成功返回后构造 `Rail` 的字段移动与 `Option` 分支按函数式 `Option` 对应。
-/
import TritFormal.Spec.RailSpec
import Init.Data.List.Nat.Range
import Init.Omega

namespace TritFormal
namespace RailRefines

open TriPlane
open RailSpec

/-- 长度与分配字数是否同时满足（对应 Rust 第一条校验）。 -/
def sizeOk (pos neg : List Word64) (len : Nat) : Bool :=
  (pos.length == neg.length) && (pos.length == allocWords len)

/-- 是否任意字存在 `pos &&& neg != 0`（对应 Rust `.any(|(p, n)| p & n != 0)`）。 -/
def hasOverlap (pos neg : List Word64) : Bool :=
  (List.range pos.length).any fun w =>
    decide ((wordAt pos w &&& wordAt neg w) ≠ 0#64)

/-- 尾字是否不干净（对应 Rust 的 `(pos[last] | neg[last]) & mask != 0`）。 -/
def dirtyTail (pos neg : List Word64) (len : Nat) : Bool :=
  decide
    (((wordAt pos (pos.length - 1) ||| wordAt neg (pos.length - 1)) &&&
        tailMask len) ≠ 0#64)

/-- `Rail::from_planes` 的模型实现；成功时返回原两平面，失败返回 `none`。 -/
def fromPlanes (pos neg : List Word64) (len : Nat) :
    Option (List Word64 × List Word64) :=
  if sizeOk pos neg len then
    if hasOverlap pos neg then
      none
    else if dirtyTail pos neg len then
      none
    else
      some (pos, neg)
  else
    none

theorem sizeOk_eq_true_iff (pos neg : List Word64) (len : Nat) :
    sizeOk pos neg len = true ↔
      pos.length = neg.length ∧ pos.length = allocWords len := by
  simp [sizeOk]

theorem hasOverlap_eq_false_iff (pos neg : List Word64) :
    hasOverlap pos neg = false ↔ noOverlap pos neg := by
  unfold hasOverlap noOverlap
  rw [List.any_eq_false]
  constructor
  · intro h w hw
    have hwmem : w ∈ List.range pos.length := List.mem_range.mpr hw
    have hstep := h w hwmem
    simpa using hstep
  · intro h w hwmem
    have hw : w < pos.length := List.mem_range.mp hwmem
    have := h w hw
    simp [this]

theorem dirtyTail_eq_false_iff (pos neg : List Word64) (len : Nat) :
    dirtyTail pos neg len = false ↔ tailClean pos neg len := by
  simp [dirtyTail, tailClean]

/-- **主定理**：`from_planes` 接受（返回 `some`）当且仅当满足隔离契约。 -/
theorem fromPlanes_refines (pos neg : List Word64) (len : Nat) :
    (∃ out, fromPlanes pos neg len = some out) ↔
      RailFromPlanesRefines pos neg len := by
  unfold fromPlanes
  by_cases hsize : sizeOk pos neg len = true
  · simp only [hsize, ite_true]
    by_cases hov : hasOverlap pos neg = true
    · simp only [hov, ite_true]
      constructor
      · rintro ⟨out, h⟩; cases h
      · intro h
        have hfalse : hasOverlap pos neg = false :=
          (hasOverlap_eq_false_iff pos neg).mpr h.non_overlap
        rw [hfalse] at hov
        cases hov
    · have hovf : hasOverlap pos neg = false := by
        cases hb : hasOverlap pos neg <;> simp_all
      simp only [hovf, Bool.false_eq_true, ite_false]
      by_cases htail : dirtyTail pos neg len = true
      · simp only [htail, ite_true]
        constructor
        · rintro ⟨out, h⟩; cases h
        · intro h
          have hfalse : dirtyTail pos neg len = false :=
            (dirtyTail_eq_false_iff pos neg len).mpr h.tail_clean
          rw [hfalse] at htail
          cases htail
      · have htailf : dirtyTail pos neg len = false := by
          cases hb : dirtyTail pos neg len <;> simp_all
        simp only [htailf, Bool.false_eq_true, ite_false]
        constructor
        · intro _
          have hs := (sizeOk_eq_true_iff pos neg len).mp hsize
          exact ⟨hs.1, hs.2,
            (hasOverlap_eq_false_iff pos neg).mp hovf,
            (dirtyTail_eq_false_iff pos neg len).mp htailf⟩
        · intro _
          exact ⟨(pos, neg), rfl⟩
  · have hsizef : sizeOk pos neg len = false := by
      cases hb : sizeOk pos neg len <;> simp_all
    simp only [hsizef, Bool.false_eq_true, ite_false]
    constructor
    · rintro ⟨out, h⟩; cases h
    · intro h
      have hs := (sizeOk_eq_true_iff pos neg len).mpr ⟨h.words_len, h.words_alloc⟩
      exact False.elim (hsize hs)

/-- 正例锚点：单字、无重叠且尾位干净时 `from_planes` 接受。 -/
theorem fromPlanes_accepts_clean :
    ∃ out, fromPlanes [1#64] [0#64] 1 = some out := by
  rw [fromPlanes_refines]
  refine ⟨rfl, rfl, ?_, ?_⟩
  · intro w hw
    have hw0 : w = 0 := by simp at hw; omega
    subst w
    decide
  · unfold RailSpec.tailClean RailSpec.wordAt RailSpec.tailMask
    decide

/-- 反例锚点：两条导轨在同一字重叠时 `from_planes` 必须拒绝。 -/
theorem fromPlanes_rejects_overlap :
    ¬ (∃ out, fromPlanes [1#64] [1#64] 1 = some out) := by
  rw [fromPlanes_refines]
  intro h
  have h0 : (RailSpec.wordAt [1#64] 0 &&& RailSpec.wordAt [1#64] 0) = 0#64 :=
    h.non_overlap 0 (by simp)
  simp [RailSpec.wordAt] at h0

/-- 空 Rail 的脏字反例：`len = 0` 时整个分配字都必须是干净的。 -/
theorem fromPlanes_rejects_dirty_empty :
    ¬ (∃ out, fromPlanes [1#64] [0#64] 0 = some out) := by
  rw [fromPlanes_refines]
  intro h
  have h0 := h.tail_clean
  unfold RailSpec.tailClean RailSpec.wordAt RailSpec.tailMask at h0
  exact absurd h0 (by decide)

end RailRefines
end TritFormal

-- @proof-triple positive: fromPlanes_accepts_clean
-- @proof-triple negative: fromPlanes_rejects_overlap
-- @proof-triple hardened: fromPlanes_refines
