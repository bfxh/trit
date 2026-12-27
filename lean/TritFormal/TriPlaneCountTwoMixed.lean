/-
trit-formal / TriPlaneCountTwoMixed.lean

**一已知一 `Unknown` 的两次写入精确计数增量**：`TriPlaneCountTwoUnknown` 覆盖
两次写 `Unknown` 的 +2 / +1 / 不变，`TriPlaneCountTwoKnown` 覆盖两次写已知值的
-2 / -1 / 不变；本文件补混合的一半——先写已知值、再写 `Unknown`：

- `countUnknowns_setAt_known_unknown_of_known_known`：两位本来都已知，计数 +1；
- `countUnknowns_setAt_known_unknown_of_known_unknown`：一位已知、一位已未知，
  计数不变；
- `countUnknowns_setAt_known_unknown_of_unknown_known`：一位已未知、一位已知，
  计数不变；
- `countUnknowns_setAt_known_unknown_of_unknown_unknown`：两位都已未知，计数 -1。

增量按两步叠加：写已知值在已知位不变、未知位 -1；写 `Unknown` 在已知位 +1、
未知位不变。因此结果只取决于两次写入前的本位状态。相反顺序
“先 `Unknown` 再已知”的计数由 `countUnknowns_setAt_setAt_comm` 与本文件逐项
对应，数值相同，不需要再展开一遍。

`countUnknowns_pos_of_unknownBit` 把 `Packed.countUnknowns_pos_of_unknown` 抬到
堆层，供 `-1 + 1` 的 `Nat` 消去使用。`countUnknowns_trySet_trySet_known_unknown_*`
再把四条表提升到连续两次成功的 `trySet`。

边界：只覆盖 `i, j < len`、`i ≠ j`、第一次写已知值、第二次写 `Unknown`；
相反顺序由计数交换性回收。不建模 `&mut self` 的别名 / 借用 / 写回时序、
`Vec` 容量 / 扩容与 `last_mask` 原地修改。
-/

import TritFormal.TriPlaneCountDelta
import TritFormal.TriPlaneSetFrame
import TritFormal.TriPlaneTrySetApi
import Init.RCases
import Init.Omega

namespace TriPlane
namespace HeapVec

theorem countUnknowns_pos_of_unknownBit (h : HeapVec) (hw : h.WellFormed)
    (ht : h.TailZero) (i : Nat) (hi : i < h.len) (hbit : h.unknownBit i = true) :
    0 < h.countUnknowns := by
  rw [← countUnknowns_toPacked h hw ht]
  apply Packed.countUnknowns_pos_of_unknown h.toPacked i
  · simpa [toPacked] using hi
  · simpa [toPacked, hi] using hbit

