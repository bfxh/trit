/-
trit-formal / Spec/EnumerateSpec.lean

**规格隔离层**：这里只放 `trit-ir::enumerate` 的全枚举复核纯契约
（`truth_table` / `equivalent`），不放任何 `theorem`、`lemma`、`axiom`、
`partial` 或证明脚本。`EnumerateRefines.lean` 负责证明这些模型满足下列
结构，并把枚举结果接到既有 `IrEvalRefines` / `EvalEntryRefines`。

规格口径：
- 数字约定与 `crates/trit-ir/src/enumerate.rs::assignment_at` 一致：
  `0 = False`、`1 = Unknown`、`2 = True`；第 `i` 个变量占 `3^i`。
  注意这与 `trit-eval::decode_assignment` 的 `0/1/2 = F/T/U` 不同。
- `irTruthTableModel` 在 `vars` 的全部 `3^n` 行上求 `evalNamed`；
  `irEquivalentModel` 返回第一条反例（包含赋值与两侧值）。
- 预算 `MAX_ENUM_VARS = 8`：变量数超过 8 必须拒绝，不退回抽样。
- `Ir` 的节点表求值通过既有 `IrEvalSpec` / `IrEvalRefines` 与命名表达式
  对齐；本规格只建模枚举顺序、预算与反例选择，不重证 `Ir::eval`。
-/
import TritFormal.Spec.EvalEnumSpec

namespace TritFormal
namespace EnumerateSpec

open IrCert IrSemantics EvalSpec EvalEntrySpec EvalEnumSpec

/-- 与 `trit-ir::enumerate::MAX_ENUM_VARS` 一致的上限。 -/
def maxEnumVars : Nat := 8

/-- 枚举数字约定：假 0、未知 1、真 2。 -/
def irDigit : Ternary → Nat
  | .False => 0
  | .Unknown => 1
  | .True => 2

/-- 枚举数字回三值：0 假、1 未知、其余真。 -/
def irDecodeDigit : Nat → Ternary
  | 0 => .False
  | 1 => .Unknown
  | _ => .True

/-- 按 `assignment_at` 的数字约定解码变量表。 -/
def decodeEnvIRAux (vars : List String) (t : Nat) (env : Env) : Env :=
  match vars with
  | [] => env
  | name :: rest =>
      decodeEnvIRAux rest (t / 3) (setEntry env name (irDecodeDigit (t % 3)))

/-- `enumerate.rs::assignment_at` 的环境模型。 -/
def decodeEnvIR (vars : List String) (index : Nat) : Env :=
  decodeEnvIRAux vars index []

/-- 按枚举顺序求全部 `3^n` 行的值。 -/
def irTruthTableValues (alg : Alg) (e : AExpr) (vars : List String) : List Ternary :=
  (List.range (pow3 vars.length)).map
    (fun i => evalNamed alg (decodeEnvIR vars i) e)

/-- 枚举预算错误。 -/
inductive EnumError where
  /-- 变量数超过 `maxEnumVars`。 -/
  | tooManyVars (vars limit : Nat)
  deriving DecidableEq

/-- `enumerate::truth_table` 的模型。 -/
def irTruthTableModel (alg : Alg) (e : AExpr) (vars : List String) :
    Except EnumError (List Ternary) :=
  if vars.length > maxEnumVars then
    .error (.tooManyVars vars.length maxEnumVars)
  else
    .ok (irTruthTableValues alg e vars)

/-- `enumerate::truth_table` 的隔离契约。 -/
structure IrTruthTableRefines (alg : Alg) (e : AExpr) (vars : List String)
    (res : Except EnumError (List Ternary)) : Prop where
  /-- 成功当且仅当变量数在枚举预算内。 -/
  ok_iff_budget : (∃ values, res = .ok values) ↔ vars.length ≤ maxEnumVars
  /-- 超预算时返回精确的 `TooManyVars` 负载。 -/
  error_of_too_many : maxEnumVars < vars.length →
    res = .error (.tooManyVars vars.length maxEnumVars)
  /-- 成功时行数正好是 `3^n`。 -/
  length_eq : ∀ values, res = .ok values → values.length = pow3 vars.length
  /-- 成功时第 `i` 行等于枚举赋值下的命名求值。 -/
  value_at : ∀ values, res = .ok values → ∀ i, i < pow3 vars.length →
    values[i]? = some (evalNamed alg (decodeEnvIR vars i) e)

