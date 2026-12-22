/-
trit-formal / Spec/SimplifySpec.lean

**规格隔离层**：这里只放 `trit-eval` 化简器（`simplify_with`）的纯契约，
不放任何 `theorem`、`lemma`、`axiom`、`partial` 或证明脚本。
`SimplifyRefines.lean` 负责把化简器模型收束到这里的契约。

规格口径：
- `SimplifyOptions` 对应 Rust `SimplifyOptions`（常量检测开关、变量预算、Kleene 展开蕴含）；
- `SemEq` 是两种表达式在给定代数、所有赋值下同值；
- `SimplifyRefines` 要求化简前后对所有赋值同值，并且在不展开蕴含时表达式树不增大。
-/
import TritFormal.IrSemantics

namespace TritFormal
namespace SimplifySpec

open IrCert IrSemantics

/-- 化简选项：与 Rust `trit_eval::SimplifyOptions` 逐字段对应。 -/
structure SimplifyOptions where
  /-- 是否做语义常量检测。 -/
  fold_constants : Bool := true
  /-- 语义常量检测允许的最大变量数。 -/
  max_vars_for_constant_fold : Nat := 8
  /-- 是否把 `a ⇒ b` 展开为 `¬a ∨ b`（仅 Kleene 语义合法）。 -/
  expand_implies : Bool := false

/-- 默认选项：常量检测开启、变量预算 8、不展开蕴含。 -/
def defaultOptions : SimplifyOptions := {}

/-- 两个表达式在给定代数下对所有赋值同值。 -/
def SemEq (alg : Alg) (a b : Expr) : Prop :=
  ∀ assign : List Ternary, evalExpr alg assign a = evalExpr alg assign b

/-- 化简器的隔离契约：语义不变；不展开蕴含时表达式树不增大。 -/
structure SimplifyRefines (alg : Alg) (opts : SimplifyOptions) (input output : Expr) : Prop where
  /-- 化简前后对所有赋值同值。 -/
  sem_eq : SemEq alg input output
  /-- 不启用蕴含展开时，化简不会把表达式树变大。 -/
  size_le : opts.expand_implies = false → exprSize output ≤ exprSize input

end SimplifySpec
end TritFormal