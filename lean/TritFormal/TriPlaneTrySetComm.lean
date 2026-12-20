/-
trit-formal / TriPlaneTrySetComm.lean

**`trySet` 双写交换性（读出 / `Packed` / 计数 / 整堆 / `bind`）**：
`TriPlaneSetComm` / `TriPlaneSetCommPacked` 已证不同索引 `setAt` 的读出、
`Packed` 视图与计数交换性；`TriPlaneSetCommHeapKnown` 进一步证任意写入组合的
整堆 `HeapVec` 交换性。本文件把它们提升到对外 API `trySet`：

- `get_trySet_trySet_comm`：先写 `i` 再写 `j`，与先写 `j` 再写 `i`，两次
  成功后的任意 `k` 读出相同；
- `toPacked_trySet_trySet_comm`：正反两次写入成功后的 `toPacked` 视图相同；
- `countUnknowns_trySet_trySet_comm`：`WellFormed + TailZero` 下正反两次
  写入成功后的未知计数相同；
- `heap_trySet_trySet_comm`：两次都成功时，正反顺序得到的中间堆 `h₂` / `h₄`
  整堆结构相等；
- `trySet_trySet_bind_comm`：不再要求两步都成功；任意索引下正反两次 `bind`
  的 `Option` 结果相同——两步都在界内时由上一行给出同一整堆，任一步越界时
  两边都是 `none`。

`trySet` 在界内走 `some` 分支，`trySet_eq_some_iff` 把每个中间堆精确还原为
`setAt`；因此逐步 `subst` 后直接复用 `get_setAt_setAt_comm`、
`toPacked_setAt_setAt_comm`、`countUnknowns_setAt_setAt_comm` 与
`setAt_setAt_heap_comm`。越界分支用 `trySet_trySet_eq_none_iff` 把正反两个
`bind` 都归到 `none`。

边界：覆盖任意写入值与任意索引的 `Option` 组合；不建模
`&mut self` 的别名 / 借用 / 写回时序、`Vec` 容量 / 扩容、`last_mask` 原地
修改，以及 `IndexOutOfRange` 的错误负载与短路求值顺序。
-/

import TritFormal.TriPlaneTrySetBind
import TritFormal.TriPlaneSetCommPacked
import TritFormal.TriPlaneSetCommHeapKnown
import Init.RCases
import Init.Omega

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

theorem heap_trySet_trySet_comm (h h₁ h₂ h₃ h₄ : HeapVec) (i j : Nat)
    (x y : Ternary) (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len)
    (hj : j < h.len) (hij : i ≠ j) (h₁eq : h.trySet i x = some h₁)
    (h₂eq : h₁.trySet j y = some h₂) (h₃eq : h.trySet j y = some h₃)
    (h₄eq : h₃.trySet i x = some h₄) :
    h₂ = h₄ := by
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h i x h₁).mp h₁eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt i x) j y h₂).mp h₂eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff h j y h₃).mp h₃eq
  obtain ⟨-, rfl⟩ := (trySet_eq_some_iff (h.setAt j y) i x h₄).mp h₄eq
  exact setAt_setAt_heap_comm h i j x y hw ht hi hj hij

theorem trySet_trySet_bind_comm (h : HeapVec) (i j : Nat) (x y : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hij : i ≠ j) :
    (h.trySet i x).bind (fun h' => h'.trySet j y) =
      (h.trySet j y).bind (fun h' => h'.trySet i x) := by
  by_cases hi : i < h.len
  · by_cases hj : j < h.len
    · rw [trySet_trySet_some h i j x y hi hj,
        trySet_trySet_some h j i y x hj hi]
      exact congrArg some (setAt_setAt_heap_comm h i j x y hw ht hi hj hij)
    · have hle : h.len ≤ j := by omega
      have hleft : (h.trySet i x).bind (fun h' => h'.trySet j y) = none :=
        (trySet_trySet_eq_none_iff h i j x y).mpr (Or.inr hle)
      have hright : (h.trySet j y).bind (fun h' => h'.trySet i x) = none :=
        (trySet_trySet_eq_none_iff h j i y x).mpr (Or.inl hle)
      rw [hleft, hright]
  · have hle : h.len ≤ i := by omega
    have hleft : (h.trySet i x).bind (fun h' => h'.trySet j y) = none :=
      (trySet_trySet_eq_none_iff h i j x y).mpr (Or.inl hle)
    have hright : (h.trySet j y).bind (fun h' => h'.trySet i x) = none :=
      (trySet_trySet_eq_none_iff h j i y x).mpr (Or.inr hle)
    rw [hleft, hright]

end HeapVec
end TriPlane

-- @proof-triple positive: get_trySet_trySet_comm
-- @proof-triple negative: countUnknowns_trySet_trySet_comm
-- @proof-triple hardened: toPacked_trySet_trySet_comm
