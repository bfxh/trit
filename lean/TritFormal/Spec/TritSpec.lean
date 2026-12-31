/-
trit-formal / Spec/TritSpec.lean

**规格隔离层**：`trit-ops::trit` 的平衡三值标量与代数契约。

模型口径：
- 平衡三值抽象为 `Tri = neg | zero | pos`，数值通过 `Tri.val : Int` 映射到
  `-1 / 0 / +1`；
- `Tri.ofInt?` 对应 `Trit::new`：仅接受 `-1, 0, 1`；
- 饱和加法、Kleene 与 Łukasiewicz 运算都通过整数值 + `ofClamped` 建模，
  与 Rust 的 `i8` 常量运算逐分支对应（`i8` 范围内不会溢出：输入只有 3 个值）；
- `signOfInt` 是 `Trit::sign_of` 的符号分类抽象：只承诺正 / 负 / 零三分支，
  f32 的 NaN / ±0 细节由 Rust 锚点承接；
- `VT` 对应 `trit_core::value::Ternary`，`fromVT` / `toVT` 对应
  `Trit::from_ternary` / `Trit::to_ternary`。
-/

import Init.NotationExtra

namespace TritFormal
namespace TritSpec

/-- 平衡三值标量。 -/
inductive Tri where
  | neg
  | zero
  | pos
  deriving DecidableEq, Repr

/-- 平衡三值的整数值 `-1 / 0 / +1`。 -/
def Tri.val : Tri → Int
  | neg => -1
  | zero => 0
  | pos => 1

/-- 校验构造（对应 `Trit::new`）。 -/
def Tri.ofInt? (n : Int) : Option Tri :=
  if n = -1 then some Tri.neg
  else if n = 0 then some Tri.zero
  else if n = 1 then some Tri.pos
  else none

/-- 夹到 `[-1, 1]`。 -/
def clamp3 (x : Int) : Int :=
  if x ≥ 1 then 1 else if x ≤ -1 then -1 else 0

/-- 任意整数夹到三值；用于饱和加与 Łukasiewicz 运算。 -/
def Tri.ofClamped (x : Int) : Tri :=
  if x ≥ 1 then Tri.pos else if x ≤ -1 then Tri.neg else Tri.zero

/-- 三值取反。 -/
def Tri.negate : Tri → Tri
  | Tri.neg => Tri.pos
  | Tri.zero => Tri.zero
  | Tri.pos => Tri.neg

/-- 三值乘法（GF(3) 符号乘法；`±1 * ±1 = ±1`）。 -/
def Tri.mul (a b : Tri) : Tri :=
  Tri.ofClamped (a.val * b.val)

/-- 饱和三值加法：`a + b` 夹到 `[-1, 1]`。 -/
def Tri.addSat (a b : Tri) : Tri :=
  Tri.ofClamped (a.val + b.val)

/-- Kleene 合取（格序下确界 = `min`）。 -/
def Tri.kleeneAnd (a b : Tri) : Tri :=
  if a.val ≤ b.val then a else b

/-- Kleene 析取（格序上确界 = `max`）。 -/
def Tri.kleeneOr (a b : Tri) : Tri :=
  if a.val ≥ b.val then a else b

/-- Łukasiewicz 合取：`max(-1, a + b - 1)`。 -/
def Tri.lukAnd (a b : Tri) : Tri :=
  Tri.ofClamped (a.val + b.val - 1)

/-- Łukasiewicz 析取：`min(1, a + b + 1)`。 -/
def Tri.lukOr (a b : Tri) : Tri :=
  Tri.ofClamped (a.val + b.val + 1)

/-- 实数取符号的三值抽象（只建模正 / 负 / 零分支）。 -/
def signOfInt (n : Int) : Tri :=
  if n > 0 then Tri.pos else if n < 0 then Tri.neg else Tri.zero

/-- 逻辑三值 `Ternary`。 -/
inductive VT where
  | fals
  | unknown
  | tru
  deriving DecidableEq, Repr

