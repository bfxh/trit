/-
trit-formal / TriPlaneSetCommHeapKnown.lean

**写已知值的整堆交换性，并统一到任意写入组合**：`TriPlaneSetCommHeapBinary`
只覆盖 `unknowns = none`；本文件先去掉该前提，补上初始 `unknowns = some p`
时 `normalizeUnknowns` 可能折回 `none` 的分支：

- `allZero_of_forall_heapBitAt_false`：所有位读出为 `false` 的字列表必全零；
- `normalizeUnknowns_normalized`：归一结果要么 `none`，要么 `some q` 且
  `allZero q = false`；
- `setAt_known_normalized`：写已知值后未知平面保持上述归一形状；
- `unknowns_eq_of_unknownBit_eq_normalized`：两个已归一、良构、尾部清零且
  逐位读出相同的堆，未知平面结构相等；
- `setAt_setAt_heap_comm_of_known_known`：`i ≠ j`、两步都写已知值时，
  两次 `setAt` 的整堆结构相同（不再要求 `unknowns = none`）。

进一步，`allZero_eq_false_of_heapBitAt_true` + `setAt_normalized` 把同一归一
形状推广到写 `Unknown`（写入位必为真，故结果非全零），于是
`setAt_setAt_heap_comm` 不再区分写入值：任意 `x, y`、任意两个不同有效索引，
两次 `setAt` 的整堆结构都相同。已知值特例保留为
`setAt_setAt_heap_comm_of_known_known`。

证明不直接展开两层 `clearUnknowns` 的 `List.set` 代数，而是利用
`toPacked_setAt_setAt_comm` 给出的未知位函数相等：位函数相同 + 归一形状
决定 `Option` 分支；两侧都 `some` 时用 #1023 的
`some_eq_of_toPacked_unknowns_eq` 收回字列表。

边界：覆盖任意写入值与两个不同有效索引；不建模 `&mut self` 的别名 / 借用 /
写回时序、`Vec` 容量 / 扩容与 `last_mask` 原地修改。
-/

import TritFormal.TriPlaneSetCommHeapUnknown
import Init.RCases
import Init.Omega
import Init.NotationExtra

namespace TriPlane
namespace HeapVec

