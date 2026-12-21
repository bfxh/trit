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

import TritFormal.Trit
import Init.Data.Int.Order
import Init.Data.List.Impl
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


end WSP
end TritFormal

-- @proof-triple positive: signOf_mul_pos
-- @proof-triple negative: signOf_neg
-- @proof-triple hardened: toInt_inj
