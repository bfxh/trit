import MirCharonSimAndHbrEval

set_option maxHeartbeats 100000000
set_option maxRecDepth 200000
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false

set_option linter.deprecated false

namespace MirAlloc

theorem and_p10_cEvalBody_lookupEq_evalFn (bitLen algTag : Nat) (ones1 ones2 ws1 : List W) (sArb : MState)
    (hI : InitStateSpec sArb bitLen bitLen ones1 (some ws1) ones2 none)
    (hfit : InitFitOk ones1.length (unkCapOf (some ws1)) ones2.length (unkCapOf none))
    (hbl64 : bitLen < 18446744073709551616)
    (hnm1 : ones1.length ≤ 1152921504606846975)
    (hnm2 : ones2.length ≤ 1152921504606846975)
    (hnws1 : ws1.length < 18446744073709551616)
    (halg64 : algTag < 18446744073709551616) (halg3 : algTag < 3)
    (hpos1 : 0 < ones1.length) (hnb2 : ones1.length ≤ ones2.length)
    (hnu1 : ones1.length ≤ ws1.length) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did12 sArb (makeArgs algTag))
        (evalFn PROG F FID_AND sArb (makeArgs algTag)) := by
  have hx_bO1 : 1048576 + 8 * ones1.length ≤ 4194304 := by
    simpa [DO_SELF, DU_SELF] using hfit.bO1
  have hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032 := by
    exact hfit.bU1
  have hx_bO2 : 7340032 + 8 * ones2.length ≤ 10485760 := by
    simpa [DO_OTHER, DU_OTHER] using hfit.bO2
  have hx_bU2 : 10485760 + 8 * 0 ≤ 4294967296 := by
    exact hfit.bU2
  have hsnp : sArb.nextPtr = HEAP_LO := by
    have h := hI; unfold InitStateSpec at h; exact h.2.1
  have hnu1' : ∀ ws : List W, (some ws1) = some ws → ones1.length ≤ ws.length := by
    intro ws h; injection h with hw; subst hw; exact hnu1
  have hnu2' : ∀ ws : List W, (none : Option (List W)) = some ws → ones1.length ≤ ws.length := by
    intro ws h; cases h
  have hshape := init_dispatch_total sArb algTag bitLen ones1 ones2 (some ws1) none
    hI hfit halg3 hbl64 hnb2 hnu1' hnu2' (by omega)
  have hx_ws2lt : ([] : List W).length < 18446744073709551616 := by simp
  have honeslt : ones1.length < 18446744073709551616 := by omega
  by_cases hwz : ∀ k, k < ones1.length → (((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat) = 0
  · obtain ⟨fC, hC⟩ := and_p10_zero_shape_cEvalLookupEq sArb algTag bitLen ones1 ones2 ws1
      hshape hsnp honeslt hnws1 hpos1 hnu1 hwz
    refine ⟨max fC (139 * ones1.length + 1553), fun F hF => ?_⟩
    have hFc : OutcomeLookupEq (cEvalBody F charonAst_did12 sArb (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replZeroFin (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ([] : List W) HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length)) :=
      hC F (le_trans (le_max_left _ _) hF)
    have hFe := and_p10_evalFn_state_eq bitLen algTag ones1 ones2 ws1 ([] : List W)
      hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl64 hnm1 hnm2 hnws1 hx_ws2lt
      hfit halg64 halg3 hpos1 hnb2 hnu1 sArb hI F (le_trans (le_max_right _ _) hF)
    have hz : ((refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) :=
      (and_refLoopGo_snd_all_zero_iff ones1 ones2 (some ws1) none bitLen algTag).mpr hwz
    rw [hFe]
    simp only [hz, ite_true]
    exact hFc
  · obtain ⟨fC, hC⟩ := and_p10_nz_shape_cEvalLookupEq sArb algTag bitLen ones1 ones2 ws1
      hshape hsnp honeslt hnws1 hpos1 hnu1 hwz
    refine ⟨max fC (139 * ones1.length + 1553), fun F hF => ?_⟩
    have hFc : OutcomeLookupEq (cEvalBody F charonAst_did12 sArb (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replNzFin (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ([] : List W) HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length
            (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2)) :=
      hC F (le_trans (le_max_left _ _) hF)
    have hFe := and_p10_evalFn_state_eq bitLen algTag ones1 ones2 ws1 ([] : List W)
      hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl64 hnm1 hnm2 hnws1 hx_ws2lt
      hfit halg64 halg3 hpos1 hnb2 hnu1 sArb hI F (le_trans (le_max_right _ _) hF)
    have hz : ¬ ((refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) := by
      intro h; exact hwz ((and_refLoopGo_snd_all_zero_iff ones1 ones2 (some ws1) none bitLen algTag).mp h)
    rw [hFe]
    simp only [hz, ite_false]
    exact hFc

theorem and_p01_cEvalBody_lookupEq_evalFn (bitLen algTag : Nat) (ones1 ones2 ws2 : List W) (sArb : MState)
    (hI : InitStateSpec sArb bitLen bitLen ones1 none ones2 (some ws2))
    (hfit : InitFitOk ones1.length (unkCapOf none) ones2.length (unkCapOf (some ws2)))
    (hbl64 : bitLen < 18446744073709551616)
    (hnm1 : ones1.length ≤ 1152921504606846975)
    (hnm2 : ones2.length ≤ 1152921504606846975)
    (hnws2 : ws2.length < 18446744073709551616)
    (halg64 : algTag < 18446744073709551616) (halg3 : algTag < 3)
    (hpos1 : 0 < ones1.length) (hnb2 : ones1.length ≤ ones2.length)
    (hnu2 : ones1.length ≤ ws2.length) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did12 sArb (makeArgs algTag))
        (evalFn PROG F FID_AND sArb (makeArgs algTag)) := by
  have hx_bO1 : 1048576 + 8 * ones1.length ≤ 4194304 := by
    simpa [DO_SELF, DU_SELF] using hfit.bO1
  have hx_bU1 : 4194304 + 8 * 0 ≤ 7340032 := by
    exact hfit.bU1
  have hx_bO2 : 7340032 + 8 * ones2.length ≤ 10485760 := by
    simpa [DO_OTHER, DU_OTHER] using hfit.bO2
  have hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296 := by
    exact hfit.bU2
  have hsnp : sArb.nextPtr = HEAP_LO := by
    have h := hI; unfold InitStateSpec at h; exact h.2.1
  have hnu1' : ∀ ws : List W, (none : Option (List W)) = some ws → ones1.length ≤ ws.length := by
    intro ws h; cases h
  have hnu2' : ∀ ws : List W, (some ws2) = some ws → ones1.length ≤ ws.length := by
    intro ws h; injection h with hw; subst hw; exact hnu2
  have hshape := init_dispatch_total sArb algTag bitLen ones1 ones2 none (some ws2)
    hI hfit halg3 hbl64 hnb2 hnu1' hnu2' (by omega)
  have hx_ws1lt : ([] : List W).length < 18446744073709551616 := by simp
  have honeslt : ones1.length < 18446744073709551616 := by omega
  by_cases hwz : ∀ k, k < ones1.length → (((specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat) = 0
  · obtain ⟨fC, hC⟩ := and_p01_zero_shape_cEvalLookupEq sArb algTag bitLen ones1 ones2 ws2
      hshape hsnp honeslt hpos1 hwz
    refine ⟨max fC (139 * ones1.length + 1553), fun F hF => ?_⟩
    have hFc : OutcomeLookupEq (cEvalBody F charonAst_did12 sArb (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replZeroFin (loopStateAt_and_p01 bitLen algTag ones1 ones2 ([] : List W) ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            none HEAP_LO ones1.length)) :=
      hC F (le_trans (le_max_left _ _) hF)
    have hFe := and_p01_evalFn_state_eq bitLen algTag ones1 ones2 ([] : List W) ws2
      hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl64 hnm1 hnm2 hx_ws1lt hnws2
      hfit halg64 halg3 hpos1 hnb2 hnu2 sArb hI F (le_trans (le_max_right _ _) hF)
    have hz : ((refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) :=
      (and_refLoopGo_snd_all_zero_iff ones1 ones2 none (some ws2) bitLen algTag).mpr hwz
    rw [hFe]
    simp only [hz, ite_true]
    exact hFc
  · obtain ⟨fC, hC⟩ := and_p01_nz_shape_cEvalLookupEq sArb algTag bitLen ones1 ones2 ws2
      hshape hsnp honeslt hpos1 hwz
    refine ⟨max fC (139 * ones1.length + 1553), fun F hF => ?_⟩
    have hFc : OutcomeLookupEq (cEvalBody F charonAst_did12 sArb (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replNzFin (loopStateAt_and_p01 bitLen algTag ones1 ones2 ([] : List W) ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            none HEAP_LO ones1.length
            (refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2)) :=
      hC F (le_trans (le_max_left _ _) hF)
    have hFe := and_p01_evalFn_state_eq bitLen algTag ones1 ones2 ([] : List W) ws2
      hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl64 hnm1 hnm2 hx_ws1lt hnws2
      hfit halg64 halg3 hpos1 hnb2 hnu2 sArb hI F (le_trans (le_max_right _ _) hF)
    have hz : ¬ ((refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) := by
      intro h; exact hwz ((and_refLoopGo_snd_all_zero_iff ones1 ones2 none (some ws2) bitLen algTag).mp h)
    rw [hFe]
    simp only [hz, ite_false]
    exact hFc

theorem and_p11_cEvalBody_lookupEq_evalFn (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (sArb : MState)
    (hI : InitStateSpec sArb bitLen bitLen ones1 (some ws1) ones2 (some ws2))
    (hfit : InitFitOk ones1.length (unkCapOf (some ws1)) ones2.length (unkCapOf (some ws2)))
    (hbl64 : bitLen < 18446744073709551616)
    (hnm1 : ones1.length ≤ 1152921504606846975)
    (hnm2 : ones2.length ≤ 1152921504606846975)
    (hnws1 : ws1.length < 18446744073709551616)
    (hnws2 : ws2.length < 18446744073709551616)
    (halg64 : algTag < 18446744073709551616) (halg3 : algTag < 3)
    (hpos1 : 0 < ones1.length) (hnb2 : ones1.length ≤ ones2.length)
    (hnu1 : ones1.length ≤ ws1.length) (hnu2 : ones1.length ≤ ws2.length) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did12 sArb (makeArgs algTag))
        (evalFn PROG F FID_AND sArb (makeArgs algTag)) := by
  have hx_bO1 : 1048576 + 8 * ones1.length ≤ 4194304 := by
    simpa [DO_SELF, DU_SELF] using hfit.bO1
  have hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032 := by
    exact hfit.bU1
  have hx_bO2 : 7340032 + 8 * ones2.length ≤ 10485760 := by
    simpa [DO_OTHER, DU_OTHER] using hfit.bO2
  have hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296 := by
    exact hfit.bU2
  have hsnp : sArb.nextPtr = HEAP_LO := by
    have h := hI; unfold InitStateSpec at h; exact h.2.1
  have hnu1' : ∀ ws : List W, (some ws1) = some ws → ones1.length ≤ ws.length := by
    intro ws h; injection h with hw; subst hw; exact hnu1
  have hnu2' : ∀ ws : List W, (some ws2) = some ws → ones1.length ≤ ws.length := by
    intro ws h; injection h with hw; subst hw; exact hnu2
  have hshape := init_dispatch_total sArb algTag bitLen ones1 ones2 (some ws1) (some ws2)
    hI hfit halg3 hbl64 hnb2 hnu1' hnu2' (by omega)
  have honeslt : ones1.length < 18446744073709551616 := by omega
  by_cases hwz : ∀ k, k < ones1.length → (((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat) = 0
  · obtain ⟨fC, hC⟩ := and_p11_zero_shape_cEvalLookupEq sArb algTag bitLen ones1 ones2 ws1 ws2
      hshape hsnp honeslt hnws1 hpos1 hnu1 hwz
    refine ⟨max fC (140 * ones1.length + 1553), fun F hF => ?_⟩
    have hFc : OutcomeLookupEq (cEvalBody F charonAst_did12 sArb (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replZeroFin (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length)) :=
      hC F (le_trans (le_max_left _ _) hF)
    have hFe := and_p11_evalFn_state_eq bitLen algTag ones1 ones2 ws1 ws2
      hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl64 hnm1 hnm2 hnws1 hnws2
      hfit halg64 halg3 hpos1 hnb2 hnu1 hnu2 sArb hI F (le_trans (le_max_right _ _) hF)
    have hz : ((refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) :=
      (and_refLoopGo_snd_all_zero_iff ones1 ones2 (some ws1) (some ws2) bitLen algTag).mpr hwz
    rw [hFe]
    simp only [hz, ite_true]
    exact hFc
  · obtain ⟨fC, hC⟩ := and_p11_nz_shape_cEvalLookupEq sArb algTag bitLen ones1 ones2 ws1 ws2
      hshape hsnp honeslt hnws1 hpos1 hnu1 hwz
    refine ⟨max fC (140 * ones1.length + 1553), fun F hF => ?_⟩
    have hFc : OutcomeLookupEq (cEvalBody F charonAst_did12 sArb (makeArgs algTag))
        (Outcome.ok (MVal.en 0 [MVal.prod []])
          (replNzFin (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
            (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
            (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length
            (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2)) :=
      hC F (le_trans (le_max_left _ _) hF)
    have hFe := and_p11_evalFn_state_eq bitLen algTag ones1 ones2 ws1 ws2
      hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl64 hnm1 hnm2 hnws1 hnws2
      hfit halg64 halg3 hpos1 hnb2 hnu1 hnu2 sArb hI F (le_trans (le_max_right _ _) hF)
    have hz : ¬ ((refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) := by
      intro h; exact hwz ((and_refLoopGo_snd_all_zero_iff ones1 ones2 (some ws1) (some ws2) bitLen algTag).mp h)
    rw [hFe]
    simp only [hz, ite_false]
    exact hFc

end MirAlloc