theorem allZero_of_forall_heapBitAt_false (p : WordVec)
    (h : ∀ i, heapBitAt p i = false) : allZero p = true := by
  have hzero : ∀ w, (hw : w < p.length) → p[w] = 0 := by
    intro w hw
    apply BitVec.eq_of_getLsbD_eq
    intro j hj
    have hb := h (64 * w + j)
    rw [heapBitAt_mul_add p w j hw hj] at hb
    simpa using hb
  have hp : p = List.replicate p.length (0#64) := by
    apply List.ext_getElem
    · simp
    · intro w hw₁ hw₂
      rw [hzero w hw₁]
      simp
  rw [hp]
  simp [allZero]

theorem normalizeUnknowns_normalized (p : WordVec) :
    normalizeUnknowns p = none ∨
      ∃ q, normalizeUnknowns p = some q ∧ allZero q = false := by
  unfold normalizeUnknowns
  by_cases hz : allZero p = true
  · exact Or.inl (by simp [hz])
  · have hz' : allZero p = false := by simpa using hz
    exact Or.inr ⟨p, by simp [hz], hz'⟩

theorem setAt_known_normalized (h : HeapVec) (i : Nat) (x : Ternary)
    (hx : x ≠ .Unknown) :
    (h.setAt i x).unknowns = none ∨
      ∃ q, (h.setAt i x).unknowns = some q ∧ allZero q = false := by
  cases x with
  | False =>
      cases hu : h.unknowns with
      | none => exact Or.inl (by simp [setAt, clearUnknowns, hu])
      | some p =>
          let q := p.set (i / 64) (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)
          simpa [setAt, clearUnknowns, hu, q] using normalizeUnknowns_normalized q
  | True =>
      cases hu : h.unknowns with
      | none => exact Or.inl (by simp [setAt, clearUnknowns, hu])
      | some p =>
          let q := p.set (i / 64) (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)
          simpa [setAt, clearUnknowns, hu, q] using normalizeUnknowns_normalized q
  | Unknown => contradiction

theorem unknowns_eq_of_unknownBit_eq_normalized (h₁ h₂ : HeapVec)
    (hw₁ : h₁.WellFormed) (ht₁ : h₁.TailZero)
    (hw₂ : h₂.WellFormed) (ht₂ : h₂.TailZero) (hlen : h₁.len = h₂.len)
    (hnorm₁ : h₁.unknowns = none ∨
      ∃ q, h₁.unknowns = some q ∧ allZero q = false)
    (hnorm₂ : h₂.unknowns = none ∨
      ∃ q, h₂.unknowns = some q ∧ allZero q = false)
    (hbit : ∀ i, h₁.unknownBit i = h₂.unknownBit i) :
    h₁.unknowns = h₂.unknowns := by
  rcases hnorm₁ with hnone₁ | ⟨q₁, hsome₁, hz₁⟩
  · cases hsome₂ : h₂.unknowns with
    | none => rw [hnone₁]
    | some q₂ =>
        exfalso
        have hq₂ : allZero q₂ = true := by
          apply allZero_of_forall_heapBitAt_false
          intro i
          have h₁false : h₁.unknownBit i = false := by
            simp [unknownBit, optionBit, hnone₁]
          have h₂false : h₂.unknownBit i = false := (hbit i).symm.trans h₁false
          simpa [unknownBit, optionBit, hsome₂] using h₂false
        rcases hnorm₂ with hnone₂ | ⟨q₂', hsome₂', hz₂⟩
        · rw [hsome₂] at hnone₂
          cases hnone₂
        · have hq : q₂ = q₂' := Option.some.inj (hsome₂.symm.trans hsome₂')
          rw [hq] at hq₂
          rw [hq₂] at hz₂
          cases hz₂
  · cases hsome₂ : h₂.unknowns with
    | none =>
        exfalso
        have hq₁ : allZero q₁ = true := by
          apply allZero_of_forall_heapBitAt_false
          intro i
          have h₂false : h₂.unknownBit i = false := by
            simp [unknownBit, optionBit, hsome₂]
          have h₁false : h₁.unknownBit i = false := (hbit i).trans h₂false
          simpa [unknownBit, optionBit, hsome₁] using h₁false
        rw [hq₁] at hz₁
        cases hz₁
    | some q₂ =>
        have hunk : h₁.toPacked.unknowns = h₂.toPacked.unknowns := by
          funext i
          by_cases hi : i < h₁.len
          · have hi₂ : i < h₂.len := by omega
            simpa [toPacked, hi, hi₂] using hbit i
          · have hi₂ : ¬ i < h₂.len := by omega
            simp [toPacked, hi, hi₂]
        have hq : q₁ = q₂ :=
          some_eq_of_toPacked_unknowns_eq h₁ h₂ q₁ q₂ hsome₁ hsome₂
            hw₁ ht₁ hw₂ ht₂ hlen hunk
        rw [hsome₁, hq]

theorem allZero_eq_false_of_heapBitAt_true (p : WordVec) (i : Nat)
    (hbit : heapBitAt p i = true) : allZero p = false := by
  by_cases hz : allZero p = true
  · rw [heapBitAt_of_allZero p i hz] at hbit
    cases hbit
  · simpa using hz

