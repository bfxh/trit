import ExtractBulkTernaryConcrete
import ExtractBulkFromBools

namespace ExtractBulkFromTernary

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractBulkProof
open ExtractBulkFromBools
open ExtractPackedProof
open ExtractBulkShared

example (t : Ternary) : (t == Ternary.Unknown) = decide (t = Ternary.Unknown) := by
  cases t <;> rfl

theorem closure_call_once_zeros (c : alloc.vec.Vec Std.U64) :
    ∃ v : alloc.vec.Vec Std.U64,
      extract_bulk_ternary.TriVec.from_ternary.closure.Insts.CoreOpsFunctionFnOnceTupleVecU64.call_once c () = ok v ∧
      v.val = List.replicate c.val.length 0#u64 := by
  obtain ⟨v, hfe, hvval⟩ := from_elem_ok (alloc.vec.Vec.len c)
  refine ⟨v, ?_, ?_⟩
  · unfold extract_bulk_ternary.TriVec.from_ternary.closure.Insts.CoreOpsFunctionFnOnceTupleVecU64.call_once
    change alloc.vec.from_elem_global core.clone.CloneU64 0#u64 (alloc.vec.Vec.len c) = ok v
    exact hfe
  · simpa using hvval

theorem get_or_insert_with_some {T F : Type _} (inst : core.ops.function.FnOnce F Unit T)
    (x : T) (f : F) :
    extract_bulk_ternary.optionGetOrInsertWith inst (some x) f = ok (x, fun x' => some x') := rfl

theorem get_or_insert_with_none {T F : Type _} (inst : core.ops.function.FnOnce F Unit T)
    (f : F) (v : T) (h : inst.call_once f () = ok v) :
    extract_bulk_ternary.optionGetOrInsertWith inst none f = ok (v, fun x' => some x') := by
  unfold extract_bulk_ternary.optionGetOrInsertWith
  change Std.bind (inst.call_once f ()) (fun x => ok (x, fun x' => some x')) =
    ok (v, fun x' => some x')
  rw [h, Std.bind_ok]

def convTernary : extract_bulk_ternary.Ternary → Ternary
  | .False => .False
  | .Unknown => .Unknown
  | .True => .True

def convTernaryTriVec (x : extract_bulk_ternary.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }


def ternIsTrue : extract_bulk_ternary.Ternary → Bool
  | .True => true
  | _ => false

def ternIsUnknown : extract_bulk_ternary.Ternary → Bool
  | .Unknown => true
  | _ => false

def onesBits (values : List extract_bulk_ternary.Ternary) : List Bool :=
  values.map ternIsTrue

def unknownBits (values : List extract_bulk_ternary.Ternary) : List Bool :=
  values.map ternIsUnknown

theorem length_onesBits (values : List extract_bulk_ternary.Ternary) :
    (onesBits values).length = values.length := by
  simp [onesBits]

theorem length_unknownBits (values : List extract_bulk_ternary.Ternary) :
    (unknownBits values).length = values.length := by
  simp [unknownBits]

theorem ternIsTrue_conv (t : extract_bulk_ternary.Ternary) :
    ternIsTrue t = decide (convTernary t = .True) := by
  cases t <;> rfl

theorem ternIsUnknown_conv (t : extract_bulk_ternary.Ternary) :
    ternIsUnknown t = decide (convTernary t = .Unknown) := by
  cases t <;> rfl

theorem onesBits_getElem (values : List extract_bulk_ternary.Ternary) (i : Nat)
    (hi : i < values.length) :
    (onesBits values)[i]'(by simpa [onesBits] using hi) = ternIsTrue values[i] := by
  simp [onesBits, List.getElem_map]

theorem unknownBits_getElem (values : List extract_bulk_ternary.Ternary) (i : Nat)
    (hi : i < values.length) :
    (unknownBits values)[i]'(by simpa [unknownBits] using hi) = ternIsUnknown values[i] := by
  simp [unknownBits, List.getElem_map]

theorem onesBits_getD (values : List extract_bulk_ternary.Ternary) (i : Nat)
    (hi : i < values.length) :
    (onesBits values).getD i false = ternIsTrue values[i] := by
  rw [List.getD_eq_getElem _ _ (by simpa [onesBits] using hi)]
  exact onesBits_getElem values i hi

theorem unknownBits_getD (values : List extract_bulk_ternary.Ternary) (i : Nat)
    (hi : i < values.length) :
    (unknownBits values).getD i false = ternIsUnknown values[i] := by
  rw [List.getD_eq_getElem _ _ (by simpa [unknownBits] using hi)]
  exact unknownBits_getElem values i hi

theorem boolWord_onesBits_eq (values : List extract_bulk_ternary.Ternary) (w : Nat) :
    boolWord (onesBits values) w = ternaryOnesWord (values.map convTernary) w := by
  apply BitVec.eq_of_getLsbD_eq
  intro j hj
  unfold boolWord ternaryOnesWord
  rw [pack_getLsbD _ j hj, pack_getLsbD _ j hj]
  by_cases h : w * 64 + j < values.length
  · have hmap : w * 64 + j < (values.map convTernary).length := by simpa using h
    have hones : w * 64 + j < (onesBits values).length := by simpa [onesBits] using h
    rw [dif_pos hones, dif_pos hmap]
    simp [onesBits, List.getElem_map, ternIsTrue_conv]
  · have hmap : ¬ w * 64 + j < (values.map convTernary).length := by simpa using h
    have hones : ¬ w * 64 + j < (onesBits values).length := by simpa [onesBits] using h
    rw [dif_neg hones, dif_neg hmap]

