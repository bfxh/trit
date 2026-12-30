/-
trit-formal / WSPSkipScale.lean

残差**跳连**下的 **scale 行为无关性**：`SetScale` 不改变三值前向。

跳连语义本身在 [`WSPSkip`](WSPSkip.lean)（`y = sign(act + x)`）；本模块只补一件
此前缺失的事：**跳连层改 scale 也不改前向**。

理由：残差层的**结构** gauge 规则（`NegateRow` / `SwapAdjacentRow`）在跳连下**会**
改变前向，所以 Rust `gauge::normalize_rules` 对残差层整网拒绝
（`WSPSkip.skip_negate_row_breaks` / `resid2x2_negate_breaks` 是最小反例）。但
`SetScale` 只写 `Layer::scales`（`net.rs::set_scale`），而三值判决路径
`Layer::activate` 与 `residual::skip`（`net/residual.rs`）**都不读 `scales`**。

对照：[`WSPNetLayers`](WSPNetLayers.lean) 的 `Layer.act_scale_indep` 是**非跳连**版；
跳连版此前只有 Rust 侧单点例子（`tests/resid_gauge.rs`），Lean 侧无证明。
本模块补一条**一般性**定理（任意层 / scale / 输入 / 层数）+ 锚点。
-/
import TritFormal.WSPSkip

namespace TritFormal
namespace WSP
namespace SkipConn

/-- 跳连层改 scale 前后 act 逐点相同。

`SkipLayer.act` 的定义里没有 `s`，所以这是**定义等价**（`rfl`）。 -/
theorem skip_act_scale_indep (l : Layer) (sk : Bool) (s : List Rat) (x : List Trit) :
    (⟨{ l with s := s }, sk⟩ : SkipLayer).act x = (⟨l, sk⟩ : SkipLayer).act x := by
  cases sk <;> rfl

/-- 逐层改 scale 的层表；层数与 scale 表不匹配时截断到空表（对应 Rust `Edit::SetScale`）。 -/
def setScalesLayers : List SkipLayer → List (List Rat) → List SkipLayer
  | [], _ => []
  | r :: rs, s :: ss => ⟨{ r.layer with s := s }, r.skip⟩ :: setScalesLayers rs ss
  | _ :: _, [] => []

/-- **网络级：逐层改 scale 不改变跳连网的前向**。

这是 `normalize_rules` 里那条 `SetScale` 规则的正确性依据：把每层每行的 scale 归一到 1
并逐条施加，在三值 `forward` 上是**恒等**的——包括它拒绝的残差网上也一样
（`SetScale` 不受残差层限制，只有结构规则受）。层数与 scale 表等长是前提。

公理面 `[propext]`：证明里刻意**不用** `simp only [setScalesLayers, forwardLayers]`
（同时展开两个递归定义会让 simp 走方程匹配，从而引入 `Classical.choice`），改用 `show`
精确指定目标形状 + `cases hlen` 处理长度分支。 -/
theorem skipNet_forward_scale_indep (layers : List SkipLayer) (s' : List (List Rat))
    (x : List Trit) (hlen : s'.length = layers.length) :
    forwardLayers (setScalesLayers layers s') x = forwardLayers layers x := by
  induction layers generalizing x s' with
  | nil =>
      cases s' with
      | nil => rfl
      | cons s ss => cases hlen
  | cons r rs ih =>
      cases s' with
      | nil => cases hlen
      | cons s ss =>
          have h1 : (⟨{ r.layer with s := s }, r.skip⟩ : SkipLayer).act x = r.act x :=
            skip_act_scale_indep r.layer r.skip s x
          have hlen' : ss.length = rs.length := by
            exact Nat.succ.inj (by simpa using hlen)
          have h2 := ih ss (r.act x) hlen'
          show forwardLayers (setScalesLayers rs ss) (r.act x) = forwardLayers rs (r.act x)
          exact h2

/-- **锚点**：`WSPSkip` 里那张 2×2 跳连网，第 1 层第 0 行的 scale 从 1 改成 2，
前向不变。与 Rust 侧 `tests/resid_gauge.rs` 的
`set_scale_on_residual_layer_still_allowed` 同网同输入同位置。 -/
theorem resid2x2_setScale_anchor :
    forwardLayers
        (setScalesLayers (twoLayer2x2 true resid2x2 plain2x2).layers [[1, 1], [2, 1]])
        [.True, .True]
      = (twoLayer2x2 true resid2x2 plain2x2).forward [.True, .True] := by
  decide

/-- **反向证据**：两个不同的 scale 给出**逐点相同**的 act——`s` 确实被判决路径完全忽略。 -/
theorem skip_act_ignores_scale (l : Layer) (sk : Bool) (x : List Trit) :
    ∃ s s' : List Rat, s ≠ s' ∧
      (⟨{ l with s := s }, sk⟩ : SkipLayer).act x = (⟨{ l with s := s' }, sk⟩ : SkipLayer).act x := by
  refine ⟨[1], [2], by decide, ?_⟩
  cases sk <;> rfl

end SkipConn
end WSP
end TritFormal

-- @proof-triple positive: skip_act_scale_indep
-- @proof-triple negative: skip_act_ignores_scale
-- @proof-triple hardened: skipNet_forward_scale_indep
