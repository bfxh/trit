/-
trit-formal / TriPlaneHeapAssignBinary.lean

**纯二值堆的 `and_assign` / `or_assign` 字级实现**：对应
`crates/trit-core/src/bulk.rs` 的 `both_binary` 分支，即
`self.unknowns.is_none() && other.unknowns.is_none()`。

Rust 在进入逐字循环前先算 `mask = last_mask(len)`，每个字执行
`o = (o1 & o2) & mask_of(w, len, mask)`（或 `o1 | o2`），
`new_unknowns = None`。本文件把这一分支固定成 `HeapVec` 字列表：

- `binaryAndWord` / `binaryOrWord`：单字的掩码与 / 或；
- `andAssignBinary` / `orAssignBinary`：逐字改写 `ones`，`unknowns = none`；
- `*_onesBit_of_ge`：`len` 之后由 `mask_of` 清零；
- `*_tailZero`：纯二值输入下保持尾部清零；
- `*_toPacked`：嵌入 `Packed` 后分别等于 `Packed.andK` / `Packed.orK`。

边界：只覆盖 `both_binary` 分支；一侧或两侧有未知平面时的 K3 / B3
字级公式（`f1` / `f2` / `x_out` / `replace_unknowns`）仍待后续模块。
`&mut self` 的原地写回时序、`Vec` 容量 / 扩容不建模。
-/

import TritFormal.TriPlaneAssign
import TritFormal.TriPlaneHeap
import TritFormal.TriPlaneHeapCount
import TritFormal.TriPlaneLastMask
import Init.Omega
import Init.NotationExtra

namespace TriPlane

namespace HeapVec

/-- 纯二值 `and_assign` 的单字：`(o1 & o2) & mask_of(w, len, last_mask(len))`。 -/
def binaryAndWord (a b : HeapVec) (w : Nat) : Word64 :=
  (heapWordAt a.ones w &&& heapWordAt b.ones w) &&&
    maskOf w a.len (lastMask a.len)

/-- 纯二值 `or_assign` 的单字：`(o1 | o2) & mask_of(w, len, last_mask(len))`。 -/
def binaryOrWord (a b : HeapVec) (w : Nat) : Word64 :=
  (heapWordAt a.ones w ||| heapWordAt b.ones w) &&&
    maskOf w a.len (lastMask a.len)

/-- `both_binary` 分支的 `and_assign`：逐字掩码与，`unknowns = none`。 -/
def andAssignBinary (a b : HeapVec) (_hlen : a.len = b.len) : HeapVec where
  len := a.len
  ones := List.ofFn (fun w : Fin a.ones.length => binaryAndWord a b w.1)
  unknowns := none

/-- `both_binary` 分支的 `or_assign`：逐字掩码或，`unknowns = none`。 -/
def orAssignBinary (a b : HeapVec) (_hlen : a.len = b.len) : HeapVec where
  len := a.len
  ones := List.ofFn (fun w : Fin a.ones.length => binaryOrWord a b w.1)
  unknowns := none

@[simp]
theorem andAssignBinary_len (a b : HeapVec) (hlen : a.len = b.len) :
    (andAssignBinary a b hlen).len = a.len := rfl

@[simp]
theorem andAssignBinary_unknowns (a b : HeapVec) (hlen : a.len = b.len) :
    (andAssignBinary a b hlen).unknowns = none := rfl

@[simp]
theorem orAssignBinary_len (a b : HeapVec) (hlen : a.len = b.len) :
    (orAssignBinary a b hlen).len = a.len := rfl

@[simp]
theorem orAssignBinary_unknowns (a b : HeapVec) (hlen : a.len = b.len) :
    (orAssignBinary a b hlen).unknowns = none := rfl

theorem andAssignBinary_wellFormed (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) : (andAssignBinary a b hlen).WellFormed := by
  constructor
  · simp [andAssignBinary, ha.1]
  · intro p hp
    simp [andAssignBinary] at hp

theorem orAssignBinary_wellFormed (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) : (orAssignBinary a b hlen).WellFormed := by
  constructor
  · simp [orAssignBinary, ha.1]
  · intro p hp
    simp [orAssignBinary] at hp

