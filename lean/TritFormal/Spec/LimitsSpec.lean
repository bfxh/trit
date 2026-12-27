/-
trit-formal / Spec/LimitsSpec.lean

**规格隔离层**：这里只放 `trit-core::limits` 的纯契约，不放任何 `theorem`、
`lemma`、`axiom`、`partial` 或证明脚本。`LimitsRefines.lean` 负责证明
`checked_pow3`、`check_expr`、`check_vars` 与 `Limits::default` 的模型满足
下面结构声明的性质。

规格口径：
- `CoreLimits` 对应 Rust `Limits` 的四个字段；`defaultLimits` 钉住
  `Limits::default()` 的 256 / 100000 / 12 / 1000000。
- `checkedPow3Model` 用 `pow3 n ≤ MaxU64` 判定 `3^n` 是否落在 `u64` 域内；
  证明同时给出 `pow3 n ≤ MaxU64 ↔ n ≤ 40`。Rust 对 `n > u32::MAX` 走
  `u32::MAX` 指数并必然溢出，因此 `n > 40` 的溢出结论覆盖该分支。
- `checkExprModel` 镜像 `check_expr` 的显式栈：`stack` 头元素是下一次
  弹出的 `(Expr, offset)`，`offset` 从 0 起算，实际深度为 `offset + 1`；
  二元节点按 Rust `push(a); push(b)` 的顺序入栈，所以列表头依次是 `b`、
  `a`；`counted` 是已弹出的节点数，`failure` 一旦置位就保持（对应 Rust
  提前 `return Err`），`runSteps` 用 `nodes e` 步封顶，成功路径恰好消费
  完整棵树。
- `CheckExprRefines` 只约束可观察结果：通过当且仅当深度/节点数都在预算内，
  返回深度错误必须确实超深度，返回节点错误必须确实超节点数，预算不足时
  一定返回某个错误；不把遍历次序与先报哪个错当作语义。
- `checkVarsModel` 复用 `EvalEnumSpec.variablesOf` 的长度作为去重变量数，
  对应 Rust `expr.variables().len()`；`variablesOf` 与 Rust 首次出现顺序
  的对齐由 `EvalEnumSpec` / `EvalEnumRefines` 承接。
-/
import TritFormal.Spec.EvalEnumSpec

namespace TritFormal
namespace LimitsSpec

open IrCert IrSemantics EvalSpec EvalEntrySpec EvalEnumSpec

/-- `trit-core::Limits` 的四个字段。 -/
structure CoreLimits where
  /-- AST 最大深度（根为 1）。 -/
  maxDepth : Nat
  /-- AST 最大节点数。 -/
  maxNodes : Nat
  /-- 允许枚举的变量数上限。 -/
  maxVars : Nat
  /-- 一次枚举允许生成的最大行数。 -/
  maxRows : Nat
  deriving DecidableEq

/-- `Limits::default()` 的精确常量。 -/
def defaultLimits : CoreLimits :=
  { maxDepth := 256, maxNodes := 100000, maxVars := 12, maxRows := 1000000 }

/-- `trit-core::LimitError` 的六类错误。 -/
inductive LimitsError where
  /-- 深度超限。 -/
  | depth (limit : Nat)
  /-- 节点数超限。 -/
  | nodes (limit : Nat)
  /-- 变量数超出枚举预算。 -/
  | vars (limit : Nat)
  /-- 赋值空间 `3^n` 超出 `u64`。 -/
  | countOverflow (vars : Nat)
  /-- 枚举行数超出预算。 -/
  | rows (limit : Nat)
  /-- 分块基址非法。 -/
  | chunkBase (base : Nat)
  deriving DecidableEq

/-- `Limits::default()` 的契约。 -/
structure DefaultLimitsRefines (limits : CoreLimits) : Prop where
  values : limits = defaultLimits

/-- `checked_pow3` 的模型：`3^n` 能放进 `u64` 就返回它，否则报溢出。 -/
def checkedPow3Model (n : Nat) : Except LimitsError Nat :=
  if pow3 n ≤ MaxU64 then .ok (pow3 n) else .error (.countOverflow n)

/-- `checked_pow3` 的隔离契约。 -/
structure CheckedPow3Refines (n : Nat) (res : Except LimitsError Nat) : Prop where
  /-- 成功当且仅当 `3^n ≤ u64::MAX`。 -/
  ok_iff_fits : (∃ v, res = .ok v) ↔ pow3 n ≤ MaxU64
  /-- 成功值就是数学上的 `3^n`。 -/
  value_eq : ∀ v, res = .ok v → v = pow3 n
  /-- 溢出时返回带变量数的 `CountOverflow`。 -/
  overflow_eq : pow3 n > MaxU64 → res = .error (.countOverflow n)
  /-- `u64` 容量边界等价于 `n ≤ 40`。 -/
  fits_iff_le_40 : pow3 n ≤ MaxU64 ↔ n ≤ 40

