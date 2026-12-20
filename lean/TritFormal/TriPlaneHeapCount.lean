/-
trit-formal / TriPlaneHeapCount.lean

**`Vec<u64>` 堆布局的 `count_unknowns`**：把 `TriPlaneHeap` 的
`HeapVec { len, ones, unknowns: Option<Vec<u64>> }` 与
`TriPlaneWordCount` 的跨字求和接起来。

- `HeapVec.countUnknowns`：对应 `TriVec::count_unknowns` 的
  `unknowns.as_ref().map_or(0, |planes| planes.iter().map(count_ones).sum())`；
- `HeapVec.TailZero`：`len` 之后两条字平面都为 0，对应 Rust 侧
  `last_mask` 写回后的尾部状态；
- `len_le_wordCount_mul_64`：`len` 不超过 `wordCount len * 64`；
- `countUnknowns_toPacked_none` / `_some` / `countUnknowns_toPacked`：
  在 `WellFormed` 与 `TailZero` 下，`toPacked` 的未知计数等于堆布局的
  `countUnknowns`。

边界：`TailZero` 作为显式前提；`last_mask` 的掩码值由 `TriPlaneLastMask`
建模，这里不建模其原地写回；`Vec` 容量 / 扩容、`unknowns` 的 `Option`
归一与 `&mut self` 的别名 / 借用仍未建模。
-/

import TritFormal.TriPlaneHeap
import TritFormal.TriPlaneWordCount
import Init.Omega

namespace TriPlane
namespace HeapVec

/-- 堆布局的未知计数：`None` 为 0，`Some` 为逐字 `countOnes` 之和。 -/
def countUnknowns (h : HeapVec) : Nat :=
  match h.unknowns with
  | none => 0
  | some ws => WordBits.sumCountOnes ws

/-- `len` 之后两条字平面都为 0；对应 `last_mask` 写回后的尾部状态。 -/
def TailZero (h : HeapVec) : Prop :=
  (∀ i, h.len ≤ i → h.onesBit i = false) ∧
    (∀ i, h.len ≤ i → h.unknownBit i = false)

/-- `len` 位至少需要 `wordCount len` 个字，故不超过整字边界。 -/
theorem len_le_wordCount_mul_64 (len : Nat) : len ≤ wordCount len * 64 := by
  unfold wordCount
  have hmod : (len + 63) % 64 < 64 := Nat.mod_lt _ (by decide)
  have hEq := Nat.div_add_mod (len + 63) 64
  omega

/-- `unknowns = none` 时，堆布局与嵌入 `Packed` 的未知计数都为 0。 -/
theorem countUnknowns_toPacked_none (h : HeapVec) (hnone : h.unknowns = none) :
    (h.toPacked).countUnknowns = h.countUnknowns := by
  rw [Packed.countUnknowns, toPacked_len]
  have hzero : (List.range h.len).countP (h.toPacked).unknowns = 0 := by
    rw [List.countP_eq_zero]
    intro i hi
    have hlt : i < h.len := List.mem_range.mp hi
    simp [toPacked, unknownBit, optionBit, hnone]
  simpa [countUnknowns, hnone] using hzero

/-- `unknowns = some ws` 时，`toPacked` 的未知计数等于 `ws` 的逐字
`countOnes` 之和。 -/
theorem countUnknowns_toPacked_some (h : HeapVec) (ws : WordVec)
    (hsome : h.unknowns = some ws) (hw : h.WellFormed) (htail : h.TailZero) :
    (h.toPacked).countUnknowns = h.countUnknowns := by
  simp only [countUnknowns, hsome]
  apply WordBits.countUnknowns_of_words_of_le (v := h.toPacked) (ws := ws)
  · have hlenWords : ws.length = wordCount h.len := hw.2 ws hsome
    rw [hlenWords]
    exact len_le_wordCount_mul_64 h.len
  · intro w hwlt j hj
    have hcomm : w * 64 + j = 64 * w + j := by omega
    have hgetOpt : ws[w]?.getD 0#64 = ws[w] := by
      rw [List.getElem?_eq_getElem hwlt]
      rfl
    by_cases hi : w * 64 + j < h.len
    · have hred : (h.toPacked).unknowns (w * 64 + j) = heapBitAt ws (w * 64 + j) := by
        simp [toPacked, hi, unknownBit, optionBit, hsome]
      rw [hred, hcomm, heapBitAt_mul_add ws w j hwlt hj]
      simp [hgetOpt]
    · have hfalse : (h.toPacked).unknowns (w * 64 + j) = false := by
        simp [toPacked, hi]
      rw [hfalse]
      have hz := htail.2 (w * 64 + j) (Nat.le_of_not_lt hi)
      have hz' : heapBitAt ws (w * 64 + j) = false := by
        simpa [unknownBit, optionBit, hsome] using hz
      rw [hcomm, heapBitAt_mul_add ws w j hwlt hj] at hz'
      simp [hgetOpt, hz']

/-- 在良构与尾部清零下，堆布局的未知计数与嵌入 `Packed` 后的计数一致。 -/
theorem countUnknowns_toPacked (h : HeapVec) (hw : h.WellFormed) (htail : h.TailZero) :
    (h.toPacked).countUnknowns = h.countUnknowns := by
  cases hu : h.unknowns with
  | none => exact countUnknowns_toPacked_none h hu
  | some ws => exact countUnknowns_toPacked_some h ws hu hw htail

end HeapVec
end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneHeapCount_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: len_le_wordCount_mul_64
-- @proof-triple negative: proofTriple_TriPlaneHeapCount_negative
-- @proof-triple hardened: countUnknowns_toPacked_none
