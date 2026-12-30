import ExtractBulkAssignHelpers

namespace ExtractBulkFromAssign

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractBulkProof
open ExtractBulkFromBools
open ExtractPackedProof
open ExtractBulkShared

def andBodyReduced (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra) (mask : Std.U64) (w : Usize)
    (v : alloc.vec.Vec Std.U64) (nu : Option (alloc.vec.Vec Std.U64))
    (iter1 : core.ops.range.Range Usize) :
    Result (ControlFlow AssignState AssignOutcome) := do
  let o11 ← alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64) v w
  let o2 ← alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64) other.ones w
  let o3 ← extract_bulk_assign.core.option.Option.as_ref self.unknowns
  let x1 ←
    extract_bulk_assign.core.option.Option.map_or
      extract_bulk_assign.TriVec.and_assign.closure.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64 o3 0#u64 w
  let o4 ← extract_bulk_assign.core.option.Option.as_ref other.unknowns
  let x2 ←
    extract_bulk_assign.core.option.Option.map_or
      extract_bulk_assign.TriVec.and_assign.closure_1.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64 o4 0#u64
      w
  let m ← extract_bulk_assign.mask_of w self.len mask
  match alg with
  | extract_bulk_assign.Algebra.Kleene => do
    let i1 ← lift (~~~o11)
    let i2 ← lift (~~~x1)
    let f1 ← lift (i1 &&& i2)
    let i3 ← lift (~~~o2)
    let i4 ← lift (~~~x2)
    let f2 ← lift (i3 &&& i4)
    let i5 ← lift (o11 &&& o2)
    let o_out ← lift (i5 &&& m)
    let i6 ← lift (f1 ||| f2)
    let f_out ← lift (i6 &&& m)
    let (_, index_mut_back) ← alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v w
    match nu with
    | none => ok (cont (iter1, index_mut_back o_out, extract_bulk_assign.Algebra.Kleene, none))
    | some planes => do
      let i7 ← lift (o_out ||| f_out)
      let i8 ← lift (~~~i7)
      let i9 ← lift (i8 &&& m)
      let planes1 ← planes.push i9
      ok (cont (iter1, index_mut_back o_out, extract_bulk_assign.Algebra.Kleene, some planes1))
  | extract_bulk_assign.Algebra.Lukasiewicz => do
    let i1 ← lift (~~~o11)
    let i2 ← lift (~~~x1)
    let f1 ← lift (i1 &&& i2)
    let i3 ← lift (~~~o2)
    let i4 ← lift (~~~x2)
    let f2 ← lift (i3 &&& i4)
    let i5 ← lift (o11 &&& o2)
    let o_out ← lift (i5 &&& m)
    let i6 ← lift (f1 ||| f2)
    let f_out ← lift (i6 &&& m)
    let (_, index_mut_back) ← alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v w
    match nu with
    | none => ok (cont (iter1, index_mut_back o_out, extract_bulk_assign.Algebra.Lukasiewicz, none))
    | some planes => do
      let i7 ← lift (o_out ||| f_out)
      let i8 ← lift (~~~i7)
      let i9 ← lift (i8 &&& m)
      let planes1 ← planes.push i9
      ok (cont (iter1, index_mut_back o_out, extract_bulk_assign.Algebra.Lukasiewicz, some planes1))
  | extract_bulk_assign.Algebra.Bochvar => do
    let i1 ← lift (x1 ||| x2)
    let x_out ← lift (i1 &&& m)
    let i2 ← lift (o11 &&& o2)
    let i3 ← lift (~~~x_out)
    let i4 ← lift (i2 &&& i3)
    let (_, index_mut_back) ← alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v w
    let i5 ← lift (i4 &&& m)
    match nu with
    | none => ok (cont (iter1, index_mut_back i5, extract_bulk_assign.Algebra.Bochvar, none))
    | some planes => do
      let planes1 ← planes.push x_out
      ok (cont (iter1, index_mut_back i5, extract_bulk_assign.Algebra.Bochvar, some planes1))

theorem and_body_reduced_eq (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra) (mask : Std.U64) (idx : Nat)
    (iter : core.ops.range.Range Usize) (v : alloc.vec.Vec Std.U64)
    (nu : Option (alloc.vec.Vec Std.U64))
    (hsiter : iter.start.val = idx) (heiter : iter.end.val = self.ones.val.length)
    (hidx : idx < self.ones.val.length) :
    extract_bulk_assign.TriVec.and_assign_loop.body self.len self.unknowns other mask iter v alg nu =
      andBodyReduced self other alg mask iter.start v nu
        { iter with start := Usize.ofNatCore (idx + 1) (by
            have hmax : self.ones.val.length ≤ Usize.max := self.ones.property
            have hmaxeq : Usize.max = 2 ^ UScalarTy.Usize.numBits - 1 := by
              rw [← UScalar.max_USize_eq, UScalar.max_def]
            have hp : 0 < 2 ^ UScalarTy.Usize.numBits := pow_pos (by decide : 0 < 2) _
            omega) } := by
  have hmax : self.ones.val.length ≤ Usize.max := self.ones.property
  obtain ⟨hcount', hnext⟩ :=
    range_next_some iter idx self.ones.val.length hsiter heiter hidx hmax
  unfold extract_bulk_assign.TriVec.and_assign_loop.body
  rw [hnext]
  simp only [Std.bind_ok]
  unfold andBodyReduced
  rfl


