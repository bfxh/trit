/-
trit-formal / WSP.lean

权重空间编程（`crates/trit-wspace`）的语义锚点。对应两份**当前主库**源码：

- `crates/trit-wspace/src/trit.rs`：带符号三值 `Trit`（`Neg = -1`、`Zero = 0`、`Pos = +1`）
  与 `Trit::sign_of`；
- `crates/trit-wspace/src/net.rs`：`Layer::activate` 的
  `y[r] = sign(Σ_c w[r,c]·x[c] + b[r])`，以及 `Net::forward` 的逐层串联。

与 `TritFormal.K3` 等不同，这里的 `Ternary` 不做逻辑运算，只当**带符号权重**用：
`False` 读作 `-1`、`Unknown` 读作 `0`、`True` 读作 `+1`（`Trit::to_i8` 的同一套编码）。
逻辑层的 K3/Ł3/B3 由 `TritFormal.K3` / `L3` / `B3` 负责，两套语义**不混用**。

形状边界：Rust 的 `Layer::with_scales` 在构造期就拒绝空层、长度不符与非正 scale；
本文件只建模**已通过构造检查的良构层**，不建模 `zip` 截断与越界读取。

零依赖：只用 Lean 核心库（与 `TritFormal` 其余模块同一条约束）。
-/

import Init.Data.Rat.Lemmas
import Init.Data.Rat.Basic
import TritFormal.Trit
import Init.RCases

namespace TritFormal
namespace WSP

/-- 带符号三值，与 `trit-wspace::trit::Trit` 同一集合、不同解释：
`False`（-1）/ `Unknown`（0）/ `True`（+1）。 -/
abbrev Trit := Ternary

namespace Trit

/-- 与 `Trit::to_i8` 一致：`Neg → -1`、`Zero → 0`、`Pos → +1`。 -/
def toInt : Trit → Int
  | .False => -1
  | .Unknown => 0
  | .True => 1

/-- 与 `Trit::from_i8` 一致：只接受 `-1/0/+1`，其余返回 `none`。 -/
def ofInt : Int → Option Trit
  | -1 => some .False
  | 0 => some .Unknown
  | 1 => some .True
  | _ => none

/-- 与 `Trit::neg` 一致：`-1 ↔ +1`，`0` 不变（即逻辑层的 `knot`）。 -/
def neg : Trit → Trit
  | .False => .True
  | .Unknown => .Unknown
  | .True => .False

/-- 与 `Trit::cycle` 一致：`-1 → 0 → +1 → -1`。 -/
def cycle : Trit → Trit
  | .False => .Unknown
  | .Unknown => .True
  | .True => .False

/-- 编码单射：`toInt` 相同则三值相同。 -/
theorem toInt_inj : ∀ a b : Trit, a.toInt = b.toInt → a = b := by
  intro a b h
  cases a <;> cases b <;> simp [toInt] at h ⊢

/-- 编码往返：`ofInt ∘ toInt = some`（对应 `Trit::from_i8(t.to_i8()) = Some(t)`）。 -/
theorem ofInt_toInt : ∀ a : Trit, ofInt a.toInt = some a := by
  intro a
  cases a <;> rfl

/-- 取反在整数层就是取负。 -/
theorem toInt_neg : ∀ a : Trit, a.neg.toInt = -a.toInt := by
  intro a
  cases a <;> rfl

/-- 双重取反回到原值（`Trit::neg` 是对合）。 -/
theorem neg_neg : ∀ a : Trit, a.neg.neg = a := by
  intro a
  cases a <;> rfl

/-- `cycle` 的阶是 3。 -/
theorem cycle_cycle_cycle : ∀ a : Trit, a.cycle.cycle.cycle = a := by
  intro a
  cases a <;> rfl

/-- `cycle` 走一步等于加一（`-1 → 0 → +1`，`+1` 回绕到 `-1`）。 -/
theorem toInt_cycle : ∀ a : Trit, a.cycle.toInt = if a.toInt = 1 then -1 else a.toInt + 1 := by
  intro a
  cases a <;> rfl

end Trit

/-- 整数符号判决，逐字对应 `Trit::sign_of`：负数 → `Neg`，正数 → `Pos`，零 → `Zero`。
`Σ = 0` 输出弃权而不是随机 tie-break，这是本 crate 的语义约定（`net.rs` 文档第 7 行）。 -/
def signOf (v : Int) : Trit :=
  if v < 0 then .False else if v > 0 then .True else .Unknown

/-- `signOf` 的负支。 -/
theorem signOf_neg {v : Int} (h : v < 0) : signOf v = .False := by
  simp [signOf, h]

