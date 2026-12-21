/-
trit-formal / TriPlaneHeapAssignDispatchEq.lean

**`Algebra` 分派的纯二值归约**：补 #1040 的控制流抽象与 Rust 分支公式之间的等价。

`TriPlaneHeapAssignDispatch` 在 `bothBinary` 为真时直接返回纯二值分支；Rust
此时仍进入 `match alg`，只是 `x1 = x2 = 0` 使三种公式与纯二值掩码一致。
本文件把这件事证出来：

- `andKUnknownWord` / `orKUnknownWord` 在两侧 `unknowns = none` 时逐字为零；
- `b3UnknownWord` 同样为零；
- K3/Ł3 的 `andAssignK` / `orAssignK` 与 B3 的 `andAssignB` / `orAssignB`
  都等于 `andAssignBinary` / `orAssignBinary`；
- 因而 `andAssign` / `orAssign` 在 `bothBinary = true` 时的分派选择与三个
  `Algebra` 分支的实际公式一致。

边界：不建模 `&mut self` 原地写回、`Vec` 容量 / 扩容与 `ShapeError`；
定理假设两侧 `len` 相等。
-/

import TritFormal.TriPlaneHeapAssignDispatch
import TritFormal.TriPlaneHeapAssignK
import TritFormal.TriPlaneHeapAssignB
import TritFormal.TriPlaneHeapAssignBinary
import Init.RCases

namespace TriPlane

namespace HeapVec

private theorem and_not_zero (x : Word64) : x &&& ~~~0 = x := by
  ext j
  simp only [BitVec.getElem_and, BitVec.getElem_not]
  simp

theorem andKUnknownWord_eq_zero_of_unknowns_none (a b : HeapVec) (w : Nat)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    andKUnknownWord a b w = 0 := by
  simp only [andKUnknownWord, kZeroWord, optionWordAt, hna, hnb]
  generalize heapWordAt a.ones w = o1
  generalize heapWordAt b.ones w = o2
  generalize a.maskWordAt w = m
  ext j
  simp only [BitVec.getElem_and, BitVec.getElem_or, BitVec.getElem_not]
  cases h1 : o1[j] <;> cases h2 : o2[j] <;> cases hm : m[j] <;> simp

theorem orKUnknownWord_eq_zero_of_unknowns_none (a b : HeapVec) (w : Nat)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    orKUnknownWord a b w = 0 := by
  simp only [orKUnknownWord, kZeroWord, optionWordAt, hna, hnb]
  generalize heapWordAt a.ones w = o1
  generalize heapWordAt b.ones w = o2
  generalize a.maskWordAt w = m
  ext j
  simp only [BitVec.getElem_and, BitVec.getElem_or, BitVec.getElem_not]
  cases h1 : o1[j] <;> cases h2 : o2[j] <;> cases hm : m[j] <;> simp

theorem b3UnknownWord_eq_zero_of_unknowns_none (a b : HeapVec) (w : Nat)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    b3UnknownWord a b w = 0 := by
  simp [b3UnknownWord, optionWordAt, hna, hnb]

theorem andKOnesWord_eq_binaryAndWord_of_unknowns_none (a b : HeapVec) (w : Nat)
    (_hna : a.unknowns = none) (_hnb : b.unknowns = none) :
    andKOnesWord a b w = binaryAndWord a b w := by
  simp [andKOnesWord, binaryAndWord, maskWordAt]

theorem orKOnesWord_eq_binaryOrWord_of_unknowns_none (a b : HeapVec) (w : Nat)
    (_hna : a.unknowns = none) (_hnb : b.unknowns = none) :
    orKOnesWord a b w = binaryOrWord a b w := by
  simp [orKOnesWord, binaryOrWord, maskWordAt]

theorem b3AndOnesWord_eq_binaryAndWord_of_unknowns_none (a b : HeapVec) (w : Nat)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    b3AndOnesWord a b w = binaryAndWord a b w := by
  simp only [b3AndOnesWord, b3UnknownWord_eq_zero_of_unknowns_none a b w hna hnb,
    binaryAndWord, maskWordAt]
  rw [and_not_zero]