theorem and_body_step (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra)
    (hs : AssignLocalInv self) (ho : AssignLocalInv other)
    (hlen : self.len.val = other.len.val)
    (mask : Std.U64) (hmask : mask.bv = TriPlane.lastMask self.len.val)
    (idx : Nat) (hidx : idx < self.ones.val.length)
    (iter : core.ops.range.Range Usize)
    (hsiter : iter.start.val = idx) (heiter : iter.end.val = self.ones.val.length)
    (v : alloc.vec.Vec Std.U64)
    (hvlen : v.val.length = self.ones.val.length)
    (hvidxeq : (v.val.getD idx 0#u64).bv = (self.ones.val.getD idx 0#u64).bv)
    (nu : Option (alloc.vec.Vec Std.U64))
    (hnu : match nu with | none => True | some planes => planes.val.length = idx) :
    ∃ (hcount' : idx + 1 < 2 ^ UScalarTy.Usize.numBits)
      (v1 : alloc.vec.Vec Std.U64) (nu1 : Option (alloc.vec.Vec Std.U64))
      (outWord outUnknown : Std.U64),
      extract_bulk_assign.TriVec.and_assign_loop.body self.len self.unknowns other mask iter v alg nu =
        ok (ControlFlow.cont
          ({ iter with start := Usize.ofNatCore (idx + 1) hcount' }, v1, alg, nu1)) ∧
      v1.val = v.val.set idx outWord ∧
      outWord.bv = andOnesOut alg (convAssignTriVec self) (convAssignTriVec other) idx ∧
      NuPushSpec (andUnknownOut alg (convAssignTriVec self) (convAssignTriVec other) idx)
        nu nu1 outUnknown := by
  have hmax : self.ones.val.length ≤ Usize.max := self.ones.property
  obtain ⟨hcount', hnext⟩ :=
    range_next_some iter idx self.ones.val.length hsiter heiter hidx hmax
  let nextIter : core.ops.range.Range Usize :=
    { iter with start := Usize.ofNatCore (idx + 1) hcount' }
  have hbody : extract_bulk_assign.TriVec.and_assign_loop.body
      self.len self.unknowns other mask iter v alg nu =
      andBodyReduced self other alg mask iter.start v nu nextIter := by
    unfold extract_bulk_assign.TriVec.and_assign_loop.body
    rw [hnext]
    simp only [Std.bind_ok]
    unfold andBodyReduced
    rfl
  rw [hbody]
  unfold andBodyReduced
  have hwv : iter.start.val < v.val.length := by
    rw [hsiter, hvlen]
    exact hidx
  rw [vec_index_ok v iter.start hwv]
  simp only [Std.bind_ok]
  have hotherlen : other.ones.val.length = self.ones.val.length := by
    rw [ho.1, hs.1, ← hlen]
  have hwo : iter.start.val < other.ones.val.length := by
    rw [hotherlen, hsiter]
    exact hidx
  rw [vec_index_ok other.ones iter.start hwo]
  simp only [Std.bind_ok]
  have hb1 : ∀ p, self.unknowns = some p → iter.start.val < p.val.length := by
    intro p hp
    have hlp : p.val.length = self.ones.val.length := by
      have h2 := hs.2
      rw [hp] at h2
      exact h2
    rw [hsiter, hlp]
    exact hidx
  have hb2 : ∀ p, other.unknowns = some p → iter.start.val < p.val.length := by
    intro p hp
    have hlp : p.val.length = other.ones.val.length := by
      have h2 := ho.2
      rw [hp] at h2
      exact h2
    rw [hsiter, hlp, hotherlen]
    exact hidx
  let inst1 := extract_bulk_assign.TriVec.and_assign.closure.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64
  let inst2 := extract_bulk_assign.TriVec.and_assign.closure_1.Insts.CoreOpsFunctionFnOnceTupleShared2VecU64U64
  have h1 : ∀ p (h : self.unknowns = some p) (hb : iter.start.val < p.val.length),
      inst1.call_once iter.start p = ok (List.get p.val ⟨iter.start.val, hb⟩) := by
    intro p h hb
    simpa [inst1] using and_assign_closure_index p iter.start hb
  have h2 : ∀ p (h : other.unknowns = some p) (hb : iter.start.val < p.val.length),
      inst2.call_once iter.start p = ok (List.get p.val ⟨iter.start.val, hb⟩) := by
    intro p h hb
    simpa [inst2] using and_assign_closure1_index p iter.start hb
  rw [option_pair_cont inst1 inst2 iter.start iter.start self.unknowns other.unknowns iter.start hb1 hb2 h1 h2]
  have hadd : iter.start.val + 1 < 2 ^ UScalarTy.Usize.numBits := by
    have hmaxeq : Usize.max = 2 ^ UScalarTy.Usize.numBits - 1 := by
      rw [← UScalar.max_USize_eq, UScalar.max_def]
    have hp : 0 < 2 ^ UScalarTy.Usize.numBits := pow_pos (by decide : 0 < 2) _
    rw [hsiter]
    omega
  obtain ⟨z, hmaskz, hzbv⟩ := assign_mask_of_refines iter.start self.len mask hadd
  rw [hmaskz]
  simp only [Std.bind_ok]
  let hSelf := convAssignTriVec self
  let hOther := convAssignTriVec other
  have hselfw : iter.start.val < self.ones.val.length := by
    rw [hsiter]
    exact hidx
  have hword_self : (v.val[iter.start.val]'hwv).bv =
      heapWordAt hSelf.ones iter.start.val := by
    have hget_bv : (v.val[iter.start.val]'hwv).bv =
        (self.ones.val[iter.start.val]'hselfw).bv := by
      have h1 := List.getD_eq_getElem v.val 0#u64 hwv
      have h2 := List.getD_eq_getElem self.ones.val 0#u64 hselfw
      rw [← h1, ← h2, hsiter]
      exact hvidxeq
    rw [hget_bv]
    have hh := word_bv_eq_heapWordAt self.ones iter.start hselfw
    simpa [hSelf, convAssignTriVec] using hh
  have hword_other : (other.ones.val[iter.start.val]'hwo).bv =
      heapWordAt hOther.ones iter.start.val := by
    have hh := word_bv_eq_heapWordAt other.ones iter.start hwo
    simpa [hOther, convAssignTriVec] using hh
  have hopt1 : (optionIndexWord self.unknowns iter.start).bv =
      HeapVec.optionWordAt hSelf.unknowns iter.start.val := by
    have hh := optionIndexWord_bv self.unknowns iter.start hb1
    simpa [hSelf, convAssignTriVec, optionLocalWords] using hh
  have hopt2 : (optionIndexWord other.unknowns iter.start).bv =
      HeapVec.optionWordAt hOther.unknowns iter.start.val := by
    have hh := optionIndexWord_bv other.unknowns iter.start hb2
    simpa [hOther, convAssignTriVec, optionLocalWords] using hh
  have hzbv' : z.bv = HeapVec.maskWordAt hSelf idx := by
    rw [hzbv, hmask]
    simp [HeapVec.maskWordAt, hSelf, convAssignTriVec, hsiter]
  cases alg with
  | Kleene =>
    simp only [lift, Std.bind_ok]
    let outWord : Std.U64 :=
      (((v.val[iter.start.val]'hwv) &&& (other.ones.val[iter.start.val]'hwo)) &&& z)
    let f1 : Std.U64 := (~~~ (v.val[iter.start.val]'hwv)) &&&
      ~~~ (optionIndexWord self.unknowns iter.start)
    let f2 : Std.U64 := (~~~ (other.ones.val[iter.start.val]'hwo)) &&&
      ~~~ (optionIndexWord other.unknowns iter.start)
    let outUnknown : Std.U64 :=
      (~~~ (outWord ||| (((f1 ||| f2) &&& z)))) &&& z
    have houtbv : outWord.bv =
        andOnesOut extract_bulk_assign.Algebra.Kleene hSelf hOther idx := by
      dsimp only [outWord]
      rw [U64.bv_and_eq, U64.bv_and_eq, hword_self, hword_other, hzbv', hsiter]
      simp [andOnesOut, HeapVec.andKOnesWord, HeapVec.maskWordAt]
    have hf1 : f1.bv = HeapVec.kZeroWord hSelf idx := by
      dsimp only [f1]
      rw [U64.bv_and_eq, U64.bv_not_eq, U64.bv_not_eq, hword_self, hopt1, hsiter]
      simp [HeapVec.kZeroWord]
    have hf2 : f2.bv = HeapVec.kZeroWord hOther idx := by
      dsimp only [f2]
      rw [U64.bv_and_eq, U64.bv_not_eq, U64.bv_not_eq, hword_other, hopt2, hsiter]
      simp [HeapVec.kZeroWord]
    have houtunkbv : outUnknown.bv =
        andUnknownOut extract_bulk_assign.Algebra.Kleene hSelf hOther idx := by
      simp only [outUnknown, f1, f2, U64.bv_and_eq, U64.bv_or_eq, U64.bv_not_eq,
        houtbv, hf1, hf2, hzbv']
      simp [andUnknownOut, andOnesOut, HeapVec.andKUnknownWord, HeapVec.andKOnesWord,
        HeapVec.kZeroWord, HeapVec.maskWordAt]
    cases nu with
    | none =>
      obtain ⟨v1, hstep, hv1set⟩ :=
        finish_step_none v iter.start hwv outWord nextIter
          extract_bulk_assign.Algebra.Kleene
      refine ⟨hcount', v1, none, outWord, outUnknown, ?_, ?_, houtbv, ?_⟩
      · simpa [nextIter] using hstep
      · simpa [hsiter] using hv1set
      · simp [NuPushSpec]
    | some planes =>
      have hlenp : planes.val.length = idx := hnu
      have hpush : planes.val.length < Usize.max := by rw [hlenp]; omega
      obtain ⟨v1, planes1, hstep, hv1set, hplanes⟩ :=
        finish_step_some v iter.start hwv planes outWord outUnknown hpush nextIter
          extract_bulk_assign.Algebra.Kleene
      refine ⟨hcount', v1, some planes1, outWord, outUnknown, ?_, ?_, houtbv, ?_⟩
      · simpa [nextIter, outWord, outUnknown, f1, f2] using hstep
      · simpa [hsiter] using hv1set
      · simp [NuPushSpec, hplanes, houtunkbv, hSelf, hOther]
  | Lukasiewicz =>
    simp only [lift, Std.bind_ok]
    let outWord : Std.U64 :=
      (((v.val[iter.start.val]'hwv) &&& (other.ones.val[iter.start.val]'hwo)) &&& z)
    let f1 : Std.U64 := (~~~ (v.val[iter.start.val]'hwv)) &&&
      ~~~ (optionIndexWord self.unknowns iter.start)
    let f2 : Std.U64 := (~~~ (other.ones.val[iter.start.val]'hwo)) &&&
      ~~~ (optionIndexWord other.unknowns iter.start)
    let outUnknown : Std.U64 :=
      (~~~ (outWord ||| (((f1 ||| f2) &&& z)))) &&& z
    have houtbv : outWord.bv =
        andOnesOut extract_bulk_assign.Algebra.Lukasiewicz hSelf hOther idx := by
      dsimp only [outWord]
      rw [U64.bv_and_eq, U64.bv_and_eq, hword_self, hword_other, hzbv', hsiter]
      simp [andOnesOut, HeapVec.andKOnesWord, HeapVec.maskWordAt]
    have hf1 : f1.bv = HeapVec.kZeroWord hSelf idx := by
      dsimp only [f1]
      rw [U64.bv_and_eq, U64.bv_not_eq, U64.bv_not_eq, hword_self, hopt1, hsiter]
      simp [HeapVec.kZeroWord]
    have hf2 : f2.bv = HeapVec.kZeroWord hOther idx := by
      dsimp only [f2]
      rw [U64.bv_and_eq, U64.bv_not_eq, U64.bv_not_eq, hword_other, hopt2, hsiter]
      simp [HeapVec.kZeroWord]
    have houtunkbv : outUnknown.bv =
        andUnknownOut extract_bulk_assign.Algebra.Lukasiewicz hSelf hOther idx := by
      simp only [outUnknown, f1, f2, U64.bv_and_eq, U64.bv_or_eq, U64.bv_not_eq,
        houtbv, hf1, hf2, hzbv']
      simp [andUnknownOut, andOnesOut, HeapVec.andKUnknownWord, HeapVec.andKOnesWord,
        HeapVec.kZeroWord, HeapVec.maskWordAt]
    cases nu with
    | none =>
      obtain ⟨v1, hstep, hv1set⟩ :=
        finish_step_none v iter.start hwv outWord nextIter
          extract_bulk_assign.Algebra.Lukasiewicz
      refine ⟨hcount', v1, none, outWord, outUnknown, ?_, ?_, houtbv, ?_⟩
      · simpa [nextIter] using hstep
      · simpa [hsiter] using hv1set
      · simp [NuPushSpec]
    | some planes =>
      have hlenp : planes.val.length = idx := hnu
      have hpush : planes.val.length < Usize.max := by rw [hlenp]; omega
      obtain ⟨v1, planes1, hstep, hv1set, hplanes⟩ :=
        finish_step_some v iter.start hwv planes outWord outUnknown hpush nextIter
          extract_bulk_assign.Algebra.Lukasiewicz
      refine ⟨hcount', v1, some planes1, outWord, outUnknown, ?_, ?_, houtbv, ?_⟩
      · simpa [nextIter, outWord, outUnknown, f1, f2] using hstep
      · simpa [hsiter] using hv1set
      · simp [NuPushSpec, hplanes, houtunkbv, hSelf, hOther]
  | Bochvar =>
    simp only [lift, Std.bind_ok]
    let outUnknown : Std.U64 :=
      ((optionIndexWord self.unknowns iter.start ||| optionIndexWord other.unknowns iter.start) &&& z)
    let outWord : Std.U64 :=
      ((((v.val[iter.start.val]'hwv) &&& (other.ones.val[iter.start.val]'hwo)) &&& ~~~outUnknown) &&& z)
    have houtunkbv : outUnknown.bv =
        andUnknownOut extract_bulk_assign.Algebra.Bochvar hSelf hOther idx := by
      dsimp only [outUnknown]
      rw [U64.bv_and_eq, U64.bv_or_eq, hopt1, hopt2, hzbv', hsiter]
      simp [andUnknownOut, HeapVec.b3UnknownWord]
    have houtbv : outWord.bv =
        andOnesOut extract_bulk_assign.Algebra.Bochvar hSelf hOther idx := by
      simp only [outWord, U64.bv_and_eq, U64.bv_not_eq, hword_self, hword_other,
        houtunkbv, hzbv']
      rw [hsiter]
      simp [andOnesOut, andUnknownOut, HeapVec.b3AndOnesWord, HeapVec.b3UnknownWord,
        HeapVec.maskWordAt]
    cases nu with
    | none =>
      obtain ⟨v1, hstep, hv1set⟩ :=
        finish_step_none v iter.start hwv outWord nextIter
          extract_bulk_assign.Algebra.Bochvar
      refine ⟨hcount', v1, none, outWord, outUnknown, ?_, ?_, houtbv, ?_⟩
      · simpa [nextIter, outWord, outUnknown] using hstep
      · simpa [hsiter] using hv1set
      · simp [NuPushSpec]
    | some planes =>
      have hlenp : planes.val.length = idx := hnu
      have hpush : planes.val.length < Usize.max := by rw [hlenp]; omega
      obtain ⟨v1, planes1, hstep, hv1set, hplanes⟩ :=
        finish_step_some v iter.start hwv planes outWord outUnknown hpush nextIter
          extract_bulk_assign.Algebra.Bochvar
      refine ⟨hcount', v1, some planes1, outWord, outUnknown, ?_, ?_, houtbv, ?_⟩
      · simpa [nextIter, outWord, outUnknown] using hstep
      · simpa [hsiter] using hv1set
      · simp [NuPushSpec, hplanes, houtunkbv, hSelf, hOther]

def AndOnesPrefix (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra) (hSelf hOther : HeapVec)
    (idx : Nat) (v : alloc.vec.Vec Std.U64) : Prop :=
  v.val.length = self.ones.val.length ∧
    ∀ j, wordBv? v.val j =
      if j < idx then some (andOnesOut alg hSelf hOther j)
      else wordBv? self.ones.val j

def AndUnknownPrefix (alg : extract_bulk_assign.Algebra) (hSelf hOther : HeapVec)
    (idx : Nat) (planes : alloc.vec.Vec Std.U64) : Prop :=
  planes.val.length = idx ∧
    ∀ j, wordBv? planes.val j =
      if j < idx then some (andUnknownOut alg hSelf hOther j) else none

theorem andOnesPrefix_zero (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra) (hSelf hOther : HeapVec) :
    AndOnesPrefix self other alg hSelf hOther 0 self.ones := by
  refine ⟨rfl, ?_⟩
  intro j
  simp

theorem andOnesPrefix_set_step (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra) (hSelf hOther : HeapVec)
    (idx : Nat) (hidx : idx < self.ones.val.length)
    (v v1 : alloc.vec.Vec Std.U64) (outWord : Std.U64)
    (hpre : AndOnesPrefix self other alg hSelf hOther idx v)
    (hset : v1.val = v.val.set idx outWord)
    (hword : outWord.bv = andOnesOut alg hSelf hOther idx) :
    AndOnesPrefix self other alg hSelf hOther (idx + 1) v1 := by
  refine ⟨?_, ?_⟩
  · rw [hset, List.length_set]
    exact hpre.1
  · intro j
    by_cases hjeq : j = idx
    · subst j
      rw [hset]
      have hlen : idx < v.val.length := by rw [hpre.1]; exact hidx
      rw [wordBv?_set_eq v.val idx outWord hlen]
      rw [if_pos (Nat.lt_succ_self idx)]
      exact congrArg some hword
    · rw [hset, wordBv?_set_ne v.val idx j outWord hjeq]
      by_cases hjlt : j < idx
      · have hjlt' : j < idx + 1 := by omega
        have hp := hpre.2 j
        rw [if_pos hjlt] at hp
        rw [if_pos hjlt']
        exact hp
      · have hjnot' : ¬ j < idx + 1 := by omega
        have hp := hpre.2 j
        rw [if_neg hjlt] at hp
        rw [if_neg hjnot']
        exact hp

theorem andUnknownPrefix_zero (alg : extract_bulk_assign.Algebra)
    (hSelf hOther : HeapVec) (v0 : alloc.vec.Vec Std.U64) (hv0 : v0.val = []) :
    AndUnknownPrefix alg hSelf hOther 0 v0 := by
  refine ⟨?_, ?_⟩
  · simp [hv0]
  · intro j
    have hnone : wordBv? v0.val j = none := by
      rw [hv0]
      simp [wordBv?]
    rw [hnone]
    simp

theorem andUnknownPrefix_push_step (alg : extract_bulk_assign.Algebra)
    (hSelf hOther : HeapVec) (idx : Nat)
    (planes planes1 : alloc.vec.Vec Std.U64) (outUnknown : Std.U64)
    (hpre : AndUnknownPrefix alg hSelf hOther idx planes)
    (hplanes1 : planes1.val = planes.val ++ [outUnknown])
    (hunk : outUnknown.bv = andUnknownOut alg hSelf hOther idx) :
    AndUnknownPrefix alg hSelf hOther (idx + 1) planes1 := by
  refine ⟨?_, ?_⟩
  · rw [hplanes1]
    simp [hpre.1]
  · intro j
    rw [hplanes1]
    by_cases hjlt : j < idx
    · have hlt : j < planes.val.length := by rw [hpre.1]; exact hjlt
      rw [wordBv?_append_lt planes.val [outUnknown] hlt]
      have hp := hpre.2 j
      rw [if_pos hjlt] at hp
      rw [if_pos (by omega : j < idx + 1)]
      exact hp
    · by_cases hjeq : j = idx
      · subst j
        have hjle : planes.val.length ≤ idx := by rw [hpre.1]
        rw [wordBv?_append_ge planes.val [outUnknown] hjle]
        have hsub : idx - planes.val.length = 0 := by rw [hpre.1]; omega
        rw [hsub]
        have hw : wordBv? [outUnknown] 0 = some outUnknown.bv := by
          simp [wordBv?]
        rw [hw, if_pos (by omega : idx < idx + 1), hunk]
      · have hgt : idx < j := by omega
        have hjle : planes.val.length ≤ j := by rw [hpre.1]; omega
        rw [wordBv?_append_ge planes.val [outUnknown] hjle]
        have hge1 : [outUnknown].length ≤ j - planes.val.length := by
          rw [hpre.1]
          simp
          omega
        rw [wordBv?_none_of_ge [outUnknown] hge1]
        rw [if_neg (by omega : ¬ j < idx + 1)]


theorem and_body_step_none (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra) (mask : Std.U64)
    (iter : core.ops.range.Range Usize) (v : alloc.vec.Vec Std.U64)
    (nu : Option (alloc.vec.Vec Std.U64))
    (hsiter : iter.start.val = self.ones.val.length)
    (heiter : iter.end.val = self.ones.val.length) :
    extract_bulk_assign.TriVec.and_assign_loop.body self.len self.unknowns other mask iter v alg nu =
      ok (ControlFlow.done (v, nu)) := by
  have hnext := range_next_none iter self.ones.val.length self.ones.val.length
    hsiter heiter (by omega)
  unfold extract_bulk_assign.TriVec.and_assign_loop.body
  rw [hnext]
  simp only [Std.bind_ok]
  rfl

theorem andOnesPrefix_read_bv (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra) (hSelf hOther : HeapVec)
    (idx : Nat) (v : alloc.vec.Vec Std.U64)
    (hpre : AndOnesPrefix self other alg hSelf hOther idx v)
    (hidx : idx < self.ones.val.length) :
    (v.val.getD idx 0#u64).bv = (self.ones.val.getD idx 0#u64).bv := by
  have hlen : idx < v.val.length := by rw [hpre.1]; exact hidx
  have hp := hpre.2 idx
  rw [if_neg (by omega : ¬ idx < idx)] at hp
  have h1 := wordBv?_eq_some_of_lt v.val hlen
  have h2 := wordBv?_eq_some_of_lt self.ones.val hidx
  rw [h1, h2] at hp
  have hbv : (v.val[idx]'hlen).bv = (self.ones.val[idx]'hidx).bv :=
    Option.some.inj hp
  rw [List.getD_eq_getElem v.val 0#u64 hlen,
    List.getD_eq_getElem self.ones.val 0#u64 hidx]
  exact hbv

theorem and_loop_correct_none (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra) (mask : Std.U64)
    (hs : AssignLocalInv self) (ho : AssignLocalInv other)
    (hlen : self.len.val = other.len.val)
    (hmask : mask.bv = TriPlane.lastMask self.len.val) :
    ∀ (rem idx : Nat) (iter : core.ops.range.Range Usize)
      (v : alloc.vec.Vec Std.U64),
      idx ≤ self.ones.val.length →
      self.ones.val.length - idx = rem →
      iter.start.val = idx →
      iter.end.val = self.ones.val.length →
      AndOnesPrefix self other alg (convAssignTriVec self) (convAssignTriVec other) idx v →
      ∃ v' : alloc.vec.Vec Std.U64,
        extract_bulk_assign.TriVec.and_assign_loop iter self.len v self.unknowns
            other alg mask none = ok (v', none) ∧
        v'.val.length = self.ones.val.length ∧
        ∀ j, wordBv? v'.val j =
          if j < self.ones.val.length then
            some (andOnesOut alg (convAssignTriVec self) (convAssignTriVec other) j)
          else none := by
  intro rem
  induction rem with
  | zero =>
    intro idx iter v hle hrem hsiter heiter hpre
    have hidxeq : idx = self.ones.val.length := by omega
    have hsn : iter.start.val = self.ones.val.length := by omega
    have hbody := and_body_step_none self other alg mask iter v none hsn heiter
    refine ⟨v, ?_, hpre.1, ?_⟩
    · have hloopdef :
          extract_bulk_assign.TriVec.and_assign_loop iter self.len v self.unknowns
              other alg mask none =
          loop (fun x => match x with
            | (iter1, v1, alg1, nu1) =>
                extract_bulk_assign.TriVec.and_assign_loop.body
                  self.len self.unknowns other mask iter1 v1 alg1 nu1)
            (iter, v, alg, none) := rfl
      rw [hloopdef, loop.eq_1]
      rw [show (match (iter, v, alg, (none : Option (alloc.vec.Vec Std.U64))) with
          | (iter1, v1, alg1, nu1) =>
              extract_bulk_assign.TriVec.and_assign_loop.body
                self.len self.unknowns other mask iter1 v1 alg1 nu1) =
          extract_bulk_assign.TriVec.and_assign_loop.body
            self.len self.unknowns other mask iter v alg none from rfl]
      rw [hbody]
      simp only [Std.bind_ok]
    · intro j
      have hp := hpre.2 j
      by_cases hj : j < self.ones.val.length
      · have hjidx : j < idx := by omega
        rw [if_pos hjidx] at hp
        rw [if_pos hj]
        exact hp
      · have hjnot : ¬ j < idx := by omega
        rw [if_neg hjnot] at hp
        have hnone : wordBv? self.ones.val j = none :=
          wordBv?_none_of_ge self.ones.val (Nat.le_of_not_gt hj)
        rw [if_neg hj, hp, hnone]
  | succ rem ih =>
    intro idx iter v hle hrem hsiter heiter hpre
    have hidx_lt : idx < self.ones.val.length := by omega
    have hread := andOnesPrefix_read_bv self other alg
      (convAssignTriVec self) (convAssignTriVec other) idx v hpre hidx_lt
    obtain ⟨hcount', v1, nu1, outWord, outUnknown, hbody, hv1set, houtbv, hnuSpec⟩ :=
      and_body_step self other alg hs ho hlen mask hmask idx hidx_lt
        iter hsiter heiter v hpre.1 hread none trivial
    have hnu1_none : nu1 = none := by
      cases nu1 with
      | none => rfl
      | some p => simp [NuPushSpec] at hnuSpec
    rw [hnu1_none] at hbody
    let iter1 : core.ops.range.Range Usize :=
      { iter with start := Usize.ofNatCore (idx + 1) hcount' }
    have hiter1_start : iter1.start.val = idx + 1 := by
      dsimp only [iter1]
      exact Usize.ofNatCore_val_eq hcount'
    have hiter1_end : iter1.end.val = self.ones.val.length := by
      dsimp only [iter1]
      exact heiter
    have hpre1 : AndOnesPrefix self other alg
        (convAssignTriVec self) (convAssignTriVec other) (idx + 1) v1 :=
      andOnesPrefix_set_step self other alg
        (convAssignTriVec self) (convAssignTriVec other) idx hidx_lt
        v v1 outWord hpre hv1set houtbv
    obtain ⟨v', hloopNext, hv'len, hv'words⟩ :=
      ih (idx + 1) iter1 v1 (by omega) (by omega) hiter1_start hiter1_end hpre1
    refine ⟨v', ?_, hv'len, hv'words⟩
    have hloopdef :
        extract_bulk_assign.TriVec.and_assign_loop iter self.len v self.unknowns
            other alg mask none =
        loop (fun x => match x with
          | (iter1, v1, alg1, nu1) =>
              extract_bulk_assign.TriVec.and_assign_loop.body
                self.len self.unknowns other mask iter1 v1 alg1 nu1)
          (iter, v, alg, none) := rfl
    rw [hloopdef, loop.eq_1]
    rw [show (match (iter, v, alg, (none : Option (alloc.vec.Vec Std.U64))) with
        | (iter1, v1, alg1, nu1) =>
            extract_bulk_assign.TriVec.and_assign_loop.body
              self.len self.unknowns other mask iter1 v1 alg1 nu1) =
        extract_bulk_assign.TriVec.and_assign_loop.body
          self.len self.unknowns other mask iter v alg none from rfl]
    rw [hbody]
    simp only [Std.bind_ok]
    have hloopdefNext :
        extract_bulk_assign.TriVec.and_assign_loop iter1 self.len v1 self.unknowns
            other alg mask none =
        loop (fun x => match x with
          | (iter2, v2, alg2, nu2) =>
              extract_bulk_assign.TriVec.and_assign_loop.body
                self.len self.unknowns other mask iter2 v2 alg2 nu2)
          (iter1, v1, alg, none) := rfl
    rw [← hloopdefNext]
    exact hloopNext


theorem and_loop_correct_some (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra) (mask : Std.U64)
    (hs : AssignLocalInv self) (ho : AssignLocalInv other)
    (hlen : self.len.val = other.len.val)
    (hmask : mask.bv = TriPlane.lastMask self.len.val) :
    ∀ (rem idx : Nat) (iter : core.ops.range.Range Usize)
      (v : alloc.vec.Vec Std.U64) (planes : alloc.vec.Vec Std.U64),
      idx ≤ self.ones.val.length →
      self.ones.val.length - idx = rem →
      iter.start.val = idx →
      iter.end.val = self.ones.val.length →
      AndOnesPrefix self other alg (convAssignTriVec self) (convAssignTriVec other) idx v →
      AndUnknownPrefix alg (convAssignTriVec self) (convAssignTriVec other) idx planes →
      ∃ (v' planes' : alloc.vec.Vec Std.U64),
        extract_bulk_assign.TriVec.and_assign_loop iter self.len v self.unknowns
            other alg mask (some planes) = ok (v', some planes') ∧
        v'.val.length = self.ones.val.length ∧
        (∀ j, wordBv? v'.val j =
          if j < self.ones.val.length then
            some (andOnesOut alg (convAssignTriVec self) (convAssignTriVec other) j)
          else none) ∧
        planes'.val.length = self.ones.val.length ∧
        (∀ j, wordBv? planes'.val j =
          if j < self.ones.val.length then
            some (andUnknownOut alg (convAssignTriVec self) (convAssignTriVec other) j)
          else none) := by
  intro rem
  induction rem with
  | zero =>
    intro idx iter v planes hle hrem hsiter heiter hpre hpreU
    have hidxeq : idx = self.ones.val.length := by omega
    have hsn : iter.start.val = self.ones.val.length := by omega
    have hbody := and_body_step_none self other alg mask iter v (some planes) hsn heiter
    refine ⟨v, planes, ?_, hpre.1, ?_, ?_, ?_⟩
    · have hloopdef :
          extract_bulk_assign.TriVec.and_assign_loop iter self.len v self.unknowns
              other alg mask (some planes) =
          loop (fun x => match x with
            | (iter1, v1, alg1, nu1) =>
                extract_bulk_assign.TriVec.and_assign_loop.body
                  self.len self.unknowns other mask iter1 v1 alg1 nu1)
            (iter, v, alg, some planes) := rfl
      rw [hloopdef, loop.eq_1]
      rw [show (match (iter, v, alg, (some planes : Option (alloc.vec.Vec Std.U64))) with
          | (iter1, v1, alg1, nu1) =>
              extract_bulk_assign.TriVec.and_assign_loop.body
                self.len self.unknowns other mask iter1 v1 alg1 nu1) =
          extract_bulk_assign.TriVec.and_assign_loop.body
            self.len self.unknowns other mask iter v alg (some planes) from rfl]
      rw [hbody]
      simp only [Std.bind_ok]
    · intro j
      have hp := hpre.2 j
      by_cases hj : j < self.ones.val.length
      · have hjidx : j < idx := by omega
        rw [if_pos hjidx] at hp
        rw [if_pos hj]
        exact hp
      · have hjnot : ¬ j < idx := by omega
        rw [if_neg hjnot] at hp
        have hnone : wordBv? self.ones.val j = none :=
          wordBv?_none_of_ge self.ones.val (Nat.le_of_not_gt hj)
        rw [if_neg hj, hp, hnone]
    · rw [hpreU.1, hidxeq]
    · intro j
      have hp := hpreU.2 j
      rw [hidxeq] at hp
      exact hp
  | succ rem ih =>
    intro idx iter v planes hle hrem hsiter heiter hpre hpreU
    have hidx_lt : idx < self.ones.val.length := by omega
    have hread := andOnesPrefix_read_bv self other alg
      (convAssignTriVec self) (convAssignTriVec other) idx v hpre hidx_lt
    have hnu : match (some planes : Option (alloc.vec.Vec Std.U64)) with
        | none => True
        | some p => p.val.length = idx := hpreU.1
    obtain ⟨hcount', v1, nu1, outWord, outUnknown, hbody, hv1set, houtbv, hnuSpec⟩ :=
      and_body_step self other alg hs ho hlen mask hmask idx hidx_lt
        iter hsiter heiter v hpre.1 hread (some planes) hnu
    have hnu_some : ∃ planes1 : alloc.vec.Vec Std.U64, nu1 = some planes1 ∧
        planes1.val = planes.val ++ [outUnknown] ∧
        outUnknown.bv = andUnknownOut alg
          (convAssignTriVec self) (convAssignTriVec other) idx := by
      cases nu1 with
      | none => simp [NuPushSpec] at hnuSpec
      | some p1 =>
          simp [NuPushSpec] at hnuSpec
          exact ⟨p1, rfl, hnuSpec.1, hnuSpec.2⟩
    obtain ⟨planes1, hnu1eq, hplanes1val, hunkbv⟩ := hnu_some
    rw [hnu1eq] at hbody
    let iter1 : core.ops.range.Range Usize :=
      { iter with start := Usize.ofNatCore (idx + 1) hcount' }
    have hiter1_start : iter1.start.val = idx + 1 := by
      dsimp only [iter1]
      exact Usize.ofNatCore_val_eq hcount'
    have hiter1_end : iter1.end.val = self.ones.val.length := by
      dsimp only [iter1]
      exact heiter
    have hpre1 : AndOnesPrefix self other alg
        (convAssignTriVec self) (convAssignTriVec other) (idx + 1) v1 :=
      andOnesPrefix_set_step self other alg
        (convAssignTriVec self) (convAssignTriVec other) idx hidx_lt
        v v1 outWord hpre hv1set houtbv
    have hpreU1 : AndUnknownPrefix alg
        (convAssignTriVec self) (convAssignTriVec other) (idx + 1) planes1 :=
      andUnknownPrefix_push_step alg
        (convAssignTriVec self) (convAssignTriVec other) idx
        planes planes1 outUnknown hpreU hplanes1val hunkbv
    obtain ⟨v', planes', hloopNext, hv'len, hv'words, hp'len, hp'words⟩ :=
      ih (idx + 1) iter1 v1 planes1 (by omega) (by omega)
        hiter1_start hiter1_end hpre1 hpreU1
    refine ⟨v', planes', ?_, hv'len, hv'words, hp'len, hp'words⟩
    have hloopdef :
        extract_bulk_assign.TriVec.and_assign_loop iter self.len v self.unknowns
            other alg mask (some planes) =
        loop (fun x => match x with
          | (iter1, v1, alg1, nu1) =>
              extract_bulk_assign.TriVec.and_assign_loop.body
                self.len self.unknowns other mask iter1 v1 alg1 nu1)
          (iter, v, alg, some planes) := rfl
    rw [hloopdef, loop.eq_1]
    rw [show (match (iter, v, alg, (some planes : Option (alloc.vec.Vec Std.U64))) with
        | (iter1, v1, alg1, nu1) =>
            extract_bulk_assign.TriVec.and_assign_loop.body
              self.len self.unknowns other mask iter1 v1 alg1 nu1) =
        extract_bulk_assign.TriVec.and_assign_loop.body
          self.len self.unknowns other mask iter v alg (some planes) from rfl]
    rw [hbody]
    simp only [Std.bind_ok]
    have hloopdefNext :
        extract_bulk_assign.TriVec.and_assign_loop iter1 self.len v1 self.unknowns
            other alg mask (some planes1) =
        loop (fun x => match x with
          | (iter2, v2, alg2, nu2) =>
              extract_bulk_assign.TriVec.and_assign_loop.body
                self.len self.unknowns other mask iter2 v2 alg2 nu2)
          (iter1, v1, alg, some planes1) := rfl
    rw [← hloopdefNext]
    exact hloopNext

end ExtractBulkFromAssign
