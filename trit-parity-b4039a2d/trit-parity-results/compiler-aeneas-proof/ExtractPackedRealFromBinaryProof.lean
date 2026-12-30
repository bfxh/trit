import ExtractPackedRealFromBinaryConcrete
import ExtractBulkQueryBinary

namespace ExtractPackedRealFromBinaryProof

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared
open ExtractBulkFromQuery

def convRealBinaryError :
    extract_packed.trit_core.bulk.TriVecError → TriVecError
  | .PlaneTooSmall len need actual => .planeTooSmall len.val need.val actual.val
  | .IndexOutOfRange index len => .indexOutOfRange index.val len.val
  | .WordOutOfRange word words => .wordOutOfRange word.val words.val

def convRealBinaryTriVec (x : extract_packed.trit_core.bulk.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

def convRealBinaryResult :
    core.result.Result extract_packed.trit_core.bulk.TriVec
      extract_packed.trit_core.bulk.TriVecError →
    Except TriVecError HeapVec
  | .Ok v => .ok (convRealBinaryTriVec v)
  | .Err e => .error (convRealBinaryError e)

theorem last_mask_eq :
    extract_packed.trit_core.bulk.last_mask = extract_bulk_query.last_mask := by
  unfold extract_packed.trit_core.bulk.last_mask extract_bulk_query.last_mask
  rfl

theorem real_last_mask_refines (len : Usize) :
    ∃ z : U64, extract_packed.trit_core.bulk.last_mask len = ok z ∧
      z.bv = TriPlane.lastMask len.val := by
  rw [last_mask_eq]
  exact ExtractBulkFromQuery.last_mask_refines len

theorem real_try_from_binary_refines (ones : alloc.vec.Vec Std.U64) (len : Usize) :
    ∃ out : core.result.Result extract_packed.trit_core.bulk.TriVec
        extract_packed.trit_core.bulk.TriVecError,
      extract_packed.trit_core.bulk.TriVec.try_from_binary ones len = ok out ∧
      convRealBinaryResult out = heapTryFromBinary (localWords ones.val) len.val := by
  obtain ⟨need, hdiv, hneedval⟩ := div_ceil64_eq len
  unfold extract_packed.trit_core.bulk.TriVec.try_from_binary
  unfold extract_packed.alloc.vec.Vec.truncate extract_packed.core.slice.Slice.last_mut
  rw [hdiv]
  simp only [Std.bind_ok]
  have hlocalLen : (localWords ones.val).length = ones.val.length := by
    dsimp only [localWords]
    simp
  by_cases hlt : ones.val.length < wordCount len.val
  · have hcond : ones.len < need := by
      simp [hneedval, hlt]
    refine ⟨core.result.Result.Err (extract_packed.trit_core.bulk.TriVecError.PlaneTooSmall len need ones.len), ?_, ?_⟩
    · simp [hcond]
    · have hheap : heapTryFromBinary (localWords ones.val) len.val =
          .error (.planeTooSmall len.val (wordCount len.val) ones.val.length) := by
        unfold heapTryFromBinary
        have hnot : ¬ wordCount len.val ≤ (localWords ones.val).length := by
          rw [hlocalLen]
          omega
        rw [dif_neg hnot, hlocalLen]
      rw [hheap]
      simp [convRealBinaryResult, convRealBinaryError, hneedval]
  · have hle : wordCount len.val ≤ ones.val.length := by omega
    have hcond : ¬ (ones.len < need) := by
      simp [hneedval, hlt]
    rw [if_neg hcond]
    obtain ⟨ones1, htr, htrval⟩ := ExtractBulkFromQuery.truncate_ok ones need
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
    change ∃ out : core.result.Result extract_packed.trit_core.bulk.TriVec
        extract_packed.trit_core.bulk.TriVecError,
      (do
        let (o, last_mut_back) ← extract_bulk_query.core.slice.Slice.last_mut ones1.slice
        match o with
        | none =>
          ok (core.result.Result.Ok
            { len := len, ones := { slice := last_mut_back none }, unknowns := none })
        | some last => do
          let i1 ← extract_packed.trit_core.bulk.last_mask len
          ok (core.result.Result.Ok
            { len := len, ones := { slice := last_mut_back (some (last &&& i1)) }, unknowns := none })) =
      ok out ∧
      convRealBinaryResult out = heapTryFromBinary (localWords ones.val) len.val
    have hsval : (ones1.slice).val = ones.val.take need.val := by
      change ones1.val = ones.val.take need.val
      exact htrval
    cases htl : ones.val.take need.val with
    | nil =>
      have hsnil : (ones1.slice).val = [] := by rw [hsval, htl]
      obtain ⟨back, hlast, hbacknone⟩ := last_mut_nil ones1.slice hsnil
      rw [hlast]
      simp only [Std.bind_ok]
      change ∃ out : core.result.Result extract_packed.trit_core.bulk.TriVec
          extract_packed.trit_core.bulk.TriVecError,
        ok (core.result.Result.Ok { len := len, ones := { slice := back none }, unknowns := none }) = ok out ∧
        convRealBinaryResult out = heapTryFromBinary (localWords ones.val) len.val
      refine ⟨core.result.Result.Ok { len := len, ones := { slice := back none }, unknowns := none }, rfl, ?_⟩
      have hwc0 : wordCount len.val = 0 := by
        have hlen0 := congrArg List.length htl
        simpa [List.length_take, hneedval, min_eq_left hle] using hlen0
      have htrunc : truncateAndMask (localWords ones.val) len.val = [] := by
        simp [truncateAndMask, hwc0]
      rw [hheap, htrunc]
      simp [convRealBinaryResult, convRealBinaryTriVec, localWords, vec_val_mk, hbacknone, hsnil]
    | cons x xs =>
      have hscons : (ones1.slice).val = x :: xs := by rw [hsval, htl]
      obtain ⟨last, back, hlast, hlast_eq, hback_some⟩ := last_mut_cons ones1.slice x xs hscons
      obtain ⟨z, hlm, hz⟩ := ExtractBulkFromQuery.last_mask_refines len
      rw [hlast]
      simp only [Std.bind_ok]
      change ∃ out : core.result.Result extract_packed.trit_core.bulk.TriVec
          extract_packed.trit_core.bulk.TriVecError,
        (do
          let i1 ← extract_packed.trit_core.bulk.last_mask len
          ok (core.result.Result.Ok
            { len := len, ones := { slice := back (some (last &&& i1)) }, unknowns := none })) =
        ok out ∧
        convRealBinaryResult out = heapTryFromBinary (localWords ones.val) len.val
      rw [last_mask_eq, hlm]
      simp only [Std.bind_ok]
      refine ⟨core.result.Result.Ok
        { len := len, ones := { slice := back (some (last &&& z)) }, unknowns := none }, rfl, ?_⟩
      have htl_wc : ones.val.take (wordCount len.val) = x :: xs := by
        simpa [hneedval] using htl
      have hlem := truncateAndMask_eq_localWords_setLast (ones.val) len.val z hle hz x xs htl_wc
      rw [hheap, hlem]
      simp [convRealBinaryResult, convRealBinaryTriVec, localWords, vec_val_mk, hback_some, hlast_eq]


theorem real_unwrap_or_else_ok {T E F : Type _}
    (inst : core.ops.function.FnOnce F E T) (v : T) (f : F) :
    extract_packed.core.result.Result.unwrap_or_else inst
      (core.result.Result.Ok v) f = ok v := by
  unfold extract_packed.core.result.Result.unwrap_or_else
  rfl

theorem real_unwrap_or_else_err {T E F : Type _}
    (inst : core.ops.function.FnOnce F E T) (e : E) (f : F) :
    extract_packed.core.result.Result.unwrap_or_else inst
      (core.result.Result.Err e) f = inst.call_once f e := by
  unfold extract_packed.core.result.Result.unwrap_or_else
  rfl

theorem real_from_binary_closure_panic (e : extract_packed.trit_core.bulk.TriVecError) :
    extract_packed.trit_core.bulk.TriVec.from_binary.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriVec.call_once
      () e = fail .panic := by
  unfold extract_packed.trit_core.bulk.TriVec.from_binary.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriVec.call_once
  simp [core.fmt.rt.Argument.new_display, core.fmt.Arguments.new]
  change Std.bind (ok ()) (fun _ : Unit => Std.bind (ok ()) (fun _ : Unit => fail .panic)) = fail .panic
  rw [Std.bind_ok, Std.bind_ok]

theorem real_from_binary_refines (ones : alloc.vec.Vec Std.U64) (len : Usize) :
    (∃ v : extract_packed.trit_core.bulk.TriVec,
      extract_packed.real_from_binary ones len = ok v ∧
      heapFromBinary (localWords ones.val) len.val =
        .returned (convRealBinaryTriVec v)) ∨
    (extract_packed.real_from_binary ones len = fail .panic ∧
      heapFromBinary (localWords ones.val) len.val =
        .panicked (.planeTooSmall len.val (wordCount len.val) ones.val.length)) := by
  obtain ⟨out, hrun, hconv⟩ := real_try_from_binary_refines ones len
  cases out with
  | Ok v =>
      dsimp only [convRealBinaryResult] at hconv
      left
      refine ⟨v, ?_, ?_⟩
      · unfold extract_packed.real_from_binary extract_packed.trit_core.bulk.TriVec.from_binary
        rw [hrun]
        simp only [Std.bind_ok]
        rw [real_unwrap_or_else_ok]
      · have hheap : heapTryFromBinary (localWords ones.val) len.val =
            .ok (convRealBinaryTriVec v) := hconv.symm
        unfold heapFromBinary
        rw [hheap]
  | Err e =>
      dsimp only [convRealBinaryResult] at hconv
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
      unfold extract_packed.real_from_binary extract_packed.trit_core.bulk.TriVec.from_binary
      rw [hrun]
      simp only [Std.bind_ok]
      rw [real_unwrap_or_else_err]
      change extract_packed.trit_core.bulk.TriVec.from_binary.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriVec.call_once
          () e = fail .panic
      rw [real_from_binary_closure_panic]

end ExtractPackedRealFromBinaryProof
