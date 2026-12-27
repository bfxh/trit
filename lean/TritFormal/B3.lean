/-
trit-formal / B3.lean

Bochvar 弱三值逻辑（B3）：`Unknown` 是「毒值」，沾上即为 `Unknown`（吸收元）。
镜像 `crates/trit-core/src/algebra.rs` 的 `and` / `or` / `implies @ Bochvar`。
否定与 K3 / Ł3 共用 `Ternary.knot`（三种语义的 `¬` 一致）。
-/
import TritFormal.K3

namespace B3

/-- B3 合取：毒值吸收。镜像 `algebra.rs::and @ Bochvar`：

  ```text
  ∧    │ F  U  T        沾 U 即 U；已知值间退化为经典 ∧。
  ─────┼────────
  F    │ F  U  F
  U    │ U  U  U
  T    │ F  U  T
  ```
-/
def band : Ternary → Ternary → Ternary
  | .Unknown, _ => .Unknown
  | _, .Unknown => .Unknown
  | .True, .True => .True
  | _, _ => .False

/-- B3 析取：毒值吸收。镜像 `algebra.rs::or @ Bochvar`：

  ```text
  ∨    │ F  U  T
  ─────┼────────
  F    │ F  U  T
  U    │ U  U  U
  T    │ T  U  T
  ```
-/
def bor : Ternary → Ternary → Ternary
  | .Unknown, _ => .Unknown
  | _, .Unknown => .Unknown
  | .True, _ => .True
  | _, .True => .True
  | _, _ => .False

/-- B3 蕴含：毒值吸收；已知值间为经典蕴含。镜像 `algebra.rs::implies @ Bochvar`：

  ```text
  ⇒    │ F  U  T
  ─────┼────────
  F    │ T  U  T
  U    │ U  U  U
  T    │ F  U  T
  ```
-/
def bimp : Ternary → Ternary → Ternary
  | .Unknown, _ => .Unknown
  | _, .Unknown => .Unknown
  | .True, b => b
  | .False, _ => .True

/-! ## 毒值吸收（B3 的定义性特征） -/

/-- 毒值左吸收（合取）。 -/
theorem band_poison_left : ∀ b, band .Unknown b = .Unknown := by
  intro b; cases b <;> rfl

/-- 毒值右吸收（合取）。 -/
theorem band_poison_right : ∀ a, band a .Unknown = .Unknown := by
  intro a; cases a <;> rfl

/-- 毒值左吸收（析取）。 -/
theorem bor_poison_left : ∀ b, bor .Unknown b = .Unknown := by
  intro b; cases b <;> rfl

/-- 毒值右吸收（析取）。 -/
theorem bor_poison_right : ∀ a, bor a .Unknown = .Unknown := by
  intro a; cases a <;> rfl

/-- 毒值左吸收（蕴含）。 -/
theorem bimp_poison_left : ∀ b, bimp .Unknown b = .Unknown := by
  intro b; cases b <;> rfl

/-- 毒值右吸收（蕴含）。 -/
theorem bimp_poison_right : ∀ a, bimp a .Unknown = .Unknown := by
  intro a; cases a <;> rfl

/-- 毒值是合取的吸收元（两侧合一）。 -/
theorem band_poison : ∀ a, band a Ternary.Unknown = Ternary.Unknown := by
  intro a; cases a <;> rfl

/-! ## 已知值间退化为经典 -/

/-- B3 合取与 K3 合取在已知值上一致（毒值行是两者唯一的差别）。 -/
theorem band_classical : ∀ a b : Ternary,
    a ≠ Ternary.Unknown → b ≠ Ternary.Unknown → band a b = K3.kand a b := by
  intro a b ha hb
  cases a <;> cases b <;> simp [band, K3.kand] at *

/-- B3 析取与 K3 析取在已知值上一致。 -/
theorem bor_classical : ∀ a b : Ternary,
    a ≠ Ternary.Unknown → b ≠ Ternary.Unknown → bor a b = K3.kor a b := by
  intro a b ha hb
  cases a <;> cases b <;> simp [bor, K3.kor] at *

/-- B3 蕴含与 K3 蕴含在已知值上一致。 -/
theorem bimp_classical : ∀ a b : Ternary,
    a ≠ Ternary.Unknown → b ≠ Ternary.Unknown → bimp a b = K3.kimp a b := by
  intro a b ha hb
  cases a <;> cases b <;> simp [bimp, K3.kimp] at *

/-! ## 代数律与负结果 -/

/-- B3 的 De Morgan 仍成立（毒值在 `¬` 下不动）。 -/
theorem de_morgan_and : ∀ a b,
    Ternary.knot (band a b) = bor (Ternary.knot a) (Ternary.knot b) := by
  intro a b; cases a <;> cases b <;> rfl

/-- B3 的 De Morgan 仍成立（对偶形式）。 -/
theorem de_morgan_or : ∀ a b,
    Ternary.knot (bor a b) = band (Ternary.knot a) (Ternary.knot b) := by
  intro a b; cases a <;> cases b <;> rfl

/-- ** K3 与 B3 分歧：`T ∨ U`——K3 为 `T`（最大元吸收），B3 为 `U`（毒值吸收）。 -/
theorem disagree_or : bor .True .Unknown ≠ K3.kor .True .Unknown := by
  decide

/-- ** B3 排中律同样失效：`U ∨ ¬U = U`（毒值自染）。 -/
theorem lem_fails : ¬ ∀ a, bor a (Ternary.knot a) = Ternary.True :=
  fun h => absurd (h Ternary.Unknown) (by decide)

end B3

-- @proof-triple positive: de_morgan_and
-- @proof-triple negative: lem_fails
-- @proof-triple hardened: band_poison_left
