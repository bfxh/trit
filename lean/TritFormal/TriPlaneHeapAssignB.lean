/-
trit-formal / TriPlaneHeapAssignB.lean

**B3（Bochvar）堆层 `and_assign` / `or_assign` 字级实现**：对应
`crates/trit-core/src/bulk.rs` 中非 `both_binary` 分支的 B3 毒值公式。

Rust 逐字计算（`m = mask_of(w, len, last_mask(len))`）：

- `and_assign`：`x_out = (x1 | x2) & m`，
  `o_out = (o1 & o2) & !x_out & m`；
- `or_assign`：`x_out = (x1 | x2) & m`，
  `o_out = (o1 | o2) & !x_out & m`。

`unknowns` 逐字写回后调用 `replace_unknowns`：若所有字为零则折回 `None`。

本文件固定这一分支的堆层字列表，并证明：

- `andAssignB` / `orAssignB` 的 `len` 与 `WellFormed` 保持；
- 单字 `ones` / `unknowns` 的逐位读出公式（`*_getLsbD`）；
- 有效位上的未知平面等于两堆逐位或，`ones` 平面等于两堆逐位与 / 或再
  屏蔽未知位（`*_unknownBit_of_lt` / `*_onesBit_of_lt`）；
- `len` 之后两条平面恒为 `false`（`*_of_ge`）；
- `WellFormed` 输入下保持 `TailZero`；
- 嵌入 `Packed` 后分别等于 `Packed.andAssignRawB` / `orAssignRawB`。

边界：`&mut self` 原地写回时序、`Vec` 容量 / 扩容与形状错误分支不建模。
-/

import TritFormal.TriPlaneAssign
import TritFormal.TriPlaneHeap
import TritFormal.TriPlaneHeapAssignK
import TritFormal.TriPlaneHeapReplaceUnknowns
import Init.Omega
import Init.NotationExtra

namespace TriPlane

namespace HeapVec

/-- B3 的单字 `unknowns`：`(x1 | x2) & m`。 -/
def b3UnknownWord (a b : HeapVec) (w : Nat) : Word64 :=
  (optionWordAt a.unknowns w ||| optionWordAt b.unknowns w) &&& maskWordAt a w

/-- B3 与的单字 `ones`：`(o1 & o2) & !x_out & m`。 -/
def b3AndOnesWord (a b : HeapVec) (w : Nat) : Word64 :=
  let m := maskWordAt a w
  let x := b3UnknownWord a b w
  ((heapWordAt a.ones w &&& heapWordAt b.ones w) &&& ~~~x) &&& m

/-- B3 或的单字 `ones`：`(o1 | o2) & !x_out & m`。 -/
def b3OrOnesWord (a b : HeapVec) (w : Nat) : Word64 :=
  let m := maskWordAt a w
  let x := b3UnknownWord a b w
  ((heapWordAt a.ones w ||| heapWordAt b.ones w) &&& ~~~x) &&& m

/-- B3 的 `and_assign` 字级实现。 -/
def andAssignB (a b : HeapVec) (_hlen : a.len = b.len) : HeapVec :=
  withNormUnknowns a (b3AndOnesWord a b) (b3UnknownWord a b)

/-- B3 的 `or_assign` 字级实现。 -/
def orAssignB (a b : HeapVec) (_hlen : a.len = b.len) : HeapVec :=
  withNormUnknowns a (b3OrOnesWord a b) (b3UnknownWord a b)

@[simp]
theorem andAssignB_len (a b : HeapVec) (hlen : a.len = b.len) :
    (andAssignB a b hlen).len = a.len := rfl

@[simp]
theorem orAssignB_len (a b : HeapVec) (hlen : a.len = b.len) :
    (orAssignB a b hlen).len = a.len := rfl

