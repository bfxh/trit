import ExtractAdaptedRealBoolsConcrete
import ExtractBulkProof
import ExtractBulkShared

namespace ExtractAdaptedRealFromBools

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractBulkProof
open ExtractPackedProof
open ExtractBulkShared

def convTriVec (x : trit_core.bulk.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

def boolPrefixWord (bits : List Bool) (idx w : Nat) : Word64 :=
  pack (fun j : Fin 64 =>
    if w * 64 + j.val < idx then bits.getD (w * 64 + j.val) false else false)

def boolPrefixVec (bits : List Bool) (idx : Nat) : List Std.U64 :=
  List.ofFn (fun w : Fin (wordCount bits.length) =>
    UScalar.mk (ty := .U64) (boolPrefixWord bits idx w.val))

theorem boolPrefixWord_getLsbD (bits : List Bool) (idx w j : Nat) (hj : j < 64) :
    (boolPrefixWord bits idx w).getLsbD j =
      (decide (w * 64 + j < idx) && bits.getD (w * 64 + j) false) := by
  unfold boolPrefixWord
  rw [pack_getLsbD _ j hj]
  by_cases h : w * 64 + j < idx
  · simp [h]
  · simp [h]

theorem bitIndex_div64 {w j : Nat} (hj : j < 64) :
    (w * 64 + j) / 64 = w := by
  rw [Nat.mul_comm w 64, Nat.mul_add_div (by decide : 0 < 64)]
  simp [Nat.div_eq_of_lt hj]

theorem boolPrefixWord_succ_of_ne (bits : List Bool) (idx w : Nat)
    (hne : w ≠ idx / 64) :
    boolPrefixWord bits (idx + 1) w = boolPrefixWord bits idx w := by
  apply BitVec.eq_of_getLsbD_eq
  intro j hj
  rw [boolPrefixWord_getLsbD bits (idx + 1) w j hj,
      boolPrefixWord_getLsbD bits idx w j hj]
  have hneidx : ¬ (w * 64 + j = idx) := by
    intro h
    apply hne
    rw [← h, bitIndex_div64 hj]
  by_cases hlt : w * 64 + j < idx
  · have hlt' : w * 64 + j < idx + 1 := by omega
    simp [hlt, hlt']
  · have hlt' : ¬ (w * 64 + j < idx + 1) := by omega
    simp [hlt, hlt']

theorem boolPrefixWord_succ_or_bv (bits : List Bool) (idx : Nat)
    (_hidx : idx < bits.length) (hbit : bits.getD idx false = true) :
    ((UScalar.mk (ty := .U64) (boolPrefixWord bits idx (idx / 64))) |||
        UScalar.mk (ty := .U64) (BitVec.twoPow 64 (idx % 64))).bv =
      boolPrefixWord bits (idx + 1) (idx / 64) := by
  apply BitVec.eq_of_getLsbD_eq
  intro j hj
  rw [UScalar.bv_or, BitVec.getLsbD_or]
  change ((boolPrefixWord bits idx (idx / 64)).getLsbD j ||
      (BitVec.twoPow 64 (idx % 64)).getLsbD j) =
      (boolPrefixWord bits (idx + 1) (idx / 64)).getLsbD j
  rw [boolPrefixWord_getLsbD bits idx (idx / 64) j hj,
      BitVec.getLsbD_twoPow,
      boolPrefixWord_getLsbD bits (idx + 1) (idx / 64) j hj]
  have hqr : (idx / 64) * 64 + idx % 64 = idx := by
    have h := Nat.div_add_mod idx 64
    rw [Nat.mul_comm 64 (idx / 64)] at h
    exact h
  have hrlt : idx % 64 < 64 := Nat.mod_lt _ (by decide)
  have hpow : (decide (idx % 64 < 64) && decide (idx % 64 = j)) =
      decide (idx % 64 = j) := by simp [hrlt]
  rw [hpow]
  by_cases hjeq : j = idx % 64
  · rw [hjeq, hqr, hbit]
    simp
  · have hjr : ¬ (idx % 64 = j) := fun h => hjeq h.symm
    by_cases hlt : (idx / 64) * 64 + j < idx
    · have hlt' : (idx / 64) * 64 + j < idx + 1 := by omega
      simp [hjr, hlt, hlt']
    · have hlt' : ¬ ((idx / 64) * 64 + j < idx + 1) := by omega
      simp [hjr, hlt, hlt']

theorem boolPrefixVec_ext (bits : List Bool) (i1 i2 : Nat)
    (h : ∀ w, boolPrefixWord bits i1 w = boolPrefixWord bits i2 w) :
    boolPrefixVec bits i1 = boolPrefixVec bits i2 := by
  apply List.ext_getElem
  · simp [boolPrefixVec]
  · intro w h1 h2
    simp only [boolPrefixVec, List.getElem_ofFn]
    exact congrArg UScalar.mk (h w)

theorem boolPrefixVec_false_step (bits : List Bool) (idx : Nat)
    (hbit : bits.getD idx false = false) :
    boolPrefixVec bits (idx + 1) = boolPrefixVec bits idx := by
  apply boolPrefixVec_ext
  intro w
  apply BitVec.eq_of_getLsbD_eq
  intro j hj
  rw [boolPrefixWord_getLsbD bits (idx + 1) w j hj,
      boolPrefixWord_getLsbD bits idx w j hj]
  by_cases hlt : w * 64 + j < idx
  · have hlt' : w * 64 + j < idx + 1 := by omega
    simp [hlt, hlt']
  · by_cases heq : w * 64 + j = idx
    · have hlt' : w * 64 + j < idx + 1 := by omega
      have hb : bits[idx]?.getD false = false := by simpa [List.getD] using hbit
      simp [heq, hb]
    · have hlt' : ¬ (w * 64 + j < idx + 1) := by omega
      simp [hlt, hlt']

theorem boolPrefixVec_set_step (bits : List Bool) (idx : Nat)
    (hidx : idx < bits.length) (hbit : bits.getD idx false = true)
    (mask : Std.U64)
    (hmask : mask = UScalar.mk (ty := .U64) (BitVec.twoPow 64 (idx % 64)))
    (x : Std.U64)
    (hx : x = UScalar.mk (ty := .U64) (boolPrefixWord bits idx (idx / 64))) :
    (boolPrefixVec bits idx).set (idx / 64) (x ||| mask) =
      boolPrefixVec bits (idx + 1) := by
  apply List.ext_getElem
  · simp [boolPrefixVec]
  · intro w hw1 hw2
    have hq_lt : idx / 64 < wordCount bits.length := div64_lt_wordCount hidx
    by_cases hwq : w = idx / 64
    · subst w
      have hself : idx / 64 < ((boolPrefixVec bits idx).set (idx / 64) (x ||| mask)).length := by
        simp [boolPrefixVec, List.length_set, hq_lt]
      rw [List.getElem_set_self hself]
      simp only [boolPrefixVec, List.getElem_ofFn]
      rw [hx, hmask]
      apply UScalar.eq_of_val_eq
      change (((UScalar.mk (ty := .U64) (boolPrefixWord bits idx (idx / 64)) |||
          UScalar.mk (ty := .U64) (BitVec.twoPow 64 (idx % 64))).bv).toNat) =
        (UScalar.mk (ty := .U64) (boolPrefixWord bits (idx + 1) (idx / 64))).bv.toNat
      rw [boolPrefixWord_succ_or_bv bits idx hidx hbit]
    · rw [List.getElem_set_ne (Ne.symm hwq) hw1]
      simp only [boolPrefixVec, List.getElem_ofFn]
      apply congrArg UScalar.mk
      exact (boolPrefixWord_succ_of_ne bits idx w hwq).symm

theorem boolPrefixWord_length (bits : List Bool) (w : Nat) :
    boolPrefixWord bits bits.length w = boolWord bits w := by
  apply BitVec.eq_of_getLsbD_eq
  intro j hj
  rw [boolPrefixWord_getLsbD bits bits.length w j hj, boolWord, pack_getLsbD _ j hj]
  by_cases h : w * 64 + j < bits.length
  · simp [h]
  · simp [h]

theorem boolPrefixVec_zero (bits : List Bool) :
    boolPrefixVec bits 0 = List.replicate (wordCount bits.length) 0#u64 := by
  apply List.ext_getElem
  · simp [boolPrefixVec]
  · intro w h1 h2
    simp only [boolPrefixVec, List.getElem_ofFn, List.getElem_replicate]
    apply UScalar.eq_of_val_eq
    have hzero : boolPrefixWord bits 0 w = 0#64 := by
      apply BitVec.eq_of_getLsbD_eq
      intro j hj
      rw [boolPrefixWord_getLsbD bits 0 w j hj, BitVec.getLsbD_zero]
      simp
    change (boolPrefixWord bits 0 w).toNat = (0#u64).val
    rw [hzero]
    rfl

theorem localWords_boolPrefix_length (bits : List Bool) :
    localWords (boolPrefixVec bits bits.length) = (heapFromBools bits).ones := by
  apply List.ext_getElem
  · simp [boolPrefixVec, heapFromBools, localWords]
  · intro w h1 h2
    simp only [localWords, boolPrefixVec, List.getElem_map, List.getElem_ofFn, heapFromBools]
    change (UScalar.mk (ty := .U64) (boolPrefixWord bits bits.length w)).bv = boolWord bits w
    rw [boolPrefixWord_length]


abbrev boolIterState (s : Slice Bool) (i : Nat)
    (hcount : i < 2 ^ UScalarTy.Usize.numBits) :
    core.iter.adapters.enumerate.Enumerate (core.slice.iter.Iter Bool) :=
  { iter := { slice := s, i := i }, count := Usize.ofNatCore i hcount }

theorem IteratorSliceIter_next_some_bool (s : Slice Bool) (i : Nat)
    (hi : i < s.val.length) :
    core.slice.iter.IteratorSliceIter.next (T := Bool) { slice := s, i := i } =
      ok (some s.val[i], { slice := s, i := i + 1 }) := by
  simp [core.slice.iter.IteratorSliceIter.next, hi]
  exact Slice.getElem_Nat_eq s i hi

theorem IteratorSliceIter_next_none_bool (s : Slice Bool) (i : Nat)
    (hi : ¬ i < s.val.length) :
    core.slice.iter.IteratorSliceIter.next (T := Bool) { slice := s, i := i } =
      ok (none, { slice := s, i := i }) := by
  simp [core.slice.iter.IteratorSliceIter.next, hi]

theorem enumerate_next_some_bool (s : Slice Bool) (i : Nat)
    (hi : i < s.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits) :
    ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits,
      core.iter.adapters.enumerate.IteratorEnumerate.next
        (core.iter.traits.iterator.IteratorSliceIter Bool)
        (boolIterState s i hcount) =
      ok (some (Usize.ofNatCore i hcount, s.val[i]),
          boolIterState s (i + 1) hcount') := by
  have hsle0 : s.val.length ≤ Usize.max := Slice.length_ineq s
  have hsle : s.val.length ≤ UScalar.max UScalarTy.Usize := by
    rwa [UScalar.max_USize_eq]
  have hmax : i + 1 ≤ UScalar.max UScalarTy.Usize := by omega
  have hpow : 0 < 2 ^ UScalarTy.Usize.numBits := pow_pos (by decide) _
  have hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits := by
    have hm := UScalar.max_def UScalarTy.Usize
    omega
  refine ⟨hcount', ?_⟩
  have hbound : (Usize.ofNatCore i hcount).val + (1#usize).val < 2 ^ UScalarTy.Usize.numBits := by
    change i + (1#usize).val < 2 ^ UScalarTy.Usize.numBits
    rw [Usize_val_one]
    exact hcount'
  have hadd : (Usize.ofNatCore i hcount) + 1#usize =
      ok (Usize.ofNatCore (i + 1) hbound) := by
    have h := UScalar.add_eq_ok (Usize.ofNatCore i hcount) 1#usize hbound
    change (Usize.ofNatCore i hcount + 1#usize) =
      ok (Usize.ofNatCore (i + 1) hbound) at h
    exact h
  have hproof : Usize.ofNatCore (i + 1) hbound = Usize.ofNatCore (i + 1) hcount' := by
    apply UScalar.eq_of_val_eq
    rfl
  rw [hproof] at hadd
  unfold core.iter.adapters.enumerate.IteratorEnumerate.next
  dsimp only
  rw [IteratorSliceIter_next_some_bool s i hi]
  simp only [Std.bind_ok]
  rw [hadd]
  simp only [Std.bind_ok]
  apply congrArg ok
  congr 1

theorem enumerate_next_none_bool (s : Slice Bool) (i : Nat)
    (hi : ¬ i < s.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits) :
    core.iter.adapters.enumerate.IteratorEnumerate.next
      (core.iter.traits.iterator.IteratorSliceIter Bool)
      (boolIterState s i hcount) =
    ok (none, boolIterState s i hcount) := by
  unfold core.iter.adapters.enumerate.IteratorEnumerate.next
  dsimp only
  rw [IteratorSliceIter_next_none_bool s i hi]
  simp [Std.bind_ok]

theorem enumerate_zero_bool (s : Slice Bool) (h0 : 0 < 2 ^ UScalarTy.Usize.numBits) :
    core.iter.traits.iterator.Iterator.enumerate.trait_default
      (core.iter.traits.iterator.IteratorSliceIter Bool)
      { slice := s, i := 0 } = ok (boolIterState s 0 h0) := by
  unfold core.iter.traits.iterator.Iterator.enumerate.trait_default
  unfold core.iter.traits.iterator.Iterator.enumerate.default
  apply congrArg ok
  congr 1

theorem from_bools_body_step_none (bits : Slice Bool) (i : Nat)
    (hi : ¬ i < bits.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits)
    (ones : alloc.vec.Vec Std.U64) :
    trit_core.bulk.TriVec.from_bools_loop.body (boolIterState bits i hcount) ones =
      ok (ControlFlow.done ones) := by
  have henum := enumerate_next_none_bool bits i hi hcount
  unfold trit_core.bulk.TriVec.from_bools_loop.body
  rw [henum]
  simp only [Std.bind_ok]
  change ok (ControlFlow.done ones) = ok (ControlFlow.done ones)
  rfl

theorem from_bools_body_step_false (bits : Slice Bool) (i : Nat)
    (hi : i < bits.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits)
    (hbit : bits.val[i] = false) (ones : alloc.vec.Vec Std.U64) :
    ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits,
      trit_core.bulk.TriVec.from_bools_loop.body (boolIterState bits i hcount) ones =
        ok (ControlFlow.cont (boolIterState bits (i + 1) hcount', ones)) := by
  obtain ⟨hcount', henum⟩ := enumerate_next_some_bool bits i hi hcount
  refine ⟨hcount', ?_⟩
  unfold trit_core.bulk.TriVec.from_bools_loop.body
  rw [henum]
  simp only [Std.bind_ok]
  simp only [hbit]
  rfl


theorem from_bools_body_step_true (bits : Slice Bool) (i : Nat)
    (hi : i < bits.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits)
    (hbit : bits.val[i] = true) (ones : alloc.vec.Vec Std.U64)
    (hones : ones.val = boolPrefixVec bits.val i) :
    ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits, ∃ ones1 : alloc.vec.Vec Std.U64,
      trit_core.bulk.TriVec.from_bools_loop.body (boolIterState bits i hcount) ones =
        ok (ControlFlow.cont (boolIterState bits (i + 1) hcount', ones1)) ∧
      ones1.val = boolPrefixVec bits.val (i + 1) := by
  obtain ⟨hcount', henum⟩ := enumerate_next_some_bool bits i hi hcount
  let iUs : Usize := Usize.ofNatCore i hcount
  obtain ⟨r, hrem, hrval0⟩ := ExtractBulkShared.rem64_eq iUs
  have hrval : r.val = i % 64 := by simpa [iUs] using hrval0
  have hrlt : r.val < 64 := by
    rw [hrval]
    exact Nat.mod_lt _ (by decide)
  have hshift := ExtractBulkShared.shift_one_eq r hrlt
  have hmaskU : ExtractBulkShared.shiftedOne r =
      UScalar.mk (ty := .U64) (BitVec.twoPow 64 (i % 64)) := by
    rw [shiftedOne_eq_twoPow r hrlt]
    change UScalar.mk (ty := .U64) (BitVec.twoPow 64 r.val) =
      UScalar.mk (ty := .U64) (BitVec.twoPow 64 (i % 64))
    rw [hrval]
  obtain ⟨q, hdiv, hqval0⟩ := div64_eq iUs
  have hqval : q.val = i / 64 := by simpa [iUs] using hqval0
  have honeslen : ones.val.length = wordCount bits.val.length := by
    rw [hones]
    simp [boolPrefixVec]
  have hqbound : q.val < ones.val.length := by
    rw [honeslen, hqval]
    exact div64_lt_wordCount hi
  obtain ⟨x, back, hindexmut, hxval, hback⟩ := vec_index_mut_eq ones q hqbound
  have hxeq : x = UScalar.mk (ty := .U64) (boolPrefixWord bits.val i (i / 64)) := by
    rw [hxval]
    simp only [hones, hqval, boolPrefixVec, List.getElem_ofFn]
  have hbitget : bits.val.getD i false = true := by
    rw [List.getD_eq_getElem bits.val false hi, hbit]
  have hset := boolPrefixVec_set_step bits.val i hi hbitget
    (ExtractBulkShared.shiftedOne r) hmaskU x hxeq
  let ones1 : alloc.vec.Vec Std.U64 := back (x ||| ExtractBulkShared.shiftedOne r)
  have hones1val : ones1.val = boolPrefixVec bits.val (i + 1) := by
    dsimp only [ones1]
    rw [hback (x ||| ExtractBulkShared.shiftedOne r), hones, hqval, hset]
  refine ⟨hcount', ones1, ?_, hones1val⟩
  unfold trit_core.bulk.TriVec.from_bools_loop.body
  rw [henum]
  simp only [Std.bind_ok]
  simp only [hbit]
  change (do
    let i1 ← iUs % 64#usize
    let i2 ← 1#u64 <<< i1
    let i3 ← iUs / 64#usize
    let (i4, index_mut_back) ←
      alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) ones i3
    let i5 ← lift (i4 ||| i2)
    ok (ControlFlow.cont
      (boolIterState bits (i + 1) hcount', index_mut_back i5))) =
    ok (ControlFlow.cont (boolIterState bits (i + 1) hcount', ones1))
  rw [hrem]
  simp only [Std.bind_ok]
  rw [hshift]
  simp only [Std.bind_ok]
  rw [hdiv]
  simp only [Std.bind_ok]
  rw [hindexmut]
  simp only [Std.bind_ok]
  simp only [lift, Std.bind_ok]
  change ok (ControlFlow.cont (boolIterState bits (i + 1) hcount',
      back (x ||| ExtractBulkShared.shiftedOne r))) =
    ok (ControlFlow.cont (boolIterState bits (i + 1) hcount', ones1))
  rfl


theorem from_bools_loop_correct_aux (bits : Slice Bool) :
    ∀ rem i (hcount : i < 2 ^ UScalarTy.Usize.numBits) (ones : alloc.vec.Vec Std.U64),
      i ≤ bits.val.length → bits.val.length - i = rem →
      ones.val = boolPrefixVec bits.val i →
      ∃ r : alloc.vec.Vec Std.U64,
        trit_core.bulk.TriVec.from_bools_loop (boolIterState bits i hcount) ones = ok r ∧
        r.val = boolPrefixVec bits.val bits.val.length := by
  intro rem
  induction rem with
  | zero =>
    intro i hcount ones hi hrem hones
    have hnot : ¬ i < bits.val.length := by omega
    have hbody := from_bools_body_step_none bits i hnot hcount ones
    refine ⟨ones, ?_, ?_⟩
    · have hloopdef :
          trit_core.bulk.TriVec.from_bools_loop (boolIterState bits i hcount) ones =
          loop (fun x => match x with
            | (iter1, ones1) => trit_core.bulk.TriVec.from_bools_loop.body iter1 ones1)
            (boolIterState bits i hcount, ones) := rfl
      rw [hloopdef, loop.eq_1]
      rw [show (match (boolIterState bits i hcount, ones) with
          | (iter1, ones1) => trit_core.bulk.TriVec.from_bools_loop.body iter1 ones1) =
        trit_core.bulk.TriVec.from_bools_loop.body (boolIterState bits i hcount) ones from rfl]
      rw [hbody]
      simp only [Std.bind_ok]
    · rw [hones]
      congr 1
      omega
  | succ rem ih =>
    intro i hcount ones hi hrem hones
    have hlt : i < bits.val.length := by omega
    cases hb : bits.val[i] with
    | false =>
      obtain ⟨hcount', hbody⟩ :=
        from_bools_body_step_false bits i hlt hcount hb ones
      have hones' : ones.val = boolPrefixVec bits.val (i + 1) := by
        rw [hones]
        have hbitget : bits.val.getD i false = false := by
          rw [List.getD_eq_getElem bits.val false hlt, hb]
        exact (boolPrefixVec_false_step bits.val i hbitget).symm
      have hrem' : bits.val.length - (i + 1) = rem := by omega
      obtain ⟨r, hloop, hrval⟩ :=
        ih (i + 1) hcount' ones (by omega) hrem' hones'
      refine ⟨r, ?_, hrval⟩
      have hloopdef :
          trit_core.bulk.TriVec.from_bools_loop (boolIterState bits i hcount) ones =
          loop (fun x => match x with
            | (iter1, ones1) => trit_core.bulk.TriVec.from_bools_loop.body iter1 ones1)
            (boolIterState bits i hcount, ones) := rfl
      rw [hloopdef, loop.eq_1]
      rw [show (match (boolIterState bits i hcount, ones) with
          | (iter1, ones1) => trit_core.bulk.TriVec.from_bools_loop.body iter1 ones1) =
        trit_core.bulk.TriVec.from_bools_loop.body (boolIterState bits i hcount) ones from rfl]
      rw [hbody]
      simp only [Std.bind_ok]
      exact hloop
    | true =>
      obtain ⟨hcount', ones1, hbody, hones1⟩ :=
        from_bools_body_step_true bits i hlt hcount hb ones hones
      have hrem' : bits.val.length - (i + 1) = rem := by omega
      obtain ⟨r, hloop, hrval⟩ :=
        ih (i + 1) hcount' ones1 (by omega) hrem' hones1
      refine ⟨r, ?_, hrval⟩
      have hloopdef :
          trit_core.bulk.TriVec.from_bools_loop (boolIterState bits i hcount) ones =
          loop (fun x => match x with
            | (iter1, ones1) => trit_core.bulk.TriVec.from_bools_loop.body iter1 ones1)
            (boolIterState bits i hcount, ones) := rfl
      rw [hloopdef, loop.eq_1]
      rw [show (match (boolIterState bits i hcount, ones) with
          | (iter1, ones1) => trit_core.bulk.TriVec.from_bools_loop.body iter1 ones1) =
        trit_core.bulk.TriVec.from_bools_loop.body (boolIterState bits i hcount) ones from rfl]
      rw [hbody]
      simp only [Std.bind_ok]
      exact hloop


theorem from_bools_refines (bits : Slice Bool) :
    ∃ v : trit_core.bulk.TriVec,
      trit_core.bulk.TriVec.from_bools bits = ok v ∧
      convTriVec v = heapFromBools bits.val := by
  let lenUs : Usize := Slice.len bits
  obtain ⟨need, hneed0, hneedval0⟩ := ExtractBulkShared.div_ceil64_eq lenUs
  have hneed : core.num.Usize.div_ceil (Slice.len bits) 64#usize = ok need := by
    simpa [lenUs] using hneed0
  have hneedval : need.val = wordCount bits.val.length := by
    simpa [lenUs] using hneedval0
  obtain ⟨ones0, hfromelem, hones0val⟩ := from_elem_ok need
  have h0 : 0 < 2 ^ UScalarTy.Usize.numBits := Usize_numBits_large 0 (by omega)
  have hones0 : ones0.val = boolPrefixVec bits.val 0 := by
    rw [hones0val, hneedval]
    exact (boolPrefixVec_zero bits.val).symm
  obtain ⟨ones1, hloop, hones1val⟩ :=
    from_bools_loop_correct_aux bits bits.val.length 0 h0 ones0
      (Nat.zero_le _) rfl hones0
  let v : trit_core.bulk.TriVec :=
    { len := Slice.len bits, ones := ones1, unknowns := none }
  refine ⟨v, ?_, ?_⟩
  · unfold trit_core.bulk.TriVec.from_bools
    change (do
      let i1 ← core.num.Usize.div_ceil (Slice.len bits) 64#usize
      let ones ← alloc.vec.from_elem_global core.clone.CloneU64 0#u64 i1
      let i2 ← core.slice.Slice.iter bits
      let iter ←
        core.iter.traits.iterator.Iterator.enumerate.trait_default
          (core.iter.traits.iterator.IteratorSliceIter Bool) i2
      let ones1 ← trit_core.bulk.TriVec.from_bools_loop iter ones
      ok { len := Slice.len bits, ones := ones1, unknowns := none }) = ok v
    rw [hneed]
    simp only [Std.bind_ok]
    rw [hfromelem]
    simp only [Std.bind_ok]
    rw [show core.slice.Slice.iter bits = ok { slice := bits, i := 0 } from rfl]
    simp only [Std.bind_ok]
    rw [enumerate_zero_bool bits h0]
    simp only [Std.bind_ok]
    rw [hloop]
    simp only [Std.bind_ok]
    rfl
  · dsimp only [v, convTriVec]
    rw [hones1val]
    simp [localWords_boolPrefix_length, heapFromBools]

end ExtractAdaptedRealFromBools
