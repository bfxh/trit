/-
trit-formal / TriPlaneTrySetComm.lean

**`trySet` 成功路径的双写交换性**：`TriPlaneSetComm` / `TriPlaneSetCommPacked`
已证不同索引 `setAt` 的读出、`Packed` 视图与计数交换性；本文件把它提升到
对外 API `trySet` 的连续两次成功写入：

- `get_trySet_trySet_comm`：先写 `i` 再写 `j`，与先写 `j` 再写 `i`，两次
  成功后的任意 `k` 读出相同；
- `toPacked_trySet_trySet_comm`：正反两次写入成功后的 `toPacked` 视图相同；
- `countUnknowns_trySet_trySet_comm`：`WellFormed + TailZero` 下正反两次
  写入成功后的未知计数相同。

`trySet` 在界内走 `some` 分支，`trySet_eq_some_iff` 把每个中间堆精确还原为
`setAt`；因此逐步 `subst` 后直接复用 `get_setAt_setAt_comm`、
`toPacked_setAt_setAt_comm` 与 `countUnknowns_setAt_setAt_comm`。本文件仍
**不**主张整堆 `HeapVec` 结构相等。

边界：只覆盖两步都成功（`i, j < len`、`i ≠ j`）的纯函数路径；不建模
`&mut self` 的别名 / 借用 / 写回时序、`Vec` 容量 / 扩容、`last_mask` 原地
修改，以及任一步返回 `IndexOutOfRange` 的错误传播。
-/

import TritFormal.TriPlaneTrySetApi
import TritFormal.TriPlaneSetCommPacked

namespace TriPlane
namespace HeapVec

theorem get_trySet_trySet_comm (h h₁ h₂ h₃ h₄ : HeapVec) (i j k : Nat)
    (x y : Ternary) (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len)
    (hij : i ≠ j) (h₁eq : h.trySet i x = some h₁)
    (h₂eq : h₁.trySet j y = some h₂) (h₃eq : h.trySet j y = some h₃)
    (h₄eq : h₃.trySet i x = some h₄) :
    h₂.get k = h₄.get k := by
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h i x h₁).mp h₁eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt i x) j y h₂).mp h₂eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h j y h₃).mp h₃eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt j y) i x h₄).mp h₄eq
  exact get_setAt_setAt_comm h i j k x y hw hi hj hij

theorem toPacked_trySet_trySet_comm (h h₁ h₂ h₃ h₄ : HeapVec) (i j : Nat)
    (x y : Ternary) (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len)
    (hij : i ≠ j) (h₁eq : h.trySet i x = some h₁)
    (h₂eq : h₁.trySet j y = some h₂) (h₃eq : h.trySet j y = some h₃)
    (h₄eq : h₃.trySet i x = some h₄) :
    h₂.toPacked = h₄.toPacked := by
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h i x h₁).mp h₁eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt i x) j y h₂).mp h₂eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h j y h₃).mp h₃eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt j y) i x h₄).mp h₄eq
  exact toPacked_setAt_setAt_comm h i j x y hw hi hj hij

theorem countUnknowns_trySet_trySet_comm (h h₁ h₂ h₃ h₄ : HeapVec) (i j : Nat)
    (x y : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (h₁eq : h.trySet i x = some h₁)
    (h₂eq : h₁.trySet j y = some h₂) (h₃eq : h.trySet j y = some h₃)
    (h₄eq : h₃.trySet i x = some h₄) :
    h₂.countUnknowns = h₄.countUnknowns := by
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h i x h₁).mp h₁eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt i x) j y h₂).mp h₂eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h j y h₃).mp h₃eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt j y) i x h₄).mp h₄eq
  exact countUnknowns_setAt_setAt_comm h i j x y hw ht hi hj hij

end HeapVec
end TriPlane