/-- 纯二值与的单字逐位：`(o1 & o2) & active`。 -/
theorem binaryAndWord_getLsbD (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (w j : Nat)
    (hwlt : w < a.ones.length) (hj : j < 64) :
    (binaryAndWord a b w).getLsbD j =
      ((heapBitAt a.ones (64 * w + j) && heapBitAt b.ones (64 * w + j)) &&
        active a.len (64 * w + j)) := by
  have hwb : w < b.ones.length := by
    rw [hb.1, ← hlen, ← ha.1]; exact hwlt
  have haWord : heapWordAt a.ones w = a.ones[w] := heapWordAt_of_lt a.ones w hwlt
  have hbWord : heapWordAt b.ones w = b.ones[w] := heapWordAt_of_lt b.ones w hwb
  rw [binaryAndWord, haWord, hbWord, BitVec.getLsbD_and,
    heapBitAt_mul_add a.ones w j hwlt hj, heapBitAt_mul_add b.ones w j hwb hj]
  have hcomm : w * 64 + j = 64 * w + j := by omega
  have hwCount : w < wordCount a.len := by
    rw [← ha.1]; exact hwlt
  rw [maskOf_getLsbD a.len w j hwCount hj, hcomm]
  simp [Bool.and_assoc]

/-- 纯二值或的单字逐位：`(o1 | o2) & active`。 -/
theorem binaryOrWord_getLsbD (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (w j : Nat)
    (hwlt : w < a.ones.length) (hj : j < 64) :
    (binaryOrWord a b w).getLsbD j =
      ((heapBitAt a.ones (64 * w + j) || heapBitAt b.ones (64 * w + j)) &&
        active a.len (64 * w + j)) := by
  have hwb : w < b.ones.length := by
    rw [hb.1, ← hlen, ← ha.1]; exact hwlt
  have haWord : heapWordAt a.ones w = a.ones[w] := heapWordAt_of_lt a.ones w hwlt
  have hbWord : heapWordAt b.ones w = b.ones[w] := heapWordAt_of_lt b.ones w hwb
  rw [binaryOrWord, haWord, hbWord, BitVec.getLsbD_and, BitVec.getLsbD_or,
    heapBitAt_mul_add a.ones w j hwlt hj, heapBitAt_mul_add b.ones w j hwb hj]
  have hcomm : w * 64 + j = 64 * w + j := by omega
  have hwCount : w < wordCount a.len := by
    rw [← ha.1]; exact hwlt
  rw [maskOf_getLsbD a.len w j hwCount hj, hcomm]

/-- `List.ofFn` 字列表在任意全局位上的读出。 -/
theorem heapBitAt_ofFn (n : Nat) (f : Nat → Word64) (i : Nat)
    (hi : i < n * 64) :
    heapBitAt (List.ofFn (fun w : Fin n => f w.1)) i =
      (f (i / 64)).getLsbD (i % 64) := by
  have hw : i / 64 < (List.ofFn (fun w : Fin n => f w.1)).length := by
    rw [List.length_ofFn]
    exact Nat.div_lt_of_lt_mul (by simpa [Nat.mul_comm] using hi)
  simp [heapBitAt, List.getElem?_eq_getElem hw, List.getElem_ofFn]

theorem andAssignBinary_onesBit_of_lt (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : i < a.len) :
    (andAssignBinary a b hlen).onesBit i = (a.onesBit i && b.onesBit i) := by
  have hwlt : i / 64 < a.ones.length := by
    rw [ha.1]; exact div64_lt_wordCount hi
  have hlist : i < a.ones.length * 64 := by
    rw [ha.1]
    exact Nat.lt_of_lt_of_le hi (len_le_wordCount_mul_64 a.len)
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hleft : (andAssignBinary a b hlen).onesBit i =
      (binaryAndWord a b (i / 64)).getLsbD (i % 64) := by
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => binaryAndWord a b w.1)) i =
        (binaryAndWord a b (i / 64)).getLsbD (i % 64)
    rw [heapBitAt_ofFn a.ones.length (fun w => binaryAndWord a b w) i hlist]
  have hbit := binaryAndWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt hj
  have haEq : heapBitAt a.ones (64 * (i / 64) + i % 64) = a.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt a.ones) hdecomp
  have hbEq : heapBitAt b.ones (64 * (i / 64) + i % 64) = b.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt b.ones) hdecomp
  rw [hleft, hbit, haEq, hbEq, hdecomp]
  simp [active_lt hi]

