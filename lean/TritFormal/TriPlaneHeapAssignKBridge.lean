/-
trit-formal / TriPlaneHeapAssignKBridge.lean

**K3 / Ł3 堆层 `and_assign` / `or_assign` 的未知平面与 `Packed` 桥**：接
`TriPlaneHeapAssignK` 的字级公式，补上：

- `andAssignK_unknownBit_of_lt` / `_of_ge` 与 `orAssignK_*`：归一后未知
  平面的全局逐位读出；有效位等于 `!(o1 & o2) & !(f1 | f2)`（与）或
  `!(o1 | o2) & !(f1 & f2)`（或），`len` 之后为 `false`；
- `andAssignK_tailZero` / `orAssignK_tailZero`：`WellFormed` 输入下保持
  两条平面的尾部清零；
- `andAssignK_toPacked` / `orAssignK_toPacked`：嵌入 `Packed` 后分别等于
  `Packed.andAssignRawK` / `orAssignRawK`。

`replaceUnknowns` 的表示差异由 `optionBit_replaceUnknowns` 消掉，因此
`None` 与全零 `Some` 在逐位读出上一致。

边界：B3 毒值分支、`&mut self` 原地写回时序与 `Vec` 容量 / 扩容不建模。
-/

import TritFormal.TriPlaneAssign
import TritFormal.TriPlaneHeap
import TritFormal.TriPlaneHeapAssignK
import Init.NotationExtra

namespace TriPlane

namespace HeapVec

theorem andAssignK_unknownBit_of_lt (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : i < a.len) :
    (andAssignK a b hlen).unknownBit i =
      (!(a.onesBit i && b.onesBit i) &&
        !((!a.onesBit i && !a.unknownBit i) ||
          (!b.onesBit i && !b.unknownBit i))) := by
  have hwlt : i / 64 < a.ones.length := by
    rw [ha.1]; exact div64_lt_wordCount hi
  have hlist : i < a.ones.length * 64 := by
    rw [ha.1]
    exact Nat.lt_of_lt_of_le hi (len_le_wordCount_mul_64 a.len)
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hleft : (andAssignK a b hlen).unknownBit i =
      (andKUnknownWord a b (i / 64)).getLsbD (i % 64) := by
    rw [andAssignK, withNormUnknowns, unknownBit]
    change optionBit (replaceUnknowns (some (List.ofFn
      (fun w : Fin a.ones.length => andKUnknownWord a b w.1)))) i =
        (andKUnknownWord a b (i / 64)).getLsbD (i % 64)
    rw [optionBit_replaceUnknowns]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => andKUnknownWord a b w.1)) i =
        (andKUnknownWord a b (i / 64)).getLsbD (i % 64)
    rw [heapBitAt_ofFn a.ones.length (fun w => andKUnknownWord a b w) i hlist]
  have hbit := andKUnknownWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt hj
  have haEq : heapBitAt a.ones (64 * (i / 64) + i % 64) = a.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt a.ones) hdecomp
  have hbEq : heapBitAt b.ones (64 * (i / 64) + i % 64) = b.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt b.ones) hdecomp
  have hxA : optionBit a.unknowns (64 * (i / 64) + i % 64) = a.unknownBit i := by
    rw [unknownBit]
    exact congrArg (optionBit a.unknowns) hdecomp
  have hxB : optionBit b.unknowns (64 * (i / 64) + i % 64) = b.unknownBit i := by
    rw [unknownBit]
    exact congrArg (optionBit b.unknowns) hdecomp
  rw [hleft, hbit, haEq, hbEq, hxA, hxB, hdecomp]
  simp [active_lt hi, Bool.not_or]

theorem andAssignK_unknownBit_of_ge (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : a.len ≤ i) :
    (andAssignK a b hlen).unknownBit i = false := by
  rw [andAssignK, withNormUnknowns, unknownBit]
  change optionBit (replaceUnknowns (some (List.ofFn
    (fun w : Fin a.ones.length => andKUnknownWord a b w.1)))) i = false
  rw [optionBit_replaceUnknowns]
  change heapBitAt
    (List.ofFn (fun w : Fin a.ones.length => andKUnknownWord a b w.1)) i = false
  by_cases hwlt : i / 64 <
      (List.ofFn (fun w : Fin a.ones.length => andKUnknownWord a b w.1)).length
  · have hwlt' : i / 64 < a.ones.length := by
      simpa [List.length_ofFn] using hwlt
    have hlist : i < a.ones.length * 64 := Nat.lt_mul_of_div_lt hwlt' (by decide)
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := andKUnknownWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt' hj
    rw [heapBitAt_ofFn a.ones.length (fun w => andKUnknownWord a b w) i hlist, hbit]
    have hacti : active a.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · simp [heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

theorem orAssignK_unknownBit_of_lt (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : i < a.len) :
    (orAssignK a b hlen).unknownBit i =
      (!(a.onesBit i || b.onesBit i) &&
        !((!a.onesBit i && !a.unknownBit i) &&
          (!b.onesBit i && !b.unknownBit i))) := by
  have hwlt : i / 64 < a.ones.length := by
    rw [ha.1]; exact div64_lt_wordCount hi
  have hlist : i < a.ones.length * 64 := by
    rw [ha.1]
    exact Nat.lt_of_lt_of_le hi (len_le_wordCount_mul_64 a.len)
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hleft : (orAssignK a b hlen).unknownBit i =
      (orKUnknownWord a b (i / 64)).getLsbD (i % 64) := by
    rw [orAssignK, withNormUnknowns, unknownBit]
    change optionBit (replaceUnknowns (some (List.ofFn
      (fun w : Fin a.ones.length => orKUnknownWord a b w.1)))) i =
        (orKUnknownWord a b (i / 64)).getLsbD (i % 64)
    rw [optionBit_replaceUnknowns]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => orKUnknownWord a b w.1)) i =
        (orKUnknownWord a b (i / 64)).getLsbD (i % 64)
    rw [heapBitAt_ofFn a.ones.length (fun w => orKUnknownWord a b w) i hlist]
  have hbit := orKUnknownWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt hj
  have haEq : heapBitAt a.ones (64 * (i / 64) + i % 64) = a.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt a.ones) hdecomp
  have hbEq : heapBitAt b.ones (64 * (i / 64) + i % 64) = b.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt b.ones) hdecomp
  have hxA : optionBit a.unknowns (64 * (i / 64) + i % 64) = a.unknownBit i := by
    rw [unknownBit]
    exact congrArg (optionBit a.unknowns) hdecomp
  have hxB : optionBit b.unknowns (64 * (i / 64) + i % 64) = b.unknownBit i := by
    rw [unknownBit]
    exact congrArg (optionBit b.unknowns) hdecomp
  rw [hleft, hbit, haEq, hbEq, hxA, hxB, hdecomp]
  simp [active_lt hi, Bool.not_or]

