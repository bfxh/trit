/-
trit-formal / Spec/IrEvalSpec.lean

**规格隔离层**：这里只放 `trit-ir` 的 `Ir::from_expr` / `Ir::eval`
（树形表达式编译成有序节点表并按表求值）的纯契约，不放任何
`theorem`、`lemma`、`axiom`、`partial` 或证明脚本。
`IrEvalRefines.lean` 负责把 `IrSemantics` 的语义定理收束到这里的契约。

规格口径：
- `evalCompiled` 是 `compile` 后按节点表线性求值并读出根节点的模型；
- `IrCompileRefines` 要求根下标落在表内，且逐节点展开的节点数等于树大小；
- `IrEvalRefines` 在上述结构契约之外要求编译后根值等于原表达式求值。
-/
import TritFormal.IrSemantics

namespace TritFormal
namespace IrEvalSpec

open IrCert IrSemantics

/-- 树形表达式按线性节点表求值的结果（镜像 `Ir::from_expr` + `Ir::eval`）。 -/
def evalCompiled (alg : Alg) (assign : List Ternary) (e : Expr) : Ternary :=
  (run alg assign (compile e).1 []).getD (compile e).2 .Unknown

/-- `Ir::from_expr` 的结构契约：根下标落在节点表内，节点数等于表达式树大小。 -/
structure IrCompileRefines (e : Expr) : Prop where
  /-- 根下标一定在编译出的节点表内。 -/
  root_lt : (compile e).2 < (compile e).1.length
  /-- 逐节点展开的节点数正好等于表达式树大小。 -/
  size_eq : (compile e).1.length = exprSize e

/-- `Ir::from_expr` + `Ir::eval` 的端到端 refinement 契约。 -/
structure IrEvalRefines (alg : Alg) (assign : List Ternary) (e : Expr) : Prop where
  /-- 编译结果的根下标与节点数满足结构契约。 -/
  compile : IrCompileRefines e
  /-- 编译后根节点的读数等于表达式求值。 -/
  eval_eq : evalCompiled alg assign e = evalExpr alg assign e

end IrEvalSpec
end TritFormal