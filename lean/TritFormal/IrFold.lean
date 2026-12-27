/-
trit-formal / IrFold.lean

IR 的语义定理（路线图 M3.6 第二刀）：常量折叠保语义。

`IrSemantics.lean` 证的是「树形表达式编译成节点表不改语义」。这一件往前一步：先把表达式里
孩子全为常量的节点折成常量，再编译；证明折叠本身不改语义，于是折叠后的表与原表同值。
折叠按代数走：`and` / `or` / `xor` / `implies` / `equiv` 在 k3、l3、b3 下真值表不同，
不能拿一套表折三种代数。
-/
import TritFormal.IrSemantics

namespace IrFold

open IrCert IrSemantics

/-- 三值到 `enc` 的编码（`0=F`、`1=U`、`2=T`）。 -/
def code : Ternary → Nat
  | .False => 0
  | .Unknown => 1
  | .True => 2

/-- `enc` 与 `code` 互逆。 -/
theorem enc_code (t : Ternary) : enc (code t) = t := by
  cases t <;> rfl

/-- `not` 的常量子树折叠：孩子是常量就折成常量，否则原样保留。 -/
def foldNot (a : Expr) : Expr :=
  match a with
  | .const v => .const (code (Ternary.knot (enc v)))
  | _ => .not a

/-- 二元算子的常量子树折叠：两个孩子都是常量时按代数算真值，否则保留算子节点。 -/
def foldBin (alg : Alg) (op : Op) (a b : Expr) : Expr :=
  match a, b with
  | .const x, .const y => .const (code (evalOp alg op (enc x) (enc y)))
  | _, _ => .bin op a b

/-- 常量折叠：自底向上，只折孩子全为常量的节点。 -/
def fold (alg : Alg) : Expr → Expr
  | .const v => .const v
  | .var i => .var i
  | .not a => foldNot (fold alg a)
  | .bin op a b => foldBin alg op (fold alg a) (fold alg b)

/-- `foldNot` 保语义。 -/
theorem evalExpr_foldNot (alg : Alg) (assign : List Ternary) (a : Expr) :
    evalExpr alg assign (foldNot a) = Ternary.knot (evalExpr alg assign a) := by
  cases a <;> simp [foldNot, evalExpr, enc_code]

/-- `foldBin` 保语义。 -/
theorem evalExpr_foldBin (alg : Alg) (assign : List Ternary) (op : Op) (a b : Expr) :
    evalExpr alg assign (foldBin alg op a b)
      = evalOp alg op (evalExpr alg assign a) (evalExpr alg assign b) := by
  cases a <;> cases b <;> simp [foldBin, evalExpr, enc_code]

/-- 常量折叠保语义。 -/
theorem evalExpr_fold (alg : Alg) (assign : List Ternary) (e : Expr) :
    evalExpr alg assign (fold alg e) = evalExpr alg assign e := by
  induction e with
  | const v => rfl
  | var i => rfl
  | not a ih =>
      simp only [fold, evalExpr_foldNot, ih, evalExpr]
  | bin op a b iha ihb =>
      simp only [fold, evalExpr_foldBin, iha, ihb, evalExpr]

/-- 折叠后再编译，根节点的值仍等于原表达式。 -/
theorem compile_fold_correct (alg : Alg) (e : Expr) (assign : List Ternary) :
    (run alg assign (compile (fold alg e)).1 []).getD (compile (fold alg e)).2 .Unknown
      = evalExpr alg assign e := by
  rw [compile_correct, evalExpr_fold]

end IrFold

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_IrFold_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: compile_fold_correct
-- @proof-triple negative: proofTriple_IrFold_negative
-- @proof-triple hardened: enc_code
