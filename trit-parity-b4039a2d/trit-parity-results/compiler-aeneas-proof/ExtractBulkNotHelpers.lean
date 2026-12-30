import ExtractBulkNotConcrete
import ExtractBulkFromBools
import ExtractBulkShared

namespace ExtractBulkFromNot

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractBulkProof
open ExtractBulkFromBools
open ExtractPackedProof
open ExtractBulkShared

def convNotTriVec (x : extract_bulk_not.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

def NotLocalInv (self : extract_bulk_not.TriVec) : Prop :=
  self.ones.val.length = wordCount self.len.val ∧
    match self.unknowns with
    | none => True
    | some planes => planes.val.length = self.ones.val.length

theorem not_last_mask_refines (len : Usize) :
    ∃ z : U64, extract_bulk_not.last_mask len = ok z ∧
      z.bv = TriPlane.lastMask len.val := by
  obtain ⟨r, hrem, hrval⟩ := rem64_eq len
  unfold extract_bulk_not.last_mask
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

theorem mask_of_refines (w len : Usize) (last : U64)
    (hadd : w.val + 1 < 2 ^ UScalarTy.Usize.numBits) :
    ∃ z : U64, extract_bulk_not.mask_of w len last = ok z ∧
      z.bv = TriPlane.maskOf w.val len.val last.bv := by
  obtain ⟨need, hdiv, hneedval⟩ := ExtractBulkShared.div_ceil64_eq len
  unfold extract_bulk_not.mask_of
  rw [hdiv]
  simp only [Std.bind_ok]
  have hb : w.val + (1#usize).val < 2 ^ UScalarTy.Usize.numBits := by
    change w.val + 1 < 2 ^ UScalarTy.Usize.numBits
    exact hadd
  have hwadd : w + 1#usize = ok (Usize.ofNatCore (w.val + 1) hb) := by
    have h := UScalar.add_eq_ok w 1#usize hb
    change (w + 1#usize) = ok (Usize.ofNatCore (w.val + 1) hb) at h
    exact h
  rw [hwadd]
  simp only [Std.bind_ok]
  by_cases heq : Usize.ofNatCore (w.val + 1) hb = need
  · refine ⟨last, ?_, ?_⟩
    · simp [heq]
    · have hw : w.val + 1 = wordCount len.val := by
        have hv := congrArg UScalar.val heq
        change w.val + 1 = need.val at hv
        rw [hneedval] at hv
        exact hv
      simp [TriPlane.maskOf, hw]
  · refine ⟨core.num.U64.MAX, ?_, ?_⟩
    · simp [heq]
    · have hw : ¬ (w.val + 1 = wordCount len.val) := by
        intro h
        apply heq
        apply UScalar.eq_of_val_eq
        change w.val + 1 = need.val
        rw [hneedval, h]
      simp [TriPlane.maskOf, hw]
      decide

theorem option_as_ref_eq {T : Type _} (o : Option T) :
    extract_bulk_not.core.option.Option.as_ref o = ok o := by
  unfold extract_bulk_not.core.option.Option.as_ref
  unfold extract_bulk_not.optionAsRef
  rfl

theorem option_map_or_none {T U F : Type _}
    (inst : core.ops.function.FnOnce F T U) (d : U) (f : F) :
    extract_bulk_not.core.option.Option.map_or inst (none : Option T) d f = ok d := by
  unfold extract_bulk_not.core.option.Option.map_or
  unfold extract_bulk_not.optionMapOr
  rfl

theorem option_map_or_some {T U F : Type _}
    (inst : core.ops.function.FnOnce F T U) (x : T) (d : U) (f : F) :
    extract_bulk_not.core.option.Option.map_or inst (some x) d f = inst.call_once f x := by
  unfold extract_bulk_not.core.option.Option.map_or
  unfold extract_bulk_not.optionMapOr
  rfl

theorem not_closure_index (v : alloc.vec.Vec Std.U64) (w : Usize)
    (hw : w.val < v.val.length) :
    extract_bulk_not.TriVec.not.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once w v =
      ok v.val[w.val] := by
  unfold extract_bulk_not.TriVec.not.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
  simp only [alloc.vec.Vec.index_slice_index]
  unfold alloc.vec.Vec.index_usize
  have hget : v[w.val]? = some v.val[w.val] := List.getElem?_eq_getElem hw
  simp only [hget]

abbrev NotIterState (s : Slice Std.U64) (idx : Nat)
    (hcount : idx < 2 ^ UScalarTy.Usize.numBits) :
    core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64) :=
  { iter := { slice := s, i := idx }, count := Usize.ofNatCore idx hcount }

theorem succ_lt_usizeBits_of_lt_length (s : Slice Std.U64) {idx : Nat}
    (hi : idx < s.val.length) : idx + 1 < 2 ^ UScalarTy.Usize.numBits := by
  have hle : s.val.length ≤ Usize.max := s.property
  have hmax : Usize.max = 2 ^ UScalarTy.Usize.numBits - 1 := by
    rw [← UScalar.max_USize_eq, UScalar.max_def]
  have hpow : 0 < 2 ^ UScalarTy.Usize.numBits := pow_pos (by decide : 0 < 2) _
  omega

theorem enumerateIterMutNext_some (s : Slice Std.U64) (idx : Nat)
    (hi : idx < s.val.length) (hcount : idx < 2 ^ UScalarTy.Usize.numBits) :
    ∃ hcount' : idx + 1 < 2 ^ UScalarTy.Usize.numBits,
      extract_bulk_not.enumerateIterMutNext (NotIterState s idx hcount) =
        ok (some (Usize.ofNatCore idx hcount, s.val[idx]),
             NotIterState s (idx + 1) hcount',
             extract_bulk_not.enumerateIterMutBack idx) := by
  have hcount' := succ_lt_usizeBits_of_lt_length s hi
  refine ⟨hcount', ?_⟩
  have hbound : (Usize.ofNatCore idx hcount).val + (1#usize).val <
      2 ^ UScalarTy.Usize.numBits := by
    change idx + (1#usize).val < 2 ^ UScalarTy.Usize.numBits
    rw [Usize_val_one]
    exact hcount'
  have hadd : (Usize.ofNatCore idx hcount) + 1#usize =
      ok (Usize.ofNatCore (idx + 1) hbound) := by
    have h := UScalar.add_eq_ok (Usize.ofNatCore idx hcount) 1#usize hbound
    change (Usize.ofNatCore idx hcount + 1#usize) =
      ok (Usize.ofNatCore (idx + 1) hbound) at h
    exact h
  have hproof : Usize.ofNatCore (idx + 1) hbound =
      Usize.ofNatCore (idx + 1) hcount' := by
    apply UScalar.eq_of_val_eq
    rfl
  rw [hproof] at hadd
  unfold extract_bulk_not.enumerateIterMutNext NotIterState
  dsimp only
  rw [dite_eq_left hi]
  rw [hadd]
  simp only [Std.bind_ok]

theorem enumerateIterMutNext_none (s : Slice Std.U64) (idx : Nat)
    (hi : ¬ idx < s.val.length) (hcount : idx < 2 ^ UScalarTy.Usize.numBits) :
    extract_bulk_not.enumerateIterMutNext (NotIterState s idx hcount) =
      ok (none, NotIterState s idx hcount,
          extract_bulk_not.enumerateIterMutBack idx) := by
  unfold extract_bulk_not.enumerateIterMutNext NotIterState
  dsimp only
  rw [dite_eq_right hi]



def NotBackSpec (h : HeapVec) (idx : Nat)
    (back : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64) →
      core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64)) : Prop :=
  ∀ e : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64),
    e.iter.slice.val.length = h.ones.length →
      (back e).iter.i = e.iter.i ∧
      (back e).count = e.count ∧
      (back e).iter.slice.val.length = e.iter.slice.val.length ∧
      ∀ j, wordBv? (back e).iter.slice.val j =
        if j < idx then some (HeapVec.notWord h j)
        else wordBv? e.iter.slice.val j

theorem NotBackSpec_id (h : HeapVec) : NotBackSpec h 0 (fun e => e) := by
  intro e he
  refine ⟨rfl, rfl, rfl, ?_⟩
  intro j
  simp [Nat.not_lt_zero]

theorem wordBv?_setAtNat_eq (s : Slice Std.U64) (idx : Nat) (y : Std.U64)
    (hi : idx < s.val.length) :
    wordBv? (s.setAtNat idx y).val idx = some y.bv := by
  simp [wordBv?, Slice.setAtNat, Slice.from_val, List.getElem?_set, hi]

theorem wordBv?_setAtNat_ne (s : Slice Std.U64) (idx j : Nat) (y : Std.U64)
    (hne : j ≠ idx) :
    wordBv? (s.setAtNat idx y).val j = wordBv? s.val j := by
  simp [wordBv?, Slice.setAtNat, Slice.from_val, List.getElem?_set, hne]

theorem NotBackSpec_step (h : HeapVec) (idx : Nat)
    (back : core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64) →
      core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut Std.U64))
    (hspec : NotBackSpec h idx back)
    (hi : idx < h.ones.length) (w : Usize) (y : Std.U64)
    (hy : y.bv = HeapVec.notWord h idx) :
    NotBackSpec h (idx + 1)
      (fun e => back (extract_bulk_not.enumerateIterMutBack idx e (some (w, y)))) := by
  intro e he
  let e' := extract_bulk_not.enumerateIterMutBack idx e (some (w, y))
  have hsetlen : (e.iter.slice.setAtNat idx y).val.length = e.iter.slice.val.length := by
    simpa using (Slice.setAtNat_length e.iter.slice idx y)
  have he' : e'.iter.slice.val.length = h.ones.length := by
    dsimp [e', extract_bulk_not.enumerateIterMutBack]
    rw [hsetlen, he]
  have hb := hspec e' he'
  obtain ⟨hb_i, hb_c, hb_len, hb_word⟩ := hb
  have he'i : e'.iter.i = e.iter.i := by
    dsimp [e', extract_bulk_not.enumerateIterMutBack]
  have he'c : e'.count = e.count := by
    dsimp [e', extract_bulk_not.enumerateIterMutBack]
  have he'len : e'.iter.slice.val.length = e.iter.slice.val.length := by
    dsimp [e', extract_bulk_not.enumerateIterMutBack]
    rw [hsetlen]
  refine ⟨?_, ?_, ?_, ?_⟩
  · rw [hb_i, he'i]
  · rw [hb_c, he'c]
  · rw [hb_len, he'len]
  · intro j
    by_cases hj : j < idx
    · have hw := hb_word j
      rw [if_pos hj] at hw
      rw [if_pos (by omega : j < idx + 1)]
      exact hw
    · by_cases hjeq : j = idx
      · subst j
        have hw := hb_word idx
        rw [if_neg (by omega : ¬ idx < idx)] at hw
        have hset : wordBv? e'.iter.slice.val idx = some y.bv := by
          dsimp [e', extract_bulk_not.enumerateIterMutBack]
          apply wordBv?_setAtNat_eq e.iter.slice idx y
          rw [he]
          exact hi
        rw [if_pos (by omega : idx < idx + 1)]
        rw [hw, hset, hy]
      · have hgt : idx < j := by omega
        have hw := hb_word j
        rw [if_neg (by omega : ¬ j < idx)] at hw
        rw [if_neg (by omega : ¬ j < idx + 1)]
        rw [hw]
        dsimp [e', extract_bulk_not.enumerateIterMutBack]
        apply wordBv?_setAtNat_ne e.iter.slice idx j y
        omega

end ExtractBulkFromNot
