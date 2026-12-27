/-
trit-formal / Spec/SpecCheckerSpec.lean

**规格隔离层**：`.tspec` 复核器（`trit-ir::spec::check`）的枚举预算与错误面契约。
`MAX_ENUM_VARS = 8`，全枚举赋值数为 `3^inputs`（`3^8 = 6561`），超限拒绝；
错误面固定为 8 类，避免新增绕过分支时错误码/预算悄悄漂移。
-/
namespace TritFormal.SpecCheckerSpec

def maxEnumVars : Nat := 8
def maxEnumAssignments : Nat := 6561

def assignmentsFor (inputs : Nat) : Nat := 3 ^ inputs

def specErrorTags : List String :=
  ["Syntax", "Parse", "Build", "UnknownCircuit", "ArgCount", "Enum", "TooManyVars",
   "NotEquivalent"]

def allDistinct (xs : List String) : Bool := xs.eraseDups.length == xs.length

structure SpecCheckerModel : Prop where
  max_vars : maxEnumVars = 8
  max_assignments : maxEnumAssignments = 6561
  assignments_zero : assignmentsFor 0 = 1
  assignments_three : assignmentsFor 3 = 27
  assignments_eight : assignmentsFor 8 = 6561
  error_count : specErrorTags.length = 8
  error_distinct : allDistinct specErrorTags = true
  budget_boundary : 8 ≤ maxEnumVars ∧ 9 > maxEnumVars

end TritFormal.SpecCheckerSpec
