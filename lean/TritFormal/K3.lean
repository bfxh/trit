/-
trit-formal / K3.lean

Kleene 强三值逻辑（K3）——镜像 `crates/trit-core/src/algebra.rs` 的
`Algebra::Kleene` 与 `verus/src/table.rs` 的编码真值表（单一来源，逐行同表）。

证明形态：`cases <;> rfl` 逐格判定（3×3 表全部由核归约封闭），
负结果用 `Unknown` 反例封闭。覆盖 verus `k3.rs` 同款代数律：
双重否定、交换律、De Morgan、`≡` 自反（已知值）、编码单射。
-/
import TritFormal.Trit

namespace K3

/-- K3 合取 `∧`：格序 min（`F < U < T`）。镜像 `table.rs::AND` 与
`algebra.rs::and @ Kleene`：

  ```text
  ∧    │ F  U  T        F ∧ x = F，T ∧ x = x，其余 U。
  ─────┼────────
  F    │ F  F  F
  U    │ F  U  U
  T    │ F  U  T
  ```
-/
def kand : Ternary → Ternary → Ternary
  | .False, _ => .False
  | _, .False => .False
  | .True, .True => .True
  | _, _ => .Unknown

/-- K3 析取 `∨`：格序 max。镜像 `table.rs::OR` 与 `algebra.rs::or @ Kleene`：

  ```text
  ∨    │ F  U  T        T ∨ x = T，F ∨ x = x，其余 U。
  ─────┼────────
  F    │ F  U  T
  U    │ U  U  T
  T    │ T  T  T
  ```
-/
def kor : Ternary → Ternary → Ternary
  | .True, _ => .True
  | _, .True => .True
  | .False, .False => .False
  | _, _ => .Unknown

/-- K3 相等 `≡`：任一 U 即 U；两个已知值相同为 T、不同为 F。
镜像 `table.rs::EQ`。 -/
def keq : Ternary → Ternary → Ternary
  | .False, .False => .True
  | .False, .True => .False
  | .True, .False => .False
  | .True, .True => .True
  | _, _ => .Unknown

/-- K3 异或 `⊕`（经典奇偶，即 `trit-core` 的 `BitXor`）：任一 U 即 U。
镜像 `table.rs::XOR`；下证它等于 `¬(a ≡ b)`。 -/
def kxor : Ternary → Ternary → Ternary
  | .False, .False => .False
  | .False, .True => .True
  | .True, .False => .True
  | .True, .True => .False
  | _, _ => .Unknown

/-- K3 强加法：`0/1` 上为 `max(0, a + b - 1)`，`U` 传播。
镜像 `algebra.rs::strong_add @ Kleene`。注意与 Ł3 的差别：`U ⊕ U = U`（Ł3 为 `T`）。 -/
def kstrongAdd : Ternary → Ternary → Ternary
  | .Unknown, _ => .Unknown
  | _, .Unknown => .Unknown
  | .True, .True => .True
  | _, _ => .False

/-- K3 蕴含 `⇒`：材料蕴含 `¬a ∨ b`（`algebra.rs::implies @ Kleene`）。

  ```text
  ⇒    │ F  U  T        即 ¬a ∨ b：U ⇒ U = U（与 Ł3 的 T 相分歧）。
  ─────┼────────
  F    │ T  T  T
  U    │ U  U  T
  T    │ F  U  T
  ```
-/
def kimp : Ternary → Ternary → Ternary
  | .False, _ => .True
  | .Unknown, .True => .True
  | .Unknown, _ => .Unknown
  | .True, b => b

/-! ## 代数律（格序 min/max 的部分证明，全部逐格判定） -/

/-- 交换律。 -/
theorem kand_comm : ∀ a b, kand a b = kand b a := by
  intro a b; cases a <;> cases b <;> rfl

/-- 交换律。 -/
theorem kor_comm : ∀ a b, kor a b = kor b a := by
  intro a b; cases a <;> cases b <;> rfl

/-- 结合律。 -/
theorem kand_assoc : ∀ a b c, kand (kand a b) c = kand a (kand b c) := by
  intro a b c; cases a <;> cases b <;> cases c <;> rfl

/-- 结合律。 -/
theorem kor_assoc : ∀ a b c, kor (kor a b) c = kor a (kor b c) := by
  intro a b c; cases a <;> cases b <;> cases c <;> rfl

