import ExtractBulkQueryWord

namespace ExtractBulkFromQuery

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

theorem query_word_eq_zero_of_getLsbD_false (w : Word64)
    (h : ∀ j, j < 64 → w.getLsbD j = false) : w = 0#64 := by
  apply BitVec.eq_of_getLsbD_eq
  intro j hj
  rw [h j hj]
  simp

theorem query_unknown_some_lane_eq_nat (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64) (hu : self.unknowns = some planes)
    (htail : (convQueryTriVec self).TailZero)
    (w : Nat) (hw : w < planes.val.length) (j : Fin 64) :
    (planes.val[w]).bv.getLsbD j.val =
      (convQueryTriVec self).toPacked.unknowns (w * 64 + j.val) := by
  let i := w * 64 + j.val
  have hcomm : i = 64 * w + j.val := by
    dsimp only [i]
    omega
  have hraw : (planes.val[w]).bv.getLsbD j.val =
      (convQueryTriVec self).unknownBit i := by
    unfold HeapVec.unknownBit HeapVec.optionBit
    dsimp only [convQueryTriVec]
    simp only [hu]
    change _ = heapBitAt (localWords planes.val) i
    rw [hcomm]
    rw [heapBitAt_mul_add (localWords planes.val) w j.val
      (by simpa [localWords] using hw) j.isLt]
    simp [localWords]
  by_cases hi : i < self.len.val
  · have htpu : (convQueryTriVec self).toPacked.unknowns i =
        (convQueryTriVec self).unknownBit i := by
      simp [HeapVec.toPacked, convQueryTriVec, hi]
    rw [hraw, htpu]
  · have hge : self.len.val ≤ i := Nat.le_of_not_lt hi
    have htpf : (convQueryTriVec self).toPacked.unknowns i = false := by
      simp [HeapVec.toPacked, convQueryTriVec, hi]
    have htailb : (convQueryTriVec self).unknownBit i = false := htail.2 i hge
    rw [hraw, htpf, htailb]

theorem query_isBinaryB_none (self : extract_bulk_query.TriVec)
    (hu : self.unknowns = none) :
    Packed.isBinaryB (convQueryTriVec self).toPacked = true := by
  rw [Packed.isBinaryB, List.all_eq_true]
  intro i hi
  have hilt : i < (convQueryTriVec self).toPacked.len := List.mem_range.mp hi
  have hilt' : i < (convQueryTriVec self).len := by
    simpa [convQueryTriVec, HeapVec.toPacked] using hilt
  have htp : (convQueryTriVec self).toPacked.unknowns i = false := by
    simp [HeapVec.toPacked, convQueryTriVec, hilt', HeapVec.unknownBit,
      HeapVec.optionBit, hu]
  simp [htp]

