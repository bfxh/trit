import ExtractAdaptedRealQbwWord

namespace ExtractAdaptedRealQuery

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

theorem word_lt (self : trit_core.bulk.TriVec) (word : Usize)
    (hinv : ReadLocalInv self) (htail : (convQueryTriVec self).TailZero)
    (hword : word.val < wordCount self.len.val) :
    ∃ b : trit_core.bits.TriBit,
      trit_core.bulk.TriVec.word self word = ok b ∧
      convQueryWordSlice b =
        TriPlane.wordAt (convQueryTriVec self).toPacked word.val
          (by simpa [convQueryTriVec, HeapVec.toPacked] using hword) := by
  obtain ⟨b, htry, hconv⟩ := try_word_lt self word hinv htail hword
  refine ⟨b, ?_, hconv⟩
  unfold trit_core.bulk.TriVec.word
  rw [htry]
  simp only [Std.bind_ok]
  rw [query_unwrap_or_else_ok]

theorem word_ge_panic (self : trit_core.bulk.TriVec) (word : Usize)
    (hinv : ReadLocalInv self) (hge : wordCount self.len.val ≤ word.val) :
    trit_core.bulk.TriVec.word self word = fail .panic := by
  have htry := try_word_ge_err self word hinv hge
  unfold trit_core.bulk.TriVec.word
  rw [htry]
  simp only [Std.bind_ok]
  rw [query_unwrap_or_else_err]
  exact word_closure_call_once_panic
    (trit_core.bulk.TriVecError.WordOutOfRange word
      (alloc.vec.Vec.len self.ones))

end ExtractAdaptedRealQuery
