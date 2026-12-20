/-
trit-formal / TriPlaneHeapAssignK.lean

**K3 / Ł3 堆层 `and_assign` / `or_assign` 字级实现**：对应
`crates/trit-core/src/bulk.rs` 中非 `both_binary` 分支的 K3/Ł3 公式。

Rust 逐字计算（`m = mask_of(w, len, last_mask(len))`）：

- `and_assign`：`f1 = !o1 & !x1`、`f2 = !o2 & !x2`，
  `o_out = (o1 & o2) & m`、`f_out = (f1 | f2) & m`、
  `x_out = !(o_out | f_out) & m`；
- `or_assign`：`f1/f2` 同上、`o_out = (o1 | o2) & m`、
  `f_out = (f1 & f2) & m`、`x_out = !(o_out | f_out) & m`。

`unknowns` 逐字写回后调用 `replace_unknowns`：若所有字为零则折回 `None`。

本文件固定这一分支的堆层字列表，并证明：

- `andAssignK` / `orAssignK` 的 `len` 与 `WellFormed` 保持；
- 单字 `ones` / `unknowns` 的逐位读出公式（`*_getLsbD`）；
- 有效位上的 `ones` 平面等于两堆逐位与 / 或，`len` 之后恒为 0
  （`*_onesBit_of_lt` / `*_onesBit_of_ge`）。

`unknowns` 的全局逐位读出、`TailZero` 保持与 `Packed.andAssignRawK` /
`orAssignRawK` 桥留给后续 PR。边界：B3 毒值分支、`&mut self` 原地时序与
`Vec` 容量不建模。
-/

import TritFormal.TriPlaneAssign
import TritFormal.TriPlaneHeap
import TritFormal.TriPlaneHeapAssignBinary
import TritFormal.TriPlaneHeapNot
import TritFormal.TriPlaneHeapReplaceUnknowns
import Init.Omega

namespace TriPlane

namespace HeapVec

/-- 第 `w` 个字的 `mask_of(w, len, last_mask(len))`。 -/
def maskWordAt (a : HeapVec) (w : Nat) : Word64 :=
  maskOf w a.len (lastMask a.len)

/-- K3 与的单字 `ones`：`(o1 & o2) & m`。 -/
def andKOnesWord (a b : HeapVec) (w : Nat) : Word64 :=
  (heapWordAt a.ones w &&& heapWordAt b.ones w) &&& maskWordAt a w

/-- K3 或的单字 `ones`：`(o1 | o2) & m`。 -/
def orKOnesWord (a b : HeapVec) (w : Nat) : Word64 :=
  (heapWordAt a.ones w ||| heapWordAt b.ones w) &&& maskWordAt a w

/-- K3 的 `f = !o & !x` 单字。 -/
def kZeroWord (a : HeapVec) (w : Nat) : Word64 :=
  ~~~(heapWordAt a.ones w) &&& ~~~(optionWordAt a.unknowns w)

/-- K3 与的单字 `unknowns`：`!(o_out | f_out) & m`。 -/
def andKUnknownWord (a b : HeapVec) (w : Nat) : Word64 :=
  let m := maskWordAt a w
  let o := (heapWordAt a.ones w &&& heapWordAt b.ones w) &&& m
  let f := (kZeroWord a w ||| kZeroWord b w) &&& m
  ~~~(o ||| f) &&& m

/-- K3 或的单字 `unknowns`：`!(o_out | f_out) & m`。 -/
def orKUnknownWord (a b : HeapVec) (w : Nat) : Word64 :=
  let m := maskWordAt a w
  let o := (heapWordAt a.ones w ||| heapWordAt b.ones w) &&& m
  let f := (kZeroWord a w &&& kZeroWord b w) &&& m
  ~~~(o ||| f) &&& m

/-- 按给定单字函数改写 `ones` / `unknowns`，并对未知平面做全零归一。 -/
def withNormUnknowns (a : HeapVec) (onesWord : Nat → Word64)
    (unknownWord : Nat → Word64) : HeapVec where
  len := a.len
  ones := List.ofFn (fun w : Fin a.ones.length => onesWord w.1)
  unknowns := replaceUnknowns
    (some (List.ofFn (fun w : Fin a.ones.length => unknownWord w.1)))

