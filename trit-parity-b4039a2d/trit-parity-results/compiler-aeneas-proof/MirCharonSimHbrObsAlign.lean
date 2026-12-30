import MirCharonSimHbrWhole
import MirCharonSimOrEvalFnObsAlign
import MirCharonSimAndEvalFnObsAlign
import MirCharonSimHbrEmptyBb

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

theorem or_initShapeConclObsEvalFn_total
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (u1 u2 : Option (List W))
    (hspec : InitStateSpec s bitLen bitLen ones1 u1 ones2 u2)
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hnu1 : ∀ ws, u1 = some ws → ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, u2 = some ws → ones1.length ≤ ws.length)
    (huC0 : ones1.length ≠ 0) :
    or_initShapeConclObsEvalFn s algTag bitLen ones1 ones2 u1 u2 := by
  have hobs := or_whole_function_evalfn_obs_bridge s algTag bitLen ones1 ones2 u1 u2
    hspec hfit halg3 hbl hleO2 hnu1 hnu2 huC0
  obtain ⟨F0, hF0⟩ := hobs
  exact or_init_dispatchObs_evalFn_total s algTag bitLen ones1 ones2 u1 u2
    hspec hfit halg3 hbl hleO2 hnu1 hnu2 huC0 F0 hF0

theorem and_initShapeConclObsEvalFn_total
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (u1 u2 : Option (List W))
    (hspec : InitStateSpec s bitLen bitLen ones1 u1 ones2 u2)
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hnu1 : ∀ ws, u1 = some ws → ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, u2 = some ws → ones1.length ≤ ws.length)
    (huC0 : ones1.length ≠ 0) :
    initShapeConclObsEvalFn s algTag bitLen ones1 ones2 u1 u2 := by
  have hobs := and_whole_function_evalfn_obs_bridge s algTag bitLen ones1 ones2 u1 u2
    hspec hfit halg3 hbl hleO2 hnu1 hnu2 huC0
  obtain ⟨F0, hF0⟩ := hobs
  exact init_dispatchObs_evalFn_total s algTag bitLen ones1 ones2 u1 u2
    hspec hfit halg3 hbl hleO2 hnu1 hnu2 huC0 F0 hF0

theorem or_bb_empty_initShapeConclObsEvalFn
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (hspec : InitStateSpec s bitLen bitLen ones1 none ones2 none)
    (hfit : InitFitOk ones1.length (unkCapOf none) ones2.length (unkCapOf none))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hn0 : ones1.length = 0) :
    or_initShapeConclObsEvalFn s algTag bitLen ones1 ones2 none none := by
  have hnm1 : ones1.length ≤ 1152921504606846975 := by
    have h := hfit.bO1; simp [DO_SELF, DU_SELF] at h; omega
  have hnm2 : ones2.length ≤ 1152921504606846975 := by
    have h := hfit.bO2; simp [DO_OTHER, DU_OTHER] at h; omega
  obtain ⟨f0b, hf0b⟩ := or_bb_empty_cEvalBody_lookupEq_evalFn
    (CaseInput.mk true bitLen ones1 none bitLen ones2 none algTag 0) rfl rfl s hspec hfit rfl rfl
    halg3 hbl hleO2 (fun ws h => by cases h) (fun ws h => by cases h) hn0 hnm1 hnm2
    (fun ws h => by cases h) (fun ws h => by cases h) (by omega : algTag < 18446744073709551616)
  have hfit' : InitFitOk ones1.length 0 ones2.length 0 := by
    simpa [unkCapOf] using hfit
  have hce := or_init_bb_total s algTag bitLen ones1 ones2 hspec hfit' halg3 hbl hleO2
  have hce' : ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      cEvalBody F charonAst_did13 s (makeArgs algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []])
          (orFState bitLen algTag DO_SELF ones1.length ones1.length ones1 ones2 [] [] 0 ones1.length s) := by
    by_cases hmod : bitLen % 64 = 0
    · simpa [or_initShapeConcl, hmod] using hce
    · simpa [or_initShapeConcl, hmod] using hce
  obtain ⟨f0c, hf0c⟩ := hce'
  let F0 := max f0c f0b
  have hobsF : ∀ F : Nat, F0 ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did13 s (makeArgs algTag))
        (evalFn PROG F FID_OR s (makeArgs algTag)) := by
    intro F hF
    exact hf0b F (by omega)
  simp only [or_initShapeConclObsEvalFn]
  split_ifs with hmod
  · exact evalFn_obs_ok_of_cEval_ok s algTag F0 _ _ hobsF ⟨f0c, hf0c⟩
  · exact evalFn_obs_ok_of_cEval_ok s algTag F0 _ _ hobsF ⟨f0c, hf0c⟩

theorem and_bb_empty_initShapeConclObsEvalFn
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (hspec : InitStateSpec s bitLen bitLen ones1 none ones2 none)
    (hfit : InitFitOk ones1.length (unkCapOf none) ones2.length (unkCapOf none))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hn0 : ones1.length = 0) :
    initShapeConclObsEvalFn s algTag bitLen ones1 ones2 none none := by
  have hnm1 : ones1.length ≤ 1152921504606846975 := by
    have h := hfit.bO1; simp [DO_SELF, DU_SELF] at h; omega
  have hnm2 : ones2.length ≤ 1152921504606846975 := by
    have h := hfit.bO2; simp [DO_OTHER, DU_OTHER] at h; omega
  obtain ⟨f0b, hf0b⟩ := and_bb_empty_cEvalBody_lookupEq_evalFn
    (CaseInput.mk false bitLen ones1 none bitLen ones2 none algTag 0) rfl rfl s hspec hfit rfl rfl
    halg3 hbl hleO2 (fun ws h => by cases h) (fun ws h => by cases h) hn0 hnm1 hnm2
    (fun ws h => by cases h) (fun ws h => by cases h) (by omega : algTag < 18446744073709551616)
  have hfit' : InitFitOk ones1.length 0 ones2.length 0 := by
    simpa [unkCapOf] using hfit
  have hce := init_bb_total s algTag bitLen ones1 ones2 hspec hfit' halg3 hbl hleO2
  have hce' : ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      cEvalBody F charonAst_did12 s (makeArgs algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []])
          (andFState bitLen algTag DO_SELF ones1.length ones1.length ones1 ones2 [] [] 0 ones1.length s) := by
    by_cases hmod : bitLen % 64 = 0
    · simpa [initShapeConcl, hmod] using hce
    · simpa [initShapeConcl, hmod] using hce
  obtain ⟨f0c, hf0c⟩ := hce'
  let F0 := max f0c f0b
  have hobsF : ∀ F : Nat, F0 ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did12 s (makeArgs algTag))
        (evalFn PROG F FID_AND s (makeArgs algTag)) := by
    intro F hF
    exact hf0b F (by omega)
  simp only [initShapeConclObsEvalFn]
  split_ifs with hmod
  · exact evalFn_obs_ok_of_cEval_ok_and s algTag F0 _ _ hobsF ⟨f0c, hf0c⟩
  · exact evalFn_obs_ok_of_cEval_ok_and s algTag F0 _ _ hobsF ⟨f0c, hf0c⟩

end MirAlloc