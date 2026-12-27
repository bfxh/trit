/-
trit-formal / TriPlaneCountTwoKnown.lean

**两次写已知值的精确计数增量**：`TriPlaneCountTwoUnknown` 已覆盖两次写
`Unknown` 的 +2 / +1 / 不变；本文件补对称的另一半——两步都写已知值时，
未知计数只会减少：

- `countUnknowns_setAt_two_known_of_unknown_unknown`：两位本来都未知，计数 -2；
- `countUnknowns_setAt_two_known_of_unknown_known`：一位未知、一位已知，计数 -1；
- `countUnknowns_setAt_two_known_of_known_known`：两位本来都已知，计数不变。

第二个索引的旧状态用 `unknownBit_setAt_ne` 从初始堆折回，`WellFormed` /
`TailZero` 由 `setAt_*` 保持；两次减一直接叠加为 `-2`。本文件只覆盖
`i, j < len`、`i ≠ j` 且两步都写已知值（`.False` / `.True`）。

边界：不建模写 `Unknown` 时的 `+1`（由 `TriPlaneCountTwoUnknown` 覆盖），
也不建模 `&mut self` 的别名 / 借用 / 写回时序、`Vec` 容量 / 扩容与
`last_mask` 原地修改。
-/

import TritFormal.TriPlaneCountDelta
import TritFormal.TriPlaneSetFrame
import Init.Omega

namespace TriPlane
namespace HeapVec

theorem countUnknowns_setAt_two_known_of_unknown_unknown (h : HeapVec) (i j : Nat)
    (x y : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (hx : x ≠ .Unknown) (hy : y ≠ .Unknown)
    (hunknown_i : h.unknownBit i = true) (hunknown_j : h.unknownBit j = true) :
    ((h.setAt i x).setAt j y).countUnknowns = h.countUnknowns - 2 := by
  have hw₁ : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have ht₁ : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  have hj₁ : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hunknown_j₁ : (h.setAt i x).unknownBit j = true := by
    rw [unknownBit_setAt_ne h i j x hw hi (Ne.symm hij)]
    exact hunknown_j
  rw [countUnknowns_setAt_known_of_unknown (h.setAt i x) j y hw₁ ht₁ hj₁ hy hunknown_j₁]
  rw [countUnknowns_setAt_known_of_unknown h i x hw ht hi hx hunknown_i]
  omega

theorem countUnknowns_setAt_two_known_of_unknown_known (h : HeapVec) (i j : Nat)
    (x y : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (hx : x ≠ .Unknown) (hy : y ≠ .Unknown)
    (hunknown_i : h.unknownBit i = true) (hknown_j : h.unknownBit j = false) :
    ((h.setAt i x).setAt j y).countUnknowns = h.countUnknowns - 1 := by
  have hw₁ : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have ht₁ : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  have hj₁ : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hknown_j₁ : (h.setAt i x).unknownBit j = false := by
    rw [unknownBit_setAt_ne h i j x hw hi (Ne.symm hij)]
    exact hknown_j
  rw [countUnknowns_setAt_known_of_known (h.setAt i x) j y hw₁ ht₁ hj₁ hy hknown_j₁]
  rw [countUnknowns_setAt_known_of_unknown h i x hw ht hi hx hunknown_i]

theorem countUnknowns_setAt_two_known_of_known_known (h : HeapVec) (i j : Nat)
    (x y : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (hx : x ≠ .Unknown) (hy : y ≠ .Unknown)
    (hknown_i : h.unknownBit i = false) (hknown_j : h.unknownBit j = false) :
    ((h.setAt i x).setAt j y).countUnknowns = h.countUnknowns := by
  have hw₁ : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have ht₁ : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  have hj₁ : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hknown_j₁ : (h.setAt i x).unknownBit j = false := by
    rw [unknownBit_setAt_ne h i j x hw hi (Ne.symm hij)]
    exact hknown_j
  rw [countUnknowns_setAt_known_of_known (h.setAt i x) j y hw₁ ht₁ hj₁ hy hknown_j₁]
  rw [countUnknowns_setAt_known_of_known h i x hw ht hi hx hknown_i]

end HeapVec
end TriPlane

-- @proof-triple positive: countUnknowns_setAt_two_known_of_unknown_known
-- @proof-triple negative: countUnknowns_setAt_two_known_of_unknown_unknown
-- @proof-triple hardened: countUnknowns_setAt_two_known_of_known_known
