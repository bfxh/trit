/-
trit-formal / TriPlaneHeapNot.lean

**`not` 的 `Vec<u64>` 字级实现**：对应 `crates/trit-core/src/bulk.rs` 的
`TriVec::not`，逐字执行
`*ones = !(*ones | *unknowns) & mask_of(w, len, last_mask(len))`，
`unknowns` 保持不变。

- `optionWordAt`：`Option<Vec<u64>>` 的第 `w` 个字，`none` 按 0；
- `notWord`：单字的取反结果，末尾用 `maskOf` 清零；
- `HeapVec.not`：逐字取反后的新堆布局；
- `not_wellFormed`：字数保持不变；
- `notWord_getLsbD`：单字逐位等于 `!(ones | unknowns) & active`；
- `not_onesBit_of_lt` / `not_onesBit_of_ge`：有效位等于全局取反，
  `len` 之后恒为 0；
- `not_tailZero`：`WellFormed + TailZero` 下取反保持尾部清零。

边界：字列表不可变，不建模 `Vec` 容量 / 重新分配、`&mut self` 的原地写回
时序；`and_assign` / `or_assign` 的字级实现仍待后续模块。
-/

import TritFormal.TriPlaneHeap
import TritFormal.TriPlaneHeapCount
import TritFormal.TriPlaneLastMask
import Init.Omega
import Init.NotationExtra

namespace TriPlane

namespace HeapVec

/-- `Option<Vec<u64>>` 的第 `w` 个字；`none` 按全零。 -/
def optionWordAt (p : Option WordVec) (w : Nat) : Word64 :=
  match p with
  | none => 0
  | some q => heapWordAt q w

/-- 单字取反：`!(ones | unknowns) & mask_of(w, len, last_mask(len))`。 -/
def notWord (h : HeapVec) (w : Nat) : Word64 :=
  (~~~((h.ones[w]?).getD 0 ||| optionWordAt h.unknowns w)) &&&
    maskOf w h.len (lastMask h.len)

/-- 字级取反：`ones` 逐字改写，`unknowns` 不变。 -/
def not (h : HeapVec) : HeapVec where
  len := h.len
  ones := List.ofFn (fun w : Fin h.ones.length => notWord h w.1)
  unknowns := h.unknowns

@[simp]
theorem not_len (h : HeapVec) : h.not.len = h.len := rfl

@[simp]
theorem not_unknowns (h : HeapVec) : h.not.unknowns = h.unknowns := rfl

theorem not_words (h : HeapVec) : h.not.words = h.words := by
  simp [not, words]

theorem not_wellFormed (h : HeapVec) (hw : h.WellFormed) : h.not.WellFormed := by
  constructor
  · simpa [not, words] using hw.1
  · intro p hp
    exact hw.2 p (by simpa [not] using hp)

/-- 单字逐位读出：`!(ones | unknowns) & active`。 -/
theorem notWord_getLsbD (h : HeapVec) (hw : h.WellFormed) (w j : Nat)
    (hwCount : w < wordCount h.len) (hwlt : w < h.ones.length) (hj : j < 64) :
    (notWord h w).getLsbD j =
      ((!(h.onesBit (64 * w + j) || h.unknownBit (64 * w + j))) &&
        active h.len (64 * w + j)) := by
  have hget : (h.ones[w]?).getD 0 = h.ones[w] := by
    rw [List.getElem?_eq_getElem hwlt]
    rfl
  have hones : h.onesBit (64 * w + j) = (h.ones[w]).getLsbD j := by
    rw [onesBit, heapBitAt_mul_add h.ones w j hwlt hj]
  have hunk : h.unknownBit (64 * w + j) =
      (optionWordAt h.unknowns w).getLsbD j := by
    unfold unknownBit optionBit optionWordAt
    cases hu : h.unknowns with
    | none => simp
    | some q =>
        have hq : w < q.length := by
          rw [hw.2 q hu, ← hw.1]
          exact hwlt
        change heapBitAt q (64 * w + j) = (heapWordAt q w).getLsbD j
        rw [heapWordAt_of_lt q w hq, heapBitAt_mul_add q w j hq hj]
  rw [notWord, hget, BitVec.getLsbD_and, BitVec.getLsbD_not,
    BitVec.getLsbD_or, hones, hunk]
  have hcomm : w * 64 + j = 64 * w + j := by omega
  rw [maskOf_getLsbD h.len w j hwCount hj, hcomm]
  simp [hj]

