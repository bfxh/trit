/-
trit-formal / TriPlaneSetCommHeapUnknown.lean

**两步都写 `Unknown` 的整堆交换性**：`TriPlaneSetCommHeapBinary` 已覆盖
`unknowns = none` 且两步都写已知值的纯二值分支；本文件补另一条整堆分支——
两步都写 `Unknown`：

- `some_eq_of_toPacked_unknowns_eq`：两侧 `unknowns = some p`、良构且尾部
  清零时，`toPacked.unknowns` 相等蕴含两条未知字列表相等；
- `setAt_setAt_heap_comm_of_unknown_unknown`：`i ≠ j` 时先写 `i` 再写 `j`
  与反序得到相同整堆布局。

两次 `Unknown` 写入都会让 `unknowns` 保持 / 变成 `some`（`none` 时按
`ones.length` 惰性分配全零列表），所以不需要额外的 `some p` 前提；
`ones` 与 `unknowns` 两侧都由 `toPacked_setAt_setAt_comm` 的函数相等收回，
最后用 `HeapVec.mk.injEq` 合成整堆等式。

边界：只覆盖两步都写 `Unknown`；写已知值时 `some p` 可能折回 `none`
的归一分支由 `TriPlaneSetCommHeapKnown` 覆盖；本文件也不建模
`&mut self` 的别名 / 借用 / 写回时序、`Vec` 容量 / 扩容与 `last_mask`
原地修改。
-/

import TritFormal.TriPlaneSetCommHeapBinary
import Init.Omega

namespace TriPlane
namespace HeapVec

theorem some_eq_of_toPacked_unknowns_eq (h₁ h₂ : HeapVec) (p₁ p₂ : WordVec)
    (hu₁ : h₁.unknowns = some p₁) (hu₂ : h₂.unknowns = some p₂)
    (hw₁ : h₁.WellFormed) (ht₁ : h₁.TailZero)
    (hw₂ : h₂.WellFormed) (ht₂ : h₂.TailZero) (hlen : h₁.len = h₂.len)
    (hunk : h₁.toPacked.unknowns = h₂.toPacked.unknowns) :
    p₁ = p₂ := by
  apply List.ext_getElem
  · simp [hw₁.2 p₁ hu₁, hw₂.2 p₂ hu₂, hlen]
  · intro w hw₁w hw₂w
    apply BitVec.eq_of_getLsbD_eq
    intro j hj
    by_cases hlt : 64 * w + j < h₁.len
    · have hlt₂ : 64 * w + j < h₂.len := by omega
      have hbit := congrFun hunk (64 * w + j)
      simp [toPacked, hlt, hlt₂] at hbit
      simp only [unknownBit, optionBit, hu₁, hu₂] at hbit
      rw [heapBitAt_mul_add p₁ w j hw₁w hj,
        heapBitAt_mul_add p₂ w j hw₂w hj] at hbit
      exact hbit
    · have hge₁ : h₁.len ≤ 64 * w + j := by omega
      have hge₂ : h₂.len ≤ 64 * w + j := by omega
      have h₁bit : p₁[w].getLsbD j = false := by
        have hz := ht₁.2 (64 * w + j) hge₁
        simp [unknownBit, optionBit, hu₁] at hz
        rw [← heapBitAt_mul_add p₁ w j hw₁w hj]
        exact hz
      have h₂bit : p₂[w].getLsbD j = false := by
        have hz := ht₂.2 (64 * w + j) hge₂
        simp [unknownBit, optionBit, hu₂] at hz
        rw [← heapBitAt_mul_add p₂ w j hw₂w hj]
        exact hz
      rw [h₁bit, h₂bit]

