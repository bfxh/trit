import ExtractBulkAssignConcrete
import ExtractBulkFromBools
import ExtractBulkShared

namespace ExtractBulkFromAssign

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractBulkProof
open ExtractBulkFromBools
open ExtractPackedProof
open ExtractBulkShared

def convAssignTriVec (x : extract_bulk_assign.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

def AssignLocalInv (self : extract_bulk_assign.TriVec) : Prop :=
  self.ones.val.length = wordCount self.len.val ∧
    match self.unknowns with
    | none => True
    | some planes => planes.val.length = self.ones.val.length

theorem assign_last_mask_refines (len : Usize) :
    ∃ z : U64, extract_bulk_assign.last_mask len = ok z ∧
      z.bv = TriPlane.lastMask len.val := by
  obtain ⟨r, hrem, hrval⟩ := rem64_eq len
  unfold extract_bulk_assign.last_mask
  rw [hrem]
  simp only [Std.bind_ok]
  by_cases h0 : len.val % 64 = 0
  · have hrv : r.val = 0 := by omega
    refine ⟨core.num.U64.MAX, ?_, ?_⟩
    · simp [hrv]
    · rw [lastMask_of_mod_zero h0]
      decide
  · have hrv_ne : r.val ≠ 0 := by omega
    have hrv_lt : r.val < 64 := by omega
    have hshift := shift_one_eq r hrv_lt
    have hvalpow := shiftedOne_val r hrv_lt
    have hge : 1 ≤ (shiftedOne r).val := by rw [hvalpow]; exact Nat.one_le_two_pow
    obtain ⟨z, hsub, hzval⟩ := sub_one_eq_ok (shiftedOne r) hge
    refine ⟨z, ?_, ?_⟩
    · split
      · rename_i hZero
        exact absurd hZero hrv_ne
      · simp only [hshift, Std.bind_ok, hsub]
    · rw [lastMask_of_mod_ne_zero h0]
      apply BitVec.eq_of_toNat_eq
      rw [lastMask_shift_toNat (by omega)]
      change z.val = 2 ^ (len.val % 64) - 1
      rw [hzval, hvalpow, hrval]

theorem assign_mask_of_refines (w len : Usize) (last : U64)
    (hadd : w.val + 1 < 2 ^ UScalarTy.Usize.numBits) :
    ∃ z : U64, extract_bulk_assign.mask_of w len last = ok z ∧
      z.bv = TriPlane.maskOf w.val len.val last.bv := by
  obtain ⟨need, hdiv, hneedval⟩ := ExtractBulkShared.div_ceil64_eq len
  unfold extract_bulk_assign.mask_of
  rw [hdiv]
  simp only [Std.bind_ok]
  have hb : w.val + (1#usize).val < 2 ^ UScalarTy.Usize.numBits := by
    change w.val + 1 < 2 ^ UScalarTy.Usize.numBits
    exact hadd
  have hwadd : w + 1#usize = ok (Usize.ofNatCore (w.val + 1) hb) := by
    have h := UScalar.add_eq_ok w 1#usize hb
    change (w + 1#usize) = ok (Usize.ofNatCore (w.val + 1) hb) at h
    exact h
  rw [hwadd]
  simp only [Std.bind_ok]
  by_cases heq : Usize.ofNatCore (w.val + 1) hb = need
  · refine ⟨last, ?_, ?_⟩
    · simp [heq]
    · have hw : w.val + 1 = wordCount len.val := by
        have hv := congrArg UScalar.val heq
        change w.val + 1 = need.val at hv
        rw [hneedval] at hv
        exact hv
      simp [TriPlane.maskOf, hw]
  · refine ⟨core.num.U64.MAX, ?_, ?_⟩
    · simp [heq]
    · have hw : ¬ (w.val + 1 = wordCount len.val) := by
        intro h
        apply heq
        apply UScalar.eq_of_val_eq
        change w.val + 1 = need.val
        rw [hneedval, h]
      simp [TriPlane.maskOf, hw]
      decide

theorem assign_option_as_ref_eq {T : Type _} (o : Option T) :
    extract_bulk_assign.core.option.Option.as_ref o = ok o := by
  unfold extract_bulk_assign.core.option.Option.as_ref
  unfold extract_bulk_assign.optionAsRef
  rfl

theorem assign_option_map_or_none {T U F : Type _}
    (inst : core.ops.function.FnOnce F T U) (d : U) (f : F) :
    extract_bulk_assign.core.option.Option.map_or inst (none : Option T) d f = ok d := by
  unfold extract_bulk_assign.core.option.Option.map_or
  unfold extract_bulk_assign.optionMapOr
  rfl

theorem assign_option_map_or_some {T U F : Type _}
    (inst : core.ops.function.FnOnce F T U) (x : T) (d : U) (f : F) :
    extract_bulk_assign.core.option.Option.map_or inst (some x) d f = inst.call_once f x := by
  unfold extract_bulk_assign.core.option.Option.map_or
  unfold extract_bulk_assign.optionMapOr
  rfl



theorem and_assign_closure_index (v : alloc.vec.Vec Std.U64) (w : Usize)
    (hw : w.val < v.val.length) :
    extract_bulk_assign.TriVec.and_assign.closure.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64.call_once w v =
      ok v.val[w.val] := by
  unfold extract_bulk_assign.TriVec.and_assign.closure.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64.call_once
  simp only [alloc.vec.Vec.index_slice_index]
  unfold alloc.vec.Vec.index_usize
  have hget : v[w.val]? = some v.val[w.val] := List.getElem?_eq_getElem hw
  simp only [hget]

theorem and_assign_closure1_index (v : alloc.vec.Vec Std.U64) (w : Usize)
    (hw : w.val < v.val.length) :
    extract_bulk_assign.TriVec.and_assign.closure_1.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64.call_once w v =
      ok v.val[w.val] := by
  unfold extract_bulk_assign.TriVec.and_assign.closure_1.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64.call_once
  simp only [alloc.vec.Vec.index_slice_index]
  unfold alloc.vec.Vec.index_usize
  have hget : v[w.val]? = some v.val[w.val] := List.getElem?_eq_getElem hw
  simp only [hget]

theorem or_assign_closure_index (v : alloc.vec.Vec Std.U64) (w : Usize)
    (hw : w.val < v.val.length) :
    extract_bulk_assign.TriVec.or_assign.closure.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64.call_once w v =
      ok v.val[w.val] := by
  unfold extract_bulk_assign.TriVec.or_assign.closure.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64.call_once
  simp only [alloc.vec.Vec.index_slice_index]
  unfold alloc.vec.Vec.index_usize
  have hget : v[w.val]? = some v.val[w.val] := List.getElem?_eq_getElem hw
  simp only [hget]

theorem or_assign_closure1_index (v : alloc.vec.Vec Std.U64) (w : Usize)
    (hw : w.val < v.val.length) :
    extract_bulk_assign.TriVec.or_assign.closure_1.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64.call_once w v =
      ok v.val[w.val] := by
  unfold extract_bulk_assign.TriVec.or_assign.closure_1.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64.call_once
  simp only [alloc.vec.Vec.index_slice_index]
  unfold alloc.vec.Vec.index_usize
  have hget : v[w.val]? = some v.val[w.val] := List.getElem?_eq_getElem hw
  simp only [hget]

theorem check_shape_ok (self other : extract_bulk_assign.TriVec)
    (h : self.len.val = other.len.val) :
    extract_bulk_assign.TriVec.check_shape self other =
      ok (core.result.Result.Ok ()) := by
  unfold extract_bulk_assign.TriVec.check_shape
  have heq : self.len = other.len := UScalar.eq_of_val_eq h
  simp [heq]

theorem check_shape_err (self other : extract_bulk_assign.TriVec)
    (h : self.len.val ≠ other.len.val) :
    extract_bulk_assign.TriVec.check_shape self other =
      ok (core.result.Result.Err { left := self.len, right := other.len }) := by
  unfold extract_bulk_assign.TriVec.check_shape
  have hne : self.len ≠ other.len := by
    intro he
    exact h (congrArg UScalar.val he)
  simp [hne]

theorem branch_ok {T E : Type _} (x : T) :
    core.result.Result.Insts.CoreOpsTry.branch
      (core.result.Result.Ok x : core.result.Result T E) =
    ok (core.ops.control_flow.ControlFlow.Continue x) := rfl

theorem branch_err {T E : Type _} (e : E) :
    core.result.Result.Insts.CoreOpsTry.branch
      (core.result.Result.Err e : core.result.Result T E) =
    ok (core.ops.control_flow.ControlFlow.Break (core.result.Result.Err e)) := rfl

theorem from_residual_err {T E : Type _} (e : E) :
    core.result.Result.Insts.CoreOpsTry_traitFromResidualResult.from_residual
      T (core.convert.FromSame E) (core.result.Result.Err e) =
    ok (core.result.Result.Err e) := by
  unfold core.result.Result.Insts.CoreOpsTry_traitFromResidualResult.from_residual
  simp [core.convert.FromSame, core.convert.FromSame.from]

theorem replace_unknowns_closure_call_mut
    (c : extract_bulk_assign.TriVec.replace_unknowns.closure) (x : Std.U64) :
    extract_bulk_assign.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut c x =
      ok (decide (x = 0#u64), ()) := by
  unfold extract_bulk_assign.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut
  rfl

abbrev iterZero (s : Slice Std.U64) : core.slice.iter.Iter Std.U64 :=
  { slice := s, i := 0 }

theorem sliceIterAllAux_unit_zero (inst : core.ops.function.FnMut Unit Std.U64 Bool)
    (hcall : ∀ x, inst.call_mut () x = ok (decide (x = 0#u64), ())) :
    ∀ l : List Std.U64,
      ∃ b : Bool,
        extract_bulk_assign.sliceIterAllAux inst l () = ok b ∧
        b = (localWords l).all (fun w => decide (w = 0#64)) :=
  ExtractBulkShared.sliceIterAllAux_unit_zero_generic
    extract_bulk_assign.sliceIterAllAux
    (fun _ => rfl)
    (fun _ _ _ => rfl)
    inst hcall

theorem replace_unknowns_model (self : extract_bulk_assign.TriVec) (planes : alloc.vec.Vec Std.U64) :
    ∃ self1 : extract_bulk_assign.TriVec,
      extract_bulk_assign.TriVec.replace_unknowns self planes = ok self1 ∧
      convAssignTriVec self1 =
        { convAssignTriVec self with
          unknowns := HeapVec.replaceUnknowns (some (localWords planes.val)) } := by
  let s : Slice Std.U64 := alloc.vec.Vec.deref planes
  have hgen := sliceIterAllAux_unit_zero
    extract_bulk_assign.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
    (fun x => replace_unknowns_closure_call_mut () x) (s.val.drop 0)
  obtain ⟨b, hb, hbeq⟩ := hgen
  have hand : extract_bulk_assign.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
      extract_bulk_assign.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
      (iterZero s) () = ok (b, iterZero s) := by
    unfold extract_bulk_assign.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
    unfold extract_bulk_assign.sliceIterAllModel
    change (do
      let b ← extract_bulk_assign.sliceIterAllAux
        extract_bulk_assign.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
        (s.val.drop 0) ()
      ok (b, (iterZero s))) = ok (b, (iterZero s))
    simp only [hb, Std.bind_ok]
  have hmodel : extract_bulk_assign.TriVec.replace_unknowns self planes =
      ok ({ self with unknowns := (if b then none else some planes) }) := by
    unfold extract_bulk_assign.TriVec.replace_unknowns
    change (do
      let i ← core.slice.Slice.iter (alloc.vec.Vec.deref planes)
      let (b1, _) ←
        extract_bulk_assign.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
          extract_bulk_assign.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
          i ()
      if b1 then ok { self with unknowns := none }
      else ok { self with unknowns := some planes }) =
      ok ({ self with unknowns := (if b then none else some planes) })
    have hiter : core.slice.Slice.iter s = ok (iterZero s) := rfl
    change (do
      let i ← core.slice.Slice.iter s
      let (b1, _) ←
        extract_bulk_assign.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
          extract_bulk_assign.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
          i ()
      if b1 then ok { self with unknowns := none }
      else ok { self with unknowns := some planes }) =
      ok ({ self with unknowns := (if b then none else some planes) })
    rw [hiter]
    simp only [Std.bind_ok]
    rw [hand]
    simp only [Std.bind_ok]
    cases b with
    | false => rfl
    | true => rfl
  refine ⟨{ self with unknowns := (if b then none else some planes) }, hmodel, ?_⟩
  have hall : (localWords planes.val).all (fun w => w == 0#64) =
      (localWords planes.val).all (fun w => decide (w = 0#64)) := by
    induction (localWords planes.val) with
    | nil => rfl
    | cons w ws ih =>
        have hw : (w == 0#64) = decide (w = 0#64) := by
          by_cases h : w = 0#64 <;> simp [h]
        simp only [List.all, hw, ih]
  have hbeq' : b = (localWords planes.val).all (fun w => decide (w = 0#64)) := by
    simpa [s, alloc.vec.Vec.deref, alloc.vec.Vec.val, Slice.from_val] using hbeq
  simp only [convAssignTriVec]
  rw [HeapVec.mk.injEq]
  refine ⟨rfl, rfl, ?_⟩
  cases b with
  | false =>
      have hallfalse : (localWords planes.val).all (fun w => w == 0#64) = false := by
        rw [hall, hbeq']
      rw [HeapVec.replaceUnknowns]
      simp [hallfalse]
  | true =>
      have halltrue : (localWords planes.val).all (fun w => w == 0#64) = true := by
        rw [hall, hbeq']
      rw [HeapVec.replaceUnknowns]
      simp [halltrue]


def optionIndexWord (o : Option (alloc.vec.Vec Std.U64)) (w : Usize) : Std.U64 :=
  match o with
  | none => 0#u64
  | some p => p.val.getD w.val 0#u64

theorem option_pair_cont {α F1 F2 : Type _}
    (inst1 : core.ops.function.FnOnce F1 (alloc.vec.Vec Std.U64) Std.U64)
    (inst2 : core.ops.function.FnOnce F2 (alloc.vec.Vec Std.U64) Std.U64)
    (f1 : F1) (f2 : F2)
    (o1 o2 : Option (alloc.vec.Vec Std.U64)) (w : Usize)
    (hb1 : ∀ p, o1 = some p → w.val < p.val.length)
    (hb2 : ∀ p, o2 = some p → w.val < p.val.length)
    (h1 : ∀ p (h : o1 = some p) (hb : w.val < p.val.length),
      inst1.call_once f1 p = ok (List.get p.val ⟨w.val, hb⟩))
    (h2 : ∀ p (h : o2 = some p) (hb : w.val < p.val.length),
      inst2.call_once f2 p = ok (List.get p.val ⟨w.val, hb⟩))
    (k : Std.U64 → Std.U64 → Result α) :
    (do
      let a ← extract_bulk_assign.core.option.Option.as_ref o1
      let x1 ← extract_bulk_assign.core.option.Option.map_or inst1 a 0#u64 f1
      let b ← extract_bulk_assign.core.option.Option.as_ref o2
      let x2 ← extract_bulk_assign.core.option.Option.map_or inst2 b 0#u64 f2
      k x1 x2) =
    k (optionIndexWord o1 w) (optionIndexWord o2 w) := by
  unfold extract_bulk_assign.core.option.Option.as_ref
  unfold extract_bulk_assign.optionAsRef
  unfold extract_bulk_assign.core.option.Option.map_or
  unfold extract_bulk_assign.optionMapOr
  simp only [Std.bind_ok]
  cases o1 with
  | none =>
      cases o2 with
      | none => simp [optionIndexWord]
      | some p2 =>
          have hb := hb2 p2 rfl
          have hc := h2 p2 rfl hb
          have hget : p2.val.getD w.val 0#u64 = List.get p2.val ⟨w.val, hb⟩ :=
            List.getD_eq_getElem p2.val 0#u64 hb
          simp only [hc, Std.bind_ok, optionIndexWord]
          rw [← hget]
  | some p1 =>
      cases o2 with
      | none =>
          have hb := hb1 p1 rfl
          have hc := h1 p1 rfl hb
          have hget : p1.val.getD w.val 0#u64 = List.get p1.val ⟨w.val, hb⟩ :=
            List.getD_eq_getElem p1.val 0#u64 hb
          simp only [hc, Std.bind_ok, optionIndexWord]
          rw [← hget]
      | some p2 =>
          have hb1' := hb1 p1 rfl
          have hb2' := hb2 p2 rfl
          have hc1 := h1 p1 rfl hb1'
          have hc2 := h2 p2 rfl hb2'
          have hget1 : p1.val.getD w.val 0#u64 = List.get p1.val ⟨w.val, hb1'⟩ :=
            List.getD_eq_getElem p1.val 0#u64 hb1'
          have hget2 : p2.val.getD w.val 0#u64 = List.get p2.val ⟨w.val, hb2'⟩ :=
            List.getD_eq_getElem p2.val 0#u64 hb2'
          simp only [hc1, hc2, Std.bind_ok, optionIndexWord]
          rw [← hget1, ← hget2]

def optionLocalWords (o : Option (alloc.vec.Vec Std.U64)) : Option WordVec :=
  match o with
  | none => none
  | some p => some (localWords p.val)

theorem optionIndexWord_bv (o : Option (alloc.vec.Vec Std.U64)) (w : Usize)
    (hbound : ∀ p, o = some p → w.val < p.val.length) :
    (optionIndexWord o w).bv =
      HeapVec.optionWordAt (optionLocalWords o) w.val := by
  cases o with
  | none => rfl
  | some p =>
      have hb := hbound p rfl
      have hget : p.val.getD w.val 0#u64 = List.get p.val ⟨w.val, hb⟩ :=
        List.getD_eq_getElem p.val 0#u64 hb
      change (p.val.getD w.val 0#u64).bv = heapWordAt (localWords p.val) w.val
      rw [hget]
      exact word_bv_eq_heapWordAt p w hb

abbrev AssignState :=
  (core.ops.range.Range Usize) × (alloc.vec.Vec Std.U64) ×
    extract_bulk_assign.Algebra × (Option (alloc.vec.Vec Std.U64))
abbrev AssignOutcome := (alloc.vec.Vec Std.U64) × (Option (alloc.vec.Vec Std.U64))

theorem finish_step (v : alloc.vec.Vec Std.U64) (w : Usize)
    (hw : w.val < v.val.length)
    (nu : Option (alloc.vec.Vec Std.U64)) (outWord outUnknown : Std.U64)
    (iter1 : core.ops.range.Range Usize) (alg' : extract_bulk_assign.Algebra)
    (hpush : ∀ planes, nu = some planes → planes.val.length < Usize.max) :
    ∃ v1 nu1,
      (do
        let (_, index_mut_back) ←
          alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v w
        match nu with
        | none =>
            let v1 := index_mut_back outWord
            ok (ControlFlow.cont (iter1, v1, alg', none) : ControlFlow AssignState AssignOutcome)
        | some planes =>
            let planes1 ← alloc.vec.Vec.push planes outUnknown
            let v1 := index_mut_back outWord
            ok (ControlFlow.cont (iter1, v1, alg', some planes1) : ControlFlow AssignState AssignOutcome)) =
        (ok (ControlFlow.cont (iter1, v1, alg', nu1) : ControlFlow AssignState AssignOutcome) :
          Result (ControlFlow AssignState AssignOutcome)) ∧
      v1.val = v.val.set w.val outWord ∧
      (match nu, nu1 with
       | none, none => True
       | some planes, some planes1 => planes1.val = planes.val ++ [outUnknown]
       | _, _ => False) := by
  obtain ⟨old, back, hindex, hx, hback⟩ := vec_index_mut_eq v w hw
  cases nu with
  | none =>
      refine ⟨back outWord, none, ?_, ?_, ?_⟩
      · rw [hindex]
        simp only [Std.bind_ok]
        rfl
      · rw [hback]
      · trivial
  | some planes =>
      obtain ⟨planes1, hpushrun, hplanes1val⟩ :=
        vec_push_ok planes outUnknown (hpush planes rfl)
      refine ⟨back outWord, some planes1, ?_, ?_, ?_⟩
      · rw [hindex]
        simp only [Std.bind_ok]
        rw [hpushrun]
        simp only [Std.bind_ok]
        rfl
      · rw [hback]
      · simp [hplanes1val]


theorem finish_step_none (v : alloc.vec.Vec Std.U64) (w : Usize)
    (hw : w.val < v.val.length) (outWord : Std.U64)
    (iter1 : core.ops.range.Range Usize) (alg' : extract_bulk_assign.Algebra) :
    ∃ v1 : alloc.vec.Vec Std.U64,
      (do
        let (_, index_mut_back) ←
          alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v w
        ok (ControlFlow.cont (iter1, index_mut_back outWord, alg', none) :
          ControlFlow AssignState AssignOutcome)) =
        (ok (ControlFlow.cont (iter1, v1, alg', none) : ControlFlow AssignState AssignOutcome) :
          Result (ControlFlow AssignState AssignOutcome)) ∧
      v1.val = v.val.set w.val outWord := by
  obtain ⟨old, back, hindex, hx, hback⟩ := vec_index_mut_eq v w hw
  refine ⟨back outWord, ?_, ?_⟩
  · rw [hindex]
    simp only [Std.bind_ok]
    rfl
  · rw [hback]

theorem finish_step_some (v : alloc.vec.Vec Std.U64) (w : Usize)
    (hw : w.val < v.val.length)
    (planes : alloc.vec.Vec Std.U64) (outWord outUnknown : Std.U64)
    (hpush : planes.val.length < Usize.max)
    (iter1 : core.ops.range.Range Usize) (alg' : extract_bulk_assign.Algebra) :
    ∃ (v1 planes1 : alloc.vec.Vec Std.U64),
      (do
        let (_, index_mut_back) ←
          alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v w
        let planes1 ← alloc.vec.Vec.push planes outUnknown
        ok (ControlFlow.cont (iter1, index_mut_back outWord, alg', some planes1) :
          ControlFlow AssignState AssignOutcome)) =
        (ok (ControlFlow.cont (iter1, v1, alg', some planes1) : ControlFlow AssignState AssignOutcome) :
          Result (ControlFlow AssignState AssignOutcome)) ∧
      v1.val = v.val.set w.val outWord ∧
      planes1.val = planes.val ++ [outUnknown] := by
  obtain ⟨old, back, hindex, hx, hback⟩ := vec_index_mut_eq v w hw
  obtain ⟨planes1, hpushrun, hplanes1val⟩ := vec_push_ok planes outUnknown hpush
  refine ⟨back outWord, planes1, ?_, ?_, hplanes1val⟩
  · rw [hindex]
    simp only [Std.bind_ok]
    rw [hpushrun]
    simp only [Std.bind_ok]
    rfl
  · rw [hback]


theorem U64.bv_and_eq (x y : Std.U64) :
    U64.bv (x &&& y) = U64.bv x &&& U64.bv y := UScalar.bv_and x y

theorem U64.bv_or_eq (x y : Std.U64) :
    U64.bv (x ||| y) = U64.bv x ||| U64.bv y := UScalar.bv_or x y

theorem U64.bv_not_eq (x : Std.U64) :
    U64.bv (~~~x) = ~~~ (U64.bv x) := UScalar.bv_not x

def andOnesOut (alg : extract_bulk_assign.Algebra) (a b : HeapVec) (w : Nat) : Word64 :=
  match alg with
  | .Kleene => HeapVec.andKOnesWord a b w
  | .Lukasiewicz => HeapVec.andKOnesWord a b w
  | .Bochvar => HeapVec.b3AndOnesWord a b w

def andUnknownOut (alg : extract_bulk_assign.Algebra) (a b : HeapVec) (w : Nat) : Word64 :=
  match alg with
  | .Kleene => HeapVec.andKUnknownWord a b w
  | .Lukasiewicz => HeapVec.andKUnknownWord a b w
  | .Bochvar => HeapVec.b3UnknownWord a b w

def orOnesOut (alg : extract_bulk_assign.Algebra) (a b : HeapVec) (w : Nat) : Word64 :=
  match alg with
  | .Kleene => HeapVec.orKOnesWord a b w
  | .Lukasiewicz => HeapVec.orKOnesWord a b w
  | .Bochvar => HeapVec.b3OrOnesWord a b w

def orUnknownOut (alg : extract_bulk_assign.Algebra) (a b : HeapVec) (w : Nat) : Word64 :=
  match alg with
  | .Kleene => HeapVec.orKUnknownWord a b w
  | .Lukasiewicz => HeapVec.orKUnknownWord a b w
  | .Bochvar => HeapVec.b3UnknownWord a b w

def NuPushSpec (formalUnknown : Word64) (nu nu1 : Option (alloc.vec.Vec Std.U64))
    (outUnknown : Std.U64) : Prop :=
  match nu, nu1 with
  | none, none => True
  | some planes, some planes1 =>
      planes1.val = planes.val ++ [outUnknown] ∧ outUnknown.bv = formalUnknown
  | _, _ => False


def convAssignAlgebra : extract_bulk_assign.Algebra → TriPlane.HeapVec.Algebra
  | .Kleene => .Kleene
  | .Lukasiewicz => .Lukasiewicz
  | .Bochvar => .Bochvar

def convAssignShapeError (e : extract_bulk_assign.ShapeError) : TriPlane.ShapeError :=
  { left := e.left.val, right := e.right.val }

theorem andOnesOut_binary (alg : extract_bulk_assign.Algebra) (a b : HeapVec)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) (w : Nat) :
    andOnesOut alg a b w = HeapVec.binaryAndWord a b w := by
  cases alg with
  | Kleene =>
      simp [andOnesOut, HeapVec.andKOnesWord, HeapVec.maskWordAt, HeapVec.binaryAndWord]
  | Lukasiewicz =>
      simp [andOnesOut, HeapVec.andKOnesWord, HeapVec.maskWordAt, HeapVec.binaryAndWord]
  | Bochvar =>
      simp only [andOnesOut, HeapVec.b3AndOnesWord, HeapVec.b3UnknownWord,
        HeapVec.optionWordAt, HeapVec.maskWordAt, HeapVec.binaryAndWord, hna, hnb]
      change (((heapWordAt a.ones w &&& heapWordAt b.ones w) &&&
          ~~~(((0#64 : Word64) ||| (0#64 : Word64)) &&&
            maskOf w a.len (lastMask a.len))) &&&
          maskOf w a.len (lastMask a.len)) =
        (heapWordAt a.ones w &&& heapWordAt b.ones w) &&&
          maskOf w a.len (lastMask a.len)
      simp only [BitVec.or_zero, BitVec.zero_and, BitVec.not_zero, BitVec.and_allOnes]

theorem orOnesOut_binary (alg : extract_bulk_assign.Algebra) (a b : HeapVec)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) (w : Nat) :
    orOnesOut alg a b w = HeapVec.binaryOrWord a b w := by
  cases alg with
  | Kleene =>
      simp [orOnesOut, HeapVec.orKOnesWord, HeapVec.maskWordAt, HeapVec.binaryOrWord]
  | Lukasiewicz =>
      simp [orOnesOut, HeapVec.orKOnesWord, HeapVec.maskWordAt, HeapVec.binaryOrWord]
  | Bochvar =>
      simp only [orOnesOut, HeapVec.b3OrOnesWord, HeapVec.b3UnknownWord,
        HeapVec.optionWordAt, HeapVec.maskWordAt, HeapVec.binaryOrWord, hna, hnb]
      change (((heapWordAt a.ones w ||| heapWordAt b.ones w) &&&
          ~~~(((0#64 : Word64) ||| (0#64 : Word64)) &&&
            maskOf w a.len (lastMask a.len))) &&&
          maskOf w a.len (lastMask a.len)) =
        (heapWordAt a.ones w ||| heapWordAt b.ones w) &&&
          maskOf w a.len (lastMask a.len)
      simp only [BitVec.or_zero, BitVec.zero_and, BitVec.not_zero, BitVec.and_allOnes]

end ExtractBulkFromAssign
