/-
trit-formal / IrPassRefines.lean

**`trit-ir` 关键 pass 的隔离 refinement 契约**：把已有 `IrFold`
（常量折叠保语义）与 `IrCse`（公共子表达式消除保语义 + 长度不增）收束到
`Spec/IrPassSpec.lean` 的 `FoldRefines` / `CseRefines`，并补常量折叠的
节点数不增定理。

覆盖：
- `FoldRefines`：`fold alg` 对任意代数、任意表达式、任意赋值同值，且树大小不增；
- `CseRefines`：`compileCse` 的根读数等于原表达式，且节点表长度 ≤ 原树大小。

这是 IR pass 的模型层 refinement；Rust 侧 `trit-ir::passes` 的逐节点实现
另有 `crates/trit-ir/kani/proofs.rs` 的 `eval_op_matches_lean_model`（`ConstantFold`
算子分派）与 `crates/trit-ir/tests/ir_code_anchor.rs` 的 559 条有界语法穷举差分
（`ConstantFold` / `Cse` / `Simplify` 语义不变、节点数不增、结构良构）作为
代码级锚点，`trit-sat` / `trit-bdd` / `3^n` 枚举和证书复核继续覆盖更宽输入。
-/
import TritFormal.Spec.IrPassSpec
import TritFormal.IrCse
import Init.Omega

namespace TritFormal
namespace IrPassRefines

open IrCert
open IrSemantics
open IrFold
open IrCse
open IrPassSpec

/-- `foldNot` 不增加节点数。 -/
theorem exprSize_foldNot_le (a : Expr) :
    exprSize (foldNot a) ≤ exprSize a + 1 := by
  cases a <;> simp [foldNot, exprSize]

/-- `foldBin` 不增加节点数。 -/
theorem exprSize_foldBin_le (alg : Alg) (op : Op) (a b : Expr) :
    exprSize (foldBin alg op a b) ≤ exprSize a + exprSize b + 1 := by
  cases a <;> cases b <;> simp [foldBin, exprSize]

/-- 自底向上常量折叠不增加表达式树大小。 -/
theorem fold_size_le (alg : Alg) (e : Expr) :
    exprSize (fold alg e) ≤ exprSize e := by
  induction e with
  | const v => simp [fold, exprSize]
  | var i => simp [fold, exprSize]
  | not a ih =>
      simp only [fold, exprSize]
      have h := exprSize_foldNot_le (fold alg a)
      omega
  | bin op a b iha ihb =>
      simp only [fold, exprSize]
      have h := exprSize_foldBin_le alg op (fold alg a) (fold alg b)
      omega

/-- **常量折叠 refinement**：语义不变、树大小不增。 -/
theorem fold_refines (alg : Alg) (e : Expr) :
    FoldRefines alg e (fold alg e) where
  sem_eq := fun assign => (evalExpr_fold alg assign e).symm
  size_le := fold_size_le alg e

/-- **CSE refinement**：根读数等于原表达式、节点表长度不增。 -/
theorem cse_refines (alg : Alg) (e : Expr) :
    CseRefines alg e (compileCse e) where
  root_eq := fun assign => compileCse_correct alg e assign
  length_le := by
    rw [← compile_length e]
    exact compileCse_length_le e

/-- 反例锚点：K3 与 B3 在 `Unknown ∧ False` 上不同，代数分派必须进 pass。 -/
theorem evalOp_k3_ne_b3_and :
    evalOp .k3 .and .Unknown .False ≠ evalOp .b3 .and .Unknown .False := by
  decide

end IrPassRefines
end TritFormal

-- @proof-triple positive: fold_refines
-- @proof-triple negative: evalOp_k3_ne_b3_and
-- @proof-triple hardened: cse_refines