theorem setAt_normalized (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    (h.setAt i x).unknowns = none ∨
      ∃ q, (h.setAt i x).unknowns = some q ∧ allZero q = false := by
  cases x with
  | False => exact setAt_known_normalized h i .False (by intro hx; cases hx)
  | True => exact setAt_known_normalized h i .True (by intro hx; cases hx)
  | Unknown =>
      let q := (ensureUnknowns h).set (i / 64)
        (heapWordAt (ensureUnknowns h) (i / 64) ||| WordBits.withBit i)
      have hsome : (h.setAt i .Unknown).unknowns = some q := by
        simp [setAt, q]
      have hbit : heapBitAt q i = true := by
        have hb := unknownBit_setAt_unknown h i hw hi
        simpa [unknownBit, optionBit, setAt, q] using hb
      exact Or.inr ⟨q, hsome, allZero_eq_false_of_heapBitAt_true q i hbit⟩

theorem setAt_setAt_heap_comm (h : HeapVec) (i j : Nat) (x y : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len) (hj : j < h.len)
    (hij : i ≠ j) :
    (h.setAt i x).setAt j y = (h.setAt j y).setAt i x := by
  have hw_i : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have hw_j : (h.setAt j y).WellFormed := h.setAt_wellFormed j y hw
  have ht_i : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  have ht_j : (h.setAt j y).TailZero := h.setAt_tailZero j y hw hj ht
  have hj_i : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hi_j : i < (h.setAt j y).len := by simpa [setAt_len] using hi
  have hw₁ : ((h.setAt i x).setAt j y).WellFormed :=
    HeapVec.setAt_wellFormed (h.setAt i x) j y hw_i
  have hw₂ : ((h.setAt j y).setAt i x).WellFormed :=
    HeapVec.setAt_wellFormed (h.setAt j y) i x hw_j
  have ht₁ : ((h.setAt i x).setAt j y).TailZero :=
    HeapVec.setAt_tailZero (h.setAt i x) j y hw_i hj_i ht_i
  have ht₂ : ((h.setAt j y).setAt i x).TailZero :=
    HeapVec.setAt_tailZero (h.setAt j y) i x hw_j hi_j ht_j
  have hones : ((h.setAt i x).setAt j y).toPacked.ones =
      ((h.setAt j y).setAt i x).toPacked.ones := by
    simpa using congrArg Packed.ones
      (toPacked_setAt_setAt_comm h i j x y hw hi hj hij)
  have hunk : ((h.setAt i x).setAt j y).toPacked.unknowns =
      ((h.setAt j y).setAt i x).toPacked.unknowns := by
    simpa using congrArg Packed.unknowns
      (toPacked_setAt_setAt_comm h i j x y hw hi hj hij)
  have hbits : ∀ k,
      ((h.setAt i x).setAt j y).unknownBit k =
        ((h.setAt j y).setAt i x).unknownBit k := by
    intro k
    by_cases hk : k < h.len
    · have hk₁ : k < ((h.setAt i x).setAt j y).len := by simpa [setAt_len] using hk
      have hk₂ : k < ((h.setAt j y).setAt i x).len := by simpa [setAt_len] using hk
      have hbit := congrFun hunk k
      simp [toPacked, hk₁, hk₂] at hbit
      exact hbit
    · have hge₁ : ((h.setAt i x).setAt j y).len ≤ k := by simpa [setAt_len] using hk
      have hge₂ : ((h.setAt j y).setAt i x).len ≤ k := by simpa [setAt_len] using hk
      exact (ht₁.2 k hge₁).trans (ht₂.2 k hge₂).symm
  have hnorm₁ : ((h.setAt i x).setAt j y).unknowns = none ∨
      ∃ q, ((h.setAt i x).setAt j y).unknowns = some q ∧ allZero q = false :=
    setAt_normalized (h.setAt i x) j y hw_i hj_i
  have hnorm₂ : ((h.setAt j y).setAt i x).unknowns = none ∨
      ∃ q, ((h.setAt j y).setAt i x).unknowns = some q ∧ allZero q = false :=
    setAt_normalized (h.setAt j y) i x hw_j hi_j
  rw [HeapVec.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · simp [setAt_len]
  · exact ones_eq_of_toPacked_ones_eq _ _ hw₁ ht₁ hw₂ ht₂
      (by simp [setAt_len]) hones
  · exact unknowns_eq_of_unknownBit_eq_normalized _ _ hw₁ ht₁ hw₂ ht₂
      (by simp [setAt_len]) hnorm₁ hnorm₂ hbits

theorem setAt_setAt_heap_comm_of_known_known (h : HeapVec) (i j : Nat)
    (x y : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (_hx : x ≠ .Unknown) (_hy : y ≠ .Unknown) :
    (h.setAt i x).setAt j y = (h.setAt j y).setAt i x :=
  setAt_setAt_heap_comm h i j x y hw ht hi hj hij

end HeapVec
end TriPlane

-- @proof-triple positive: allZero_eq_false_of_heapBitAt_true
-- @proof-triple negative: unknowns_eq_of_unknownBit_eq_normalized
-- @proof-triple hardened: allZero_of_forall_heapBitAt_false
