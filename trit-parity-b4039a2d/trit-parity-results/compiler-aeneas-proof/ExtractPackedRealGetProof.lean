import ExtractPackedRealGetConcrete
import ExtractBulkQueryRead

namespace ExtractPackedRealGetProof

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane ExtractInvariants

def toQueryTriVec (x : extract_packed.trit_core.bulk.TriVec) : extract_bulk_query.TriVec :=
  { len := x.len, ones := x.ones, unknowns := x.unknowns }

def toQueryTernary : extract_packed.trit_core.value.Ternary → extract_bulk_query.Ternary
  | .False => .False
  | .Unknown => .Unknown
  | .True => .True

def toQueryError :
    extract_packed.trit_core.bulk.TriVecError → extract_bulk_query.TriVecError
  | .PlaneTooSmall a b c => .PlaneTooSmall a b c
  | .IndexOutOfRange a b => .IndexOutOfRange a b
  | .WordOutOfRange a b => .WordOutOfRange a b

def toQueryInnerResult :
    core.result.Result extract_packed.trit_core.value.Ternary
      extract_packed.trit_core.bulk.TriVecError →
    core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError
  | .Ok t => .Ok (toQueryTernary t)
  | .Err e => .Err (toQueryError e)

def mapResult {α β : Type _} (f : α → β) (r : Result α) : Result β :=
  Std.bind r (fun a => ok (f a))

theorem try_get_closure_call_once_eq (c : Std.Usize) (v : alloc.vec.Vec Std.U64) :
    extract_packed.trit_core.bulk.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once c v =
    extract_bulk_query.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once c v := by
  unfold extract_packed.trit_core.bulk.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
  unfold extract_bulk_query.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
  rfl