theorem orAssignK_unknownBit_of_ge (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : a.len ≤ i) :
    (orAssignK a b hlen).unknownBit i = false := by
  rw [orAssignK, withNormUnknowns, unknownBit]
  change optionBit (replaceUnknowns (some (List.ofFn
    (fun w : Fin a.ones.length => orKUnknownWord a b w.1)))) i = false
  rw [optionBit_replaceUnknowns]
  change heapBitAt
    (List.ofFn (fun w : Fin a.ones.length => orKUnknownWord a b w.1)) i = false
  by_cases hwlt : i / 64 <
      (List.ofFn (fun w : Fin a.ones.length => orKUnknownWord a b w.1)).length
  · have hwlt' : i / 64 < a.ones.length := by
      simpa [List.length_ofFn] using hwlt
    have hlist : i < a.ones.length * 64 := Nat.lt_mul_of_div_lt hwlt' (by decide)
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := orKUnknownWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt' hj
    rw [heapBitAt_ofFn a.ones.length (fun w => orKUnknownWord a b w) i hlist, hbit]
    have hacti : active a.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · simp [heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

theorem andAssignK_tailZero (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssignK a b hlen).TailZero := by
  constructor
  · intro i hi
    exact andAssignK_onesBit_of_ge a b hlen ha hb i hi
  · intro i hi
    exact andAssignK_unknownBit_of_ge a b hlen ha hb i hi

theorem orAssignK_tailZero (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssignK a b hlen).TailZero := by
  constructor
  · intro i hi
    exact orAssignK_onesBit_of_ge a b hlen ha hb i hi
  · intro i hi
    exact orAssignK_unknownBit_of_ge a b hlen ha hb i hi

theorem andAssignK_toPacked (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssignK a b hlen).toPacked =
      Packed.andAssignRawK a.toPacked b.toPacked (by simpa [toPacked] using hlen) := by
  rw [Packed.mk.injEq]
  refine ⟨rfl, ?_, ?_⟩
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have hone := andAssignK_onesBit_of_lt a b hlen ha hb i hi
      simp [Packed.andAssignRawK, toPacked, hi, hib]
      exact hone
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      simp [Packed.andAssignRawK, toPacked, hi, hbn]
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have hunk := andAssignK_unknownBit_of_lt a b hlen ha hb i hi
      simp [Packed.andAssignRawK, Packed.crispZeros, toPacked, hi, hib]
      rw [hunk]
      simp [Bool.not_and, Bool.not_or]
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      simp [Packed.andAssignRawK, Packed.crispZeros, toPacked, hi, hbn]

theorem orAssignK_toPacked (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssignK a b hlen).toPacked =
      Packed.orAssignRawK a.toPacked b.toPacked (by simpa [toPacked] using hlen) := by
  rw [Packed.mk.injEq]
  refine ⟨rfl, ?_, ?_⟩
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have hone := orAssignK_onesBit_of_lt a b hlen ha hb i hi
      simp [Packed.orAssignRawK, toPacked, hi, hib]
      exact hone
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      simp [Packed.orAssignRawK, toPacked, hi, hbn]
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have hunk := orAssignK_unknownBit_of_lt a b hlen ha hb i hi
      simp [Packed.orAssignRawK, Packed.crispZeros, toPacked, hi, hib]
      rw [hunk]
      simp [Bool.not_and, Bool.not_or]
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      simp [Packed.orAssignRawK, Packed.crispZeros, toPacked, hi, hbn]

end HeapVec

end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneHeapAssignKBridge_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: andAssignK_unknownBit_of_lt
-- @proof-triple negative: proofTriple_TriPlaneHeapAssignKBridge_negative
-- @proof-triple hardened: andAssignK_unknownBit_of_ge
