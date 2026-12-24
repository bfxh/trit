/-
trit-formal / Spec/EvalEntrySpec.lean

**规格隔离层**：这里只放 `trit-eval::eval` / `eval_within` 与
`Assignment::{set, get}` 的纯契约，不放任何 `theorem`、`lemma`、`axiom`、
`partial` 或证明脚本。`EvalEntryRefines.lean` 负责把标量入口模型收束到
这里的契约，并证明命名的赋值环境与既有下标模型 `EvalSpec.evalScalar`
在变量翻译成功时求值一致。

规格口径：
- `Env` 是 `Assignment` 的名字→三值有序环境；`lookup` 未命中返回
  `Unknown`，与 Rust `Assignment::get(..).unwrap_or(Unknown)` 同口径；
- `setEntry` 命中同名变量时原位覆盖，否则追加到尾部；
- `evalNamed` 对命名变量递归求值，叶子/算子与 `EvalSpec.evalScalar`
  完全一致；
- `EvalWithinRefines` 只约束资源预算通过时的值与拒绝时的错误分支，
  不把预算检查的遍历次序当作语义；
- `toIndexed` 把命名表达式翻译为下标表达式，翻译成功时 `evalNamed`
  与 `evalScalar` 在同一赋值列表上同值。
-/
import TritFormal.Spec.EvalSpec

namespace TritFormal
namespace EvalEntrySpec

open IrCert IrSemantics EvalSpec

/-- 变量名。 -/
abbrev VarName := String

/-- 命名的三值赋值环境；同名重复时第一次出现优先。 -/
abbrev Env := List (String × Ternary)

/-- 对应 Rust `Assignment::get` 的名字查找；未命中按 `Unknown` 处理。 -/
def lookup (env : Env) (name : String) : Ternary :=
  match env with
  | [] => .Unknown
  | (n, v) :: rest => if n = name then v else lookup rest name

/-- 对应 Rust `Assignment::set`：同名原位覆盖，否则追加。 -/
def setEntry (env : Env) (name : String) (value : Ternary) : Env :=
  match env with
  | [] => [(name, value)]
  | (n, v) :: rest =>
      if n = name then (n, value) :: rest
      else (n, v) :: setEntry rest name value

/-- 带变量名的表达式，与 Rust `trit_core::ast::Expr` 同形。 -/
inductive AExpr where
  /-- 常量 `0 = F`、`1 = U`、`2 = T`。 -/
  | const (v : Nat)
  /-- 命名变量。 -/
  | var (name : String)
  /-- 否定。 -/
  | not (a : AExpr)
  /-- 二元算子。 -/
  | bin (op : Op) (a b : AExpr)
  deriving DecidableEq

/-- 命名表达式求值：镜像 `trit-eval::eval` 的标量递归。 -/
def evalNamed (alg : Alg) (env : Env) : AExpr → Ternary
  | .const v => enc v
  | .var name => lookup env name
  | .not a => Ternary.knot (evalNamed alg env a)
  | .bin op a b =>
      evalOp alg op (evalNamed alg env a) (evalNamed alg env b)

/-- 资源预算：只保留 `eval_within` 关心的深度与节点数上限。 -/
structure Limits where
  maxDepth : Nat
  maxNodes : Nat

/-- 表达式树深度（根为 1）。 -/
def depth : AExpr → Nat
  | .const _ => 1
  | .var _ => 1
  | .not a => depth a + 1
  | .bin _ a b => max (depth a) (depth b) + 1

/-- 表达式树节点数。 -/
def nodes : AExpr → Nat
  | .const _ => 1
  | .var _ => 1
  | .not a => nodes a + 1
  | .bin _ a b => nodes a + nodes b + 1

/-- 预算内的表达式：深度与节点数都不超过上限。 -/
def Allowed (limits : Limits) (e : AExpr) : Prop :=
  depth e ≤ limits.maxDepth ∧ nodes e ≤ limits.maxNodes

/-- 预算拒绝原因。 -/
inductive LimitTag where
  | depth
  | nodes
  deriving DecidableEq

/-- `eval_within` 的模型：先检查预算，再按 `evalNamed` 求值。 -/
def evalWithinModel (alg : Alg) (env : Env) (limits : Limits)
    (e : AExpr) : Except LimitTag Ternary :=
  if depth e > limits.maxDepth then
    .error .depth
  else if nodes e > limits.maxNodes then
    .error .nodes
  else
    .ok (evalNamed alg env e)

/-- `eval` 的隔离契约：返回值就是命名标量求值模型。 -/
structure EvalRefines (alg : Alg) (env : Env) (e : AExpr) (res : Ternary) : Prop where
  result_eq : res = evalNamed alg env e

/-- `eval_within` 的隔离契约：成功当且仅当预算通过，成功值等于 `eval`。 -/
structure EvalWithinRefines (alg : Alg) (env : Env) (limits : Limits)
    (e : AExpr) (res : Except LimitTag Ternary) : Prop where
  ok_iff_allowed : (∃ v, res = .ok v) ↔ Allowed limits e
  value_eq : ∀ v, res = .ok v → v = evalNamed alg env e
  error_of_disallowed : ¬ Allowed limits e → ∃ tag, res = .error tag

/-- `Assignment::set` / `get` 的隔离契约：同键覆盖、异键 frame。 -/
structure SetEntryRefines (env : Env) (name : String) (value : Ternary) : Prop where
  get_same : lookup (setEntry env name value) name = value
  get_other : ∀ other, other ≠ name →
    lookup (setEntry env name value) other = lookup env other

/-- 在名字表中查找变量下标（第一次出现）。 -/
def indexOf? (names : List String) (name : String) : Option Nat :=
  match names with
  | [] => none
  | n :: rest =>
      if n = name then some 0
      else match indexOf? rest name with
        | some k => some (k + 1)
        | none => none

/-- 把命名表达式翻译成下标表达式；变量不在名字表中则翻译失败。 -/
def toIndexed (names : List String) : AExpr → Option Expr
  | .const v => some (.const v)
  | .var name => (indexOf? names name).map Expr.var
  | .not a =>
      match toIndexed names a with
      | some x => some (.not x)
      | none => none
  | .bin op a b =>
      match toIndexed names a, toIndexed names b with
      | some x, some y => some (.bin op x y)
      | _, _ => none

end EvalEntrySpec
end TritFormal