theorem boolWord_unknownBits_eq (values : List extract_bulk_ternary.Ternary) (w : Nat) :
    boolWord (unknownBits values) w = ternaryUnknownWord (values.map convTernary) w := by
  apply BitVec.eq_of_getLsbD_eq
  intro j hj
  unfold boolWord ternaryUnknownWord
  rw [pack_getLsbD _ j hj, pack_getLsbD _ j hj]
  by_cases h : w * 64 + j < values.length
  · have hmap : w * 64 + j < (values.map convTernary).length := by simpa using h
    have hunk : w * 64 + j < (unknownBits values).length := by simpa [unknownBits] using h
    rw [dif_pos hunk, dif_pos hmap]
    simp [unknownBits, List.getElem_map, ternIsUnknown_conv]
  · have hmap : ¬ w * 64 + j < (values.map convTernary).length := by simpa using h
    have hunk : ¬ w * 64 + j < (unknownBits values).length := by simpa [unknownBits] using h
    rw [dif_neg hunk, dif_neg hmap]

theorem localWords_ones_final (values : List extract_bulk_ternary.Ternary) :
    localWords (boolPrefixVec (onesBits values) values.length) =
      List.ofFn (fun w : Fin (wordCount (values.map convTernary).length) =>
        ternaryOnesWord (values.map convTernary) w.val) := by
  apply List.ext_getElem
  · simp [localWords, boolPrefixVec, length_onesBits]
  · intro w h1 h2
    simp only [localWords, boolPrefixVec, List.getElem_map, List.getElem_ofFn]
    change boolPrefixWord (onesBits values) values.length w =
      ternaryOnesWord (values.map convTernary) w
    have hw : boolPrefixWord (onesBits values) values.length w =
        boolWord (onesBits values) w := by
      rw [← length_onesBits values]
      exact boolPrefixWord_length (onesBits values) w
    rw [hw, boolWord_onesBits_eq]

theorem localWords_unknown_final (values : List extract_bulk_ternary.Ternary) :
    localWords (boolPrefixVec (unknownBits values) values.length) =
      List.ofFn (fun w : Fin (wordCount (values.map convTernary).length) =>
        ternaryUnknownWord (values.map convTernary) w.val) := by
  apply List.ext_getElem
  · simp [localWords, boolPrefixVec, length_unknownBits]
  · intro w h1 h2
    simp only [localWords, boolPrefixVec, List.getElem_map, List.getElem_ofFn]
    change boolPrefixWord (unknownBits values) values.length w =
      ternaryUnknownWord (values.map convTernary) w
    have hw : boolPrefixWord (unknownBits values) values.length w =
        boolWord (unknownBits values) w := by
      rw [← length_unknownBits values]
      exact boolPrefixWord_length (unknownBits values) w
    rw [hw, boolWord_unknownBits_eq]

def hasUnknownPrefix (values : List extract_bulk_ternary.Ternary) (idx : Nat) : Bool :=
  ((unknownBits values).take idx).any (fun b => b)

theorem hasUnknownPrefix_zero (values : List extract_bulk_ternary.Ternary) :
    hasUnknownPrefix values 0 = false := by
  simp [hasUnknownPrefix]

theorem hasUnknownPrefix_succ (values : List extract_bulk_ternary.Ternary) (i : Nat)
    (hi : i < values.length) :
    hasUnknownPrefix values (i + 1) = (hasUnknownPrefix values i || ternIsUnknown values[i]) := by
  unfold hasUnknownPrefix
  have htake : List.take (i + 1) (unknownBits values) =
      List.take i (unknownBits values) ++ [ternIsUnknown values[i]] := by
    rw [List.take_succ_eq_append_getElem (h := by simpa [unknownBits] using hi)]
    congr 1
    simp [unknownBits, List.getElem_map]
  rw [htake, List.any_append]
  simp

theorem hasUnknownPrefix_length (values : List extract_bulk_ternary.Ternary) :
    hasUnknownPrefix values values.length =
      (values.map convTernary).any (fun t => t == Ternary.Unknown) := by
  unfold hasUnknownPrefix
  have htake : List.take values.length (unknownBits values) = unknownBits values := by
    rw [← length_unknownBits values]
    exact List.take_length
  rw [htake]
  unfold unknownBits
  rw [List.any_map, List.any_map]
  congr 1
  funext t
  cases t <;> rfl


