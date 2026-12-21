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

`SafeChecked` 不再要求整栈 `StackShaped`：结构规则只依赖目标层与下一层的
局部 `Shape L0 L1`，Rust `GaugeRule::check` 也只检查这一对相邻层的行列边界
（整栈形状由 Rust `Net::new` 在构造期保证，Lean 的任意 `Net` 复刻该义务时
只需保留局部形状）。

`SafeChecked` 还要求做结构编辑的两层所在栈满足局部 `Shape L0 L1`；主定理
`safeChecked_safe` 证明加强版仍推出原 `Safe`，因此 `safeChecked_forward_eq`
直接复用前向不变性。

残差层由外部掩码 `resid : List Bool` 建模（`WSP.Layer` 结构本身不含 `resid`，
因此不改动主模型）：`PlainRule resid` 对应 Rust `resid::plain_layer(net, k+1)`
对第 `k`、`k+1` 层的检查，`SafeCheckedPlain resid = SafeChecked ∧ PlainRule`。
`SetScale` 不碰三值前向，不受残差掩码限制。

边界：本文件只对齐 `check` 的局部形状、行列边界与残差结构规则守卫，不建模
`Patch` 的事务执行、`bias_f32` 或 f32 位模式。所有定理无 `Classical.choice`。
-/

import TritFormal.WSPGaugeRuleSafe
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers

-- @proof-triple positive: safeChecked_safe
-- @proof-triple negative: not_safeChecked_swapAdjacent_1x1
-- @proof-triple hardened: safeChecked_nonStackShaped_swap

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeRuleCheck

open GaugeDsl
open GaugeRuleSafe

/-- 与 Rust `GaugeRule::check` 的行列边界对齐的加强安全谓词。

`Shape` 只出现在需要读写两层形状的结构规则上；`setScale` 只改一层
`scale`，不要求局部形状。`seq` 的第二条在第一条执行后的网上检查，因此
局部形状也随执行推进，但不再要求整栈 `StackShaped`。 -/
def SafeChecked : GaugeRule → Net → List Trit → Prop
  | .nop, _, _ => True
  | .swapAdjacent k, n, _ =>
      ∃ (pre post : List Layer) (L0 L1 : Layer),
        n.layers = pre ++ L0 :: L1 :: post ∧
        pre.length = k ∧
        Shape L0 L1 ∧
        2 ≤ L0.rows ∧
        2 ≤ L1.cols
  | .swapAdjacentRow k row, n, _ =>
      ∃ (pre post : List Layer) (L0 L1 : Layer),
        n.layers = pre ++ L0 :: L1 :: post ∧
        pre.length = k ∧
        Shape L0 L1 ∧
        row + 1 < L0.rows ∧
        row + 2 ≤ L1.cols
  | .negateRow k row, n, _ =>
      ∃ (pre post : List Layer) (L0 L1 : Layer),
        n.layers = pre ++ L0 :: L1 :: post ∧
        pre.length = k ∧
        Shape L0 L1 ∧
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
      rcases h with ⟨pre, post, L0, L1, hlayers, hlen, hshape, _hrows, _hcols⟩
      refine ⟨pre, post, L0, L1, hlayers, hlen, ?_, ?_⟩
      · exact hshape.1.trans hshape.2.1.symm
      · intro row hrow
        rw [act_length_eq L0 (forwardLayers pre x) hshape.1 hshape.2.1]
        exact hshape.2.2 row hrow
  | swapAdjacentRow k row =>
      rcases h with ⟨pre, post, L0, L1, hlayers, hlen, hshape, hrow, _hcols⟩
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
      rcases h with ⟨pre, post, L0, L1, hlayers, hlen, hshape, hrow, _hcols⟩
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

/-- 残差层掩码：`resid.getD k false = true` 表示第 `k` 层是残差层。 -/
abbrev ResidMask := List Bool

/-- 第 `k` 层与下一层都必须是普通层，对应 Rust `resid::plain_layer(net, k+1)`
同时检查 `index` 与 `index - 1` 两层。 -/
def PlainPair (resid : ResidMask) (k : Nat) : Prop :=
  resid.getD k false = false ∧ resid.getD (k + 1) false = false

/-- 结构规则层的残差守卫：Nop / SetScale 不受限，结构规则要求两层均非残差，
`seq` 两条共用同一份层掩码（规则执行不改变层号或残差位）。 -/
def PlainRule (resid : ResidMask) : GaugeRule → Prop
  | .nop => True
  | .swapAdjacent k => PlainPair resid k
  | .swapAdjacentRow k _ => PlainPair resid k
  | .negateRow k _ => PlainPair resid k
  | .setScale _ _ _ => True
  | .seq first second => PlainRule resid first ∧ PlainRule resid second

/-- 同时包含局部形状检查与残差结构规则守卫的 `SafeChecked` 版本。
`SafeChecked` 只对齐 Rust `check` 的局部几何条件；残差守卫独立成
`PlainRule`，避免改动不含 `resid` 的主 `WSP.Layer` 模型。 -/
def SafeCheckedPlain (resid : ResidMask) (r : GaugeRule) (n : Net)
    (x : List Trit) : Prop :=
  SafeChecked r n x ∧ PlainRule resid r

