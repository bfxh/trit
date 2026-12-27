/-
trit-formal / Spec/AssignmentMetaSpec.lean

**规格隔离层**：`trit-eval::Assignment::{variables, len, is_empty}` 的纯契约。
值模型复用 `EvalEntrySpec.Env`（有序 `(name, value)` 表）；本文件只描述
`Assignment` 的条目表元数据视图，不重新定义三值求值。
-/
import TritFormal.Spec.EvalEntrySpec

namespace TritFormal
namespace AssignmentMetaSpec

open EvalEntrySpec

/-- `Assignment::variables` 的模型：按条目顺序取名字。 -/
def variablesModel (env : Env) : List String :=
  env.map Prod.fst

/-- `Assignment::len` 的模型：条目数。 -/
def lenModel (env : Env) : Nat :=
  env.length

/-- `Assignment::is_empty` 的模型：条目表为空。 -/
def isEmptyModel (env : Env) : Bool :=
  env.isEmpty

/-- `Assignment` 元数据三接口的隔离契约。 -/
structure MetaRefines (env : Env) (variables : List String) (len : Nat)
    (isEmpty : Bool) : Prop where
  /-- 变量名表与条目表逐项对应且保持顺序。 -/
  variables_eq : variables = variablesModel env
  /-- 条目数等于环境长度。 -/
  len_eq : len = lenModel env
  /-- 空性判断与条目表一致。 -/
  isEmpty_eq : isEmpty = isEmptyModel env

end AssignmentMetaSpec
end TritFormal
