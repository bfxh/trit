import ExtractBulkFromQuery

namespace ExtractBulkFromQuery

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open TriPlane.HeapVec
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

theorem read_local_inv_of_invHeap (self : extract_bulk_query.TriVec)
    (hinv : InvHeap (convQueryTriVec self)) :
    ReadLocalInv self := by
  rcases hinv with ⟨hwf, htail, hdisj⟩
  exact read_inv_of_heap_invariants self hwf hdisj htail

theorem read_inv_tail_of_invHeap (self : extract_bulk_query.TriVec)
    (hinv : InvHeap (convQueryTriVec self)) :
    ReadLocalInv self ∧ (convQueryTriVec self).TailZero := by
  rcases hinv with ⟨hwf, htail, hdisj⟩
  exact ⟨read_inv_of_heap_invariants self hwf hdisj htail, htail⟩

theorem try_get_refines_of_invHeap (self : extract_bulk_query.TriVec) (i : Usize)
    (hinv : InvHeap (convQueryTriVec self)) :
    ∃ out : core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_get self i = ok out ∧
      convQueryResult out = tryGet (convQueryTriVec self).toPacked i.val :=
  try_get_refines self i (read_local_inv_of_invHeap self hinv)

theorem get_lt_of_invHeap (self : extract_bulk_query.TriVec) (i : Usize)
    (hinv : InvHeap (convQueryTriVec self)) (hlt : i.val < self.len.val) :
    ∃ t : extract_bulk_query.Ternary,
      extract_bulk_query.TriVec.get self i = ok t ∧
      convQueryTernary t = (convQueryTriVec self).get i.val :=
  get_lt self i (read_local_inv_of_invHeap self hinv) hlt

theorem try_word_refines_of_invHeap (self : extract_bulk_query.TriVec) (word : Usize)
    (hinv : InvHeap (convQueryTriVec self)) :
    ∃ out : core.result.Result extract_bulk_query.TriBit extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_word self word = ok out ∧
      convQueryWordResult out = tryWord (convQueryTriVec self).toPacked word.val := by
  obtain ⟨hread, htail⟩ := read_inv_tail_of_invHeap self hinv
  exact try_word_refines self word hread htail

theorem is_binary_refines_of_invHeap (self : extract_bulk_query.TriVec)
    (hinv : InvHeap (convQueryTriVec self)) :
    ∃ b : Bool,
      extract_bulk_query.TriVec.is_binary self = ok b ∧
      b = Packed.isBinaryB (convQueryTriVec self).toPacked := by
  obtain ⟨hread, htail⟩ := read_inv_tail_of_invHeap self hinv
  exact is_binary_refines self hread htail

theorem to_bools_refines_of_invHeap (self : extract_bulk_query.TriVec)
    (hinv : InvHeap (convQueryTriVec self)) :
    ∃ out : Option (alloc.vec.Vec Bool),
      extract_bulk_query.TriVec.to_bools self = ok out ∧
      (match out with
        | none => Packed.toBools (convQueryTriVec self).toPacked = none
        | some v => Packed.toBools (convQueryTriVec self).toPacked = some v.val) := by
  obtain ⟨hread, htail⟩ := read_inv_tail_of_invHeap self hinv
  exact to_bools_refines self hread htail

theorem try_get_refines_of_conv_invHeap (self : extract_bulk_query.TriVec)
    (h : HeapVec) (i : Usize) (hconv : convQueryTriVec self = h)
    (hinv : InvHeap h) :
    ∃ out : core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_get self i = ok out ∧
      convQueryResult out = tryGet h.toPacked i.val := by
  have hinv' : InvHeap (convQueryTriVec self) := by simpa [hconv] using hinv
  obtain ⟨out, hrun, hout⟩ := try_get_refines_of_invHeap self i hinv'
  refine ⟨out, hrun, ?_⟩
  simpa [hconv] using hout

theorem try_word_refines_of_conv_invHeap (self : extract_bulk_query.TriVec)
    (h : HeapVec) (word : Usize) (hconv : convQueryTriVec self = h)
    (hinv : InvHeap h) :
    ∃ out : core.result.Result extract_bulk_query.TriBit extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_word self word = ok out ∧
      convQueryWordResult out = tryWord h.toPacked word.val := by
  have hinv' : InvHeap (convQueryTriVec self) := by simpa [hconv] using hinv
  obtain ⟨out, hrun, hout⟩ := try_word_refines_of_invHeap self word hinv'
  refine ⟨out, hrun, ?_⟩
  simpa [hconv] using hout

theorem is_binary_refines_of_conv_invHeap (self : extract_bulk_query.TriVec)
    (h : HeapVec) (hconv : convQueryTriVec self = h) (hinv : InvHeap h) :
    ∃ b : Bool,
      extract_bulk_query.TriVec.is_binary self = ok b ∧
      b = Packed.isBinaryB h.toPacked := by
  have hinv' : InvHeap (convQueryTriVec self) := by simpa [hconv] using hinv
  obtain ⟨b, hrun, hb⟩ := is_binary_refines_of_invHeap self hinv'
  refine ⟨b, hrun, ?_⟩
  simpa [hconv] using hb