theorem orAssignBinary_onesBit_of_lt (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : i < a.len) :
    (orAssignBinary a b hlen).onesBit i = (a.onesBit i || b.onesBit i) := by
  have hwlt : i / 64 < a.ones.length := by
    rw [ha.1]; exact div64_lt_wordCount hi
  have hlist : i < a.ones.length * 64 := by
    rw [ha.1]
    exact Nat.lt_of_lt_of_le hi (len_le_wordCount_mul_64 a.len)
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hleft : (orAssignBinary a b hlen).onesBit i =
      (binaryOrWord a b (i / 64)).getLsbD (i % 64) := by
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => binaryOrWord a b w.1)) i =
        (binaryOrWord a b (i / 64)).getLsbD (i % 64)
    rw [heapBitAt_ofFn a.ones.length (fun w => binaryOrWord a b w) i hlist]
  have hbit := binaryOrWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt hj
  have haEq : heapBitAt a.ones (64 * (i / 64) + i % 64) = a.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt a.ones) hdecomp
  have hbEq : heapBitAt b.ones (64 * (i / 64) + i % 64) = b.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt b.ones) hdecomp
  rw [hleft, hbit, haEq, hbEq, hdecomp]
  simp [active_lt hi]

theorem andAssignBinary_onesBit_of_ge (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : a.len ≤ i) :
    (andAssignBinary a b hlen).onesBit i = false := by
  by_cases hwlt : i / 64 < (andAssignBinary a b hlen).ones.length
  · have hwlt' : i / 64 < a.ones.length := by simpa [andAssignBinary] using hwlt
    have hlist : i < a.ones.length * 64 := Nat.lt_mul_of_div_lt hwlt' (by decide)
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := binaryAndWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt' hj
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => binaryAndWord a b w.1)) i = false
    rw [heapBitAt_ofFn a.ones.length (fun w => binaryAndWord a b w) i hlist, hbit]
    have hacti : active a.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · simp [onesBit, heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

theorem orAssignBinary_onesBit_of_ge (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : a.len ≤ i) :
    (orAssignBinary a b hlen).onesBit i = false := by
  by_cases hwlt : i / 64 < (orAssignBinary a b hlen).ones.length
  · have hwlt' : i / 64 < a.ones.length := by simpa [orAssignBinary] using hwlt
    have hlist : i < a.ones.length * 64 := Nat.lt_mul_of_div_lt hwlt' (by decide)
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := binaryOrWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt' hj
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => binaryOrWord a b w.1)) i = false
    rw [heapBitAt_ofFn a.ones.length (fun w => binaryOrWord a b w) i hlist, hbit]
    have hacti : active a.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · simp [onesBit, heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

@[simp]
theorem andAssignBinary_unknownBit (a b : HeapVec) (hlen : a.len = b.len) (i : Nat) :
    (andAssignBinary a b hlen).unknownBit i = false := by
  simp [andAssignBinary, unknownBit, optionBit]

@[simp]
theorem orAssignBinary_unknownBit (a b : HeapVec) (hlen : a.len = b.len) (i : Nat) :
    (orAssignBinary a b hlen).unknownBit i = false := by
  simp [orAssignBinary, unknownBit, optionBit]

theorem andAssignBinary_tailZero (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssignBinary a b hlen).TailZero := by
  constructor
  · intro i hi
    exact andAssignBinary_onesBit_of_ge a b hlen ha hb i hi
  · intro i hi
    simp [andAssignBinary, unknownBit, optionBit]

theorem orAssignBinary_tailZero (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssignBinary a b hlen).TailZero := by
  constructor
  · intro i hi
    exact orAssignBinary_onesBit_of_ge a b hlen ha hb i hi
  · intro i hi
    simp [orAssignBinary, unknownBit, optionBit]

/-- 纯二值堆的未知平面必为空。 -/
@[simp]
theorem unknownBit_eq_false_of_unknowns_none (h : HeapVec) (hn : h.unknowns = none)
    (i : Nat) : h.unknownBit i = false := by
  simp [unknownBit, optionBit, hn]

@[simp]
theorem toPacked_ones_of_lt (h : HeapVec) (i : Nat) (hi : i < h.len) :
    h.toPacked.ones i = h.onesBit i := by
  simp [toPacked, hi]

@[simp]
theorem toPacked_ones_of_ge (h : HeapVec) (i : Nat) (hi : ¬ i < h.len) :
    h.toPacked.ones i = false := by
  simp [toPacked, hi]

@[simp]
theorem toPacked_unknowns_of_lt (h : HeapVec) (i : Nat) (hi : i < h.len) :
    h.toPacked.unknowns i = h.unknownBit i := by
  simp [toPacked, hi]

@[simp]
theorem toPacked_unknowns_of_ge (h : HeapVec) (i : Nat) (hi : ¬ i < h.len) :
    h.toPacked.unknowns i = false := by
  simp [toPacked, hi]

/-- 纯二值与的字列表嵌入 `Packed` 后等于 `Packed.andK`。 -/
theorem andAssignBinary_toPacked (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    (andAssignBinary a b hlen).toPacked =
      Packed.andK a.toPacked b.toPacked (by simpa [toPacked] using hlen) := by
  rw [Packed.mk.injEq]
  refine ⟨rfl, ?_, ?_⟩
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have hone := andAssignBinary_onesBit_of_lt a b hlen ha hb i hi
      have hout : (andAssignBinary a b hlen).toPacked.ones i =
          (a.onesBit i && b.onesBit i) := by
        simp [toPacked, hi, hone]
      simp [Packed.andK, Packed.crispOnes, Packed.crispZeros, hout, hi, hib, hna, hnb]
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      have hout : (andAssignBinary a b hlen).toPacked.ones i = false := by
        simp [toPacked, hi]
      simp [Packed.andK, Packed.crispOnes, Packed.crispZeros, hi, hbn]
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have houtu : (andAssignBinary a b hlen).toPacked.unknowns i = false := by
        simp [toPacked, andAssignBinary_unknownBit]
      simp [Packed.andK, Packed.crispOnes, Packed.crispZeros, houtu, hi, hib, hna, hnb]
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      have houtu : (andAssignBinary a b hlen).toPacked.unknowns i = false := by
        simp [toPacked]
      simp [Packed.andK, Packed.crispOnes, Packed.crispZeros, hi, hbn]

/-- 纯二值或的字列表嵌入 `Packed` 后等于 `Packed.orK`。 -/
theorem orAssignBinary_toPacked (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    (orAssignBinary a b hlen).toPacked =
      Packed.orK a.toPacked b.toPacked (by simpa [toPacked] using hlen) := by
  rw [Packed.mk.injEq]
  refine ⟨rfl, ?_, ?_⟩
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have hone := orAssignBinary_onesBit_of_lt a b hlen ha hb i hi
      have hout : (orAssignBinary a b hlen).toPacked.ones i =
          (a.onesBit i || b.onesBit i) := by
        simp [toPacked, hi, hone]
      simp [Packed.orK, Packed.crispOnes, Packed.crispZeros, hout, hi, hib, hna, hnb]
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      have hout : (orAssignBinary a b hlen).toPacked.ones i = false := by
        simp [toPacked, hi]
      simp [Packed.orK, Packed.crispOnes, Packed.crispZeros, hi, hbn]
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have houtu : (orAssignBinary a b hlen).toPacked.unknowns i = false := by
        simp [toPacked, orAssignBinary_unknownBit]
      simp [Packed.orK, Packed.crispOnes, Packed.crispZeros, houtu, hi, hib, hna, hnb]
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      have houtu : (orAssignBinary a b hlen).toPacked.unknowns i = false := by
        simp [toPacked]
      simp [Packed.orK, Packed.crispOnes, Packed.crispZeros, hi, hbn]

end HeapVec

end TriPlane

-- @proof-triple positive: unknownBit_eq_false_of_unknowns_none
-- @proof-triple negative: toPacked_ones_of_ge
-- @proof-triple hardened: andAssignBinary_wellFormed
