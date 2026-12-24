/-
trit-formal / Spec/EvalEnumSpec.lean

**规格隔离层**：这里只放 `trit-eval` 的真值表/等价枚举与赋值编号
编解码的纯契约，不放任何 `theorem`、`lemma`、`axiom`、`partial` 或证明脚本。
`EvalEnumRefines.lean` 负责证明这些模型满足下面结构里声明的性质，并把
命名求值接到既有 `EvalEntrySpec.evalNamed` 与 `EvalSpec.evalScalar`。

规格口径：
- 三值编号约定与 `crates/trit-eval/src/eval.rs` 一致：`False = 0`、
  `True = 1`、`Unknown = 2`；第 `i` 个变量占 3 的最高幂 `3^i`。
- `encodeIndex` 是数学上的三进制编号；`tryEncodeModel` 镜像 Rust
  `try_assignment_index` 的去重与累加循环。`CodecRefines` / `EncodeRefines`
  只约束 `3^n ≤ u64::MAX` 的变量数（≤ 40）；更高变量下的 `u64` 溢出
  时序不在模型内。
- `decodeEnv` 镜像 `decode_assignment` 与 `try_decode_assignment` 的主体
  循环（低三进制位先写入）；`DecodeRefines` 额外要求消费完变量表后高位为 0。
- `truthTableModel` 枚举 `variablesOf e` 的全部 `3^n` 组赋值（首次出现
  顺序），`equivalentModel` 取两侧变量名并集并返回第一条反例；预算拒绝
  只保留 `depth` / `nodes` / `vars` / `rows` 四类错误，不把 `check_expr`
  的遍历次序当作语义。
- `trit-ir::enumerate` 的独立规格在 `EnumerateSpec.lean`，数字约定不同
  （`0 = False`、`1 = Unknown`、`2 = True`），不要与这里的 `decodeEnv`
  混用。
-/
import TritFormal.Spec.EvalEntrySpec

namespace TritFormal
namespace EvalEnumSpec

open IrCert IrSemantics EvalSpec EvalEntrySpec

/-- `u64` 可表示的最大值（作为 `Nat`）。 -/
abbrev MaxU64 : Nat := 18446744073709551615

/-- 3 的幂。 -/
def pow3 : Nat → Nat
  | 0 => 1
  | n + 1 => 3 * pow3 n

/-- 编解码错误分类，对应 Rust `AssignmentCodecError`。 -/
inductive CodecError where
  /-- 变量名重复，编码不是双射。 -/
  | duplicate (name : String)
  /-- 具体编号超出 `u64`。 -/
  | overflow (vars : Nat)
  /-- 编号超出 `3^vars` 域。 -/
  | outOfDomain (index : Nat) (vars : Nat)
  deriving DecidableEq

/-- 三值到三进制数字：假 0、真 1、未知 2。 -/
def digit : Ternary → Nat
  | .False => 0
  | .True => 1
  | .Unknown => 2

/-- 三进制数字回三值：0 假、1 真、其余未知。 -/
def decodeDigit : Nat → Ternary
  | 0 => .False
  | 1 => .True
  | _ => .Unknown

/-- 从指定幂开始的数学三进制编号。 -/
def encodeIndexFrom (env : Env) (power : Nat) : List String → Nat
  | [] => 0
  | name :: rest =>
      digit (lookup env name) * power + encodeIndexFrom env (3 * power) rest

/-- 赋值环境的数学三进制编号（变量顺序按 `vars`，未绑定按 `Unknown = 2`）。 -/
def encodeIndex (env : Env) (vars : List String) : Nat :=
  encodeIndexFrom env 1 vars

/-- 镜像 `try_assignment_index` 的循环：去重、逐位累加（`3^n ≤ u64` 域内无溢出）。 -/
def tryEncodeAux (env : Env) (vars : List String) (seen : List String)
    (power acc : Nat) : Except CodecError Nat :=
  match vars with
  | [] => .ok acc
  | name :: rest =>
      if name ∈ seen then
        .error (.duplicate name)
      else
        let d := digit (lookup env name)
        tryEncodeAux env rest (name :: seen) (3 * power) (acc + d * power)

