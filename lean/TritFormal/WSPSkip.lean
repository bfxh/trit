/-
trit-formal / WSPSkip.lean

残差**跳连**（residual / skip connection）的语义锚点。对应两份主库源码：

- `crates/trit-wspace/src/net.rs` 的 `Layer { resid }` 与 `Net::forward` 里的
  `if layer.resid { residual::skip(...) }` 分支；
- `crates/trit-wspace/src/net/residual.rs` 的 `skip`：
  `y[i] = sign(act[i] + x[i])`——两个三值相加落在 `-2..=2`，再取符号。

注意：这是**跳连**，与 `residual.rs` 里的低秩**数值**残差 sidecar 同名不同物。

边界：Rust 在 `next.len() != prev.len()` 时返回 `Error::Shape`；Lean 的 `List.zipWith`
会**截断**。模型只覆盖 `rows == cols` 的良构用法；长度不等报错这条由
`crates/trit-wspace/tests/skip.rs` 钉住，不在模型里。

零依赖：只用 Lean 核心库（与 `TritFormal` 其余模块同一条约束）。
-/
import TritFormal.WSP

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

end SkipConn
end WSP
end TritFormal
