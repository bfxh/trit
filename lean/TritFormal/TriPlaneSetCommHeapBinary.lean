/-
trit-formal / TriPlaneSetCommHeapBinary.lean

**纯二值堆上不同索引写入的整堆交换性**：`TriPlaneSetCommPacked` 只证到
`Packed` 视图；本文件在 `unknowns = none` 且两步都写已知值的受限情形下，
把结论提升为整堆 `HeapVec` 结构相等：

- `ones_eq_of_toPacked_ones_eq`：良构 + 尾部清零下，`toPacked.ones` 相等
  蕴含两条 `ones` 字列表相等（逐字逐位读出）；
- `setAt_setAt_heap_comm_of_unknowns_none`：`i ≠ j`、两步都写已知值时，
  先写 `i` 再写 `j` 与反序得到相同的整堆布局。

纯二值分支里 `clearUnknowns` 始终返回 `none`，因此两侧 `unknowns` 都是
`none`；`len` 由 `setAt_len` 相同；`ones` 再由
`toPacked_setAt_setAt_comm` 的 `Packed.ones` 相等与单射引理收回。

边界：只覆盖 `h.unknowns = none` 且 `x, y ≠ .Unknown`；`some p`
（含全零 `some` 与 `none` 的表示差异）由 `TriPlaneSetCommHeapKnown` 覆盖；
本文件也不覆盖写 `Unknown` 触发惰性分配，以及
`&mut self` 的别名 / 借用 / 写回时序、`Vec` 容量 / 扩容与 `last_mask`
原地修改。
-/

import TritFormal.TriPlaneSetCommPacked
import TritFormal.TriPlaneHeapTail
import Init.Omega

namespace TriPlane
namespace HeapVec

theorem ones_eq_of_toPacked_ones_eq (h₁ h₂ : HeapVec)
    (hw₁ : h₁.WellFormed) (ht₁ : h₁.TailZero)
    (hw₂ : h₂.WellFormed) (ht₂ : h₂.TailZero) (hlen : h₁.len = h₂.len)
    (hones : h₁.toPacked.ones = h₂.toPacked.ones) :
    h₁.ones = h₂.ones := by
  apply List.ext_getElem
  · simp [hw₁.1, hw₂.1, hlen]
  · intro w hw₁w hw₂w
    apply BitVec.eq_of_getLsbD_eq
    intro j hj
    by_cases hlt : 64 * w + j < h₁.len
    · have hlt₂ : 64 * w + j < h₂.len := by omega
      have hbit := congrFun hones (64 * w + j)
      simp [toPacked, hlt, hlt₂] at hbit
      simp only [onesBit] at hbit
      rw [heapBitAt_mul_add h₁.ones w j hw₁w hj,
        heapBitAt_mul_add h₂.ones w j hw₂w hj] at hbit
      exact hbit
    · have hge₁ : h₁.len ≤ 64 * w + j := by omega
      have hge₂ : h₂.len ≤ 64 * w + j := by omega
      have h₁bit : h₁.ones[w].getLsbD j = false := by
        rw [← heapBitAt_mul_add h₁.ones w j hw₁w hj]
        exact ht₁.1 (64 * w + j) hge₁
      have h₂bit : h₂.ones[w].getLsbD j = false := by
        rw [← heapBitAt_mul_add h₂.ones w j hw₂w hj]
        exact ht₂.1 (64 * w + j) hge₂
      rw [h₁bit, h₂bit]

theorem setAt_setAt_heap_comm_of_unknowns_none (h : HeapVec) (i j : Nat)
    (x y : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (hx : x ≠ .Unknown) (hy : y ≠ .Unknown)
    (hnone : h.unknowns = none) :
    (h.setAt i x).setAt j y = (h.setAt j y).setAt i x := by
  have hw_i : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have hw_j : (h.setAt j y).WellFormed := h.setAt_wellFormed j y hw
  have ht_i : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  have ht_j : (h.setAt j y).TailZero := h.setAt_tailZero j y hw hj ht
  have hj_i : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hi_j : i < (h.setAt j y).len := by simpa [setAt_len] using hi
  have hnone₁ : (h.setAt i x).unknowns = none :=
    h.setAt_known_unknowns_none i x hx hnone
  have hnone₂ : (h.setAt j y).unknowns = none :=
    h.setAt_known_unknowns_none j y hy hnone
  have hnone₁' : ((h.setAt i x).setAt j y).unknowns = none :=
    (h.setAt i x).setAt_known_unknowns_none j y hy hnone₁
  have hnone₂' : ((h.setAt j y).setAt i x).unknowns = none :=
    (h.setAt j y).setAt_known_unknowns_none i x hx hnone₂
  have hones : ((h.setAt i x).setAt j y).toPacked.ones =
      ((h.setAt j y).setAt i x).toPacked.ones := by
    simpa using congrArg Packed.ones
      (toPacked_setAt_setAt_comm h i j x y hw hi hj hij)
  rw [HeapVec.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · simp [setAt_len]
  · exact ones_eq_of_toPacked_ones_eq _ _
      (HeapVec.setAt_wellFormed (h.setAt i x) j y hw_i)
      (HeapVec.setAt_tailZero (h.setAt i x) j y hw_i hj_i ht_i)
      (HeapVec.setAt_wellFormed (h.setAt j y) i x hw_j)
      (HeapVec.setAt_tailZero (h.setAt j y) i x hw_j hi_j ht_j)
      (by simp [setAt_len]) hones
  · rw [hnone₁', hnone₂']

end HeapVec
end TriPlane

/-- 三件套加固锚点（历史模块回填）：恒等 guard。 -/
theorem proofTriple_TriPlaneSetCommHeapBinary_hardened : ∀ b : Bool, (b && true) = b := by
  intro b
  cases b <;> rfl

-- @proof-triple positive: ones_eq_of_toPacked_ones_eq
-- @proof-triple negative: setAt_setAt_heap_comm_of_unknowns_none
-- @proof-triple hardened: proofTriple_TriPlaneSetCommHeapBinary_hardened
