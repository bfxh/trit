import ExtractBulkSetHelpers

namespace ExtractBulkFromSet

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractBulkShared

theorem try_set_lt (self : extract_bulk_set.TriVec) (i : Usize)
    (value : extract_bulk_set.Ternary) (hlt : i.val < self.len.val)
    (hinv : SetLocalInv self) :
    ∃ self1 : extract_bulk_set.TriVec,
      extract_bulk_set.TriVec.try_set self i value =
        ok (core.result.Result.Ok (), self1) ∧
      convSetTriVec self1 = (convSetTriVec self).setAt i.val (convSetTernary value) := by
  obtain ⟨q, hdiv, hq0⟩ := div64_eq i
  have hqval : q.val = i.val / 64 := hq0
  obtain ⟨r, hrem, hr0⟩ := rem64_eq i
  have hrval : r.val = i.val % 64 := hr0
  have hrlt : r.val < 64 := by
    rw [hrval]
    exact Nat.mod_lt _ (by decide)
  have hshift := shift_one_eq r hrlt
  have hbitbv : (shiftedOne r).bv = WordBits.withBit i.val :=
    shiftedOne_bv_withBit r i hrval hrlt
  have hword_lt : q.val < self.ones.val.length := by
    rw [hinv.1, hqval]
    exact div64_lt_wordCount hlt
  have hcond : ¬ (i >= self.len) := by
    simp [UScalar.le_equiv, hlt]
  unfold extract_bulk_set.TriVec.try_set
  rw [if_neg hcond]
  rw [hdiv]
  simp only [Std.bind_ok]
  rw [hrem]
  simp only [Std.bind_ok]
  rw [hshift]
  simp only [Std.bind_ok]
  cases value with
  | False =>
      rw [show lift (~~~ shiftedOne r) = ok (~~~ shiftedOne r) from rfl]
      simp only [Std.bind_ok]
      let finalK : (alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64) × Bool) →
          Result ((core.result.Result Unit extract_bulk_set.TriVecError) × extract_bulk_set.TriVec) :=
        fun (v, o, cleared_last_unknown) =>
          if cleared_last_unknown then
            ok (core.result.Result.Ok (), { self with ones := v, unknowns := none })
          else ok (core.result.Result.Ok (), { self with ones := v, unknowns := o })
      let k : alloc.vec.Vec Std.U64 → Result (alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64) × Bool) :=
        fun v1 =>
          match self.unknowns with
          | none => ok (v1, none, false)
          | some planes => do
              let (i6, index_mut_back1) ←
                alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes q
              let i7 ← lift (i6 &&& (~~~ shiftedOne r))
              let planes1 := index_mut_back1 i7
              let s := alloc.vec.Vec.deref planes1
              let i8 ← core.slice.Slice.iter s
              let (cleared_last_unknown1, _) ←
                extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
                  extract_bulk_set.TriVec.try_set.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
                  i8 ()
              ok (v1, some planes1, cleared_last_unknown1)
      obtain ⟨v1, hv1, hrun⟩ :=
        vec_and_cont self.ones q (~~~ shiftedOne r) hword_lt k
      change ∃ self1 : extract_bulk_set.TriVec,
        (do
          let (v, o, cleared_last_unknown) ←
            (do
              let (i4, index_mut_back) ←
                alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) self.ones q
              let i5 ← lift (i4 &&& (~~~ shiftedOne r))
              k (index_mut_back i5))
          if cleared_last_unknown then
            ok (core.result.Result.Ok (), { self with ones := v, unknowns := none })
          else ok (core.result.Result.Ok (), { self with ones := v, unknowns := o })) =
          ok (core.result.Result.Ok (), self1) ∧
        convSetTriVec self1 = (convSetTriVec self).setAt i.val (convSetTernary extract_bulk_set.Ternary.False)
      rw [hrun]
      cases hu : self.unknowns with
      | none =>
          let self1 : extract_bulk_set.TriVec := { self with ones := v1, unknowns := none }
          refine ⟨self1, ?_, ?_⟩
          · dsimp only [k]
            rw [hu]
            simp [self1]
          · have hwordold : (self.ones.val[q.val]).bv =
                heapWordAt (localWords self.ones.val) q.val :=
              word_bv_eq_heapWordAt self.ones q hword_lt
            have hnewbv : (self.ones.val[q.val] &&& (~~~ shiftedOne r)).bv =
                heapWordAt (localWords self.ones.val) (i.val / 64) &&&
                  ~~~(WordBits.withBit i.val) := by
              calc
                (self.ones.val[q.val] &&& (~~~ shiftedOne r)).bv
                    = (self.ones.val[q.val]).bv &&& ~~~(shiftedOne r).bv := by
                      rw [UScalar.bv_and, UScalar.bv_not]
                _ = heapWordAt (localWords self.ones.val) q.val &&&
                      ~~~(shiftedOne r).bv :=
                      congrArg (fun z : Word64 => z &&& ~~~(shiftedOne r).bv) hwordold
                _ = heapWordAt (localWords self.ones.val) (i.val / 64) &&&
                      ~~~(WordBits.withBit i.val) := by
                      rw [hqval, hbitbv]
            have hset : localWords v1.val =
                (localWords self.ones.val).set (i.val / 64)
                  (heapWordAt (localWords self.ones.val) (i.val / 64) &&&
                    ~~~(WordBits.withBit i.val)) := by
              calc
                localWords v1.val =
                    localWords (self.ones.val.set q.val
                      (self.ones.val[q.val] &&& (~~~ shiftedOne r))) := by rw [hv1]
                _ = (localWords self.ones.val).set q.val
                      ((self.ones.val[q.val] &&& (~~~ shiftedOne r)).bv) := by
                      dsimp only [localWords]
                      rw [List.map_set]
                _ = (localWords self.ones.val).set (i.val / 64)
                      (heapWordAt (localWords self.ones.val) (i.val / 64) &&&
                        ~~~(WordBits.withBit i.val)) := by
                      have hnewbv_q : ((self.ones.val[i.val / 64]) &&& (~~~ shiftedOne r)).bv =
                          heapWordAt (localWords self.ones.val) (i.val / 64) &&&
                            ~~~(WordBits.withBit i.val) := by
                        simpa [hqval] using hnewbv
                      simp only [hqval, hnewbv_q]
            simp [convSetTriVec, convSetTernary, self1, hu, HeapVec.setAt, HeapVec.clearUnknowns,
              HeapVec.normalizeUnknowns, HeapVec.allZero, hset]
      | some planes =>
          have hplanes_len : planes.val.length = self.ones.val.length := by
            have h2 := hinv.2
            rw [hu] at h2
            exact h2
          have hword_planes : q.val < planes.val.length := by
            rw [hplanes_len]
            exact hword_lt
          have hnotbitbv : (~~~ shiftedOne r).bv = ~~~(WordBits.withBit i.val) := by
            change (~~~ (shiftedOne r).bv) = ~~~(WordBits.withBit i.val)
            exact congrArg (fun z : Word64 => ~~~z) hbitbv
          let k3 : alloc.vec.Vec Std.U64 → Bool →
              Result (alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64) × Bool) :=
            fun planes1 cleared => ok (v1, some planes1, cleared)
          obtain ⟨planes1, b, hplanes1val, hb_all, hrun2⟩ :=
            try_set_clear_cont
              extract_bulk_set.TriVec.try_set.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
              () (fun s => sliceIterAllModel_closure s ())
              planes q (~~~ shiftedOne r) hword_planes k3
          dsimp only [k]
          rw [hu]
          change ∃ self1 : extract_bulk_set.TriVec,
            (do
              let (v, o, cleared_last_unknown) ←
                (do
                  let (i6, index_mut_back1) ←
                    alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes q
                  let i7 ← lift (i6 &&& (~~~ shiftedOne r))
                  let planes1 := index_mut_back1 i7
                  let s := alloc.vec.Vec.deref planes1
                  let i8 ← core.slice.Slice.iter s
                  let (cleared, _) ←
                    extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
                      extract_bulk_set.TriVec.try_set.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool i8 ()
                  k3 planes1 cleared)
              if cleared_last_unknown then
                ok (core.result.Result.Ok (), { self with ones := v, unknowns := none })
              else ok (core.result.Result.Ok (), { self with ones := v, unknowns := o })) =
              ok (core.result.Result.Ok (), self1) ∧
            convSetTriVec self1 = (convSetTriVec self).setAt i.val
              (convSetTernary extract_bulk_set.Ternary.False)
          rw [hrun2]
          dsimp only [k3]
          simp only [Std.bind_ok]
          change ∃ self1 : extract_bulk_set.TriVec,
            (if b then
              ok (core.result.Result.Ok (), { self with ones := v1, unknowns := none })
            else
              ok (core.result.Result.Ok (), { self with ones := v1, unknowns := some planes1 })) =
              ok (core.result.Result.Ok (), self1) ∧
            convSetTriVec self1 = (convSetTriVec self).setAt i.val
              (convSetTernary extract_bulk_set.Ternary.False)
          have hset_ones : localWords v1.val =
              (localWords self.ones.val).set (i.val / 64)
                (heapWordAt (localWords self.ones.val) (i.val / 64) &&&
                  ~~~(WordBits.withBit i.val)) :=
            localWords_set_and_conv self.ones q i (~~~ shiftedOne r) hword_lt hqval hnotbitbv v1 hv1
          have hset_planes : localWords planes1.val =
              (localWords planes.val).set (i.val / 64)
                (heapWordAt (localWords planes.val) (i.val / 64) &&&
                  ~~~(WordBits.withBit i.val)) :=
            localWords_set_and_conv planes q i (~~~ shiftedOne r) hword_planes hqval
              hnotbitbv planes1 hplanes1val
          cases b with
          | true =>
              have hball : (localWords planes1.val).all (fun w => decide (w = 0#64)) = true :=
                hb_all.symm
              have hball_set : ((localWords planes.val).set (i.val / 64)
                  (heapWordAt (localWords planes.val) (i.val / 64) &&&
                    ~~~(WordBits.withBit i.val))).all (fun w => decide (w = 0#64)) = true := by
                rwa [← hset_planes]
              let self1 : extract_bulk_set.TriVec := { self with ones := v1, unknowns := none }
              refine ⟨self1, ?_, ?_⟩
              · simp [self1]
              · simp [convSetTriVec, convSetTernary, self1, hu, HeapVec.setAt,
                  HeapVec.clearUnknowns, HeapVec.normalizeUnknowns, HeapVec.allZero,
                  hset_ones, hset_planes, hball_set]
          | false =>
              have hball : (localWords planes1.val).all (fun w => decide (w = 0#64)) = false :=
                hb_all.symm
              have hball_set : ((localWords planes.val).set (i.val / 64)
                  (heapWordAt (localWords planes.val) (i.val / 64) &&&
                    ~~~(WordBits.withBit i.val))).all (fun w => decide (w = 0#64)) = false := by
                rwa [← hset_planes]
              let self1 : extract_bulk_set.TriVec :=
                { self with ones := v1, unknowns := some planes1 }
              refine ⟨self1, ?_, ?_⟩
              · simp [self1]
              · simp [convSetTriVec, convSetTernary, self1, hu, HeapVec.setAt,
                  HeapVec.clearUnknowns, HeapVec.normalizeUnknowns, HeapVec.allZero,
                  hset_ones, hset_planes, hball_set]
  | True =>
      let kTrue : alloc.vec.Vec Std.U64 → Result (alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64) × Bool) :=
        fun v1 =>
          match self.unknowns with
          | none => ok (v1, none, false)
          | some planes => do
              let i4 ← lift (~~~ shiftedOne r)
              let (i5, index_mut_back1) ←
                alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes q
              let i6 ← lift (i5 &&& i4)
              let planes1 := index_mut_back1 i6
              let s := alloc.vec.Vec.deref planes1
              let i8 ← core.slice.Slice.iter s
              let (cleared_last_unknown1, _) ←
                extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
                  extract_bulk_set.TriVec.try_set.closure_1.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
                  i8 ()
              ok (v1, some planes1, cleared_last_unknown1)
      obtain ⟨v1, hv1, hrun⟩ :=
        vec_or_cont self.ones q (shiftedOne r) hword_lt kTrue
      change ∃ self1 : extract_bulk_set.TriVec,
        (do
          let (v, o, cleared_last_unknown) ←
            (do
              let (i2, index_mut_back) ←
                alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) self.ones q
              let i3 ← lift (i2 ||| shiftedOne r)
              kTrue (index_mut_back i3))
          if cleared_last_unknown then
            ok (core.result.Result.Ok (), { self with ones := v, unknowns := none })
          else ok (core.result.Result.Ok (), { self with ones := v, unknowns := o })) =
          ok (core.result.Result.Ok (), self1) ∧
        convSetTriVec self1 = (convSetTriVec self).setAt i.val (convSetTernary extract_bulk_set.Ternary.True)
      rw [hrun]
      have hset_ones_or : localWords v1.val =
          (localWords self.ones.val).set (i.val / 64)
            (heapWordAt (localWords self.ones.val) (i.val / 64) ||| WordBits.withBit i.val) :=
        localWords_set_or_conv self.ones q i (shiftedOne r) hword_lt hqval hbitbv v1 hv1
      cases hu : self.unknowns with
      | none =>
          let self1 : extract_bulk_set.TriVec := { self with ones := v1, unknowns := none }
          refine ⟨self1, ?_, ?_⟩
          · dsimp only [kTrue]
            rw [hu]
            simp [self1]
          · simp [convSetTriVec, convSetTernary, self1, hu, HeapVec.setAt,
              HeapVec.clearUnknowns, hset_ones_or]
      | some planes =>
          have hplanes_len : planes.val.length = self.ones.val.length := by
            have h2 := hinv.2
            rw [hu] at h2
            exact h2
          have hword_planes : q.val < planes.val.length := by
            rw [hplanes_len]
            exact hword_lt
          have hnotbitbv : (~~~ shiftedOne r).bv = ~~~(WordBits.withBit i.val) := by
            change (~~~ (shiftedOne r).bv) = ~~~(WordBits.withBit i.val)
            exact congrArg (fun z : Word64 => ~~~z) hbitbv
          let k3 : alloc.vec.Vec Std.U64 → Bool →
              Result (alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64) × Bool) :=
            fun planes1 cleared => ok (v1, some planes1, cleared)
          obtain ⟨planes1, b, hplanes1val, hb_all, hrun2⟩ :=
            try_set_clear_cont
              extract_bulk_set.TriVec.try_set.closure_1.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
              () (fun s => sliceIterAllModel_closure1 s ())
              planes q (~~~ shiftedOne r) hword_planes k3
          dsimp only [kTrue]
          rw [hu]
          rw [show lift (~~~ shiftedOne r) = ok (~~~ shiftedOne r) from rfl]
          simp only [Std.bind_ok]
          change ∃ self1 : extract_bulk_set.TriVec,
            (do
              let (v, o, cleared_last_unknown) ←
                (do
                  let (i6, index_mut_back1) ←
                    alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes q
                  let i7 ← lift (i6 &&& (~~~ shiftedOne r))
                  let planes1 := index_mut_back1 i7
                  let s := alloc.vec.Vec.deref planes1
                  let i8 ← core.slice.Slice.iter s
                  let (cleared, _) ←
                    extract_bulk_set.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
                      extract_bulk_set.TriVec.try_set.closure_1.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool i8 ()
                  k3 planes1 cleared)
              if cleared_last_unknown then
                ok (core.result.Result.Ok (), { self with ones := v, unknowns := none })
              else ok (core.result.Result.Ok (), { self with ones := v, unknowns := o })) =
              ok (core.result.Result.Ok (), self1) ∧
            convSetTriVec self1 = (convSetTriVec self).setAt i.val
              (convSetTernary extract_bulk_set.Ternary.True)
          rw [hrun2]
          dsimp only [k3]
          simp only [Std.bind_ok]
          change ∃ self1 : extract_bulk_set.TriVec,
            (if b then
              ok (core.result.Result.Ok (), { self with ones := v1, unknowns := none })
            else
              ok (core.result.Result.Ok (), { self with ones := v1, unknowns := some planes1 })) =
              ok (core.result.Result.Ok (), self1) ∧
            convSetTriVec self1 = (convSetTriVec self).setAt i.val
              (convSetTernary extract_bulk_set.Ternary.True)
          have hset_planes : localWords planes1.val =
              (localWords planes.val).set (i.val / 64)
                (heapWordAt (localWords planes.val) (i.val / 64) &&&
                  ~~~(WordBits.withBit i.val)) :=
            localWords_set_and_conv planes q i (~~~ shiftedOne r) hword_planes hqval
              hnotbitbv planes1 hplanes1val
          cases b with
          | true =>
              have hball : (localWords planes1.val).all (fun w => decide (w = 0#64)) = true :=
                hb_all.symm
              have hball_set : ((localWords planes.val).set (i.val / 64)
                  (heapWordAt (localWords planes.val) (i.val / 64) &&&
                    ~~~(WordBits.withBit i.val))).all (fun w => decide (w = 0#64)) = true := by
                rwa [← hset_planes]
              let self1 : extract_bulk_set.TriVec := { self with ones := v1, unknowns := none }
              refine ⟨self1, ?_, ?_⟩
              · simp [self1]
              · simp [convSetTriVec, convSetTernary, self1, hu, HeapVec.setAt,
                  HeapVec.clearUnknowns, HeapVec.normalizeUnknowns, HeapVec.allZero,
                  hset_ones_or, hset_planes, hball_set]
          | false =>
              have hball : (localWords planes1.val).all (fun w => decide (w = 0#64)) = false :=
                hb_all.symm
              have hball_set : ((localWords planes.val).set (i.val / 64)
                  (heapWordAt (localWords planes.val) (i.val / 64) &&&
                    ~~~(WordBits.withBit i.val))).all (fun w => decide (w = 0#64)) = false := by
                rwa [← hset_planes]
              let self1 : extract_bulk_set.TriVec :=
                { self with ones := v1, unknowns := some planes1 }
              refine ⟨self1, ?_, ?_⟩
              · simp [self1]
              · simp [convSetTriVec, convSetTernary, self1, hu, HeapVec.setAt,
                  HeapVec.clearUnknowns, HeapVec.normalizeUnknowns, HeapVec.allZero,
                  hset_ones_or, hset_planes, hball_set]
  | Unknown =>
      let k3 : alloc.vec.Vec Std.U64 → Option (alloc.vec.Vec Std.U64) →
          Result (alloc.vec.Vec Std.U64 × Option (alloc.vec.Vec Std.U64) × Bool) :=
        fun ones1 o1 => ok (ones1, o1, false)
      have hnotbitbv : (~~~ shiftedOne r).bv = ~~~(WordBits.withBit i.val) := by
        change (~~~ (shiftedOne r).bv) = ~~~(WordBits.withBit i.val)
        exact congrArg (fun z : Word64 => ~~~z) hbitbv
      cases hu : self.unknowns with
      | none =>
          obtain ⟨v0, hgetor, hv0rep⟩ := try_set_get_or_insert_none self.ones
          have hword_v0 : q.val < v0.val.length := by
            rw [hv0rep, List.length_replicate]
            exact hword_lt
          obtain ⟨ones1, planes1, hones1val, hplanes1val, hrun2⟩ :=
            try_set_unknown_cont self.ones v0 q r hword_lt hword_v0 k3
          have hones1_conv : localWords ones1.val =
              (localWords self.ones.val).set (i.val / 64)
                (heapWordAt (localWords self.ones.val) (i.val / 64) &&&
                  ~~~(WordBits.withBit i.val)) :=
            localWords_set_and_conv self.ones q i (~~~ shiftedOne r) hword_lt hqval
              hnotbitbv ones1 hones1val
          have hbase : localWords v0.val = (convSetTriVec self).ensureUnknowns := by
            rw [hv0rep, localWords_replicate_zero]
            simp [convSetTriVec, HeapVec.ensureUnknowns, hu, localWords]
          have hplanes1_conv : localWords planes1.val =
              (convSetTriVec self).ensureUnknowns.set (i.val / 64)
                (heapWordAt (convSetTriVec self).ensureUnknowns (i.val / 64) |||
                  WordBits.withBit i.val) := by
            have h := localWords_set_or_conv v0 q i (shiftedOne r) hword_v0 hqval
              hbitbv planes1 hplanes1val
            simpa [hbase] using h
          rw [show extract_bulk_set.core.option.Option.get_or_insert_with
                extract_bulk_set.TriVec.try_set.closure_2.Insts.CoreOpsFunctionFnOnceTupleVecU64
                none self.ones = ok (v0, fun x' => some x') from hgetor]
          simp only [Std.bind_ok]
          change ∃ self1 : extract_bulk_set.TriVec,
            (do
              let (v, o, cleared_last_unknown) ←
                (do
                  let (i2, index_mut_back) ←
                    alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) v0 q
                  let i3 ← lift (i2 ||| shiftedOne r)
                  let i4 ← lift (~~~ shiftedOne r)
                  let (i5, index_mut_back1) ←
                    alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) self.ones q
                  let i6 ← lift (i5 &&& i4)
                  k3 (index_mut_back1 i6) (some (index_mut_back i3)))
              if cleared_last_unknown then
                ok (core.result.Result.Ok (), { self with ones := v, unknowns := none })
              else ok (core.result.Result.Ok (), { self with ones := v, unknowns := o })) =
              ok (core.result.Result.Ok (), self1) ∧
            convSetTriVec self1 = (convSetTriVec self).setAt i.val
              (convSetTernary extract_bulk_set.Ternary.Unknown)
          rw [hrun2]
          dsimp only [k3]
          simp only [Std.bind_ok]
          change ∃ self1 : extract_bulk_set.TriVec,
            (do
              let (v, o, cleared_last_unknown) := (ones1, some planes1, false)
              if cleared_last_unknown then
                ok (core.result.Result.Ok (), { self with ones := v, unknowns := none })
              else ok (core.result.Result.Ok (), { self with ones := v, unknowns := o })) =
              ok (core.result.Result.Ok (), self1) ∧
            convSetTriVec self1 = (convSetTriVec self).setAt i.val
              (convSetTernary extract_bulk_set.Ternary.Unknown)
          let self1 : extract_bulk_set.TriVec :=
            { self with ones := ones1, unknowns := some planes1 }
          refine ⟨self1, ?_, ?_⟩
          · simp [self1]
          · simp [convSetTriVec, convSetTernary, self1, hu, HeapVec.setAt,
              HeapVec.ensureUnknowns, hones1_conv, hplanes1_conv]
      | some planes =>
          have hplanes_len : planes.val.length = self.ones.val.length := by
            have h2 := hinv.2
            rw [hu] at h2
            exact h2
          have hword_planes : q.val < planes.val.length := by
            rw [hplanes_len]
            exact hword_lt
          have hgetor := try_set_get_or_insert_some planes self.ones
          obtain ⟨ones1, planes1, hones1val, hplanes1val, hrun2⟩ :=
            try_set_unknown_cont self.ones planes q r hword_lt hword_planes k3
          have hones1_conv : localWords ones1.val =
              (localWords self.ones.val).set (i.val / 64)
                (heapWordAt (localWords self.ones.val) (i.val / 64) &&&
                  ~~~(WordBits.withBit i.val)) :=
            localWords_set_and_conv self.ones q i (~~~ shiftedOne r) hword_lt hqval
              hnotbitbv ones1 hones1val
          have hplanes1_conv : localWords planes1.val =
              (convSetTriVec self).ensureUnknowns.set (i.val / 64)
                (heapWordAt (convSetTriVec self).ensureUnknowns (i.val / 64) |||
                  WordBits.withBit i.val) := by
            have h := localWords_set_or_conv planes q i (shiftedOne r) hword_planes hqval
              hbitbv planes1 hplanes1val
            simpa [convSetTriVec, HeapVec.ensureUnknowns, hu] using h
          rw [show extract_bulk_set.core.option.Option.get_or_insert_with
                extract_bulk_set.TriVec.try_set.closure_2.Insts.CoreOpsFunctionFnOnceTupleVecU64
                (some planes) self.ones = ok (planes, fun x' => some x') from hgetor]
          simp only [Std.bind_ok]
          change ∃ self1 : extract_bulk_set.TriVec,
            (do
              let (v, o, cleared_last_unknown) ←
                (do
                  let (i2, index_mut_back) ←
                    alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) planes q
                  let i3 ← lift (i2 ||| shiftedOne r)
                  let i4 ← lift (~~~ shiftedOne r)
                  let (i5, index_mut_back1) ←
                    alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) self.ones q
                  let i6 ← lift (i5 &&& i4)
                  k3 (index_mut_back1 i6) (some (index_mut_back i3)))
              if cleared_last_unknown then
                ok (core.result.Result.Ok (), { self with ones := v, unknowns := none })
              else ok (core.result.Result.Ok (), { self with ones := v, unknowns := o })) =
              ok (core.result.Result.Ok (), self1) ∧
            convSetTriVec self1 = (convSetTriVec self).setAt i.val
              (convSetTernary extract_bulk_set.Ternary.Unknown)
          rw [hrun2]
          dsimp only [k3]
          simp only [Std.bind_ok]
          change ∃ self1 : extract_bulk_set.TriVec,
            (do
              let (v, o, cleared_last_unknown) := (ones1, some planes1, false)
              if cleared_last_unknown then
                ok (core.result.Result.Ok (), { self with ones := v, unknowns := none })
              else ok (core.result.Result.Ok (), { self with ones := v, unknowns := o })) =
              ok (core.result.Result.Ok (), self1) ∧
            convSetTriVec self1 = (convSetTriVec self).setAt i.val
              (convSetTernary extract_bulk_set.Ternary.Unknown)
          let self1 : extract_bulk_set.TriVec :=
            { self with ones := ones1, unknowns := some planes1 }
          refine ⟨self1, ?_, ?_⟩
          · simp [self1]
          · simp [convSetTriVec, convSetTernary, self1, hu, HeapVec.setAt,
              HeapVec.ensureUnknowns, hones1_conv, hplanes1_conv]



theorem set_closure_call_once_panic (e : extract_bulk_set.TriVecError) :
    extract_bulk_set.TriVec.set.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTuple.call_once
      () e = fail .panic := by
  unfold extract_bulk_set.TriVec.set.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTuple.call_once
  simp [core.fmt.rt.Argument.new_display, core.fmt.Arguments.new]
  change Std.bind (ok ()) (fun _ : Unit =>
    Std.bind (ok ()) (fun _ : Unit => fail .panic)) = fail .panic
  rw [Std.bind_ok, Std.bind_ok]

theorem set_unwrap_ok (f : extract_bulk_set.TriVec.set.closure) :
    extract_bulk_set.core.result.Result.unwrap_or_else
      extract_bulk_set.TriVec.set.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTuple
      (core.result.Result.Ok ()) f = ok () := by
  unfold extract_bulk_set.core.result.Result.unwrap_or_else
  unfold extract_bulk_set.resultUnwrapOrElse
  rfl

theorem set_unwrap_err (e : extract_bulk_set.TriVecError)
    (f : extract_bulk_set.TriVec.set.closure) :
    extract_bulk_set.core.result.Result.unwrap_or_else
      extract_bulk_set.TriVec.set.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTuple
      (core.result.Result.Err e) f =
      extract_bulk_set.TriVec.set.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTuple.call_once f e := by
  unfold extract_bulk_set.core.result.Result.unwrap_or_else
  unfold extract_bulk_set.resultUnwrapOrElse
  rfl

theorem try_set_refines (self : extract_bulk_set.TriVec) (i : Usize)
    (value : extract_bulk_set.Ternary) (hinv : SetLocalInv self) :
    ∃ (r : core.result.Result Unit extract_bulk_set.TriVecError)
      (self1 : extract_bulk_set.TriVec),
      extract_bulk_set.TriVec.try_set self i value = ok (r, self1) ∧
      match r with
      | .Ok () =>
          i.val < self.len.val ∧
          convSetTriVec self1 = (convSetTriVec self).setAt i.val (convSetTernary value) ∧
          (convSetTriVec self).trySet i.val (convSetTernary value) =
            some (convSetTriVec self1) ∧
          mutTrySet i.val (convSetTernary value) (convSetTriVec self) =
            .ok (convSetTriVec self1)
      | .Err e =>
          self.len.val ≤ i.val ∧
          convSetTriVec self1 = convSetTriVec self ∧
          convSetError e = .indexOutOfRange i.val self.len.val ∧
          (convSetTriVec self).trySet i.val (convSetTernary value) = none ∧
          mutTrySet i.val (convSetTernary value) (convSetTriVec self) =
            .fail (convSetTriVec self) := by
  by_cases hlt : i.val < self.len.val
  · obtain ⟨self1, hrun, hconv⟩ := try_set_lt self i value hlt hinv
    refine ⟨core.result.Result.Ok (), self1, hrun, ?_⟩
    refine ⟨hlt, hconv, ?_, ?_⟩
    · rw [HeapVec.trySet_of_lt (convSetTriVec self) i.val (convSetTernary value) hlt, hconv]
    · rw [mutTrySet_ok (convSetTriVec self) i.val (convSetTernary value) hlt, hconv]
  · have hge : self.len.val ≤ i.val := by omega
    have hcond : i >= self.len := by
      simp [UScalar.le_equiv, hge]
    have hrun : extract_bulk_set.TriVec.try_set self i value =
        ok (core.result.Result.Err
          (extract_bulk_set.TriVecError.IndexOutOfRange i self.len), self) := by
      unfold extract_bulk_set.TriVec.try_set
      simp [hcond]
    refine ⟨core.result.Result.Err
      (extract_bulk_set.TriVecError.IndexOutOfRange i self.len), self, hrun, ?_⟩
    refine ⟨hge, rfl, rfl, ?_, ?_⟩
    · rw [HeapVec.trySet_of_ge (convSetTriVec self) i.val (convSetTernary value)
        (by simpa [convSetTriVec] using hge)]
    · rw [mutTrySet_fail (convSetTriVec self) i.val (convSetTernary value)
        (by simpa [convSetTriVec] using hlt)]

theorem set_refines_lt (self : extract_bulk_set.TriVec) (i : Usize)
    (value : extract_bulk_set.Ternary) (hlt : i.val < self.len.val)
    (hinv : SetLocalInv self) :
    ∃ self1 : extract_bulk_set.TriVec,
      extract_bulk_set.TriVec.set self i value = ok self1 ∧
      convSetTriVec self1 = (convSetTriVec self).setAt i.val (convSetTernary value) ∧
      mutSet i.val (convSetTernary value) (convSetTriVec self) =
        .ok (convSetTriVec self1) := by
  obtain ⟨r, self1, hrun, hres⟩ := try_set_refines self i value hinv
  cases r with
  | Ok u =>
      cases u
      obtain ⟨_, hconv, _, _⟩ := hres
      refine ⟨self1, ?_, hconv, ?_⟩
      · unfold extract_bulk_set.TriVec.set
        rw [hrun]
        simp only [Std.bind_ok]
        change Std.bind
          (extract_bulk_set.core.result.Result.unwrap_or_else
            extract_bulk_set.TriVec.set.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTuple
            (core.result.Result.Ok ()) ())
          (fun _ : Unit => ok self1) = ok self1
        rw [set_unwrap_ok]
        simp only [Std.bind_ok]
      · rw [mutSet_ok (convSetTriVec self) i.val (convSetTernary value) hlt, hconv]
  | Err e =>
      have hge := hres.1
      omega

theorem set_refines_ge (self : extract_bulk_set.TriVec) (i : Usize)
    (value : extract_bulk_set.Ternary) (hge : self.len.val ≤ i.val) :
    extract_bulk_set.TriVec.set self i value = fail .panic ∧
    mutSet i.val (convSetTernary value) (convSetTriVec self) =
      .panicked (convSetTriVec self) (.indexOutOfRange i.val self.len.val) := by
  have hcond : i >= self.len := by
    simp [UScalar.le_equiv, hge]
  have hrun : extract_bulk_set.TriVec.try_set self i value =
      ok (core.result.Result.Err
        (extract_bulk_set.TriVecError.IndexOutOfRange i self.len), self) := by
    unfold extract_bulk_set.TriVec.try_set
    simp [hcond]
  constructor
  · unfold extract_bulk_set.TriVec.set
    rw [hrun]
    simp only [Std.bind_ok]
    change Std.bind
      (extract_bulk_set.core.result.Result.unwrap_or_else
        extract_bulk_set.TriVec.set.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTuple
        (core.result.Result.Err (extract_bulk_set.TriVecError.IndexOutOfRange i self.len)) ())
      (fun _ : Unit => ok self) = fail .panic
    rw [set_unwrap_err]
    rw [set_closure_call_once_panic]
    rw [bind_fail]
  · rw [mutSet_panicked (convSetTriVec self) i.val (convSetTernary value)
      (by
        simp only [convSetTriVec]
        omega)]
    simp [convSetTriVec]

end ExtractBulkFromSet
