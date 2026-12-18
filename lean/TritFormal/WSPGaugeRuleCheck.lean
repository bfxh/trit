/-
trit-formal / WSPGaugeRuleCheck.lean

`GaugeRule.Safe` 只覆盖前向不变所需的结构条件；Rust `GaugeRule::check`
还会在 `patch` / `Patch::validate` 里检查更细的行列边界。两者不是逐位等价：
一个 `1×1` 的相邻层可以通过 `Safe`，但 Rust 的 `SwapAdjacent` 需要目标层至少
两行、下一层至少两列。

本文件给出与 Rust `check` 对齐的加强谓词 `SafeChecked`：

- `swapAdjacent`：目标层 `2 ≤ rows`，下一层 `2 ≤ cols`；
- `swapAdjacentRow`：`row + 1 < L0.rows`，`row + 2 ≤ L1.cols`；
- `negateRow`：`row < L0.rows`，`row < L1.cols`；
- `setScale`：层存在且 `row < L0.rows`，值正；
- `seq`：逐条递归，第二条在第一条执行后的网上检查。

`SafeChecked` 还要求做结构编辑的两层所在栈满足 `StackShaped`；这对应 Rust
在构造 `Net` 时已经保证的形状不变量。主定理 `safeChecked_safe` 证明加强版
仍推出原 `Safe`，因此 `safeChecked_forward_eq` 直接复用前向不变性。

边界：本文件只对齐 `check` 的行列边界，不建模 `Patch` 的事务执行、`bias_f32`、
`resid` 或 f32 位模式。所有定理无 `Classical.choice`。
-/

import TritFormal.WSPGaugeRuleSafe

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeRuleCheck

open GaugeDsl
open GaugeRuleSafe

/-- 与 Rust `GaugeRule::check` 的行列边界对齐的加强安全谓词。

`StackShaped` 只出现在需要读写两层形状的结构规则上；`setScale` 只改一层
`scale`，不要求整栈形状。`seq` 的第二条在第一条执行后的网上检查，因此
`StackShaped` 也随执行推进。 -/
def SafeChecked : GaugeRule → Net → List Trit → Prop
  | .nop, _, _ => True
  | .swapAdjacent k, n, _ =>
      StackShaped n.layers ∧
        ∃ (pre post : List Layer) (L0 L1 : Layer),
          n.layers = pre ++ L0 :: L1 :: post ∧
          pre.length = k ∧
          2 ≤ L0.rows ∧
          2 ≤ L1.cols
  | .swapAdjacentRow k row, n, _ =>
      StackShaped n.layers ∧
        ∃ (pre post : List Layer) (L0 L1 : Layer),
          n.layers = pre ++ L0 :: L1 :: post ∧
          pre.length = k ∧
          row + 1 < L0.rows ∧
          row + 2 ≤ L1.cols
  | .negateRow k row, n, _ =>
      StackShaped n.layers ∧
        ∃ (pre post : List Layer) (L0 L1 : Layer),
          n.layers = pre ++ L0 :: L1 :: post ∧
          pre.length = k ∧
          row < L0.rows ∧
          row < L1.cols
  | .setScale k row value, n, _ =>
      ∃ (pre post : List Layer) (L0 : Layer),
        n.layers = pre ++ L0 :: post ∧
        pre.length = k ∧
        row < L0.rows ∧
        0 < value
  | .seq first second, n, x =>
      SafeChecked first n x ∧ SafeChecked second (first.apply n) x

/-- 加强版 `SafeChecked` 仍推出原 `Safe`。 -/
theorem safeChecked_safe (r : GaugeRule) (n : Net) (x : List Trit)
    (h : SafeChecked r n x) : r.Safe n x := by
  induction r generalizing n x with
  | nop => exact trivial
  | swapAdjacent k =>
      rcases h with ⟨hstack, pre, post, L0, L1, hlayers, hlen, _hrows, _hcols⟩
      have hstack' : StackShaped (pre ++ L0 :: L1 :: post) := by
        rwa [hlayers] at hstack
      have hshape : Shape L0 L1 := stackShaped_shape pre hstack'
      refine ⟨pre, post, L0, L1, hlayers, hlen, ?_, ?_⟩
      · exact hshape.1.trans hshape.2.1.symm
      · intro row hrow
        rw [act_length_eq L0 (forwardLayers pre x) hshape.1 hshape.2.1]
        exact hshape.2.2 row hrow
  | swapAdjacentRow k row =>
      rcases h with ⟨hstack, pre, post, L0, L1, hlayers, hlen, hrow, _hcols⟩
      have hstack' : StackShaped (pre ++ L0 :: L1 :: post) := by
        rwa [hlayers] at hstack
      have hshape : Shape L0 L1 := stackShaped_shape pre hstack'
      refine ⟨pre, post, L0, L1, hlayers, hlen, ?_, ?_, ?_, ?_⟩
      · exact hshape.1.trans hshape.2.1.symm
      · rw [hshape.1]
        omega
      · intro r hr
        rw [act_length_eq L0 (forwardLayers pre x) hshape.1 hshape.2.1]
        exact hshape.2.2 r hr
      · rw [act_length_eq L0 (forwardLayers pre x) hshape.1 hshape.2.1]
        omega
  | negateRow k row =>
      rcases h with ⟨hstack, pre, post, L0, L1, hlayers, hlen, hrow, _hcols⟩
      have hstack' : StackShaped (pre ++ L0 :: L1 :: post) := by
        rwa [hlayers] at hstack
      have hshape : Shape L0 L1 := stackShaped_shape pre hstack'
      refine ⟨pre, post, L0, L1, hlayers, hlen, ?_, ?_, ?_, ?_⟩
      · exact hshape.1.trans hshape.2.1.symm
      · rw [hshape.1]
        exact hrow
      · intro r hr
        rw [act_length_eq L0 (forwardLayers pre x) hshape.1 hshape.2.1]
        exact hshape.2.2 r hr
      · rw [act_length_eq L0 (forwardLayers pre x) hshape.1 hshape.2.1]
        exact hrow
  | setScale k row value =>
      rcases h with ⟨_pre, _post, _L0, _hlayers, _hlen, _hrow, hpos⟩
      exact hpos
  | seq first second ihFirst ihSecond =>
      rcases h with ⟨hFirst, hSecond⟩
      exact ⟨ihFirst n x hFirst, ihSecond (first.apply n) x hSecond⟩