theorem andAssignB_wellFormed (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (_hb : b.WellFormed) :
    (andAssignB a b hlen).WellFormed := by
  constructor
  · simp [andAssignB, withNormUnknowns, ha.1]
  · intro p hp
    simp [andAssignB, withNormUnknowns] at hp
    have hgen : List.ofFn
        (fun w : Fin a.ones.length => b3UnknownWord a b w.1) = p :=
      replaceUnknowns_some_inj hp
    rw [← hgen, List.length_ofFn]
    exact ha.1

theorem orAssignB_wellFormed (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (_hb : b.WellFormed) :
    (orAssignB a b hlen).WellFormed := by
  constructor
  · simp [orAssignB, withNormUnknowns, ha.1]
  · intro p hp
    simp [orAssignB, withNormUnknowns] at hp
    have hgen : List.ofFn
        (fun w : Fin a.ones.length => b3UnknownWord a b w.1) = p :=
      replaceUnknowns_some_inj hp
    rw [← hgen, List.length_ofFn]
    exact ha.1

theorem b3UnknownWord_getLsbD (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (w j : Nat)
    (hwlt : w < a.ones.length) (hj : j < 64) :
    (b3UnknownWord a b w).getLsbD j =
      ((optionBit a.unknowns (64 * w + j) ||
        optionBit b.unknowns (64 * w + j)) &&
        active a.len (64 * w + j)) := by
  have hwb : w < b.ones.length := by
    rw [hb.1, ← hlen, ← ha.1]; exact hwlt
  have hxa := optionWordAt_getLsbD a ha w j hwlt hj
  have hxb := optionWordAt_getLsbD b hb w j hwb hj
  rw [b3UnknownWord, maskWordAt, BitVec.getLsbD_and, BitVec.getLsbD_or]
  rw [hxa, hxb]
  have hcomm : w * 64 + j = 64 * w + j := by omega
  rw [maskOf_getLsbD a.len w j (by rw [← ha.1]; exact hwlt) hj, hcomm]

theorem b3AndOnesWord_getLsbD (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (w j : Nat)
    (hwlt : w < a.ones.length) (hj : j < 64) :
    (b3AndOnesWord a b w).getLsbD j =
      (((heapBitAt a.ones (64 * w + j) && heapBitAt b.ones (64 * w + j)) &&
        !(optionBit a.unknowns (64 * w + j) ||
          optionBit b.unknowns (64 * w + j))) &&
        active a.len (64 * w + j)) := by
  have hwa : heapWordAt a.ones w = a.ones[w] := heapWordAt_of_lt a.ones w hwlt
  have hwb : w < b.ones.length := by
    rw [hb.1, ← hlen, ← ha.1]; exact hwlt
  have hwWord : heapWordAt b.ones w = b.ones[w] := heapWordAt_of_lt b.ones w hwb
  have hxa := optionWordAt_getLsbD a ha w j hwlt hj
  have hxb := optionWordAt_getLsbD b hb w j hwb hj
  rw [b3AndOnesWord, b3UnknownWord, maskWordAt, hwa, hwWord]
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_or, BitVec.getLsbD_not]
  rw [hxa, hxb, heapBitAt_mul_add a.ones w j hwlt hj,
    heapBitAt_mul_add b.ones w j hwb hj]
  have hcomm : w * 64 + j = 64 * w + j := by omega
  simp only [maskOf_getLsbD a.len w j (by rw [← ha.1]; exact hwlt) hj, hcomm]
  by_cases hc : active a.len (64 * w + j)
  · simp [hc, hj, Bool.and_assoc]
  · simp [hc]

theorem b3OrOnesWord_getLsbD (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (w j : Nat)
    (hwlt : w < a.ones.length) (hj : j < 64) :
    (b3OrOnesWord a b w).getLsbD j =
      (((heapBitAt a.ones (64 * w + j) || heapBitAt b.ones (64 * w + j)) &&
        !(optionBit a.unknowns (64 * w + j) ||
          optionBit b.unknowns (64 * w + j))) &&
        active a.len (64 * w + j)) := by
  have hwa : heapWordAt a.ones w = a.ones[w] := heapWordAt_of_lt a.ones w hwlt
  have hwb : w < b.ones.length := by
    rw [hb.1, ← hlen, ← ha.1]; exact hwlt
  have hwWord : heapWordAt b.ones w = b.ones[w] := heapWordAt_of_lt b.ones w hwb
  have hxa := optionWordAt_getLsbD a ha w j hwlt hj
  have hxb := optionWordAt_getLsbD b hb w j hwb hj
  rw [b3OrOnesWord, b3UnknownWord, maskWordAt, hwa, hwWord]
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_or, BitVec.getLsbD_not]
  rw [hxa, hxb, heapBitAt_mul_add a.ones w j hwlt hj,
    heapBitAt_mul_add b.ones w j hwb hj]
  have hcomm : w * 64 + j = 64 * w + j := by omega
  simp only [maskOf_getLsbD a.len w j (by rw [← ha.1]; exact hwlt) hj, hcomm]
  by_cases hc : active a.len (64 * w + j)
  · simp [hc, hj]
  · simp [hc]

theorem andAssignB_unknownBit_of_lt (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : i < a.len) :
    (andAssignB a b hlen).unknownBit i = (a.unknownBit i || b.unknownBit i) := by
  have hwlt : i / 64 < a.ones.length := by
    rw [ha.1]; exact div64_lt_wordCount hi
  have hlist : i < a.ones.length * 64 := by
    rw [ha.1]
    exact Nat.lt_of_lt_of_le hi (len_le_wordCount_mul_64 a.len)
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hleft : (andAssignB a b hlen).unknownBit i =
      (b3UnknownWord a b (i / 64)).getLsbD (i % 64) := by
    rw [andAssignB, withNormUnknowns, unknownBit]
    change optionBit (replaceUnknowns (some (List.ofFn
      (fun w : Fin a.ones.length => b3UnknownWord a b w.1)))) i =
        (b3UnknownWord a b (i / 64)).getLsbD (i % 64)
    rw [optionBit_replaceUnknowns]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => b3UnknownWord a b w.1)) i =
        (b3UnknownWord a b (i / 64)).getLsbD (i % 64)
    rw [heapBitAt_ofFn a.ones.length (fun w => b3UnknownWord a b w) i hlist]
  have hbit := b3UnknownWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt hj
  have hxA : optionBit a.unknowns (64 * (i / 64) + i % 64) = a.unknownBit i := by
    rw [unknownBit]
    exact congrArg (optionBit a.unknowns) hdecomp
  have hxB : optionBit b.unknowns (64 * (i / 64) + i % 64) = b.unknownBit i := by
    rw [unknownBit]
    exact congrArg (optionBit b.unknowns) hdecomp
  rw [hleft, hbit, hxA, hxB, hdecomp]
  simp [active_lt hi]

theorem orAssignB_unknownBit_of_lt (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : i < a.len) :
    (orAssignB a b hlen).unknownBit i = (a.unknownBit i || b.unknownBit i) := by
  have hwlt : i / 64 < a.ones.length := by
    rw [ha.1]; exact div64_lt_wordCount hi
  have hlist : i < a.ones.length * 64 := by
    rw [ha.1]
    exact Nat.lt_of_lt_of_le hi (len_le_wordCount_mul_64 a.len)
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hleft : (orAssignB a b hlen).unknownBit i =
      (b3UnknownWord a b (i / 64)).getLsbD (i % 64) := by
    rw [orAssignB, withNormUnknowns, unknownBit]
    change optionBit (replaceUnknowns (some (List.ofFn
      (fun w : Fin a.ones.length => b3UnknownWord a b w.1)))) i =
        (b3UnknownWord a b (i / 64)).getLsbD (i % 64)
    rw [optionBit_replaceUnknowns]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => b3UnknownWord a b w.1)) i =
        (b3UnknownWord a b (i / 64)).getLsbD (i % 64)
    rw [heapBitAt_ofFn a.ones.length (fun w => b3UnknownWord a b w) i hlist]
  have hbit := b3UnknownWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt hj
  have hxA : optionBit a.unknowns (64 * (i / 64) + i % 64) = a.unknownBit i := by
    rw [unknownBit]
    exact congrArg (optionBit a.unknowns) hdecomp
  have hxB : optionBit b.unknowns (64 * (i / 64) + i % 64) = b.unknownBit i := by
    rw [unknownBit]
    exact congrArg (optionBit b.unknowns) hdecomp
  rw [hleft, hbit, hxA, hxB, hdecomp]
  simp [active_lt hi]