theorem update_vec_cont {α : Type _} (bits : List Bool) (iNat : Nat)
    (hi : iNat < bits.length) (hbit : bits.getD iNat false = true)
    (iUs : Usize) (hius : iUs.val = iNat)
    (v : alloc.vec.Vec Std.U64) (hv : v.val = boolPrefixVec bits iNat)
    (k : alloc.vec.Vec Std.U64 → Result α) :
    ∃ v1 : alloc.vec.Vec Std.U64, v1.val = boolPrefixVec bits (iNat + 1) ∧
      (do
        let i1 ← iUs % 64#usize
        let i2 ← 1#u64 <<< i1
        let i3 ← iUs / 64#usize
        let (i4, index_mut_back) ←
          alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v i3
        let i5 ← lift (i4 ||| i2)
        k (index_mut_back i5)) = k v1 := by
  obtain ⟨r, hrem, hr0⟩ := ExtractBulkShared.rem64_eq iUs
  have hrval : r.val = iNat % 64 := by rw [hr0, hius]
  have hrlt : r.val < 64 := by
    rw [hrval]
    exact Nat.mod_lt _ (by decide)
  have hshift := ExtractBulkShared.shift_one_eq r hrlt
  have hmaskU : ExtractBulkShared.shiftedOne r =
      UScalar.mk (ty := .U64) (BitVec.twoPow 64 (iNat % 64)) := by
    rw [shiftedOne_eq_twoPow r hrlt]
    change UScalar.mk (ty := .U64) (BitVec.twoPow 64 r.val) =
      UScalar.mk (ty := .U64) (BitVec.twoPow 64 (iNat % 64))
    rw [hrval]
  obtain ⟨q, hdiv, hq0⟩ := div64_eq iUs
  have hqval : q.val = iNat / 64 := by rw [hq0, hius]
  have hvlen : v.val.length = wordCount bits.length := by
    rw [hv]
    simp [boolPrefixVec]
  have hqbound : q.val < v.val.length := by
    rw [hvlen, hqval]
    exact div64_lt_wordCount hi
  obtain ⟨x, back, hindexmut, hxval, hback⟩ := vec_index_mut_eq v q hqbound
  have hxeq : x = UScalar.mk (ty := .U64) (boolPrefixWord bits iNat (iNat / 64)) := by
    rw [hxval]
    simp only [hv, hqval, boolPrefixVec, List.getElem_ofFn]
  have hset := boolPrefixVec_set_step bits iNat hi hbit
    (ExtractBulkShared.shiftedOne r) hmaskU x hxeq
  let v1 : alloc.vec.Vec Std.U64 := back (x ||| ExtractBulkShared.shiftedOne r)
  have hv1 : v1.val = boolPrefixVec bits (iNat + 1) := by
    dsimp only [v1]
    rw [hback (x ||| ExtractBulkShared.shiftedOne r), hv, hqval, hset]
  refine ⟨v1, hv1, ?_⟩
  rw [hrem]
  simp only [Std.bind_ok]
  rw [hshift]
  simp only [Std.bind_ok]
  rw [hdiv]
  simp only [Std.bind_ok]
  rw [hindexmut]
  simp only [Std.bind_ok]
  change Std.bind (lift (x ||| ExtractBulkShared.shiftedOne r))
      (fun i5 => k (back i5)) = k (back (x ||| ExtractBulkShared.shiftedOne r))
  change Std.bind (ok (x ||| ExtractBulkShared.shiftedOne r))
      (fun i5 => k (back i5)) = k (back (x ||| ExtractBulkShared.shiftedOne r))
  rw [Std.bind_ok]


abbrev ternIterState (s : Slice extract_bulk_ternary.Ternary) (i : Nat)
    (hcount : i < 2 ^ UScalarTy.Usize.numBits) :
    core.iter.adapters.enumerate.Enumerate (core.slice.iter.Iter extract_bulk_ternary.Ternary) :=
  { iter := { slice := s, i := i }, count := Usize.ofNatCore i hcount }

theorem IteratorSliceIter_next_some_tern (s : Slice extract_bulk_ternary.Ternary) (i : Nat)
    (hi : i < s.val.length) :
    core.slice.iter.IteratorSliceIter.next (T := extract_bulk_ternary.Ternary)
      { slice := s, i := i } =
      ok (some s.val[i], { slice := s, i := i + 1 }) := by
  simp [core.slice.iter.IteratorSliceIter.next, hi]
  exact Slice.getElem_Nat_eq s i hi

theorem IteratorSliceIter_next_none_tern (s : Slice extract_bulk_ternary.Ternary) (i : Nat)
    (hi : ¬ i < s.val.length) :
    core.slice.iter.IteratorSliceIter.next (T := extract_bulk_ternary.Ternary)
      { slice := s, i := i } =
      ok (none, { slice := s, i := i }) := by
  simp [core.slice.iter.IteratorSliceIter.next, hi]

