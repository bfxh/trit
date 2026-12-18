/-
trit-formal / TriPlaneCountDelta.lean

**写入后的未知计数增量**：`TriPlaneCountBridge` 已证 `setAt` 后的堆计数等于
`Packed.set` 后的计数；本文件把 `TriPlaneBool.countUnknowns_set_*` 的四类增量
固定到堆层：

- `countUnknowns_setAt_unknown_of_known`：已知位写 `Unknown`，计数 +1；
- `countUnknowns_setAt_unknown_of_unknown`：本来未知再写 `Unknown`，计数不变；
- `countUnknowns_setAt_known_of_known`：已知位写已知值，计数不变；
- `countUnknowns_setAt_known_of_unknown`：未知位写已知值，计数 -1。

这样 Rust `try_set` 后的 `count_unknowns` 可以直接按“本位旧状态 + 新值”
计算增量，不需要重新扫描整条 `unknowns` 平面。

边界：四条定理都依赖 `WellFormed`、`TailZero` 与 `i < len`；不建模
`last_mask` 的字节级写回、`Vec` 容量 / 扩容与 `&mut self` 的别名 / 借用时序。
-/

import TritFormal.TriPlaneCountBridge

namespace TriPlane
namespace HeapVec

theorem countUnknowns_setAt_unknown_of_known (h : HeapVec) (i : Nat)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hknown : h.unknownBit i = false) :
    (h.setAt i .Unknown).countUnknowns = h.countUnknowns + 1 := by
  rw [countUnknowns_setAt h i .Unknown hw ht hi]
  rw [Packed.countUnknowns_set_unknown_of_false (h.toPacked) i
    (by simpa [toPacked_len] using hi) (by simpa [toPacked, hi] using hknown)]
  rw [countUnknowns_toPacked h hw ht]

theorem countUnknowns_setAt_unknown_of_unknown (h : HeapVec) (i : Nat)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hunknown : h.unknownBit i = true) :
    (h.setAt i .Unknown).countUnknowns = h.countUnknowns := by
  rw [countUnknowns_setAt h i .Unknown hw ht hi]
  rw [Packed.countUnknowns_set_unknown_of_true (h.toPacked) i
    (by simpa [toPacked_len] using hi) (by simpa [toPacked, hi] using hunknown)]
  rw [countUnknowns_toPacked h hw ht]

theorem countUnknowns_setAt_known_of_known (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hx : x ≠ .Unknown) (hknown : h.unknownBit i = false) :
    (h.setAt i x).countUnknowns = h.countUnknowns := by
  rw [countUnknowns_setAt h i x hw ht hi]
  rw [Packed.countUnknowns_set_known_of_false (h.toPacked) i
    (by simpa [toPacked_len] using hi) x hx (by simpa [toPacked, hi] using hknown)]
  rw [countUnknowns_toPacked h hw ht]

theorem countUnknowns_setAt_known_of_unknown (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hx : x ≠ .Unknown) (hunknown : h.unknownBit i = true) :
    (h.setAt i x).countUnknowns = h.countUnknowns - 1 := by
  rw [countUnknowns_setAt h i x hw ht hi]
  rw [Packed.countUnknowns_set_known_of_true (h.toPacked) i
    (by simpa [toPacked_len] using hi) x hx (by simpa [toPacked, hi] using hunknown)]
  rw [countUnknowns_toPacked h hw ht]

end HeapVec
end TriPlane

-- @proof-triple positive: countUnknowns_setAt_unknown_of_known
-- @proof-triple negative: countUnknowns_setAt_known_of_unknown
-- @proof-triple hardened: countUnknowns_setAt_unknown_of_unknown