/-- K3 的 `and_assign` 字级实现。 -/
def andAssignK (a b : HeapVec) (_hlen : a.len = b.len) : HeapVec :=
  withNormUnknowns a (andKOnesWord a b) (andKUnknownWord a b)

/-- K3 的 `or_assign` 字级实现。 -/
def orAssignK (a b : HeapVec) (_hlen : a.len = b.len) : HeapVec :=
  withNormUnknowns a (orKOnesWord a b) (orKUnknownWord a b)

@[simp]
theorem withNormUnknowns_len (a : HeapVec) (onesWord unknownWord : Nat → Word64) :
    (withNormUnknowns a onesWord unknownWord).len = a.len := rfl

@[simp]
theorem andAssignK_len (a b : HeapVec) (hlen : a.len = b.len) :
    (andAssignK a b hlen).len = a.len := rfl

@[simp]
theorem orAssignK_len (a b : HeapVec) (hlen : a.len = b.len) :
    (orAssignK a b hlen).len = a.len := rfl

/-- `replaceUnknowns (some ws) = some p` 只能是原样保留。 -/
theorem replaceUnknowns_some_inj {ws p : WordVec}
    (h : replaceUnknowns (some ws) = some p) : ws = p := by
  cases hall : ws.all (fun w => w == 0)
  · rw [replaceUnknowns_some_of_not_all ws hall] at h
    exact Option.some.inj h
  · rw [replaceUnknowns_some_of_all ws hall] at h
    simp at h

