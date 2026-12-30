import ExtractInvariants

namespace ExtractBulkShared

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof

theorem rem64_eq (len : Usize) :
    ∃ r : Usize, len % 64#usize = ok r ∧ r.val = len.val % 64 := by
  let c64 : Usize := 64#usize
  have hc64 : c64.val = 64 := rfl
  let r : Usize := UScalar.mk (BitVec.umod len.bv c64.bv)
  have hrem : len % 64#usize = ok r := by
    change len % c64 = ok r
    rw [ExtractPackedProof.UScalar.rem_eq_ok len c64 (by rw [hc64]; decide)]
  refine ⟨r, hrem, ?_⟩
  dsimp only [r]
  change (len.bv % c64.bv).toNat = len.val % 64
  rw [BitVec.toNat_umod]
  rw [show c64.bv.toNat = 64 from hc64]
  rfl

def shiftedOne (r : Usize) : U64 := UScalar.mk ((1#64) <<< r.val)

theorem shift_one_eq (r : Usize) (hr : r.val < 64) :
    (1#u64) <<< r = ok (shiftedOne r) := by
  change UScalar.shiftLeft_UScalar (1#u64) r = ok (shiftedOne r)
  rw [UScalar.shiftLeft_UScalar, UScalar.shiftLeft]
  simp [hr, shiftedOne]

theorem shiftedOne_val (r : Usize) (hr : r.val < 64) :
    (shiftedOne r).val = 2 ^ r.val := by
  dsimp only [shiftedOne]
  change ((1#64) <<< r.val).toNat = 2 ^ r.val
  rw [BitVec.toNat_shiftLeft]
  rw [BitVec.toNat_one (by decide)]
  rw [Nat.shiftLeft_eq]
  simp only [Nat.one_mul]
  have hpow : 2 ^ r.val < 2 ^ 64 := Nat.pow_lt_pow_right (by decide) hr
  rw [Nat.mod_eq_of_lt hpow]

theorem shiftedOne_eq_twoPow (r : Usize) (hr : r.val < 64) :
    shiftedOne r = UScalar.mk (ty := .U64) (BitVec.twoPow 64 r.val) := by
  apply UScalar.eq_of_val_eq
  change (shiftedOne r).bv.toNat = (BitVec.twoPow 64 r.val).toNat
  rw [BitVec.toNat_twoPow]
  have hval := shiftedOne_val r hr
  change (shiftedOne r).val = 2 ^ r.val % 2 ^ 64
  rw [hval]
  exact (Nat.mod_eq_of_lt (Nat.pow_lt_pow_right (by decide) hr)).symm

theorem sub_one_eq_ok (z1 : U64) (hge : 1 ≤ z1.val) :
    ∃ z : U64, z1 - 1#u64 = ok z ∧ z.val = z1.val - 1 := by
  let one : U64 := 1#u64
  have hone : one.val = 1 := rfl
  have hnot : ¬ z1.val < one.val := by rw [hone]; omega
  have hlt : z1.val < 2 ^ 64 := by
    have h := z1.bv.isLt
    change z1.bv.toNat < 2 ^ UScalarTy.U64.numBits at h
    change z1.val < 2 ^ 64
    exact h
  let z : U64 := UScalar.mk (ty := .U64) (BitVec.ofNat UScalarTy.U64.numBits (z1.val - 1))
  refine ⟨z, ?_, ?_⟩
  · change z1 - one = ok z
    change UScalar.sub z1 one = ok z
    have hsub : UScalar.sub z1 one =
        ok (UScalar.mk (ty := .U64) (BitVec.ofNat UScalarTy.U64.numBits (z1.val - one.val))) := by
      unfold UScalar.sub
      rw [if_neg hnot]
    rw [hsub]
    congr 1
  · dsimp only [z]
    change (BitVec.ofNat UScalarTy.U64.numBits (z1.val - 1)).toNat = z1.val - 1
    rw [show UScalarTy.U64.numBits = 64 from rfl]
    rw [BitVec.toNat_ofNat]
    have hlt' : z1.val - 1 < 2 ^ 64 := by omega
    rw [Nat.mod_eq_of_lt hlt']

theorem div_ceil64_eq (len : Usize) :
    ∃ need : Usize, core.num.Usize.div_ceil len 64#usize = ok need ∧
      need.val = wordCount len.val := by
  let c64 : Usize := 64#usize
  have hc64 : c64.val = 64 := rfl
  have hne : c64.val ≠ 0 := by rw [hc64]; decide
  unfold core.num.Usize.div_ceil
  unfold UScalar.div_ceil
  rw [dif_neg hne]
  refine ⟨UScalar.ofNatCore (len.val ⌈/⌉ c64.val) _, rfl, ?_⟩
  rw [UScalar.ofNatCore_val_eq, hc64, Nat.ceilDiv_eq_add_pred_div]
  unfold wordCount
  rfl

theorem vec_index_mut_eq (v : alloc.vec.Vec Std.U64) (i : Usize)
    (hi : i.val < v.val.length) :
    ∃ (x : Std.U64) (back : Std.U64 → alloc.vec.Vec Std.U64),
      alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v i = ok (x, back) ∧
      x = v.val[i.val] ∧
      ∀ y, (back y).val = v.val.set i.val y := by
  rw [alloc.vec.Vec.index_mut_slice_index]
  unfold alloc.vec.Vec.index_mut_usize alloc.vec.Vec.index_usize
  have hget : v[i.val]? = some v.val[i.val] := List.getElem?_eq_getElem hi
  simp only [hget]
  have hrun : (do
      let x ← ok (v.val[i.val])
      ok (x, alloc.vec.Vec.set v i)) = ok (v.val[i.val], alloc.vec.Vec.set v i) := by
    rw [Std.bind_ok]
  refine ⟨v.val[i.val], alloc.vec.Vec.set v i, hrun, rfl, ?_⟩
  intro y
  simp [alloc.vec.Vec.set_val_eq]

theorem vec_index_ok (v : alloc.vec.Vec Std.U64) (w : Usize)
    (hw : w.val < v.val.length) :
    alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64) v w =
      ok v.val[w.val] := by
  rw [alloc.vec.Vec.index_slice_index]
  unfold alloc.vec.Vec.index_usize
  have hget : v[w.val]? = some v.val[w.val] := List.getElem?_eq_getElem hw
  simp only [hget]

theorem with_capacity_val (T : Type _) (n : Usize) :
    (alloc.vec.Vec.with_capacity T n).val = ([] : List T) := by
  simp [alloc.vec.Vec.with_capacity, alloc.vec.Vec.new, alloc.vec.Vec.from_val]

theorem vec_push_ok (v : alloc.vec.Vec Std.U64) (x : Std.U64)
    (h : v.val.length < Usize.max) :
    ∃ v1 : alloc.vec.Vec Std.U64,
      alloc.vec.Vec.push v x = ok v1 ∧ v1.val = v.val ++ [x] := by
  refine ⟨alloc.vec.Vec.from (v.val ++ [x]) (by
    simpa [List.length_append] using Nat.succ_le_of_lt h), ?_, ?_⟩
  · unfold alloc.vec.Vec.push
    have hcond : (decide (v.val.length + 1 ≤ U32.max) ||
        decide (v.val.length + 1 ≤ Usize.max)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      right
      omega
    rw [dif_pos hcond]
    congr 1
    simp [List.concat_eq_append]
  · simp [alloc.vec.Vec.from_val]

theorem localWords_append (l : List Std.U64) (x : Std.U64) :
    localWords (l ++ [x]) = localWords l ++ [x.bv] := by
  simp [localWords]

theorem word_bv_eq_heapWordAt (v : alloc.vec.Vec Std.U64) (q : Usize)
    (hq : q.val < v.val.length) :
    (v.val[q.val]).bv = heapWordAt (localWords v.val) q.val := by
  rw [heapWordAt_of_lt _ _ (by simpa [localWords] using hq)]
  simp [localWords]

theorem range_lt_eq (x y : Usize) :
    core.iter.range.StepUsize.partialOrdInst.lt x y =
      ok (decide (x.val < y.val)) := by
  dsimp [core.iter.range.StepUsize, core.iter.range.UScalarStep]
  simp [core.cmp.impls.PartialOrdUsize.lt]

theorem range_lt_false (x y : Usize) (h : ¬ x.val < y.val) :
    core.iter.range.StepUsize.partialOrdInst.lt x y = ok false := by
  rw [range_lt_eq]
  simp [h]

theorem range_next_none (r : core.ops.range.Range Usize) (idx n : Nat)
    (hs : r.start.val = idx) (he : r.end.val = n) (hnot : ¬ idx < n) :
    core.iter.range.IteratorRange.next core.iter.range.StepUsize r =
      ok (none, r) := by
  unfold core.iter.range.IteratorRange.next
  have hlt : core.iter.range.StepUsize.partialOrdInst.lt r.start r.end = ok false := by
    apply range_lt_false
    omega
  rw [hlt]
  simp only [Std.bind_ok]
  rfl

theorem range_next_some (r : core.ops.range.Range Usize) (idx n : Nat)
    (hs : r.start.val = idx) (he : r.end.val = n) (hlt : idx < n)
    (hmax : n ≤ Usize.max) :
    ∃ hn : idx + 1 < 2 ^ UScalarTy.Usize.numBits,
      core.iter.range.IteratorRange.next core.iter.range.StepUsize r =
        ok (some r.start, { r with start := Usize.ofNatCore (idx + 1) hn }) := by
  have hmaxeq : Usize.max = 2 ^ UScalarTy.Usize.numBits - 1 := by
    rw [← UScalar.max_USize_eq, UScalar.max_def]
  have hn : idx + 1 < 2 ^ UScalarTy.Usize.numBits := by
    have hp : 0 < 2 ^ UScalarTy.Usize.numBits := pow_pos (by decide : 0 < 2) _
    omega
  refine ⟨hn, ?_⟩
  have hcond_ord : r.start.val < r.end.val := by omega
  have hbound : r.start.val + (1#usize).val ≤ UScalar.max UScalarTy.Usize := by
    rw [UScalar.max_USize_eq, Usize_val_one]
    omega
  have h_lt_u : ∀ a b : Usize,
      core.cmp.impls.PartialOrdUsize.lt a b = decide (a.val < b.val) := by
    intro a b; rfl
  have h_clone_u : ∀ x : Usize, core.clone.impls.CloneUsize.clone x = x := by
    intro x; rfl
  simp only [core.iter.range.IteratorRange.next, core.iter.range.StepUsize,
    core.iter.range.UScalarStep, core.iter.range.UScalarStep.forward_checked, bind_ok,
    h_lt_u, h_clone_u, hcond_ord, decide_true, ↓reduceIte, hbound, ↓reduceDIte]
  apply congrArg ok
  congr 1
  congr 1
  apply UScalar.eq_of_val_eq
  rw [UScalar.ofNatCore_val_eq, Usize.ofNatCore_val_eq]
  rw [h_clone_u]
  rw [hs, Usize_val_one]

theorem u64_decide_zero_iff_bv (u : Std.U64) :
    decide (u = 0#u64) = decide (u.bv = 0#64) := by
  by_cases h : u.bv = 0#64
  · have hu : u = 0#u64 := by
      apply UScalar.eq_of_val_eq
      change u.bv.toNat = (0#u64).val
      rw [h]
      rfl
    simp [h, hu]
  · have hu : u ≠ 0#u64 := by
      intro heq
      apply h
      rw [heq]
      rfl
    simp [h, hu]

theorem localWords_replicate_zero (n : Nat) :
    localWords (List.replicate n (0#u64)) = List.replicate n (0#64) := by
  induction n with
  | zero => rfl
  | succ n ih =>
      rw [List.replicate_succ, List.replicate_succ]
      simp [localWords, ih]

def wordBv? (l : List Std.U64) (j : Nat) : Option Word64 :=
  (l[j]?).map (fun w => w.bv)

theorem wordBv?_none_of_ge (l : List Std.U64) {j : Nat} (hj : l.length ≤ j) :
    wordBv? l j = none := by
  unfold wordBv?
  rw [List.getElem?_eq_none hj]
  rfl

theorem wordBv?_eq_some_of_lt (l : List Std.U64) {j : Nat} (hj : j < l.length) :
    wordBv? l j = some (l[j]).bv := by
  unfold wordBv?
  rw [List.getElem?_eq_getElem hj]
  rfl

theorem wordBv?_set_eq (l : List Std.U64) (idx : Nat) (x : Std.U64)
    (h : idx < l.length) :
    wordBv? (l.set idx x) idx = some x.bv := by
  simp [wordBv?, List.getElem?_set, h]

theorem wordBv?_set_ne (l : List Std.U64) (idx j : Nat) (x : Std.U64)
    (hne : j ≠ idx) :
    wordBv? (l.set idx x) j = wordBv? l j := by
  simp [wordBv?, List.getElem?_set, hne]

theorem wordBv?_append_lt (l1 l2 : List Std.U64) {j : Nat} (hj : j < l1.length) :
    wordBv? (l1 ++ l2) j = wordBv? l1 j := by
  unfold wordBv?
  rw [List.getElem?_append_left hj]

theorem wordBv?_append_ge (l1 l2 : List Std.U64) {j : Nat} (hj : l1.length ≤ j) :
    wordBv? (l1 ++ l2) j = wordBv? l2 (j - l1.length) := by
  unfold wordBv?
  rw [List.getElem?_append_right hj]

theorem localWords_eq_ofFn_of_wordBv? (l : List Std.U64) (n : Nat)
    (word : Nat → Word64) (hlen : l.length = n)
    (h : ∀ j, wordBv? l j = if j < n then some (word j) else none) :
    localWords l = List.ofFn (fun w : Fin n => word w.1) := by
  apply List.ext_getElem
  · simp [localWords, hlen]
  · intro i hli hri
    have hi : i < n := by simpa [localWords, hlen] using hli
    have hw := h i
    rw [if_pos hi] at hw
    have hget := wordBv?_eq_some_of_lt l (by rw [hlen]; exact hi)
    rw [hget] at hw
    have hbv : (l[i]'(by rw [hlen]; exact hi)).bv = word i := Option.some.inj hw
    rw [List.getElem_ofFn]
    simp only [localWords, List.getElem_map]
    simpa using hbv


theorem div64_eq (i : Usize) :
    ∃ q : Usize, i / 64#usize = ok q ∧ q.val = i.val / 64 := by
  let c64 : Usize := 64#usize
  have hc64 : c64.val = 64 := rfl
  have hne : (c64.bv != 0) = true := by
    change ((64#usize).bv != 0) = true
    decide
  let q : Usize := UScalar.mk (BitVec.udiv i.bv c64.bv)
  have hq : i / 64#usize = ok q := by
    change i / c64 = ok q
    change UScalar.div i c64 = ok q
    unfold UScalar.div
    rw [if_pos hne]
  refine ⟨q, hq, ?_⟩
  dsimp only [q]
  change (i.bv / c64.bv).toNat = i.val / 64
  rw [BitVec.toNat_udiv]
  rw [show c64.bv.toNat = 64 from hc64]
  rfl

theorem vec_val_mk {T : Type _} (s : Slice T) :
    ({ slice := s } : alloc.vec.Vec T).val = s.val := rfl

theorem shiftedOne_bv_withBit (r : Usize) (i : Usize)
    (hrval : r.val = i.val % 64) (hrlt : r.val < 64) :
    (shiftedOne r).bv = WordBits.withBit i.val := by
  rw [shiftedOne_eq_twoPow r hrlt]
  unfold WordBits.withBit
  change BitVec.twoPow 64 r.val = BitVec.twoPow 64 (i.val % 64)
  rw [hrval]

theorem sliceIterAllAux_unit_zero_generic
    (aux : core.ops.function.FnMut Unit Std.U64 Bool → List Std.U64 → Unit → Result Bool)
    (h_nil : ∀ inst, aux inst [] () = ok true)
    (h_cons : ∀ inst x xs, aux inst (x :: xs) () =
      (do
        let (b, f') ← inst.call_mut () x
        if b then aux inst xs f' else ok false))
    (inst : core.ops.function.FnMut Unit Std.U64 Bool)
    (hcall : ∀ x, inst.call_mut () x = ok (decide (x = 0#u64), ())) :
    ∀ l : List Std.U64,
      ∃ b : Bool,
        aux inst l () = ok b ∧
        b = (localWords l).all (fun w => decide (w = 0#64)) := by
  intro l
  induction l with
  | nil =>
      refine ⟨true, ?_, ?_⟩
      · rw [h_nil]
      · simp [localWords]
  | cons x xs ih =>
      obtain ⟨b', hrec, hb'⟩ := ih
      have hc := hcall x
      by_cases hxb : decide (x = 0#u64) = true
      · have hbv : decide (x.bv = 0#64) = true := by
          rw [← u64_decide_zero_iff_bv]
          exact hxb
        refine ⟨b', ?_, ?_⟩
        · rw [h_cons inst x xs, hc]
          simp only [Std.bind_ok]
          simp [hxb, hrec]
        · rw [hb']
          simp [localWords, hbv]
      · have hxbf : decide (x = 0#u64) = false := by
          cases h : decide (x = 0#u64) <;> simp_all
        have hbv : decide (x.bv = 0#64) = false := by
          rw [← u64_decide_zero_iff_bv]
          exact hxbf
        refine ⟨false, ?_, ?_⟩
        · rw [h_cons inst x xs, hc]
          simp only [Std.bind_ok]
          simp [hxbf]
        · simp [localWords, hbv]


theorem mapM_with_length_CloneU64 (l : List Std.U64) :
    List.mapM_with_length core.clone.CloneU64.clone l = ok ⟨l, rfl⟩ := by
  induction l with
  | nil => rfl
  | cons a t ih =>
    simp only [List.mapM_with_length]
    rw [ih]
    simp [Std.bind_ok, Functor.map, liftFun1]

theorem list_clone_CloneU64 (l : List Std.U64) :
    List.clone core.clone.CloneU64.clone l = ok ⟨l, rfl⟩ := by
  unfold List.clone
  exact mapM_with_length_CloneU64 l

theorem from_elem_ok (n : Usize) :
    ∃ v : alloc.vec.Vec Std.U64,
      alloc.vec.from_elem_global core.clone.CloneU64 0#u64 n = ok v ∧
      v.val = List.replicate n.val 0#u64 := by
  unfold alloc.vec.from_elem_global alloc.vec.from_elem
  let r : { l' : List Std.U64 // l'.length = (List.replicate n.val 0#u64).length } :=
    ⟨List.replicate n.val 0#u64, rfl⟩
  have hclone : List.clone core.clone.CloneU64.clone (List.replicate n.val 0#u64) = ok r :=
    list_clone_CloneU64 (List.replicate n.val 0#u64)
  have hbound : r.val.length ≤ Usize.max := by
    rw [show r.val = List.replicate n.val 0#u64 from rfl]
    simp only [List.length_replicate]
    rw [← UScalar.max_USize_eq]
    have hb := n.hBounds
    have hm := UScalar.max_def UScalarTy.Usize
    omega
  let v : alloc.vec.Vec Std.U64 := alloc.vec.Vec.from r.val hbound
  refine ⟨v, ?_, ?_⟩
  · rw [hclone]
    change Std.bind (ok r) (fun l => ok (alloc.vec.Vec.from l.val _)) = ok v
    rw [Std.bind_ok]
  · simp [v, r, alloc.vec.Vec.from_val]

end ExtractBulkShared