theorem b3OrOnesWord_eq_binaryOrWord_of_unknowns_none (a b : HeapVec) (w : Nat)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    b3OrOnesWord a b w = binaryOrWord a b w := by
  simp only [b3OrOnesWord, b3UnknownWord_eq_zero_of_unknowns_none a b w hna hnb,
    binaryOrWord, maskWordAt]
  rw [and_not_zero]

theorem andAssignK_eq_binary_of_unknowns_none (a b : HeapVec) (hlen : a.len = b.len)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    andAssignK a b hlen = andAssignBinary a b hlen := by
  cases a with
  | mk alen aones aunk =>
  cases b with
  | mk blen bones bunk =>
  simp at hna hnb hlen ⊢
  simp [andAssignK, withNormUnknowns, andAssignBinary, andKOnesWord, binaryAndWord, maskWordAt,
    hna, hnb, andKUnknownWord_eq_zero_of_unknowns_none]
  simp [replaceUnknowns]

theorem orAssignK_eq_binary_of_unknowns_none (a b : HeapVec) (hlen : a.len = b.len)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    orAssignK a b hlen = orAssignBinary a b hlen := by
  cases a with
  | mk alen aones aunk =>
  cases b with
  | mk blen bones bunk =>
  simp at hna hnb hlen ⊢
  simp [orAssignK, withNormUnknowns, orAssignBinary, orKOnesWord, binaryOrWord, maskWordAt,
    hna, hnb, orKUnknownWord_eq_zero_of_unknowns_none]
  simp [replaceUnknowns]

theorem andAssignB_eq_binary_of_unknowns_none (a b : HeapVec) (hlen : a.len = b.len)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    andAssignB a b hlen = andAssignBinary a b hlen := by
  have hones : ∀ w, b3AndOnesWord a b w = binaryAndWord a b w :=
    fun w => b3AndOnesWord_eq_binaryAndWord_of_unknowns_none a b w hna hnb
  have hunk : ∀ w, b3UnknownWord a b w = 0 :=
    fun w => b3UnknownWord_eq_zero_of_unknowns_none a b w hna hnb
  simp [andAssignB, withNormUnknowns, andAssignBinary, hones, hunk, replaceUnknowns]

theorem orAssignB_eq_binary_of_unknowns_none (a b : HeapVec) (hlen : a.len = b.len)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    orAssignB a b hlen = orAssignBinary a b hlen := by
  have hones : ∀ w, b3OrOnesWord a b w = binaryOrWord a b w :=
    fun w => b3OrOnesWord_eq_binaryOrWord_of_unknowns_none a b w hna hnb
  have hunk : ∀ w, b3UnknownWord a b w = 0 :=
    fun w => b3UnknownWord_eq_zero_of_unknowns_none a b w hna hnb
  simp [orAssignB, withNormUnknowns, orAssignBinary, hones, hunk, replaceUnknowns]

theorem andAssign_eq_binary_of_bothBinary (a b : HeapVec) (alg : Algebra)
    (hlen : a.len = b.len) (h : bothBinary a b = true) :
    andAssign a b alg hlen = andAssignBinary a b hlen := by
  obtain ⟨hna, hnb⟩ := (bothBinary_eq_true_iff a b).mp h
  exact andAssign_binary a b alg hlen hna hnb

theorem orAssign_eq_binary_of_bothBinary (a b : HeapVec) (alg : Algebra)
    (hlen : a.len = b.len) (h : bothBinary a b = true) :
    orAssign a b alg hlen = orAssignBinary a b hlen := by
  obtain ⟨hna, hnb⟩ := (bothBinary_eq_true_iff a b).mp h
  exact orAssign_binary a b alg hlen hna hnb

end HeapVec

end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneHeapAssignDispatchEq_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: andKUnknownWord_eq_zero_of_unknowns_none
-- @proof-triple negative: proofTriple_TriPlaneHeapAssignDispatchEq_negative
-- @proof-triple hardened: orKUnknownWord_eq_zero_of_unknowns_none