/-- 预算内的表达式：深度与节点数都不超上限。 -/
def exprAllowed (limits : CoreLimits) (e : AExpr) : Prop :=
  depth e ≤ limits.maxDepth ∧ nodes e ≤ limits.maxNodes

/-- 检查器状态：待处理栈（头为栈顶）、已弹出节点数、已发生的错误。 -/
structure CheckState where
  stack : List (AExpr × Nat)
  counted : Nat
  failure : Option LimitsError

/-- 把节点 `e` 的子节点按 Rust `push` 顺序压到栈顶：
`Not` 压一个；二元节点先压 `a` 再压 `b`，因此列表头为 `b`、`a`。
参数 `d` 是当前节点的 0-based 深度偏移，子节点偏移为 `d + 1`。 -/
def pushChildren (e : AExpr) (d : Nat) (rest : List (AExpr × Nat)) :
    List (AExpr × Nat) :=
  match e with
  | .const _ => rest
  | .var _ => rest
  | .not a => (a, d + 1) :: rest
  | .bin _ a b => (b, d + 1) :: (a, d + 1) :: rest

/-- 单步检查：深度优先于节点数，对应 Rust `while` 循环体的一次迭代。 -/
def stepCheck (limits : CoreLimits) (s : CheckState) : CheckState :=
  match s.stack with
  | [] => s
  | (e, d) :: rest =>
      if d + 1 > limits.maxDepth then
        { s with failure := some (.depth limits.maxDepth) }
      else if s.counted + 1 > limits.maxNodes then
        { s with failure := some (.nodes limits.maxNodes) }
      else
        { stack := pushChildren e d rest
          counted := s.counted + 1
          failure := none }

/-- 执行至多 `fuel` 步；一旦出现错误立即冻结结果。 -/
def runSteps (limits : CoreLimits) : Nat → CheckState → CheckState
  | 0, s => s
  | n + 1, s =>
      match s.failure with
      | some _ => s
      | none => runSteps limits n (stepCheck limits s)

/-- 把终态折成 `Except` 结果。 -/
def finalize (s : CheckState) : Except LimitsError Unit :=
  match s.failure with
  | some err => .error err
  | none => .ok ()

/-- `check_expr` 的模型：从 `(e, 0)` 起跑 `nodes e` 步。 -/
def checkExprModel (limits : CoreLimits) (e : AExpr) : Except LimitsError Unit :=
  finalize (runSteps limits (nodes e)
    { stack := [(e, 0)], counted := 0, failure := none })

/-- `check_expr` 的隔离契约。 -/
structure CheckExprRefines (limits : CoreLimits) (e : AExpr)
    (res : Except LimitsError Unit) : Prop where
  /-- 通过当且仅当深度与节点数都在预算内。 -/
  ok_iff_allowed : res = .ok () ↔ exprAllowed limits e
  /-- 返回深度错误时，表达式树深度确实超过上限。 -/
  depth_error : ∀ l, res = .error (.depth l) → depth e > limits.maxDepth
  /-- 返回节点错误时，表达式节点数确实超过上限。 -/
  nodes_error : ∀ l, res = .error (.nodes l) → nodes e > limits.maxNodes
  /-- 预算不足时一定会返回某个错误。 -/
  error_exists : ¬ exprAllowed limits e → ∃ err, res = .error err

/-- `Expr::variables().len()` 的去重计数模型。 -/
def varCount (e : AExpr) : Nat := (variablesOf e).length

/-- `check_vars` 的模型。 -/
def checkVarsModel (limits : CoreLimits) (e : AExpr) : Except LimitsError Unit :=
  if varCount e > limits.maxVars then .error (.vars limits.maxVars) else .ok ()

/-- `check_vars` 的隔离契约。 -/
structure CheckVarsRefines (limits : CoreLimits) (e : AExpr)
    (res : Except LimitsError Unit) : Prop where
  /-- 通过当且仅当去重变量数不超过 `maxVars`。 -/
  ok_iff_budget : res = .ok () ↔ varCount e ≤ limits.maxVars
  /-- 超预算时返回精确的 `Vars` 负载。 -/
  error_eq : varCount e > limits.maxVars → res = .error (.vars limits.maxVars)
  /-- 返回 `Vars` 错误时变量数确实超预算。 -/
  vars_error : ∀ l, res = .error (.vars l) → varCount e > limits.maxVars

/-- 布尔化的 `check_expr` 结果，便于代码级锚点与三件套用 `decide` 对拍。 -/
def checkExprPass (limits : CoreLimits) (e : AExpr) : Bool :=
  match checkExprModel limits e with
  | .ok () => true
  | .error _ => false

/-- 布尔化的 `check_vars` 结果。 -/
def checkVarsPass (limits : CoreLimits) (e : AExpr) : Bool :=
  match checkVarsModel limits e with
  | .ok () => true
  | .error _ => false

/-- 布尔化的 `checked_pow3` 结果。 -/
def checkedPow3Pass (n : Nat) : Bool :=
  match checkedPow3Model n with
  | .ok _ => true
  | .error _ => false

end LimitsSpec
end TritFormal