theorem andAssignK_wellFormed (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (_hb : b.WellFormed) :
    (andAssignK a b hlen).WellFormed := by
  constructor
  · simp [andAssignK, withNormUnknowns, ha.1]
  · intro p hp
    simp [andAssignK, withNormUnknowns] at hp
    have hgen : List.ofFn
        (fun w : Fin a.ones.length => andKUnknownWord a b w.1) = p :=
      replaceUnknowns_some_inj hp
    rw [← hgen, List.length_ofFn]
    exact ha.1

theorem orAssignK_wellFormed (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (_hb : b.WellFormed) :
    (orAssignK a b hlen).WellFormed := by
  constructor
  · simp [orAssignK, withNormUnknowns, ha.1]
  · intro p hp
    simp [orAssignK, withNormUnknowns] at hp
    have hgen : List.ofFn
        (fun w : Fin a.ones.length => orKUnknownWord a b w.1) = p :=
      replaceUnknowns_some_inj hp
    rw [← hgen, List.length_ofFn]
    exact ha.1

theorem optionWordAt_getLsbD (a : HeapVec) (ha : a.WellFormed) (w j : Nat)
    (hwlt : w < a.ones.length) (hj : j < 64) :
    (optionWordAt a.unknowns w).getLsbD j = optionBit a.unknowns (64 * w + j) := by
  unfold optionWordAt
  cases hu : a.unknowns with
  | none => simp [optionBit]
  | some q =>
      have hq : w < q.length := by
        rw [ha.2 q hu, ← ha.1]
        exact hwlt
      change (heapWordAt q w).getLsbD j = heapBitAt q (64 * w + j)
      rw [heapWordAt_of_lt q w hq, heapBitAt_mul_add q w j hq hj]

theorem andKOnesWord_getLsbD (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (w j : Nat)
    (hwlt : w < a.ones.length) (hj : j < 64) :
    (andKOnesWord a b w).getLsbD j =
      ((heapBitAt a.ones (64 * w + j) && heapBitAt b.ones (64 * w + j)) &&
        active a.len (64 * w + j)) := by
  rw [andKOnesWord, maskWordAt]
  exact binaryAndWord_getLsbD a b hlen ha hb w j hwlt hj

theorem orKOnesWord_getLsbD (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (w j : Nat)
    (hwlt : w < a.ones.length) (hj : j < 64) :
    (orKOnesWord a b w).getLsbD j =
      ((heapBitAt a.ones (64 * w + j) || heapBitAt b.ones (64 * w + j)) &&
        active a.len (64 * w + j)) := by
  rw [orKOnesWord, maskWordAt]
  exact binaryOrWord_getLsbD a b hlen ha hb w j hwlt hj

theorem andKUnknownWord_getLsbD (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (w j : Nat)
    (hwlt : w < a.ones.length) (hj : j < 64) :
    (andKUnknownWord a b w).getLsbD j =
      (!((heapBitAt a.ones (64 * w + j) && heapBitAt b.ones (64 * w + j)) ||
          ((!heapBitAt a.ones (64 * w + j) && !optionBit a.unknowns (64 * w + j)) ||
           (!heapBitAt b.ones (64 * w + j) && !optionBit b.unknowns (64 * w + j)))) &&
        active a.len (64 * w + j)) := by
  have hwa : heapWordAt a.ones w = a.ones[w] := heapWordAt_of_lt a.ones w hwlt
  have hwb : w < b.ones.length := by
    rw [hb.1, ← hlen, ← ha.1]; exact hwlt
  have hwWord : heapWordAt b.ones w = b.ones[w] := heapWordAt_of_lt b.ones w hwb
  have hxa := optionWordAt_getLsbD a ha w j hwlt hj
  have hxb := optionWordAt_getLsbD b hb w j hwb hj
  rw [andKUnknownWord, maskWordAt, kZeroWord, kZeroWord, hwa, hwWord]
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_or, BitVec.getLsbD_not]
  rw [hxa, hxb, heapBitAt_mul_add a.ones w j hwlt hj,
    heapBitAt_mul_add b.ones w j hwb hj]
  have hcomm : w * 64 + j = 64 * w + j := by omega
  rw [maskOf_getLsbD a.len w j (by rw [← ha.1]; exact hwlt) hj, hcomm]
  by_cases hc : active a.len (64 * w + j)
  · simp [hc, hj]
  · simp [hc, hj]

theorem orKUnknownWord_getLsbD (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (w j : Nat)
    (hwlt : w < a.ones.length) (hj : j < 64) :
    (orKUnknownWord a b w).getLsbD j =
      (!((heapBitAt a.ones (64 * w + j) || heapBitAt b.ones (64 * w + j)) ||
          ((!heapBitAt a.ones (64 * w + j) && !optionBit a.unknowns (64 * w + j)) &&
           (!heapBitAt b.ones (64 * w + j) && !optionBit b.unknowns (64 * w + j)))) &&
        active a.len (64 * w + j)) := by
  have hwa : heapWordAt a.ones w = a.ones[w] := heapWordAt_of_lt a.ones w hwlt
  have hwb : w < b.ones.length := by
    rw [hb.1, ← hlen, ← ha.1]; exact hwlt
  have hwWord : heapWordAt b.ones w = b.ones[w] := heapWordAt_of_lt b.ones w hwb
  have hxa := optionWordAt_getLsbD a ha w j hwlt hj
  have hxb := optionWordAt_getLsbD b hb w j hwb hj
  rw [orKUnknownWord, maskWordAt, kZeroWord, kZeroWord, hwa, hwWord]
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_or, BitVec.getLsbD_not]
  rw [hxa, hxb, heapBitAt_mul_add a.ones w j hwlt hj,
    heapBitAt_mul_add b.ones w j hwb hj]
  have hcomm : w * 64 + j = 64 * w + j := by omega
  rw [maskOf_getLsbD a.len w j (by rw [← ha.1]; exact hwlt) hj, hcomm]
  by_cases hc : active a.len (64 * w + j)
  · simp [hc, hj]
  · simp [hc, hj]

theorem andAssignK_onesBit_of_lt (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : i < a.len) :
    (andAssignK a b hlen).onesBit i = (a.onesBit i && b.onesBit i) := by
  have hwlt : i / 64 < a.ones.length := by
    rw [ha.1]; exact div64_lt_wordCount hi
  have hlist : i < a.ones.length * 64 := by
    rw [ha.1]
    exact Nat.lt_of_lt_of_le hi (len_le_wordCount_mul_64 a.len)
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hleft : (andAssignK a b hlen).onesBit i =
      (andKOnesWord a b (i / 64)).getLsbD (i % 64) := by
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => andKOnesWord a b w.1)) i =
        (andKOnesWord a b (i / 64)).getLsbD (i % 64)
    rw [heapBitAt_ofFn a.ones.length (fun w => andKOnesWord a b w) i hlist]
  have hbit := andKOnesWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt hj
  have haEq : heapBitAt a.ones (64 * (i / 64) + i % 64) = a.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt a.ones) hdecomp
  have hbEq : heapBitAt b.ones (64 * (i / 64) + i % 64) = b.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt b.ones) hdecomp
  rw [hleft, hbit, haEq, hbEq, hdecomp]
  simp [active_lt hi]