/-- 幂等律。 -/
theorem kand_idem : ∀ a, kand a a = a := by
  intro a; cases a <;> rfl

/-- 幂等律。 -/
theorem kor_idem : ∀ a, kor a a = a := by
  intro a; cases a <;> rfl

/-- De Morgan：`¬(a ∧ b) = ¬a ∨ ¬b`。 -/
theorem de_morgan_and : ∀ a b,
    Ternary.knot (kand a b) = kor (Ternary.knot a) (Ternary.knot b) := by
  intro a b; cases a <;> cases b <;> rfl

/-- De Morgan：`¬(a ∨ b) = ¬a ∧ ¬b`。 -/
theorem de_morgan_or : ∀ a b,
    Ternary.knot (kor a b) = kand (Ternary.knot a) (Ternary.knot b) := by
  intro a b; cases a <;> cases b <;> rfl

/-- 吸收律：`a ∨ (a ∧ b) = a`。 -/
theorem absorb_or : ∀ a b, kor a (kand a b) = a := by
  intro a b; cases a <;> cases b <;> rfl

/-- 吸收律：`a ∧ (a ∨ b) = a`。 -/
theorem absorb_and : ∀ a b, kand a (kor a b) = a := by
  intro a b; cases a <;> cases b <;> rfl

/-- 分配律：`a ∧ (b ∨ c) = (a ∧ b) ∨ (a ∧ c)`。 -/
theorem kand_distrib_or : ∀ a b c,
    kand a (kor b c) = kor (kand a b) (kand a c) := by
  intro a b c; cases a <;> cases b <;> cases c <;> rfl

/-- 分配律：`a ∨ (b ∧ c) = (a ∨ b) ∧ (a ∨ c)`。 -/
theorem kor_distrib_and : ∀ a b c,
    kor a (kand b c) = kand (kor a b) (kor a c) := by
  intro a b c; cases a <;> cases b <;> cases c <;> rfl

/-- 单位元：`T ∧ a = a`。 -/
theorem kand_top : ∀ a, kand Ternary.True a = a := by
  intro a; cases a <;> rfl

/-- 单位元：`F ∨ a = a`。 -/
theorem kor_bot : ∀ a, kor Ternary.False a = a := by
  intro a; cases a <;> rfl

/-- `⊕ = ¬(≡)`：奇偶异或等于 K3 相等的否定（`table.rs::XOR` 注释的机器核对）。 -/
theorem kxor_eq_not_keq : ∀ a b, kxor a b = Ternary.knot (keq a b) := by
  intro a b; cases a <;> cases b <;> rfl

/-- `≡` 在已知值上自反：`a ≡ a = T`（`U ≡ U = U ≠ T`，见下）。 -/
theorem keq_self_known : ∀ a : Ternary, a ≠ Ternary.Unknown → keq a a = Ternary.True := by
  intro a ha
  cases a <;> simp [keq] at *

/-! ## 负结果（`Unknown` 反例，`decide` 封闭） -/

/-- **负结果**：排中律在 K3 失效——`U ∨ ¬U = U ≠ T`（K3 的定义性特征）。 -/
theorem lem_fails : ¬ ∀ a, kor a (Ternary.knot a) = Ternary.True :=
  fun h => absurd (h Ternary.Unknown) (by decide)

/-- **负结果**：矛盾律在 K3 失效——`U ∧ ¬U = U ≠ F`。 -/
theorem lnc_fails : ¬ ∀ a, kand a (Ternary.knot a) = Ternary.False :=
  fun h => absurd (h Ternary.Unknown) (by decide)

/-- **负结果**：K3 材料蕴含不自反——`U ⇒ U = U ≠ T`（对比 Ł3 的 `L3.imp_refl`）。 -/
theorem imp_refl_fails : ¬ ∀ a, kimp a a = Ternary.True :=
  fun h => absurd (h Ternary.Unknown) (by decide)

/-- **负结果**：`U ⊕ U = U ≠ T`（K3 强加法不"进位"；对比 Ł3 的
`L3.strongAdd_unknown`）。 -/
theorem strongAdd_unknown_fails : ¬ ∀ a, kstrongAdd a a = Ternary.True :=
  fun h => absurd (h Ternary.Unknown) (by decide)

end K3

-- @proof-triple positive: kxor_eq_not_keq
-- @proof-triple negative: strongAdd_unknown_fails
-- @proof-triple hardened: kand_comm