theorem enumerate_next_some_tern (s : Slice extract_bulk_ternary.Ternary) (i : Nat)
    (hi : i < s.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits) :
    ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits,
      core.iter.adapters.enumerate.IteratorEnumerate.next
        (core.iter.traits.iterator.IteratorSliceIter extract_bulk_ternary.Ternary)
        (ternIterState s i hcount) =
      ok (some (Usize.ofNatCore i hcount, s.val[i]),
          ternIterState s (i + 1) hcount') := by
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
  rw [IteratorSliceIter_next_some_tern s i hi]
  simp only [Std.bind_ok]
  rw [hadd]
  simp only [Std.bind_ok]
  apply congrArg ok
  congr 1

theorem enumerate_next_none_tern (s : Slice extract_bulk_ternary.Ternary) (i : Nat)
    (hi : ¬ i < s.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits) :
    core.iter.adapters.enumerate.IteratorEnumerate.next
      (core.iter.traits.iterator.IteratorSliceIter extract_bulk_ternary.Ternary)
      (ternIterState s i hcount) =
    ok (none, ternIterState s i hcount) := by
  unfold core.iter.adapters.enumerate.IteratorEnumerate.next
  dsimp only
  rw [IteratorSliceIter_next_none_tern s i hi]
  simp [Std.bind_ok]

theorem enumerate_zero_tern (s : Slice extract_bulk_ternary.Ternary)
    (h0 : 0 < 2 ^ UScalarTy.Usize.numBits) :
    core.iter.traits.iterator.Iterator.enumerate.trait_default
      (core.iter.traits.iterator.IteratorSliceIter extract_bulk_ternary.Ternary)
      { slice := s, i := 0 } = ok (ternIterState s 0 h0) := by
  unfold core.iter.traits.iterator.Iterator.enumerate.trait_default
  unfold core.iter.traits.iterator.Iterator.enumerate.default
  apply congrArg ok
  congr 1

def TernaryLoopInv (values : List extract_bulk_ternary.Ternary) (i : Nat)
    (ones : alloc.vec.Vec Std.U64) (unknowns : Option (alloc.vec.Vec Std.U64)) : Prop :=
  ones.val = boolPrefixVec (onesBits values) i ∧
  match unknowns with
  | none => hasUnknownPrefix values i = false
  | some planes => hasUnknownPrefix values i = true ∧
      planes.val = boolPrefixVec (unknownBits values) i

theorem bool_getD_false_of_take_any_false {bits : List Bool} {idx k : Nat}
    (hany : ((bits.take idx).any (fun b => b)) = false) (hk : k < idx) :
    bits.getD k false = false := by
  by_cases hlen : k < bits.length
  · rw [List.getD_eq_getElem bits false hlen]
    have hk_take : k < (bits.take idx).length := by
      simp only [List.length_take]
      omega
    have hmem : (bits.take idx)[k] ∈ bits.take idx := List.getElem_mem hk_take
    have hne := (List.any_eq_false.mp hany) ((bits.take idx)[k]) hmem
    have htake_eq : (bits.take idx)[k] = bits[k] := List.getElem_take
    rw [htake_eq] at hne
    cases hv : bits[k] <;> simp [hv] at hne ⊢
  · rw [List.getD_eq_getElem?_getD, List.getElem?_eq_none (Nat.le_of_not_lt hlen)]
    rfl

theorem boolPrefixWord_eq_zero_of_any_false {bits : List Bool} {idx : Nat}
    (hany : ((bits.take idx).any (fun b => b)) = false) (w : Nat) :
    boolPrefixWord bits idx w = boolPrefixWord bits 0 w := by
  apply BitVec.eq_of_getLsbD_eq
  intro j hj
  rw [boolPrefixWord_getLsbD bits idx w j hj, boolPrefixWord_getLsbD bits 0 w j hj]
  by_cases h : w * 64 + j < idx
  · have hk : bits.getD (w * 64 + j) false = false :=
      bool_getD_false_of_take_any_false hany h
    have hk' : bits[w * 64 + j]?.getD false = false := by simpa [List.getD] using hk
    simp [h, hk']
  · have h0 : ¬ w * 64 + j < 0 := by omega
    simp [h, h0]

theorem boolPrefixVec_eq_zero_of_any_false {bits : List Bool} {idx : Nat}
    (hany : ((bits.take idx).any (fun b => b)) = false) :
    boolPrefixVec bits idx = boolPrefixVec bits 0 := by
  apply boolPrefixVec_ext
  intro w
  exact boolPrefixWord_eq_zero_of_any_false hany w

theorem from_ternary_body_step_none (values : Slice extract_bulk_ternary.Ternary) (i : Nat)
    (hi : ¬ i < values.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits)
    (ones : alloc.vec.Vec Std.U64) (unknowns : Option (alloc.vec.Vec Std.U64)) :
    extract_bulk_ternary.TriVec.from_ternary_loop.body
        (ternIterState values i hcount) ones unknowns =
      ok (ControlFlow.done (ones, unknowns)) := by
  have henum := enumerate_next_none_tern values i hi hcount
  unfold extract_bulk_ternary.TriVec.from_ternary_loop.body
  rw [henum]
  simp only [Std.bind_ok]
  change ok (ControlFlow.done (ones, unknowns)) = ok (ControlFlow.done (ones, unknowns))
  rfl

theorem from_ternary_body_step_false (values : Slice extract_bulk_ternary.Ternary) (i : Nat)
    (hi : i < values.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits)
    (hval : values.val[i] = .False) (ones : alloc.vec.Vec Std.U64)
    (unknowns : Option (alloc.vec.Vec Std.U64)) :
    ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits,
      extract_bulk_ternary.TriVec.from_ternary_loop.body
          (ternIterState values i hcount) ones unknowns =
        ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones, unknowns)) := by
  obtain ⟨hcount', henum⟩ := enumerate_next_some_tern values i hi hcount
  refine ⟨hcount', ?_⟩
  unfold extract_bulk_ternary.TriVec.from_ternary_loop.body
  rw [henum]
  simp only [Std.bind_ok]
  simp only [hval]
  rfl