/-- `try_assignment_index` 的模型入口。 -/
def tryEncodeModel (env : Env) (vars : List String) : Except CodecError Nat :=
  tryEncodeAux env vars [] 1 0

/-- `assignment_index` 的模型入口（错误统一折成 `none`）。 -/
def assignmentIndexModel (env : Env) (vars : List String) : Option Nat :=
  match tryEncodeModel env vars with
  | .ok n => some n
  | .error _ => none

/-- 把编号按变量顺序解码成环境：从低三进制位开始，镜像 Rust 主体循环。 -/
def decodeEnvAux (vars : List String) (t : Nat) (env : Env) : Env :=
  match vars with
  | [] => env
  | name :: rest =>
      decodeEnvAux rest (t / 3) (setEntry env name (decodeDigit (t % 3)))

/-- `decode_assignment` 的模型入口。 -/
def decodeEnv (vars : List String) (index : Nat) : Env :=
  decodeEnvAux vars index []

/-- 变量表中第一个重复变量名。 -/
def hasDuplicate? : List String → Option String
  | [] => none
  | name :: rest =>
      if name ∈ rest then some name else hasDuplicate? rest

/-- `try_decode_assignment` 的模型入口：先去重，再解码并检查高位是否清零。 -/
def tryDecodeModel (index : Nat) (vars : List String) : Except CodecError Env :=
  match hasDuplicate? vars with
  | some name => .error (.duplicate name)
  | none =>
      let t := index / pow3 vars.length
      if t = 0 then .ok (decodeEnv vars index)
      else .error (.outOfDomain index vars.length)

/-- 命名表达式首次出现的变量名表（与 Rust `Expr::variables` 同序）。 -/
def variablesOf : AExpr → List String
  | .const _ => []
  | .var name => [name]
  | .not a => variablesOf a
  | .bin _ a b =>
      let va := variablesOf a
      va ++ (variablesOf b).filter (fun name => name ∉ va)

/-- 两个命名表达式的变量名并集（先左侧首次出现顺序，再补右侧新名字）。 -/
def unionVars (a b : AExpr) : List String :=
  let va := variablesOf a
  va ++ (variablesOf b).filter (fun name => name ∉ va)

/-- 真值表模型：变量表与逐行结果。 -/
structure TruthTableModel where
  variables : List String
  values : List Ternary

/-- 按三进制编号顺序求值全部 `3^n` 行。 -/
def truthTableValues (alg : Alg) (e : AExpr) (vars : List String) : List Ternary :=
  (List.range (pow3 vars.length)).map
    (fun i => evalNamed alg (decodeEnv vars i) e)

/-- `trit-eval` 预算的四项上限（对应 Rust `Limits`）。 -/
structure EvalLimits where
  maxDepth : Nat
  maxNodes : Nat
  maxVars : Nat
  maxRows : Nat

/-- 表达式深度/节点数预算。 -/
def exprAllowed (limits : EvalLimits) (e : AExpr) : Prop :=
  depth e ≤ limits.maxDepth ∧ nodes e ≤ limits.maxNodes

/-- 枚举预算：变量数不超过 `maxVars` 且行数 `3^n` 不超过 `maxRows`。 -/
def tableAllowed (limits : EvalLimits) (vars : List String) : Prop :=
  vars.length ≤ limits.maxVars ∧ pow3 vars.length ≤ limits.maxRows

/-- 真值表入口的组合预算。 -/
def truthTableAllowed (limits : EvalLimits) (e : AExpr) : Prop :=
  exprAllowed limits e ∧ tableAllowed limits (variablesOf e)

/-- 预算错误标签（`vars`/`rows` 对应 `LimitError::Vars` / `Rows`）。 -/
inductive EvalLimitTag where
  | depth
  | nodes
  | vars
  | rows
  deriving DecidableEq

/-- 表达式深度/节点数检查标签；`none` 表示通过。 -/
def checkExprTag (limits : EvalLimits) (e : AExpr) : Option EvalLimitTag :=
  if depth e > limits.maxDepth then some .depth
  else if nodes e > limits.maxNodes then some .nodes
  else none

