import UnmodCountAeneas.Funs

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 10000000
set_option maxRecDepth 8192

open Aeneas Aeneas.Std Result ControlFlow Error

namespace UnmodCountSpec

/-- Population count of one 64-bit word as a `Nat`. -/
def wpop (w : Std.U64) : Nat := w.bv.cpop.toNat

/-- Pure population-count sum over a list of words. -/
def popSumList (ws : List Std.U64) : Nat :=
  match ws with
  | [] => 0
  | w :: rest => wpop w + popSumList rest

/-- Prefix sum of the first `n` entries of `l`. -/
def sumUpTo (l : List Std.U64) (n : Nat) : Nat :=
  match l, n with
  | _, 0 => 0
  | [], _ => 0
  | w :: ws, k + 1 => wpop w + sumUpTo ws k

/-- Pure population-count sum of `self.unknowns` (`0` for `None`). -/
def popSumOpt (uo : Option (alloc.vec.Vec Std.U64)) : Nat :=
  match uo with
  | none => 0
  | some v => popSumList v.val

theorem sumUpTo_len (l : List Std.U64) : sumUpTo l l.length = popSumList l := by
  induction l with
  | nil => rfl
  | cons w ws ih =>
      simp only [List.length_cons, sumUpTo, popSumList]
      rw [ih]

theorem sumUpTo_succ_of_lt (l : List Std.U64) (i : Nat) (hi : i < l.length) :
    sumUpTo l (i + 1) = sumUpTo l i + wpop l[i] := by
  induction l generalizing i with
  | nil => simp at hi
  | cons w ws ih =>
      cases i with
      | zero =>
          simp only [sumUpTo, List.getElem_cons_zero]
          omega
      | succ k =>
          have hk : k < ws.length := by simpa using hi
          simp only [sumUpTo, List.getElem_cons_succ] at ih ⊢
          rw [ih k hk]
          omega

theorem sumUpTo_le_popSumList (l : List Std.U64) (n : Nat) (hn : n ≤ l.length) :
    sumUpTo l n ≤ popSumList l := by
  induction l generalizing n with
  | nil =>
      have hn0 : n = 0 := by simpa using hn
      subst n
      rfl
  | cons w ws ih =>
      cases n with
      | zero => simp [sumUpTo, popSumList]
      | succ k =>
          have hk : k ≤ ws.length := by simpa using hn
          have hik := ih k hk
          simp only [sumUpTo, popSumList, List.length_cons] at hik ⊢
          omega

theorem wpop_le64 (w : Std.U64) : wpop w ≤ 64 := BitVec.toNat_cpop_le _

theorem h64pow : 64 < 2 ^ System.Platform.numBits := by
  rcases System.Platform.numBits_eq with h | h <;> simp only [h] <;> decide

theorem deref_val (v : alloc.vec.Vec Std.U64) : (alloc.vec.Vec.deref v).val = v.val := by
  simp [alloc.vec.Vec.deref]

theorem slice_len_val (s : Slice Std.U64) : (Slice.len s).val = s.val.length := rfl

