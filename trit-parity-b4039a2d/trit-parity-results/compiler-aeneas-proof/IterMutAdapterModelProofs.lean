import Aeneas

open Aeneas Aeneas.Std Result ControlFlow Error
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 1000000
set_option maxRecDepth 4096

namespace IterMutModelProof

-- Adapter definitions copied verbatim from ExtractAdaptedRealNotConcrete.lean (round21 real `not` model).

def enumerateIterMutBack {T : Type _} (idx : Nat)
    (e : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T))
    (opt : Option (Usize × T)) :
    core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T) :=
  match opt with
  | none => e
  | some p => { e with iter := { e.iter with slice := e.iter.slice.setAtNat idx p.2 } }

def enumerateIterMutNext {T : Type _}
    (iter : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T)) :
    Result (Option (Usize × T) ×
      core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T) ×
      (core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T) →
        Option (Usize × T) →
        core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T))) :=
  if h : iter.iter.i < iter.iter.slice.val.length then
    let x := iter.iter.slice.val[iter.iter.i]'h
    let idx := iter.iter.i
    do
      let count' ← iter.count + 1#usize
      let iter1 : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T) :=
        { iter := { iter.iter with i := idx + 1 }, count := count' }
      ok (some (iter.count, x), iter1, enumerateIterMutBack idx)
  else
    ok (none, iter, enumerateIterMutBack iter.iter.i)

def enumerateIterMutStart {T : Type _} (im : core.slice.iter.IterMut T) :
    Result (core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T) ×
      (core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T) →
        core.slice.iter.IterMut T)) :=
  ok ({ iter := im, count := 0#usize }, fun e => e.iter)

theorem slice_setAtNat_val (s : Slice T) (i : Nat) (y : T) :
    (s.setAtNat i y).val = s.val.set i y := by
  unfold Slice.setAtNat
  rw [Slice.from_val]

theorem enumerateIterMutBack_none (idx : Nat)
    (e : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T)) :
    enumerateIterMutBack idx e none = e := rfl

theorem enumerateIterMutBack_some_val (idx : Nat)
    (e : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T)) (i : Usize) (y : T) :
    (enumerateIterMutBack idx e (some (i, y))).iter.slice.val = e.iter.slice.val.set idx y := by
  simp [enumerateIterMutBack, slice_setAtNat_val]

theorem enumerateIterMutBack_ignores_returned_index (idx : Nat)
    (e : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T)) (i1 i2 : Usize) (y : T) :
    enumerateIterMutBack idx e (some (i1, y)) = enumerateIterMutBack idx e (some (i2, y)) := rfl

theorem enumerateIterMutBack_none_slice_val (idx : Nat)
    (e : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T)) :
    (enumerateIterMutBack idx e none).iter.slice.val = e.iter.slice.val := rfl

theorem list_set_comm_val {α : Type _} (l : List α) (i j : Nat) (a b : α) (hij : i ≠ j) :
    (l.set i a).set j b = (l.set j b).set i a := by
  apply List.ext_getElem
  · simp [List.length_set]
  · intro k h1 h2
    simp only [List.getElem_set]
    split_ifs <;> simp_all

theorem enumerateIterMutBack_writebacks_commute (idx1 idx2 : Nat) (hij : idx1 ≠ idx2)
    (e : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T))
    (i1 i2 : Usize) (y1 y2 : T) :
    (enumerateIterMutBack idx1 (enumerateIterMutBack idx2 e (some (i2, y2))) (some (i1, y1))).iter.slice.val =
      (enumerateIterMutBack idx2 (enumerateIterMutBack idx1 e (some (i1, y1))) (some (i2, y2))).iter.slice.val := by
  simp only [enumerateIterMutBack_some_val]
  exact list_set_comm_val _ idx2 idx1 y2 y1 (Ne.symm hij)

