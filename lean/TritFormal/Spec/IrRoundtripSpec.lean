/-
trit-formal / Spec/IrRoundtripSpec.lean

**规格隔离层**：`trit-ir` 的 `Ir::to_expr` 与 `enumerate::eval_matrix` 纯契约。
`lowerAux` 从节点表按路径展开（共享子节点会按路径重复展开，镜像 Rust
`Ir::lower`）；`toExprModel` 以 `MAX_LOWER_DEPTH + 1` 层燃料启动，越界或
坏节点返回 `none`。`evalMatrixModel` 按 `trit-ir::enumerate::eval_matrix`
的变量/赋值顺序重放标量求值。
-/
import TritFormal.Spec.EvalEnumSpec

namespace TritFormal
namespace IrRoundtripSpec

open IrCert IrSemantics EvalEnumSpec

/-- Rust `MAX_LOWER_DEPTH`；模型允许 0..=4096 共 4097 层。 -/
def maxLowerDepth : Nat := 4096

/-- 从节点表按下标展开，`fuel` 为剩余递归层数。 -/
def lowerAux (nodes : List Node) : Nat → Nat → Option Expr
  | 0, _ => none
  | fuel + 1, id =>
      match nth? nodes id with
      | none => none
      | some (.const v) => some (.const v)
      | some (.var i) => some (.var i)
      | some (.not a) =>
          match lowerAux nodes fuel a with
          | some x => some (.not x)
          | none => none
      | some (.bin op a b) =>
          match lowerAux nodes fuel a, lowerAux nodes fuel b with
          | some x, some y => some (.bin op x y)
          | _, _ => none

/-- 树的节点深度（根为 1）；`Ir::from_expr` 的默认深度上限为 256。 -/
def treeDepth : Expr → Nat
  | .const _ => 1
  | .var _ => 1
  | .not a => treeDepth a + 1
  | .bin _ a b => max (treeDepth a) (treeDepth b) + 1

/-- `Ir::to_expr` 的模型。 -/
def toExprModel (nodes : List Node) (root : Nat) : Option Expr :=
  lowerAux nodes (maxLowerDepth + 1) root

/-- `enumerate::assignment_at` 的三进制数字顺序：`0=F, 1=U, 2=T`。 -/
def decodeEnumAssign : Nat → Nat → List Ternary
  | 0, _ => []
  | n + 1, index =>
      let digit := index % 3
      let value :=
        match digit with
        | 0 => Ternary.False
        | 1 => Ternary.Unknown
        | _ => Ternary.True
      value :: decodeEnumAssign n (index / 3)

/-- `enumerate::eval_matrix` 的模型：`n` 个变量按编号 `0..3^n-1` 全部求值。 -/
def evalMatrixModel (alg : Alg) (n : Nat) (e : Expr) : List Ternary :=
  (List.range (pow3 n)).map
    (fun index => evalExpr alg (decodeEnumAssign n index) e)

/-- `Ir::to_expr` 对编译结果退回原表达式的契约。 -/
structure RoundtripRefines (e : Expr) : Prop where
  /-- 树深度落在下降预算内时，编译成节点表后再展开得到原树形表达式。 -/
  toExpr_eq : treeDepth e ≤ maxLowerDepth + 1 →
    toExprModel (compile e).1 (compile e).2 = some e

/-- `enumerate::eval_matrix` 的隔离契约：值表与长度都与模型一致。 -/
structure MatrixRefines (alg : Alg) (n : Nat) (e : Expr) (values : List Ternary) : Prop where
  /-- 值表逐行等于模型。 -/
  values_eq : values = evalMatrixModel alg n e
  /-- 值表长度恰为 `3^n`。 -/
  length_eq : values.length = pow3 n

end IrRoundtripSpec
end TritFormal
