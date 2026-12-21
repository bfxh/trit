/-
trit-formal / WSPSkip.lean

残差**跳连**（residual / skip connection）的语义锚点。对应两份主库源码：

- `crates/trit-wspace/src/net.rs` 的 `Layer { resid }` 与 `Net::forward` 里的
  `if layer.resid { residual::skip(...) }` 分支；
- `crates/trit-wspace/src/net/residual.rs` 的 `skip`：
  `y[i] = sign(act[i] + x[i])`——两个三值相加落在 `-2..=2`，再取符号。

注意：这是**跳连**，与 `residual.rs` 里的低秩**数值**残差 sidecar 同名不同物。

边界：Rust 在 `next.len() != prev.len()` 时返回 `Error::Shape`；Lean 的 `List.zipWith`
会**截断**。`skipChecked` 把长度检查显式建成 `Option`，`skipChecked_none_iff` 钉住
“只有长度不等才返回 `none`”，良构路径仍用 `SkipLayer.act`。其余层（非跳连）的形状检查
不在本模型里。

零依赖：只用 Lean 核心库（与 `TritFormal` 其余模块同一条约束）。
-/
import Init.Data.List.Nat.TakeDrop
import Init.Data.List.Zip
import TritFormal.WSP
import Init.RCases
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace SkipConn

/-- 逐位相加再取符号：`sign(a + b)`。与 `net/residual.rs::skip` 的
`Trit::sign_of(a.to_i8() + b.to_i8())` 同一式。 -/
def addSign (a b : Trit) : Trit := signOf (a.toInt + b.toInt)

/-- 残差层：一层权重 + 一个跳连开关。 -/
structure SkipLayer where
  /-- 被跳连包住的那一层。 -/
  layer : Layer
  /-- 是否打开跳连。 -/
  skip : Bool

/-- 残差层前向。开关关闭时就是 `Layer.act`；打开时逐位 `sign(act + 输入)`。 -/
def SkipLayer.act (r : SkipLayer) (x : List Trit) : List Trit :=
  if r.skip then List.zipWith addSign (r.layer.act x) x else r.layer.act x

/-- 残差网络：层表。 -/
structure SkipNet where
  layers : List SkipLayer

/-- 逐层前向（结构递归，便于逐层改写）。 -/
def forwardLayers : List SkipLayer → List Trit → List Trit
  | [], x => x
  | r :: rs, x => forwardLayers rs (r.act x)

/-- 残差网络前向，对应 `Net::forward` 的 `resid` 分支。 -/
def SkipNet.forward (n : SkipNet) (x : List Trit) : List Trit :=
  forwardLayers n.layers x

/-! ### 弃权口径的三条基本事实 -/

/-- 跳过通道为零时，输出就是本层激活（`sign(0 + a) = a`）。 -/
theorem addSign_zero_left : ∀ a : Trit, addSign .Unknown a = a := by
  intro a
  cases a <;> rfl

/-- 激活为零时，输出就是跳过通道（`sign(a + 0) = a`）。 -/
theorem addSign_zero_right : ∀ a : Trit, addSign a .Unknown = a := by
  intro a
  cases a <;> rfl

/-- 零激活不改变任何一串输入：`sign(0 + x) = x`（长度对齐时逐位）。 -/
theorem zipWith_addSign_replicate_left : ∀ xs : List Trit,
    List.zipWith addSign (List.replicate xs.length .Unknown) xs = xs := by
  intro xs
  induction xs with
  | nil => rfl
  | cons x xs ih =>
      cases x <;> simp [Trit.toInt, signOf, List.replicate, addSign, ih]

/-- 零输入不改变任何一串激活（长度对齐时逐位）。 -/
theorem zipWith_addSign_replicate : ∀ ys : List Trit,
    List.zipWith addSign ys (List.replicate ys.length .Unknown) = ys := by
  intro ys
  induction ys with
  | nil => rfl
  | cons y ys ih =>
      cases y <;> simp [Trit.toInt, signOf, List.replicate, addSign, ih]

/-! ### 跳连的三条语义 -/

/-- 关闭跳连就是原前馈（`Net::forward` 里没走 `resid` 分支的那条路）。 -/
theorem act_skip_off (l : Layer) (x : List Trit) :
    (⟨l, false⟩ : SkipLayer).act x = l.act x := rfl

/-- 本层激活为零时，跳连把输入原样送出去（sign(0 + x) = x）。 -/
theorem act_skip_when_act_zero (l : Layer) (x : List Trit)
    (h : l.act x = List.replicate x.length .Unknown) :
    (⟨l, true⟩ : SkipLayer).act x = x := by
  simp [SkipLayer.act, h, zipWith_addSign_replicate_left]