theorem from_ternary_body_step_true (values : Slice extract_bulk_ternary.Ternary) (i : Nat)
    (hi : i < values.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits)
    (hval : values.val[i] = .True) (ones : alloc.vec.Vec Std.U64)
    (unknowns : Option (alloc.vec.Vec Std.U64))
    (hones : ones.val = boolPrefixVec (onesBits values.val) i) :
    ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits, ∃ ones1 : alloc.vec.Vec Std.U64,
      extract_bulk_ternary.TriVec.from_ternary_loop.body
          (ternIterState values i hcount) ones unknowns =
        ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones1, unknowns)) ∧
      ones1.val = boolPrefixVec (onesBits values.val) (i + 1) := by
  obtain ⟨hcount', henum⟩ := enumerate_next_some_tern values i hi hcount
  let iUs : Usize := Usize.ofNatCore i hcount
  have hius : iUs.val = i := rfl
  have hbitGet : ternIsTrue values.val[i] = true := by rw [hval]; rfl
  have hbit : (onesBits values.val).getD i false = true := by
    rw [onesBits_getD values.val i hi, hbitGet]
  have hbitslen : i < (onesBits values.val).length := by
    rw [length_onesBits]
    exact hi
  let k : alloc.vec.Vec Std.U64 → Result (ControlFlow
      (core.iter.adapters.enumerate.Enumerate
          (core.slice.iter.Iter extract_bulk_ternary.Ternary) ×
        alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64))
      (alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64))) :=
    fun ones1 => ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones1, unknowns))
  obtain ⟨ones1, hones1val, hrun⟩ :=
    update_vec_cont (onesBits values.val) i hbitslen hbit iUs hius ones hones k
  refine ⟨hcount', ones1, ?_, hones1val⟩
  unfold extract_bulk_ternary.TriVec.from_ternary_loop.body
  rw [henum]
  simp only [Std.bind_ok]
  simp only [hval]
  change (do
    let i1 ← iUs % 64#usize
    let i2 ← 1#u64 <<< i1
    let i3 ← iUs / 64#usize
    let (i4, index_mut_back) ←
      alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) ones i3
    let i5 ← lift (i4 ||| i2)
    ok (ControlFlow.cont
      (ternIterState values (i + 1) hcount', index_mut_back i5, unknowns))) =
    ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones1, unknowns))
  exact hrun


theorem from_ternary_get_or_insert_none (ones : alloc.vec.Vec Std.U64) :
    ∃ v0 : alloc.vec.Vec Std.U64,
      extract_bulk_ternary.core.option.Option.get_or_insert_with
          extract_bulk_ternary.TriVec.from_ternary.closure.Insts.CoreOpsFunctionFnOnceTupleVecU64
          none ones = ok (v0, fun x' => some x') ∧
      v0.val = List.replicate ones.val.length 0#u64 := by
  obtain ⟨v0, hcall, hv0⟩ := closure_call_once_zeros ones
  refine ⟨v0, ?_, hv0⟩
  unfold extract_bulk_ternary.core.option.Option.get_or_insert_with
  exact get_or_insert_with_none _ ones v0 hcall

theorem from_ternary_get_or_insert_some (planes : alloc.vec.Vec Std.U64)
    (ones : alloc.vec.Vec Std.U64) :
    extract_bulk_ternary.core.option.Option.get_or_insert_with
        extract_bulk_ternary.TriVec.from_ternary.closure.Insts.CoreOpsFunctionFnOnceTupleVecU64
        (some planes) ones = ok (planes, fun x' => some x') := by
  unfold extract_bulk_ternary.core.option.Option.get_or_insert_with
  exact get_or_insert_with_some _ planes ones