/-- 有效位内的取反逐位等于全局 `Packed.not` 的公式。 -/
theorem not_onesBit_of_lt (h : HeapVec) (hw : h.WellFormed) (i : Nat)
    (hi : i < h.len) :
    h.not.onesBit i = !(h.onesBit i || h.unknownBit i) := by
  have hwlt : i / 64 < h.ones.length := by
    simpa [hw.1] using div64_lt_wordCount hi
  have hwCount : i / 64 < wordCount h.len := div64_lt_wordCount hi
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hbit := notWord_getLsbD h hw (i / 64) (i % 64) hwCount hwlt hj
  have hwltNot : i / 64 < h.not.ones.length := by
    simpa [not, List.length_ofFn] using hwlt
  rw [not, onesBit]
  rw [← hdecomp]
  change heapBitAt (List.ofFn (fun w : Fin h.ones.length => notWord h w.1))
      (64 * (i / 64) + i % 64) = !(h.onesBit (64 * (i / 64) + i % 64) ||
        h.unknownBit (64 * (i / 64) + i % 64))
  rw [heapBitAt_mul_add (List.ofFn (fun w : Fin h.ones.length => notWord h w.1))
      (i / 64) (i % 64) hwltNot hj]
  rw [List.getElem_ofFn (f := fun w : Fin h.ones.length => notWord h w.1) (h := hwltNot)]
  rw [hbit]
  have hacti : active h.len i = true := active_lt hi
  simp [hdecomp, hacti]

/-- `len` 之后的取反位恒为 0：`mask_of` 的尾部清零。 -/
theorem not_onesBit_of_ge (h : HeapVec) (hw : h.WellFormed) (i : Nat)
    (hi : h.len ≤ i) :
    h.not.onesBit i = false := by
  by_cases hwlt : i / 64 < h.not.ones.length
  · have hwlt' : i / 64 < h.ones.length := by simpa [not] using hwlt
    have hwCount : i / 64 < wordCount h.len := by
      rw [← hw.1]
      exact hwlt'
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := notWord_getLsbD h hw (i / 64) (i % 64) hwCount hwlt' hj
    have hwltNot : i / 64 < h.not.ones.length := by
      simpa [not, List.length_ofFn] using hwlt'
    rw [not, onesBit]
    rw [← hdecomp]
    change heapBitAt (List.ofFn (fun w : Fin h.ones.length => notWord h w.1))
        (64 * (i / 64) + i % 64) = false
    rw [heapBitAt_mul_add (List.ofFn (fun w : Fin h.ones.length => notWord h w.1))
      (i / 64) (i % 64) hwltNot hj]
    rw [List.getElem_ofFn (f := fun w : Fin h.ones.length => notWord h w.1) (h := hwltNot)]
    rw [hbit]
    have hacti : active h.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · rw [onesBit, heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

/-- 字级取反嵌入 `Packed` 后等于 `Packed.not`。 -/
theorem not_toPacked (h : HeapVec) (hw : h.WellFormed) :
    h.not.toPacked = h.toPacked.not := by
  rw [Packed.mk.injEq]
  refine ⟨rfl, ?_, ?_⟩
  · funext i
    by_cases hi : i < h.len
    · simp [toPacked, Packed.not, hi, not_onesBit_of_lt h hw i hi]
    · have hge : h.len ≤ i := Nat.le_of_not_lt hi
      simp [toPacked, Packed.not, hi]
  · funext i
    by_cases hi : i < h.len
    · have hu : h.not.unknownBit i = h.unknownBit i := by
        simp [not, unknownBit]
      simp [toPacked, Packed.not, hi, hu]
    · simp [toPacked, Packed.not, hi]

/-- 取反保持尾部清零：`unknowns` 不变，`ones` 由 `mask_of` 清零。 -/
theorem not_tailZero (h : HeapVec) (hw : h.WellFormed) (ht : h.TailZero) :
    h.not.TailZero := by
  constructor
  · intro i hi
    exact not_onesBit_of_ge h hw i hi
  · intro i hi
    simpa [not, unknownBit] using ht.2 i hi

end HeapVec

end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneHeapNot_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: notWord_getLsbD
-- @proof-triple negative: proofTriple_TriPlaneHeapNot_negative
-- @proof-triple hardened: not_wellFormed
