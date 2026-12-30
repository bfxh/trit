import ExtractAdaptedRealCountProof

namespace ExtractAdaptedRealCount

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

/-- Pure structural model of the rewritten `while i < planes.len()` index accumulator
starting at index 0 with `total` accumulated so far. -/
def idxLoopSum (rest : List Std.U64) (total : Nat) : Nat :=
  match rest with
  | [] => total
  | w :: ws => idxLoopSum ws (total + trit_core.popcount64 w)

theorem idxLoopSum_eq_total_add_map_sum (l : List Std.U64) (total : Nat) :
    idxLoopSum l total = total + (l.map (fun w => trit_core.popcount64 w)).sum := by
  induction l generalizing total with
  | nil => simp [idxLoopSum]
  | cons w ws ih =>
      simp only [idxLoopSum, List.map_cons, List.sum_cons]
      rw [ih]
      omega

theorem idxLoopSum_zero_eq_map_sum (l : List Std.U64) :
    idxLoopSum l 0 = (l.map (fun w => trit_core.popcount64 w)).sum := by
  simpa using idxLoopSum_eq_total_add_map_sum l 0

theorem localWords_map_countOnes_eq_popcount (l : List Std.U64) :
    (localWords l).map WordBits.countOnes = l.map (fun w => trit_core.popcount64 w) := by
  unfold localWords
  simp only [List.map_map]
  apply List.map_congr_left
  intro w hw
  rfl

theorem sumCountOnes_localWords_eq_popcount_sum (l : List Std.U64) :
    WordBits.sumCountOnes (localWords l) = (l.map (fun w => trit_core.popcount64 w)).sum := by
  rw [sumCountOnes_eq_map_sum, localWords_map_countOnes_eq_popcount]

/-- Scoped pure-model equivalence: the adapted `trit_core` index-loop `count_unknowns`
returns the mathematical `map(popcount).sum()` of the unknown words (no Rust MIR `sum()` semantics claim). -/
theorem count_unknowns_refines_map_sum (self : trit_core.bulk.TriVec)
    (hbound : (convCountTriVec self).countUnknowns ≤ Usize.max) :
    ∃ r : Usize,
      trit_core.bulk.TriVec.count_unknowns self = ok r ∧
      r.val = match self.unknowns with
        | none => 0
        | some planes => (planes.val.map (fun w => trit_core.popcount64 w)).sum := by
  obtain ⟨r, hrun, hrval⟩ := count_unknowns_refines self hbound
  refine ⟨r, hrun, ?_⟩
  rw [hrval]
  dsimp only [convCountTriVec]
  cases hu : self.unknowns with
  | none => simp only [HeapVec.countUnknowns, hu]
  | some planes =>
      simp only [HeapVec.countUnknowns, hu]
      exact sumCountOnes_localWords_eq_popcount_sum planes.val

theorem count_unknowns_refines_idx_loop_sum (self : trit_core.bulk.TriVec)
    (hbound : (convCountTriVec self).countUnknowns ≤ Usize.max) :
    ∃ r : Usize,
      trit_core.bulk.TriVec.count_unknowns self = ok r ∧
      r.val = match self.unknowns with
        | none => 0
        | some planes => idxLoopSum planes.val 0 := by
  obtain ⟨r, hrun, hrmap⟩ := count_unknowns_refines_map_sum self hbound
  refine ⟨r, hrun, ?_⟩
  rw [hrmap]
  cases self.unknowns with
  | none => rfl
  | some planes => exact (idxLoopSum_zero_eq_map_sum planes.val).symm

end ExtractAdaptedRealCount