/-- 加强版安全前提下的前向不变性。 -/
theorem safeChecked_forward_eq (r : GaugeRule) (n : Net) (x : List Trit)
    (h : SafeChecked r n x) :
    (r.apply n).forward x = n.forward x :=
  GaugeRule.forward_eq r n x (safeChecked_safe r n x h)

/-! ## 2. 负结果的具体反例 -/

/-- `1×1` 的单层：`Safe` 能通过，但 Rust 的 `SwapAdjacent` 需要两行两列。 -/
def layer1x1 : Layer where
  rows := 1
  cols := 1
  w := [[.Unknown]]
  b := [.Unknown]
  s := [1]

/-- 两个 `1×1` 层组成的网络。 -/
def net1x1 : Net where
  layers := [layer1x1, layer1x1]

/-- `Safe` 接受 `1×1` 上的 `SwapAdjacent`。 -/
theorem safe_swapAdjacent_1x1 :
    (GaugeRule.swapAdjacent 0).Safe net1x1 [] := by
  refine ⟨[], [], layer1x1, layer1x1, rfl, rfl, rfl, ?_⟩
  intro row hrow
  simp [layer1x1] at hrow
  rw [hrow]
  simp [layer1x1, Layer.act, forwardLayers]

/-- `SafeChecked` 拒绝同一个 `1×1` 上的 `SwapAdjacent`：目标层只有一行。 -/
theorem not_safeChecked_swapAdjacent_1x1 :
    ¬ SafeChecked (GaugeRule.swapAdjacent 0) net1x1 [] := by
  intro h
  rcases h with ⟨_hstack, pre, post, L0, L1, hlayers, _hlen, hrows, _hcols⟩
  cases pre with
  | nil =>
      simp only [List.nil_append] at hlayers
      rcases hlayers with ⟨rfl, rfl, rfl⟩
      simp [layer1x1] at hrows
  | cons p ps =>
      simp [net1x1] at hlayers
      simp at _hlen

/-- `1×1` 上的 `SwapAdjacentRow` 也被 `Safe` 接受。 -/
theorem safe_swapAdjacentRow_1x1 :
    (GaugeRule.swapAdjacentRow 0 0).Safe net1x1 [] := by
  refine ⟨[], [], layer1x1, layer1x1, rfl, rfl, rfl, ?_, ?_, ?_⟩
  · simp [layer1x1]
  · intro row hrow
    simp [layer1x1] at hrow
    rw [hrow]
    simp [layer1x1, Layer.act, forwardLayers]
  · simp [layer1x1, Layer.act]

/-- `SafeChecked` 拒绝 `1×1` 上的 `SwapAdjacentRow`：`row + 1 < rows` 不成立。 -/
theorem not_safeChecked_swapAdjacentRow_1x1 :
    ¬ SafeChecked (GaugeRule.swapAdjacentRow 0 0) net1x1 [] := by
  intro h
  rcases h with ⟨_hstack, pre, post, L0, L1, hlayers, _hlen, hrow, _hcols⟩
  cases pre with
  | nil =>
      simp only [List.nil_append] at hlayers
      rcases hlayers with ⟨rfl, rfl, rfl⟩
      simp [layer1x1] at hrow
  | cons p ps =>
      simp [net1x1] at hlayers
      simp at _hlen

end GaugeRuleCheck
end WSP
end TritFormal

-- @proof-triple positive: safeChecked_forward_eq
-- @proof-triple negative: not_safeChecked_swapAdjacent_1x1
-- @proof-triple hardened: safeChecked_safe