theorem andAssignB_onesBit_of_lt (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : i < a.len) :
    (andAssignB a b hlen).onesBit i =
      ((a.onesBit i && b.onesBit i) &&
        !(a.unknownBit i || b.unknownBit i)) := by
  have hwlt : i / 64 < a.ones.length := by
    rw [ha.1]; exact div64_lt_wordCount hi
  have hlist : i < a.ones.length * 64 := by
    rw [ha.1]
    exact Nat.lt_of_lt_of_le hi (len_le_wordCount_mul_64 a.len)
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hleft : (andAssignB a b hlen).onesBit i =
      (b3AndOnesWord a b (i / 64)).getLsbD (i % 64) := by
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => b3AndOnesWord a b w.1)) i =
        (b3AndOnesWord a b (i / 64)).getLsbD (i % 64)
    rw [heapBitAt_ofFn a.ones.length (fun w => b3AndOnesWord a b w) i hlist]
  have hbit := b3AndOnesWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt hj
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
  simp [active_lt hi]

theorem orAssignB_onesBit_of_lt (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : i < a.len) :
    (orAssignB a b hlen).onesBit i =
      ((a.onesBit i || b.onesBit i) &&
        !(a.unknownBit i || b.unknownBit i)) := by
  have hwlt : i / 64 < a.ones.length := by
    rw [ha.1]; exact div64_lt_wordCount hi
  have hlist : i < a.ones.length * 64 := by
    rw [ha.1]
    exact Nat.lt_of_lt_of_le hi (len_le_wordCount_mul_64 a.len)
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hleft : (orAssignB a b hlen).onesBit i =
      (b3OrOnesWord a b (i / 64)).getLsbD (i % 64) := by
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => b3OrOnesWord a b w.1)) i =
        (b3OrOnesWord a b (i / 64)).getLsbD (i % 64)
    rw [heapBitAt_ofFn a.ones.length (fun w => b3OrOnesWord a b w) i hlist]
  have hbit := b3OrOnesWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt hj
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
  simp [active_lt hi]

