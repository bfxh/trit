/-
trit-formal / Spec/IrPassSpec.lean

**规格隔离层**：这里只放 `trit-ir` 关键 pass（常量折叠、CSE 编译）的纯契约，
不放任何 `theorem`、`lemma`、`axiom`、`partial` 或证明脚本。
`IrPassRefines.lean` 负责把 `IrFold` / `IrCse` 的语义定理收束成这里的契约。

规格口径：
- `SemEq` 是两种表达式在给定代数、所有赋值下同值；
- `FoldRefines` 要求常量折叠保语义且表达式节点数不增；
- `CseRefines` 要求 CSE 编译出的节点表根读数等于原表达式，且表长不超过
  原树节点数（只复用、不膨胀）。
-/
import TritFormal.IrSemantics

namespace TritFormal
namespace IrPassSpec

open IrCert IrSemantics

/-- 两个表达式在给定代数下对所有赋值同值。 -/
def SemEq (alg : Alg) (a b : Expr) : Prop :=
  ∀ assign : List Ternary, evalExpr alg assign a = evalExpr alg assign b

/-- 常量折叠 pass 的隔离契约：语义不变、节点数不增。 -/
structure FoldRefines (alg : Alg) (input output : Expr) : Prop where
  /-- 折叠前后对所有赋值同值。 -/
  sem_eq : SemEq alg input output
  /-- 折叠不会把表达式树变大。 -/
  size_le : exprSize output ≤ exprSize input

/-- CSE 编译 pass 的隔离契约：根读数不变、节点表不长于原树。 -/
structure CseRefines (alg : Alg) (input : Expr) (out : List Node × Nat) : Prop where
  /-- 编译表根节点对所有赋值的读数等于原表达式。 -/
  root_eq : ∀ assign : List Ternary,
    (run alg assign out.1 []).getD out.2 .Unknown = evalExpr alg assign input
  /-- CSE 只会复用节点，发射数不超过原树节点数。 -/
  length_le : out.1.length ≤ exprSize input

end IrPassSpec
end TritFormal