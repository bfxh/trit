import ExtractBulkSetConcrete
import ExtractInvariants
import ExtractBulkShared

namespace ExtractBulkFromSet

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractBulkShared

def convSetTernary : extract_bulk_set.Ternary → Ternary
  | .False => .False
  | .Unknown => .Unknown
  | .True => .True

def convSetError : extract_bulk_set.TriVecError → TriVecError
  | .PlaneTooSmall len need actual => .planeTooSmall len.val need.val actual.val
  | .IndexOutOfRange index len => .indexOutOfRange index.val len.val
  | .WordOutOfRange word words => .wordOutOfRange word.val words.val

def convSetTriVec (x : extract_bulk_set.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

theorem try_set_closure_call_mut (c : extract_bulk_set.TriVec.try_set.closure) (x : Std.U64) :
    extract_bulk_set.TriVec.try_set.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut c x =
      ok (decide (x = 0#u64), ()) := by
  unfold extract_bulk_set.TriVec.try_set.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut
  rfl

theorem try_set_closure1_call_mut (c : extract_bulk_set.TriVec.try_set.closure_1) (x : Std.U64) :
    extract_bulk_set.TriVec.try_set.closure_1.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut c x =
      ok (decide (x = 0#u64), ()) := by
  unfold extract_bulk_set.TriVec.try_set.closure_1.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut
  rfl

theorem try_set_closure2_zeros (c : alloc.vec.Vec Std.U64) :
    ∃ v : alloc.vec.Vec Std.U64,
      extract_bulk_set.TriVec.try_set.closure_2.Insts.CoreOpsFunctionFnOnceTupleVecU64.call_once c () = ok v ∧
      v.val = List.replicate c.val.length 0#u64 := by
  obtain ⟨v, hfe, hvval⟩ := from_elem_ok (alloc.vec.Vec.len c)
  refine ⟨v, ?_, ?_⟩
  · unfold extract_bulk_set.TriVec.try_set.closure_2.Insts.CoreOpsFunctionFnOnceTupleVecU64.call_once
    change alloc.vec.from_elem_global core.clone.CloneU64 0#u64 (alloc.vec.Vec.len c) = ok v
    exact hfe
  · simpa using hvval

theorem option_get_or_insert_with_some {T F : Type _} (inst : core.ops.function.FnOnce F Unit T)
    (x : T) (f : F) :
    extract_bulk_set.optionGetOrInsertWith inst (some x) f = ok (x, fun x' => some x') := rfl

theorem option_get_or_insert_with_none {T F : Type _} (inst : core.ops.function.FnOnce F Unit T)
    (f : F) (v : T) (h : inst.call_once f () = ok v) :
    extract_bulk_set.optionGetOrInsertWith inst none f = ok (v, fun x' => some x') := by
  unfold extract_bulk_set.optionGetOrInsertWith
  change Std.bind (inst.call_once f ()) (fun x => ok (x, fun x' => some x')) =
    ok (v, fun x' => some x')
  rw [h, Std.bind_ok]


abbrev iterZero (s : Slice Std.U64) : core.slice.iter.Iter Std.U64 :=
  { slice := s, i := 0 }

theorem sliceIterAllAux_unit_zero (inst : core.ops.function.FnMut Unit Std.U64 Bool)
    (hcall : ∀ x, inst.call_mut () x = ok (decide (x = 0#u64), ())) :
    ∀ l : List Std.U64,
      ∃ b : Bool,
        extract_bulk_set.sliceIterAllAux inst l () = ok b ∧
        b = (localWords l).all (fun w => decide (w = 0#64)) :=
  ExtractBulkShared.sliceIterAllAux_unit_zero_generic
    extract_bulk_set.sliceIterAllAux
    (fun _ => rfl)
    (fun _ _ _ => rfl)
    inst hcall

theorem sliceIterAllModel_closure (s : Slice Std.U64)
    (f : extract_bulk_set.TriVec.try_set.closure) :
    ∃ b : Bool,
      extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
          extract_bulk_set.TriVec.try_set.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
          (iterZero s) f = ok (b, (iterZero s)) ∧
      b = (localWords s.val).all (fun w => decide (w = 0#64)) := by
  have hgen := sliceIterAllAux_unit_zero
    extract_bulk_set.TriVec.try_set.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
    (fun x => try_set_closure_call_mut () x) (s.val.drop 0)
  obtain ⟨b, hb, hbeq⟩ := hgen
  refine ⟨b, ?_, hbeq⟩
  unfold extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
  unfold extract_bulk_set.sliceIterAllModel
  change (do
    let b ← extract_bulk_set.sliceIterAllAux
      extract_bulk_set.TriVec.try_set.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
      (s.val.drop 0) f
    ok (b, (iterZero s))) = ok (b, (iterZero s))
  simp only [hb, Std.bind_ok]

theorem sliceIterAllModel_closure1 (s : Slice Std.U64)
    (f : extract_bulk_set.TriVec.try_set.closure_1) :
    ∃ b : Bool,
      extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
          extract_bulk_set.TriVec.try_set.closure_1.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
          (iterZero s) f = ok (b, (iterZero s)) ∧
      b = (localWords s.val).all (fun w => decide (w = 0#64)) := by
  have hgen := sliceIterAllAux_unit_zero
    extract_bulk_set.TriVec.try_set.closure_1.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
    (fun x => try_set_closure1_call_mut () x) (s.val.drop 0)
  obtain ⟨b, hb, hbeq⟩ := hgen
  refine ⟨b, ?_, hbeq⟩
  unfold extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
  unfold extract_bulk_set.sliceIterAllModel
  change (do
    let b ← extract_bulk_set.sliceIterAllAux
      extract_bulk_set.TriVec.try_set.closure_1.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
      (s.val.drop 0) f
    ok (b, (iterZero s))) = ok (b, (iterZero s))
  simp only [hb, Std.bind_ok]


theorem localWords_vec_set_eq (v : alloc.vec.Vec Std.U64) (q : Usize) (y : Std.U64) :
    localWords ((alloc.vec.Vec.set v q y).val) = (localWords v.val).set q.val y.bv := by
  have hval : (alloc.vec.Vec.set v q y).val = v.val.set q.val y := by
    simp [alloc.vec.Vec.set_val_eq]
  rw [hval]
  simp [localWords, List.map_set]

theorem localWords_vec_index_mut_word (v : alloc.vec.Vec Std.U64) (q : Usize)
    (hq : q.val < v.val.length)
    (x : Std.U64) (back : Std.U64 → alloc.vec.Vec Std.U64)
    (hx : x = v.val[q.val])
    (hback : ∀ y, (back y).val = v.val.set q.val y)
    (y : Std.U64) :
    localWords ((back y).val) = (localWords v.val).set q.val y.bv := by
  rw [hback y]
  simp [localWords, List.map_set]


theorem vec_and_cont {α : Type _} (v : alloc.vec.Vec Std.U64) (word : Usize)
    (mask : Std.U64) (hword : word.val < v.val.length)
    (k : alloc.vec.Vec Std.U64 → Result α) :
    ∃ v1 : alloc.vec.Vec Std.U64,
      v1.val = v.val.set word.val (v.val[word.val] &&& mask) ∧
      (do
        let (i4, index_mut_back) ←
          alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v word
        let i5 ← lift (i4 &&& mask)
        k (index_mut_back i5)) = k v1 := by
  obtain ⟨x, back, hindex, hx, hback⟩ := vec_index_mut_eq v word hword
  let v1 : alloc.vec.Vec Std.U64 := back (x &&& mask)
  have hv1 : v1.val = v.val.set word.val (v.val[word.val] &&& mask) := by
    dsimp only [v1]
    rw [hback, hx]
  refine ⟨v1, hv1, ?_⟩
  rw [hindex]
  simp only [Std.bind_ok]
  change Std.bind (lift (x &&& mask)) (fun i5 => k (back i5)) =
    k (back (x &&& mask))
  change Std.bind (ok (x &&& mask)) (fun i5 => k (back i5)) =
    k (back (x &&& mask))
  rw [Std.bind_ok]

theorem vec_or_cont {α : Type _} (v : alloc.vec.Vec Std.U64) (word : Usize)
    (mask : Std.U64) (hword : word.val < v.val.length)
    (k : alloc.vec.Vec Std.U64 → Result α) :
    ∃ v1 : alloc.vec.Vec Std.U64,
      v1.val = v.val.set word.val (v.val[word.val] ||| mask) ∧
      (do
        let (i4, index_mut_back) ←
          alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v word
        let i5 ← lift (i4 ||| mask)
        k (index_mut_back i5)) = k v1 := by
  obtain ⟨x, back, hindex, hx, hback⟩ := vec_index_mut_eq v word hword
  let v1 : alloc.vec.Vec Std.U64 := back (x ||| mask)
  have hv1 : v1.val = v.val.set word.val (v.val[word.val] ||| mask) := by
    dsimp only [v1]
    rw [hback, hx]
  refine ⟨v1, hv1, ?_⟩
  rw [hindex]
  simp only [Std.bind_ok]
  change Std.bind (lift (x ||| mask)) (fun i5 => k (back i5)) =
    k (back (x ||| mask))
  change Std.bind (ok (x ||| mask)) (fun i5 => k (back i5)) =
    k (back (x ||| mask))
  rw [Std.bind_ok]


def SetLocalInv (self : extract_bulk_set.TriVec) : Prop :=
  self.ones.val.length = wordCount self.len.val ∧
    match self.unknowns with
    | none => True
    | some planes => planes.val.length = self.ones.val.length

theorem conv_cleared_unknowns (planes : alloc.vec.Vec Std.U64) (b : Bool)
    (hb : b = (localWords planes.val).all (fun w => decide (w = 0#64))) :
    (match (if b = true then (none : Option (alloc.vec.Vec Std.U64)) else some planes) with
      | none => none
      | some p => some (localWords p.val))
      = HeapVec.normalizeUnknowns (localWords planes.val) := by
  cases b with
  | false =>
      have hbf : (localWords planes.val).all (fun w => decide (w = 0#64)) = false := hb.symm
      simp [hbf, HeapVec.normalizeUnknowns, HeapVec.allZero]
  | true =>
      have hbt : (localWords planes.val).all (fun w => decide (w = 0#64)) = true := hb.symm
      simp [hbt, HeapVec.normalizeUnknowns, HeapVec.allZero]


theorem try_set_clear_cont {F α : Type _}
    (inst : core.ops.function.FnMut F Std.U64 Bool) (f : F)
    (hall : ∀ s : Slice Std.U64, ∃ b : Bool,
      extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
          inst (iterZero s) f = ok (b, iterZero s) ∧
        b = (localWords s.val).all (fun w => decide (w = 0#64)))
    (planes : alloc.vec.Vec Std.U64) (q : Usize) (mask : Std.U64)
    (hword : q.val < planes.val.length)
    (k3 : alloc.vec.Vec Std.U64 → Bool → Result α) :
    ∃ (planes1 : alloc.vec.Vec Std.U64) (b : Bool),
      planes1.val = planes.val.set q.val (planes.val[q.val] &&& mask) ∧
      b = (localWords planes1.val).all (fun w => decide (w = 0#64)) ∧
      (do
        let (i6, index_mut_back1) ←
          alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes q
        let i7 ← lift (i6 &&& mask)
        let planes1 := index_mut_back1 i7
        let s := alloc.vec.Vec.deref planes1
        let i8 ← core.slice.Slice.iter s
        let (cleared, _) ←
          extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
            inst i8 f
        k3 planes1 cleared) = k3 planes1 b := by
  let k2 : alloc.vec.Vec Std.U64 → Result α :=
    fun planes1 => do
      let s := alloc.vec.Vec.deref planes1
      let i8 ← core.slice.Slice.iter s
      let (cleared, _) ←
        extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
          inst i8 f
      k3 planes1 cleared
  obtain ⟨planes1, hplanes1, hrun⟩ := vec_and_cont planes q mask hword k2
  let s0 : Slice Std.U64 := alloc.vec.Vec.deref planes1
  obtain ⟨b, hb_all, hb_eq⟩ := hall s0
  have hsval : s0.val = planes1.val := by simp [s0, alloc.vec.Vec.deref]
  have hk2 : k2 planes1 = k3 planes1 b := by
    dsimp only [k2]
    rw [show core.slice.Slice.iter s0 = ok (iterZero s0) from rfl]
    simp only [Std.bind_ok]
    rw [hb_all]
    simp only [Std.bind_ok]
    change k3 planes1 b = k3 planes1 b
    rfl
  have hbeq : b = (localWords planes1.val).all (fun w => decide (w = 0#64)) := by
    simpa [hsval] using hb_eq
  refine ⟨planes1, b, hplanes1, hbeq, ?_⟩
  rw [hrun]
  change (do
    let s := alloc.vec.Vec.deref planes1
    let i8 ← core.slice.Slice.iter s
    let (cleared, _) ←
      extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
        inst i8 f
    k3 planes1 cleared) = k3 planes1 b
  exact hk2

theorem localWords_set_and_conv (v : alloc.vec.Vec Std.U64) (q : Usize) (i : Usize)
    (mask : Std.U64) (hq : q.val < v.val.length) (hqval : q.val = i.val / 64)
    (hmask : mask.bv = ~~~(WordBits.withBit i.val))
    (newv : alloc.vec.Vec Std.U64)
    (hnew : newv.val = v.val.set q.val (v.val[q.val] &&& mask)) :
    localWords newv.val =
      (localWords v.val).set (i.val / 64)
        (heapWordAt (localWords v.val) (i.val / 64) &&& ~~~(WordBits.withBit i.val)) := by
  have hwordold : (v.val[q.val]).bv = heapWordAt (localWords v.val) q.val :=
    word_bv_eq_heapWordAt v q hq
  have hnewbv : (v.val[q.val] &&& mask).bv =
      heapWordAt (localWords v.val) (i.val / 64) &&& ~~~(WordBits.withBit i.val) := by
    calc
      (v.val[q.val] &&& mask).bv = (v.val[q.val]).bv &&& mask.bv := by
        rw [UScalar.bv_and]
      _ = heapWordAt (localWords v.val) q.val &&& mask.bv :=
        congrArg (fun z : Word64 => z &&& mask.bv) hwordold
      _ = heapWordAt (localWords v.val) (i.val / 64) &&&
            ~~~(WordBits.withBit i.val) := by
        rw [hqval, hmask]
  have hnewbv_q : (v.val[i.val / 64] &&& mask).bv =
      heapWordAt (localWords v.val) (i.val / 64) &&& ~~~(WordBits.withBit i.val) := by
    simpa [hqval] using hnewbv
  calc
    localWords newv.val = localWords (v.val.set q.val (v.val[q.val] &&& mask)) := by rw [hnew]
    _ = (localWords v.val).set q.val ((v.val[q.val] &&& mask).bv) := by
      dsimp only [localWords]
      rw [List.map_set]
    _ = (localWords v.val).set (i.val / 64)
          (heapWordAt (localWords v.val) (i.val / 64) &&&
            ~~~(WordBits.withBit i.val)) := by
      simp only [hqval, hnewbv_q]

theorem localWords_set_or_conv (v : alloc.vec.Vec Std.U64) (q : Usize) (i : Usize)
    (mask : Std.U64) (hq : q.val < v.val.length) (hqval : q.val = i.val / 64)
    (hmask : mask.bv = WordBits.withBit i.val)
    (newv : alloc.vec.Vec Std.U64)
    (hnew : newv.val = v.val.set q.val (v.val[q.val] ||| mask)) :
    localWords newv.val =
      (localWords v.val).set (i.val / 64)
        (heapWordAt (localWords v.val) (i.val / 64) ||| WordBits.withBit i.val) := by
  have hwordold : (v.val[q.val]).bv = heapWordAt (localWords v.val) q.val :=
    word_bv_eq_heapWordAt v q hq
  have hnewbv : (v.val[q.val] ||| mask).bv =
      heapWordAt (localWords v.val) (i.val / 64) ||| WordBits.withBit i.val := by
    calc
      (v.val[q.val] ||| mask).bv = (v.val[q.val]).bv ||| mask.bv := by
        rw [UScalar.bv_or]
      _ = heapWordAt (localWords v.val) q.val ||| mask.bv :=
        congrArg (fun z : Word64 => z ||| mask.bv) hwordold
      _ = heapWordAt (localWords v.val) (i.val / 64) ||| WordBits.withBit i.val := by
        rw [hqval, hmask]
  have hnewbv_q : (v.val[i.val / 64] ||| mask).bv =
      heapWordAt (localWords v.val) (i.val / 64) ||| WordBits.withBit i.val := by
    simpa [hqval] using hnewbv
  calc
    localWords newv.val = localWords (v.val.set q.val (v.val[q.val] ||| mask)) := by rw [hnew]
    _ = (localWords v.val).set q.val ((v.val[q.val] ||| mask).bv) := by
      dsimp only [localWords]
      rw [List.map_set]
    _ = (localWords v.val).set (i.val / 64)
          (heapWordAt (localWords v.val) (i.val / 64) ||| WordBits.withBit i.val) := by
      simp only [hqval, hnewbv_q]

theorem try_set_get_or_insert_none (ones : alloc.vec.Vec Std.U64) :
    ∃ v0 : alloc.vec.Vec Std.U64,
      extract_bulk_set.core.option.Option.get_or_insert_with
          extract_bulk_set.TriVec.try_set.closure_2.Insts.CoreOpsFunctionFnOnceTupleVecU64
          none ones = ok (v0, fun x' => some x') ∧
      v0.val = List.replicate ones.val.length 0#u64 := by
  obtain ⟨v0, hcall, hv0⟩ := try_set_closure2_zeros ones
  refine ⟨v0, ?_, hv0⟩
  unfold extract_bulk_set.core.option.Option.get_or_insert_with
  exact option_get_or_insert_with_none _ ones v0 hcall

theorem try_set_get_or_insert_some (planes : alloc.vec.Vec Std.U64)
    (ones : alloc.vec.Vec Std.U64) :
    extract_bulk_set.core.option.Option.get_or_insert_with
        extract_bulk_set.TriVec.try_set.closure_2.Insts.CoreOpsFunctionFnOnceTupleVecU64
        (some planes) ones = ok (planes, fun x' => some x') := by
  unfold extract_bulk_set.core.option.Option.get_or_insert_with
  exact option_get_or_insert_with_some _ planes ones

theorem try_set_unknown_cont {α : Type _}
    (ones planes : alloc.vec.Vec Std.U64) (q : Usize) (r : Usize)
    (hword_ones : q.val < ones.val.length)
    (hword_planes : q.val < planes.val.length)
    (k3 : alloc.vec.Vec Std.U64 → Option (alloc.vec.Vec Std.U64) → Result α) :
    ∃ (ones1 planes1 : alloc.vec.Vec Std.U64),
      ones1.val = ones.val.set q.val (ones.val[q.val] &&& (~~~ shiftedOne r)) ∧
      planes1.val = planes.val.set q.val (planes.val[q.val] ||| shiftedOne r) ∧
      (do
        let (i2, index_mut_back) ←
          alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes q
        let i3 ← lift (i2 ||| shiftedOne r)
        let i4 ← lift (~~~ shiftedOne r)
        let (i5, index_mut_back1) ←
          alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) ones q
        let i6 ← lift (i5 &&& i4)
        k3 (index_mut_back1 i6) (some (index_mut_back i3))) =
      k3 ones1 planes1 := by
  let k1 : alloc.vec.Vec Std.U64 → Result α :=
    fun planes1 => do
      let i4 ← lift (~~~ shiftedOne r)
      let (i5, index_mut_back1) ←
        alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) ones q
      let i6 ← lift (i5 &&& i4)
      k3 (index_mut_back1 i6) (some planes1)
  obtain ⟨planes1, hplanes1, hrun1⟩ :=
    vec_or_cont planes q (shiftedOne r) hword_planes k1
  let k2 : alloc.vec.Vec Std.U64 → Result α :=
    fun ones1 => k3 ones1 (some planes1)
  obtain ⟨ones1, hones1, hrun2⟩ :=
    vec_and_cont ones q (~~~ shiftedOne r) hword_ones k2
  refine ⟨ones1, planes1, hones1, hplanes1, ?_⟩
  let lhs : Result α := do
    let (i2, index_mut_back) ←
      alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes q
    let i3 ← lift (i2 ||| shiftedOne r)
    let i4 ← lift (~~~ shiftedOne r)
    let (i5, index_mut_back1) ←
      alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) ones q
    let i6 ← lift (i5 &&& i4)
    k3 (index_mut_back1 i6) (some (index_mut_back i3))
  let rhs : Result α := do
    let (i2, index_mut_back) ←
      alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes q
    let i3 ← lift (i2 ||| shiftedOne r)
    k1 (index_mut_back i3)
  have htarget : lhs = rhs := rfl
  change lhs = k3 ones1 planes1
  rw [htarget]
  dsimp only [rhs]
  rw [hrun1]
  dsimp only [k1]
  rw [show lift (~~~ shiftedOne r) = ok (~~~ shiftedOne r) from rfl]
  simp only [Std.bind_ok]
  change (do
    let (i5, index_mut_back1) ←
      alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) ones q
    let i6 ← lift (i5 &&& (~~~ shiftedOne r))
    k2 (index_mut_back1 i6)) = k2 ones1
  exact hrun2

end ExtractBulkFromSet
