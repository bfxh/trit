import ExtractBulkQueryReplace
import ExtractBulkQueryCorollaries

namespace ExtractBulkFromQuery

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open TriPlane.HeapVec
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

theorem invHeap_after_replace_unknowns (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64)
    (hinv : InvHeap (convQueryTriVec self))
    (hlen : planes.val.length = wordCount self.len.val)
    (htailPlanes : ∀ i, self.len.val ≤ i →
      heapBitAt (localWords planes.val) i = false)
    (hdisjPlanes : ∀ i, ((convQueryTriVec self).onesBit i &&
      heapBitAt (localWords planes.val) i) = false) :
    ∃ self1 : extract_bulk_query.TriVec,
      extract_bulk_query.TriVec.replace_unknowns self planes = ok self1 ∧
      InvHeap (convQueryTriVec self1) := by
  obtain ⟨self1, hrun, _hlenSelf, _hones, hconv⟩ :=
    replace_unknowns_refines self planes
  refine ⟨self1, hrun, ?_⟩
  have hpres := HeapVec.replaceUnknownsHeap_preserves_all
    (convQueryTriVec self) (localWords planes.val)
    hinv.1 hinv.2.1 (by simpa [convQueryTriVec, localWords] using hlen)
    htailPlanes hdisjPlanes
  simpa [hconv, InvHeap] using hpres

theorem try_get_refines_after_replace_unknowns (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64) (i : Usize)
    (hinv : InvHeap (convQueryTriVec self))
    (hlen : planes.val.length = wordCount self.len.val)
    (htailPlanes : ∀ j, self.len.val ≤ j →
      heapBitAt (localWords planes.val) j = false)
    (hdisjPlanes : ∀ j, ((convQueryTriVec self).onesBit j &&
      heapBitAt (localWords planes.val) j) = false) :
    ∃ (self1 : extract_bulk_query.TriVec)
      (out : core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError),
      extract_bulk_query.TriVec.replace_unknowns self planes = ok self1 ∧
      InvHeap (convQueryTriVec self1) ∧
      extract_bulk_query.TriVec.try_get self1 i = ok out ∧
      convQueryResult out = tryGet (convQueryTriVec self1).toPacked i.val := by
  obtain ⟨self1, hrun, hnext⟩ :=
    invHeap_after_replace_unknowns self planes hinv hlen htailPlanes hdisjPlanes
  obtain ⟨out, htry, hout⟩ := try_get_refines_of_invHeap self1 i hnext
  exact ⟨self1, out, hrun, hnext, htry, hout⟩

theorem try_word_refines_after_replace_unknowns (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64) (word : Usize)
    (hinv : InvHeap (convQueryTriVec self))
    (hlen : planes.val.length = wordCount self.len.val)
    (htailPlanes : ∀ j, self.len.val ≤ j →
      heapBitAt (localWords planes.val) j = false)
    (hdisjPlanes : ∀ j, ((convQueryTriVec self).onesBit j &&
      heapBitAt (localWords planes.val) j) = false) :
    ∃ (self1 : extract_bulk_query.TriVec)
      (out : core.result.Result extract_bulk_query.TriBit extract_bulk_query.TriVecError),
      extract_bulk_query.TriVec.replace_unknowns self planes = ok self1 ∧
      InvHeap (convQueryTriVec self1) ∧
      extract_bulk_query.TriVec.try_word self1 word = ok out ∧
      convQueryWordResult out = tryWord (convQueryTriVec self1).toPacked word.val := by
  obtain ⟨self1, hrun, hnext⟩ :=
    invHeap_after_replace_unknowns self planes hinv hlen htailPlanes hdisjPlanes
  obtain ⟨out, htry, hout⟩ := try_word_refines_of_invHeap self1 word hnext
  exact ⟨self1, out, hrun, hnext, htry, hout⟩

theorem is_binary_refines_after_replace_unknowns (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64)
    (hinv : InvHeap (convQueryTriVec self))
    (hlen : planes.val.length = wordCount self.len.val)
    (htailPlanes : ∀ j, self.len.val ≤ j →
      heapBitAt (localWords planes.val) j = false)
    (hdisjPlanes : ∀ j, ((convQueryTriVec self).onesBit j &&
      heapBitAt (localWords planes.val) j) = false) :
    ∃ (self1 : extract_bulk_query.TriVec) (b : Bool),
      extract_bulk_query.TriVec.replace_unknowns self planes = ok self1 ∧
      InvHeap (convQueryTriVec self1) ∧
      extract_bulk_query.TriVec.is_binary self1 = ok b ∧
      b = Packed.isBinaryB (convQueryTriVec self1).toPacked := by
  obtain ⟨self1, hrun, hnext⟩ :=
    invHeap_after_replace_unknowns self planes hinv hlen htailPlanes hdisjPlanes
  obtain ⟨b, hbin, hb⟩ := is_binary_refines_of_invHeap self1 hnext
  exact ⟨self1, b, hrun, hnext, hbin, hb⟩

theorem to_bools_refines_after_replace_unknowns (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64)
    (hinv : InvHeap (convQueryTriVec self))
    (hlen : planes.val.length = wordCount self.len.val)
    (htailPlanes : ∀ j, self.len.val ≤ j →
      heapBitAt (localWords planes.val) j = false)
    (hdisjPlanes : ∀ j, ((convQueryTriVec self).onesBit j &&
      heapBitAt (localWords planes.val) j) = false) :
    ∃ (self1 : extract_bulk_query.TriVec) (out : Option (alloc.vec.Vec Bool)),
      extract_bulk_query.TriVec.replace_unknowns self planes = ok self1 ∧
      InvHeap (convQueryTriVec self1) ∧
      extract_bulk_query.TriVec.to_bools self1 = ok out ∧
      (match out with
        | none => Packed.toBools (convQueryTriVec self1).toPacked = none
        | some v => Packed.toBools (convQueryTriVec self1).toPacked = some v.val) := by
  obtain ⟨self1, hrun, hnext⟩ :=
    invHeap_after_replace_unknowns self planes hinv hlen htailPlanes hdisjPlanes
  obtain ⟨out, hbools, hout⟩ := to_bools_refines_of_invHeap self1 hnext
  exact ⟨self1, out, hrun, hnext, hbools, hout⟩

end ExtractBulkFromQuery