/-- 逻辑三值 → 平衡三值。 -/
def fromVT : VT → Tri
  | VT.fals => Tri.neg
  | VT.unknown => Tri.zero
  | VT.tru => Tri.pos

/-- 平衡三值 → 逻辑三值。 -/
def toVT : Tri → VT
  | Tri.neg => VT.fals
  | Tri.zero => VT.unknown
  | Tri.pos => VT.tru

/-- 构造、夹取、取反与乘法的 refinement 契约。 -/
structure TritCoreRefines : Prop where
  /-- `Trit::new` 接受且仅接受 `-1/0/1`，结果值等于输入。 -/
  new_some_iff : ∀ n t, Tri.ofInt? n = some t ↔ t.val = n ∧ -1 ≤ n ∧ n ≤ 1
  /-- 越界整数被拒绝。 -/
  new_none_iff : ∀ n, Tri.ofInt? n = none ↔ n < -1 ∨ 1 < n
  /-- 夹取结果恒在三值范围内。 -/
  clamp_val : ∀ x, -1 ≤ (Tri.ofClamped x).val ∧ (Tri.ofClamped x).val ≤ 1
  /-- 已在范围内的整数夹取后数值保持不变。 -/
  clamp_eq : ∀ x, -1 ≤ x → x ≤ 1 → (Tri.ofClamped x).val = x
  /-- 数值夹取等于 `clamp3`。 -/
  clamp3_val : ∀ x, (Tri.ofClamped x).val = clamp3 x
  /-- 取反是对合且数值取负。 -/
  negate_involutive : ∀ a, Tri.negate (Tri.negate a) = a
  negate_val : ∀ a, (Tri.negate a).val = -a.val
  /-- 乘法与整数值乘积一致。 -/
  mul_val : ∀ a b, (Tri.mul a b).val = a.val * b.val
  mul_comm : ∀ a b, Tri.mul a b = Tri.mul b a
  mul_assoc : ∀ a b c, Tri.mul (Tri.mul a b) c = Tri.mul a (Tri.mul b c)
  mul_one : ∀ a, Tri.mul a Tri.pos = a

/-- 饱和加、格运算、符号分类与三值桥接的 refinement 契约。 -/
structure TritOrderRefines : Prop where
  /-- 饱和加法等于 `a + b` 夹到 `[-1, 1]`。 -/
  addSat_val : ∀ a b, (Tri.addSat a b).val = clamp3 (a.val + b.val)
  addSat_comm : ∀ a b, Tri.addSat a b = Tri.addSat b a
  addSat_pos_pos : Tri.addSat Tri.pos Tri.pos = Tri.pos
  addSat_neg_neg : Tri.addSat Tri.neg Tri.neg = Tri.neg
  /-- Kleene 运算分别为格序 `min` / `max`。 -/
  kleeneAnd_val : ∀ a b, (Tri.kleeneAnd a b).val = min a.val b.val
  kleeneOr_val : ∀ a b, (Tri.kleeneOr a b).val = max a.val b.val
  /-- Łukasiewicz 运算分别是 `clamp3(a+b-1)` 与 `clamp3(a+b+1)`。 -/
  lukAnd_val : ∀ a b, (Tri.lukAnd a b).val = clamp3 (a.val + b.val - 1)
  lukOr_val : ∀ a b, (Tri.lukOr a b).val = clamp3 (a.val + b.val + 1)
  /-- 符号分类：正数为 `pos`，负数为 `neg`，零为 `zero`。 -/
  signOf_pos : signOfInt 7 = Tri.pos
  signOf_neg : signOfInt (-7) = Tri.neg
  signOf_zero : signOfInt 0 = Tri.zero
  /-- 平衡三值与逻辑三值互转是双射。 -/
  toVT_fromVT : ∀ v, toVT (fromVT v) = v
  fromVT_toVT : ∀ t, fromVT (toVT t) = t

/-- `trit-ops::trit` 的 refinement 契约。 -/
structure TritRefines : Prop where
  core : TritCoreRefines
  order : TritOrderRefines

end TritSpec
end TritFormal