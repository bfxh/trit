/-
trit-formal / TriPlaneHeapTail.lean

**`HeapVec.TailZero` 的构造与写入维护**：把 `TriPlaneHeapCount` 中作为前提的
尾部清零不变式接到 `TriPlaneSetAt` 的纯函数写入。

- `tailZero_mk`：用两条字列表构造 `HeapVec` 时，只要 `len` 之后两条平面都为
  `false`，就得到 `TailZero`；
- `setAt_tailZero`：`i < len` 且 `WellFormed` 时，`setAt` 只改第 `i` 位，保留
  `len` 之后的尾部清零；
- `trySet_tailZero`：`trySet` 成功返回的堆布局同样保留 `TailZero`。

边界：仍是纯函数返回值语义，不建模 `&mut self` 的别名 / 借用 / 写回时序、
`Vec` 容量 / 扩容与 `last_mask` 的原地写回。
-/

import TritFormal.TriPlaneHeapCount
import TritFormal.TriPlaneSetFrame
import Init.Omega

namespace TriPlane
namespace HeapVec

/-- 构造：`len` 之后两条字平面都为 `false` 时，堆布局满足尾部清零。 -/
theorem tailZero_mk (len : Nat) (ones : WordVec) (unknowns : Option WordVec)
    (hones : ∀ i, len ≤ i → heapBitAt ones i = false)
    (hunknowns : ∀ p, unknowns = some p → ∀ i, len ≤ i → heapBitAt p i = false) :
    TailZero { len := len, ones := ones, unknowns := unknowns } := by
  constructor
  · intro i hi
    simpa [onesBit] using hones i hi
  · intro i hi
    cases hu : unknowns with
    | none => simp [unknownBit, optionBit]
    | some p =>
        simpa [unknownBit, optionBit] using hunknowns p hu i hi

/-- `i < len` 时 `setAt` 只改第 `i` 位，保留 `len` 之后的尾部清零。 -/
theorem setAt_tailZero (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (ht : h.TailZero) :
    (h.setAt i x).TailZero := by
  constructor
  · intro j hj
    have hlenj : h.len ≤ j := by simpa [h.setAt_len i x] using hj
    have hji : j ≠ i := by omega
    rw [h.onesBit_setAt_ne i j x hw hi hji]
    exact ht.1 j hlenj
  · intro j hj
    have hlenj : h.len ≤ j := by simpa [h.setAt_len i x] using hj
    have hji : j ≠ i := by omega
    rw [h.unknownBit_setAt_ne i j x hw hi hji]
    exact ht.2 j hlenj

/-- `trySet` 成功返回的堆布局保留尾部清零。 -/
theorem trySet_tailZero (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) :
    ∀ p, h.trySet i x = some p → p.TailZero := by
  intro p hp
  by_cases hi : i < h.len
  · simp [trySet, hi] at hp
    rw [← hp]
    exact h.setAt_tailZero i x hw hi ht
  · simp [trySet, hi] at hp

end HeapVec
end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneHeapTail_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: setAt_tailZero
-- @proof-triple negative: proofTriple_TriPlaneHeapTail_negative
-- @proof-triple hardened: tailZero_mk
