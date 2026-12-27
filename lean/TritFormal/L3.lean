/-
trit-formal / L3.lean

Łukasiewicz 三值逻辑（Ł3）的强运算与 MV 蕴含——镜像 `crates/trit-core/src/algebra.rs`
的 `strong_add` / `strong_and` / `implies @ Lukasiewicz`（把 `as_f64` 的
`0 / 0.5 / 1` 换成 `F / U / T` 三值逐格表，语义相同）。

与 K3 共用格序 `∧`/`∨`（`algebra.rs`：K3 与 Ł3 的 and/or 同一实现）
与否定 `Ternary.knot`；本文件只定义 Ł3 **特有**的三个运算，
并给出两套代数在同一类型上的**分歧定理**。
-/
import TritFormal.K3

namespace L3

/-- Ł3 强加法 `⊕ = min(1, a + b)`（`algebra.rs::strong_add @ Lukasiewicz`）：

  ```text
  ⊕    │ F  U  T        U ⊕ U = T（0.5 + 0.5 = 1）是 Ł3 的定义性特征。
  ─────┼────────
  F    │ F  U  T
  U    │ U  T  T
  T    │ T  T  T
  ```
-/
def strongAdd : Ternary → Ternary → Ternary
  | .False, .False => .False
  | .False, .Unknown => .Unknown
  | .False, .True => .True
  | .Unknown, .False => .Unknown
  | .Unknown, .Unknown => .True
  | .Unknown, .True => .True
  | .True, _ => .True

/-- Ł3 强合取 `⊗ = max(0, a + b - 1)`（`algebra.rs::strong_and @ Lukasiewicz`）：

  ```text
  ⊗    │ F  U  T        U ⊗ U = F（0.5 + 0.5 - 1 = 0）。
  ─────┼────────
  F    │ F  F  F
  U    │ F  F  U
  T    │ F  U  T
  ```
-/
def strongAnd : Ternary → Ternary → Ternary
  | .False, _ => .False
  | _, .False => .False
  | .Unknown, .Unknown => .False
  | .Unknown, .True => .Unknown
  | .True, .Unknown => .Unknown
  | .True, .True => .True

/-- Ł3（MV）蕴含 `⇒ = min(1, 1 - a + b)`（`algebra.rs::implies @ Lukasiewicz`）：

  ```text
  ⇒    │ F  U  T        U ⇒ U = T——与 K3 材料蕴含的 U ⇒ U = U 相分歧。
  ─────┼────────
  F    │ T  T  T
  U    │ U  T  T
  T    │ F  U  T
  ```
-/
def imp : Ternary → Ternary → Ternary
  | .False, _ => .True
  | .Unknown, .False => .Unknown
  | .Unknown, _ => .True
  | .True, b => b

/-! ## Ł3 特有代数律 -/

/-- ** Ł3 蕴含自反：`a ⇒ a = T` 对全部三值成立**——K3 失效
（`K3.imp_refl_fails`），这是 Ł3 与 K3 的经典分界。 -/
theorem imp_refl : ∀ a, imp a a = Ternary.True := by
  intro a; cases a <;> rfl

/-- 蕴含左假即真：`F ⇒ b = T`。 -/
theorem imp_false_left : ∀ b, imp Ternary.False b = Ternary.True := by
  intro b; cases b <;> rfl

/-- 蕴含右真即真：`a ⇒ T = T`。 -/
theorem imp_true_right : ∀ a, imp a Ternary.True = Ternary.True := by
  intro a; cases a <;> rfl

/-- 已知前件的肯定前件式（modus ponens）：`T ∧ (T ⇒ b) = b`。 -/
theorem mp_known : ∀ b, K3.kand Ternary.True (imp Ternary.True b) = b := by
  intro b; cases b <;> rfl

/-- Ł3 强加法的特征格：`U ⊕ U = T`（0.5 + 0.5 = 1）。 -/
theorem strongAdd_unknown : strongAdd .Unknown .Unknown = .True := rfl

/-- Ł3 强合取的特征格：`U ⊗ U = F`。 -/
theorem strongAnd_unknown : strongAnd .Unknown .Unknown = .False := rfl

/-- 强加法交换律。 -/
theorem strongAdd_comm : ∀ a b, strongAdd a b = strongAdd b a := by
  intro a b; cases a <;> cases b <;> rfl

/-- 强合取交换律。 -/
theorem strongAnd_comm : ∀ a b, strongAnd a b = strongAnd b a := by
  intro a b; cases a <;> cases b <;> rfl

/-- ** Ł3 强运算的 De Morgan 对偶：`¬(a ⊕ b) = ¬a ⊗ ¬b`。 -/
theorem strong_de_morgan : ∀ a b,
    Ternary.knot (strongAdd a b) = strongAnd (Ternary.knot a) (Ternary.knot b) := by
  intro a b; cases a <;> cases b <;> rfl

/-! ## 与 K3 的分歧定理（同一 `Ternary` 类型，两套代数） -/

/-- ** K3 与 Ł3 在 `U ⇒ U` 上分歧：Ł3 为 `T`，K3 材料蕴含为 `U`。 -/
theorem disagree_imp : imp .Unknown .Unknown ≠ K3.kimp .Unknown .Unknown := by
  decide

/-- ** K3 与 Ł3 在 `U ⊕ U` 上分歧：Ł3 为 `T`，K3 强加法传播为 `U`。 -/
theorem disagree_strongAdd : strongAdd .Unknown .Unknown ≠ K3.kstrongAdd .Unknown .Unknown := by
  decide

end L3

-- @proof-triple positive: strongAdd_comm
-- @proof-triple negative: disagree_strongAdd
-- @proof-triple hardened: imp_refl
