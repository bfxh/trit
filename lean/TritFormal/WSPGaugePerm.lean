/-
trit-formal / WSPGaugePerm.lean

`WSPGaugeRow` 的相邻换位是 `swapTwoAt i`。本文件回答一个结构性问题：
**任意行置换都能写成有限个相邻换位的复合**。精确地说，`List.Perm l l'` 蕴含存在
下标表 `idxs`，把 `swapTwoAt` 逐个折起来作用到 `l` 上得到 `l'`。

这是 `gauge::canonicalize` 的一条隐含前提：Rust 用 `swap-adjacent-row` 规则序列
（`signed_permutation_rules`）复现任意行置换与符号模式，本文件证明“置换这一半”
在模型侧总是做得到——符号位由 `negate-row` 逐行取反直接给出。

证明按 `List.Perm` 的构造子归纳：
- `nil`：空表，零次换位；
- `cons`：表头不动，尾部下标整体右移一位（`swapTwoAt_succ_cons`）；
- `swap`：一次 `swapTwoAt 0`；
- `trans`：两段下标表拼接（`List.foldl_append`）。
-/

import TritFormal.WSPGaugeRow

namespace TritFormal
namespace WSP

/-! ## 1. 下标表驱动的相邻换位 -/

/-- 依次按 `idxs` 的每个下标做一次相邻换位。 -/
def applySwaps (idxs : List Nat) (l : List α) : List α :=
  idxs.foldl (fun acc i => swapTwoAt i acc) l

/-- 单步展开：先做第 `i` 个换位，再执行余下下标。 -/
theorem applySwaps_cons (i : Nat) (is : List Nat) (l : List α) :
    applySwaps (i :: is) l = applySwaps is (swapTwoAt i l) := rfl

/-- 下标表拼接 = 先后作用。 -/
theorem applySwaps_append (idxs₁ idxs₂ : List Nat) (l : List α) :
    applySwaps (idxs₁ ++ idxs₂) l = applySwaps idxs₂ (applySwaps idxs₁ l) := by
  simp [applySwaps, List.foldl_append]

/-- 表头不动时，尾部下标整体右移一位。 -/
theorem applySwaps_succ_cons (idxs : List Nat) (x : α) (l : List α) :
    applySwaps (idxs.map (· + 1)) (x :: l) = x :: applySwaps idxs l := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      simp only [List.map_cons, applySwaps, List.foldl_cons, swapTwoAt_succ_cons]
      exact ih (swapTwoAt i l)

/-! ## 2. 任意置换 = 相邻换位的复合 -/

/-- **任意置换都能由相邻换位复现**：`List.Perm l l'` 蕴含存在下标表把 `l` 换成 `l'`。
这正是 `swap-adjacent-row` 规则序列能覆盖整条行置换轨道的形式化内容。 -/
theorem perm_reachable_by_adjacent_swaps {l l' : List α} (h : List.Perm l l') :
    ∃ idxs : List Nat, applySwaps idxs l = l' := by
  induction h with
  | nil => exact ⟨[], rfl⟩
  | cons x _ ih =>
      obtain ⟨idxs, hidx⟩ := ih
      exact ⟨idxs.map (· + 1), by rw [applySwaps_succ_cons, hidx]⟩
  | swap x y l =>
      refine ⟨[0], ?_⟩
      show swapTwoAt 0 (y :: x :: l) = x :: y :: l
      rw [swapTwoAt_zero]
      rfl
  | trans _ _ ih₁ ih₂ =>
      obtain ⟨idxs₁, h₁⟩ := ih₁
      obtain ⟨idxs₂, h₂⟩ := ih₂
      exact ⟨idxs₁ ++ idxs₂, by rw [applySwaps_append, h₁, h₂]⟩

end WSP
end TritFormal