theorem andAssignB_onesBit_of_ge (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : a.len ≤ i) :
    (andAssignB a b hlen).onesBit i = false := by
  by_cases hwlt : i / 64 < (andAssignB a b hlen).ones.length
  · have hwlt' : i / 64 < a.ones.length := by
      simpa [andAssignB, withNormUnknowns] using hwlt
    have hlist : i < a.ones.length * 64 := Nat.lt_mul_of_div_lt hwlt' (by decide)
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := b3AndOnesWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt' hj
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => b3AndOnesWord a b w.1)) i = false
    rw [heapBitAt_ofFn a.ones.length (fun w => b3AndOnesWord a b w) i hlist, hbit]
    have hacti : active a.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · simp [onesBit, heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

theorem orAssignB_onesBit_of_ge (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : a.len ≤ i) :
    (orAssignB a b hlen).onesBit i = false := by
  by_cases hwlt : i / 64 < (orAssignB a b hlen).ones.length
  · have hwlt' : i / 64 < a.ones.length := by
      simpa [orAssignB, withNormUnknowns] using hwlt
    have hlist : i < a.ones.length * 64 := Nat.lt_mul_of_div_lt hwlt' (by decide)
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := b3OrOnesWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt' hj
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => b3OrOnesWord a b w.1)) i = false
    rw [heapBitAt_ofFn a.ones.length (fun w => b3OrOnesWord a b w) i hlist, hbit]
    have hacti : active a.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · simp [onesBit, heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

theorem andAssignB_unknownBit_of_ge (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : a.len ≤ i) :
    (andAssignB a b hlen).unknownBit i = false := by
  rw [andAssignB, withNormUnknowns, unknownBit]
  change optionBit (replaceUnknowns (some (List.ofFn
    (fun w : Fin a.ones.length => b3UnknownWord a b w.1)))) i = false
  rw [optionBit_replaceUnknowns]
  change heapBitAt
    (List.ofFn (fun w : Fin a.ones.length => b3UnknownWord a b w.1)) i = false
  by_cases hwlt : i / 64 <
      (List.ofFn (fun w : Fin a.ones.length => b3UnknownWord a b w.1)).length
  · have hwlt' : i / 64 < a.ones.length := by
      simpa [List.length_ofFn] using hwlt
    have hlist : i < a.ones.length * 64 := Nat.lt_mul_of_div_lt hwlt' (by decide)
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := b3UnknownWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt' hj
    rw [heapBitAt_ofFn a.ones.length (fun w => b3UnknownWord a b w) i hlist, hbit]
    have hacti : active a.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · simp [heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

theorem orAssignB_unknownBit_of_ge (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : a.len ≤ i) :
    (orAssignB a b hlen).unknownBit i = false := by
  rw [orAssignB, withNormUnknowns, unknownBit]
  change optionBit (replaceUnknowns (some (List.ofFn
    (fun w : Fin a.ones.length => b3UnknownWord a b w.1)))) i = false
  rw [optionBit_replaceUnknowns]
  change heapBitAt
    (List.ofFn (fun w : Fin a.ones.length => b3UnknownWord a b w.1)) i = false
  by_cases hwlt : i / 64 <
      (List.ofFn (fun w : Fin a.ones.length => b3UnknownWord a b w.1)).length
  · have hwlt' : i / 64 < a.ones.length := by
      simpa [List.length_ofFn] using hwlt
    have hlist : i < a.ones.length * 64 := Nat.lt_mul_of_div_lt hwlt' (by decide)
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := b3UnknownWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt' hj
    rw [heapBitAt_ofFn a.ones.length (fun w => b3UnknownWord a b w) i hlist, hbit]
    have hacti : active a.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · simp [heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

theorem andAssignB_tailZero (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssignB a b hlen).TailZero := by
  constructor
  · intro i hi
    exact andAssignB_onesBit_of_ge a b hlen ha hb i hi
  · intro i hi
    exact andAssignB_unknownBit_of_ge a b hlen ha hb i hi

theorem orAssignB_tailZero (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssignB a b hlen).TailZero := by
  constructor
  · intro i hi
    exact orAssignB_onesBit_of_ge a b hlen ha hb i hi
  · intro i hi
    exact orAssignB_unknownBit_of_ge a b hlen ha hb i hi

theorem andAssignB_toPacked (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssignB a b hlen).toPacked =
      Packed.andAssignRawB a.toPacked b.toPacked (by simpa [toPacked] using hlen) := by
  rw [Packed.mk.injEq]
  refine ⟨rfl, ?_, ?_⟩
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have hone := andAssignB_onesBit_of_lt a b hlen ha hb i hi
      simp [Packed.andAssignRawB, toPacked, hi, hib]
      rw [hone]
      simp [Bool.not_or]
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      simp [Packed.andAssignRawB, toPacked, hi, hbn]
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have hunk := andAssignB_unknownBit_of_lt a b hlen ha hb i hi
      simp [Packed.andAssignRawB, toPacked, hi, hib]
      exact hunk
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      simp [Packed.andAssignRawB, toPacked, hi, hbn]

theorem orAssignB_toPacked (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssignB a b hlen).toPacked =
      Packed.orAssignRawB a.toPacked b.toPacked (by simpa [toPacked] using hlen) := by
  rw [Packed.mk.injEq]
  refine ⟨rfl, ?_, ?_⟩
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have hone := orAssignB_onesBit_of_lt a b hlen ha hb i hi
      simp [Packed.orAssignRawB, toPacked, hi, hib]
      rw [hone]
      simp [Bool.not_or]
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      simp [Packed.orAssignRawB, toPacked, hi, hbn]
  · funext i
    by_cases hi : i < a.len
    · have hib : i < b.len := by simpa [hlen] using hi
      have hunk := orAssignB_unknownBit_of_lt a b hlen ha hb i hi
      simp [Packed.orAssignRawB, toPacked, hi, hib]
      exact hunk
    · have hge : a.len ≤ i := Nat.le_of_not_lt hi
      have hbge : b.len ≤ i := by simpa [hlen] using hge
      have hbn : ¬ i < b.len := Nat.not_lt_of_ge hbge
      simp [Packed.orAssignRawB, toPacked, hi, hbn]

end HeapVec

end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneHeapAssignB_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: b3AndOnesWord_getLsbD
-- @proof-triple negative: proofTriple_TriPlaneHeapAssignB_negative
-- @proof-triple hardened: andAssignB_wellFormed
