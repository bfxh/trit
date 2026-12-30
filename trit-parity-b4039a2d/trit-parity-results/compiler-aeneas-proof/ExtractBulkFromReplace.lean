import ExtractBulkReplaceConcrete
import ExtractBulkFromBools
import ExtractBulkShared

namespace ExtractBulkFromReplace

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractBulkProof
open ExtractBulkFromBools
open ExtractPackedProof
open ExtractBulkShared

def convReplaceTriVec (x : extract_bulk_replace.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

theorem replace_unknowns_closure_call_mut
    (c : extract_bulk_replace.TriVec.replace_unknowns.closure) (x : Std.U64) :
    extract_bulk_replace.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut c x =
      ok (decide (x = 0#u64), ()) := by
  unfold extract_bulk_replace.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut
  rfl

abbrev iterZero (s : Slice Std.U64) : core.slice.iter.Iter Std.U64 :=
  { slice := s, i := 0 }

theorem sliceIterAllAux_unit_zero (inst : core.ops.function.FnMut Unit Std.U64 Bool)
    (hcall : ∀ x, inst.call_mut () x = ok (decide (x = 0#u64), ())) :
    ∀ l : List Std.U64,
      ∃ b : Bool,
        extract_bulk_replace.sliceIterAllAux inst l () = ok b ∧
        b = (localWords l).all (fun w => decide (w = 0#64)) :=
  ExtractBulkShared.sliceIterAllAux_unit_zero_generic
    extract_bulk_replace.sliceIterAllAux
    (fun _ => rfl)
    (fun _ _ _ => rfl)
    inst hcall

theorem replace_unknowns_model (self : extract_bulk_replace.TriVec)
    (planes : alloc.vec.Vec Std.U64) :
    ∃ self1 : extract_bulk_replace.TriVec,
      extract_bulk_replace.TriVec.replace_unknowns self planes = ok self1 ∧
      self1.len = self.len ∧ self1.ones = self.ones ∧
      convReplaceTriVec self1 =
        { convReplaceTriVec self with
          unknowns := HeapVec.replaceUnknowns (some (localWords planes.val)) } := by
  let s : Slice Std.U64 := alloc.vec.Vec.deref planes
  have hgen := sliceIterAllAux_unit_zero
    extract_bulk_replace.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
    (fun x => replace_unknowns_closure_call_mut () x) (s.val.drop 0)
  obtain ⟨b, hb, hbeq⟩ := hgen
  have hand : extract_bulk_replace.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
      extract_bulk_replace.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
      (iterZero s) () = ok (b, iterZero s) := by
    unfold extract_bulk_replace.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
    unfold extract_bulk_replace.sliceIterAllModel
    change (do
      let b ← extract_bulk_replace.sliceIterAllAux
        extract_bulk_replace.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
        (s.val.drop 0) ()
      ok (b, (iterZero s))) = ok (b, (iterZero s))
    simp only [hb, Std.bind_ok]
  have hmodel : extract_bulk_replace.TriVec.replace_unknowns self planes =
      ok ({ self with unknowns := (if b then none else some planes) }) := by
    unfold extract_bulk_replace.TriVec.replace_unknowns
    change (do
      let i ← core.slice.Slice.iter (alloc.vec.Vec.deref planes)
      let (b1, _) ←
        extract_bulk_replace.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
          extract_bulk_replace.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
          i ()
      if b1 then ok { self with unknowns := none }
      else ok { self with unknowns := some planes }) =
      ok ({ self with unknowns := (if b then none else some planes) })
    have hiter : core.slice.Slice.iter s = ok (iterZero s) := rfl
    change (do
      let i ← core.slice.Slice.iter s
      let (b1, _) ←
        extract_bulk_replace.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
          extract_bulk_replace.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
          i ()
      if b1 then ok { self with unknowns := none }
      else ok { self with unknowns := some planes }) =
      ok ({ self with unknowns := (if b then none else some planes) })
    rw [hiter]
    simp only [Std.bind_ok]
    rw [hand]
    simp only [Std.bind_ok]
    cases b <;> rfl
  refine ⟨{ self with unknowns := (if b then none else some planes) }, hmodel, rfl, rfl, ?_⟩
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
  simp only [convReplaceTriVec]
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

theorem replace_unknowns_refines (self : extract_bulk_replace.TriVec)
    (planes : alloc.vec.Vec Std.U64) :
    ∃ self1 : extract_bulk_replace.TriVec,
      extract_bulk_replace.TriVec.replace_unknowns self planes = ok self1 ∧
      self1.len = self.len ∧
      self1.ones = self.ones ∧
      convReplaceTriVec self1 =
        HeapVec.replaceUnknownsHeap (convReplaceTriVec self) (localWords planes.val) := by
  obtain ⟨self1, hrun, hlen, hones, hconv⟩ := replace_unknowns_model self planes
  refine ⟨self1, hrun, hlen, hones, ?_⟩
  rw [hconv]
  rfl

end ExtractBulkFromReplace