theorem countUnknowns_setAt_known_unknown_of_known_known (h : HeapVec) (i j : Nat)
    (x : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (hx : x ≠ .Unknown)
    (hknown_i : h.unknownBit i = false) (hknown_j : h.unknownBit j = false) :
    ((h.setAt i x).setAt j .Unknown).countUnknowns = h.countUnknowns + 1 := by
  have hw₁ : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have ht₁ : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  have hj₁ : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hknown_j₁ : (h.setAt i x).unknownBit j = false := by
    rw [unknownBit_setAt_ne h i j x hw hi (Ne.symm hij)]
    exact hknown_j
  rw [countUnknowns_setAt_unknown_of_known (h.setAt i x) j hw₁ ht₁ hj₁ hknown_j₁]
  rw [countUnknowns_setAt_known_of_known h i x hw ht hi hx hknown_i]

theorem countUnknowns_setAt_known_unknown_of_known_unknown (h : HeapVec) (i j : Nat)
    (x : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (hx : x ≠ .Unknown)
    (hknown_i : h.unknownBit i = false) (hunknown_j : h.unknownBit j = true) :
    ((h.setAt i x).setAt j .Unknown).countUnknowns = h.countUnknowns := by
  have hw₁ : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have ht₁ : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  have hj₁ : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hunknown_j₁ : (h.setAt i x).unknownBit j = true := by
    rw [unknownBit_setAt_ne h i j x hw hi (Ne.symm hij)]
    exact hunknown_j
  rw [countUnknowns_setAt_unknown_of_unknown (h.setAt i x) j hw₁ ht₁ hj₁ hunknown_j₁]
  rw [countUnknowns_setAt_known_of_known h i x hw ht hi hx hknown_i]

theorem countUnknowns_setAt_known_unknown_of_unknown_known (h : HeapVec) (i j : Nat)
    (x : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (hx : x ≠ .Unknown)
    (hunknown_i : h.unknownBit i = true) (hknown_j : h.unknownBit j = false) :
    ((h.setAt i x).setAt j .Unknown).countUnknowns = h.countUnknowns := by
  have hw₁ : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have ht₁ : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  have hj₁ : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hknown_j₁ : (h.setAt i x).unknownBit j = false := by
    rw [unknownBit_setAt_ne h i j x hw hi (Ne.symm hij)]
    exact hknown_j
  rw [countUnknowns_setAt_unknown_of_known (h.setAt i x) j hw₁ ht₁ hj₁ hknown_j₁]
  rw [countUnknowns_setAt_known_of_unknown h i x hw ht hi hx hunknown_i]
  have hpos := countUnknowns_pos_of_unknownBit h hw ht i hi hunknown_i
  omega

theorem countUnknowns_setAt_known_unknown_of_unknown_unknown (h : HeapVec) (i j : Nat)
    (x : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (hx : x ≠ .Unknown)
    (hunknown_i : h.unknownBit i = true) (hunknown_j : h.unknownBit j = true) :
    ((h.setAt i x).setAt j .Unknown).countUnknowns = h.countUnknowns - 1 := by
  have hw₁ : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have ht₁ : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  have hj₁ : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hunknown_j₁ : (h.setAt i x).unknownBit j = true := by
    rw [unknownBit_setAt_ne h i j x hw hi (Ne.symm hij)]
    exact hunknown_j
  rw [countUnknowns_setAt_unknown_of_unknown (h.setAt i x) j hw₁ ht₁ hj₁ hunknown_j₁]
  rw [countUnknowns_setAt_known_of_unknown h i x hw ht hi hx hunknown_i]

theorem countUnknowns_trySet_trySet_known_unknown_of_known_known
    (h h₁ h₂ : HeapVec) (i j : Nat) (x : Ternary) (hw : h.WellFormed)
    (ht : h.TailZero) (hi : i < h.len) (hj : j < h.len) (hij : i ≠ j)
    (hx : x ≠ .Unknown) (hknown_i : h.unknownBit i = false)
    (hknown_j : h.unknownBit j = false) (h₁eq : h.trySet i x = some h₁)
    (h₂eq : h₁.trySet j .Unknown = some h₂) :
    h₂.countUnknowns = h.countUnknowns + 1 := by
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h i x h₁).mp h₁eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt i x) j .Unknown h₂).mp h₂eq
  exact countUnknowns_setAt_known_unknown_of_known_known
    h i j x hw ht hi hj hij hx hknown_i hknown_j

theorem countUnknowns_trySet_trySet_known_unknown_of_known_unknown
    (h h₁ h₂ : HeapVec) (i j : Nat) (x : Ternary) (hw : h.WellFormed)
    (ht : h.TailZero) (hi : i < h.len) (hj : j < h.len) (hij : i ≠ j)
    (hx : x ≠ .Unknown) (hknown_i : h.unknownBit i = false)
    (hunknown_j : h.unknownBit j = true) (h₁eq : h.trySet i x = some h₁)
    (h₂eq : h₁.trySet j .Unknown = some h₂) :
    h₂.countUnknowns = h.countUnknowns := by
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h i x h₁).mp h₁eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt i x) j .Unknown h₂).mp h₂eq
  exact countUnknowns_setAt_known_unknown_of_known_unknown
    h i j x hw ht hi hj hij hx hknown_i hunknown_j

theorem countUnknowns_trySet_trySet_known_unknown_of_unknown_known
    (h h₁ h₂ : HeapVec) (i j : Nat) (x : Ternary) (hw : h.WellFormed)
    (ht : h.TailZero) (hi : i < h.len) (hj : j < h.len) (hij : i ≠ j)
    (hx : x ≠ .Unknown) (hunknown_i : h.unknownBit i = true)
    (hknown_j : h.unknownBit j = false) (h₁eq : h.trySet i x = some h₁)
    (h₂eq : h₁.trySet j .Unknown = some h₂) :
    h₂.countUnknowns = h.countUnknowns := by
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h i x h₁).mp h₁eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt i x) j .Unknown h₂).mp h₂eq
  exact countUnknowns_setAt_known_unknown_of_unknown_known
    h i j x hw ht hi hj hij hx hunknown_i hknown_j

theorem countUnknowns_trySet_trySet_known_unknown_of_unknown_unknown
    (h h₁ h₂ : HeapVec) (i j : Nat) (x : Ternary) (hw : h.WellFormed)
    (ht : h.TailZero) (hi : i < h.len) (hj : j < h.len) (hij : i ≠ j)
    (hx : x ≠ .Unknown) (hunknown_i : h.unknownBit i = true)
    (hunknown_j : h.unknownBit j = true) (h₁eq : h.trySet i x = some h₁)
    (h₂eq : h₁.trySet j .Unknown = some h₂) :
    h₂.countUnknowns = h.countUnknowns - 1 := by
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h i x h₁).mp h₁eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt i x) j .Unknown h₂).mp h₂eq
  exact countUnknowns_setAt_known_unknown_of_unknown_unknown
    h i j x hw ht hi hj hij hx hunknown_i hunknown_j

end HeapVec
end TriPlane

-- @proof-triple positive: countUnknowns_pos_of_unknownBit
-- @proof-triple negative: countUnknowns_trySet_trySet_known_unknown_of_unknown_unknown
-- @proof-triple hardened: countUnknowns_setAt_known_unknown_of_known_known