/-- 加上残差守卫后仍推出原 `Safe`，因此残差层上的结构规则不可能混进来。 -/
theorem safeCheckedPlain_safe (resid : ResidMask) (r : GaugeRule) (n : Net)
    (x : List Trit) (h : SafeCheckedPlain resid r n x) : r.Safe n x :=
  safeChecked_safe r n x h.1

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
  rcases h with ⟨pre, post, L0, L1, hlayers, _hlen, _hshape, hrows, _hcols⟩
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
  rcases h with ⟨pre, post, L0, L1, hlayers, _hlen, _hshape, hrow, _hcols⟩
  cases pre with
  | nil =>
      simp only [List.nil_append] at hlayers
      rcases hlayers with ⟨rfl, rfl, rfl⟩
      simp [layer1x1] at hrow
  | cons p ps =>
      simp [net1x1] at hlayers
      simp at _hlen

/-- `2×2` 的单层，用于非栈形网络与残差掩码反例。 -/
def layer2x2 : Layer where
  rows := 2
  cols := 2
  w := [[.Unknown, .Unknown], [.Unknown, .Unknown]]
  b := [.Unknown, .Unknown]
  s := [1, 1]

/-- 两个 `2×2` 层组成的栈形网络。 -/
def net2x2 : Net where
  layers := [layer2x2, layer2x2]

/-- `3×3` 的尾部层，用来构造非栈形但目标相邻对局部合法的网络。 -/
def layer3x3 : Layer where
  rows := 3
  cols := 3
  w := [[.Unknown, .Unknown, .Unknown],
    [.Unknown, .Unknown, .Unknown],
    [.Unknown, .Unknown, .Unknown]]
  b := [.Unknown, .Unknown, .Unknown]
  s := [1, 1, 1]

/-- 前两层局部 `Shape` 合法，但第三层与第二层不衔接。 -/
def netNonStack : Net where
  layers := [layer2x2, layer2x2, layer3x3]

/-- 这个网络不满足整栈 `StackShaped`。 -/
theorem not_stackShaped_netNonStack : ¬ StackShaped netNonStack.layers := by
  intro h
  have hshape : Shape layer2x2 layer3x3 := h.2.2.2.1
  rcases hshape with ⟨_hw, _hb, hrows⟩
  have hrow := hrows [.Unknown, .Unknown, .Unknown] (by simp [layer3x3])
  simp [layer2x2] at hrow

/-- **非栈形网络仍可检查**：`SwapAdjacent 0` 只看第 0、1 层的局部 `Shape`，
第三层的形状失配不影响 `SafeChecked`（旧版整栈 `StackShaped` 会误拒）。 -/
theorem safeChecked_nonStackShaped_swap :
    SafeChecked (GaugeRule.swapAdjacent 0) netNonStack [] := by
  refine ⟨[], [layer3x3], layer2x2, layer2x2, rfl, rfl, ?_, ?_, ?_⟩
  · simp [Shape, layer2x2]
  · simp [layer2x2]
  · simp [layer2x2]

/-- 普通掩码下的 `SwapAdjacent 0` 通过；用于残差掩码正例。 -/
theorem safeChecked_swap_net2x2 :
    SafeChecked (GaugeRule.swapAdjacent 0) net2x2 [] := by
  refine ⟨[], [], layer2x2, layer2x2, rfl, rfl, ?_, ?_, ?_⟩
  · simp [Shape, layer2x2]
  · simp [layer2x2]
  · simp [layer2x2]

/-- **残差目标层被拒**：第 0 层为残差时，`NegateRow 0 0` 不满足 `PlainRule`。 -/
theorem not_safeCheckedPlain_negateRow_residual_target :
    ¬ SafeCheckedPlain [true, false] (GaugeRule.negateRow 0 0) net2x2 [] := by
  intro h
  rcases h with ⟨_hsafe, hplain⟩
  simp [PlainRule, PlainPair] at hplain

/-- **残差下一层被拒**：第 1 层为残差时，作用在第 0 层的结构规则也被拒。 -/
theorem not_safeCheckedPlain_negateRow_residual_next :
    ¬ SafeCheckedPlain [false, true] (GaugeRule.negateRow 0 0) net2x2 [] := by
  intro h
  rcases h with ⟨_hsafe, hplain⟩
  simp [PlainRule, PlainPair] at hplain

/-- `seq` 的第二条同样受残差掩码约束。 -/
theorem not_safeCheckedPlain_seq_residual_next :
    ¬ SafeCheckedPlain [false, true]
      (GaugeRule.seq (.setScale 0 0 1) (.negateRow 0 0)) net2x2 [] := by
  intro h
  rcases h with ⟨_hsafe, hplain⟩
  simp [PlainRule, PlainPair] at hplain

/-- **`SetScale` 不受残差限制**：残差层上改 scale 仍通过 `SafeCheckedPlain`。 -/
theorem safeCheckedPlain_setScale_residual :
    SafeCheckedPlain [true, true] (GaugeRule.setScale 0 0 1) net2x2 [] := by
  refine ⟨?_, trivial⟩
  refine ⟨[], [layer2x2], layer2x2, rfl, rfl, ?_, ?_⟩
  · simp [layer2x2]
  · decide

/-- 普通掩码下的结构规则正例：目标与下一层都非残差时通过。 -/
theorem safeCheckedPlain_swap_plain :
    SafeCheckedPlain [false, false] (GaugeRule.swapAdjacent 0) net2x2 [] :=
  ⟨safeChecked_swap_net2x2, by simp [PlainRule, PlainPair]⟩

end GaugeRuleCheck
end WSP
end TritFormal