/-- `signOf` 的正支。 -/
theorem signOf_pos {v : Int} (h : 0 < v) : signOf v = .True := by
  have h' : ¬ v < 0 := Int.not_lt.mpr (Int.le_of_lt h)
  simp [signOf, h', h]

/-- `signOf` 的零支：零是**弃权**，不是任何一侧。 -/
theorem signOf_zero : signOf 0 = .Unknown := by
  simp [signOf]

/-- `signOf` 与整数序一致：判决不是猜的，是三支穷尽。 -/
theorem signOf_trichotomy (v : Int) :
    (signOf v = .False ∧ v < 0) ∨ (signOf v = .Unknown ∧ v = 0) ∨
      (signOf v = .True ∧ 0 < v) := by
  rcases Int.lt_trichotomy v 0 with h | h | h
  · exact Or.inl ⟨signOf_neg h, h⟩
  · exact Or.inr (Or.inl ⟨by simp [signOf, h], h⟩)
  · exact Or.inr (Or.inr ⟨signOf_pos h, h⟩)

/-- **正 scale 不改行为**（`trit.rs` / `net.rs` 的规范自由度之一）。

`Layer::with_scales` 强制 `scale > 0`；在正标量下 `sign(λ·a) = sign(a)`，
所以 scale 只影响 f32 读数（`Layer::raw`），不进三值判决。 -/
theorem signOf_mul_pos {lam : Int} (hlam : 0 < lam) (a : Int) :
    signOf (lam * a) = signOf a := by
  rcases Int.lt_trichotomy a 0 with h | h | h
  · have h' : lam * a < 0 := Int.mul_neg_of_pos_of_neg hlam h
    rw [signOf_neg h', signOf_neg h]
  · subst h
    simp [signOf]
  · have h' : 0 < lam * a := Int.mul_pos hlam h
    rw [signOf_pos h', signOf_pos h]

/-- 整数内积 + 偏置，逐字对应 `Layer::activate` 的累加：
`acc = b + Σ_c w[c]·x[c]`。列表等长由层构造期保证。 -/
def preAct (w x : List Trit) (b : Trit) : Int :=
  b.toInt + (List.zipWith (fun a c => a.toInt * c.toInt) w x).sum

/-- 一层的三值全连接权重（按行分组，与 `Layer::rows × cols` 同构）。

`scale` 保留在结构里，是为了让「它不进行为」这件事在类型上可见：
`act` 的定义里根本没有出现 `s`（见 `act_scale_indep`）。 -/
structure Layer where
  /-- 行数（输出维）。 -/
  rows : Nat
  /-- 列数（输入维）。 -/
  cols : Nat
  /-- 每行的三值权重，行内长度应为 `cols`。 -/
  w : List (List Trit)
  /-- 每行偏置，长度应为 `rows`。 -/
  b : List Trit
  /-- 每行正 scale（只影响 f32 读数）。 -/
  s : List Rat

/-- 一层前向：`y[r] = sign(Σ_c w[r,c]·x[c] + b[r])`，与 `Layer::activate` 同式。
注意 `s` 不出现在任何位置——正 scale 是**行为无关**的自由度。 -/
def Layer.act (l : Layer) (x : List Trit) : List Trit :=
  List.zipWith (fun row bias => signOf (preAct row x bias)) l.w l.b

/-- **scale 是规范自由度**：只改 `s` 不改变任何输入上的输出（逐点相等）。 -/
theorem Layer.act_scale_indep (l : Layer) (s' : List Rat) (x : List Trit) :
    ({ l with s := s' } : Layer).act x = l.act x := by
  rfl

/-- 网络：逐层串联，对应 `Net { layers }`。 -/
structure Net where
  /-- 从输入到输出依次排列的层。 -/
  layers : List Layer

/-- 逐层前向（对层表做结构递归，便于逐层改写），对应 `Net::forward`。 -/
def forwardLayers : List Layer → List Trit → List Trit
  | [], x => x
  | l :: ls, x => forwardLayers ls (l.act x)

/-- 前向，对应 `Net::forward`：逐层 `activate`，最后一层输出即网络输出。 -/
def Net.forward (n : Net) (x : List Trit) : List Trit :=
  forwardLayers n.layers x

/-- 空网络是恒等。 -/
theorem Net.forward_nil (x : List Trit) : Net.forward ⟨[]⟩ x = x := rfl

/-- 前向按层展开（供逐层改写用）。 -/
theorem Net.forward_cons (l : Layer) (ls : List Layer) (x : List Trit) :
    Net.forward ⟨l :: ls⟩ x = Net.forward ⟨ls⟩ (l.act x) := rfl

/-! ## 与主库 `examples/program_xor.rs` 的同一台网络

`program_xor` 手写的 XOR 网络：
`h1 = sign(-a - b - 1)`、`h2 = sign(-a - b + 1)`、`out = sign(-h1 + h2 - 1)`。
下面把同一组权重搬进 Lean，并证明它在四个布尔输入上就是 XOR——
这是语义锚点的最小端到端样例（真值表由内核算，不由人读）。 -/

/-- `program_xor.rs` 的 layer 0：2 行 × 2 列，`[-1,-1, -1,-1]`，偏置 `[-1, +1]`。 -/
def xorLayer0 : Layer where
  rows := 2
  cols := 2
  w := [[.False, .False], [.False, .False]]
  b := [.False, .True]
  s := [1, 1]

/-- `program_xor.rs` 的 layer 1：1 行 × 2 列，`[-1, +1]`，偏置 `[-1]`。 -/
def xorLayer1 : Layer where
  rows := 1
  cols := 2
  w := [[.False, .True]]
  b := [.False]
  s := [1]

/-- `program_xor.rs` 的整台网络。 -/
def xorNet : Net where
  layers := [xorLayer0, xorLayer1]

/-- 布尔编码：`false ↦ -1`、`true ↦ +1`（`Oracle::boolean` 的输入口径）。 -/
def bit (b : Bool) : Trit := if b then .True else .False

/-- 布尔解码：非 `+1` 一律读 `false`（网络在这四个输入上只出 `±1`）。 -/
def toBit (t : Trit) : Bool := t == .True

/-- 最小端到端样例：Lean 侧算出 `program_xor.rs` 那台网络就是 XOR。
四个点全部由内核 `decide`，不是抽样。 -/
theorem xorNet_is_xor (a b : Bool) :
    Net.forward xorNet [bit a, bit b] = [bit (a != b)] := by
  cases a <;> cases b <;> decide

/-- 同一台网络在 `(false,false)` 上的读数，逐字对应 `program_xor` 的输出行 `(-,-) -> -`。 -/
example : Net.forward xorNet [.False, .False] = [.False] := by decide

end WSP
end TritFormal

-- @proof-triple positive: signOf_mul_pos
-- @proof-triple negative: signOf_neg
-- @proof-triple hardened: toInt_inj