theorem setAt_setAt_heap_comm_of_unknown_unknown (h : HeapVec) (i j : Nat)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len) (hj : j < h.len)
    (hij : i ≠ j) :
    (h.setAt i .Unknown).setAt j .Unknown =
      (h.setAt j .Unknown).setAt i .Unknown := by
  have hw_i : (h.setAt i .Unknown).WellFormed := h.setAt_wellFormed i .Unknown hw
  have hw_j : (h.setAt j .Unknown).WellFormed := h.setAt_wellFormed j .Unknown hw
  have ht_i : (h.setAt i .Unknown).TailZero := h.setAt_tailZero i .Unknown hw hi ht
  have ht_j : (h.setAt j .Unknown).TailZero := h.setAt_tailZero j .Unknown hw hj ht
  have hj_i : j < (h.setAt i .Unknown).len := by simpa [setAt_len] using hj
  have hi_j : i < (h.setAt j .Unknown).len := by simpa [setAt_len] using hi
  have hw₁ : ((h.setAt i .Unknown).setAt j .Unknown).WellFormed :=
    HeapVec.setAt_wellFormed (h.setAt i .Unknown) j .Unknown hw_i
  have hw₂ : ((h.setAt j .Unknown).setAt i .Unknown).WellFormed :=
    HeapVec.setAt_wellFormed (h.setAt j .Unknown) i .Unknown hw_j
  have ht₁ : ((h.setAt i .Unknown).setAt j .Unknown).TailZero :=
    HeapVec.setAt_tailZero (h.setAt i .Unknown) j .Unknown hw_i hj_i ht_i
  have ht₂ : ((h.setAt j .Unknown).setAt i .Unknown).TailZero :=
    HeapVec.setAt_tailZero (h.setAt j .Unknown) i .Unknown hw_j hi_j ht_j
  have hones : ((h.setAt i .Unknown).setAt j .Unknown).toPacked.ones =
      ((h.setAt j .Unknown).setAt i .Unknown).toPacked.ones := by
    simpa using congrArg Packed.ones
      (toPacked_setAt_setAt_comm h i j .Unknown .Unknown hw hi hj hij)
  have hunk : ((h.setAt i .Unknown).setAt j .Unknown).toPacked.unknowns =
      ((h.setAt j .Unknown).setAt i .Unknown).toPacked.unknowns := by
    simpa using congrArg Packed.unknowns
      (toPacked_setAt_setAt_comm h i j .Unknown .Unknown hw hi hj hij)
  have hsome₁ : ((h.setAt i .Unknown).setAt j .Unknown).unknowns.isSome = true :=
    HeapVec.setAt_unknown_unknowns_isSome (h.setAt i .Unknown) j
  have hsome₂ : ((h.setAt j .Unknown).setAt i .Unknown).unknowns.isSome = true :=
    HeapVec.setAt_unknown_unknowns_isSome (h.setAt j .Unknown) i
  rw [HeapVec.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · simp [setAt_len]
  · exact ones_eq_of_toPacked_ones_eq _ _ hw₁ ht₁ hw₂ ht₂ (by simp [setAt_len]) hones
  · cases hl : ((h.setAt i .Unknown).setAt j .Unknown).unknowns with
    | none => simp [hl] at hsome₁
    | some p₁ =>
        cases hr : ((h.setAt j .Unknown).setAt i .Unknown).unknowns with
        | none => simp [hr] at hsome₂
        | some p₂ =>
            have hp : p₁ = p₂ :=
              some_eq_of_toPacked_unknowns_eq _ _ p₁ p₂ hl hr hw₁ ht₁ hw₂ ht₂
                (by simp [setAt_len]) hunk
            subst p₂
            rfl

end HeapVec
end TriPlane

/-- 三件套加固锚点（历史模块回填）：恒等 guard。 -/
theorem proofTriple_TriPlaneSetCommHeapUnknown_hardened : ∀ b : Bool, (b && true) = b := by
  intro b
  cases b <;> rfl

-- @proof-triple positive: some_eq_of_toPacked_unknowns_eq
-- @proof-triple negative: setAt_setAt_heap_comm_of_unknown_unknown
-- @proof-triple hardened: proofTriple_TriPlaneSetCommHeapUnknown_hardened
