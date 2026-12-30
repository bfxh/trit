import ExtractPackedRealOpsRaw
import ExtractLocalConcrete

namespace ExtractPackedRealOpsProof

open Aeneas Aeneas.Std Result ControlFlow Error

def toLocal (x : extract_packed.trit_core.bulk.TriVec) : extract_local.TriVec :=
  { len := x.len, ones := x.ones, unknowns := x.unknowns }

theorem real_len_eq_local (x : extract_packed.trit_core.bulk.TriVec) :
    extract_packed.trit_core.bulk.TriVec.impl.len x =
      extract_local.TriVec.impl.len (toLocal x) := by
  unfold extract_packed.trit_core.bulk.TriVec.impl.len
  unfold extract_local.TriVec.impl.len
  rfl

theorem real_len_val (x : extract_packed.trit_core.bulk.TriVec) :
    extract_packed.real_len x = ok x.len := by
  unfold extract_packed.real_len extract_packed.trit_core.bulk.TriVec.impl.len
  rfl

theorem real_is_empty_eq (x : extract_packed.trit_core.bulk.TriVec) :
    extract_packed.real_is_empty x = ok (decide (x.len.val = 0)) := by
  unfold extract_packed.real_is_empty extract_packed.trit_core.bulk.TriVec.is_empty
  have h : (x.len = 0#usize) ↔ x.len.val = 0 := by
    constructor
    · intro h; rw [h]; rfl
    · intro h; apply UScalar.eq_of_val_eq; rw [h]; rfl
  simp [h]

theorem real_words_val (x : extract_packed.trit_core.bulk.TriVec) :
    ∃ r : Usize, extract_packed.real_words x = ok r ∧ r.val = x.ones.val.length := by
  refine ⟨alloc.vec.Vec.len x.ones, ?_, ?_⟩
  · unfold extract_packed.real_words extract_packed.trit_core.bulk.TriVec.words
    rfl
  · exact alloc.vec.Vec.len_val x.ones

end ExtractPackedRealOpsProof
