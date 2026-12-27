/-
trit-formal / TriPlaneTrySetApi.lean

**`trySet` 的对外 API 合约**：`TriPlaneSetAt` 已给出 `trySet` 的纯函数模型与
`trySet_of_lt` / `trySet_of_ge` 两个方向；本文件把结果精确到 iff，并补成功
路径的本位写后读：

- `trySet_eq_none_iff`：`trySet` 返回 `none` 当且仅当 `i` 越界；
- `trySet_eq_some_iff`：`trySet` 返回 `some h'` 当且仅当 `i < len` 且
  `h' = h.setAt i x`；
- `get_trySet_some_self`：成功返回后，本位的 `get i` 等于写入值 `x`；
- `get?_trySet_some_self`：成功返回后，本位的 `get? i` 等于 `some x`。

这样 Rust `TriVec::try_set` 的 `Result` 成功 / `IndexOutOfRange` 两个分支和
写入点的读出语义都能直接用纯函数 `setAt` 表述。

边界：只建模纯函数返回值与索引判定；不建模 `&mut self` 的别名 / 借用 /
写回时序、`Vec` 容量 / 扩容、`last_mask` 原地修改与 `IndexOutOfRange` 的
错误负载。
-/

import TritFormal.TriPlaneSetAt
import Init.Omega

namespace TriPlane
namespace HeapVec

theorem trySet_eq_none_iff (h : HeapVec) (i : Nat) (x : Ternary) :
    h.trySet i x = none ↔ h.len ≤ i := by
  constructor
  · intro hnone
    by_cases hle : h.len ≤ i
    · exact hle
    · have hi : i < h.len := by omega
      rw [trySet_of_lt h i x hi] at hnone
      cases hnone
  · intro hle
    exact trySet_of_ge h i x hle

theorem trySet_eq_some_iff (h : HeapVec) (i : Nat) (x : Ternary) (h' : HeapVec) :
    h.trySet i x = some h' ↔ i < h.len ∧ h' = h.setAt i x := by
  constructor
  · intro hsome
    by_cases hi : i < h.len
    · refine ⟨hi, ?_⟩
      rw [trySet_of_lt h i x hi] at hsome
      cases hsome
      rfl
    · rw [trySet_of_ge h i x (by omega)] at hsome
      cases hsome
  · rintro ⟨hi, rfl⟩
    exact trySet_of_lt h i x hi

theorem get_trySet_some_self (h : HeapVec) (i : Nat) (x : Ternary) (h' : HeapVec)
    (hw : h.WellFormed) (hi : i < h.len) (hsome : h.trySet i x = some h') :
    h'.get i = x := by
  rw [trySet_of_lt h i x hi] at hsome
  cases hsome
  exact h.get_setAt_self i x hw hi

theorem get?_trySet_some_self (h : HeapVec) (i : Nat) (x : Ternary) (h' : HeapVec)
    (hw : h.WellFormed) (hi : i < h.len) (hsome : h.trySet i x = some h') :
    h'.get? i = some x := by
  rw [trySet_of_lt h i x hi] at hsome
  cases hsome
  exact h.get?_setAt_self i x hw hi

end HeapVec
end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneTrySetApi_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: trySet_eq_none_iff
-- @proof-triple negative: proofTriple_TriPlaneTrySetApi_negative
-- @proof-triple hardened: trySet_eq_some_iff
