/-
trit-formal / TriPlaneCountTryDelta.lean

**`trySet` 层的未知计数增量**：`TriPlaneCountDelta` 已把 `Packed.set` 的四类
增量固定到堆层 `setAt`；本文件把同一结论提升到对外写入 API `trySet` 的成功
路径，供 Rust `TriVec::try_set` 直接使用：

- `countUnknowns_trySet_some_unknown_of_known`：已知位写 `Unknown`，计数 +1；
- `countUnknowns_trySet_some_unknown_of_unknown`：本来未知再写 `Unknown`，不变；
- `countUnknowns_trySet_some_known_of_known`：已知位写已知值，不变；
- `countUnknowns_trySet_some_known_of_unknown`：未知位写已知值，计数 -1。

每条定理都先把 `trySet` 成功返回的 `h'` 还原为 `h.setAt i x`，再调用对应的
`setAt` 增量；前提仍是 `WellFormed + TailZero + i < len`，与
`countUnknowns_toPacked` 的适用条件一致。

边界：只覆盖 `i < len` 的成功路径；越界 `none` 不产生新堆布局，没有计数状态。
不建模 `last_mask` 的字节级写回、`Vec` 容量 / 扩容与 `&mut self` 的别名 /
借用时序。
-/

import TritFormal.TriPlaneCountDelta

namespace TriPlane
namespace HeapVec

/-- `trySet` 成功返回的堆布局就是 `setAt` 的结果。 -/
theorem trySet_some_eq_setAt (h : HeapVec) (i : Nat) (x : Ternary) (h' : HeapVec)
    (hi : i < h.len) (hsome : h.trySet i x = some h') :
    h' = h.setAt i x := by
  rw [trySet_of_lt h i x hi] at hsome
  cases hsome
  rfl

theorem countUnknowns_trySet_some_unknown_of_known (h : HeapVec) (i : Nat) (h' : HeapVec)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hknown : h.unknownBit i = false) (hsome : h.trySet i .Unknown = some h') :
    h'.countUnknowns = h.countUnknowns + 1 := by
  have h'eq : h' = h.setAt i .Unknown := h.trySet_some_eq_setAt i .Unknown h' hi hsome
  rw [h'eq, countUnknowns_setAt_unknown_of_known h i hw ht hi hknown]

theorem countUnknowns_trySet_some_unknown_of_unknown (h : HeapVec) (i : Nat) (h' : HeapVec)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hunknown : h.unknownBit i = true) (hsome : h.trySet i .Unknown = some h') :
    h'.countUnknowns = h.countUnknowns := by
  have h'eq : h' = h.setAt i .Unknown := h.trySet_some_eq_setAt i .Unknown h' hi hsome
  rw [h'eq, countUnknowns_setAt_unknown_of_unknown h i hw ht hi hunknown]

theorem countUnknowns_trySet_some_known_of_known (h : HeapVec) (i : Nat) (x : Ternary)
    (h' : HeapVec) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hx : x ≠ .Unknown) (hknown : h.unknownBit i = false)
    (hsome : h.trySet i x = some h') :
    h'.countUnknowns = h.countUnknowns := by
  have h'eq : h' = h.setAt i x := h.trySet_some_eq_setAt i x h' hi hsome
  rw [h'eq, countUnknowns_setAt_known_of_known h i x hw ht hi hx hknown]

theorem countUnknowns_trySet_some_known_of_unknown (h : HeapVec) (i : Nat) (x : Ternary)
    (h' : HeapVec) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hx : x ≠ .Unknown) (hunknown : h.unknownBit i = true)
    (hsome : h.trySet i x = some h') :
    h'.countUnknowns = h.countUnknowns - 1 := by
  have h'eq : h' = h.setAt i x := h.trySet_some_eq_setAt i x h' hi hsome
  rw [h'eq, countUnknowns_setAt_known_of_unknown h i x hw ht hi hx hunknown]

end HeapVec
end TriPlane

-- @proof-triple positive: trySet_some_eq_setAt
-- @proof-triple negative: countUnknowns_trySet_some_known_of_unknown
-- @proof-triple hardened: countUnknowns_trySet_some_unknown_of_known