/-- 枚举反例模型：赋值 + 两侧结果（与 Rust `Counterexample` 同形）。 -/
structure CounterexampleModel where
  assignment : Env
  before : Ternary
  after : Ternary

/-- 从 `start` 开始扫描 `count` 行，返回第一条两侧值不同的行号。 -/
def irFirstMismatchFrom (alg : Alg) (before after : AExpr) (vars : List String)
    (start : Nat) : Nat → Option Nat
  | 0 => none
  | count + 1 =>
      if evalNamed alg (decodeEnvIR vars start) before =
          evalNamed alg (decodeEnvIR vars start) after then
        irFirstMismatchFrom alg before after vars (start + 1) count
      else
        some start

/-- 在 `vars` 的全部枚举行上找第一条反例。 -/
def irFirstMismatch (alg : Alg) (before after : AExpr) (vars : List String) :
    Option Nat :=
  irFirstMismatchFrom alg before after vars 0 (pow3 vars.length)

/-- 两份 IR 在给定变量表的全部 `3^n` 行上同值。 -/
def AllAgreeIR (alg : Alg) (before after : AExpr) (vars : List String) : Prop :=
  ∀ i, i < pow3 vars.length →
    evalNamed alg (decodeEnvIR vars i) before =
      evalNamed alg (decodeEnvIR vars i) after

/-- `k` 是枚举变量表上的第一条反例。 -/
def IsFirstMismatchIR (alg : Alg) (before after : AExpr) (vars : List String)
    (k : Nat) : Prop :=
  k < pow3 vars.length ∧
  evalNamed alg (decodeEnvIR vars k) before ≠
    evalNamed alg (decodeEnvIR vars k) after ∧
  ∀ j, j < k →
    evalNamed alg (decodeEnvIR vars j) before =
      evalNamed alg (decodeEnvIR vars j) after

/-- `enumerate::equivalent` 的模型：预算检查后返回第一组反例或 `none`。 -/
def irEquivalentModel (alg : Alg) (before after : AExpr) (vars : List String) :
    Except EnumError (Option CounterexampleModel) :=
  if vars.length > maxEnumVars then
    .error (.tooManyVars vars.length maxEnumVars)
  else
    match irFirstMismatch alg before after vars with
    | some k =>
        .ok (some { assignment := decodeEnvIR vars k
                    before := evalNamed alg (decodeEnvIR vars k) before
                    after := evalNamed alg (decodeEnvIR vars k) after })
    | none => .ok none

/-- `enumerate::equivalent` 的隔离契约。 -/
structure IrEquivalentRefines (alg : Alg) (before after : AExpr)
    (vars : List String)
    (res : Except EnumError (Option CounterexampleModel)) : Prop where
  /-- 成功当且仅当变量数在枚举预算内。 -/
  ok_iff_budget : (∃ r, res = .ok r) ↔ vars.length ≤ maxEnumVars
  /-- 超预算时返回精确的 `TooManyVars` 负载。 -/
  error_of_too_many : maxEnumVars < vars.length →
    res = .error (.tooManyVars vars.length maxEnumVars)
  /-- 预算内返回 `none` 当且仅当两侧在全部行上同值。 -/
  none_iff_agree : vars.length ≤ maxEnumVars →
    (res = .ok none ↔ AllAgreeIR alg before after vars)
  /-- 返回反例时，它是第一条反例且载荷等于该行的赋值与两侧结果。 -/
  some_first : ∀ ce, res = .ok (some ce) →
    ∃ k, IsFirstMismatchIR alg before after vars k ∧
      ce.assignment = decodeEnvIR vars k ∧
      ce.before = evalNamed alg (decodeEnvIR vars k) before ∧
      ce.after = evalNamed alg (decodeEnvIR vars k) after
  /-- 预算内不等价时一定会返回某条反例。 -/
  mismatch_some : vars.length ≤ maxEnumVars →
    ¬ AllAgreeIR alg before after vars → ∃ ce, res = .ok (some ce)

end EnumerateSpec
end TritFormal