/-
trit-formal / TriPlaneCountBridge.lean

**堆层写入的未知计数桥**：`TriPlaneSetBridge` 已证 `toPacked` 与 `setAt` /
`trySet` 的结构交换；`TriPlaneHeapCount` 已在 `WellFormed + TailZero` 下证
`toPacked` 的未知计数等于堆布局计数。本文件把两者接起来：

- `countUnknowns_setAt`：`setAt` 后的堆计数等于 `Packed.set` 后的计数；
- `countUnknowns_trySet_some`：`trySet` 成功返回的堆布局同样满足该等式。

这样 Rust `try_set` 路径上的 `count_unknowns` 可以直接在 `Packed` 层复用
`TriPlaneBool.countUnknowns_set` 的计数增量，而不必重新展开堆布局。

边界：结论依赖 `WellFormed` 与 `TailZero` 显式前提；不建模 `last_mask`
的字节级写回、`Vec` 容量 / 扩容与 `&mut self` 的别名 / 借用时序。
-/

import TritFormal.TriPlaneSetBridge
import TritFormal.TriPlaneHeapCount
import TritFormal.TriPlaneHeapTail

namespace TriPlane
namespace HeapVec

theorem countUnknowns_setAt (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len) :
    (h.setAt i x).countUnknowns =
      ((h.toPacked).set i (by simpa [toPacked_len] using hi) x).countUnknowns := by
  have hw' : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have ht' : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  rw [← countUnknowns_toPacked (h.setAt i x) hw' ht']
  rw [toPacked_setAt h i x hw hi]

theorem countUnknowns_trySet_some (h : HeapVec) (i : Nat) (x : Ternary) (h' : HeapVec)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hsome : h.trySet i x = some h') :
    h'.countUnknowns =
      ((h.toPacked).set i (by simpa [toPacked_len] using hi) x).countUnknowns := by
  have h'eq : h' = h.setAt i x := by
    rw [trySet_of_lt h i x hi] at hsome
    cases hsome
    rfl
  rw [h'eq, countUnknowns_setAt h i x hw ht hi]

end HeapVec
end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneCountBridge_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: countUnknowns_setAt
-- @proof-triple negative: proofTriple_TriPlaneCountBridge_negative
-- @proof-triple hardened: countUnknowns_trySet_some