theorem bind_match_u64_one {α β : Type _} (u : Std.U64) (a b : α) (f : α → Result β) :
    Std.bind (match u with | 1#uscalar => ok a | _ => ok b) f =
      (match u with | 1#uscalar => f a | _ => f b) := by
  split <;> simp only [Std.bind_ok]

theorem bind_match_u64_zero {α β : Type _} (u : Std.U64) (a b : α) (f : α → Result β) :
    Std.bind (match u with | 0#uscalar => ok a | _ => ok b) f =
      (match u with | 0#uscalar => f a | _ => f b) := by
  split <;> simp only [Std.bind_ok]

theorem bind_match_u64_both {α β : Type _} (u : Std.U64) (a b c : α) (f : α → Result β) :
    Std.bind
      (match u with
       | 1#uscalar => ok a
       | 0#uscalar => ok b
       | _ => ok c) f =
      (match u with
       | 1#uscalar => f a
       | 0#uscalar => f b
       | _ => f c) := by
  split
  · simp only [Std.bind_ok]
  · simp only [Std.bind_ok]
  · simp only [Std.bind_ok]

theorem bind_real_ternary_match (ones unknowns : Std.U64) :
    Std.bind
      (match ones with
       | 1#uscalar =>
         match unknowns with
         | 0#uscalar => ok (core.result.Result.Ok extract_packed.trit_core.value.Ternary.True)
         | _ => ok (core.result.Result.Ok extract_packed.trit_core.value.Ternary.False)
       | 0#uscalar =>
         match unknowns with
         | 1#uscalar => ok (core.result.Result.Ok extract_packed.trit_core.value.Ternary.Unknown)
         | _ => ok (core.result.Result.Ok extract_packed.trit_core.value.Ternary.False)
       | _ => ok (core.result.Result.Ok extract_packed.trit_core.value.Ternary.False))
      (fun a => ok (toQueryInnerResult a)) =
    match ones with
    | 1#uscalar =>
       match unknowns with
       | 0#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.True)
       | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
    | 0#uscalar =>
       match unknowns with
       | 1#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.Unknown)
       | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
    | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False) := by
  split
  · rw [bind_match_u64_zero]
    split <;> simp [toQueryInnerResult, toQueryTernary]
  · rw [bind_match_u64_one]
    split <;> simp [toQueryInnerResult, toQueryTernary]
  · simp [toQueryInnerResult, toQueryTernary]

theorem bind_real_ternary_match_tc (ones unknowns : Std.U64) :
    (do
      let a ←
        match ones with
        | 1#uscalar =>
          match unknowns with
          | 0#uscalar => ok (core.result.Result.Ok extract_packed.trit_core.value.Ternary.True)
          | _ => ok (core.result.Result.Ok extract_packed.trit_core.value.Ternary.False)
        | 0#uscalar =>
          match unknowns with
          | 1#uscalar => ok (core.result.Result.Ok extract_packed.trit_core.value.Ternary.Unknown)
          | _ => ok (core.result.Result.Ok extract_packed.trit_core.value.Ternary.False)
        | _ => ok (core.result.Result.Ok extract_packed.trit_core.value.Ternary.False)
      ok (toQueryInnerResult a)) =
    match ones with
    | 1#uscalar =>
       match unknowns with
       | 0#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.True)
       | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
    | 0#uscalar =>
       match unknowns with
       | 1#uscalar => ok (core.result.Result.Ok extract_bulk_query.Ternary.Unknown)
       | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False)
    | _ => ok (core.result.Result.Ok extract_bulk_query.Ternary.False) := by
  dsimp only
  split
  · split <;> simp [toQueryInnerResult, toQueryTernary, Std.bind_ok]
  · split <;> simp [toQueryInnerResult, toQueryTernary, Std.bind_ok]
  · simp [toQueryInnerResult, toQueryTernary, Std.bind_ok]

theorem bind_ite_ok_map {α β : Type _} (p : Prop) [Decidable p] (a b : α) (f : α → Result β) :
    Std.bind (if p then ok a else ok b) f = if p then f a else f b := by
  by_cases h : p <;> simp [h, Std.bind_ok]

theorem eq_ndrec_symm_const {α : Sort v} {a b : α} {C : Sort u} (m : C) (h : b = a) :
    @Eq.ndrec_symm α a (fun _ => C) m b h = m := by
  cases h
  rfl

theorem eq_rec_const {α : Sort v} {a b : α} {C : Sort u} (c : C) (h : a = b) :
    @Eq.rec α a (fun _ _ => C) c b h = c := by
  cases h
  rfl

theorem bind_dite_map {α β : Type _} (p : Prop) [Decidable p]
    (r : p → Result α) (s : ¬p → Result α) (f : α → Result β) :
    Std.bind (dite p r s) f =
      dite p (fun h => Std.bind (r h) f) (fun h => Std.bind (s h) f) := by
  by_cases h : p <;> simp [h]

theorem real_try_get_query_eq (x : extract_packed.trit_core.bulk.TriVec) (i : Usize) :
    mapResult toQueryInnerResult (extract_packed.real_try_get x i) =
      extract_bulk_query.TriVec.try_get (toQueryTriVec x) i := by
  unfold extract_packed.real_try_get extract_packed.trit_core.bulk.TriVec.try_get
  unfold extract_bulk_query.TriVec.try_get
  simp only [toQueryTriVec]
  by_cases h : i ≥ x.len
  · simp [h, mapResult, toQueryInnerResult, toQueryError]
  · simp only [h, ↓reduceIte]
    unfold mapResult
    simp only [Std.bind_tc_eq, Std.bind_assoc, Std.bind_ok]
    simp only [extract_packed.core.option.Option.as_ref,
      extract_bulk_query.core.option.Option.as_ref,
      extract_bulk_query.optionAsRef,
      extract_packed.core.option.Option.map_or,
      extract_bulk_query.core.option.Option.map_or,
      extract_local.core.option.Option.map_or,
      extract_bulk_query.optionMapOr,
      try_get_closure_call_once_eq]
    simp only [Std.bind_ok]
    unfold extract_packed.trit_core.bulk.TriVec.try_get.match_1
    unfold extract_packed.trit_core.bulk.TriVec.try_get.match_3
    unfold extract_packed.trit_core.bulk.TriVec.try_get.match_5
    unfold extract_bulk_query.TriVec.try_get.match_1
    unfold extract_bulk_query.TriVec.try_get.match_3
    unfold extract_bulk_query.TriVec.try_get.match_5
    simp only [Std.bind_ok]
    simp only [bind_dite_map, Std.bind_ok]
    simp only [bind_dite_map, Std.bind_ok, eq_ndrec_symm_const,
      toQueryInnerResult, toQueryTernary, toQueryError]
    simp only [bind_dite_map, eq_rec_const, Std.bind_ok]
    simp [toQueryInnerResult, toQueryTernary, toQueryError]
    rfl


def convRealTriVec (x : extract_packed.trit_core.bulk.TriVec) : HeapVec :=
  ExtractBulkFromQuery.convQueryTriVec (toQueryTriVec x)

def convRealTernary : extract_packed.trit_core.value.Ternary → Ternary
  | .False => .False
  | .Unknown => .Unknown
  | .True => .True

def convRealError :
    extract_packed.trit_core.bulk.TriVecError → TriVecError
  | .PlaneTooSmall len need actual => .planeTooSmall len.val need.val actual.val
  | .IndexOutOfRange index len => .indexOutOfRange index.val len.val
  | .WordOutOfRange word words => .wordOutOfRange word.val words.val

def convRealResult :
    core.result.Result extract_packed.trit_core.value.Ternary
      extract_packed.trit_core.bulk.TriVecError →
    Except TriVecError Ternary
  | .Ok t => .ok (convRealTernary t)
  | .Err e => .error (convRealError e)

theorem exists_ok_of_map_ok {α β : Type _} (f : α → β) (r : Result α) (b : β)
    (h : mapResult f r = ok b) : ∃ a, r = ok a ∧ f a = b := by
  unfold mapResult at h
  cases r using Result.cases with
  | ret a =>
      simp only [Std.bind_ok] at h
      exact ⟨a, rfl, Result.ok.injEq.mp h⟩
  | vis e k =>
      simp only [Std.bind_vis] at h
      exact (vis_not_ok h).elim
  | div =>
      simp only [Std.bind_div] at h
      exact (div_not_ok h).elim

abbrev RealReadLocalInv (x : extract_packed.trit_core.bulk.TriVec) : Prop :=
  ExtractBulkFromQuery.ReadLocalInv (toQueryTriVec x)

theorem convRealTernary_eq (t : extract_packed.trit_core.value.Ternary) :
    convRealTernary t = ExtractBulkFromQuery.convQueryTernary (toQueryTernary t) := by
  cases t <;> rfl

theorem convRealError_eq (e : extract_packed.trit_core.bulk.TriVecError) :
    convRealError e = ExtractBulkFromQuery.convQueryError (toQueryError e) := by
  cases e <;> rfl

theorem real_read_inv_to_query (x : extract_packed.trit_core.bulk.TriVec)
    (hinv : RealReadLocalInv x) :
    ExtractBulkFromQuery.ReadLocalInv (toQueryTriVec x) := hinv

theorem real_try_get_refines (x : extract_packed.trit_core.bulk.TriVec) (i : Usize)
    (hinv : RealReadLocalInv x) :
    ∃ out : core.result.Result extract_packed.trit_core.value.Ternary
        extract_packed.trit_core.bulk.TriVecError,
      extract_packed.real_try_get x i = ok out ∧
      convRealResult out = tryGet (convRealTriVec x).toPacked i.val := by
  have hqinv := real_read_inv_to_query x hinv
  obtain ⟨outQ, hqrun, hqconv⟩ :=
    ExtractBulkFromQuery.try_get_refines (toQueryTriVec x) i hqinv
  have hmap := real_try_get_query_eq x i
  rw [hqrun] at hmap
  obtain ⟨outR, hrr, hmapEq⟩ := exists_ok_of_map_ok toQueryInnerResult _ outQ hmap
  refine ⟨outR, hrr, ?_⟩
  have hconv : convRealResult outR = ExtractBulkFromQuery.convQueryResult outQ := by
    rw [← hmapEq]
    cases outR with
    | Ok t =>
        simp [convRealResult, ExtractBulkFromQuery.convQueryResult, toQueryInnerResult,
          convRealTernary_eq]
    | Err e =>
        simp [convRealResult, ExtractBulkFromQuery.convQueryResult, toQueryInnerResult,
          convRealError_eq, toQueryError]
  rw [hconv, hqconv]
  rfl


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

theorem real_get_closure_panic (e : extract_packed.trit_core.bulk.TriVecError) :
    extract_packed.trit_core.bulk.TriVec.get.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTernary.call_once
      () e = fail .panic := by
  unfold extract_packed.trit_core.bulk.TriVec.get.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTernary.call_once
  simp [core.fmt.rt.Argument.new_display, core.fmt.Arguments.new]
  change Std.bind (ok ()) (fun _ : Unit => Std.bind (ok ()) (fun _ : Unit => fail .panic)) = fail .panic
  rw [Std.bind_ok, Std.bind_ok]

theorem real_try_get_ge_err (self : extract_packed.trit_core.bulk.TriVec) (i : Usize)
    (hge : self.len.val ≤ i.val) :
    extract_packed.real_try_get self i =
      ok (core.result.Result.Err (extract_packed.trit_core.bulk.TriVecError.IndexOutOfRange i self.len)) := by
  have hcond : i >= self.len := by
    simp [UScalar.le_equiv, hge]
  unfold extract_packed.real_try_get extract_packed.trit_core.bulk.TriVec.try_get
  simp [hcond]

theorem real_try_get_lt (self : extract_packed.trit_core.bulk.TriVec) (i : Usize)
    (hinv : RealReadLocalInv self) (hlt : i.val < self.len.val) :
    ∃ t : extract_packed.trit_core.value.Ternary,
      extract_packed.real_try_get self i = ok (core.result.Result.Ok t) ∧
      convRealTernary t = (convRealTriVec self).get i.val := by
  obtain ⟨out, hrun, hconv⟩ := real_try_get_refines self i hinv
  have hltp : i.val < (convRealTriVec self).toPacked.len := by
    simpa [convRealTriVec, ExtractBulkFromQuery.convQueryTriVec, toQueryTriVec, HeapVec.toPacked] using hlt
  rw [tryGet_ok _ _ hltp] at hconv
  cases out with
  | Ok t =>
      refine ⟨t, hrun, ?_⟩
      have hconv' : convRealTernary t = (convRealTriVec self).toPacked.get i.val := by
        simpa [convRealResult] using hconv
      rw [HeapVec.toPacked_get (convRealTriVec self) i.val hlt] at hconv'
      exact hconv'
  | Err e => simp [convRealResult] at hconv

theorem real_try_get_wrapper_eq (self : extract_packed.trit_core.bulk.TriVec) (i : Usize) :
    extract_packed.real_try_get self i =
      extract_packed.trit_core.bulk.TriVec.try_get self i := by
  unfold extract_packed.real_try_get
  rfl

theorem real_get_lt (self : extract_packed.trit_core.bulk.TriVec) (i : Usize)
    (hinv : RealReadLocalInv self) (hlt : i.val < self.len.val) :
    ∃ t : extract_packed.trit_core.value.Ternary,
      extract_packed.real_get self i = ok t ∧
      convRealTernary t = (convRealTriVec self).get i.val := by
  obtain ⟨t, htry, hconv⟩ := real_try_get_lt self i hinv hlt
  refine ⟨t, ?_, hconv⟩
  unfold extract_packed.real_get extract_packed.trit_core.bulk.TriVec.get
  rw [← real_try_get_wrapper_eq self i, htry]
  simp only [Std.bind_ok]
  rw [real_unwrap_or_else_ok]

theorem real_get_ge_panic (self : extract_packed.trit_core.bulk.TriVec) (i : Usize)
    (hge : self.len.val ≤ i.val) :
    extract_packed.real_get self i = fail .panic := by
  have htry := real_try_get_ge_err self i hge
  unfold extract_packed.real_get extract_packed.trit_core.bulk.TriVec.get
  rw [← real_try_get_wrapper_eq self i, htry]
  simp only [Std.bind_ok]
  rw [real_unwrap_or_else_err]
  exact real_get_closure_panic _

end ExtractPackedRealGetProof
