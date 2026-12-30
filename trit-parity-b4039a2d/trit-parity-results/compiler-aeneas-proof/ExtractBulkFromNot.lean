import ExtractBulkNotHelpers
import ExtractBulkShared

namespace ExtractBulkFromNot

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractBulkProof
open ExtractBulkFromBools
open ExtractPackedProof
open ExtractBulkShared

theorem not_body_step_some (self : extract_bulk_not.TriVec) (idx : Nat)
    (hi : idx < self.ones.val.length)
    (hinv : NotLocalInv self)
    (hcount : idx < 2 ^ UScalarTy.Usize.numBits)
    (mask : Std.U64) (hmask : mask.bv = TriPlane.lastMask self.len.val)
    (back : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64) →
      core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64)) :
    ∃ (hcount' : idx + 1 < 2 ^ UScalarTy.Usize.numBits) (ones1 : Std.U64),
      extract_bulk_not.TriVec.not_loop.body self.len self.unknowns mask
          (NotIterState self.ones.slice idx hcount) back =
        ok (ControlFlow.cont
          (NotIterState self.ones.slice (idx + 1) hcount',
           fun e => back (extract_bulk_not.enumerateIterMutBack idx e
             (some (Usize.ofNatCore idx hcount, ones1))))) ∧
      ones1.bv = HeapVec.notWord (convNotTriVec self) idx := by
  have hi' : idx < self.ones.slice.val.length := hi
  obtain ⟨hcount', henum⟩ := enumerateIterMutNext_some self.ones.slice idx hi' hcount
  refine ⟨hcount', ?_⟩
  unfold extract_bulk_not.TriVec.not_loop.body
  rw [henum]
  simp only [Std.bind_ok]
  change ∃ ones1 : Std.U64,
    (do
      let o2 ← extract_bulk_not.core.option.Option.as_ref self.unknowns
      let x ← extract_bulk_not.core.option.Option.map_or
        extract_bulk_not.TriVec.not.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64
        o2 0#u64 (Usize.ofNatCore idx hcount)
      let i1 ← lift (self.ones.slice.val[idx]'hi' ||| x)
      let i2 ← lift (~~~ i1)
      let i3 ← extract_bulk_not.mask_of (Usize.ofNatCore idx hcount) self.len mask
      let ones1 ← lift (i2 &&& i3)
      ok (cont (NotIterState self.ones.slice (idx + 1) hcount',
        fun e => back (extract_bulk_not.enumerateIterMutBack idx e
          (some (Usize.ofNatCore idx hcount, ones1)))))) =
    ok (cont (NotIterState self.ones.slice (idx + 1) hcount',
      fun e => back (extract_bulk_not.enumerateIterMutBack idx e
        (some (Usize.ofNatCore idx hcount, ones1))))) ∧
    ones1.bv = HeapVec.notWord (convNotTriVec self) idx
  have hhones : (convNotTriVec self).ones = localWords self.ones.val := rfl
  have hgetones : ((convNotTriVec self).ones[idx]?).getD 0 =
      (self.ones.slice.val[idx]'hi').bv := by
    rw [hhones]
    unfold localWords
    rw [List.getElem?_map, List.getElem?_eq_getElem hi]
    rfl
  obtain ⟨z, hmaskz, hzbv⟩ := mask_of_refines (Usize.ofNatCore idx hcount) self.len mask
    (by
      change idx + 1 < 2 ^ UScalarTy.Usize.numBits
      exact succ_lt_usizeBits_of_lt_length self.ones.slice hi')
  cases hu : self.unknowns with
  | none =>
    let ones1 : Std.U64 := (~~~ (self.ones.slice.val[idx]'hi' ||| 0#u64)) &&& z
    refine ⟨ones1, ?_, ?_⟩
    · rw [option_as_ref_eq]
      simp only [Std.bind_ok]
      rw [option_map_or_none]
      simp only [Std.bind_ok]
      rw [hmaskz]
      simp only [lift, Std.bind_ok]
      rfl
    · dsimp only [ones1]
      rw [show U64.bv (~~~ (self.ones.slice.val[idx]'hi' ||| 0#u64) &&& z) =
          U64.bv (~~~ (self.ones.slice.val[idx]'hi' ||| 0#u64)) &&& U64.bv z from
        UScalar.bv_and _ _]
      rw [show U64.bv (~~~ (self.ones.slice.val[idx]'hi' ||| 0#u64)) =
          ~~~ (U64.bv (self.ones.slice.val[idx]'hi' ||| 0#u64)) from
        UScalar.bv_not _]
      have horzero : U64.bv (self.ones.slice.val[idx]'hi' ||| 0#u64) =
          U64.bv (self.ones.slice.val[idx]'hi') := by
        rw [show U64.bv (self.ones.slice.val[idx]'hi' ||| 0#u64) =
            U64.bv (self.ones.slice.val[idx]'hi') ||| U64.bv (0#u64) from
          UScalar.bv_or _ _]
        have hz : U64.bv (0#u64) = (0#64 : Word64) := rfl
        rw [hz, BitVec.or_zero]
      rw [horzero, hzbv]
      rw [Usize.ofNatCore_val_eq hcount]
      rw [hmask]
      have hunk : (convNotTriVec self).unknowns = none := by
        dsimp [convNotTriVec]
        rw [hu]
      unfold HeapVec.notWord
      rw [hgetones, hunk]
      rw [show HeapVec.optionWordAt none idx = (0 : Word64) from rfl]
      dsimp only [convNotTriVec]
      change ~~~((↑self.ones.slice)[idx].bv) &&&
          maskOf idx (↑self.len) (lastMask ↑self.len) =
        ~~~(((↑self.ones.slice)[idx].bv) ||| (0#64 : BitVec 64)) &&&
          maskOf idx (↑self.len) (lastMask ↑self.len)
      rw [BitVec.or_zero]
  | some planes =>
    have hplanes_len : planes.val.length = self.ones.val.length := by
      have h2 := hinv.2
      rw [hu] at h2
      exact h2
    have hwlt : (Usize.ofNatCore idx hcount).val < planes.val.length := by
      rw [Usize.ofNatCore_val_eq hcount, hplanes_len]
      exact hi
    have hcall := not_closure_index planes (Usize.ofNatCore idx hcount) hwlt
    let ones1 : Std.U64 :=
      (~~~ (self.ones.slice.val[idx]'hi' |||
        planes.val[(Usize.ofNatCore idx hcount).val]'hwlt)) &&& z
    refine ⟨ones1, ?_, ?_⟩
    · rw [option_as_ref_eq]
      simp only [Std.bind_ok]
      rw [option_map_or_some]
      simp only [hcall]
      simp only [Std.bind_ok]
      rw [hmaskz]
      simp only [lift, Std.bind_ok]
      rfl
    · have hwordunk_w : U64.bv
          (planes.val[(Usize.ofNatCore idx hcount).val]'hwlt) =
          heapWordAt (localWords planes.val) (Usize.ofNatCore idx hcount).val := by
        have hltloc : (Usize.ofNatCore idx hcount).val <
            (localWords planes.val).length := by
          simpa [localWords] using hwlt
        rw [heapWordAt_of_lt (localWords planes.val) _ hltloc]
        simp [localWords]
      have hwval : (Usize.ofNatCore idx hcount).val = idx :=
        Usize.ofNatCore_val_eq hcount
      dsimp only [ones1]
      rw [show U64.bv (~~~ (self.ones.slice.val[idx]'hi' |||
            planes.val[(Usize.ofNatCore idx hcount).val]'hwlt) &&& z) =
          U64.bv (~~~ (self.ones.slice.val[idx]'hi' |||
            planes.val[(Usize.ofNatCore idx hcount).val]'hwlt)) &&& U64.bv z from
        UScalar.bv_and _ _]
      rw [show U64.bv (~~~ (self.ones.slice.val[idx]'hi' |||
            planes.val[(Usize.ofNatCore idx hcount).val]'hwlt)) =
          ~~~ (U64.bv (self.ones.slice.val[idx]'hi' |||
            planes.val[(Usize.ofNatCore idx hcount).val]'hwlt)) from
        UScalar.bv_not _]
      rw [show U64.bv (self.ones.slice.val[idx]'hi' |||
            planes.val[(Usize.ofNatCore idx hcount).val]'hwlt) =
          U64.bv (self.ones.slice.val[idx]'hi') |||
            U64.bv (planes.val[(Usize.ofNatCore idx hcount).val]'hwlt) from
        UScalar.bv_or _ _]
      rw [hwordunk_w]
      rw [hwval]
      rw [hzbv]
      rw [hwval]
      rw [hmask]
      have hunk : (convNotTriVec self).unknowns = some (localWords planes.val) := by
        dsimp [convNotTriVec]
        rw [hu]
      unfold HeapVec.notWord
      rw [hgetones, hunk]
      rw [show HeapVec.optionWordAt (some (localWords planes.val)) idx =
          heapWordAt (localWords planes.val) idx from rfl]
      dsimp only [convNotTriVec]

theorem not_body_step_none (self : extract_bulk_not.TriVec) (idx : Nat)
    (hnot : ¬ idx < self.ones.val.length)
    (hcount : idx < 2 ^ UScalarTy.Usize.numBits) (mask : Std.U64)
    (back : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64) →
      core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64)) :
    extract_bulk_not.TriVec.not_loop.body self.len self.unknowns mask
        (NotIterState self.ones.slice idx hcount) back =
      ok (ControlFlow.done (back (NotIterState self.ones.slice idx hcount))) := by
  have hnot' : ¬ idx < self.ones.slice.val.length := hnot
  have henum := enumerateIterMutNext_none self.ones.slice idx hnot' hcount
  unfold extract_bulk_not.TriVec.not_loop.body
  rw [henum]
  simp only [Std.bind_ok]
  rfl

theorem not_loop_correct_aux (self : extract_bulk_not.TriVec) (mask : Std.U64)
    (hmask : mask.bv = TriPlane.lastMask self.len.val)
    (hinv : NotLocalInv self) :
    ∀ (rem : Nat) (idx : Nat) (hcount : idx < 2 ^ UScalarTy.Usize.numBits)
      (back : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64) →
        core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64)),
      idx ≤ self.ones.val.length →
      self.ones.val.length - idx = rem →
      NotBackSpec (convNotTriVec self) idx back →
      ∃ r : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64),
        extract_bulk_not.TriVec.not_loop
            (NotIterState self.ones.slice idx hcount) back
            self.len self.unknowns mask = ok r ∧
        r.iter.slice.val.length = self.ones.val.length ∧
        ∀ j, wordBv? r.iter.slice.val j =
          if j < self.ones.val.length then
            some (HeapVec.notWord (convNotTriVec self) j)
          else none := by
  intro rem
  induction rem with
  | zero =>
    intro idx hcount back hle hrem hback
    have hlen_eq : idx = self.ones.val.length := by omega
    have hnot : ¬ idx < self.ones.val.length := by omega
    let e := NotIterState self.ones.slice idx hcount
    have hbody0 := not_body_step_none self idx hnot hcount mask back
    have hbody : extract_bulk_not.TriVec.not_loop.body self.len self.unknowns mask
        e back = ok (ControlFlow.done (back e)) := by
      simpa [e] using hbody0
    have hiterlen : e.iter.slice.val.length = (convNotTriVec self).ones.length := by
      simp [e, NotIterState, convNotTriVec, localWords, alloc.vec.Vec.val]
    obtain ⟨hb_i, hb_c, hb_len, hb_word⟩ := hback e hiterlen
    refine ⟨back e, ?_, ?_, ?_⟩
    · have hloopdef : extract_bulk_not.TriVec.not_loop e back
          self.len self.unknowns mask =
          loop (fun x => match x with
            | (iter1, back1) => extract_bulk_not.TriVec.not_loop.body
                self.len self.unknowns mask iter1 back1) (e, back) := rfl
      rw [hloopdef, loop.eq_1]
      rw [show (match (e, back) with
          | (iter1, back1) => extract_bulk_not.TriVec.not_loop.body
              self.len self.unknowns mask iter1 back1) =
          extract_bulk_not.TriVec.not_loop.body self.len self.unknowns mask e back
          from rfl]
      rw [hbody]
      simp only [Std.bind_ok]
    · have he_len : e.iter.slice.val.length = self.ones.val.length := by
        simp [e, NotIterState, alloc.vec.Vec.val]
      rw [hb_len, he_len]
    · intro j
      have hw := hb_word j
      by_cases hj : j < self.ones.val.length
      · have hjidx : j < idx := by omega
        rw [if_pos hjidx] at hw
        simp [hj, hw]
      · have hjidx : ¬ j < idx := by omega
        rw [if_neg hjidx] at hw
        have hge : e.iter.slice.val.length ≤ j := by
          have he_len : e.iter.slice.val.length = self.ones.val.length := by
            simp [e, NotIterState, alloc.vec.Vec.val]
          omega
        have hnone : wordBv? e.iter.slice.val j = none :=
          wordBv?_none_of_ge e.iter.slice.val hge
        simp [hj, hw, hnone]
  | succ rem ih =>
    intro idx hcount back hle hrem hback
    have hi_lt : idx < self.ones.val.length := by omega
    obtain ⟨hcount', ones1, hbody0, hword⟩ :=
      not_body_step_some self idx hi_lt hinv hcount mask hmask back
    let newBack : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64) →
        core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64) :=
      fun e => back (extract_bulk_not.enumerateIterMutBack idx e
        (some (Usize.ofNatCore idx hcount, ones1)))
    have hbody : extract_bulk_not.TriVec.not_loop.body self.len self.unknowns mask
        (NotIterState self.ones.slice idx hcount) back =
        ok (ControlFlow.cont (NotIterState self.ones.slice (idx + 1) hcount', newBack)) := by
      simpa [newBack] using hbody0
    have hi_hones : idx < (convNotTriVec self).ones.length := by
      simpa [convNotTriVec, localWords] using hi_lt
    have hback' : NotBackSpec (convNotTriVec self) (idx + 1) newBack :=
      NotBackSpec_step (convNotTriVec self) idx back hback hi_hones
        (Usize.ofNatCore idx hcount) ones1 hword
    obtain ⟨r, hloopNext, hrlen, hrwords⟩ :=
      ih (idx + 1) hcount' newBack (by omega) (by omega) hback'
    refine ⟨r, ?_, hrlen, hrwords⟩
    have hloopdef : extract_bulk_not.TriVec.not_loop
        (NotIterState self.ones.slice idx hcount) back
        self.len self.unknowns mask =
        loop (fun x => match x with
          | (iter1, back1) => extract_bulk_not.TriVec.not_loop.body
              self.len self.unknowns mask iter1 back1)
          (NotIterState self.ones.slice idx hcount, back) := rfl
    rw [hloopdef, loop.eq_1]
    rw [show (match (NotIterState self.ones.slice idx hcount, back) with
        | (iter1, back1) => extract_bulk_not.TriVec.not_loop.body
            self.len self.unknowns mask iter1 back1) =
        extract_bulk_not.TriVec.not_loop.body self.len self.unknowns mask
          (NotIterState self.ones.slice idx hcount) back from rfl]
    rw [hbody]
    simp only [Std.bind_ok]
    rw [← show extract_bulk_not.TriVec.not_loop
        (NotIterState self.ones.slice (idx + 1) hcount') newBack
        self.len self.unknowns mask =
        loop (fun x => match x with
          | (iter1, back1) => extract_bulk_not.TriVec.not_loop.body
              self.len self.unknowns mask iter1 back1)
          (NotIterState self.ones.slice (idx + 1) hcount', newBack) from rfl]
    exact hloopNext

theorem notIterState_zero (s : Slice Std.U64)
    (h0 : 0 < 2 ^ UScalarTy.Usize.numBits) :
    NotIterState s 0 h0 =
      ({ iter := { slice := s, i := 0 }, count := 0#usize } :
        core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64)) := by
  rfl

theorem localWords_not_eq (self : extract_bulk_not.TriVec)
    (r : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64))
    (hrlen : r.iter.slice.val.length = self.ones.val.length)
    (hrwords : ∀ j, wordBv? r.iter.slice.val j =
      if j < self.ones.val.length then
        some (HeapVec.notWord (convNotTriVec self) j)
      else none) :
    localWords r.iter.slice.val =
      List.ofFn (fun w : Fin ((convNotTriVec self).ones.length) =>
        HeapVec.notWord (convNotTriVec self) w.1) := by
  have hlen_self : (convNotTriVec self).ones.length = self.ones.val.length := by
    simp [convNotTriVec, localWords, alloc.vec.Vec.val]
  apply List.ext_getElem
  · simp only [localWords, List.length_map, hrlen, List.length_ofFn, hlen_self]
  · intro i hli hri
    have hli' : i < r.iter.slice.val.length := by simpa [localWords] using hli
    have hi_len : i < self.ones.val.length := by
      rw [← hrlen]
      exact hli'
    have hget := wordBv?_eq_some_of_lt r.iter.slice.val hli'
    have hw := hrwords i
    rw [if_pos hi_len] at hw
    rw [hget] at hw
    have hbv : (r.iter.slice.val[i]'hli').bv =
        HeapVec.notWord (convNotTriVec self) i := Option.some.inj hw
    rw [List.getElem_ofFn]
    simpa [localWords, List.getElem_map] using hbv

theorem not_refines (self : extract_bulk_not.TriVec) (hinv : NotLocalInv self) :
    ∃ self1 : extract_bulk_not.TriVec,
      extract_bulk_not.TriVec.not self = ok self1 ∧
      convNotTriVec self1 = (convNotTriVec self).not ∧
      mutNot (convNotTriVec self) = MutOutcome.ok (convNotTriVec self1) := by
  obtain ⟨z, hlast, hzbv⟩ := not_last_mask_refines self.len
  have h0 : 0 < 2 ^ UScalarTy.Usize.numBits :=
    pow_pos (by decide : 0 < 2) _
  unfold extract_bulk_not.TriVec.not
  rw [hlast]
  simp only [Std.bind_ok]
  simp only [alloc.vec.Vec.deref_mut, lift, Std.bind_ok]
  change ∃ self1 : extract_bulk_not.TriVec,
    (do
      let (im, iter_mut_back) ← core.slice.Slice.iter_mut self.ones.slice
      let (iter, trait_default_back) ← extract_bulk_not.enumerateIterMutStart im
      let back ← extract_bulk_not.TriVec.not_loop iter (fun e => e) self.len self.unknowns z
      ok { len := self.len,
           ones := (fun s => { slice := s }) (iter_mut_back (trait_default_back back)),
           unknowns := self.unknowns }) = ok self1 ∧
    convNotTriVec self1 = (convNotTriVec self).not ∧
    mutNot (convNotTriVec self) = MutOutcome.ok (convNotTriVec self1)
  simp only [core.slice.Slice.iter_mut, Std.bind_ok]
  change ∃ self1 : extract_bulk_not.TriVec,
    (do
      let (iter, trait_default_back) ←
        extract_bulk_not.enumerateIterMutStart { slice := self.ones.slice }
      let back ← extract_bulk_not.TriVec.not_loop iter (fun e => e) self.len self.unknowns z
      ok { len := self.len,
           ones := { slice := (fun it => it.slice) (trait_default_back back) },
           unknowns := self.unknowns }) = ok self1 ∧
    convNotTriVec self1 = (convNotTriVec self).not ∧
    mutNot (convNotTriVec self) = MutOutcome.ok (convNotTriVec self1)
  simp only [extract_bulk_not.enumerateIterMutStart, Std.bind_ok]
  change ∃ self1 : extract_bulk_not.TriVec,
    (do
      let back ← extract_bulk_not.TriVec.not_loop
        { iter := { slice := self.ones.slice, i := 0 }, count := 0#usize }
        (fun e => e) self.len self.unknowns z
      ok { len := self.len,
           ones := { slice := back.iter.slice },
           unknowns := self.unknowns }) = ok self1 ∧
    convNotTriVec self1 = (convNotTriVec self).not ∧
    mutNot (convNotTriVec self) = MutOutcome.ok (convNotTriVec self1)
  rw [← notIterState_zero self.ones.slice h0]
  have hle0 : 0 ≤ self.ones.val.length := Nat.zero_le _
  have hrem0 : self.ones.val.length - 0 = self.ones.val.length := by omega
  obtain ⟨r, hloop, hrlen, hrwords⟩ :=
    not_loop_correct_aux self z hzbv hinv self.ones.val.length 0 h0 (fun e => e)
      hle0 hrem0 (NotBackSpec_id (convNotTriVec self))
  rw [hloop]
  simp only [Std.bind_ok]
  let self1 : extract_bulk_not.TriVec :=
    { len := self.len, ones := { slice := r.iter.slice }, unknowns := self.unknowns }
  have hconv : convNotTriVec self1 = (convNotTriVec self).not := by
    unfold convNotTriVec HeapVec.not
    dsimp only [self1]
    rw [HeapVec.mk.injEq]
    refine ⟨rfl, ?_, rfl⟩
    simpa [convNotTriVec, localWords, alloc.vec.Vec.val] using
      localWords_not_eq self r hrlen hrwords
  refine ⟨self1, rfl, hconv, ?_⟩
  unfold mutNot
  rw [hconv]

end ExtractBulkFromNot
