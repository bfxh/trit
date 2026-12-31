import MirCharonSimOrHbrReplState
import MirCharonSimOrHbrPre10
import MirCharonSimOrHbrPre01
import MirCharonSimOrHbrPre11

set_option maxHeartbeats 100000000
set_option maxRecDepth 200000
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false

set_option linter.deprecated false

namespace MirAlloc

theorem or_p10_nz_shape_cEvalLookupEq (s : MState) (algTag bitLen : Nat) (ones1 ones2 ws1 : List W)
    (hshape : or_initShapeConcl s algTag bitLen ones1 ones2 (some ws1) none)
    (hsnp : s.nextPtr = HEAP_LO)
    (hlen_lt : ones1.length < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hpos1 : 0 < ones1.length) (hnu1 : ones1.length ≤ ws1.length)
    (hnz : ¬ ((∀ k, k < ones1.length → (((specWordOr (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat) = 0))) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq
        (cEvalBody F charonAst_did13 s (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replNzFin (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ([] : List W) HEAP_LO ones1.length (mallocBlock s (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length
            (refLoopGo true ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2)) := by
  have hws1_ne : ws1.length ≠ 0 := by omega
  have hones_ne : ones1 ≠ [] := by intro h; subst h; simp at hpos1
  unfold or_initShapeConcl at hshape
  dsimp only at hshape
  rw [if_neg hnz] at hshape
  split_ifs at hshape with h64
  all_goals (
    rcases hshape with ⟨j, hj, hprev, hjne, eR, hst, huw, hfr, hnf, hloc, hrun⟩
    obtain ⟨f0, hrun⟩ := hrun
    refine ⟨f0, fun F hF => ?_⟩
    rw [hrun F hF]
    refine ⟨rfl, ?_⟩
    have hst' : eR.st = replNzFin (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ([] : List W) HEAP_LO ones1.length (mallocBlock s (ones1.length * 8) 8).2)
      (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
      (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length
      (refLoopGo true ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 := by
      rw [hst]
      simp [replNzFin, hdrDropState, freeBlockState, dropVecState, vecValA, vecPtrCap, hsnp,
        (orLP10State_eq_loopStateAt bitLen algTag ones1 ones2 ws1 ([] : List W) HEAP_LO ones1.length ones1.length s hlen_lt), refLoopGo_snd_len_false, alignUp_heap_lo, hlen_lt, hws1_lt,
        vecPtrCap_vecValA DU_SELF ws1.length ws1.length hws1_lt, hws1_ne, hones_ne, hpos1, Nat.mod_eq_of_lt hws1_lt]
    rw [hst']
    exact stateLookupEq_refl _)

theorem or_p10_zero_shape_cEvalLookupEq (s : MState) (algTag bitLen : Nat) (ones1 ones2 ws1 : List W)
    (hshape : or_initShapeConcl s algTag bitLen ones1 ones2 (some ws1) none)
    (hsnp : s.nextPtr = HEAP_LO)
    (hlen_lt : ones1.length < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hpos1 : 0 < ones1.length) (hnu1 : ones1.length ≤ ws1.length)
    (hwz : ∀ k, k < ones1.length → (((specWordOr (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat) = 0) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq
        (cEvalBody F charonAst_did13 s (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replZeroFin (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ([] : List W) HEAP_LO ones1.length (mallocBlock s (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length)) := by
  have hws1_ne : ws1.length ≠ 0 := by omega
  have hones_ne : ones1 ≠ [] := by intro h; subst h; simp at hpos1
  unfold or_initShapeConcl at hshape
  dsimp only at hshape
  rw [if_pos hwz] at hshape
  split_ifs at hshape with h64
  all_goals (
    rcases hshape with ⟨eR, hst, huw, hfr, hnf, hloc, hrun⟩
    obtain ⟨f0, hrun⟩ := hrun
    refine ⟨f0, fun F hF => ?_⟩
    rw [hrun F hF]
    refine ⟨rfl, ?_⟩
    have hst' : eR.st = replZeroFin (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ([] : List W) HEAP_LO ones1.length (mallocBlock s (ones1.length * 8) 8).2)
      (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
      (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length := by
      rw [hst]
      simp [replZeroFin, hdrDropState, freeBlockState, dropVecState, vecValA, vecPtrCap, hsnp,
        (orLP10State_eq_loopStateAt bitLen algTag ones1 ones2 ws1 ([] : List W) HEAP_LO ones1.length ones1.length s hlen_lt),
        refLoopGo_snd_len_false, alignUp_heap_lo, hlen_lt, hws1_lt,
        vecPtrCap_vecValA DU_SELF ws1.length ws1.length hws1_lt, hws1_ne, hones_ne, hpos1, Nat.mod_eq_of_lt hws1_lt]
    rw [hst']
    exact stateLookupEq_refl _)

theorem or_p01_nz_shape_cEvalLookupEq (s : MState) (algTag bitLen : Nat) (ones1 ones2 ws2 : List W)
    (hshape : or_initShapeConcl s algTag bitLen ones1 ones2 none (some ws2))
    (hsnp : s.nextPtr = HEAP_LO)
    (hlen_lt : ones1.length < 18446744073709551616)
    (hpos1 : 0 < ones1.length)
    (hnz : ¬ ((∀ k, k < ones1.length → (((specWordOr (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat) = 0))) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq
        (cEvalBody F charonAst_did13 s (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replNzFin (loopStateAt_or_p01 bitLen algTag ones1 ones2 ([] : List W) ws2 HEAP_LO ones1.length (mallocBlock s (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            none HEAP_LO ones1.length
            (refLoopGo true ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2)) := by
  have hones_ne : ones1 ≠ [] := by intro h; subst h; simp at hpos1
  unfold or_initShapeConcl at hshape
  dsimp only at hshape
  rw [if_neg hnz] at hshape
  split_ifs at hshape with h64
  all_goals (
    rcases hshape with ⟨j, hj, hprev, hjne, eR, hst, huw, hfr, hnf, hloc, hrun⟩
    obtain ⟨f0, hrun⟩ := hrun
    refine ⟨f0, fun F hF => ?_⟩
    rw [hrun F hF]
    refine ⟨rfl, ?_⟩
    rw [hst]
    simp [StateLookupEq, replNzFin, hdrDropState, vecValA, hsnp,
      lookupL_setLocal_shadow,
      (orLP01State_eq_loopStateAt bitLen algTag ones1 ones2 ([] : List W) ws2 HEAP_LO ones1.length ones1.length s hlen_lt),
      refLoopGo_snd_len_false, alignUp_heap_lo, hlen_lt, hones_ne, hpos1])

theorem or_p01_zero_shape_cEvalLookupEq (s : MState) (algTag bitLen : Nat) (ones1 ones2 ws2 : List W)
    (hshape : or_initShapeConcl s algTag bitLen ones1 ones2 none (some ws2))
    (hsnp : s.nextPtr = HEAP_LO)
    (hlen_lt : ones1.length < 18446744073709551616)
    (hpos1 : 0 < ones1.length)
    (hwz : ∀ k, k < ones1.length → (((specWordOr (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat) = 0) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq
        (cEvalBody F charonAst_did13 s (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replZeroFin (loopStateAt_or_p01 bitLen algTag ones1 ones2 ([] : List W) ws2 HEAP_LO ones1.length (mallocBlock s (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            none HEAP_LO ones1.length)) := by
  have hones_ne : ones1 ≠ [] := by intro h; subst h; simp at hpos1
  unfold or_initShapeConcl at hshape
  dsimp only at hshape
  rw [if_pos hwz] at hshape
  split_ifs at hshape with h64
  all_goals (
    rcases hshape with ⟨eR, hst, huw, hfr, hnf, hloc, hrun⟩
    obtain ⟨f0, hrun⟩ := hrun
    refine ⟨f0, fun F hF => ?_⟩
    rw [hrun F hF]
    refine ⟨rfl, ?_⟩
    rw [hst]
    simp [StateLookupEq, replZeroFin, hdrDropState, freeBlockState, dropVecState, vecValA, hsnp,
      lookupL_setLocal_shadow, lookupL_append_setLocal_shadow, hones_ne,
      (orLP01State_eq_loopStateAt bitLen algTag ones1 ones2 ([] : List W) ws2 HEAP_LO ones1.length ones1.length s hlen_lt),
      alignUp_heap_lo, hlen_lt, hpos1])

theorem or_p11_nz_shape_cEvalLookupEq (s : MState) (algTag bitLen : Nat) (ones1 ones2 ws1 ws2 : List W)
    (hshape : or_initShapeConcl s algTag bitLen ones1 ones2 (some ws1) (some ws2))
    (hsnp : s.nextPtr = HEAP_LO)
    (hlen_lt : ones1.length < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hpos1 : 0 < ones1.length) (hnu1 : ones1.length ≤ ws1.length)
    (hnz : ¬ ((∀ k, k < ones1.length → (((specWordOr (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat) = 0))) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq
        (cEvalBody F charonAst_did13 s (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replNzFin (loopStateAt_or_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock s (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length
            (refLoopGo true ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2)) := by
  have hws1_ne : ws1.length ≠ 0 := by omega
  have hones_ne : ones1 ≠ [] := by intro h; subst h; simp at hpos1
  unfold or_initShapeConcl at hshape
  dsimp only at hshape
  rw [if_neg hnz] at hshape
  split_ifs at hshape with h64
  all_goals (
    rcases hshape with ⟨j, hj, hprev, hjne, eR, hst, huw, hfr, hnf, hloc, hrun⟩
    obtain ⟨f0, hrun⟩ := hrun
    refine ⟨f0, fun F hF => ?_⟩
    rw [hrun F hF]
    refine ⟨rfl, ?_⟩
    rw [hst]
    simp [StateLookupEq, replNzFin, hdrDropState, freeBlockState, vecValA, vecPtrCap, hsnp,
      (orLP11State_eq_loopStateAt bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length ones1.length s hlen_lt),
      refLoopGo_snd_len_false, alignUp_heap_lo, hlen_lt, hws1_lt,
      vecPtrCap_vecValA DU_SELF ws1.length ws1.length hws1_lt, hws1_ne, hones_ne, hpos1, Nat.mod_eq_of_lt hws1_lt])

theorem or_p11_zero_shape_cEvalLookupEq (s : MState) (algTag bitLen : Nat) (ones1 ones2 ws1 ws2 : List W)
    (hshape : or_initShapeConcl s algTag bitLen ones1 ones2 (some ws1) (some ws2))
    (hsnp : s.nextPtr = HEAP_LO)
    (hlen_lt : ones1.length < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hpos1 : 0 < ones1.length) (hnu1 : ones1.length ≤ ws1.length)
    (hwz : ∀ k, k < ones1.length → (((specWordOr (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat) = 0) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq
        (cEvalBody F charonAst_did13 s (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replZeroFin (loopStateAt_or_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock s (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length)) := by
  have hws1_ne : ws1.length ≠ 0 := by omega
  have hones_ne : ones1 ≠ [] := by intro h; subst h; simp at hpos1
  unfold or_initShapeConcl at hshape
  dsimp only at hshape
  rw [if_pos hwz] at hshape
  split_ifs at hshape with h64
  all_goals (
    rcases hshape with ⟨eR, hst, huw, hfr, hnf, hloc, hrun⟩
    obtain ⟨f0, hrun⟩ := hrun
    refine ⟨f0, fun F hF => ?_⟩
    rw [hrun F hF]
    refine ⟨rfl, ?_⟩
    rw [hst]
    simp [StateLookupEq, replZeroFin, hdrDropState, freeBlockState, dropVecState, vecValA, vecPtrCap, hsnp,
      (orLP11State_eq_loopStateAt bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length ones1.length s hlen_lt),
      alignUp_heap_lo, hlen_lt, hws1_lt, hws1_ne, hones_ne, hpos1,
      vecPtrCap_vecValA DU_SELF ws1.length ws1.length hws1_lt, Nat.mod_eq_of_lt hws1_lt])

end MirAlloc
