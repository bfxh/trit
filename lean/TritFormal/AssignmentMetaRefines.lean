/-
trit-formal / AssignmentMetaRefines.lean

`Assignment::{variables, len, is_empty}` 的隔离 refinement 证明。
模型与 Rust 实现共用 `EvalEntrySpec.Env` 的有序条目表口径：`variables` 按
条目顺序投影名字，`len` 是条目数，`is_empty` 是条目表判空。
-/
import TritFormal.Spec.AssignmentMetaSpec

namespace TritFormal
namespace AssignmentMetaRefines

open EvalEntrySpec AssignmentMetaSpec

theorem variablesModel_refines (env : Env) :
    MetaRefines env (variablesModel env) (lenModel env) (isEmptyModel env) := by
  refine ⟨rfl, rfl, rfl⟩

theorem assignmentMeta_refines (env : Env) :
    MetaRefines env (variablesModel env) (lenModel env) (isEmptyModel env) :=
  variablesModel_refines env

theorem assignmentMeta_positive :
    variablesModel [("a", .True), ("b", .Unknown), ("c", .False)] =
      ["a", "b", "c"] := by
  rfl

theorem assignmentMeta_negative :
    variablesModel [("a", .True)] ≠ ["b"] := by
  decide

-- @proof-triple positive: assignmentMeta_positive
-- @proof-triple negative: assignmentMeta_negative
-- @proof-triple hardened: assignmentMeta_refines

end AssignmentMetaRefines
end TritFormal
