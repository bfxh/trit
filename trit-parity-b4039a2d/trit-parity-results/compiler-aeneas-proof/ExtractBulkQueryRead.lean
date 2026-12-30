import ExtractBulkQueryHelpers

namespace ExtractBulkFromQuery

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

def convQueryResult :
    core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError →
      Except TriVecError Ternary
  | .Ok t => .ok (convQueryTernary t)
  | .Err e => .error (convQueryError e)

theorem query_onesBit_eq (self : extract_bulk_query.TriVec) (i q r : Usize)
    (hqv : q.val = i.val / 64) (hrv : r.val = i.val % 64)
    (hw : q.val < self.ones.val.length) :
    (convQueryTriVec self).onesBit i.val =
      (self.ones.val[q.val]'hw).bv.getLsbD r.val := by
  unfold HeapVec.onesBit
  change heapBitAt (localWords self.ones.val) i.val = _
  rw [heapBitAt_localWords]
  have hdiv : i.val / 64 = q.val := hqv.symm
  have hmod : i.val % 64 = r.val := hrv.symm
  rw [hdiv, hmod]
  rw [List.getElem?_eq_getElem hw]

theorem query_unknownBit_none (self : extract_bulk_query.TriVec)
    (hu : self.unknowns = none) (i : Nat) :
    (convQueryTriVec self).unknownBit i = false := by
  unfold HeapVec.unknownBit HeapVec.optionBit
  dsimp only [convQueryTriVec]
  simp [hu]

theorem query_unknownBit_some (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64) (i q r : Usize)
    (hu : self.unknowns = some planes)
    (hqv : q.val = i.val / 64) (hrv : r.val = i.val % 64)
    (hw : q.val < planes.val.length) :
    (convQueryTriVec self).unknownBit i.val =
      (planes.val[q.val]'hw).bv.getLsbD r.val := by
  unfold HeapVec.unknownBit HeapVec.optionBit
  dsimp only [convQueryTriVec]
  simp only [hu]
  rw [heapBitAt_localWords]
  have hdiv : i.val / 64 = q.val := hqv.symm
  have hmod : i.val % 64 = r.val := hrv.symm
  rw [hdiv, hmod]
  rw [List.getElem?_eq_getElem hw]

theorem query_try_get_match_eq (ho hu : Bool) (hdisj : (ho && hu) = false) :
    ((match (if ho then (1#u64 : Std.U64) else 0#u64) with
     | 1#uscalar =>
        match (if hu then (1#u64 : Std.U64) else 0#u64) with
        | 0#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.True)
        | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
     | 0#uscalar =>
        match (if hu then (1#u64 : Std.U64) else 0#u64) with
        | 1#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.Unknown)
        | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
     | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)) :
      Result (core.result.Result extract_bulk_query.Ternary
        extract_bulk_query.TriVecError)) =
      ok (core.result.Result.Ok
        (if hu then extract_bulk_query.Ternary.Unknown
         else if ho then extract_bulk_query.Ternary.True
         else extract_bulk_query.Ternary.False)) := by
  cases ho <;> cases hu
  · rfl
  · rfl
  · rfl
  · exfalso
    simp [Bool.and] at hdisj

theorem query_try_get_match_conv (ho hu : Bool) :
    convQueryTernary
        (if hu then extract_bulk_query.Ternary.Unknown
         else if ho then extract_bulk_query.Ternary.True
         else extract_bulk_query.Ternary.False) =
      (if hu then Ternary.Unknown
       else if ho then Ternary.True
       else Ternary.False) := by
  cases ho <;> cases hu <;> simp_all [convQueryTernary]

theorem try_get_lt (self : extract_bulk_query.TriVec) (i : Usize)
    (hinv : ReadLocalInv self) (hlt : i.val < self.len.val) :
    ∃ t : extract_bulk_query.Ternary,
      extract_bulk_query.TriVec.try_get self i =
        ok (core.result.Result.Ok t) ∧
      convQueryTernary t = (convQueryTriVec self).get i.val := by
  have hcond : ¬ (i >= self.len) := by
    simp [UScalar.le_equiv, hlt]
  obtain ⟨q, hq, hqv⟩ := div64_eq i
  obtain ⟨r, hr, hrv⟩ := rem64_eq i
  have hrlt : r.val < 64 := by
    rw [hrv]
    exact Nat.mod_lt _ (by decide)
  have hqones : q.val < self.ones.val.length := by
    rw [hqv, hinv.1]
    exact div64_lt_wordCount hlt
  let onesW : Std.U64 := self.ones.val[q.val]'hqones
  let onesVal : Std.U64 := queryBitWord onesW r
  have honesbit : onesW.bv.getLsbD r.val = (convQueryTriVec self).onesBit i.val := by
    exact (query_onesBit_eq self i q r hqv hrv hqones).symm
  have honesEq : onesVal =
      if (convQueryTriVec self).onesBit i.val then 1#u64 else 0#u64 := by
    dsimp only [onesVal]
    rw [queryBitWord_eq_if, honesbit]
  cases hu : self.unknowns with
  | none =>
      have hunkEq : (0#u64 : Std.U64) =
          if (convQueryTriVec self).unknownBit i.val then 1#u64 else 0#u64 := by
        rw [query_unknownBit_none self hu i.val]
        rfl
      have hrun : extract_bulk_query.TriVec.try_get self i =
          ok (core.result.Result.Ok
            (if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
             else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
             else extract_bulk_query.Ternary.False)) := by
        unfold extract_bulk_query.TriVec.try_get
        rw [if_neg hcond]
        rw [hq]
        simp only [Std.bind_ok]
        rw [vec_index_ok self.ones q hqones]
        simp only [Std.bind_ok]
        rw [hr]
        simp only [Std.bind_ok]
        rw [query_shift_right_eq (self.ones.val[q.val]'hqones) r hrlt]
        simp only [Std.bind_ok]
        change (do
          let ones ← lift (queryBitWord (self.ones.val[q.val]'hqones) r)
          let o ← extract_bulk_query.core.option.Option.as_ref self.unknowns
          let unknowns ←
            extract_bulk_query.core.option.Option.map_or
              extract_bulk_query.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64
              o 0#u64 i
          match ones with
          | 1#uscalar =>
              match unknowns with
              | 0#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.True)
              | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
          | 0#uscalar =>
              match unknowns with
              | 1#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.Unknown)
              | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
          | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)) =
          ok (core.result.Result.Ok
            (if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
             else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
             else extract_bulk_query.Ternary.False))
        simp only [query_option_as_ref_eq, Std.bind_ok]
        unfold extract_bulk_query.core.option.Option.map_or extract_bulk_query.optionMapOr
        simp only [hu]
        simp only [lift, Std.bind_ok]
        change (match onesVal with
          | 1#uscalar =>
              match (0#u64 : Std.U64) with
              | 0#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.True)
              | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
          | 0#uscalar =>
              match (0#u64 : Std.U64) with
              | 1#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.Unknown)
              | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
          | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)) =
          ok (core.result.Result.Ok
            (if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
             else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
             else extract_bulk_query.Ternary.False))
        have hunkf := query_unknownBit_none self hu i.val
        simp only [hunkf, Bool.false_eq_true, ↓reduceIte]
        by_cases hones : (convQueryTriVec self).onesBit i.val = true
        · rw [honesEq, if_pos hones]
          simp only [hones, ↓reduceIte]
          rfl
        · have honesf : (convQueryTriVec self).onesBit i.val = false := by
            cases hb : (convQueryTriVec self).onesBit i.val
            · rfl
            · exact False.elim (hones hb)
          rw [honesEq, if_neg hones]
          simp only [honesf, Bool.false_eq_true, ↓reduceIte]
          rfl
      refine ⟨if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
              else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
              else extract_bulk_query.Ternary.False, hrun, ?_⟩
      show convQueryTernary
          (if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
           else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
           else extract_bulk_query.Ternary.False) = (convQueryTriVec self).get i.val
      rw [query_try_get_match_conv]
      rfl
  | some planes =>
      have hlp : planes.val.length = self.ones.val.length := by
        have h := hinv.2.1
        rw [hu] at h
        exact h
      have hqplanes : q.val < planes.val.length := by
        rw [hlp]
        exact hqones
      let planeW : Std.U64 := planes.val[q.val]'hqplanes
      let uVal : Std.U64 := queryBitWord planeW r
      have hunkbit : planeW.bv.getLsbD r.val =
          (convQueryTriVec self).unknownBit i.val := by
        exact (query_unknownBit_some self planes i q r hu hqv hrv hqplanes).symm
      have hunkEq : uVal =
          if (convQueryTriVec self).unknownBit i.val then 1#u64 else 0#u64 := by
        dsimp only [uVal]
        rw [queryBitWord_eq_if, hunkbit]
      have hcall := try_get_closure_call_index i planes q r hq hqv hr hrv hqplanes
      have hrun : extract_bulk_query.TriVec.try_get self i =
          ok (core.result.Result.Ok
            (if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
             else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
             else extract_bulk_query.Ternary.False)) := by
        unfold extract_bulk_query.TriVec.try_get
        rw [if_neg hcond]
        rw [hq]
        simp only [Std.bind_ok]
        rw [vec_index_ok self.ones q hqones]
        simp only [Std.bind_ok]
        rw [hr]
        simp only [Std.bind_ok]
        rw [query_shift_right_eq (self.ones.val[q.val]'hqones) r hrlt]
        simp only [Std.bind_ok]
        change (do
          let ones ← lift (queryBitWord (self.ones.val[q.val]'hqones) r)
          let o ← extract_bulk_query.core.option.Option.as_ref self.unknowns
          let unknowns ←
            extract_bulk_query.core.option.Option.map_or
              extract_bulk_query.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64
              o 0#u64 i
          match ones with
          | 1#uscalar =>
              match unknowns with
              | 0#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.True)
              | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
          | 0#uscalar =>
              match unknowns with
              | 1#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.Unknown)
              | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
          | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)) =
          ok (core.result.Result.Ok
            (if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
             else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
             else extract_bulk_query.Ternary.False))
        simp only [query_option_as_ref_eq, Std.bind_ok]
        unfold extract_bulk_query.core.option.Option.map_or extract_bulk_query.optionMapOr
        simp only [hu]
        simp only [lift, Std.bind_ok]
        change (do
          let unknowns ←
            extract_bulk_query.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
              i planes
          match onesVal with
          | 1#uscalar =>
              match unknowns with
              | 0#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.True)
              | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
          | 0#uscalar =>
              match unknowns with
              | 1#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.Unknown)
              | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
          | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)) =
          ok (core.result.Result.Ok
            (if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
             else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
             else extract_bulk_query.Ternary.False))
        rw [hcall]
        simp only [Std.bind_ok]
        change (match onesVal with
          | 1#uscalar =>
              match uVal with
              | 0#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.True)
              | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
          | 0#uscalar =>
              match uVal with
              | 1#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.Unknown)
              | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
          | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)) =
          ok (core.result.Result.Ok
            (if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
             else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
             else extract_bulk_query.Ternary.False))
        by_cases hones : (convQueryTriVec self).onesBit i.val = true
        · have hval : onesVal = 1#u64 := by
            rw [honesEq, if_pos hones]
          by_cases hunk : (convQueryTriVec self).unknownBit i.val = true
          · exfalso
            have hdisj := read_inv_disjoint_active self hinv i.val hlt
            rw [hones, hunk] at hdisj
            simp at hdisj
          · have huval : uVal = 0#u64 := by
              rw [hunkEq, if_neg hunk]
            rw [hval, huval]
            simp only [hones, hunk, Bool.false_eq_true, ↓reduceIte]
            rfl
        · have hval : onesVal = 0#u64 := by
            rw [honesEq, if_neg hones]
          by_cases hunk : (convQueryTriVec self).unknownBit i.val = true
          · have huval : uVal = 1#u64 := by
              rw [hunkEq, if_pos hunk]
            rw [hval, huval]
            simp only [hones, hunk, Bool.false_eq_true, ↓reduceIte]
            rfl
          · have huval : uVal = 0#u64 := by
              rw [hunkEq, if_neg hunk]
            rw [hval, huval]
            simp only [hones, hunk, Bool.false_eq_true, ↓reduceIte]
            rfl
      refine ⟨if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
              else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
              else extract_bulk_query.Ternary.False, hrun, ?_⟩
      show convQueryTernary
          (if (convQueryTriVec self).unknownBit i.val then extract_bulk_query.Ternary.Unknown
           else if (convQueryTriVec self).onesBit i.val then extract_bulk_query.Ternary.True
           else extract_bulk_query.Ternary.False) = (convQueryTriVec self).get i.val
      rw [query_try_get_match_conv]
      rfl

theorem try_get_ge_err (self : extract_bulk_query.TriVec) (i : Usize)
    (hge : self.len.val ≤ i.val) :
    extract_bulk_query.TriVec.try_get self i =
      ok (core.result.Result.Err
        (extract_bulk_query.TriVecError.IndexOutOfRange i self.len)) := by
  have hcond : i >= self.len := by
    simp [UScalar.le_equiv, hge]
  unfold extract_bulk_query.TriVec.try_get
  simp [hcond]

theorem try_get_refines (self : extract_bulk_query.TriVec) (i : Usize)
    (hinv : ReadLocalInv self) :
    ∃ out : core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_get self i = ok out ∧
      convQueryResult out = tryGet (convQueryTriVec self).toPacked i.val := by
  by_cases hlt : i.val < self.len.val
  · obtain ⟨t, hrun, hconv⟩ := try_get_lt self i hinv hlt
    refine ⟨core.result.Result.Ok t, hrun, ?_⟩
    dsimp only [convQueryResult]
    have hltp : i.val < (convQueryTriVec self).toPacked.len := by
      simpa [convQueryTriVec, HeapVec.toPacked] using hlt
    rw [tryGet_ok _ _ hltp]
    have hget := HeapVec.toPacked_get (convQueryTriVec self) i.val hlt
    rw [hconv, hget]
  · have hge : self.len.val ≤ i.val := by omega
    refine ⟨core.result.Result.Err
      (extract_bulk_query.TriVecError.IndexOutOfRange i self.len),
      try_get_ge_err self i hge, ?_⟩
    dsimp only [convQueryResult]
    have hgep : (convQueryTriVec self).toPacked.len ≤ i.val := by
      simpa [convQueryTriVec, HeapVec.toPacked] using hge
    rw [tryGet_out_of_range _ _ hgep]
    rfl

theorem get_lt (self : extract_bulk_query.TriVec) (i : Usize)
    (hinv : ReadLocalInv self) (hlt : i.val < self.len.val) :
    ∃ t : extract_bulk_query.Ternary,
      extract_bulk_query.TriVec.get self i = ok t ∧
      convQueryTernary t = (convQueryTriVec self).get i.val := by
  obtain ⟨t, htry, hconv⟩ := try_get_lt self i hinv hlt
  refine ⟨t, ?_, hconv⟩
  unfold extract_bulk_query.TriVec.get
  rw [htry]
  simp only [Std.bind_ok]
  rw [query_unwrap_or_else_ok]

theorem get_ge_panic (self : extract_bulk_query.TriVec) (i : Usize)
    (hge : self.len.val ≤ i.val) :
    extract_bulk_query.TriVec.get self i = fail .panic := by
  have htry := try_get_ge_err self i hge
  unfold extract_bulk_query.TriVec.get
  rw [htry]
  simp only [Std.bind_ok]
  rw [query_unwrap_or_else_err]
  change extract_bulk_query.TriVec.get.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTernary.call_once
      () (extract_bulk_query.TriVecError.IndexOutOfRange i self.len) = fail .panic
  rw [get_closure_call_once_panic]

end ExtractBulkFromQuery
