/-
trit-formal / TriPlaneCountTwoUnknown.lean

**两次写 `Unknown` 的精确计数增量**：`TriPlaneCountDelta` 已给出单次
`setAt` 的四类增量，`TriPlaneCountTryDelta` 已接到 `trySet` 成功路径；
本文件把增量叠加到两个不同索引的连续 `Unknown` 写入：

- `countUnknowns_setAt_two_unknown_of_known_known`：两位本来都已知，计数 +2；
- `countUnknowns_setAt_two_unknown_of_known_unknown`：一位已知、一位已未知，
  计数 +1；
- `countUnknowns_setAt_two_unknown_of_unknown_unknown`：两位都已未知，计数不变。

两处 `Unknown` 写入都不删除未知位，因此增量只取决于两次写入前的本位状态，
与写入顺序无关。第二个索引的旧状态用 `unknownBit_setAt_ne` 从初始堆折回，
`WellFormed` / `TailZero` 由 `setAt_*` 保持。

边界：只覆盖 `i, j < len`、`i ≠ j` 且两次都写 `Unknown` 的有效位；不建模
写已知值时可能出现的 `-1` 与 `normalizeUnknowns` 全零折回，也不建模
`&mut self` 的别名 / 借用 / 写回时序、`Vec` 容量 / 扩容与 `last_mask` 原地修改。
-/

import TritFormal.TriPlaneCountDelta
import TritFormal.TriPlaneSetFrame

namespace TriPlane
namespace HeapVec

theorem countUnknowns_setAt_two_unknown_of_known_known (h : HeapVec) (i j : Nat)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len) (hj : j < h.len)
    (hij : i ≠ j) (hknown_i : h.unknownBit i = false)
    (hknown_j : h.unknownBit j = false) :
    ((h.setAt i .Unknown).setAt j .Unknown).countUnknowns = h.countUnknowns + 2 := by
  have hw₁ : (h.setAt i .Unknown).WellFormed := h.setAt_wellFormed i .Unknown hw
  have ht₁ : (h.setAt i .Unknown).TailZero := h.setAt_tailZero i .Unknown hw hi ht
  have hj₁ : j < (h.setAt i .Unknown).len := by simpa [setAt_len] using hj
  have hknown_j₁ : (h.setAt i .Unknown).unknownBit j = false := by
    rw [unknownBit_setAt_ne h i j .Unknown hw hi (Ne.symm hij)]
    exact hknown_j
  rw [countUnknowns_setAt_unknown_of_known (h.setAt i .Unknown) j hw₁ ht₁ hj₁ hknown_j₁]
  rw [countUnknowns_setAt_unknown_of_known h i hw ht hi hknown_i]

theorem countUnknowns_setAt_two_unknown_of_known_unknown (h : HeapVec) (i j : Nat)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len) (hj : j < h.len)
    (hij : i ≠ j) (hknown_i : h.unknownBit i = false)
    (hunknown_j : h.unknownBit j = true) :
    ((h.setAt i .Unknown).setAt j .Unknown).countUnknowns = h.countUnknowns + 1 := by
  have hw₁ : (h.setAt i .Unknown).WellFormed := h.setAt_wellFormed i .Unknown hw
  have ht₁ : (h.setAt i .Unknown).TailZero := h.setAt_tailZero i .Unknown hw hi ht
  have hj₁ : j < (h.setAt i .Unknown).len := by simpa [setAt_len] using hj
  have hunknown_j₁ : (h.setAt i .Unknown).unknownBit j = true := by
    rw [unknownBit_setAt_ne h i j .Unknown hw hi (Ne.symm hij)]
    exact hunknown_j
  rw [countUnknowns_setAt_unknown_of_unknown (h.setAt i .Unknown) j hw₁ ht₁ hj₁ hunknown_j₁]
  rw [countUnknowns_setAt_unknown_of_known h i hw ht hi hknown_i]

theorem countUnknowns_setAt_two_unknown_of_unknown_unknown (h : HeapVec) (i j : Nat)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len) (hj : j < h.len)
    (hij : i ≠ j) (hunknown_i : h.unknownBit i = true)
    (hunknown_j : h.unknownBit j = true) :
    ((h.setAt i .Unknown).setAt j .Unknown).countUnknowns = h.countUnknowns := by
  have hw₁ : (h.setAt i .Unknown).WellFormed := h.setAt_wellFormed i .Unknown hw
  have ht₁ : (h.setAt i .Unknown).TailZero := h.setAt_tailZero i .Unknown hw hi ht
  have hj₁ : j < (h.setAt i .Unknown).len := by simpa [setAt_len] using hj
  have hunknown_j₁ : (h.setAt i .Unknown).unknownBit j = true := by
    rw [unknownBit_setAt_ne h i j .Unknown hw hi (Ne.symm hij)]
    exact hunknown_j
  rw [countUnknowns_setAt_unknown_of_unknown (h.setAt i .Unknown) j hw₁ ht₁ hj₁ hunknown_j₁]
  rw [countUnknowns_setAt_unknown_of_unknown h i hw ht hi hunknown_i]

end HeapVec
end TriPlane

-- @proof-triple positive: countUnknowns_setAt_two_unknown_of_known_known
-- @proof-triple negative: countUnknowns_setAt_two_unknown_of_unknown_unknown
-- @proof-triple hardened: countUnknowns_setAt_two_unknown_of_known_unknown
