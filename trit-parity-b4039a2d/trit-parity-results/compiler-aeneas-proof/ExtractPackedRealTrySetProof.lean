import ExtractPackedRealTrySetConcrete

namespace ExtractPackedRealTrySetProof

open Aeneas Aeneas.Std Result ControlFlow Error

theorem real_try_set_wrapper_eq (self : extract_packed.trit_core.bulk.TriVec) (i : Usize)
    (v : extract_packed.trit_core.value.Ternary) :
    extract_packed.real_try_set self i v =
      extract_packed.trit_core.bulk.TriVec.try_set self i v := by
  unfold extract_packed.real_try_set
  rfl

theorem real_try_set_ge_err (self : extract_packed.trit_core.bulk.TriVec) (i : Usize)
    (value : extract_packed.trit_core.value.Ternary)
    (hge : self.len.val ≤ i.val) :
    extract_packed.real_try_set self i value =
      ok (core.result.Result.Err
        (extract_packed.trit_core.bulk.TriVecError.IndexOutOfRange i self.len), self) := by
  have hcond : i >= self.len := by
    simp [UScalar.le_equiv, hge]
  unfold extract_packed.real_try_set extract_packed.trit_core.bulk.TriVec.try_set
  simp [hcond]

end ExtractPackedRealTrySetProof