theorem to_bools_refines_of_conv_invHeap (self : extract_bulk_query.TriVec)
    (h : HeapVec) (hconv : convQueryTriVec self = h) (hinv : InvHeap h) :
    ∃ out : Option (alloc.vec.Vec Bool),
      extract_bulk_query.TriVec.to_bools self = ok out ∧
      (match out with
        | none => Packed.toBools h.toPacked = none
        | some v => Packed.toBools h.toPacked = some v.val) := by
  have hinv' : InvHeap (convQueryTriVec self) := by simpa [hconv] using hinv
  obtain ⟨out, hrun, hout⟩ := to_bools_refines_of_invHeap self hinv'
  refine ⟨out, hrun, ?_⟩
  simpa [hconv] using hout

theorem invHeap_setAt (h : HeapVec) (i : Nat) (x : Ternary)
    (hinv : InvHeap h) (hi : i < h.len) :
    InvHeap (h.setAt i x) :=
  setAt_preserves_all h i x hinv.1 hinv.2.1 hinv.2.2 hi

theorem invHeap_trySet (h : HeapVec) (i : Nat) (x : Ternary)
    (hinv : InvHeap h) (p : HeapVec) (hp : h.trySet i x = some p) :
    InvHeap p :=
  trySet_preserves_all h i x hinv.1 hinv.2.1 hinv.2.2 p hp

theorem invHeap_not (h : HeapVec) (hinv : InvHeap h) :
    InvHeap h.not :=
  not_preserves_all h hinv.1 hinv.2.1 hinv.2.2

theorem invHeap_andAssign (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : InvHeap a) (hb : InvHeap b) :
    InvHeap (andAssign a b alg hlen) :=
  andAssign_preserves_all a b alg hlen ha.1 hb.1

theorem invHeap_orAssign (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : InvHeap a) (hb : InvHeap b) :
    InvHeap (orAssign a b alg hlen) :=
  orAssign_preserves_all a b alg hlen ha.1 hb.1

theorem invHeap_heapFromBinary (ones : WordVec) (len : Nat) (h : HeapVec)
    (hr : heapFromBinary ones len = .returned h) :
    InvHeap h :=
  heapFromBinary_invariants ones len h hr

theorem invHeap_heapFromBools (bits : List Bool) :
    InvHeap (heapFromBools bits) :=
  heapFromBools_invariants bits

theorem invHeap_heapFromTernary (values : List Ternary) :
    InvHeap (heapFromTernary values) :=
  heapFromTernary_invariants values

theorem try_get_refines_after_setAt (self : extract_bulk_query.TriVec)
    (h : HeapVec) (i : Nat) (x : Ternary) (hinv : InvHeap h) (hi : i < h.len)
    (hconv : convQueryTriVec self = h.setAt i x) (idx : Usize) :
    ∃ out : core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_get self idx = ok out ∧
      convQueryResult out = tryGet (h.setAt i x).toPacked idx.val :=
  try_get_refines_of_conv_invHeap self (h.setAt i x) idx hconv
    (invHeap_setAt h i x hinv hi)

theorem try_word_refines_after_setAt (self : extract_bulk_query.TriVec)
    (h : HeapVec) (i : Nat) (x : Ternary) (hinv : InvHeap h) (hi : i < h.len)
    (hconv : convQueryTriVec self = h.setAt i x) (word : Usize) :
    ∃ out : core.result.Result extract_bulk_query.TriBit extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_word self word = ok out ∧
      convQueryWordResult out = tryWord (h.setAt i x).toPacked word.val :=
  try_word_refines_of_conv_invHeap self (h.setAt i x) word hconv
    (invHeap_setAt h i x hinv hi)

theorem try_get_refines_after_not (self : extract_bulk_query.TriVec)
    (h : HeapVec) (hinv : InvHeap h) (hconv : convQueryTriVec self = h.not)
    (idx : Usize) :
    ∃ out : core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_get self idx = ok out ∧
      convQueryResult out = tryGet h.not.toPacked idx.val :=
  try_get_refines_of_conv_invHeap self h.not idx hconv (invHeap_not h hinv)

theorem try_get_refines_after_andAssign (self : extract_bulk_query.TriVec)
    (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : InvHeap a) (hb : InvHeap b)
    (hconv : convQueryTriVec self = andAssign a b alg hlen) (idx : Usize) :
    ∃ out : core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_get self idx = ok out ∧
      convQueryResult out = tryGet (andAssign a b alg hlen).toPacked idx.val :=
  try_get_refines_of_conv_invHeap self (andAssign a b alg hlen) idx hconv
    (invHeap_andAssign a b alg hlen ha hb)

theorem try_get_refines_after_orAssign (self : extract_bulk_query.TriVec)
    (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : InvHeap a) (hb : InvHeap b)
    (hconv : convQueryTriVec self = orAssign a b alg hlen) (idx : Usize) :
    ∃ out : core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_get self idx = ok out ∧
      convQueryResult out = tryGet (orAssign a b alg hlen).toPacked idx.val :=
  try_get_refines_of_conv_invHeap self (orAssign a b alg hlen) idx hconv
    (invHeap_orAssign a b alg hlen ha hb)

theorem try_get_refines_after_heapFromBinary (self : extract_bulk_query.TriVec)
    (ones : WordVec) (len : Nat) (h : HeapVec)
    (hr : heapFromBinary ones len = .returned h)
    (hconv : convQueryTriVec self = h) (idx : Usize) :
    ∃ out : core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_get self idx = ok out ∧
      convQueryResult out = tryGet h.toPacked idx.val :=
  try_get_refines_of_conv_invHeap self h idx hconv (invHeap_heapFromBinary ones len h hr)

end ExtractBulkFromQuery