/-- WP specification of the inner popcount closure (`w.count_ones() as usize`). -/
theorem call_mut_spec (w : Std.U64) :
    trit_core.bulk.TriVec.count_unknowns.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Usize.call_mut () w
      ⦃ fun r => r.1.val = wpop w ∧ r.2 = () ⦄ := by
  unfold trit_core.bulk.TriVec.count_unknowns.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Usize.call_mut
  refine WP.spec_bind (Pₘ := fun i : Std.U32 => i.val = wpop w) ?_ ?_
  · rw [core.num.U64.count_ones, WP.spec_ok]
    show (BitVec.setWidth 32 w.bv.cpop).toNat = w.bv.cpop.toNat
    rw [BitVec.toNat_setWidth]
    have hle := wpop_le64 w
    unfold wpop at *
    omega
  · intro i hi
    refine WP.spec_bind (Pₘ := fun x : Std.Usize => x.val = wpop w) ?_ ?_
    · rw [Aeneas.Std.lift, WP.spec_ok]
      unfold UScalar.cast
      show (BitVec.setWidth UScalarTy.Usize.numBits i.bv).toNat = wpop w
      rw [BitVec.toNat_setWidth]
      have hbits : UScalarTy.Usize.numBits = System.Platform.numBits := by rfl
      rw [hbits]
      have hi' : i.bv.toNat = wpop w := hi
      rw [hi']
      have hle := wpop_le64 w
      have h64 := h64pow
      exact Nat.mod_eq_of_lt (by omega)
    · intro x hx
      rw [WP.spec_ok]
      exact ⟨hx, rfl⟩

/-- WP specification for `acc + x` on `usize` given no overflow. -/
theorem uadd_spec (a b : Std.Usize) (h : a.val + b.val < 2 ^ UScalarTy.Usize.numBits) :
    (a + b : Result Std.Usize) ⦃ fun r => r.val = a.val + b.val ⦄ := by
  have hadd : (a + b : Result Std.Usize) = UScalar.add a b := rfl
  rw [hadd]
  unfold UScalar.add UScalar.tryMk UScalar.tryMkOpt
  simp only [UScalar.check_bounds, decide_eq_true_eq, h, _root_.dite_true]
  rw [Aeneas.Std.Result.ofOption.eq_def]
  rw [WP.spec_ok]
  rfl

/-- Map iterator `next` when index is in bounds. -/
theorem map_next_lt
    (m : core.iter.adapters.map.Map (core.slice.iter.Iter Std.U64) trit_core.bulk.TriVec.count_unknowns.closure.closure)
    (hf : m.f = ()) (hlt : m.iter.i < m.iter.slice.val.length) :
    core.iter.adapters.map.Map.Insts.CoreIterTraitsIteratorIterator.next
      (core.iter.traits.iterator.IteratorSliceIter Std.U64)
      trit_core.bulk.TriVec.count_unknowns.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Usize m
      ⦃ fun q' => ∃ wv : Std.Usize, q'.1 = some wv ∧ wv.val = wpop m.iter.slice.val[m.iter.i] ∧
          q'.2.iter.i = m.iter.i + 1 ∧ q'.2.iter.slice = m.iter.slice ∧ q'.2.f = () ⦄ := by
  unfold core.iter.adapters.map.Map.Insts.CoreIterTraitsIteratorIterator.next
  refine WP.spec_bind
    (Pₘ := fun q => ∃ x : Std.U64, q.1 = some x ∧ x = m.iter.slice[m.iter.i] ∧
      q.2.i = m.iter.i + 1 ∧ q.2.slice = m.iter.slice) ?_ ?_
  · have hnext : (core.iter.traits.iterator.IteratorSliceIter Std.U64).next m.iter =
        core.slice.iter.IteratorSliceIter.next m.iter := rfl
    rw [hnext]
    unfold core.slice.iter.IteratorSliceIter.next
    split
    · next h =>
        rw [WP.spec_ok]
        refine ⟨m.iter.slice[m.iter.i], rfl, rfl, rfl, rfl⟩
    · next h =>
        exfalso
        apply h
        exact hlt
  · intro q hq
    obtain ⟨x, hq1, hx, hq2i, hq2s⟩ := hq
    simp only [hq1, hf]
    refine WP.spec_bind (Pₘ := fun r => r.1.val = wpop x ∧ r.2 = ()) (call_mut_spec x) ?_
    intro r hr
    rw [WP.spec_ok]
    exact ⟨r.1, rfl, by rw [hr.1, hx]; rfl, hq2i, hq2s, by simp [hr.2]⟩

/-- Map iterator `next` when index is at end. -/
theorem map_next_ge
    (m : core.iter.adapters.map.Map (core.slice.iter.Iter Std.U64) trit_core.bulk.TriVec.count_unknowns.closure.closure)
    (hge : ¬ m.iter.i < m.iter.slice.val.length) :
    core.iter.adapters.map.Map.Insts.CoreIterTraitsIteratorIterator.next
      (core.iter.traits.iterator.IteratorSliceIter Std.U64)
      trit_core.bulk.TriVec.count_unknowns.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Usize m
      ⦃ fun q' => q'.1 = none ⦄ := by
  unfold core.iter.adapters.map.Map.Insts.CoreIterTraitsIteratorIterator.next
  refine WP.spec_bind (Pₘ := fun q => q.1 = none) ?_ ?_
  · have hnext : (core.iter.traits.iterator.IteratorSliceIter Std.U64).next m.iter =
        core.slice.iter.IteratorSliceIter.next m.iter := rfl
    rw [hnext]
    unfold core.slice.iter.IteratorSliceIter.next
    split
    · next h =>
        exfalso
        exact hge h
    · next h =>
        rw [WP.spec_ok]
  · intro q hq
    simp only [hq, WP.spec_ok]

end UnmodCountSpec


namespace UnmodCountSpec

abbrev MapIt : Type := core.iter.adapters.map.Map (core.slice.iter.Iter Std.U64) trit_core.bulk.TriVec.count_unknowns.closure.closure

/-- WP specification of `usize` sum over the mapped popcount iterator, via `loop.spec_decr_nat`. -/
theorem sum_map_spec (s : Slice Std.U64) (m : MapIt)
    (hms : m.iter.slice = s) (hmi0 : m.iter.i = 0) (hmf : m.f = ())
    (hbound : popSumList s.val < 2 ^ UScalarTy.Usize.numBits) :
    Usize.Insts.CoreIterTraitsAccumSumUsize.sum
      (trit_core.core.iter.adapters.map.Map.Insts.CoreIterTraitsIteratorIterator
        (core.iter.traits.iterator.IteratorSliceIter Std.U64)
        trit_core.bulk.TriVec.count_unknowns.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Usize) m
      ⦃ fun r => r.val = popSumList s.val ⦄ := by
  simp only [Usize.Insts.CoreIterTraitsAccumSumUsize.sum]
  refine loop.spec_decr_nat
    (measure := fun p : Std.Usize × MapIt => s.val.length - p.2.iter.i)
    (inv := fun p : Std.Usize × MapIt => p.2.f = () ∧ p.2.iter.slice = s ∧
      p.1.val = sumUpTo s.val p.2.iter.i ∧ p.2.iter.i ≤ s.val.length)
    (post := fun r : Std.Usize => r.val = popSumList s.val) _ _ ?_ ?_
  · intro p hp
    obtain ⟨hpf, hps, hpa, hpi⟩ := hp
    by_cases hlt : p.2.iter.i < s.val.length
    · have hpidx : p.2.iter.i < p.2.iter.slice.val.length := by rw [hps]; exact hlt
      refine WP.spec_bind
        (Pₘ := fun q' => ∃ wv : Std.Usize, q'.1 = some wv ∧ wv.val = wpop p.2.iter.slice.val[p.2.iter.i] ∧
          q'.2.iter.i = p.2.iter.i + 1 ∧ q'.2.iter.slice = p.2.iter.slice ∧ q'.2.f = ()) ?_ ?_
      · exact map_next_lt p.2 hpf (by rw [hps]; exact hlt)
      · intro q hq
        obtain ⟨wv, hwq1, hwval, hq2i, hq2s, hq2f⟩ := hq
        simp only [hwq1]
        have hwval' : wv.val = wpop s.val[p.2.iter.i] := by
          simp only [hps] at hwval
          exact hwval
        have hsu := sumUpTo_succ_of_lt s.val p.2.iter.i hlt
        have hsum : p.1.val + wv.val = sumUpTo s.val (p.2.iter.i + 1) := by omega
        have hle := sumUpTo_le_popSumList s.val (p.2.iter.i + 1) (by omega)
        have hbound_add : p.1.val + wv.val < 2 ^ UScalarTy.Usize.numBits := by omega
        refine WP.spec_bind (Pₘ := fun acc' => acc'.val = p.1.val + wv.val) (uadd_spec p.1 wv hbound_add) ?_
        intro acc' hacc'
        simp only [WP.spec_ok]
        refine ⟨?_, ?_⟩
        · exact ⟨by simp [hq2f], hq2s.trans hps, by rw [hacc', hq2i]; exact hsum, by rw [hq2i]; omega⟩
        · rw [hq2i]
          omega
    · have hieq : p.2.iter.i = s.val.length := by omega
      refine WP.spec_bind (Pₘ := fun q' => q'.1 = none) (map_next_ge p.2 (by rw [hps]; exact hlt)) ?_
      intro q hq
      simp only [hq, WP.spec_ok]
      rw [hpa, hieq, sumUpTo_len]
  · have hz : (0#usize : Std.Usize).val = 0 := by decide
    exact ⟨hmf, hms, by rw [hz, hmi0]; simp only [sumUpTo], by rw [hmi0]; omega⟩

/-- WP specification of the `|planes| planes.iter().map(|w| w.count_ones() as usize).sum()` closure. -/
theorem call_once_vec_spec (planes : alloc.vec.Vec Std.U64)
    (hbound : popSumList planes.val < 2 ^ UScalarTy.Usize.numBits) :
    trit_core.bulk.TriVec.count_unknowns.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64Usize.call_once () planes
      ⦃ fun r => r.val = popSumList planes.val ⦄ := by
  unfold trit_core.bulk.TriVec.count_unknowns.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64Usize.call_once
  have hds : alloc.vec.Vec.deref planes = alloc.vec.Vec.deref planes := rfl
  refine WP.spec_bind (Pₘ := fun it : core.slice.iter.Iter Std.U64 =>
    it.slice = alloc.vec.Vec.deref planes ∧ it.i = 0) ?_ ?_
  · have hit : core.slice.Slice.iter (alloc.vec.Vec.deref planes) =
        ok { slice := alloc.vec.Vec.deref planes, i := 0 } := rfl
    rw [hit, WP.spec_ok]
    exact ⟨rfl, rfl⟩
  · intro it hit
    obtain ⟨hits, hii⟩ := hit
    refine WP.spec_bind (Pₘ := fun m : MapIt =>
      m.iter = it ∧ m.f = ()) ?_ ?_
    · have hm : core.iter.traits.iterator.Iterator.map.default
          (core.iter.traits.iterator.IteratorSliceIter Std.U64)
          trit_core.bulk.TriVec.count_unknowns.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Usize
          it () = ok { iter := it, f := () } := rfl
      rw [hm, WP.spec_ok]
      exact ⟨rfl, rfl⟩
    · intro m hm
      obtain ⟨hmit, hmf⟩ := hm
      have hms : m.iter.slice = alloc.vec.Vec.deref planes := by rw [hmit, hits]
      have hmi0 : m.iter.i = 0 := by rw [hmit, hii]
      have hsum := sum_map_spec (alloc.vec.Vec.deref planes) m hms hmi0 hmf (by rw [deref_val]; exact hbound)
      have hsm : core.iter.traits.iterator.Iterator.sum.default
          (trit_core.core.iter.adapters.map.Map.Insts.CoreIterTraitsIteratorIterator
            (core.iter.traits.iterator.IteratorSliceIter Std.U64)
            trit_core.bulk.TriVec.count_unknowns.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Usize)
          trit_core.Usize.Insts.CoreIterTraitsAccumSumUsize m =
          Usize.Insts.CoreIterTraitsAccumSumUsize.sum _ m := rfl
      rw [hsm]
      have hfin : (fun r : Std.Usize => r.val = popSumList (alloc.vec.Vec.deref planes).val) =
          (fun r : Std.Usize => r.val = popSumList planes.val) := by
        rw [deref_val]
      rw [hfin] at hsum
      exact hsum

/-- WP specification of unmodified `TriVec::count_unknowns` (`bulk.rs:285-289`), linking its Aeneas `Result`
to the pure population-count sum of `self.unknowns` (with a `usize` no-overflow bound). -/
theorem count_unknowns_spec (self : trit_core.bulk.TriVec)
    (hbound : popSumOpt self.unknowns < 2 ^ UScalarTy.Usize.numBits) :
    trit_core.bulk.TriVec.count_unknowns self ⦃ fun r => r.val = popSumOpt self.unknowns ⦄ := by
  unfold trit_core.bulk.TriVec.count_unknowns
  refine WP.spec_bind (Pₘ := fun o : Option (alloc.vec.Vec Std.U64) => o = self.unknowns) ?_ ?_
  · rw [core.option.Option.as_ref, WP.spec_ok]
  · intro o ho
    subst o
    cases huo : self.unknowns with
    | none =>
        have hmo : core.option.Option.map_or
            trit_core.bulk.TriVec.count_unknowns.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64Usize
            none 0#usize () = ok (0#usize : Std.Usize) := by
          simp only [core.option.Option.map_or]
        simp only [huo] at hbound ⊢
        rw [hmo, WP.spec_ok]
        have hz : (0#usize : Std.Usize).val = 0 := by decide
        rw [hz]
        simp only [popSumOpt]
    | some planes =>
        have hpop : popSumOpt (some planes) = popSumList planes.val := by
          simp only [popSumOpt]
        simp only [huo] at hbound ⊢
        rw [hpop]
        have hmo : core.option.Option.map_or
            trit_core.bulk.TriVec.count_unknowns.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64Usize
            (some planes) 0#usize () =
            trit_core.bulk.TriVec.count_unknowns.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64Usize.call_once () planes := by
          simp only [core.option.Option.map_or]
        rw [hmo]
        exact call_once_vec_spec planes hbound

end UnmodCountSpec
