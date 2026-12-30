import ExtractBulkQueryConcrete
import ExtractBulkShared

namespace ExtractBulkFromQuery

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

def convQueryTernary : extract_bulk_query.Ternary → Ternary
  | .False => .False
  | .Unknown => .Unknown
  | .True => .True

def convQueryError : extract_bulk_query.TriVecError → TriVecError
  | .PlaneTooSmall len need actual => .planeTooSmall len.val need.val actual.val
  | .IndexOutOfRange index len => .indexOutOfRange index.val len.val
  | .WordOutOfRange word words => .wordOutOfRange word.val words.val

def convQueryTriVec (x : extract_bulk_query.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

def convQueryWordSlice (b : extract_bulk_query.TriBit) : WordSlice :=
  { ones := fun j => b.ones.bv.getLsbD j.val,
    unknowns := fun j => b.unknowns.bv.getLsbD j.val }

def ReadLocalInv (self : extract_bulk_query.TriVec) : Prop :=
  self.ones.val.length = wordCount self.len.val ∧
    (match self.unknowns with
      | none => True
      | some planes => planes.val.length = self.ones.val.length) ∧
    (convQueryTriVec self).toPacked.WellFormed

theorem read_inv_wellFormed (self : extract_bulk_query.TriVec)
    (hinv : ReadLocalInv self) :
    (convQueryTriVec self).WellFormed := by
  rcases hinv with ⟨hwords, hunk, _⟩
  constructor
  · dsimp only [convQueryTriVec, HeapVec.WellFormed]
    simp [localWords, hwords]
  · intro p hp
    dsimp only [convQueryTriVec] at hp
    cases hu : self.unknowns with
    | none => simp [hu] at hp
    | some planes =>
        simp [hu] at hp
        subst hp
        have hlp : planes.val.length = self.ones.val.length := by
          have h := hunk
          rw [hu] at h
          exact h
        simp [convQueryTriVec, localWords, hlp, hwords]

theorem read_inv_tail_wellFormed (self : extract_bulk_query.TriVec)
    (hinv : ReadLocalInv self) :
    (convQueryTriVec self).toPacked.WellFormed := hinv.2.2

theorem read_inv_disjoint_active (self : extract_bulk_query.TriVec)
    (hinv : ReadLocalInv self) (i : Nat) (hi : i < self.len.val) :
    (HeapVec.onesBit (convQueryTriVec self) i &&
      HeapVec.unknownBit (convQueryTriVec self) i) = false := by
  have h := hinv.2.2 i
  unfold Packed.WellFormed at h
  simpa only [HeapVec.toPacked, convQueryTriVec, hi, ↓reduceIte] using h

theorem read_inv_of_heap_invariants (self : extract_bulk_query.TriVec)
    (hwf : (convQueryTriVec self).WellFormed)
    (hd : (convQueryTriVec self).Disjoint)
    (_htail : (convQueryTriVec self).TailZero) :
    ReadLocalInv self := by
  rcases hwf with ⟨hones, hunk⟩
  refine ⟨?_, ?_, ?_⟩
  · simpa [convQueryTriVec, localWords] using hones
  · cases hu : self.unknowns with
    | none => trivial
    | some planes =>
        have hp := hunk (localWords planes.val) (by simp [convQueryTriVec, hu])
        have hwords : self.ones.val.length = wordCount self.len.val := by
          simpa [convQueryTriVec, localWords] using hones
        have hplen : planes.val.length = wordCount self.len.val := by
          simpa [localWords, convQueryTriVec] using hp
        simp only [hu]
        rw [hplen, hwords]
  · exact TriPlane.HeapVec.toPacked_wellFormed_of_disjoint (convQueryTriVec self) hd

theorem query_option_as_ref_eq {T : Type _} (o : Option T) :
    extract_bulk_query.core.option.Option.as_ref o = ok o := by
  unfold extract_bulk_query.core.option.Option.as_ref extract_bulk_query.optionAsRef
  rfl

theorem query_option_map_or_none {T U F : Type _}
    (inst : core.ops.function.FnOnce F T U) (d : U) (f : F) :
    extract_bulk_query.core.option.Option.map_or inst (none : Option T) d f = ok d := by
  unfold extract_bulk_query.core.option.Option.map_or extract_bulk_query.optionMapOr
  rfl

theorem query_option_map_or_some {T U F : Type _}
    (inst : core.ops.function.FnOnce F T U) (x : T) (d : U) (f : F) :
    extract_bulk_query.core.option.Option.map_or inst (some x) d f = inst.call_once f x := by
  unfold extract_bulk_query.core.option.Option.map_or extract_bulk_query.optionMapOr
  rfl

theorem query_option_is_none_or_none {T F : Type _}
    (inst : core.ops.function.FnOnce F T Bool) (f : F) :
    extract_bulk_query.core.option.Option.is_none_or inst (none : Option T) f = ok true := by
  unfold extract_bulk_query.core.option.Option.is_none_or extract_bulk_query.optionIsNoneOr
  rfl

theorem query_option_is_none_or_some {T F : Type _}
    (inst : core.ops.function.FnOnce F T Bool) (x : T) (f : F) :
    extract_bulk_query.core.option.Option.is_none_or inst (some x) f = inst.call_once f x := by
  unfold extract_bulk_query.core.option.Option.is_none_or extract_bulk_query.optionIsNoneOr
  rfl

theorem query_unwrap_or_else_ok {T E F : Type _}
    (inst : core.ops.function.FnOnce F E T) (v : T) (f : F) :
    extract_bulk_query.core.result.Result.unwrap_or_else inst
        (core.result.Result.Ok v) f = ok v := by
  unfold extract_bulk_query.core.result.Result.unwrap_or_else extract_bulk_query.resultUnwrapOrElse
  rfl

theorem query_unwrap_or_else_err {T E F : Type _}
    (inst : core.ops.function.FnOnce F E T) (e : E) (f : F) :
    extract_bulk_query.core.result.Result.unwrap_or_else inst
        (core.result.Result.Err e) f = inst.call_once f e := by
  unfold extract_bulk_query.core.result.Result.unwrap_or_else extract_bulk_query.resultUnwrapOrElse
  rfl

theorem from_binary_closure_call_once_panic (e : extract_bulk_query.TriVecError) :
    extract_bulk_query.TriVec.from_binary.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriVec.call_once
        () e = fail .panic := by
  unfold extract_bulk_query.TriVec.from_binary.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriVec.call_once
  simp [core.fmt.rt.Argument.new_display, core.fmt.Arguments.new]
  change Std.bind (ok ()) (fun _ : Unit => Std.bind (ok ()) (fun _ : Unit => fail .panic)) = fail .panic
  rw [Std.bind_ok, Std.bind_ok]

theorem get_closure_call_once_panic (e : extract_bulk_query.TriVecError) :
    extract_bulk_query.TriVec.get.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTernary.call_once
        () e = fail .panic := by
  unfold extract_bulk_query.TriVec.get.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTernary.call_once
  simp [core.fmt.rt.Argument.new_display, core.fmt.Arguments.new]
  change Std.bind (ok ()) (fun _ : Unit => Std.bind (ok ()) (fun _ : Unit => fail .panic)) = fail .panic
  rw [Std.bind_ok, Std.bind_ok]

def queryBitWord (w : Std.U64) (r : Usize) : Std.U64 :=
  UScalar.mk (ty := .U64) ((w.bv >>> r.val) &&& 1#64)

theorem queryBitWord_bv (w : Std.U64) (r : Usize) :
    (queryBitWord w r).bv = (w.bv >>> r.val) &&& 1#64 := rfl

theorem queryBitWord_bv_eq_if (w : Std.U64) (r : Usize) :
    (queryBitWord w r).bv =
      if w.bv.getLsbD r.val then 1#64 else 0#64 := by
  rw [queryBitWord_bv]
  apply BitVec.eq_of_getLsbD_eq
  intro j hj
  by_cases hj0 : j = 0
  · subst j
    by_cases hb : w.bv.getLsbD r.val <;>
      simp [BitVec.getLsbD_and, BitVec.getLsbD_ushiftRight, hb]
  · by_cases hb : w.bv.getLsbD r.val <;>
      simp [BitVec.getLsbD_and, BitVec.getLsbD_ushiftRight, hb, hj0]

theorem queryBitWord_eq_one (w : Std.U64) (r : Usize)
    (h : w.bv.getLsbD r.val = true) :
    queryBitWord w r = 1#u64 := by
  apply UScalar.eq_of_val_eq
  change (queryBitWord w r).bv.toNat = (1#u64).bv.toNat
  rw [queryBitWord_bv_eq_if, h]
  rfl

theorem queryBitWord_eq_zero (w : Std.U64) (r : Usize)
    (h : w.bv.getLsbD r.val = false) :
    queryBitWord w r = 0#u64 := by
  apply UScalar.eq_of_val_eq
  change (queryBitWord w r).bv.toNat = (0#u64).bv.toNat
  rw [queryBitWord_bv_eq_if, h]
  rfl

theorem queryBitWord_eq_if (w : Std.U64) (r : Usize) :
    queryBitWord w r = if w.bv.getLsbD r.val then 1#u64 else 0#u64 := by
  by_cases h : w.bv.getLsbD r.val = true
  · rw [if_pos h]
    exact queryBitWord_eq_one w r h
  · have hf : w.bv.getLsbD r.val = false := by
      cases hb : w.bv.getLsbD r.val <;> simp_all
    rw [if_neg h]
    exact queryBitWord_eq_zero w r hf

theorem query_shift_right_eq (x : Std.U64) (r : Usize) (hr : r.val < 64) :
    x >>> r = ok (UScalar.mk (ty := .U64) (x.bv >>> r.val)) := by
  change UScalar.shiftRight_UScalar x r = ok (UScalar.mk (ty := .U64) (x.bv >>> r.val))
  rw [UScalar.shiftRight_UScalar, UScalar.shiftRight]
  simp [hr]

theorem try_get_closure_call_index (i : Usize)
    (planes : alloc.vec.Vec Std.U64) (q r : Usize)
    (hq : i / 64#usize = ok q) (hqv : q.val = i.val / 64)
    (hr : i % 64#usize = ok r) (hrv : r.val = i.val % 64)
    (hbound : q.val < planes.val.length) :
    extract_bulk_query.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
        i planes = ok (queryBitWord (planes.val[q.val]'hbound) r) := by
  unfold extract_bulk_query.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
  rw [hq]
  simp only [Std.bind_ok]
  rw [vec_index_ok planes q hbound]
  simp only [Std.bind_ok]
  rw [hr]
  simp only [Std.bind_ok]
  have hrlt : r.val < 64 := by
    rw [hrv]
    exact Nat.mod_lt _ (by decide)
  rw [query_shift_right_eq (planes.val[q.val]'hbound) r hrlt]
  simp only [Std.bind_ok]
  apply congrArg ok
  apply UScalar.eq_of_val_eq
  rfl

theorem try_word_closure_call_index (word : Usize)
    (planes : alloc.vec.Vec Std.U64)
    (hbound : word.val < planes.val.length) :
    extract_bulk_query.TriVec.try_word.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
        word planes = ok (planes.val[word.val]'hbound) := by
  unfold extract_bulk_query.TriVec.try_word.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
  rw [vec_index_ok planes word hbound]

theorem is_binary_closure_call_mut
    (c : extract_bulk_query.TriVec.is_binary.closure.closure) (x : Std.U64) :
    extract_bulk_query.TriVec.is_binary.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Bool.call_mut
        c x = ok (decide (x = 0#u64), ()) := by
  unfold extract_bulk_query.TriVec.is_binary.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Bool.call_mut
  rfl

abbrev queryIterZero (s : Slice Std.U64) : core.slice.iter.Iter Std.U64 :=
  { slice := s, i := 0 }

theorem query_sliceIterAllAux_unit_zero
    (inst : core.ops.function.FnMut Unit Std.U64 Bool)
    (hcall : ∀ x, inst.call_mut () x = ok (decide (x = 0#u64), ())) :
    ∀ l : List Std.U64,
      ∃ b : Bool,
        extract_bulk_query.sliceIterAllAux inst l () = ok b ∧
        b = (localWords l).all (fun w => decide (w = 0#64)) :=
  ExtractBulkShared.sliceIterAllAux_unit_zero_generic
    extract_bulk_query.sliceIterAllAux
    (fun _ => rfl)
    (fun _ _ _ => rfl)
    inst hcall

theorem is_binary_closure_slice_all (s : Slice Std.U64) :
    ∃ b : Bool,
      extract_bulk_query.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
          extract_bulk_query.TriVec.is_binary.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Bool
          (queryIterZero s) () = ok (b, queryIterZero s) ∧
      b = (localWords s.val).all (fun w => decide (w = 0#64)) := by
  have hgen := query_sliceIterAllAux_unit_zero
    extract_bulk_query.TriVec.is_binary.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Bool
    (fun x => is_binary_closure_call_mut () x) (s.val.drop 0)
  obtain ⟨b, hb, hbeq⟩ := hgen
  refine ⟨b, ?_, hbeq⟩
  unfold extract_bulk_query.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
  unfold extract_bulk_query.sliceIterAllModel
  change (do
    let b ← extract_bulk_query.sliceIterAllAux
      extract_bulk_query.TriVec.is_binary.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Bool
      (s.val.drop 0) ()
    ok (b, (queryIterZero s))) = ok (b, (queryIterZero s))
  simp only [hb, Std.bind_ok]

end ExtractBulkFromQuery
