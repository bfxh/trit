/-
trit-formal / IrEvalRefines.lean

**`trit-ir` 求值路径的隔离 refinement 契约**：把已有 `IrSemantics`
（树形 `Expr` 编译成线性节点表、按表求值）收束到 `Spec/IrEvalSpec.lean`
的 `IrCompileRefines` / `IrEvalRefines`，覆盖 Rust 侧
`crates/trit-ir/src/lib.rs` 的 `Ir::from_expr`（节点表构建）与
`Ir::eval`（按绝对下标线性扫描并读根）。

这是 IR 求值的模型层 refinement；Rust 侧 `Ir::from_expr` / `Ir::eval`
的代码级锚点仍由 `trit-sat` / `trit-bdd` / `3^n` 枚举与证书复核承担。
-/
import TritFormal.Spec.IrEvalSpec
import TritFormal.IrSemantics
import Init.Omega

namespace TritFormal
namespace IrEvalRefines

open IrCert
open IrSemantics
open IrEvalSpec

/-- `Ir::from_expr` refinement：根下标在界内、节点数等于表达式树大小。 -/
theorem irCompile_refines (e : Expr) : IrCompileRefines e where
  root_lt := by
    simpa [compile] using (compileFrom_bounds e 0).2
  size_eq := compile_length e

/-- **IR 求值 refinement**：编译后根值等于原表达式求值，且编译结构良构。 -/
theorem irEval_refines (alg : Alg) (assign : List Ternary) (e : Expr) :
    IrEvalRefines alg assign e where
  compile := irCompile_refines e
  eval_eq := compile_correct alg e assign

/-- 正向锚点：编译后求值与原表达式求值一致。 -/
theorem irEval_positive (alg : Alg) (assign : List Ternary) (e : Expr) :
    evalCompiled alg assign e = evalExpr alg assign e :=
  compile_correct alg e assign

/-- 反例锚点：求值语义不是恒为 `Unknown`，`const 2` 在空赋值下给出 `True`。 -/
theorem irEval_negative : ∃ (alg : Alg) (assign : List Ternary) (e : Expr),
    evalExpr alg assign e ≠ Ternary.Unknown :=
  ⟨.k3, [], .const 2, by decide⟩

end IrEvalRefines
end TritFormal

-- @proof-triple positive: irEval_positive
-- @proof-triple negative: irEval_negative
-- @proof-triple hardened: irEval_refines