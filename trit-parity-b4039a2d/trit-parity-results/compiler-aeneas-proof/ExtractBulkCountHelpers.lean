import ExtractBulkCountConcrete
import ExtractBulkShared

namespace ExtractBulkFromCount

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

def convCountTriVec (x : extract_bulk_count.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

theorem count_option_as_ref_eq {T : Type _} (o : Option T) :
    extract_bulk_count.core.option.Option.as_ref o = ok o := by
  unfold extract_bulk_count.core.option.Option.as_ref extract_bulk_count.optionAsRef
  rfl

theorem usize_eq_zero_decide (u : Usize) :
    decide (u = 0#usize) = decide (u.val = 0) := by
  by_cases h : u.val = 0
  · have hu : u = 0#usize := by
      apply UScalar.eq_of_val_eq
      change u.val = (0#usize).val
      rw [h]
      rfl
    simp [h, hu]
  · have hu : u ≠ 0#usize := by
      intro heq
      apply h
      rw [heq]
      rfl
    simp [h, hu]

theorem count_ones_ok (x : Std.U64) :
    ∃ c : Std.U32,
      extract_bulk_count.core.num.U64.count_ones x = ok c ∧
      c.val = WordBits.countOnes x.bv := by
  let pc := extract_bulk_count.popcount64 x
  have hpc_le : pc ≤ 64 := extract_bulk_count.popcount64_le x
  have hpc : pc < 2 ^ UScalarTy.U32.numBits := by
    rw [UScalarTy.U32_numBits_eq]
    dsimp only [pc]
    norm_num
    omega
  refine ⟨U32.ofNatCore pc hpc, ?_, ?_⟩
  · unfold extract_bulk_count.core.num.U64.count_ones
    rfl
  · rw [U32.ofNatCore_val_eq]
    dsimp only [pc, extract_bulk_count.popcount64, WordBits.countOnes]

def suffixSum (ws : List Word64) (i : Nat) : Nat :=
  ((ws.drop i).map WordBits.countOnes).sum

theorem suffixSum_ge (ws : List Word64) {i : Nat} (hi : ws.length ≤ i) :
    suffixSum ws i = 0 := by
  unfold suffixSum
  rw [List.drop_eq_nil_of_le hi]
  rfl

theorem suffixSum_step (ws : List Word64) {i : Nat} (hi : i < ws.length) :
    suffixSum ws i = WordBits.countOnes ws[i] + suffixSum ws (i + 1) := by
  unfold suffixSum
  rw [List.map_drop]
  have hlt : i < (List.map WordBits.countOnes ws).length := by simpa using hi
  rw [List.drop_eq_getElem_cons hlt]
  simp [List.getElem_map, List.sum_cons]

theorem suffixSum_localWords_step (ws : List Std.U64) {i : Nat} (hi : i < ws.length) :
    suffixSum (localWords ws) i =
      WordBits.countOnes (ws[i]).bv + suffixSum (localWords ws) (i + 1) := by
  have hlen : (localWords ws).length = ws.length := by simp [localWords]
  have hlt : i < (localWords ws).length := by simpa [hlen] using hi
  rw [suffixSum_step (localWords ws) hlt]
  have hget : (localWords ws)[i]'hlt = (ws[i]).bv := by
    simp [localWords]
  rw [hget]

theorem sumCountOnes_cons (w : Word64) (ws : WordVec) :
    WordBits.sumCountOnes (w :: ws) =
      WordBits.countOnes w + WordBits.sumCountOnes ws := by
  unfold WordBits.sumCountOnes
  rw [List.length_cons, List.range_succ_eq_map]
  simp [List.getD_cons_succ, List.map_map, Function.comp_def, List.sum_cons]

theorem sumCountOnes_eq_map_sum (ws : WordVec) :
    WordBits.sumCountOnes ws = (ws.map WordBits.countOnes).sum := by
  induction ws with
  | nil => rfl
  | cons w ws ih =>
      rw [sumCountOnes_cons, ih]
      rfl

theorem sumCountOnes_localWords_eq_suffix_zero (ws : List Std.U64) :
    WordBits.sumCountOnes (localWords ws) = suffixSum (localWords ws) 0 := by
  rw [sumCountOnes_eq_map_sum]
  unfold suffixSum
  simp

theorem sumCountOnes_le (ws : WordVec) :
    WordBits.sumCountOnes ws ≤ 64 * ws.length := by
  induction ws with
  | nil => simp [WordBits.sumCountOnes]
  | cons w ws ih =>
      rw [sumCountOnes_cons]
      have hw := WordBits.countOnes_le_64 w
      simp only [List.length_cons]
      omega

theorem wordCount_mul_le_add (len : Nat) :
    wordCount len * 64 ≤ len + 63 := by
  unfold wordCount
  have hmod : (len + 63) % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdiv := Nat.div_add_mod (len + 63) 64
  omega

theorem countUnknowns_le_of_wellFormed (self : extract_bulk_count.TriVec)
    (hwf : (convCountTriVec self).WellFormed)
    (hlen : self.len.val + 63 ≤ Usize.max) :
    (convCountTriVec self).countUnknowns ≤ Usize.max := by
  cases hu : self.unknowns with
  | none =>
      simp [convCountTriVec, hu, HeapVec.countUnknowns]
  | some planes =>
      have hplen : planes.val.length = wordCount self.len.val := by
        have hp := hwf.2 (localWords planes.val) (by simp [convCountTriVec, hu])
        simpa [convCountTriVec, localWords] using hp
      have hsum := sumCountOnes_le (localWords planes.val)
      have hloclen : (localWords planes.val).length = planes.val.length := by
        simp [localWords]
      have hwc := wordCount_mul_le_add self.len.val
      have hcount : (convCountTriVec self).countUnknowns =
          WordBits.sumCountOnes (localWords planes.val) := by
        simp [convCountTriVec, hu, HeapVec.countUnknowns]
      rw [hcount]
      rw [hloclen, hplen] at hsum
      omega

theorem count_unknowns_loop_correct (planes : alloc.vec.Vec Std.U64) :
    ∀ (rem : Nat) (total i : Usize),
      i.val ≤ planes.val.length →
      planes.val.length - i.val = rem →
      total.val + suffixSum (localWords planes.val) i.val ≤ Usize.max →
      ∃ r : Usize,
        extract_bulk_count.TriVec.count_unknowns_loop planes total i = ok r ∧
        r.val = total.val + suffixSum (localWords planes.val) i.val := by
  intro rem
  induction rem with
  | zero =>
      intro total i hle hrem hbound
      have hilen : i.val = planes.val.length := by omega
      have hnot : ¬ (i < alloc.vec.Vec.len planes) := by
        simp [alloc.vec.Vec.len_val, hilen]
      have hbody : extract_bulk_count.TriVec.count_unknowns_loop.body planes total i =
          ok (ControlFlow.done total) := by
        unfold extract_bulk_count.TriVec.count_unknowns_loop.body
        dsimp only
        rw [if_neg hnot]
      have hloop : extract_bulk_count.TriVec.count_unknowns_loop planes total i = ok total := by
        have hloopdef : extract_bulk_count.TriVec.count_unknowns_loop planes total i =
            loop (fun (total1, i1) =>
              extract_bulk_count.TriVec.count_unknowns_loop.body planes total1 i1) (total, i) := rfl
        rw [hloopdef, loop.eq_1]
        rw [show (match (total, i) with
            | (total1, i1) =>
              extract_bulk_count.TriVec.count_unknowns_loop.body planes total1 i1) =
            extract_bulk_count.TriVec.count_unknowns_loop.body planes total i from rfl]
        rw [hbody]
        simp only [Std.bind_ok]
      refine ⟨total, hloop, ?_⟩
      have hge : (localWords planes.val).length ≤ i.val := by
        simp [localWords, hilen]
      rw [suffixSum_ge (localWords planes.val) hge]
      simp
  | succ rem ih =>
      intro total i hle hrem hbound
      have hilen : i.val < planes.val.length := by omega
      have hcond : i < alloc.vec.Vec.len planes := by
        simp [alloc.vec.Vec.len_val, hilen]
      have hidx := vec_index_ok planes i hilen
      obtain ⟨c, hc_call, hc_val⟩ := count_ones_ok (planes.val[i.val]'hilen)
      have hc_bound : c.val < 2 ^ UScalarTy.Usize.numBits := by
        have hle64 : c.val ≤ 64 := by
          rw [hc_val]
          exact WordBits.countOnes_le_64 _
        have hlarge := ExtractPackedProof.Usize_numBits_large 64 (by omega)
        omega
      let castVal : Usize := UScalar.cast UScalarTy.Usize c
      have hcast_val : castVal.val = c.val := ExtractPackedProof.cast_usize_val c hc_bound
      have hcount_val : castVal.val = WordBits.countOnes (planes.val[i.val]'hilen).bv := by
        rw [hcast_val, hc_val]
      have hsuffix := suffixSum_localWords_step planes.val hilen
      have hbound_add_le : total.val + castVal.val ≤ Usize.max := by
        rw [hcount_val]
        have hs := hbound
        rw [hsuffix] at hs
        omega
      have hmaxeq : Usize.max = 2 ^ UScalarTy.Usize.numBits - 1 := by
        rw [← UScalar.max_USize_eq, UScalar.max_def]
      have hbound_add_lt : total.val + castVal.val < 2 ^ UScalarTy.Usize.numBits := by
        omega
      let total1 : Usize := UScalar.ofNatCore (total.val + castVal.val) hbound_add_lt
      have htotal1_val : total1.val = total.val + castVal.val := by
        exact UScalar.ofNatCore_val_eq hbound_add_lt
      have hi1_val : (1#usize).val = 1 := rfl
      have hstep_lt : i.val + (1#usize).val < 2 ^ UScalarTy.Usize.numBits := by
        have hlen_le : planes.val.length ≤ Usize.max := planes.property
        rw [hi1_val]
        omega
      let i5 : Usize := UScalar.ofNatCore (i.val + (1#usize).val) hstep_lt
      have hi5_val : i5.val = i.val + (1#usize).val := by
        exact UScalar.ofNatCore_val_eq hstep_lt
      have hi5_eq : i5.val = i.val + 1 := by
        rw [hi5_val, hi1_val]
      have hbody : extract_bulk_count.TriVec.count_unknowns_loop.body planes total i =
          ok (ControlFlow.cont (total1, i5)) := by
        unfold extract_bulk_count.TriVec.count_unknowns_loop.body
        dsimp only
        rw [if_pos hcond]
        rw [hidx]
        simp only [Std.bind_ok]
        simp only [hc_call, Std.bind_ok, lift]
        change (do
          let total2 ← total + castVal
          let i6 ← i + 1#usize
          ok (ControlFlow.cont (total2, i6))) =
          ok (ControlFlow.cont (total1, i5))
        rw [show total + castVal = ok total1 from UScalar.add_eq_ok total castVal hbound_add_lt]
        simp only [Std.bind_ok]
        rw [show i + 1#usize = ok i5 from UScalar.add_eq_ok i (1#usize) hstep_lt]
        simp only [Std.bind_ok]
      have hloopNext := ih total1 i5
        (by rw [hi5_eq]; omega)
        (by rw [hi5_eq]; omega)
        (by
          rw [htotal1_val, hcast_val, hc_val, hi5_eq]
          have hs := hbound
          rw [hsuffix] at hs
          omega)
      obtain ⟨r, hrec, hrval⟩ := hloopNext
      refine ⟨r, ?_, ?_⟩
      · have hloopdef : extract_bulk_count.TriVec.count_unknowns_loop planes total i =
            loop (fun (total1, i1) =>
              extract_bulk_count.TriVec.count_unknowns_loop.body planes total1 i1) (total, i) := rfl
        rw [hloopdef, loop.eq_1]
        rw [show (match (total, i) with
            | (total1, i1) =>
              extract_bulk_count.TriVec.count_unknowns_loop.body planes total1 i1) =
            extract_bulk_count.TriVec.count_unknowns_loop.body planes total i from rfl]
        rw [hbody]
        simp only [Std.bind_ok]
        rw [← show extract_bulk_count.TriVec.count_unknowns_loop planes total1 i5 =
            loop (fun (total1, i1) =>
              extract_bulk_count.TriVec.count_unknowns_loop.body planes total1 i1)
              (total1, i5) from rfl]
        exact hrec
      · rw [hrval, htotal1_val, hcast_val, hc_val, hi5_eq, hsuffix]
        omega

end ExtractBulkFromCount
