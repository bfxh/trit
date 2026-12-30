import ExtractAdaptedRealCountHelpers

namespace ExtractAdaptedRealCount

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

theorem len_refines (self : trit_core.bulk.TriVec) :
    ∃ r : Usize,
      trit_core.bulk.TriVec.impl.len self = ok r ∧
      r.val = (convCountTriVec self).len := by
  refine ⟨self.len, ?_, rfl⟩
  unfold trit_core.bulk.TriVec.impl.len
  rfl

theorem is_empty_refines (self : trit_core.bulk.TriVec) :
    ∃ b : Bool,
      trit_core.bulk.TriVec.is_empty self = ok b ∧
      b = decide ((convCountTriVec self).len = 0) := by
  refine ⟨decide (self.len = 0#usize), ?_, ?_⟩
  · unfold trit_core.bulk.TriVec.is_empty
    rfl
  · rw [usize_eq_zero_decide]
    rfl

theorem words_refines (self : trit_core.bulk.TriVec) :
    ∃ r : Usize,
      trit_core.bulk.TriVec.words self = ok r ∧
      r.val = (convCountTriVec self).words := by
  refine ⟨alloc.vec.Vec.len self.ones, ?_, ?_⟩
  · unfold trit_core.bulk.TriVec.words
    rfl
  · unfold HeapVec.words convCountTriVec
    rw [alloc.vec.Vec.len_val]
    simp [localWords]

theorem count_unknowns_refines (self : trit_core.bulk.TriVec)
    (hbound : (convCountTriVec self).countUnknowns ≤ Usize.max) :
    ∃ r : Usize,
      trit_core.bulk.TriVec.count_unknowns self = ok r ∧
      r.val = (convCountTriVec self).countUnknowns := by
  cases hu : self.unknowns with
  | none =>
      refine ⟨0#usize, ?_, ?_⟩
      · unfold trit_core.bulk.TriVec.count_unknowns
        rw [count_option_as_ref_eq self.unknowns]
        simp only [hu, Std.bind_ok]
      · simp [convCountTriVec, hu, HeapVec.countUnknowns]
  | some planes =>
      have hbound' : WordBits.sumCountOnes (localWords planes.val) ≤ Usize.max := by
        simpa [convCountTriVec, hu, HeapVec.countUnknowns] using hbound
      have hbound0 : (0#usize).val + suffixSum (localWords planes.val) 0 ≤ Usize.max := by
        have hs := sumCountOnes_localWords_eq_suffix_zero planes.val
        rw [show (0#usize).val = 0 from rfl, Nat.zero_add, ← hs]
        exact hbound'
      have hloop := count_unknowns_loop_correct planes planes.val.length 0#usize 0#usize
        (Nat.zero_le _)
        (by
          change planes.val.length - (0#usize).val = planes.val.length
          rw [show (0#usize).val = 0 from rfl, Nat.sub_zero])
        hbound0
      obtain ⟨r, hrun, hval⟩ := hloop
      refine ⟨r, ?_, ?_⟩
      · unfold trit_core.bulk.TriVec.count_unknowns
        rw [count_option_as_ref_eq self.unknowns]
        simp only [hu, Std.bind_ok]
        exact hrun
      · have hr' : r.val = suffixSum (localWords planes.val) 0 := by
          rw [hval]
          change (0#usize).val + suffixSum (localWords planes.val) 0 =
            suffixSum (localWords planes.val) 0
          rw [show (0#usize).val = 0 from rfl, Nat.zero_add]
        simp only [convCountTriVec, hu, HeapVec.countUnknowns]
        rw [hr', sumCountOnes_localWords_eq_suffix_zero planes.val]

theorem count_unknowns_refines_of_wellFormed (self : trit_core.bulk.TriVec)
    (hwf : (convCountTriVec self).WellFormed)
    (hlen : self.len.val + 63 ≤ Usize.max) :
    ∃ r : Usize,
      trit_core.bulk.TriVec.count_unknowns self = ok r ∧
      r.val = (convCountTriVec self).countUnknowns :=
  count_unknowns_refines self (countUnknowns_le_of_wellFormed self hwf hlen)

theorem count_unknowns_refines_packed (self : trit_core.bulk.TriVec)
    (hwf : (convCountTriVec self).WellFormed)
    (htail : (convCountTriVec self).TailZero)
    (hbound : (convCountTriVec self).countUnknowns ≤ Usize.max) :
    ∃ r : Usize,
      trit_core.bulk.TriVec.count_unknowns self = ok r ∧
      r.val = (convCountTriVec self).toPacked.countUnknowns := by
  obtain ⟨r, hrun, hval⟩ := count_unknowns_refines self hbound
  refine ⟨r, hrun, ?_⟩
  rw [hval]
  exact (HeapVec.countUnknowns_toPacked (convCountTriVec self) hwf htail).symm

theorem count_unknowns_refines_packed_of_wellFormed (self : trit_core.bulk.TriVec)
    (hwf : (convCountTriVec self).WellFormed)
    (htail : (convCountTriVec self).TailZero)
    (hlen : self.len.val + 63 ≤ Usize.max) :
    ∃ r : Usize,
      trit_core.bulk.TriVec.count_unknowns self = ok r ∧
      r.val = (convCountTriVec self).toPacked.countUnknowns :=
  count_unknowns_refines_packed self hwf htail
    (countUnknowns_le_of_wellFormed self hwf hlen)

end ExtractAdaptedRealCount