/-- 2 × 2 全零层。 -/
def zeroLayer2 : Layer where
  rows := 2
  cols := 2
  w := [[.Unknown, .Unknown], [.Unknown, .Unknown]]
  b := [.Unknown, .Unknown]
  s := [1, 1]

/-- 零权重层 + 跳连 = 恒等：残差通道本身不丢信息（`act = 0`，逐位 `sign(x) = x`）。 -/
theorem zero_layer_skip_identity (a b : Trit) :
    (⟨zeroLayer2, true⟩ : SkipLayer).act [a, b] = [a, b] := by
  cases a <;> cases b <;> decide

/-- 相反的一对三值在跳连里互相抵消：`sign(a + (-a)) = 0`。这是反例左侧
（`-1 + 1` 弃权）的一般形式。 -/
theorem addSign_neg_self : ∀ a : Trit, addSign a a.neg = .Unknown := by
  intro a
  cases a <;> rfl

/-! ### 长度检查：`residual::skip` 的 `Error::Shape` 分支 -/

/-- 跳连的实现式：长度相等才逐位相加，否则 `none`——对应 Rust
`residual::skip` 在 `next.len() != prev.len()` 时的 `Error::Shape`。 -/
def skipChecked (next prev : List Trit) : Option (List Trit) :=
  if next.length = prev.length then some (List.zipWith addSign next prev) else none

/-- `skipChecked` 只有在长度不等时才报错。 -/
theorem skipChecked_none_iff (next prev : List Trit) :
    skipChecked next prev = none ↔ next.length ≠ prev.length := by
  unfold skipChecked
  by_cases h : next.length = prev.length <;> simp [h]

/-- 良构路径就是 `zipWith addSign`，与 `SkipLayer.act` 的跳连分支同一式。 -/
theorem skipChecked_some_iff (next prev out : List Trit) :
    skipChecked next prev = some out ↔
      next.length = prev.length ∧ out = List.zipWith addSign next prev := by
  unfold skipChecked
  by_cases h : next.length = prev.length <;> simp [h, eq_comm]

/-- 成功时输出长度等于激活长度（`zipWith` 不截断到更短的一侧）。 -/
theorem skipChecked_length {next prev out : List Trit}
    (h : skipChecked next prev = some out) : out.length = next.length := by
  rcases (skipChecked_some_iff next prev out).mp h with ⟨hlen, rfl⟩
  simp [List.length_zipWith, hlen]

/-- 带长度检查的残差层前向：关跳连时不做跳连形状检查，开跳连时走 `skipChecked`。 -/
def SkipLayer.actChecked (r : SkipLayer) (x : List Trit) : Option (List Trit) :=
  if r.skip then skipChecked (r.layer.act x) x else some (r.layer.act x)

/-- 关跳连时 `actChecked` 就是原前向，不会因长度报错。 -/
theorem actChecked_skip_off (l : Layer) (x : List Trit) :
    (⟨l, false⟩ : SkipLayer).actChecked x = some (l.act x) := rfl

/-- 开跳连时，报错 ⇔ 激活长度与输入长度不等。 -/
theorem actChecked_skip_on_none_iff (l : Layer) (x : List Trit) :
    (⟨l, true⟩ : SkipLayer).actChecked x = none ↔ (l.act x).length ≠ x.length := by
  simp [SkipLayer.actChecked, skipChecked_none_iff]

/-- 开跳连且长度对齐时，`actChecked` 的返回值就是 `SkipLayer.act`。 -/
theorem actChecked_skip_on_some_iff (l : Layer) (x out : List Trit) :
    (⟨l, true⟩ : SkipLayer).actChecked x = some out ↔
      (l.act x).length = x.length ∧ out = (⟨l, true⟩ : SkipLayer).act x := by
  simp [SkipLayer.actChecked, skipChecked_some_iff, SkipLayer.act]

/-! ### gauge 规则不能穿过跳连：2 层 1×1 的最小反例 -/

/-- 1×1 单行层：权重 `w`、偏置弃权、scale 为 1。 -/
def layer1 (w : Trit) : Layer where
  rows := 1
  cols := 1
  w := [[w]]
  b := [.Unknown]
  s := [1]

/-- 两层 1×1 网；`skip` 只开在第 0 层。 -/
def twoLayer (skip : Bool) (w0 w1 : Trit) : SkipNet where
  layers := [⟨layer1 w0, skip⟩, ⟨layer1 w1, false⟩]

/-- 单行跳连的最小往返：本层激活 `-1`、输入 `+1`，`sign(-1 + 1) = 0`，跳连弃权。 -/
theorem skip_single_row_abstains :
    (⟨layer1 .False, true⟩ : SkipLayer).act [.True] = [.Unknown] := by decide

