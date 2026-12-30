import ExtractBulkQueryHelpers

namespace ExtractBulkFromQuery

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

def convQueryBinaryResult :
    core.result.Result extract_bulk_query.TriVec extract_bulk_query.TriVecError →
      Except TriVecError HeapVec
  | .Ok v => .ok (convQueryTriVec v)
  | .Err e => .error (convQueryError e)

theorem last_mask_refines (len : Usize) :
    ∃ z : U64, extract_bulk_query.last_mask len = ok z ∧ z.bv = TriPlane.lastMask len.val := by
  obtain ⟨r, hrem, hrval⟩ := rem64_eq len
  unfold extract_bulk_query.last_mask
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

theorem truncateAndMask_eq_localWords_setLast
    (ones : List Std.U64) (len : Nat) (z : Std.U64)
    (hle : wordCount len ≤ ones.length)
    (hz : z.bv = lastMask len)
    (x : Std.U64) (xs : List Std.U64)
    (htl : ones.take (wordCount len) = x :: xs) :
    truncateAndMask (localWords ones) len =
      localWords ((x :: xs).set ((x :: xs).length - 1)
        ((x :: xs).getLast (by simp) &&& z)) := by
  have hlen : (x :: xs).length = wordCount len := by
    have h := congrArg List.length htl
    simp only [List.length_take] at h
    have hmin : min (wordCount len) ones.length = wordCount len := min_eq_left hle
    rw [hmin] at h
    omega
  apply List.ext_getElem
  · simpa [truncateAndMask, localWords] using hlen.symm
  · intro i hi1 hi2
    have hiw : i < wordCount len := by
      simpa [truncateAndMask] using hi1
    have hi_l : i < (x :: xs).length := by omega
    have hi_ones : i < ones.length := by omega
    have hgetD : ((localWords ones)[i]?).getD 0#64 = ones[i].bv := by
      rw [List.getElem?_eq_getElem (by simpa [localWords] using hi_ones)]
      simp [localWords, List.getElem_map]
    have htake : (x :: xs)[i] = ones[i] := by
      have h1 : (x :: xs)[i]? = ones[i]? := by
        rw [← htl]
        exact List.getElem?_take_of_lt hiw
      rw [List.getElem?_eq_getElem hi_l, List.getElem?_eq_getElem hi_ones] at h1
      simpa using h1
    have hlhs : (truncateAndMask (localWords ones) len)[i] =
        if i + 1 = wordCount len then ones[i].bv &&& lastMask len else ones[i].bv := by
      simp [truncateAndMask]
      rw [hgetD]
    have hopt : (localWords ((x :: xs).set ((x :: xs).length - 1)
          ((x :: xs).getLast (by simp) &&& z)))[i]? =
        some (if i = (x :: xs).length - 1 then ones[i].bv &&& lastMask len else ones[i].bv) := by
      simp only [localWords, List.getElem?_map, List.getElem?_set]
      by_cases hij : i = xs.length
      · have hjlt : (x :: xs).length - 1 < (x :: xs).length := by
          have : 0 < (x :: xs).length := by simp
          omega
        have hbv : ((x :: xs).getLast (by simp) &&& z).bv =
            ones[i].bv &&& lastMask len := by
          rw [UScalar.bv_and]
          simp only [hz, List.getLast_eq_getElem]
          change (x :: xs)[xs.length].bv &&& lastMask len = ones[i].bv &&& lastMask len
          have hgetlast : (x :: xs)[xs.length] = ones[xs.length] := by simpa [hij] using htake
          rw [hgetlast]
          simp [hij]
        simp [hij, hbv]
      · have hji : xs.length ≠ i := fun h => hij h.symm
        simp [hij, hji, List.getElem?_eq_getElem hi_l, htake]
    have hrhs : (localWords ((x :: xs).set ((x :: xs).length - 1)
          ((x :: xs).getLast (by simp) &&& z)))[i] =
        if i = (x :: xs).length - 1 then ones[i].bv &&& lastMask len else ones[i].bv := by
      have hopt' := hopt
      rw [List.getElem?_eq_getElem hi2] at hopt'
      exact Option.some.inj hopt'
    rw [hlhs, hrhs]
    by_cases hlast : i = (x :: xs).length - 1
    · have hc : i + 1 = wordCount len := by omega
      rw [if_pos hc, if_pos hlast]
    · have hc : ¬ (i + 1 = wordCount len) := by omega
      rw [if_neg hc, if_neg hlast]

theorem truncate_ok (v : alloc.vec.Vec Std.U64) (n : Usize) :
    ∃ v1 : alloc.vec.Vec Std.U64,
      extract_bulk_query.alloc.vec.Vec.truncate alloc.alloc.Global v n = ok v1 ∧
      v1.val = v.val.take n.val := by
  unfold extract_bulk_query.alloc.vec.Vec.truncate extract_bulk_query.vecTruncate
  refine ⟨alloc.vec.Vec.from (v.val.take n.val) _, rfl, ?_⟩
  exact alloc.vec.Vec.from_val _ _