/-- `truth_table_within` 的模型：先检查表达式与变量/行预算，再生成全表。 -/
def truthTableModel (alg : Alg) (limits : EvalLimits) (e : AExpr) :
    Except EvalLimitTag TruthTableModel :=
  match checkExprTag limits e with
  | some tag => .error tag
  | none =>
      let vars := variablesOf e
      if vars.length > limits.maxVars then .error .vars
      else if pow3 vars.length > limits.maxRows then .error .rows
      else .ok { variables := vars, values := truthTableValues alg e vars }

/-- `truth_table` / `truth_table_within` 的隔离契约。 -/
structure TruthTableRefines (alg : Alg) (limits : EvalLimits) (e : AExpr)
    (res : Except EvalLimitTag TruthTableModel) : Prop where
  /-- 成功当且仅当表达式与枚举预算都通过。 -/
  ok_iff_allowed : (∃ table, res = .ok table) ↔ truthTableAllowed limits e
  /-- 预算拒绝时返回某个错误标签。 -/
  error_of_disallowed : ¬ truthTableAllowed limits e → ∃ tag, res = .error tag
  /-- 成功时变量表就是首次出现变量表。 -/
  variables_eq : ∀ table, res = .ok table → table.variables = variablesOf e
  /-- 成功时行数正好是 `3^n`。 -/
  length_eq : ∀ table, res = .ok table →
    table.values.length = pow3 (variablesOf e).length
  /-- 成功时第 `i` 行等于对应三进制赋值的命名求值。 -/
  value_at : ∀ table, res = .ok table → ∀ i,
      i < pow3 (variablesOf e).length →
      table.values[i]? = some (evalNamed alg (decodeEnv (variablesOf e) i) e)

/-- 等价检查结果模型（反例编号 + 对应解码环境）。 -/
structure EquivalenceResultModel where
  equivalent : Bool
  counterexample : Option Nat
  counterexampleEnv : Option Env
  variableCount : Nat

/-- 从 `start` 开始扫描 `count` 行，返回第一个不等价的行号。 -/
def firstMismatchFrom (alg : Alg) (a b : AExpr) (vars : List String)
    (start : Nat) : Nat → Option Nat
  | 0 => none
  | count + 1 =>
      if evalNamed alg (decodeEnv vars start) a =
          evalNamed alg (decodeEnv vars start) b then
        firstMismatchFrom alg a b vars (start + 1) count
      else
        some start

/-- 在两侧变量名并集的全部赋值上找第一个反例。 -/
def firstMismatch (alg : Alg) (a b : AExpr) (vars : List String) : Option Nat :=
  firstMismatchFrom alg a b vars 0 (pow3 vars.length)

/-- 两个表达式在给定变量表的全部 `3^n` 赋值下同值。 -/
def AllAgree (alg : Alg) (a b : AExpr) (vars : List String) : Prop :=
  ∀ i, i < pow3 vars.length →
    evalNamed alg (decodeEnv vars i) a = evalNamed alg (decodeEnv vars i) b

/-- `k` 是给定变量表上的第一条反例。 -/
def IsFirstMismatch (alg : Alg) (a b : AExpr) (vars : List String) (k : Nat) : Prop :=
  k < pow3 vars.length ∧
  evalNamed alg (decodeEnv vars k) a ≠ evalNamed alg (decodeEnv vars k) b ∧
  ∀ j, j < k →
    evalNamed alg (decodeEnv vars j) a = evalNamed alg (decodeEnv vars j) b

/-- 穷举等价入口的组合预算（两侧表达式 + 并集变量/行预算）。 -/
def equivalentAllowed (limits : EvalLimits) (a b : AExpr) : Prop :=
  exprAllowed limits a ∧ exprAllowed limits b ∧ tableAllowed limits (unionVars a b)

