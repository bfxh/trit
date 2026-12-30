import ExtractLocalProof

namespace ExtractPackedProof

open Aeneas Aeneas.Std Result ControlFlow Error
open ExtractLocalProof

section ScalarHelpers

theorem UScalar.add_eq_ok {ty : UScalarTy} (x y : UScalar ty)
    (h : x.val + y.val < 2 ^ ty.numBits) :
    x + y = ok (UScalar.ofNatCore (x.val + y.val) h) := by
  change UScalar.add x y = _
  simp [UScalar.add, UScalar.tryMk, UScalar.tryMkOpt, h, UScalar.ofNatCore]

theorem UScalar.rem_eq_ok {ty : UScalarTy} (x y : UScalar ty) (hy : y.val ≠ 0) :
    x % y = ok (UScalar.mk (BitVec.umod x.bv y.bv)) := by
  change UScalar.rem x y = _
  simp [UScalar.rem, hy]

theorem Usize_val_zero : (0#usize).val = 0 := rfl
theorem Usize_val_one : (1#usize).val = 1 := rfl
theorem Usize_val_two : (2#usize).val = 2 := rfl
theorem Usize_val_three : (3#usize).val = 3 := rfl

abbrev twoUsize : Usize := 2#usize
theorem twoUsize_val : twoUsize.val = 2 := rfl
theorem twoUsize_eq : (2#usize : Usize) = twoUsize := rfl
abbrev threeUsize : Usize := 3#usize
theorem threeUsize_val : threeUsize.val = 3 := rfl
theorem threeUsize_eq : (3#usize : Usize) = threeUsize := rfl

theorem U32_val_zero : (0#u32).val = 0 := rfl
theorem U32_val_one : (1#u32).val = 1 := rfl

theorem Usize_numBits_large (n : Nat) (h : n ≤ 1000) :
    n < 2 ^ UScalarTy.Usize.numBits := by
  rw [UScalarTy.Usize_numBits_eq]
  rcases System.Platform.numBits_eq with hb | hb <;> rw [hb]
  · norm_num
    omega
  · norm_num
    omega

theorem Usize_mod3_val (x : Usize) :
    ∃ h : x.val % 3 < 2 ^ UScalarTy.Usize.numBits,
      x % 3#usize = ok (Usize.ofNatCore (x.val % 3) h) := by
  let three : Usize := 3#usize
  have hthree : three.val = 3 := Usize_val_three
  have hmod : x.val % 3 ≤ 1000 := by omega
  have hbound : x.val % 3 < 2 ^ UScalarTy.Usize.numBits := Usize_numBits_large _ hmod
  refine ⟨hbound, ?_⟩
  change x % three = ok (Usize.ofNatCore (x.val % 3) hbound)
  rw [UScalar.rem_eq_ok x three (by rw [hthree]; decide)]
  apply congrArg ok
  apply UScalar.eq_of_val_eq
  change (BitVec.umod x.bv three.bv).toNat = x.val % 3
  change (x.bv % three.bv).toNat = x.val % 3
  rw [BitVec.toNat_umod]
  change x.bv.toNat % three.bv.toNat = x.val % 3
  rw [show three.bv.toNat = 3 from hthree]
  rfl

end ScalarHelpers

section IterHelpers

theorem IteratorSliceIter_next_some (s : Slice Std.U64) (i : Nat) (hi : i < s.val.length) :
    core.slice.iter.IteratorSliceIter.next (T := Std.U64) { slice := s, i := i } =
      ok (some s.val[i], { slice := s, i := i + 1 }) := by
  simp [core.slice.iter.IteratorSliceIter.next, hi]
  exact Slice.getElem_Nat_eq s i hi

theorem IteratorSliceIter_next_none (s : Slice Std.U64) (i : Nat) (hi : ¬ i < s.val.length) :
    core.slice.iter.IteratorSliceIter.next (T := Std.U64) { slice := s, i := i } =
      ok (none, { slice := s, i := i }) := by
  simp [core.slice.iter.IteratorSliceIter.next, hi]

theorem enumerate_next_some (s : Slice Std.U64) (i : Nat) (hi : i < s.val.length)
    (hcount : i < 2 ^ UScalarTy.Usize.numBits) :
    ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits,
      core.iter.adapters.enumerate.IteratorEnumerate.next
        (core.iter.traits.iterator.IteratorSliceIter Std.U64)
        { iter := { slice := s, i := i }, count := Usize.ofNatCore i hcount } =
      ok (some (Usize.ofNatCore i hcount, s.val[i]),
          { iter := { slice := s, i := i + 1 }, count := Usize.ofNatCore (i + 1) hcount' }) := by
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
  rw [IteratorSliceIter_next_some s i hi]
  simp only [Std.bind_ok]
  rw [hadd]
  simp only [Std.bind_ok]
  apply congrArg ok
  congr 1

theorem enumerate_next_none (s : Slice Std.U64) (i : Nat) (hi : ¬ i < s.val.length)
    (hcount : i < 2 ^ UScalarTy.Usize.numBits) :
    core.iter.adapters.enumerate.IteratorEnumerate.next
      (core.iter.traits.iterator.IteratorSliceIter Std.U64)
      { iter := { slice := s, i := i }, count := Usize.ofNatCore i hcount } =
      ok (none, { iter := { slice := s, i := i }, count := Usize.ofNatCore i hcount }) := by
  unfold core.iter.adapters.enumerate.IteratorEnumerate.next
  dsimp only
  rw [IteratorSliceIter_next_none s i hi]
  simp [Std.bind_ok]

end IterHelpers

section UpdateHelpers

theorem count_ones_eq (q : Std.U64)
    (h : extract_local.popcount64 q < 2 ^ UScalarTy.U32.numBits) :
    extract_local.core.num.U64.count_ones q =
      ok (U32.ofNatCore (extract_local.popcount64 q) h) := rfl

theorem cast_usize_val (x : U32) (hx : x.val < 2 ^ UScalarTy.Usize.numBits) :
    (UScalar.cast UScalarTy.Usize x).val = x.val := by
  rw [UScalar.cast_val_eq]
  exact Nat.mod_eq_of_lt hx

theorem fromBool_val (b : Bool) :
    (core.convert.num.FromUsizeBool.from b).val = if b then 1 else 0 := by
  cases b <;> rfl

theorem popcount64_zero : extract_local.popcount64 (0#u64) = 0 := by
  decide

theorem Usize_mod3_val_three (x : Usize) :
    ∃ h : x.val % 3 < 2 ^ UScalarTy.Usize.numBits,
      x % threeUsize = ok (Usize.ofNatCore (x.val % 3) h) := by
  have h := Usize_mod3_val x
  rw [threeUsize_eq] at h
  exact h

theorem usize_chain (x0 x2 x4 : Usize) (h0 : x0.val < 3) (h2 : x2.val ≤ 64)
    (h4 : x4.val ≤ 1) :
    ∃ r : Usize, r.val = (x0.val + x2.val + x4.val + 2) % 3 ∧
      (do
        let i3 ← x0 + x2
        let i5 ← i3 + x4
        let i6 ← i5 + twoUsize
        let acc1 ← i6 % threeUsize
        ok acc1) = ok r := by
  have b1 : x0.val + x2.val < 2 ^ UScalarTy.Usize.numBits :=
    Usize_numBits_large _ (by omega)
  have hadd1 : x0 + x2 = ok (Usize.ofNatCore (x0.val + x2.val) b1) :=
    UScalar.add_eq_ok x0 x2 b1
  let y1 : Usize := Usize.ofNatCore (x0.val + x2.val) b1
  have hy1 : y1.val = x0.val + x2.val := rfl
  have b2 : y1.val + x4.val < 2 ^ UScalarTy.Usize.numBits :=
    Usize_numBits_large _ (by omega)
  have hadd2 : y1 + x4 = ok (Usize.ofNatCore (y1.val + x4.val) b2) :=
    UScalar.add_eq_ok y1 x4 b2
  let y2 : Usize := Usize.ofNatCore (y1.val + x4.val) b2
  have hy2 : y2.val = y1.val + x4.val := rfl
  have b3 : y2.val + (twoUsize).val < 2 ^ UScalarTy.Usize.numBits :=
    Usize_numBits_large _ (by rw [twoUsize_val]; omega)
  have hadd3 : y2 + twoUsize = ok (Usize.ofNatCore (y2.val + (twoUsize).val) b3) :=
    UScalar.add_eq_ok y2 twoUsize b3
  let y3 : Usize := Usize.ofNatCore (y2.val + (twoUsize).val) b3
  have hy3 : y3.val = y2.val + (twoUsize).val := rfl
  obtain ⟨bm, hmod⟩ := Usize_mod3_val_three y3
  refine ⟨Usize.ofNatCore (y3.val % 3) bm, ?_, ?_⟩
  · rw [show (Usize.ofNatCore (y3.val % 3) bm).val = y3.val % 3 from rfl]
    rw [hy3, hy2, hy1]
    rw [twoUsize_val]
  · change Std.bind (x0 + x2) (fun i3 =>
      Std.bind (i3 + x4) (fun i5 =>
        Std.bind (i5 + twoUsize) (fun i6 =>
          Std.bind (i6 % threeUsize) (fun acc1 => ok acc1)))) = _
    rw [hadd1, Std.bind_ok]
    change Std.bind (y1 + x4) (fun i5 =>
      Std.bind (i5 + twoUsize) (fun i6 =>
        Std.bind (i6 % threeUsize) (fun acc1 => ok acc1))) = _
    rw [hadd2, Std.bind_ok]
    change Std.bind (y2 + twoUsize) (fun i6 =>
      Std.bind (i6 % threeUsize) (fun acc1 => ok acc1)) = _
    rw [hadd3, Std.bind_ok]
    change Std.bind (y3 % threeUsize) (fun acc1 => ok acc1) = _
    rw [hmod, Std.bind_ok]

theorem packed_update_cont (q : Std.U64) (carry : Bool) (acc : Usize) (hacc : acc.val < 3)
    (a b : Std.U64)
    (hmod : (extract_local.popcount64 q + (if carry then 1 else 0) + 2) % 3 =
      (extract_local.popcount64 a + 2 * extract_local.popcount64 b) % 3) :
    ∃ acc' : Usize, acc'.val = (acc.val + extract_local.popcount64 a +
        2 * extract_local.popcount64 b) % 3 ∧
      (do
        let i1 ← extract_local.core.num.U64.count_ones q
        let i2 ← lift (UScalar.cast UScalarTy.Usize i1)
        let i3 ← acc + i2
        let i4 ← lift (core.convert.num.FromUsizeBool.from carry)
        let i5 ← i3 + i4
        let i6 ← i5 + twoUsize
        let acc1 ← i6 % threeUsize
        ok acc1) = ok acc' := by
  let p := extract_local.popcount64 q
  have hp_le : p ≤ 64 := extract_local.popcount64_le q
  have hpc : p < 2 ^ UScalarTy.U32.numBits := by
    rw [UScalarTy.U32_numBits_eq]
    norm_num
    omega
  let c1 : U32 := U32.ofNatCore p hpc
  have hcnt : extract_local.core.num.U64.count_ones q = ok c1 :=
    count_ones_eq q hpc
  let x2 : Usize := UScalar.cast UScalarTy.Usize c1
  have hx2 : x2.val = p := by
    have hlt : c1.val < 2 ^ UScalarTy.Usize.numBits := by
      change p < 2 ^ UScalarTy.Usize.numBits
      exact Usize_numBits_large p (by omega)
    dsimp [x2]
    rw [cast_usize_val c1 hlt]
    rfl
  have hx2_le : x2.val ≤ 64 := by rw [hx2]; exact hp_le
  let x4 : Usize := core.convert.num.FromUsizeBool.from carry
  have hx4 : x4.val = (if carry then 1 else 0) := fromBool_val carry
  have hx4_le : x4.val ≤ 1 := by rw [hx4]; cases carry <;> decide
  obtain ⟨r, hrval, hchain⟩ := usize_chain acc x2 x4 hacc hx2_le hx4_le
  refine ⟨r, ?_, ?_⟩
  · rw [hrval, hx2, hx4]
    rw [show acc.val + p + (if carry then 1 else 0) + 2 =
        acc.val + (p + (if carry then 1 else 0) + 2) by omega]
    have hp : p = extract_local.popcount64 q := rfl
    rw [hp, Nat.add_mod, hmod, ← Nat.add_mod, Nat.add_assoc]
  · change Std.bind (extract_local.core.num.U64.count_ones q) (fun i1 =>
      Std.bind (lift (UScalar.cast UScalarTy.Usize i1)) (fun i2 =>
        Std.bind (acc + i2) (fun i3 =>
          Std.bind (lift (core.convert.num.FromUsizeBool.from carry)) (fun i4 =>
            Std.bind (i3 + i4) (fun i5 =>
              Std.bind (i5 + twoUsize) (fun i6 =>
                Std.bind (i6 % threeUsize) (fun acc1 => ok acc1))))))) = ok r
    rw [hcnt, Std.bind_ok]
    change Std.bind (lift x2) (fun i2 =>
        Std.bind (acc + i2) (fun i3 =>
          Std.bind (lift x4) (fun i4 =>
            Std.bind (i3 + i4) (fun i5 =>
              Std.bind (i5 + twoUsize) (fun i6 =>
                Std.bind (i6 % threeUsize) (fun acc1 => ok acc1)))))) = ok r
    change Std.bind (ok x2) (fun i2 =>
        Std.bind (acc + i2) (fun i3 =>
          Std.bind (ok x4) (fun i4 =>
            Std.bind (i3 + i4) (fun i5 =>
              Std.bind (i5 + twoUsize) (fun i6 =>
                Std.bind (i6 % threeUsize) (fun acc1 => ok acc1)))))) = ok r
    rw [Std.bind_ok]
    change Std.bind (acc + x2) (fun i3 =>
        Std.bind (ok x4) (fun i4 =>
          Std.bind (i3 + i4) (fun i5 =>
            Std.bind (i5 + twoUsize) (fun i6 =>
              Std.bind (i6 % threeUsize) (fun acc1 => ok acc1))))) = ok r
    simp only [Std.bind_ok]
    change Std.bind (acc + x2) (fun i3 =>
        Std.bind (i3 + x4) (fun i5 =>
          Std.bind (i5 + twoUsize) (fun i6 =>
            Std.bind (i6 % threeUsize) (fun acc1 => ok acc1)))) = ok r
    exact hchain

theorem packed_after_carry (a iword : Std.U64) (hdisj : (a &&& iword) = 0#u64)
    (acc : Usize) (hacc : acc.val < 3) :
    ∃ acc' : Usize, acc'.val = (acc.val + extract_local.popcount64 a +
        2 * extract_local.popcount64 iword) % 3 ∧
      (do
        let (q, carry) ← extract_local.carry_word a iword
        let i1 ← extract_local.core.num.U64.count_ones q
        let i2 ← lift (UScalar.cast UScalarTy.Usize i1)
        let i3 ← acc + i2
        let i4 ← lift (core.convert.num.FromUsizeBool.from carry)
        let i5 ← i3 + i4
        let i6 ← i5 + twoUsize
        let acc1 ← i6 % threeUsize
        ok acc1) = ok acc' := by
  obtain ⟨q, carry, hcw, hmod⟩ := carry_word_correct a iword hdisj
  obtain ⟨acc', hval, hcont⟩ := packed_update_cont q carry acc hacc a iword hmod
  refine ⟨acc', hval, ?_⟩
  change Std.bind (extract_local.carry_word a iword) (fun p =>
    (fun (q : Std.U64) (carry : Bool) =>
      Std.bind (extract_local.core.num.U64.count_ones q) (fun i1 =>
        Std.bind (lift (UScalar.cast UScalarTy.Usize i1)) (fun i2 =>
          Std.bind (acc + i2) (fun i3 =>
            Std.bind (lift (core.convert.num.FromUsizeBool.from carry)) (fun i4 =>
              Std.bind (i3 + i4) (fun i5 =>
                Std.bind (i5 + twoUsize) (fun i6 =>
                  Std.bind (i6 % threeUsize) (fun acc1 => ok acc1)))))))) p.1 p.2) = ok acc'
  rw [hcw, Std.bind_ok]
  exact hcont

abbrev packedAfterWordWith {β : Type} (q : Std.U64) (carry : Bool) (acc : Usize)
    (k : Usize → Result β) : Result β := do
  let i1 ← extract_local.core.num.U64.count_ones q
  let i2 ← lift (UScalar.cast UScalarTy.Usize i1)
  let i3 ← acc + i2
  let i4 ← lift (core.convert.num.FromUsizeBool.from carry)
  let i5 ← i3 + i4
  let i6 ← i5 + twoUsize
  let acc1 ← i6 % threeUsize
  k acc1

abbrev packedAfterWord (q : Std.U64) (carry : Bool) (acc : Usize) : Result Usize :=
  packedAfterWordWith q carry acc (fun x => ok x)

theorem packed_update_afterWord (q : Std.U64) (carry : Bool) (acc : Usize) (hacc : acc.val < 3)
    (a b : Std.U64)
    (hmod : (extract_local.popcount64 q + (if carry then 1 else 0) + 2) % 3 =
      (extract_local.popcount64 a + 2 * extract_local.popcount64 b) % 3) :
    ∃ acc' : Usize, acc'.val = (acc.val + extract_local.popcount64 a +
        2 * extract_local.popcount64 b) % 3 ∧
      packedAfterWord q carry acc = ok acc' := by
  obtain ⟨acc', hval, heq⟩ := packed_update_cont q carry acc hacc a b hmod
  refine ⟨acc', hval, ?_⟩
  change (do
    let i1 ← extract_local.core.num.U64.count_ones q
    let i2 ← lift (UScalar.cast UScalarTy.Usize i1)
    let i3 ← acc + i2
    let i4 ← lift (core.convert.num.FromUsizeBool.from carry)
    let i5 ← i3 + i4
    let i6 ← i5 + twoUsize
    let acc1 ← i6 % threeUsize
    ok acc1) = ok acc'
  exact heq
theorem packedAfterWordWith_bind {β : Type} (q : Std.U64) (carry : Bool) (acc : Usize)
    (k : Usize → Result β) :
    packedAfterWordWith q carry acc k = Std.bind (packedAfterWord q carry acc) k := by
  simp [packedAfterWordWith, packedAfterWord]

theorem packed_update_afterWordWith (q : Std.U64) (carry : Bool) (acc : Usize)
    (hacc : acc.val < 3) (a b : Std.U64)
    (hmod : (extract_local.popcount64 q + (if carry then 1 else 0) + 2) % 3 =
      (extract_local.popcount64 a + 2 * extract_local.popcount64 b) % 3) :
    ∃ acc' : Usize, acc'.val = (acc.val + extract_local.popcount64 a +
        2 * extract_local.popcount64 b) % 3 ∧
      ∀ {β : Type} (k : Usize → Result β),
        packedAfterWordWith q carry acc k = k acc' := by
  obtain ⟨acc', hval, hok⟩ := packed_update_afterWord q carry acc hacc a b hmod
  refine ⟨acc', hval, ?_⟩
  intro β k
  rw [packedAfterWordWith_bind, hok, Std.bind_ok]


end UpdateHelpers

section BodyHelpers

theorem slice_index_usize_eq (s : Slice Std.U64) (i : Nat)
    (hi : i < s.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits) :
    Slice.index_usize s (Usize.ofNatCore i hcount) = ok s.val[i] := by
  unfold Slice.index_usize
  rw [Slice.getElem?_Usize_eq]
  simp only [show (Usize.ofNatCore i hcount).val = i from rfl, List.getElem?_eq_getElem hi]

theorem packed_closure_call_once (c : extract_local.packed.closure) (args : Slice Std.U64) :
    extract_local.packed.closure.Insts.CoreOpsFunctionFnOnceTupleShared1SliceU64U64.call_once
      c args = Slice.index_usize args c := by
  rfl

theorem map_or_none {T U F : Type} (inst : core.ops.function.FnOnce F T U)
    (d : U) (f : F) :
    extract_local.core.option.Option.map_or inst (none : Option T) d f = ok d := rfl

theorem map_or_some {T U F : Type} (inst : core.ops.function.FnOnce F T U)
    (x : T) (d : U) (f : F) :
    extract_local.core.option.Option.map_or inst (some x) d f = inst.call_once f x := rfl

abbrev iterState (s : Slice Std.U64) (i : Nat)
    (hcount : i < 2 ^ UScalarTy.Usize.numBits) :
    core.iter.adapters.enumerate.Enumerate (core.slice.iter.Iter Std.U64) :=
  { iter := { slice := s, i := i }, count := Usize.ofNatCore i hcount }

theorem packed_body_step_none (s : Slice Std.U64) (i : Nat) (hi : i < s.val.length)
    (hcount : i < 2 ^ UScalarTy.Usize.numBits)
    (acc : Usize) (hacc : acc.val < 3) :
    ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits, ∃ acc' : Usize,
      acc'.val = (acc.val + extract_local.popcount64 s.val[i]) % 3 ∧
      extract_local.packed_loop.body none
        { iter := { slice := s, i := i }, count := Usize.ofNatCore i hcount } acc =
      ok (ControlFlow.cont
        ({ iter := { slice := s, i := i + 1 }, count := Usize.ofNatCore (i + 1) hcount' },
         acc')) := by
  obtain ⟨hcount', henum⟩ := enumerate_next_some s i hi hcount
  refine ⟨hcount', ?_⟩
  let zero : Std.U64 := 0#u64
  have hdisj : (s.val[i] &&& zero) = zero := by
    apply UScalar.eq_of_val_eq
    change (s.val[i].bv &&& zero.bv).toNat = zero.val
    rw [show zero.bv = 0#64 from rfl, BitVec.and_zero]
    rfl
  have hdisj' : (s.val[i] &&& (0#u64)) = 0#u64 := by
    change (s.val[i] &&& zero) = zero
    exact hdisj
  obtain ⟨q, carry, hcw, hmod⟩ := carry_word_correct s.val[i] (0#u64) hdisj'
  obtain ⟨acc', hval, hafter⟩ := packed_update_afterWordWith q carry acc hacc s.val[i] (0#u64) hmod
  refine ⟨acc', ?_, ?_⟩
  · rw [hval, popcount64_zero]
    simp
  · unfold extract_local.packed_loop.body
    rw [henum]
    rw [Std.bind_ok]
    change (let (o, iter1) :=
        ((some (Usize.ofNatCore i hcount, s.val[i]) :
          Option (Usize × Std.U64)), iterState s (i + 1) hcount');
      match o with
      | none => ok (ControlFlow.done acc)
      | some p =>
        let (j, a) := p
        Std.bind (extract_local.core.option.Option.map_or
            extract_local.packed.closure.Insts.CoreOpsFunctionFnOnceTupleShared1SliceU64U64
            none (0#u64) j) (fun iw =>
          Std.bind (extract_local.carry_word a iw) (fun p2 =>
            match p2 with
            | (q, carry) =>
              packedAfterWordWith q carry acc (fun acc1 =>
                ok (ControlFlow.cont (iter1, acc1)))))) =
      ok (ControlFlow.cont (iterState s (i + 1) hcount', acc'))
    dsimp only
    rw [map_or_none]
    simp only [Std.bind_ok]
    rw [hcw]
    simp only [Std.bind_ok]
    rw [show packedAfterWordWith q carry acc (fun acc1 =>
          ok (ControlFlow.cont (iterState s (i + 1) hcount', acc1))) =
        ok (ControlFlow.cont (iterState s (i + 1) hcount', acc')) from
      hafter (k := fun acc1 => ok (ControlFlow.cont (iterState s (i + 1) hcount', acc1)))]

theorem packed_body_step_some (s bs : Slice Std.U64) (i : Nat)
    (hi : i < s.val.length) (hib : i < bs.val.length)
    (hcount : i < 2 ^ UScalarTy.Usize.numBits)
    (hdisj : (s.val[i] &&& bs.val[i]) = 0#u64)
    (acc : Usize) (hacc : acc.val < 3) :
    ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits, ∃ acc' : Usize,
      acc'.val = (acc.val + extract_local.popcount64 s.val[i] +
        2 * extract_local.popcount64 bs.val[i]) % 3 ∧
      extract_local.packed_loop.body (some bs)
        (iterState s i hcount) acc =
      ok (ControlFlow.cont (iterState s (i + 1) hcount', acc')) := by
  obtain ⟨hcount', henum⟩ := enumerate_next_some s i hi hcount
  refine ⟨hcount', ?_⟩
  obtain ⟨q, carry, hcw, hmod⟩ := carry_word_correct s.val[i] bs.val[i] hdisj
  obtain ⟨acc', hval, hafter⟩ :=
    packed_update_afterWordWith q carry acc hacc s.val[i] bs.val[i] hmod
  refine ⟨acc', hval, ?_⟩
  unfold extract_local.packed_loop.body
  rw [henum]
  rw [Std.bind_ok]
  change (let (o, iter1) :=
      ((some (Usize.ofNatCore i hcount, s.val[i]) :
        Option (Usize × Std.U64)), iterState s (i + 1) hcount');
    match o with
    | none => ok (ControlFlow.done acc)
    | some p =>
      let (j, a) := p
      Std.bind (extract_local.core.option.Option.map_or
          extract_local.packed.closure.Insts.CoreOpsFunctionFnOnceTupleShared1SliceU64U64
          (some bs) (0#u64) j) (fun iw =>
        Std.bind (extract_local.carry_word a iw) (fun p2 =>
          match p2 with
          | (q, carry) =>
            packedAfterWordWith q carry acc (fun acc1 =>
              ok (ControlFlow.cont (iter1, acc1)))))) =
    ok (ControlFlow.cont (iterState s (i + 1) hcount', acc'))
  dsimp only
  rw [map_or_some]
  change (do
      let iw ← Slice.index_usize bs (Usize.ofNatCore i hcount)
      let p2 ← extract_local.carry_word s.val[i] iw
      packedAfterWordWith p2.1 p2.2 acc (fun acc1 =>
        ok (ControlFlow.cont (iterState s (i + 1) hcount', acc1)))) =
    ok (ControlFlow.cont (iterState s (i + 1) hcount', acc'))
  rw [slice_index_usize_eq bs i hib hcount]
  simp only [Std.bind_ok]
  rw [hcw]
  simp only [Std.bind_ok]
  rw [show packedAfterWordWith q carry acc (fun acc1 =>
        ok (ControlFlow.cont (iterState s (i + 1) hcount', acc1))) =
      ok (ControlFlow.cont (iterState s (i + 1) hcount', acc')) from
    hafter (k := fun acc1 => ok (ControlFlow.cont (iterState s (i + 1) hcount', acc1)))]

end BodyHelpers

section LoopProof

def wordAt (b : Option (Slice Std.U64)) (i : Nat) : Std.U64 :=
  match b with
  | none => 0#u64
  | some bs => if h : i < bs.val.length then bs.val[i] else 0#u64

theorem wordAt_none (i : Nat) : wordAt none i = 0#u64 := rfl

theorem wordAt_some_of_lt {bs : Slice Std.U64} {i : Nat} (h : i < bs.val.length) :
    wordAt (some bs) i = bs.val[i] := by
  simp [wordAt, h]

def packedFold (s : Slice Std.U64) (b : Option (Slice Std.U64)) (i acc : Nat) : Nat :=
  if h : i < s.val.length then
    packedFold s b (i + 1)
      ((acc + extract_local.popcount64 s.val[i] +
        2 * extract_local.popcount64 (wordAt b i)) % 3)
  else acc
termination_by s.val.length - i
decreasing_by omega

theorem packedFold_step (s : Slice Std.U64) (b : Option (Slice Std.U64)) (i acc : Nat)
    (h : i < s.val.length) :
    packedFold s b i acc =
      packedFold s b (i + 1)
        ((acc + extract_local.popcount64 s.val[i] +
          2 * extract_local.popcount64 (wordAt b i)) % 3) := by
  rw [packedFold, dif_pos h]

theorem packedFold_stop (s : Slice Std.U64) (b : Option (Slice Std.U64)) (i acc : Nat)
    (h : ¬ i < s.val.length) : packedFold s b i acc = acc := by
  rw [packedFold, dif_neg h]

theorem packed_loop_correct_aux (s : Slice Std.U64) (b : Option (Slice Std.U64))
    (hlen : match b with | none => True | some bs => bs.val.length = s.val.length)
    (hdisj : ∀ i (hi : i < s.val.length), (s.val[i] &&& wordAt b i) = 0#u64) :
    ∀ rem i acc (hcount : i < 2 ^ UScalarTy.Usize.numBits),
      i ≤ s.val.length → s.val.length - i = rem → acc.val < 3 →
      ∃ r : Usize, r.val = packedFold s b i acc.val ∧
        extract_local.packed_loop (iterState s i hcount) b acc = ok r := by
  intro rem
  induction rem with
  | zero =>
    intro i acc hcount hi hrem hacc
    have hnot : ¬ i < s.val.length := by omega
    have henum := enumerate_next_none s i hnot hcount
    have hbody : extract_local.packed_loop.body b (iterState s i hcount) acc =
        ok (ControlFlow.done acc) := by
      unfold extract_local.packed_loop.body
      rw [henum]
      rw [Std.bind_ok]
      change ok (ControlFlow.done acc) = ok (ControlFlow.done acc)
      rfl
    refine ⟨acc, ?_, ?_⟩
    · rw [packedFold_stop s b i acc.val hnot]
    · have hloopdef : extract_local.packed_loop (iterState s i hcount) b acc =
          loop (fun x => match x with
            | (iter1, acc1) => extract_local.packed_loop.body b iter1 acc1)
            (iterState s i hcount, acc) := rfl
      rw [hloopdef, loop.eq_1]
      rw [show (match (iterState s i hcount, acc) with
          | (iter1, acc1) => extract_local.packed_loop.body b iter1 acc1) =
        extract_local.packed_loop.body b (iterState s i hcount) acc from rfl]
      rw [hbody]
      simp only [Std.bind_ok]
  | succ rem ih =>
    intro i acc hcount hi hrem hacc
    have hlt : i < s.val.length := by omega
    have hdisj_i := hdisj i hlt
    have hstep : ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits, ∃ acc' : Usize,
        acc'.val = (acc.val + extract_local.popcount64 s.val[i] +
          2 * extract_local.popcount64 (wordAt b i)) % 3 ∧
        extract_local.packed_loop.body b (iterState s i hcount) acc =
          ok (ControlFlow.cont (iterState s (i + 1) hcount', acc')) := by
      cases b with
      | none =>
        obtain ⟨hc', acc', hval, hbodyeq⟩ :=
          packed_body_step_none s i hlt hcount acc hacc
        refine ⟨hc', acc', ?_, hbodyeq⟩
        rw [hval, wordAt_none, popcount64_zero]
        simp
      | some bs =>
        have hblen : bs.val.length = s.val.length := hlen
        have hbi : i < bs.val.length := by omega
        have hdisj_some : (s.val[i] &&& bs.val[i]) = 0#u64 := by
          simpa [wordAt_some_of_lt hbi] using hdisj_i
        obtain ⟨hc', acc', hval, hbodyeq⟩ :=
          packed_body_step_some s bs i hlt hbi hcount hdisj_some acc hacc
        refine ⟨hc', acc', ?_, hbodyeq⟩
        rw [hval, wordAt_some_of_lt hbi]
    obtain ⟨hcount', acc', hval_acc, hbody⟩ := hstep
    have hacc' : acc'.val < 3 := by
      rw [hval_acc]
      exact Nat.mod_lt _ (by decide)
    have hrem' : s.val.length - (i + 1) = rem := by omega
    obtain ⟨r, hrval, hloop⟩ :=
      ih (i + 1) acc' hcount' (by omega) hrem' hacc'
    refine ⟨r, ?_, ?_⟩
    · rw [packedFold_step s b i acc.val hlt, hrval, hval_acc]
    · have hloopdef : extract_local.packed_loop (iterState s i hcount) b acc =
          loop (fun x => match x with
            | (iter1, acc1) => extract_local.packed_loop.body b iter1 acc1)
            (iterState s i hcount, acc) := rfl
      rw [hloopdef, loop.eq_1]
      rw [show (match (iterState s i hcount, acc) with
          | (iter1, acc1) => extract_local.packed_loop.body b iter1 acc1) =
        extract_local.packed_loop.body b (iterState s i hcount) acc from rfl]
      rw [hbody]
      simp only [Std.bind_ok]
      exact hloop

end LoopProof

section PackedMain

def unknownsSlice (x : extract_local.TriVec) : Option (Slice Std.U64) :=
  match x.unknowns with
  | none => none
  | some u => some (alloc.vec.Vec.deref u)

theorem TriVec_ones_eq (x : extract_local.TriVec) :
    extract_local.TriVec.impl.ones x = ok (alloc.vec.Vec.deref x.ones) := rfl

theorem TriVec_unknowns_eq (x : extract_local.TriVec) :
    extract_local.TriVec.impl.unknowns x = ok (unknownsSlice x) := by
  unfold extract_local.TriVec.impl.unknowns extract_local.core.option.Option.as_deref
    unknownsSlice
  cases x.unknowns with
  | none => rfl
  | some u =>
    simp only [Std.bind_ok]

theorem enumerate_zero_eq (s : Slice Std.U64) (h0 : 0 < 2 ^ UScalarTy.Usize.numBits) :
    core.iter.traits.iterator.Iterator.enumerate.trait_default
      (core.iter.traits.iterator.IteratorSliceIter Std.U64)
      { slice := s, i := 0 } = ok (iterState s 0 h0) := by
  unfold core.iter.traits.iterator.Iterator.enumerate.trait_default
  unfold core.iter.traits.iterator.Iterator.enumerate.default
  apply congrArg ok
  congr 1

theorem packed_correct (x : extract_local.TriVec)
    (hlen : match unknownsSlice x with
      | none => True
      | some bs => bs.val.length = (alloc.vec.Vec.deref x.ones).val.length)
    (hdisj : ∀ i (hi : i < (alloc.vec.Vec.deref x.ones).val.length),
      ((alloc.vec.Vec.deref x.ones).val[i] &&& wordAt (unknownsSlice x) i) = 0#u64) :
    ∃ r : Usize, extract_local.packed x = ok r ∧
      r.val = packedFold (alloc.vec.Vec.deref x.ones) (unknownsSlice x) 0 0 := by
  have h0 : 0 < 2 ^ UScalarTy.Usize.numBits := Usize_numBits_large 0 (by omega)
  have hcount0 : 0 < 2 ^ UScalarTy.Usize.numBits := h0
  have hacc0 : (0#usize).val < 3 := by rw [Usize_val_zero]; decide
  obtain ⟨r, hrval, hloop⟩ :=
    packed_loop_correct_aux (alloc.vec.Vec.deref x.ones) (unknownsSlice x) hlen hdisj
      ((alloc.vec.Vec.deref x.ones).val.length) 0 (0#usize) hcount0
      (Nat.zero_le _) rfl hacc0
  refine ⟨r, ?_, hrval⟩
  unfold extract_local.packed
  rw [TriVec_unknowns_eq, TriVec_ones_eq]
  simp only [Std.bind_ok]
  rw [show core.slice.Slice.iter (alloc.vec.Vec.deref x.ones) =
      ok { slice := alloc.vec.Vec.deref x.ones, i := 0 } from rfl]
  simp only [Std.bind_ok]
  rw [enumerate_zero_eq (alloc.vec.Vec.deref x.ones) h0]
  simp only [Std.bind_ok]
  exact hloop

end PackedMain

end ExtractPackedProof
