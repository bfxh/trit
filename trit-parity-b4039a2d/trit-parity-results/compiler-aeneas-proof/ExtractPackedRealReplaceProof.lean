import ExtractPackedRealReplaceConcrete
import ExtractBulkFromReplace

namespace ExtractPackedRealReplaceProof

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared
open ExtractBulkFromReplace

def convRealReplaceTriVec (x : extract_packed.trit_core.bulk.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

theorem real_replace_unknowns_closure_call_mut
    (c : extract_packed.trit_core.bulk.TriVec.replace_unknowns.closure) (x : Std.U64) :
    extract_packed.trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut c x =
      ok (decide (x = 0#u64), ()) := by
  unfold extract_packed.trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut
  rfl

theorem real_replace_unknowns_model (self : extract_packed.trit_core.bulk.TriVec)
    (planes : alloc.vec.Vec Std.U64) :
    ∃ self1 : extract_packed.trit_core.bulk.TriVec,
      extract_packed.trit_core.bulk.TriVec.replace_unknowns self planes = ok self1 ∧
      self1.len = self.len ∧ self1.ones = self.ones ∧
      convRealReplaceTriVec self1 =
        { convRealReplaceTriVec self with
          unknowns := HeapVec.replaceUnknowns (some (localWords planes.val)) } := by
  let s : Slice Std.U64 := alloc.vec.Vec.deref planes
  have hgen := ExtractBulkFromReplace.sliceIterAllAux_unit_zero
    extract_packed.trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
    (fun x => real_replace_unknowns_closure_call_mut () x) (s.val.drop 0)
  obtain ⟨b, hb, hbeq⟩ := hgen
  have hand : extract_packed.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
      extract_packed.trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
      (iterZero s) () = ok (b, iterZero s) := by
    unfold extract_packed.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
    unfold extract_bulk_replace.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
    unfold extract_bulk_replace.sliceIterAllModel
    change (do
      let b ← extract_bulk_replace.sliceIterAllAux
        extract_packed.trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
        (s.val.drop 0) ()
      ok (b, (iterZero s))) = ok (b, (iterZero s))
    simp only [hb, Std.bind_ok]
  have hmodel : extract_packed.trit_core.bulk.TriVec.replace_unknowns self planes =
      ok ({ self with unknowns := (if b then none else some planes) }) := by
    unfold extract_packed.trit_core.bulk.TriVec.replace_unknowns
    change (do
      let i ← core.slice.Slice.iter s
      let (b1, _) ←
        extract_packed.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
          extract_packed.trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
          i ()
      let o ← if b1 then ok none else ok (some planes)
      if b1 then ok { self with unknowns := o }
      else ok { self with unknowns := o }) =
      ok ({ self with unknowns := (if b then none else some planes) })
    have hiter : core.slice.Slice.iter s = ok (iterZero s) := rfl
    rw [hiter]
    simp only [Std.bind_ok]
    rw [hand]
    simp only [Std.bind_ok]
    cases b <;> simp [Std.bind_ok]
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
  simp only [convRealReplaceTriVec]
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

theorem real_replace_unknowns_refines (self : extract_packed.trit_core.bulk.TriVec)
    (planes : alloc.vec.Vec Std.U64) :
    ∃ self1 : extract_packed.trit_core.bulk.TriVec,
      extract_packed.trit_core.bulk.TriVec.replace_unknowns self planes = ok self1 ∧
      self1.len = self.len ∧
      self1.ones = self.ones ∧
      convRealReplaceTriVec self1 =
        HeapVec.replaceUnknownsHeap (convRealReplaceTriVec self) (localWords planes.val) := by
  obtain ⟨self1, hrun, hlen, hones, hconv⟩ := real_replace_unknowns_model self planes
  refine ⟨self1, hrun, hlen, hones, ?_⟩
  rw [hconv]
  rfl

end ExtractPackedRealReplaceProof
