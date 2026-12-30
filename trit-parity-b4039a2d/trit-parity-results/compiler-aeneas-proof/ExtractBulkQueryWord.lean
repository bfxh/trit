import ExtractBulkQueryRead

namespace ExtractBulkFromQuery

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

def convQueryWordResult :
    core.result.Result extract_bulk_query.TriBit extract_bulk_query.TriVecError →
      Except TriVecError WordSlice
  | .Ok b => .ok (convQueryWordSlice b)
  | .Err e => .error (convQueryError e)

theorem query_ones_lane_eq (self : extract_bulk_query.TriVec)
    (htail : (convQueryTriVec self).TailZero)
    (word : Usize) (hword : word.val < self.ones.val.length)
    (j : Fin 64) :
    (self.ones.val[word.val]'hword).bv.getLsbD j.val =
      (convQueryTriVec self).toPacked.ones (word.val * 64 + j.val) := by
  let i := word.val * 64 + j.val
  have hcomm : i = 64 * word.val + j.val := by
    dsimp only [i]
    omega
  have hraw : (self.ones.val[word.val]'hword).bv.getLsbD j.val =
      (convQueryTriVec self).onesBit i := by
    unfold HeapVec.onesBit
    change _ = heapBitAt (localWords self.ones.val) i
    rw [hcomm]
    rw [heapBitAt_mul_add (localWords self.ones.val) word.val j.val
      (by simpa [localWords] using hword) j.isLt]
    simp [localWords]
  by_cases hi : i < self.len.val
  · have htp : (convQueryTriVec self).toPacked.ones i =
        (convQueryTriVec self).onesBit i := by
      simp [HeapVec.toPacked, convQueryTriVec, hi]
    rw [hraw, htp]
  · have hge : self.len.val ≤ i := Nat.le_of_not_lt hi
    have htpf : (convQueryTriVec self).toPacked.ones i = false := by
      simp [HeapVec.toPacked, convQueryTriVec, hi]
    have htailb : (convQueryTriVec self).onesBit i = false := htail.1 i hge
    rw [hraw, htpf, htailb]

theorem query_unknown_none_lane_eq (self : extract_bulk_query.TriVec)
    (hu : self.unknowns = none)
    (word : Usize) (j : Fin 64) :
    (0#u64).bv.getLsbD j.val =
      (convQueryTriVec self).toPacked.unknowns (word.val * 64 + j.val) := by
  let i := word.val * 64 + j.val
  have hzero : (0#u64).bv.getLsbD j.val = false := by
    change (0#64).getLsbD j.val = false
    simp
  by_cases hi : i < self.len.val
  · have htpu : (convQueryTriVec self).toPacked.unknowns i =
        (convQueryTriVec self).unknownBit i := by
      simp [HeapVec.toPacked, convQueryTriVec, hi]
    have huf := query_unknownBit_none self hu i
    rw [hzero, htpu, huf]
  · have htpu : (convQueryTriVec self).toPacked.unknowns i = false := by
      simp [HeapVec.toPacked, convQueryTriVec, hi]
    rw [hzero, htpu]

theorem query_unknown_some_lane_eq (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64) (hu : self.unknowns = some planes)
    (htail : (convQueryTriVec self).TailZero)
    (word : Usize) (hword : word.val < planes.val.length)
    (j : Fin 64) :
    (planes.val[word.val]'hword).bv.getLsbD j.val =
      (convQueryTriVec self).toPacked.unknowns (word.val * 64 + j.val) := by
  let i := word.val * 64 + j.val
  have hcomm : i = 64 * word.val + j.val := by
    dsimp only [i]
    omega
  have hraw : (planes.val[word.val]'hword).bv.getLsbD j.val =
      (convQueryTriVec self).unknownBit i := by
    unfold HeapVec.unknownBit HeapVec.optionBit
    dsimp only [convQueryTriVec]
    simp only [hu]
    change _ = heapBitAt (localWords planes.val) i
    rw [hcomm]
    rw [heapBitAt_mul_add (localWords planes.val) word.val j.val
      (by simpa [localWords] using hword) j.isLt]
    simp [localWords]
  by_cases hi : i < self.len.val
  · have htpu : (convQueryTriVec self).toPacked.unknowns i =
        (convQueryTriVec self).unknownBit i := by
      simp [HeapVec.toPacked, convQueryTriVec, hi]
    rw [hraw, htpu]
  · have hge : self.len.val ≤ i := Nat.le_of_not_lt hi
    have htpf : (convQueryTriVec self).toPacked.unknowns i = false := by
      simp [HeapVec.toPacked, convQueryTriVec, hi]
    have htailb : (convQueryTriVec self).unknownBit i = false := htail.2 i hge
    rw [hraw, htpf, htailb]

theorem try_word_lt (self : extract_bulk_query.TriVec) (word : Usize)
    (hinv : ReadLocalInv self) (htail : (convQueryTriVec self).TailZero)
    (hword : word.val < wordCount self.len.val) :
    ∃ b : extract_bulk_query.TriBit,
      extract_bulk_query.TriVec.try_word self word =
        ok (core.result.Result.Ok b) ∧
      convQueryWordSlice b =
        TriPlane.wordAt (convQueryTriVec self).toPacked word.val
          (by simpa [convQueryTriVec, HeapVec.toPacked] using hword) := by
  have hword_ones : word.val < self.ones.val.length := by
    rw [hinv.1]
    exact hword
  have hcond : ¬ (word >= alloc.vec.Vec.len self.ones) := by
    simp [UScalar.le_equiv, alloc.vec.Vec.len_val, hword_ones]
  let onesW : Std.U64 := self.ones.val[word.val]'hword_ones
  cases hu : self.unknowns with
  | none =>
      let b : extract_bulk_query.TriBit := { ones := onesW, unknowns := 0#u64 }
      have hrun : extract_bulk_query.TriVec.try_word self word =
          ok (core.result.Result.Ok b) := by
        unfold extract_bulk_query.TriVec.try_word
        dsimp only
        rw [if_neg hcond]
        rw [vec_index_ok self.ones word hword_ones]
        simp only [Std.bind_ok]
        rw [query_option_as_ref_eq self.unknowns]
        simp only [Std.bind_ok]
        unfold extract_bulk_query.core.option.Option.map_or extract_bulk_query.optionMapOr
        simp only [hu, Std.bind_ok]
        rfl
      refine ⟨b, hrun, ?_⟩
      dsimp only [convQueryWordSlice, TriPlane.wordAt, b]
      rw [WordSlice.mk.injEq]
      constructor
      · funext j
        exact query_ones_lane_eq self htail word hword_ones j
      · funext j
        exact query_unknown_none_lane_eq self hu word j
  | some planes =>
      have hlp : planes.val.length = self.ones.val.length := by
        have h := hinv.2.1
        rw [hu] at h
        exact h
      have hword_planes : word.val < planes.val.length := by
        rw [hlp]
        exact hword_ones
      let planeW : Std.U64 := planes.val[word.val]'hword_planes
      let b : extract_bulk_query.TriBit := { ones := onesW, unknowns := planeW }
      have hcall := try_word_closure_call_index word planes hword_planes
      have hrun : extract_bulk_query.TriVec.try_word self word =
          ok (core.result.Result.Ok b) := by
        unfold extract_bulk_query.TriVec.try_word
        dsimp only
        rw [if_neg hcond]
        rw [vec_index_ok self.ones word hword_ones]
        simp only [Std.bind_ok]
        rw [query_option_as_ref_eq self.unknowns]
        simp only [Std.bind_ok]
        unfold extract_bulk_query.core.option.Option.map_or extract_bulk_query.optionMapOr
        simp only [hu]
        change (do
          let i2 ←
            extract_bulk_query.TriVec.try_word.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
              word planes
          ok (core.result.Result.Ok
            { ones := onesW, unknowns := i2 })) =
          ok (core.result.Result.Ok b)
        rw [hcall]
        simp only [Std.bind_ok]
        rfl
      refine ⟨b, hrun, ?_⟩
      dsimp only [convQueryWordSlice, TriPlane.wordAt, b]
      rw [WordSlice.mk.injEq]
      constructor
      · funext j
        exact query_ones_lane_eq self htail word hword_ones j
      · funext j
        exact query_unknown_some_lane_eq self planes hu htail word hword_planes j

theorem try_word_ge_err (self : extract_bulk_query.TriVec) (word : Usize)
    (hinv : ReadLocalInv self)
    (hge : wordCount self.len.val ≤ word.val) :
    extract_bulk_query.TriVec.try_word self word =
      ok (core.result.Result.Err
        (extract_bulk_query.TriVecError.WordOutOfRange word
          (alloc.vec.Vec.len self.ones))) := by
  have hgeones : self.ones.val.length ≤ word.val := by
    rw [hinv.1]
    exact hge
  have hcond : word >= alloc.vec.Vec.len self.ones := by
    simp [UScalar.le_equiv, alloc.vec.Vec.len_val, hgeones]
  unfold extract_bulk_query.TriVec.try_word
  dsimp only
  rw [if_pos hcond]

theorem try_word_refines (self : extract_bulk_query.TriVec) (word : Usize)
    (hinv : ReadLocalInv self) (htail : (convQueryTriVec self).TailZero) :
    ∃ out : core.result.Result extract_bulk_query.TriBit extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_word self word = ok out ∧
      convQueryWordResult out = tryWord (convQueryTriVec self).toPacked word.val := by
  by_cases hlt : word.val < wordCount self.len.val
  · obtain ⟨b, hrun, hconv⟩ := try_word_lt self word hinv htail hlt
    refine ⟨core.result.Result.Ok b, hrun, ?_⟩
    dsimp only [convQueryWordResult]
    have hltp : word.val < wordCount (convQueryTriVec self).toPacked.len := by
      simpa [convQueryTriVec, HeapVec.toPacked_len] using hlt
    rw [tryWord_ok _ _ hltp]
    exact congrArg (fun s : WordSlice => Except.ok s) hconv
  · have hge : wordCount self.len.val ≤ word.val := by omega
    refine ⟨core.result.Result.Err
      (extract_bulk_query.TriVecError.WordOutOfRange word
        (alloc.vec.Vec.len self.ones)),
      try_word_ge_err self word hinv hge, ?_⟩
    dsimp only [convQueryWordResult]
    have hgep : wordCount (convQueryTriVec self).toPacked.len ≤ word.val := by
      simpa [convQueryTriVec, HeapVec.toPacked_len] using hge
    rw [tryWord_out_of_range _ _ hgep]
    dsimp only [convQueryError]
    change Except.error (TriVecError.wordOutOfRange word.val self.ones.val.length) =
      Except.error (TriVecError.wordOutOfRange word.val
        (wordCount (convQueryTriVec self).toPacked.len))
    rw [hinv.1]
    rfl

end ExtractBulkFromQuery