theorem query_isBinaryB_eq_all (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64) (hu : self.unknowns = some planes)
    (hinv : ReadLocalInv self) (htail : (convQueryTriVec self).TailZero) :
    Packed.isBinaryB (convQueryTriVec self).toPacked =
      (localWords planes.val).all (fun w => decide (w = 0#64)) := by
  have hlp : planes.val.length = self.ones.val.length := by
    have h := hinv.2.1
    rw [hu] at h
    exact h
  have hlen : (localWords planes.val).length = wordCount self.len.val := by
    simp [localWords, hlp, hinv.1]
  have hiff : Packed.isBinaryB (convQueryTriVec self).toPacked = true ↔
      (localWords planes.val).all (fun w => decide (w = 0#64)) = true := by
    constructor
    · intro hbin
      rw [List.all_eq_true]
      intro x hx
      obtain ⟨w, hw, rfl⟩ := List.mem_iff_getElem.mp hx
      have hw' : w < planes.val.length := by simpa [localWords] using hw
      have hword : (localWords planes.val)[w] = 0#64 := by
        apply query_word_eq_zero_of_getLsbD_false
        intro j hj
        have hlocal : (localWords planes.val)[w] = (planes.val[w]).bv := by
          simp [localWords]
        have hbit := query_unknown_some_lane_eq_nat self planes hu htail w hw' ⟨j, hj⟩
        have hbList : (List.range (convQueryTriVec self).toPacked.len).all
            (fun i => !(convQueryTriVec self).toPacked.unknowns i) = true := by
          simpa [Packed.isBinaryB] using hbin
        by_cases hilt : w * 64 + j < self.len.val
        · have hmem : w * 64 + j ∈ List.range (convQueryTriVec self).toPacked.len := by
            simp [List.mem_range, convQueryTriVec, HeapVec.toPacked, hilt]
          have hb' := List.all_eq_true.mp hbList (w * 64 + j) hmem
          have htpfalse : (convQueryTriVec self).toPacked.unknowns (w * 64 + j) = false := by
            simpa using hb'
          rw [hlocal]
          rw [hbit, htpfalse]
        · have htpfalse : (convQueryTriVec self).toPacked.unknowns (w * 64 + j) = false := by
            simp [HeapVec.toPacked, convQueryTriVec, hilt]
          rw [hlocal]
          rw [hbit, htpfalse]
      have hzero : (localWords planes.val)[w] = (0#64) := hword
      rw [hzero]
      simp
    · intro hall
      rw [Packed.isBinaryB, List.all_eq_true]
      intro i hi
      have hilt : i < self.len.val := by
        simpa [convQueryTriVec, HeapVec.toPacked] using List.mem_range.mp hi
      have hwlt : i / 64 < planes.val.length := by
        rw [hlp, hinv.1]
        exact div64_lt_wordCount hilt
      have hall_true : (localWords planes.val).all (fun w => decide (w = 0#64)) = true := hall
      have hwloc : i / 64 < (localWords planes.val).length := by
        simpa [localWords] using hwlt
      have hmemWord : (localWords planes.val)[i / 64] ∈ localWords planes.val :=
        List.getElem_mem hwloc
      have hdec := List.all_eq_true.mp hall_true ((localWords planes.val)[i / 64]) hmemWord
      have hzeroWord : (localWords planes.val)[i / 64] = 0#64 := of_decide_eq_true hdec
      have hzeroPlane : (planes.val[i / 64]).bv = 0#64 := by
        simpa [localWords] using hzeroWord
      have hjlt : i % 64 < 64 := Nat.mod_lt _ (by decide)
      have hbit := query_unknown_some_lane_eq_nat self planes hu htail (i / 64) hwlt ⟨i % 64, hjlt⟩
      have hileq : i / 64 * 64 + i % 64 = i := by
        have h := Nat.div_add_mod i 64
        omega
      have hrawfalse : (planes.val[i / 64]).bv.getLsbD (i % 64) = false := by
        rw [hzeroPlane]
        change (0#64).getLsbD (i % 64) = false
        simp
      have hfalse : (convQueryTriVec self).toPacked.unknowns i = false := by
        have hbit' := hbit
        rw [hileq] at hbit'
        rw [← hbit', hrawfalse]
      simp [hfalse]
  cases h1 : Packed.isBinaryB (convQueryTriVec self).toPacked <;>
    cases h2 : (localWords planes.val).all (fun w => decide (w = 0#64)) <;>
      simp_all

theorem is_binary_closure_call_once_eq (planes : alloc.vec.Vec Std.U64) :
    ∃ b : Bool,
      extract_bulk_query.TriVec.is_binary.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64Bool.call_once
          () planes = ok b ∧
      b = (localWords planes.val).all (fun w => decide (w = 0#64)) := by
  obtain ⟨b, hall, hbeq⟩ :=
    is_binary_closure_slice_all (alloc.vec.Vec.deref planes)
  refine ⟨b, ?_, ?_⟩
  · unfold extract_bulk_query.TriVec.is_binary.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64Bool.call_once
    dsimp only
    have hiter : core.slice.Slice.iter (alloc.vec.Vec.deref planes) =
        ok (queryIterZero (alloc.vec.Vec.deref planes)) := rfl
    rw [hiter]
    simp only [Std.bind_ok]
    rw [hall]
    simp only [Std.bind_ok]
    rfl
  · simpa [alloc.vec.Vec.deref] using hbeq

theorem is_binary_refines (self : extract_bulk_query.TriVec)
    (hinv : ReadLocalInv self) (htail : (convQueryTriVec self).TailZero) :
    ∃ b : Bool,
      extract_bulk_query.TriVec.is_binary self = ok b ∧
      b = Packed.isBinaryB (convQueryTriVec self).toPacked := by
  cases hu : self.unknowns with
  | none =>
      refine ⟨true, ?_, ?_⟩
      · unfold extract_bulk_query.TriVec.is_binary
        rw [query_option_as_ref_eq self.unknowns]
        simp only [hu, Std.bind_ok]
        unfold extract_bulk_query.core.option.Option.is_none_or extract_bulk_query.optionIsNoneOr
        rfl
      · exact (query_isBinaryB_none self hu).symm
  | some planes =>
      obtain ⟨b, hcall, hbeq⟩ := is_binary_closure_call_once_eq planes
      refine ⟨b, ?_, ?_⟩
      · unfold extract_bulk_query.TriVec.is_binary
        rw [query_option_as_ref_eq self.unknowns]
        simp only [hu, Std.bind_ok]
        unfold extract_bulk_query.core.option.Option.is_none_or extract_bulk_query.optionIsNoneOr
        change extract_bulk_query.TriVec.is_binary.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64Bool.call_once
          () planes = ok b
        exact hcall
      · rw [hbeq]
        exact (query_isBinaryB_eq_all self planes hu hinv htail).symm

theorem query_is_true_eq (t : extract_bulk_query.Ternary) :
    extract_bulk_query.Ternary.is_true t =
      ok (convQueryTernary t == Ternary.True) := by
  cases t <;> simp [extract_bulk_query.Ternary.is_true, convQueryTernary]

theorem bool_vec_push_ok (v : alloc.vec.Vec Bool) (x : Bool)
    (h : v.val.length < Usize.max) :
    ∃ v1 : alloc.vec.Vec Bool,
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

theorem query_boolList_length (self : extract_bulk_query.TriVec) :
    (Packed.boolList (convQueryTriVec self).toPacked).length = self.len.val := by
  simp [Packed.boolList, convQueryTriVec, HeapVec.toPacked]

theorem to_bools_loop_correct (self : extract_bulk_query.TriVec)
    (hinv : ReadLocalInv self) (htail : (convQueryTriVec self).TailZero) :
    ∀ (rem : Nat) (idx : Nat) (iter : core.ops.range.Range Usize)
      (out : alloc.vec.Vec Bool),
      iter.start.val = idx →
      iter.end.val = self.len.val →
      idx ≤ self.len.val →
      self.len.val - idx = rem →
      out.val = (Packed.boolList (convQueryTriVec self).toPacked).take idx →
      ∃ out1 : alloc.vec.Vec Bool,
        extract_bulk_query.TriVec.to_bools_loop iter self.len self.ones self.unknowns out =
          ok out1 ∧
        out1.val = Packed.boolList (convQueryTriVec self).toPacked := by
  intro rem
  induction rem with
  | zero =>
      intro idx iter out hsiter heiter hle hrem hout
      have hidx : idx = self.len.val := by omega
      have hnot : ¬ idx < self.len.val := by omega
      have hnext := range_next_none iter idx self.len.val hsiter heiter hnot
      have hbody : extract_bulk_query.TriVec.to_bools_loop.body
          self.len self.ones self.unknowns iter out =
          ok (ControlFlow.done out) := by
        unfold extract_bulk_query.TriVec.to_bools_loop.body
        rw [hnext]
        simp only [Std.bind_ok]
        rfl
      have hloop : extract_bulk_query.TriVec.to_bools_loop
          iter self.len self.ones self.unknowns out = ok out := by
        have hloopdef : extract_bulk_query.TriVec.to_bools_loop
            iter self.len self.ones self.unknowns out =
            loop (fun (iter1, out1) =>
              extract_bulk_query.TriVec.to_bools_loop.body
                self.len self.ones self.unknowns iter1 out1) (iter, out) := rfl
        rw [hloopdef, loop.eq_1]
        rw [show (match (iter, out) with
            | (iter1, out1) => extract_bulk_query.TriVec.to_bools_loop.body
                self.len self.ones self.unknowns iter1 out1) =
            extract_bulk_query.TriVec.to_bools_loop.body
              self.len self.ones self.unknowns iter out from rfl]
        rw [hbody]
        simp only [Std.bind_ok]
      refine ⟨out, hloop, ?_⟩
      rw [hout, hidx]
      exact List.take_of_length_le (by rw [query_boolList_length self])
  | succ rem ih =>
      intro idx iter out hsiter heiter hle hrem hout
      have hidx : idx < self.len.val := by omega
      have hmaxeq : Usize.max = 2 ^ UScalarTy.Usize.numBits - 1 := by
        rw [← UScalar.max_USize_eq, UScalar.max_def]
      have hmax : self.len.val ≤ Usize.max := by
        rw [hmaxeq]
        have h := self.len.bv.isLt
        change self.len.val < 2 ^ UScalarTy.Usize.numBits at h
        omega
      obtain ⟨hcount', hnext⟩ :=
        range_next_some iter idx self.len.val hsiter heiter hidx hmax
      let nextIter : core.ops.range.Range Usize :=
        { iter with start := Usize.ofNatCore (idx + 1) hcount' }
      obtain ⟨t, hget, hconv⟩ :=
        get_lt self iter.start hinv (by rw [hsiter]; exact hidx)
      obtain ⟨out1, hpush, hout1val⟩ :=
        bool_vec_push_ok out
          (convQueryTernary t == Ternary.True)
          (by
            have houtlen : out.val.length = idx := by
              rw [hout, List.length_take, query_boolList_length]
              rw [Nat.min_eq_left (by omega)]
            rw [houtlen]
            omega)
      have hbeq : (convQueryTernary t == Ternary.True) =
          ((convQueryTriVec self).toPacked.get idx == Ternary.True) := by
        rw [hconv, hsiter]
        rw [← HeapVec.toPacked_get (convQueryTriVec self) idx hidx]
      have hbody : extract_bulk_query.TriVec.to_bools_loop.body
          self.len self.ones self.unknowns iter out =
          ok (ControlFlow.cont (nextIter, out1)) := by
        unfold extract_bulk_query.TriVec.to_bools_loop.body
        rw [hnext]
        simp only [Std.bind_ok]
        change (do
          let t ← self.get iter.start
          let b ← extract_bulk_query.Ternary.is_true t
          let out2 ← out.push b
          ok (ControlFlow.cont (nextIter, out2))) =
          ok (ControlFlow.cont (nextIter, out1))
        rw [hget]
        simp only [Std.bind_ok]
        rw [query_is_true_eq]
        simp only [Std.bind_ok]
        rw [hpush]
        simp only [Std.bind_ok]
      have hloopNext := ih (idx + 1) nextIter out1
        (by
          dsimp only [nextIter]
          exact Usize.ofNatCore_val_eq hcount')
        (by dsimp only [nextIter]; exact heiter)
        (by omega)
        (by omega)
        (by
          have hboolidx : idx < (Packed.boolList (convQueryTriVec self).toPacked).length := by
            rw [query_boolList_length]
            exact hidx
          have hgetidx : (Packed.boolList (convQueryTriVec self).toPacked)[idx]'hboolidx =
              ((convQueryTriVec self).toPacked.get idx == Ternary.True) := by
            simp [Packed.boolList, List.getElem_ofFn]
          have htake := List.take_succ_eq_append_getElem (l :=
            Packed.boolList (convQueryTriVec self).toPacked) (i := idx) hboolidx
          rw [hout1val, hout, hbeq, ← hgetidx, htake])
      obtain ⟨out2, hloop2, hout2⟩ := hloopNext
      refine ⟨out2, ?_, hout2⟩
      have hloopdef : extract_bulk_query.TriVec.to_bools_loop
          iter self.len self.ones self.unknowns out =
          loop (fun (iter1, out1) =>
            extract_bulk_query.TriVec.to_bools_loop.body
              self.len self.ones self.unknowns iter1 out1) (iter, out) := rfl
      rw [hloopdef, loop.eq_1]
      rw [show (match (iter, out) with
          | (iter1, out1) => extract_bulk_query.TriVec.to_bools_loop.body
              self.len self.ones self.unknowns iter1 out1) =
          extract_bulk_query.TriVec.to_bools_loop.body
            self.len self.ones self.unknowns iter out from rfl]
      rw [hbody]
      simp only [Std.bind_ok]
      rw [← show extract_bulk_query.TriVec.to_bools_loop
          nextIter self.len self.ones self.unknowns out1 =
          loop (fun (iter1, out1) =>
            extract_bulk_query.TriVec.to_bools_loop.body
              self.len self.ones self.unknowns iter1 out1) (nextIter, out1) from rfl]
      exact hloop2

theorem to_bools_refines (self : extract_bulk_query.TriVec)
    (hinv : ReadLocalInv self) (htail : (convQueryTriVec self).TailZero) :
    ∃ out : Option (alloc.vec.Vec Bool),
      extract_bulk_query.TriVec.to_bools self = ok out ∧
      (match out with
        | none => Packed.toBools (convQueryTriVec self).toPacked = none
        | some v => Packed.toBools (convQueryTriVec self).toPacked = some v.val) := by
  obtain ⟨b, hbinrun, hbin_eq⟩ := is_binary_refines self hinv htail
  by_cases hb : b = true
  · have hbinB : Packed.isBinaryB (convQueryTriVec self).toPacked = true := by
      rw [← hbin_eq]
      exact hb
    have hloop := to_bools_loop_correct self hinv htail self.len.val 0
      { start := 0#usize, «end» := self.len }
      (alloc.vec.Vec.with_capacity Bool self.len)
      rfl rfl (Nat.zero_le _) (by omega) (by
        rw [with_capacity_val]
        rfl)
    obtain ⟨out1, hlooprun, hout1⟩ := hloop
    refine ⟨some out1, ?_, ?_⟩
    · unfold extract_bulk_query.TriVec.to_bools
      rw [hbinrun]
      simp only [Std.bind_ok]
      rw [if_pos hb]
      rw [hlooprun]
      simp only [Std.bind_ok]
    · dsimp only
      rw [Packed.toBools_some _ hbinB, hout1]
  · have hbf : b = false := by
      cases h : b <;> simp_all
    have hbinBf : Packed.isBinaryB (convQueryTriVec self).toPacked = false := by
      rw [← hbin_eq]
      exact hbf
    refine ⟨none, ?_, ?_⟩
    · unfold extract_bulk_query.TriVec.to_bools
      rw [hbinrun]
      simp only [Std.bind_ok]
      rw [if_neg hb]
    · dsimp only
      rw [Packed.toBools_none _ hbinBf]

end ExtractBulkFromQuery