/-- 按 `firstMismatch` 构造等价结果模型。 -/
def mkEquivResult (alg : Alg) (a b : AExpr) (vars : List String) :
    EquivalenceResultModel :=
  match firstMismatch alg a b vars with
  | some k =>
      { equivalent := false
        counterexample := some k
        counterexampleEnv := some (decodeEnv vars k)
        variableCount := vars.length }
  | none =>
      { equivalent := true
        counterexample := none
        counterexampleEnv := none
        variableCount := vars.length }

/-- `equivalent_within` 的模型：预算检查后扫描并集变量表的全部行。 -/
def equivalentModel (alg : Alg) (limits : EvalLimits) (a b : AExpr) :
    Except EvalLimitTag EquivalenceResultModel :=
  match checkExprTag limits a with
  | some tag => .error tag
  | none =>
      match checkExprTag limits b with
      | some tag => .error tag
      | none =>
          let vars := unionVars a b
          if vars.length > limits.maxVars then .error .vars
          else if pow3 vars.length > limits.maxRows then .error .rows
          else .ok (mkEquivResult alg a b vars)

/-- `equivalent` / `equivalent_within` 的隔离契约。 -/
structure EquivalentRefines (alg : Alg) (limits : EvalLimits) (a b : AExpr)
    (res : Except EvalLimitTag EquivalenceResultModel) : Prop where
  /-- 成功当且仅当两侧表达式与并集枚举预算都通过。 -/
  ok_iff_allowed : (∃ r, res = .ok r) ↔ equivalentAllowed limits a b
  error_of_disallowed : ¬ equivalentAllowed limits a b → ∃ tag, res = .error tag
  variable_count : ∀ r, res = .ok r →
    r.variableCount = (unionVars a b).length
  equivalent_iff : ∀ r, res = .ok r →
    (r.equivalent = true ↔ AllAgree alg a b (unionVars a b))
  counterexample_some : ∀ r k, res = .ok r → r.counterexample = some k →
    IsFirstMismatch alg a b (unionVars a b) k ∧
    r.equivalent = false ∧
    r.counterexampleEnv = some (decodeEnv (unionVars a b) k)
  counterexample_none : ∀ r, res = .ok r → r.counterexample = none →
    AllAgree alg a b (unionVars a b) ∧ r.equivalent = true

/-- 三进制赋值编号编码契约（`3^n ≤ u64` 域内）。 -/
structure EncodeRefines (env : Env) (vars : List String)
    (res : Except CodecError Nat) : Prop where
  /-- 变量无重复且在 `u64` 域内时返回精确数学编号。 -/
  ok_distinct : vars.length ≤ 40 → vars.Nodup → res = .ok (encodeIndex env vars)
  /-- 变量有重复时返回重复变量错误。 -/
  duplicate_small : vars.length ≤ 40 → ¬ vars.Nodup →
    ∃ name, res = .error (.duplicate name)

/-- `assignment_index`（折成 `Option`）的契约。 -/
structure AssignmentIndexRefines (env : Env) (vars : List String)
    (res : Option Nat) : Prop where
  value_ok : vars.length ≤ 40 → vars.Nodup → res = some (encodeIndex env vars)
  duplicate_none : vars.length ≤ 40 → ¬ vars.Nodup → res = none

/-- 三进制赋值编号解码契约：重复拒绝、域内解码、越界拒绝。 -/
structure DecodeRefines (index : Nat) (vars : List String)
    (res : Except CodecError Env) : Prop where
  duplicate_error : ¬ vars.Nodup → ∃ name, res = .error (.duplicate name)
  ok_distinct : vars.Nodup → index < pow3 vars.length →
    res = .ok (decodeEnv vars index)
  out_of_domain : vars.Nodup → pow3 vars.length ≤ index →
    res = .error (.outOfDomain index vars.length)

/-- `decode_assignment` 的逐变量读出契约。 -/
structure DecodeEnvRefines (vars : List String) (index : Nat) (env : Env) : Prop where
  get_digit : ∀ name, vars.Nodup → name ∈ vars →
    ∃ k, k < vars.length ∧ vars[k]? = some name ∧
      lookup env name = decodeDigit ((index / pow3 k) % 3)

end EvalEnumSpec
end TritFormal