/-- 无跳连时原网输出：`sign(-1·1) = -1`，再 `sign(+1·(-1)) = -1`。 -/
theorem plain_negate_row_left :
    (twoLayer false .False .True).forward [.True] = [.False] := by decide

/-- 取反后的网（第 0 层整行取反、第 1 层整列取反）：输出仍是 `-1`。 -/
theorem plain_negate_row_right :
    (twoLayer false .True .False).forward [.True] = [.False] := by decide

/-- **无跳连时**，第 0 层整行取反 + 第 1 层整列取反不改变前向——`negateRow` 的 gauge 性
在这个最小网上的实例。 -/
theorem plain_negate_row_invariant :
    (twoLayer false .False .True).forward [.True]
      = (twoLayer false .True .False).forward [.True] := by decide

/-- 同一张网开跳连后，原网输出 `0`：跳连把 `-1 + 1` 弃权，第二层收到 `0`。 -/
theorem skip_negate_row_left :
    (twoLayer true .False .True).forward [.True] = [.Unknown] := by decide

/-- 取反后输出 `-1`：跳连把 `+1 + 1` 放大成正号，第二层输出负号。 -/
theorem skip_negate_row_right :
    (twoLayer true .True .False).forward [.True] = [.False] := by decide

/-- **开跳连后同一条 gauge 规则不再保持前向**：`[.Unknown]` 对 `[.False]`。
这就是 Rust `normalize_rules` 对残差层直接报错的原因——不是实现偷懒，而是
取反/换位在跳连下会改变函数。 -/
theorem skip_negate_row_breaks :
    (twoLayer true .False .True).forward [.True]
      ≠ (twoLayer true .True .False).forward [.True] := by decide

/-! ### 2×2 复核：与 `tests/resid_gauge.rs` 同一组数字 -/

/-- 2×2 残差层：`w = [[1,0],[0,1]]`、`b = [1,0]`。 -/
def resid2x2 : Layer where
  rows := 2
  cols := 2
  w := [[.True, .Unknown], [.Unknown, .True]]
  b := [.True, .Unknown]
  s := [1, 1]

/-- 把 `NegateRow { layer := 0, row := 0 }` 的手工结果写出来：第 0 行权重与偏置翻号。 -/
def resid2x2Neg : Layer where
  rows := 2
  cols := 2
  w := [[.False, .Unknown], [.Unknown, .True]]
  b := [.False, .Unknown]
  s := [1, 1]

/-- 第 1 层普通层：`w = [[1,1],[1,-1]]`、`b = [0,0]`。 -/
def plain2x2 : Layer where
  rows := 2
  cols := 2
  w := [[.True, .True], [.True, .False]]
  b := [.Unknown, .Unknown]
  s := [1, 1]

/-- 第 0 层取反后，第 1 层的第 0 列也要翻号：`w = [[-1,1],[-1,-1]]`。 -/
def plain2x2Neg : Layer where
  rows := 2
  cols := 2
  w := [[.False, .True], [.False, .False]]
  b := [.Unknown, .Unknown]
  s := [1, 1]

/-- 2×2 两层网；`skip` 只开在第 0 层。 -/
def twoLayer2x2 (skip : Bool) (l0 l1 : Layer) : SkipNet where
  layers := [⟨l0, skip⟩, ⟨l1, false⟩]

/-- 原网前向：第 0 层 `act = (1,1)`、跳连后仍是 `(1,1)`，第 1 层输出 `(1,0)`。 -/
theorem resid2x2_forward :
    (twoLayer2x2 true resid2x2 plain2x2).forward [.True, .True]
      = [.True, .Unknown] := by decide

/-- 取反后的网：第 0 层 `act = (-1,1)`、跳连弃权成 `(0,1)`，第 1 层输出 `(1,-1)`。 -/
theorem resid2x2_negated_forward :
    (twoLayer2x2 true resid2x2Neg plain2x2Neg).forward [.True, .True]
      = [.True, .False] := by decide

/-- **2×2 上同一条 `NegateRow` 也不保前向**：`(1,0)` 对 `(1,-1)`。与
`crates/trit-wspace/tests/resid_gauge.rs::negate_row_on_residual_layer_changes_forward`
用同一组权重、偏置和输入。 -/
theorem resid2x2_negate_breaks :
    (twoLayer2x2 true resid2x2 plain2x2).forward [.True, .True]
      ≠ (twoLayer2x2 true resid2x2Neg plain2x2Neg).forward [.True, .True] := by decide

end SkipConn
end WSP
end TritFormal

-- @proof-triple positive: resid2x2_forward
-- @proof-triple negative: skipChecked_none_iff
-- @proof-triple hardened: skipChecked_some_iff
