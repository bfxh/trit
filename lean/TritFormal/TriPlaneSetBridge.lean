/-
trit-formal / TriPlaneSetBridge.lean

**堆布局与 `Packed` 的写入桥**：`TriPlaneSetStruct` 已经在 `HeapVec` 上证明
同字重复写入的结构等式；本文件把同一次 `setAt` 接到 `Packed.set`：

- `toPacked_setAt`：`(h.setAt i x).toPacked = (h.toPacked).set i hi x`，
  即“先写堆、再嵌入 `Packed`”与“先嵌入、再写 `Packed`”结构相等；
- `toPacked_trySet_some`：`trySet` 成功返回的堆布局同样满足该等式。

这样堆层的 `setAt` / `trySet` 与 `TriPlaneSet` 已验证的 `Packed.set` 读出、
`isBinary` 归一和计数语义可以直接对接。

边界：仍不建模 `Vec` 容量 / 扩容、`&mut self` 的别名 / 借用 / 写回时序，
也不把 `toPacked` 当成 `last_mask` 的位运算实现；它只是按 `len` 掩码后的
嵌入视图。字节级 `u64` 写入与 `Option<Vec<u64>>` 堆分配仍不在本模型内。
-/

import TritFormal.TriPlaneSet
import TritFormal.TriPlaneSetStruct
import Init.NotationExtra

namespace TriPlane
namespace HeapVec

theorem toPacked_setAt (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    (h.setAt i x).toPacked =
      (h.toPacked).set i (by simpa [toPacked_len] using hi) x := by
  rw [Packed.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · simp [setAt_len, toPacked_len, Packed.set_len]
  · funext j
    by_cases hji : j = i
    · subst j
      cases x with
      | False =>
          simp [toPacked, Packed.set, Packed.laneOnes, setAt_len, hi,
            onesBit_setAt_false h i hw hi]
      | True =>
          simp [toPacked, Packed.set, Packed.laneOnes, setAt_len, hi,
            onesBit_setAt_true h i hw hi]
      | Unknown =>
          simp [toPacked, Packed.set, Packed.laneOnes, setAt_len, hi,
            onesBit_setAt_unknown h i hw hi]
    · by_cases hjlt : j < h.len
      · have hlen' : j < (h.setAt i x).len := by simpa [setAt_len] using hjlt
        simp [toPacked, Packed.set, hji, hjlt, hlen',
          h.onesBit_setAt_ne i j x hw hi hji]
      · have hlen' : ¬ j < (h.setAt i x).len := by simpa [setAt_len] using hjlt
        simp [toPacked, Packed.set, hji, hjlt, hlen']
  · funext j
    by_cases hji : j = i
    · subst j
      cases x with
      | False =>
          simp [toPacked, Packed.set, Packed.laneUnknowns, setAt_len, hi,
            unknownBit_setAt_known h i .False hw hi (by simp)]
      | True =>
          simp [toPacked, Packed.set, Packed.laneUnknowns, setAt_len, hi,
            unknownBit_setAt_known h i .True hw hi (by simp)]
      | Unknown =>
          simp [toPacked, Packed.set, Packed.laneUnknowns, setAt_len, hi,
            unknownBit_setAt_unknown h i hw hi]
    · by_cases hjlt : j < h.len
      · have hlen' : j < (h.setAt i x).len := by simpa [setAt_len] using hjlt
        simp [toPacked, Packed.set, hji, hjlt, hlen',
          h.unknownBit_setAt_ne i j x hw hi hji]
      · have hlen' : ¬ j < (h.setAt i x).len := by simpa [setAt_len] using hjlt
        simp [toPacked, Packed.set, hji, hjlt, hlen']

theorem toPacked_trySet_some (h : HeapVec) (i : Nat) (x : Ternary) (h' : HeapVec)
    (hw : h.WellFormed) (hi : i < h.len) (hsome : h.trySet i x = some h') :
    h'.toPacked = (h.toPacked).set i (by simpa [toPacked_len] using hi) x := by
  have h'eq : h' = h.setAt i x := by
    rw [trySet_of_lt h i x hi] at hsome
    cases hsome
    rfl
  rw [h'eq, toPacked_setAt h i x hw hi]

end HeapVec
end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneSetBridge_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: toPacked_setAt
-- @proof-triple negative: proofTriple_TriPlaneSetBridge_negative
-- @proof-triple hardened: toPacked_trySet_some
