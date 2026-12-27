/-
trit-formal / TriPlaneTrySetFrame.lean

**`trySet` 成功路径的 frame 定理**：`TriPlaneSetFrame` 已证 `setAt` 写入第
`i` 位不改变其他有效位 `j ≠ i` 的 `ones` / `unknowns` 读出；本文件把同一
结论提升到对外写入 API `trySet` 的成功返回：

- `onesBit_trySet_some_ne`：`trySet` 成功后，`j ≠ i` 的 `ones` 位读出不变；
- `unknownBit_trySet_some_ne`：`unknowns` 位读出不变；
- `get_trySet_some_ne`：`j ≠ i` 时写入前后的 `get` 读出相同；
- `get?_trySet_some_ne`：`j < len` 时写入前后的 `get?` 结果相同。

证明先把成功返回的 `h'` 还原为 `h.setAt i x`，再调用 `TriPlaneSetFrame`
已有的异位 frame 定理；前提仍是 `WellFormed + i < len`，`get?` 额外要求
`j < len`。

边界：只覆盖 `i < len` 的成功路径；越界 `none` 不产生新堆布局，没有 frame
状态可谈。不建模 `&mut self` 的别名 / 借用 / 写回时序、`Vec` 容量 / 扩容与
`last_mask` 原地修改。
-/

import TritFormal.TriPlaneSetFrame

namespace TriPlane
namespace HeapVec

private theorem trySet_some_eq_setAt_aux (h : HeapVec) (i : Nat) (x : Ternary)
    (h' : HeapVec) (hi : i < h.len) (hsome : h.trySet i x = some h') :
    h' = h.setAt i x := by
  rw [trySet_of_lt h i x hi] at hsome
  cases hsome
  rfl

theorem onesBit_trySet_some_ne (h : HeapVec) (i j : Nat) (x : Ternary) (h' : HeapVec)
    (hw : h.WellFormed) (hi : i < h.len) (hji : j ≠ i)
    (hsome : h.trySet i x = some h') :
    h'.onesBit j = h.onesBit j := by
  have h'eq := trySet_some_eq_setAt_aux h i x h' hi hsome
  rw [h'eq]
  exact h.onesBit_setAt_ne i j x hw hi hji

theorem unknownBit_trySet_some_ne (h : HeapVec) (i j : Nat) (x : Ternary) (h' : HeapVec)
    (hw : h.WellFormed) (hi : i < h.len) (hji : j ≠ i)
    (hsome : h.trySet i x = some h') :
    h'.unknownBit j = h.unknownBit j := by
  have h'eq := trySet_some_eq_setAt_aux h i x h' hi hsome
  rw [h'eq]
  exact h.unknownBit_setAt_ne i j x hw hi hji

theorem get_trySet_some_ne (h : HeapVec) (i j : Nat) (x : Ternary) (h' : HeapVec)
    (hw : h.WellFormed) (hi : i < h.len) (hji : j ≠ i)
    (hsome : h.trySet i x = some h') :
    h'.get j = h.get j := by
  have h'eq := trySet_some_eq_setAt_aux h i x h' hi hsome
  rw [h'eq]
  exact h.get_setAt_ne i j x hw hi hji

theorem get?_trySet_some_ne (h : HeapVec) (i j : Nat) (x : Ternary) (h' : HeapVec)
    (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len) (hji : j ≠ i)
    (hsome : h.trySet i x = some h') :
    h'.get? j = h.get? j := by
  have h'eq := trySet_some_eq_setAt_aux h i x h' hi hsome
  rw [h'eq]
  exact h.get?_setAt_ne i j x hw hi hj hji

end HeapVec
end TriPlane

-- @proof-triple positive: trySet_some_eq_setAt_aux
-- @proof-triple negative: unknownBit_trySet_some_ne
-- @proof-triple hardened: onesBit_trySet_some_ne