theorem from_ternary_body_step_unknown (values : Slice extract_bulk_ternary.Ternary) (i : Nat)
    (hi : i < values.val.length) (hcount : i < 2 ^ UScalarTy.Usize.numBits)
    (hval : values.val[i] = .Unknown) (ones : alloc.vec.Vec Std.U64)
    (unknowns : Option (alloc.vec.Vec Std.U64))
    (hinv : TernaryLoopInv values.val i ones unknowns) :
    ∃ hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits,
      ∃ planes1 : alloc.vec.Vec Std.U64,
        extract_bulk_ternary.TriVec.from_ternary_loop.body
            (ternIterState values i hcount) ones unknowns =
          ok (ControlFlow.cont
            (ternIterState values (i + 1) hcount', ones, some planes1)) ∧
        hasUnknownPrefix values.val (i + 1) = true ∧
        planes1.val = boolPrefixVec (unknownBits values.val) (i + 1) := by
  obtain ⟨hcount', henum⟩ := enumerate_next_some_tern values i hi hcount
  let iUs : Usize := Usize.ofNatCore i hcount
  have hius : iUs.val = i := rfl
  have hbitGet : ternIsUnknown values.val[i] = true := by rw [hval]; rfl
  have hbit : (unknownBits values.val).getD i false = true := by
    rw [unknownBits_getD values.val i hi, hbitGet]
  have hbitslen : i < (unknownBits values.val).length := by
    rw [length_unknownBits]
    exact hi
  have hprefixNew : hasUnknownPrefix values.val (i + 1) = true := by
    rw [hasUnknownPrefix_succ values.val i hi, hbitGet]
    simp
  have hones : ones.val = boolPrefixVec (onesBits values.val) i := hinv.1
  let k : alloc.vec.Vec Std.U64 → Result (ControlFlow
      (core.iter.adapters.enumerate.Enumerate
          (core.slice.iter.Iter extract_bulk_ternary.Ternary) ×
        alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64))
      (alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64))) :=
    fun planes1 => ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones, some planes1))
  cases unknowns with
  | none =>
    have hnone : hasUnknownPrefix values.val i = false := hinv.2
    obtain ⟨v0, hgetor, hv0rep⟩ := from_ternary_get_or_insert_none ones
    have honeslen : ones.val.length = wordCount values.val.length := by
      rw [hones]
      simp only [boolPrefixVec, List.length_ofFn, length_onesBits]
    have hv0 : v0.val = boolPrefixVec (unknownBits values.val) 0 := by
      rw [hv0rep, honeslen]
      have hz := boolPrefixVec_zero (unknownBits values.val)
      simpa [length_unknownBits] using hz.symm
    have hany : ((unknownBits values.val).take i).any (fun b => b) = false := by
      simpa [hasUnknownPrefix] using hnone
    have hv0i : v0.val = boolPrefixVec (unknownBits values.val) i := by
      rw [hv0, ← boolPrefixVec_eq_zero_of_any_false hany]
    obtain ⟨planes1, hplanes1val, hrun⟩ :=
      update_vec_cont (unknownBits values.val) i hbitslen hbit iUs hius v0 hv0i k
    refine ⟨hcount', planes1, ?_, hprefixNew, hplanes1val⟩
    unfold extract_bulk_ternary.TriVec.from_ternary_loop.body
    rw [henum]
    simp only [Std.bind_ok]
    simp only [hval]
    change (do
      let (planes, get_or_insert_with_back) ←
        extract_bulk_ternary.core.option.Option.get_or_insert_with
          extract_bulk_ternary.TriVec.from_ternary.closure.Insts.CoreOpsFunctionFnOnceTupleVecU64
          none ones
      let i1 ← iUs % 64#usize
      let i2 ← 1#u64 <<< i1
      let i3 ← iUs / 64#usize
      let (i4, index_mut_back) ←
        alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes i3
      let i5 ← lift (i4 ||| i2)
      let planes1 := index_mut_back i5
      let unknowns1 := get_or_insert_with_back planes1
      ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones, unknowns1))) =
      ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones, some planes1))
    rw [show extract_bulk_ternary.core.option.Option.get_or_insert_with
          extract_bulk_ternary.TriVec.from_ternary.closure.Insts.CoreOpsFunctionFnOnceTupleVecU64
          none ones = ok (v0, fun x' => some x') from hgetor]
    simp only [Std.bind_ok]
    change (do
      let i1 ← iUs % 64#usize
      let i2 ← 1#u64 <<< i1
      let i3 ← iUs / 64#usize
      let (i4, index_mut_back) ←
        alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v0 i3
      let i5 ← lift (i4 ||| i2)
      ok (ControlFlow.cont
        (ternIterState values (i + 1) hcount', ones, some (index_mut_back i5)))) =
      ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones, some planes1))
    exact hrun
  | some planes =>
    have hinvU := hinv.2
    obtain ⟨hprefix, hplanesval⟩ := hinvU
    have hgetor := from_ternary_get_or_insert_some planes ones
    obtain ⟨planes1, hplanes1val, hrun⟩ :=
      update_vec_cont (unknownBits values.val) i hbitslen hbit iUs hius planes hplanesval k
    refine ⟨hcount', planes1, ?_, hprefixNew, hplanes1val⟩
    unfold extract_bulk_ternary.TriVec.from_ternary_loop.body
    rw [henum]
    simp only [Std.bind_ok]
    simp only [hval]
    change (do
      let (planes, get_or_insert_with_back) ←
        extract_bulk_ternary.core.option.Option.get_or_insert_with
          extract_bulk_ternary.TriVec.from_ternary.closure.Insts.CoreOpsFunctionFnOnceTupleVecU64
          (some planes) ones
      let i1 ← iUs % 64#usize
      let i2 ← 1#u64 <<< i1
      let i3 ← iUs / 64#usize
      let (i4, index_mut_back) ←
        alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes i3
      let i5 ← lift (i4 ||| i2)
      let planes1 := index_mut_back i5
      let unknowns1 := get_or_insert_with_back planes1
      ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones, unknowns1))) =
      ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones, some planes1))
    rw [hgetor]
    simp only [Std.bind_ok]
    change (do
      let i1 ← iUs % 64#usize
      let i2 ← 1#u64 <<< i1
      let i3 ← iUs / 64#usize
      let (i4, index_mut_back) ←
        alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes i3
      let i5 ← lift (i4 ||| i2)
      ok (ControlFlow.cont
        (ternIterState values (i + 1) hcount', ones, some (index_mut_back i5)))) =
      ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones, some planes1))
    exact hrun


theorem from_ternary_loop_unfold_cont (values : Slice extract_bulk_ternary.Ternary)
    (i : Nat) (hcount : i < 2 ^ UScalarTy.Usize.numBits)
    (ones : alloc.vec.Vec Std.U64) (unknowns : Option (alloc.vec.Vec Std.U64))
    (hcount' : i + 1 < 2 ^ UScalarTy.Usize.numBits)
    (ones' : alloc.vec.Vec Std.U64) (unknowns' : Option (alloc.vec.Vec Std.U64))
    (hbody : extract_bulk_ternary.TriVec.from_ternary_loop.body
        (ternIterState values i hcount) ones unknowns =
      ok (ControlFlow.cont (ternIterState values (i + 1) hcount', ones', unknowns'))) :
    extract_bulk_ternary.TriVec.from_ternary_loop
        (ternIterState values i hcount) ones unknowns =
      extract_bulk_ternary.TriVec.from_ternary_loop
        (ternIterState values (i + 1) hcount') ones' unknowns' := by
  have hloopdef :
      extract_bulk_ternary.TriVec.from_ternary_loop
          (ternIterState values i hcount) ones unknowns =
        loop (fun (iter1, ones1, unknowns1) =>
          extract_bulk_ternary.TriVec.from_ternary_loop.body iter1 ones1 unknowns1)
          (ternIterState values i hcount, ones, unknowns) := rfl
  rw [hloopdef, loop.eq_1]
  rw [show (match (ternIterState values i hcount, ones, unknowns) with
      | (iter1, ones1, unknowns1) =>
        extract_bulk_ternary.TriVec.from_ternary_loop.body iter1 ones1 unknowns1) =
      extract_bulk_ternary.TriVec.from_ternary_loop.body
        (ternIterState values i hcount) ones unknowns from rfl]
  rw [hbody]
  simp only [Std.bind_ok]
  rfl

theorem from_ternary_loop_correct_aux (values : Slice extract_bulk_ternary.Ternary) :
    ∀ rem i (hcount : i < 2 ^ UScalarTy.Usize.numBits)
      (ones : alloc.vec.Vec Std.U64) (unknowns : Option (alloc.vec.Vec Std.U64)),
      i ≤ values.val.length → values.val.length - i = rem →
      TernaryLoopInv values.val i ones unknowns →
      ∃ r : alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64),
        extract_bulk_ternary.TriVec.from_ternary_loop
            (ternIterState values i hcount) ones unknowns = ok r ∧
        TernaryLoopInv values.val values.val.length r.1 r.2 := by
  intro rem
  induction rem with
  | zero =>
    intro i hcount ones unknowns hi hrem hinv
    have hnot : ¬ i < values.val.length := by omega
    have hbody := from_ternary_body_step_none values i hnot hcount ones unknowns
    refine ⟨(ones, unknowns), ?_, ?_⟩
    · have hloopdef :
          extract_bulk_ternary.TriVec.from_ternary_loop
              (ternIterState values i hcount) ones unknowns =
            loop (fun (iter1, ones1, unknowns1) =>
              extract_bulk_ternary.TriVec.from_ternary_loop.body iter1 ones1 unknowns1)
              (ternIterState values i hcount, ones, unknowns) := rfl
      rw [hloopdef, loop.eq_1]
      rw [show (match (ternIterState values i hcount, ones, unknowns) with
          | (iter1, ones1, unknowns1) =>
            extract_bulk_ternary.TriVec.from_ternary_loop.body iter1 ones1 unknowns1) =
          extract_bulk_ternary.TriVec.from_ternary_loop.body
            (ternIterState values i hcount) ones unknowns from rfl]
      rw [hbody]
      simp only [Std.bind_ok]
    · have hieq : i = values.val.length := by omega
      subst i
      exact hinv
  | succ rem ih =>
    intro i hcount ones unknowns hi hrem hinv
    have hlt : i < values.val.length := by omega
    cases hval : values.val[i] with
    | False =>
      obtain ⟨hcount', hbody⟩ :=
        from_ternary_body_step_false values i hlt hcount hval ones unknowns
      have honesFalse : (onesBits values.val).getD i false = false := by
        rw [onesBits_getD values.val i hlt]
        simp [hval, ternIsTrue]
      have hunkFalse : (unknownBits values.val).getD i false = false := by
        rw [unknownBits_getD values.val i hlt]
        simp [hval, ternIsUnknown]
      have hinv' : TernaryLoopInv values.val (i + 1) ones unknowns := by
        constructor
        · rw [hinv.1]
          exact (boolPrefixVec_false_step (onesBits values.val) i honesFalse).symm
        · rw [hasUnknownPrefix_succ values.val i hlt]
          have hu : ternIsUnknown values.val[i] = false := by rw [hval]; rfl
          rw [hu, Bool.or_false]
          cases unknowns with
          | none => exact hinv.2
          | some planes =>
              obtain ⟨hpre, hpl⟩ := hinv.2
              refine ⟨hpre, ?_⟩
              rw [hpl]
              exact (boolPrefixVec_false_step (unknownBits values.val) i hunkFalse).symm
      have hrem' : values.val.length - (i + 1) = rem := by omega
      obtain ⟨r, hloop, hrinv⟩ :=
        ih (i + 1) hcount' ones unknowns (by omega) hrem' hinv'
      refine ⟨r, ?_, hrinv⟩
      rw [from_ternary_loop_unfold_cont values i hcount ones unknowns hcount' ones unknowns hbody]
      exact hloop
    | True =>
      obtain ⟨hcount', ones1, hbody, hones1⟩ :=
        from_ternary_body_step_true values i hlt hcount hval ones unknowns hinv.1
      have hunkFalse : (unknownBits values.val).getD i false = false := by
        rw [unknownBits_getD values.val i hlt]
        simp [hval, ternIsUnknown]
      have hinv' : TernaryLoopInv values.val (i + 1) ones1 unknowns := by
        constructor
        · exact hones1
        · rw [hasUnknownPrefix_succ values.val i hlt]
          have hu : ternIsUnknown values.val[i] = false := by rw [hval]; rfl
          rw [hu, Bool.or_false]
          cases unknowns with
          | none => exact hinv.2
          | some planes =>
              obtain ⟨hpre, hpl⟩ := hinv.2
              refine ⟨hpre, ?_⟩
              rw [hpl]
              exact (boolPrefixVec_false_step (unknownBits values.val) i hunkFalse).symm
      have hrem' : values.val.length - (i + 1) = rem := by omega
      obtain ⟨r, hloop, hrinv⟩ :=
        ih (i + 1) hcount' ones1 unknowns (by omega) hrem' hinv'
      refine ⟨r, ?_, hrinv⟩
      rw [from_ternary_loop_unfold_cont values i hcount ones unknowns hcount' ones1 unknowns hbody]
      exact hloop
    | Unknown =>
      obtain ⟨hcount', planes1, hbody, hprefixNew, hplanes1⟩ :=
        from_ternary_body_step_unknown values i hlt hcount hval ones unknowns hinv
      have honesFalse : (onesBits values.val).getD i false = false := by
        rw [onesBits_getD values.val i hlt]
        simp [hval, ternIsTrue]
      have hinv' : TernaryLoopInv values.val (i + 1) ones (some planes1) := by
        constructor
        · rw [hinv.1]
          exact (boolPrefixVec_false_step (onesBits values.val) i honesFalse).symm
        · exact ⟨hprefixNew, hplanes1⟩
      have hrem' : values.val.length - (i + 1) = rem := by omega
      obtain ⟨r, hloop, hrinv⟩ :=
        ih (i + 1) hcount' ones (some planes1) (by omega) hrem' hinv'
      refine ⟨r, ?_, hrinv⟩
      rw [from_ternary_loop_unfold_cont values i hcount ones unknowns hcount' ones (some planes1) hbody]
      exact hloop


theorem from_ternary_refines (values : Slice extract_bulk_ternary.Ternary) :
    ∃ v : extract_bulk_ternary.TriVec,
      extract_bulk_ternary.TriVec.from_ternary values = ok v ∧
      convTernaryTriVec v = heapFromTernary (values.val.map convTernary) := by
  let lenUs : Usize := Slice.len values
  obtain ⟨need, hneed0, hneedval0⟩ := ExtractBulkShared.div_ceil64_eq lenUs
  have hneed : core.num.Usize.div_ceil (Slice.len values) 64#usize = ok need := by
    simpa [lenUs] using hneed0
  have hneedval : need.val = wordCount values.val.length := by
    simpa [lenUs] using hneedval0
  obtain ⟨ones0, hfromelem, hones0val⟩ := from_elem_ok need
  have h0 : 0 < 2 ^ UScalarTy.Usize.numBits := Usize_numBits_large 0 (by omega)
  have hones0prefix : ones0.val = boolPrefixVec (onesBits values.val) 0 := by
    rw [hones0val, hneedval]
    have hz := boolPrefixVec_zero (onesBits values.val)
    simpa [length_onesBits] using hz.symm
  have hinitInv : TernaryLoopInv values.val 0 ones0 none := by
    constructor
    · exact hones0prefix
    · exact hasUnknownPrefix_zero values.val
  obtain ⟨⟨ones1, unknowns⟩, hloop, hrinv⟩ :=
    from_ternary_loop_correct_aux values values.val.length 0 h0 ones0 none
      (Nat.zero_le _) rfl hinitInv
  let v : extract_bulk_ternary.TriVec :=
    { len := Slice.len values, ones := ones1, unknowns := unknowns }
  refine ⟨v, ?_, ?_⟩
  · unfold extract_bulk_ternary.TriVec.from_ternary
    change (do
      let i1 ← core.num.Usize.div_ceil (Slice.len values) 64#usize
      let ones ← alloc.vec.from_elem_global core.clone.CloneU64 0#u64 i1
      let i2 ← core.slice.Slice.iter values
      let iter ←
        core.iter.traits.iterator.Iterator.enumerate.trait_default
          (core.iter.traits.iterator.IteratorSliceIter extract_bulk_ternary.Ternary) i2
      let (ones1, unknowns) ←
        extract_bulk_ternary.TriVec.from_ternary_loop iter ones none
      ok { len := Slice.len values, ones := ones1, unknowns }) = ok v
    rw [hneed]
    simp only [Std.bind_ok]
    rw [hfromelem]
    simp only [Std.bind_ok]
    rw [show core.slice.Slice.iter values = ok { slice := values, i := 0 } from rfl]
    simp only [Std.bind_ok]
    rw [enumerate_zero_tern values h0]
    simp only [Std.bind_ok]
    rw [hloop]
    simp only [Std.bind_ok]
    rfl
  · have hanyLen : hasUnknownPrefix values.val values.val.length =
        (values.val.map convTernary).any (fun t => t == Ternary.Unknown) :=
      hasUnknownPrefix_length values.val
    have honesConv : localWords ones1.val =
        List.ofFn (fun w : Fin (wordCount (values.val.map convTernary).length) =>
          ternaryOnesWord (values.val.map convTernary) w.val) := by
      rw [hrinv.1]
      exact localWords_ones_final values.val
    cases unknowns with
    | none =>
      have hfalse : hasUnknownPrefix values.val values.val.length = false := hrinv.2
      have hanyFalse : (values.val.map convTernary).any (fun t => t == Ternary.Unknown) = false := by
        rw [← hanyLen]
        exact hfalse
      dsimp only [v, convTernaryTriVec]
      rw [honesConv]
      unfold heapFromTernary
      simp only [hanyFalse, Bool.false_eq_true, ↓reduceIte, List.length_map, Slice.len_val]
    | some planes =>
      obtain ⟨hpreT, hpl⟩ := hrinv.2
      have hanyTrue : (values.val.map convTernary).any (fun t => t == Ternary.Unknown) = true := by
        rw [← hanyLen]
        exact hpreT
      have hplanesConv : localWords planes.val =
          List.ofFn (fun w : Fin (wordCount (values.val.map convTernary).length) =>
            ternaryUnknownWord (values.val.map convTernary) w.val) := by
        rw [hpl]
        exact localWords_unknown_final values.val
      dsimp only [v, convTernaryTriVec]
      rw [honesConv, hplanesConv]
      unfold heapFromTernary
      simp only [hanyTrue, ↓reduceIte, List.length_map, Slice.len_val]

end ExtractBulkFromTernary
