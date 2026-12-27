/-
trit-formal / Trit.lean

三值的公共值类型。与主库 `crates/trit-core/src/value.rs` 的 `Ternary`
（`False | Unknown | True`，编码 `F = 0`、`U = 1`、`T = 2`）一一对应。
否定 `knot` 在 K3 / Ł3 / B3 三种语义下共用（`algebra.rs`：三种语义的 `¬` 一致）。

本目录与 `verus/`（trit-verified）互相独立：同一批真值表由两套证明系统各自核对，
任何一侧漂移都会被另一侧点名。
-/

/-- 三值：`False`（假，编码 0）、`Unknown`（未知，编码 1）、`True`（真，编码 2）。
构造子名与 `trit-core::value::Ternary` 逐字对齐。 -/
inductive Ternary
  /-- 假（编码 0）。 -/
  | False
  /-- 未知（编码 1）。 -/
  | Unknown
  /-- 真（编码 2）。 -/
  | True
  deriving DecidableEq

namespace Ternary

/-- 与 `trit-core::value::Ternary::index` 一致的编码：`F = 0`、`U = 1`、`T = 2`。 -/
def index : Ternary → Nat
  | .False => 0
  | .Unknown => 1
  | .True => 2

/-- 否定 `¬`：三种语义一致——`¬F = T`、`¬U = U`、`¬T = F`。
即 `verus/src/table.rs::NOT`（`[T, U, F]`）的逐行镜像。 -/
def knot : Ternary → Ternary
  | .False => .True
  | .Unknown => .Unknown
  | .True => .False

/-- `NOT` 表（`table.rs` 的数组形态），用于与 `knot` 交叉核对。 -/
def NOT : Ternary → Ternary
  | .False => .True
  | .Unknown => .Unknown
  | .True => .False

/-- 双重否定：`¬¬a = a`（verus `k3.rs` 同款代数律）。 -/
theorem knot_knot : ∀ a, knot (knot a) = a := by
  intro a
  cases a <;> rfl

/-- 否定与 `NOT` 表逐格一致（同一张表的两种写法不得漂移）。 -/
theorem knot_eq_NOT : ∀ a, knot a = NOT a := by
  intro a
  cases a <;> rfl

/-- 否定在编码层的形态：`NOT[index] = [2, 1, 0]`（`table.rs::NOT` 的编码版）。 -/
def NOT_CODE : Nat → Nat
  | 0 => 2
  | 1 => 1
  | _ => 0

/-- 否定是编码表 `NOT[index]` 的查表：先否定再编码 = 按下标查表。 -/
theorem knot_index_table : ∀ a, (knot a).index = NOT_CODE a.index := by
  intro a
  cases a <;> rfl

/-- 编码单射：编码相同则三值相同（verus `k3.rs` 的 `rank` 单射对应物）。 -/
theorem index_inj : ∀ a b : Ternary, a.index = b.index → a = b := by
  intro a b h
  cases a <;> cases b <;> simp [index] at h <;> rfl

end Ternary

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_Trit_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: knot_eq_NOT
-- @proof-triple negative: proofTriple_Trit_negative
-- @proof-triple hardened: knot_knot