theorem last_mut_nil {T : Type _} (s : Slice T) (hs : s.val = []) :
    ∃ back : Option T → Slice T,
      extract_bulk_query.core.slice.Slice.last_mut s = ok (none, back) ∧ back none = s := by
  unfold extract_bulk_query.core.slice.Slice.last_mut extract_bulk_query.sliceLastMut
  split
  · exact ⟨fun _ => s, rfl, rfl⟩
  · rename_i x xs heq
    rw [hs] at heq
    cases heq

theorem last_mut_cons {T : Type _} (s : Slice T) (x : T) (xs : List T)
    (hs : s.val = x :: xs) :
    ∃ (last : T) (back : Option T → Slice T),
      extract_bulk_query.core.slice.Slice.last_mut s = ok (some last, back) ∧
      last = (x :: xs).getLast (by simp) ∧
      ∀ y, (back (some y)).val = ((x :: xs).set ((x :: xs).length - 1) y) := by
  unfold extract_bulk_query.core.slice.Slice.last_mut extract_bulk_query.sliceLastMut
  split
  · rename_i heq
    rw [hs] at heq
    cases heq
  · rename_i y ys heq
    rw [hs] at heq
    injection heq with hy hys
    subst hy
    subst hys
    refine ⟨_, _, rfl, rfl, ?_⟩
    intro y
    simp [Slice.from_val]

