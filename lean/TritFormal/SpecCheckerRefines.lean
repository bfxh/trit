/-
trit-formal / SpecCheckerRefines.lean

`.tspec` 复核器的枚举预算与错误面规格：`3^inputs` 赋值规模、8 变量上限边界，
以及 8 个错误类别互不重复。
-/
import TritFormal.Spec.SpecCheckerSpec

namespace TritFormal.SpecCheckerRefines

open TritFormal.SpecCheckerSpec

theorem specChecker_positive :
    assignmentsFor 3 = 27 ∧ maxEnumVars = 8 ∧ specErrorTags.length = 8 := by
  decide

theorem specChecker_negative :
    assignmentsFor 9 ≠ maxEnumAssignments ∧ maxEnumVars ≠ 9 := by
  decide

theorem specChecker_refines : SpecCheckerModel := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;> decide

-- @proof-triple positive: specChecker_positive
-- @proof-triple negative: specChecker_negative
-- @proof-triple hardened: specChecker_refines

end TritFormal.SpecCheckerRefines