theorem orAssignK_onesBit_of_lt (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : i < a.len) :
    (orAssignK a b hlen).onesBit i = (a.onesBit i || b.onesBit i) := by
  have hwlt : i / 64 < a.ones.length := by
    rw [ha.1]; exact div64_lt_wordCount hi
  have hlist : i < a.ones.length * 64 := by
    rw [ha.1]
    exact Nat.lt_of_lt_of_le hi (len_le_wordCount_mul_64 a.len)
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
  have hleft : (orAssignK a b hlen).onesBit i =
      (orKOnesWord a b (i / 64)).getLsbD (i % 64) := by
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => orKOnesWord a b w.1)) i =
        (orKOnesWord a b (i / 64)).getLsbD (i % 64)
    rw [heapBitAt_ofFn a.ones.length (fun w => orKOnesWord a b w) i hlist]
  have hbit := orKOnesWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt hj
  have haEq : heapBitAt a.ones (64 * (i / 64) + i % 64) = a.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt a.ones) hdecomp
  have hbEq : heapBitAt b.ones (64 * (i / 64) + i % 64) = b.onesBit i := by
    rw [onesBit]
    exact congrArg (heapBitAt b.ones) hdecomp
  rw [hleft, hbit, haEq, hbEq, hdecomp]
  simp [active_lt hi]

theorem andAssignK_onesBit_of_ge (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : a.len ≤ i) :
    (andAssignK a b hlen).onesBit i = false := by
  by_cases hwlt : i / 64 < (andAssignK a b hlen).ones.length
  · have hwlt' : i / 64 < a.ones.length := by
      simpa [andAssignK, withNormUnknowns] using hwlt
    have hlist : i < a.ones.length * 64 := Nat.lt_mul_of_div_lt hwlt' (by decide)
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := andKOnesWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt' hj
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => andKOnesWord a b w.1)) i = false
    rw [heapBitAt_ofFn a.ones.length (fun w => andKOnesWord a b w) i hlist, hbit]
    have hacti : active a.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · simp [onesBit, heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

theorem orAssignK_onesBit_of_ge (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) (i : Nat) (hi : a.len ≤ i) :
    (orAssignK a b hlen).onesBit i = false := by
  by_cases hwlt : i / 64 < (orAssignK a b hlen).ones.length
  · have hwlt' : i / 64 < a.ones.length := by
      simpa [orAssignK, withNormUnknowns] using hwlt
    have hlist : i < a.ones.length * 64 := Nat.lt_mul_of_div_lt hwlt' (by decide)
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hdecomp : 64 * (i / 64) + i % 64 = i := Nat.div_add_mod i 64
    have hbit := orKOnesWord_getLsbD a b hlen ha hb (i / 64) (i % 64) hwlt' hj
    rw [onesBit]
    change heapBitAt
      (List.ofFn (fun w : Fin a.ones.length => orKOnesWord a b w.1)) i = false
    rw [heapBitAt_ofFn a.ones.length (fun w => orKOnesWord a b w) i hlist, hbit]
    have hacti : active a.len i = false := active_ge hi
    simp [hdecomp, hacti]
  · simp [onesBit, heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hwlt)]

end HeapVec

end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneHeapAssignK_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: andKOnesWord_getLsbD
-- @proof-triple negative: proofTriple_TriPlaneHeapAssignK_negative
-- @proof-triple hardened: andAssignK_wellFormed
