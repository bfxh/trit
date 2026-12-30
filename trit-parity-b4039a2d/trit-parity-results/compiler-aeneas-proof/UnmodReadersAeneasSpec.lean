import UnmodReadersAeneas.Funs

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 10000000
set_option maxRecDepth 8192

open Aeneas Aeneas.Std Result ControlFlow Error

namespace UnmodReadersSpec
/-- Bit value after shifting right by `sh` and masking with `1` (`(w >>> sh) & 1` as `U64`). -/
def wordShiftBit (w : Std.U64) (sh : Nat) : Std.U64 :=
  (⟨w.bv.ushiftRight sh⟩ : Std.U64) &&& (1#u64)

/-- `(onesBit, unknownsBit)` `Ternary` decision table from `bulk.rs:228-231`:
`(1,0) => True`, `(0,1) => Unknown`, otherwise `False` (written via `U64` equality). -/
def specTernaryU (ob xb : Std.U64) : trit_core.value.Ternary :=
  match ob with
  | 1#64#uscalar => match xb with
    | 0#64#uscalar => .True
    | _ => .False
  | 0#64#uscalar => match xb with
    | 1#64#uscalar => .Unknown
    | _ => .False
  | _ => .False


theorem h64pow : 64 < 2^System.Platform.numBits := by
  rcases System.Platform.numBits_eq with h | h <;> simp only [h] <;> decide

theorem u64_numBits_val : UScalarTy.U64.numBits = 64 := by rfl

theorem usize64_bv_toNat : (64#usize).bv.toNat = 64 := by
  have h : (64#usize : Std.Usize).val = 64 := by decide
  exact h

theorem u64_bv64_nonzero : (64#usize).bv ≠ (0 : BitVec System.Platform.numBits) := by
  intro hcon
  have h := congrArg BitVec.toNat hcon
  rw [usize64_bv_toNat] at h
  have hz : (0 : BitVec System.Platform.numBits).toNat = 0 := rfl
  rw [hz] at h
  omega

theorem u64zero_val : (0#u64 : Std.U64).val = 0 := by decide
theorem u64one_val : (1#u64).val = 1 := by decide

theorem u64_eq_zero_iff (x : Std.U64) : (x = (0#u64 : Std.U64)) ↔ x.val = 0 := by
  constructor
  · intro h; rw [h]; exact u64zero_val
  · intro h; apply UScalar.val_eq_imp; rw [h]; exact u64zero_val.symm

theorem u64_eq_one_iff (x : Std.U64) : (x = (1#u64 : Std.U64)) ↔ x.val = 1 := by
  constructor
  · intro h; rw [h]; exact u64one_val
  · intro h; apply UScalar.val_eq_imp; rw [h]; exact u64one_val.symm

theorem usize_eq_zero_iff (x : Std.Usize) : (x = (0#usize : Std.Usize)) ↔ x.val = 0 := by
  constructor
  · intro h; rw [h]; exact (by decide : (0#usize : Std.Usize).val = 0)
  · intro h; apply UScalar.val_eq_imp; rw [h]; exact (by decide : (0#usize : Std.Usize).val = 0).symm

theorem len_eq (self : trit_core.bulk.TriVec) :
    trit_core.bulk.TriVec.impl.len self = ok self.len := by
  unfold trit_core.bulk.TriVec.impl.len
  rfl

theorem is_empty_eq (self : trit_core.bulk.TriVec) :
    trit_core.bulk.TriVec.is_empty self = ok (decide (self.len.val = 0)) := by
  unfold trit_core.bulk.TriVec.is_empty
  congr 1
  exact Bool.eq_iff_iff.mpr (by simpa using usize_eq_zero_iff self.len)

theorem words_eq (self : trit_core.bulk.TriVec) :
    ∃ r : Std.Usize, trit_core.bulk.TriVec.words self = ok r ∧ r.val = self.ones.val.length := by
  refine ⟨alloc.vec.Vec.len self.ones, ?_, ?_⟩
  · unfold trit_core.bulk.TriVec.words
    rfl
  · simp only [alloc.vec.Vec.len_val]

theorem try_get_oob (self : trit_core.bulk.TriVec) (i : Std.Usize) (hi : i.val ≥ self.len.val) :
    trit_core.bulk.TriVec.try_get self i =
      ok (core.result.Result.Err (trit_core.bulk.TriVecError.IndexOutOfRange i self.len)) := by
  unfold trit_core.bulk.TriVec.try_get
  have hle : self.len.val ≤ i.val := by omega
  simp only [GE.ge, UScalar.le_equiv, hle, ite_true]

theorem usize_div64_ok (i : Std.Usize) :
    ∃ d : Std.Usize, (i / 64#usize) = ok d ∧ d.val = i.val / 64 := by
  have hbne : ((64#usize).bv != (0 : BitVec System.Platform.numBits)) = true := by
    simp only [bne_iff_ne]
    exact u64_bv64_nonzero
  refine ⟨⟨i.bv.udiv (64#usize).bv⟩, ?_, ?_⟩
  · rw [show (i / 64#usize) = UScalar.div i (64#usize) from rfl]
    simp only [UScalar.div, hbne, ite_true]
  · simp only [UScalar.val]
    exact (BitVec.toNat_udiv (x := i.bv) (y := (64#usize).bv)).trans (by rw [usize64_bv_toNat])

theorem usize_rem64_ok (i : Std.Usize) :
    ∃ r : Std.Usize, (i % 64#usize) = ok r ∧ r.val = i.val % 64 := by
  have h64v : (64#usize).val = 64 := usize64_bv_toNat
  have hbne : ((64#usize).val != 0) = true := by
    rw [h64v]
    decide
  refine ⟨⟨i.bv.umod (64#usize).bv⟩, ?_, ?_⟩
  · rw [show (i % 64#usize) = UScalar.rem i (64#usize) from rfl]
    simp only [UScalar.rem, hbne, ite_true]
  · simp only [UScalar.val]
    exact (BitVec.toNat_umod (x := i.bv) (y := (64#usize).bv)).trans (by rw [usize64_bv_toNat])

theorem u64_shr_ok {tys : UScalarTy} (w : Std.U64) (s : UScalar tys) (hs : s.val < UScalarTy.U64.numBits) :
    (w >>> s) = ok (⟨w.bv.ushiftRight s.val⟩ : Std.U64) := by
  rw [show (w >>> s) = UScalar.shiftRight_UScalar w s from rfl]
  simp only [UScalar.shiftRight_UScalar, UScalar.shiftRight, hs, ite_true]

theorem vec_index_u64_ok (v : alloc.vec.Vec Std.U64) (i : Std.Usize) (h : i.val < v.val.length) :
    alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64) v i = ok v.val[i.val] := by
  grind [alloc.vec.Vec.index, alloc.vec.Vec.val, Slice.val, Slice.index_usize]

theorem as_ref_eq (o : Option (alloc.vec.Vec Std.U64)) : core.option.Option.as_ref o = ok o := by
  unfold core.option.Option.as_ref
  rfl

theorem try_get_unk_closure_ok (uxs : alloc.vec.Vec Std.U64) (i : Std.Usize)
    (hi : (i.val / 64) < uxs.val.length) :
    trit_core.bulk.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
        i uxs = ok (wordShiftBit uxs.val[i.val / 64] (i.val % 64)) := by
  obtain ⟨d, hd_eq, hd_val⟩ := usize_div64_ok i
  obtain ⟨r64, hr_eq, hr_val⟩ := usize_rem64_ok i
  have hdn : d.val < uxs.val.length := by rw [hd_val]; exact hi
  have hidx : alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64) uxs d =
      ok uxs.val[d.val] := vec_index_u64_ok uxs d hdn
  have hmodlt : (i.val % 64) < UScalarTy.U64.numBits := by
    have hm := Nat.mod_lt i.val (by decide : 64 > 0)
    rw [u64_numBits_val]
    omega
  have hr_u64 : r64.val < UScalarTy.U64.numBits := by rw [hr_val]; exact hmodlt
  have hshr := u64_shr_ok uxs.val[d.val] r64 hr_u64
  unfold trit_core.bulk.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
  simp only [hd_eq, Aeneas.Std.bind_ok, hidx, hr_eq, hshr, wordShiftBit]
  simp [hd_val, hr_val]

/-- `unknowns` bit value used by `try_get` (`0` default word when `None`, else shifted `uxs[idx] & 1`). -/
def unkBitAt (uo : Option (alloc.vec.Vec Std.U64)) (idx : Nat) (sh : Nat) : Std.U64 :=
  match uo with
  | none => (0#u64 : Std.U64)
  | some uxs => wordShiftBit (uxs.val.getD idx (0#u64)) sh

/-- Pure bridge between the Aeneas nested literal `match` on `(ones, unknowns)` and `specTernaryU`. -/
theorem spec_ternary_match_eq (ones unknowns : Std.U64) :
    ((match ones with
     | 1#64#uscalar => match unknowns with
       | 0#64#uscalar => ok (core.result.Result.Ok trit_core.value.Ternary.True)
       | _ => ok (core.result.Result.Ok trit_core.value.Ternary.False)
     | 0#64#uscalar => match unknowns with
       | 1#64#uscalar => ok (core.result.Result.Ok trit_core.value.Ternary.Unknown)
       | _ => ok (core.result.Result.Ok trit_core.value.Ternary.False)
     | _ => ok (core.result.Result.Ok trit_core.value.Ternary.False)) :
      Result (core.result.Result trit_core.value.Ternary trit_core.bulk.TriVecError)) =
    ok (core.result.Result.Ok (specTernaryU ones unknowns)) := by
  obtain ⟨obv⟩ := ones
  obtain ⟨xbv⟩ := unknowns
  unfold specTernaryU
  repeat' (first | rfl | (split <;> (try simp_all)))

/-- Unmodified Aeneas-generated `try_get` exact functional specification for in-bounds `i`:
returns `Ok` of the `(onesBit, unknownsBit)` decision table applied to `(ones[idx] >>> (i%64)) & 1`
and `unknowns` bit (`0` when `unknowns = None`, else `(uxs[idx] >>> (i%64)) & 1`). -/
theorem try_get_inbounds (self : trit_core.bulk.TriVec) (i : Std.Usize)
    (hi : i.val < self.len.val)
    (hones : (i.val / 64) < self.ones.val.length)
    (hunk : ∀ uxs, self.unknowns = some uxs → (i.val / 64) < uxs.val.length) :
    trit_core.bulk.TriVec.try_get self i =
      ok (core.result.Result.Ok
        (specTernaryU
          (wordShiftBit (self.ones.val.getD (i.val / 64) (0#u64)) (i.val % 64))
          (unkBitAt self.unknowns (i.val / 64) (i.val % 64)))) := by
  obtain ⟨d, hd_eq, hd_val⟩ := usize_div64_ok i
  obtain ⟨r64, hr_eq, hr_val⟩ := usize_rem64_ok i
  have hdn : d.val < self.ones.val.length := by rw [hd_val]; exact hones
  have hidx1 : alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64) self.ones d =
      ok self.ones.val[d.val] := vec_index_u64_ok self.ones d hdn
  have hmodlt : (i.val % 64) < UScalarTy.U64.numBits := by
    have hm := Nat.mod_lt i.val (by decide : 64 > 0)
    rw [u64_numBits_val]
    omega
  have hr_u64 : r64.val < UScalarTy.U64.numBits := by rw [hr_val]; exact hmodlt
  have hshr1 := u64_shr_ok self.ones.val[d.val] r64 hr_u64
  have hle : ¬ (self.len.val ≤ i.val) := by omega
  have hgD1 : List.getD self.ones.val (i.val / 64) (0#u64) = self.ones.val[i.val / 64] := by
    simp [List.getD_eq_getElem, hones]
  unfold trit_core.bulk.TriVec.try_get
  cases hu : self.unknowns with
  | none =>
      have hm : core.option.Option.map_or
          trit_core.bulk.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64
          none 0#u64 i = ok (0#u64 : Std.U64) := by
        unfold core.option.Option.map_or
        rfl
      simp only [GE.ge, UScalar.le_equiv, hle, ite_false, hd_eq, Aeneas.Std.bind_ok, hidx1, hr_eq, hshr1,
        lift, hu, as_ref_eq, hm, hgD1, unkBitAt]
      simp only [wordShiftBit, hd_val, hr_val]
      convert spec_ternary_match_eq _ _ using 3 <;> simp_all [hd_val, hr_val]
  | some uxs =>
      have huLen : (i.val / 64) < uxs.val.length := hunk uxs hu
      have hm : core.option.Option.map_or
          trit_core.bulk.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64
          (some uxs) 0#u64 i = ok (wordShiftBit uxs.val[i.val / 64] (i.val % 64)) := by
        unfold core.option.Option.map_or
        exact try_get_unk_closure_ok uxs i huLen
      have hgD2 : List.getD uxs.val (i.val / 64) (0#u64) = uxs.val[i.val / 64] := by
        simp [List.getD_eq_getElem, huLen]
      simp only [GE.ge, UScalar.le_equiv, hle, ite_false, hd_eq, Aeneas.Std.bind_ok, hidx1, hr_eq, hshr1,
        lift, hu, as_ref_eq, hm, hgD1, unkBitAt, hgD2, hr_val, wordShiftBit]
      convert spec_ternary_match_eq _ _ using 3 <;> simp_all [hd_val, hr_val]

end UnmodReadersSpec
