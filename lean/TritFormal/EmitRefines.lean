/-
trit-formal / EmitRefines.lean

`.tspec` 产物方言的隔离规格与性质：两目标各 6 个算子、3 个常量，名字无重复，
C 与 Lean 词汇不交叉，正文起止标记不同。
-/
import TritFormal.Spec.EmitSpec

namespace TritFormal.EmitRefines

open TritFormal.EmitSpec

theorem emit_positive :
    cOpNames.length = 6 ∧ leanConstNames.length = 3 ∧ beginMarker ≠ endMarker := by
  decide

theorem emit_negative :
    beginMarker ≠ endMarker ∧ cOpNames ≠ leanOpNames := by
  decide

theorem emit_refines : EmitModel := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;> decide

-- @proof-triple positive: emit_positive
-- @proof-triple negative: emit_negative
-- @proof-triple hardened: emit_refines

end TritFormal.EmitRefines