theorem usize_succ_add_eq_ok (u : Usize)
    (hb : u.val + (1#usize).val < 2 ^ UScalarTy.Usize.numBits) :
    ∃ c : Usize, u + 1#usize = ok c ∧ c.val = u.val + 1 := by
  have hlt : u.val + 1 < 2 ^ System.Platform.numBits := by
    change u.val + 1 < 2 ^ UScalarTy.Usize.numBits at hb
    exact hb
  refine ⟨UScalar.ofNatCore (u.val + (1#usize).val) hb, ?_, ?_⟩
  · show UScalar.add u 1#usize = _
    unfold UScalar.add UScalar.tryMk
    simp [UScalar.tryMkOpt, hlt, Result.ofOption]
  · simp [UScalar.ofNatCore_val_eq]

theorem enumerateIterMutNext_lt_spec
    (iter : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T))
    (h : iter.iter.i < iter.iter.slice.val.length)
    (hb : iter.count.val + (1#usize).val < 2 ^ UScalarTy.Usize.numBits) :
    ∃ it1 back,
      enumerateIterMutNext iter = ok (some (iter.count, iter.iter.slice.val[iter.iter.i]'h), it1, back) ∧
      it1.iter.i = iter.iter.i + 1 ∧
      it1.iter.slice.val = iter.iter.slice.val ∧
      it1.count.val = iter.count.val + 1 ∧
      (∀ e' opt, back e' opt = enumerateIterMutBack iter.iter.i e' opt) := by
  obtain ⟨c, hcadd, hcval⟩ := usize_succ_add_eq_ok iter.count hb
  refine ⟨{ iter := { iter.iter with i := iter.iter.i + 1 }, count := c },
    enumerateIterMutBack iter.iter.i, ?_, ?_, ?_, ?_, ?_⟩
  · unfold enumerateIterMutNext
    simp only [h, ↓reduceDIte]
    simp only [hcadd, Std.bind_ok]
  · rfl
  · rfl
  · change c.val = iter.count.val + 1
    exact hcval
  · intro e' opt
    rfl

theorem enumerateIterMutNext_ge_none
    (iter : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T))
    (hge : iter.iter.slice.val.length ≤ iter.iter.i) :
    enumerateIterMutNext iter = ok (none, iter, enumerateIterMutBack iter.iter.i) := by
  have hnot : ¬ iter.iter.i < iter.iter.slice.val.length := by omega
  unfold enumerateIterMutNext
  simp [hnot]

theorem enumerateIterMutStart_spec (im : core.slice.iter.IterMut T) :
    enumerateIterMutStart im = ok ({ iter := im, count := 0#usize }, fun e => e.iter) := rfl

/-! ## Formal exclusive-loan mutable iterator state machine (`IterMut` contract model) -/

def nthOpt {α : Type _} (l : List α) (j : Nat) : Option α :=
  match l, j with
  | [], _ => none
  | x :: _, 0 => some x
  | _ :: xs, j + 1 => nthOpt xs j

theorem option_eq_none_or_some {α : Type _} (o : Option α) :
    o = none ∨ ∃ a, o = some a := by
  cases o with
  | none => exact Or.inl rfl
  | some a => exact Or.inr ⟨a, rfl⟩

theorem nthOpt_lt {α : Type _} (l : List α) (j : Nat) (h : j < l.length) :
    nthOpt l j = some (l[j]'h) := by
  induction l generalizing j with
  | nil => simp at h
  | cons a l ih =>
      cases j with
      | zero => rfl
      | succ j =>
          have hj : j < l.length := by simp at h; omega
          exact ih j hj

theorem nthOpt_set_self {α : Type _} (l : List α) (i : Nat) (x : α) (hi : i < l.length) :
    nthOpt (l.set i x) i = some x := by
  induction l generalizing i with
  | nil => simp at hi
  | cons a l ih =>
      cases i with
      | zero => rfl
      | succ i =>
          simp only [List.set, nthOpt]
          apply ih
          simp at hi
          omega

theorem nthOpt_set_ne {α : Type _} (l : List α) (i : Nat) (x : α) (j : Nat)
    (hij : i ≠ j) (hi : i < l.length) (hj : j < l.length) :
    nthOpt (l.set i x) j = nthOpt l j := by
  induction l generalizing i j with
  | nil => simp at hi
  | cons a l ih =>
      cases i with
      | zero =>
          cases j with
          | zero => exact (hij rfl).elim
          | succ j => rfl
      | succ i =>
          cases j with
          | zero => rfl
          | succ j =>
              simp only [List.set, nthOpt]
              apply ih
              · intro h; exact hij (by omega)
              · simp at hi; omega
              · simp at hj; omega

structure LoanState (T : Type _) where
  buf : List T
  cursor : Nat
  loanIdx : Option Nat

def WfLoan (s : LoanState T) : Prop :=
  s.cursor ≤ s.buf.length ∧
  (match s.loanIdx with | none => True | some i => i < s.buf.length ∧ i + 1 = s.cursor)

def mNext (s : LoanState T) : Option (LoanState T × Option (Nat × T)) :=
  match s.loanIdx with
  | some _ => none
  | none =>
      if s.cursor < s.buf.length then
        some ({ s with cursor := s.cursor + 1, loanIdx := some s.cursor },
              (nthOpt s.buf s.cursor).map (fun x => (s.cursor, x)))
      else
        some ({ s with loanIdx := none }, none)

def mLoanWrite (s : LoanState T) (tok : Nat) (v : T) : Option (LoanState T) :=
  match s.loanIdx with
  | some t => if t = tok then some { s with buf := s.buf.set tok v } else none
  | none => none

def mLoanEnd (s : LoanState T) (tok : Nat) : Option (LoanState T) :=
  match s.loanIdx with
  | some t => if t = tok then some { s with loanIdx := none } else none
  | none => none

theorem mNext_rejected_with_live_loan (s : LoanState T) (t : Nat) (h : s.loanIdx = some t) :
    mNext s = none := by
  simp [mNext, h]

theorem mNext_idle_some_spec (s : LoanState T) (hloan : s.loanIdx = none)
    (hlt : s.cursor < s.buf.length) :
    mNext s = some ({ s with cursor := s.cursor + 1, loanIdx := some s.cursor },
      some (s.cursor, s.buf[s.cursor]'hlt)) := by
  unfold mNext
  simp only [hloan]
  simp only [hlt, ↓reduceIte]
  rw [nthOpt_lt s.buf s.cursor hlt]
  rfl

theorem mNext_idle_exhausted_spec (s : LoanState T) (hloan : s.loanIdx = none)
    (hge : s.buf.length ≤ s.cursor) :
    mNext s = some ({ s with loanIdx := none }, none) := by
  have hnot : ¬ s.cursor < s.buf.length := by omega
  simp [mNext, hloan, hnot]

theorem mLoanWrite_some_fields {s s' : LoanState T} {tok : Nat} {v : T}
    (h : mLoanWrite s tok v = some s') :
    s.loanIdx = some tok ∧ s'.buf = s.buf.set tok v ∧ s'.cursor = s.cursor ∧ s'.loanIdx = some tok := by
  rcases option_eq_none_or_some s.loanIdx with hnone | hex
  · simp [mLoanWrite, hnone] at h
  · obtain ⟨t, hloan⟩ := hex
    unfold mLoanWrite at h
    simp only [hloan] at h
    by_cases ht : t = tok
    · subst tok
      simp only [↓reduceIte] at h
      have hs' := Option.some.inj h
      subst s'
      exact ⟨hloan, rfl, rfl, by simp [hloan]⟩
    · simp [ht] at h

theorem mLoanWrite_wrong_token_none (s : LoanState T) (t tok : Nat) (v : T)
    (hloan : s.loanIdx = some t) (ht : t ≠ tok) :
    mLoanWrite s tok v = none := by
  simp [mLoanWrite, hloan, ht]

theorem mLoanWrite_no_loan_none (s : LoanState T) (tok : Nat) (v : T)
    (hloan : s.loanIdx = none) : mLoanWrite s tok v = none := by
  simp [mLoanWrite, hloan]

theorem mLoanEnd_some_fields {s s' : LoanState T} {tok : Nat}
    (h : mLoanEnd s tok = some s') :
    s.loanIdx = some tok ∧ s'.loanIdx = none ∧ s'.buf = s.buf ∧ s'.cursor = s.cursor := by
  rcases option_eq_none_or_some s.loanIdx with hnone | hex
  · simp [mLoanEnd, hnone] at h
  · obtain ⟨t, hloan⟩ := hex
    unfold mLoanEnd at h
    simp only [hloan] at h
    by_cases ht : t = tok
    · subst tok
      simp only [↓reduceIte] at h
      have hs' := Option.some.inj h
      subst s'
      exact ⟨hloan, rfl, rfl, rfl⟩
    · simp [ht] at h

theorem mLoanEnd_wrong_token_none (s : LoanState T) (t tok : Nat)
    (hloan : s.loanIdx = some t) (ht : t ≠ tok) :
    mLoanEnd s tok = none := by
  simp [mLoanEnd, hloan, ht]

theorem WfLoan_loan_info (s : LoanState T) (hwf : WfLoan s) {tok : Nat}
    (hloan : s.loanIdx = some tok) : tok < s.buf.length ∧ tok + 1 = s.cursor := by
  unfold WfLoan at hwf
  simp only [hloan] at hwf
  exact hwf.2

theorem mNext_preserves_WfLoan {s : LoanState T} {s' : LoanState T} {item : Option (Nat × T)}
    (hwf : WfLoan s) (h : mNext s = some (s', item)) : WfLoan s' := by
  have hc_le := hwf.1
  rcases option_eq_none_or_some s.loanIdx with hnone | hex
  · simp only [mNext, hnone] at h
    by_cases hlt : s.cursor < s.buf.length
    · simp only [hlt, ↓reduceIte] at h
      have hs' := Prod.mk.injEq _ _ _ _ |>.mp (Option.some.inj h)
      have hs'eq : s' = { s with cursor := s.cursor + 1, loanIdx := some s.cursor } := hs'.1.symm
      subst s'
      unfold WfLoan
      simp only
      constructor
      · omega
      · simp [hlt]
    · simp only [hlt, ↓reduceIte] at h
      have hs' := Prod.mk.injEq _ _ _ _ |>.mp (Option.some.inj h)
      have hs'eq : s' = { s with loanIdx := none } := hs'.1.symm
      subst s'
      unfold WfLoan
      exact ⟨by omega, by simp⟩
  · obtain ⟨t, ht⟩ := hex
    simp [mNext, ht] at h

theorem mLoanWrite_preserves_WfLoan {s s' : LoanState T} {tok : Nat} {v : T}
    (hwf : WfLoan s) (h : mLoanWrite s tok v = some s') : WfLoan s' := by
  obtain ⟨hloan, hbuf, hcur, hli⟩ := mLoanWrite_some_fields h
  have hinfo := WfLoan_loan_info s hwf hloan
  have hc_le := hwf.1
  unfold WfLoan
  rw [hcur, hbuf, List.length_set, hli]
  simp only
  exact ⟨hc_le, by omega⟩

theorem mLoanEnd_preserves_WfLoan {s s' : LoanState T} {tok : Nat}
    (hwf : WfLoan s) (h : mLoanEnd s tok = some s') : WfLoan s' := by
  obtain ⟨hloan, hli, hbuf, hcur⟩ := mLoanEnd_some_fields h
  have hc_le := hwf.1
  unfold WfLoan
  rw [hcur, hbuf, hli]
  exact ⟨hc_le, by simp⟩


theorem mLoanWrite_self_loan_eq (s : LoanState T) (tok : Nat) (v : T)
    (hloan : s.loanIdx = some tok) :
    mLoanWrite s tok v = some { s with buf := s.buf.set tok v } := by
  simp [mLoanWrite, hloan]

theorem mLoanEnd_self_loan_eq (s : LoanState T) (tok : Nat)
    (hloan : s.loanIdx = some tok) :
    mLoanEnd s tok = some { s with loanIdx := none } := by
  simp [mLoanEnd, hloan]

theorem mLoanWrite_loan_index_value {s s' : LoanState T} {tok : Nat} {v : T}
    (hwf : WfLoan s) (hloan : s.loanIdx = some tok)
    (hwr : mLoanWrite s tok v = some s') :
    nthOpt s'.buf tok = some v := by
  obtain ⟨hloan2, hbuf, hcur, hli⟩ := mLoanWrite_some_fields hwr
  have hinfo := WfLoan_loan_info s hwf hloan2
  rw [hbuf]
  exact nthOpt_set_self s.buf tok v hinfo.1

theorem mLoanWrite_other_index_unchanged {s s' : LoanState T} {tok : Nat} {v : T} {j : Nat}
    (hwf : WfLoan s) (hloan : s.loanIdx = some tok)
    (hwr : mLoanWrite s tok v = some s')
    (hj : j < s.buf.length) (hj_ne : j ≠ tok) :
    nthOpt s'.buf j = nthOpt s.buf j := by
  obtain ⟨hloan2, hbuf, hcur, hli⟩ := mLoanWrite_some_fields hwr
  have hinfo := WfLoan_loan_info s hwf hloan2
  rw [hbuf]
  exact nthOpt_set_ne s.buf tok v j (Ne.symm hj_ne) hinfo.1 hj

/-- Full exclusive-loan cycle: borrow -> write through loan -> end loan -> next borrow.
The earlier write persists, indices strictly advance, and `WfLoan` holds throughout. -/
theorem loan_cycle_write_persists_and_next_advances {s : LoanState T} {v : T}
    (hwf : WfLoan s) (hloan : s.loanIdx = none) (hlt : s.cursor < s.buf.length)
    (hlt2 : s.cursor + 1 < s.buf.length) :
    ∃ (s1 s2 s3 s4 : LoanState T) (x2 : T),
      mNext s = some (s1, some (s.cursor, s.buf[s.cursor]'hlt)) ∧
      mLoanWrite s1 s.cursor v = some s2 ∧
      mLoanEnd s2 s.cursor = some s3 ∧
      mNext s3 = some (s4, some (s.cursor + 1, x2)) ∧
      nthOpt s4.buf s.cursor = some v ∧
      s4.loanIdx = some (s.cursor + 1) ∧
      s4.cursor = s.cursor + 2 ∧
      WfLoan s4 := by
  let s1 : LoanState T := { s with cursor := s.cursor + 1, loanIdx := some s.cursor }
  have hs1_next : mNext s = some (s1, some (s.cursor, s.buf[s.cursor]'hlt)) :=
    mNext_idle_some_spec s hloan hlt
  have hs1_wf : WfLoan s1 := mNext_preserves_WfLoan hwf hs1_next
  have hs1_loan : s1.loanIdx = some s.cursor := rfl
  have hs1_buf : s1.buf = s.buf := rfl
  have hs1_cur : s1.cursor = s.cursor + 1 := rfl
  let s2 : LoanState T := { s1 with buf := s1.buf.set s.cursor v }
  have hs2_wr : mLoanWrite s1 s.cursor v = some s2 :=
    mLoanWrite_self_loan_eq s1 s.cursor v hs1_loan
  have hs2_wf : WfLoan s2 := mLoanWrite_preserves_WfLoan hs1_wf hs2_wr
  have hs2_loan : s2.loanIdx = some s.cursor := by
    have h := (mLoanWrite_some_fields hs2_wr).2.2.2
    exact h
  have hs2_buf_len : s2.buf.length = s.buf.length := by
    show (s.buf.set s.cursor v).length = s.buf.length
    exact List.length_set
  let s3 : LoanState T := { s2 with loanIdx := none }
  have hs3_end : mLoanEnd s2 s.cursor = some s3 :=
    mLoanEnd_self_loan_eq s2 s.cursor hs2_loan
  have hs3_wf : WfLoan s3 := mLoanEnd_preserves_WfLoan hs2_wf hs3_end
  have hs3_loan : s3.loanIdx = none := by
    have h := (mLoanEnd_some_fields hs3_end).2.1
    exact h
  have hs3_buf_len : s3.buf.length = s.buf.length := by
    have h := (mLoanEnd_some_fields hs3_end).2.2.1
    omega
  have hs3_cur : s3.cursor = s.cursor + 1 := by
    have h1 := (mLoanEnd_some_fields hs3_end).2.2.2
    have h2 : s2.cursor = s.cursor + 1 := by
      have hh := (mLoanWrite_some_fields hs2_wr).2.2.1
      omega
    omega
  have hlt3 : s3.cursor < s3.buf.length := by omega
  let x2 : T := s3.buf[s3.cursor]'hlt3
  have hs4_next : mNext s3 = some ({ s3 with cursor := s3.cursor + 1, loanIdx := some s3.cursor }, some (s3.cursor, x2)) :=
    mNext_idle_some_spec s3 hs3_loan hlt3
  refine ⟨s1, s2, s3, { s3 with cursor := s3.cursor + 1, loanIdx := some s3.cursor }, x2,
    hs1_next, hs2_wr, hs3_end, hs4_next, ?_, rfl, ?_, ?_⟩
  · have hs2_val : nthOpt s2.buf s.cursor = some v :=
      mLoanWrite_loan_index_value hs1_wf hs1_loan hs2_wr
    have hs2_loan_info : s2.loanIdx = some s.cursor := hs2_loan
    -- s3.buf = s2.buf (from loan end): prove via mLoanEnd_some_fields on hs3_end
    have hs3_buf_eq : s3.buf = s2.buf := (mLoanEnd_some_fields hs3_end).2.2.1
    -- final buffer after next (no write through next loan yet) is s3.buf
    show nthOpt s3.buf s.cursor = some v
    rw [hs3_buf_eq]
    exact hs2_val
  · change s3.cursor + 1 = s.cursor + 2
    omega
  · exact mNext_preserves_WfLoan hs3_wf hs4_next

/-- Adapter single-step (`enumerateIterMutNext` + writeback / no-writeback) agrees with the
formal exclusive-loan state machine cycle on yielded value, cursor, loan token, and post-write buffer. -/
theorem enumerateIterMut_matches_loan_cycle
    (iter : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T))
    (s : LoanState T) (hcur : iter.iter.i = s.cursor)
    (hbuf : iter.iter.slice.val = s.buf) (hloan : s.loanIdx = none)
    (hlt : s.cursor < s.buf.length)
    (hb : iter.count.val + (1#usize).val < 2 ^ UScalarTy.Usize.numBits) :
    ∃ (x : T)
      (it1 : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T))
      (back : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T) →
        Option (Usize × T) →
        core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T))
      (ls1 : LoanState T),
      enumerateIterMutNext iter = ok (some (iter.count, x), it1, back) ∧
      nthOpt iter.iter.slice.val iter.iter.i = some x ∧
      mNext s = some (ls1, some (s.cursor, x)) ∧
      it1.iter.i = ls1.cursor ∧
      ls1.loanIdx = some s.cursor ∧
      ls1.cursor = s.cursor + 1 ∧
      (∀ y : T, ∃ ls2 : LoanState T,
        mLoanWrite ls1 s.cursor y = some ls2 ∧
        (back it1 (some (iter.count, y))).iter.slice.val = ls2.buf) ∧
      (back it1 none).iter.slice.val = s.buf := by
  have hiter : iter.iter.i < iter.iter.slice.val.length := by
    rw [hcur, hbuf]
    exact hlt
  obtain ⟨it1, back, hrun, hi, hslice, hcnt, hback⟩ := enumerateIterMutNext_lt_spec iter hiter hb
  let x : T := iter.iter.slice.val[iter.iter.i]'hiter
  have hrun' : enumerateIterMutNext iter = ok (some (iter.count, x), it1, back) := hrun
  have hnx_iter : nthOpt iter.iter.slice.val iter.iter.i = some x := nthOpt_lt _ _ hiter
  let ls1 : LoanState T := { s with cursor := s.cursor + 1, loanIdx := some s.cursor }
  have hmn_s : mNext s = some (ls1, some (s.cursor, s.buf[s.cursor]'hlt)) := mNext_idle_some_spec s hloan hlt
  have hx_eq : x = s.buf[s.cursor]'hlt := by
    have h1 := hnx_iter
    have h2 := nthOpt_lt s.buf s.cursor hlt
    have h3 : nthOpt iter.iter.slice.val iter.iter.i = nthOpt s.buf s.cursor := by
      rw [hbuf, hcur]
    have h4 : some x = some (s.buf[s.cursor]'hlt) := by
      rw [← h1, h3]
      exact h2
    exact Option.some.inj h4
  have hmn' : mNext s = some (ls1, some (s.cursor, x)) := by
    rw [hx_eq]
    exact hmn_s
  refine ⟨x, it1, back, ls1, hrun', hnx_iter, hmn', ?_, rfl, rfl, ?_, ?_⟩
  · rw [hi, hcur]
  · intro y
    let ls2 : LoanState T := { ls1 with buf := ls1.buf.set s.cursor y }
    have hls1_loan : ls1.loanIdx = some s.cursor := rfl
    have hmw : mLoanWrite ls1 s.cursor y = some ls2 :=
      mLoanWrite_self_loan_eq ls1 s.cursor y hls1_loan
    refine ⟨ls2, hmw, ?_⟩
    have hb_apply := hback it1 (some (iter.count, y))
    rw [hb_apply, enumerateIterMutBack_some_val]
    -- goal: (it1.iter.slice.val).set iter.iter.i y = ls2.buf
    have hls2_buf : ls2.buf = s.buf.set s.cursor y := by
      show (ls1.buf.set s.cursor y) = s.buf.set s.cursor y
      rfl
    rw [hls2_buf, hslice, hbuf, hcur]
  · have hb_apply := hback it1 none
    rw [hb_apply, enumerateIterMutBack_none_slice_val, hslice, hbuf]

end IterMutModelProof