theorem try_from_binary_refines (ones : alloc.vec.Vec Std.U64) (len : Usize) :
    ∃ out : core.result.Result extract_bulk_query.TriVec extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_from_binary ones len = ok out ∧
      convQueryBinaryResult out = heapTryFromBinary (localWords ones.val) len.val := by
  obtain ⟨need, hdiv, hneedval⟩ := div_ceil64_eq len
  unfold extract_bulk_query.TriVec.try_from_binary
  rw [hdiv]
  simp only [Std.bind_ok]
  have hlocalLen : (localWords ones.val).length = ones.val.length := by
    dsimp only [localWords]
    simp
  by_cases hlt : ones.val.length < wordCount len.val
  · have hcond : ones.len < need := by
      simp [hneedval, hlt]
    refine ⟨core.result.Result.Err (extract_bulk_query.TriVecError.PlaneTooSmall len need ones.len), ?_, ?_⟩
    · simp [hcond]
    · have hheap : heapTryFromBinary (localWords ones.val) len.val =
          .error (.planeTooSmall len.val (wordCount len.val) ones.val.length) := by
        unfold heapTryFromBinary
        have hnot : ¬ wordCount len.val ≤ (localWords ones.val).length := by
          rw [hlocalLen]
          omega
        rw [dif_neg hnot, hlocalLen]
      rw [hheap]
      simp [convQueryBinaryResult, convQueryError, hneedval]
  · have hle : wordCount len.val ≤ ones.val.length := by omega
    have hcond : ¬ (ones.len < need) := by
      simp [hneedval, hlt]
    rw [if_neg hcond]
    obtain ⟨ones1, htr, htrval⟩ := truncate_ok ones need
    rw [htr]
    simp only [Std.bind_ok]
    simp only [alloc.vec.Vec.deref_mut, lift, Std.bind_ok]
    have hheap : heapTryFromBinary (localWords ones.val) len.val =
        .ok { len := len.val, ones := truncateAndMask (localWords ones.val) len.val, unknowns := none } := by
      unfold heapTryFromBinary
      have hle' : wordCount len.val ≤ (localWords ones.val).length := by
        rw [hlocalLen]
        exact hle
      rw [dif_pos hle']
    change ∃ out : core.result.Result extract_bulk_query.TriVec extract_bulk_query.TriVecError,
      (do
        let (o, last_mut_back) ← extract_bulk_query.core.slice.Slice.last_mut ones1.slice
        match o with
        | none =>
          ok (core.result.Result.Ok { len := len, ones := { slice := last_mut_back none }, unknowns := none })
        | some last => do
          let i1 ← extract_bulk_query.last_mask len
          ok (core.result.Result.Ok
            { len := len, ones := { slice := last_mut_back (some (last &&& i1)) }, unknowns := none })) =
      ok out ∧
      convQueryBinaryResult out = heapTryFromBinary (localWords ones.val) len.val
    have hsval : (ones1.slice).val = ones.val.take need.val := by
      change ones1.val = ones.val.take need.val
      exact htrval
    cases htl : ones.val.take need.val with
    | nil =>
      have hsnil : (ones1.slice).val = [] := by rw [hsval, htl]
      obtain ⟨back, hlast, hbacknone⟩ := last_mut_nil ones1.slice hsnil
      rw [hlast]
      simp only [Std.bind_ok]
      change ∃ out : core.result.Result extract_bulk_query.TriVec extract_bulk_query.TriVecError,
        ok (core.result.Result.Ok { len := len, ones := { slice := back none }, unknowns := none }) = ok out ∧
        convQueryBinaryResult out = heapTryFromBinary (localWords ones.val) len.val
      refine ⟨core.result.Result.Ok { len := len, ones := { slice := back none }, unknowns := none }, rfl, ?_⟩
      have hwc0 : wordCount len.val = 0 := by
        have hlen0 := congrArg List.length htl
        simpa [List.length_take, hneedval, min_eq_left hle] using hlen0
      have htrunc : truncateAndMask (localWords ones.val) len.val = [] := by
        simp [truncateAndMask, hwc0]
      rw [hheap, htrunc]
      simp [convQueryBinaryResult, convQueryTriVec, localWords, vec_val_mk, hbacknone, hsnil]
    | cons x xs =>
      have hscons : (ones1.slice).val = x :: xs := by rw [hsval, htl]
      obtain ⟨last, back, hlast, hlast_eq, hback_some⟩ := last_mut_cons ones1.slice x xs hscons
      obtain ⟨z, hlm, hz⟩ := last_mask_refines len
      rw [hlast]
      simp only [Std.bind_ok]
      change ∃ out : core.result.Result extract_bulk_query.TriVec extract_bulk_query.TriVecError,
        (do
          let i1 ← extract_bulk_query.last_mask len
          ok (core.result.Result.Ok
            { len := len, ones := { slice := back (some (last &&& i1)) }, unknowns := none })) =
        ok out ∧
        convQueryBinaryResult out = heapTryFromBinary (localWords ones.val) len.val
      rw [hlm]
      simp only [Std.bind_ok]
      refine ⟨core.result.Result.Ok
        { len := len, ones := { slice := back (some (last &&& z)) }, unknowns := none }, rfl, ?_⟩
      have htl_wc : ones.val.take (wordCount len.val) = x :: xs := by
        simpa [hneedval] using htl
      have hlem := truncateAndMask_eq_localWords_setLast (ones.val) len.val z hle hz x xs htl_wc
      rw [hheap, hlem]
      simp [convQueryBinaryResult, convQueryTriVec, localWords, vec_val_mk, hback_some, hlast_eq]

theorem try_from_binary_construct_wrapper (ones : alloc.vec.Vec Std.U64) (len : Usize) :
    ∃ out : core.result.Result extract_bulk_query.TriVec extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_from_binary ones len = ok out ∧
      (match convQueryBinaryResult out with
        | .ok h => heapFromBinary (localWords ones.val) len.val = .returned h
        | .error e => heapFromBinary (localWords ones.val) len.val = .panicked e) := by
  obtain ⟨out, hrun, hconv⟩ := try_from_binary_refines ones len
  refine ⟨out, hrun, ?_⟩
  rw [hconv]
  unfold heapFromBinary
  cases h : heapTryFromBinary (localWords ones.val) len.val with
  | ok h => rfl
  | error e => rfl


theorem from_binary_refines (ones : alloc.vec.Vec Std.U64) (len : Usize) :
    (∃ v : extract_bulk_query.TriVec,
      extract_bulk_query.TriVec.from_binary ones len = ok v ∧
      heapFromBinary (localWords ones.val) len.val =
        .returned (convQueryTriVec v)) ∨
    (extract_bulk_query.TriVec.from_binary ones len = fail .panic ∧
      heapFromBinary (localWords ones.val) len.val =
        .panicked (.planeTooSmall len.val (wordCount len.val) ones.val.length)) := by
  obtain ⟨out, hrun, hconv⟩ := try_from_binary_refines ones len
  cases out with
  | Ok v =>
      dsimp only [convQueryBinaryResult] at hconv
      left
      refine ⟨v, ?_, ?_⟩
      · unfold extract_bulk_query.TriVec.from_binary
        rw [hrun]
        simp only [Std.bind_ok]
        rw [query_unwrap_or_else_ok]
      · have hheap : heapTryFromBinary (localWords ones.val) len.val =
            .ok (convQueryTriVec v) := hconv.symm
        unfold heapFromBinary
        rw [hheap]
  | Err e =>
      dsimp only [convQueryBinaryResult] at hconv
      have hnot : ¬ wordCount len.val ≤ (localWords ones.val).length := by
        intro hle
        unfold heapTryFromBinary at hconv
        simp [hle] at hconv
      have hpan : heapFromBinary (localWords ones.val) len.val =
          .panicked (.planeTooSmall len.val (wordCount len.val) ones.val.length) := by
        unfold heapFromBinary heapTryFromBinary
        rw [dif_neg hnot]
        simp [localWords]
      right
      refine ⟨?_, hpan⟩
      unfold extract_bulk_query.TriVec.from_binary
      rw [hrun]
      simp only [Std.bind_ok]
      rw [query_unwrap_or_else_err]
      change extract_bulk_query.TriVec.from_binary.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriVec.call_once
          () e = fail .panic
      rw [from_binary_closure_call_once_panic]

end ExtractBulkFromQuery
