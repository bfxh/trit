import MirCharonSimAndEvalFnAlign
import MirAllocAndArbInitTopC

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

set_option linter.deprecated false

namespace MirAlloc

attribute [local instance] Classical.propDecidable

/-- Value-level observational equality of whole outcomes (final states ignored). -/
def OutcomeValueEqAnd : Outcome → Outcome → Prop
  | .ok v1 _, .ok v2 _ => v1 = v2
  | .panicked c1 b1 d1 _, .panicked c2 b2 d2 _ =>
      c1 = c2 ∧ b1 = b2 ∧ d1 = d2
  | .ub c1 _, .ub c2 _ => c1 = c2
  | .terminated c1 _, .terminated c2 _ => c1 = c2
  | .outOfBudget _, .outOfBudget _ => True
  | _, _ => False

/-- Extract the common returned value from the cEval side shape conclusion. -/
theorem and_initShapeConcl_value_ok (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (u1 u2 : Option (List W)) (h : initShapeConcl s algTag bitLen ones1 ones2 u1 u2) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      ∃ st : MState, cEvalBody F charonAst_did12 s (makeArgs algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []]) st := by
  unfold initShapeConcl at h
  cases u1 <;> cases u2 <;>
  simp only [initShapeConcl] at h <;>
  split_ifs at h <;>
  repeat (first
    | (rcases h with ⟨f0, hf0⟩; exact ⟨f0, fun F hF => ⟨_, hf0 F hF⟩⟩)
    | (rcases h with ⟨_, h⟩))

/-- Value-level bridge on all four shape branches: for sufficiently large fuel,
the cEval semantics and evalFn return the same value. The final-state relation
is intentionally not asserted here; that remains the `StateLookupEq` bridge. -/
theorem and_cEvalBody_valueEq_evalFn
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
    ∃ F0 : Nat, ∀ F : Nat, F0 ≤ F →
      OutcomeValueEqAnd
        (cEvalBody F charonAst_did12 s (makeArgs algTag))
        (evalFn PROG F FID_AND s (makeArgs algTag)) := by
  have hce := and_initShapeConcl_value_ok s algTag bitLen ones1 ones2 u1 u2
    (init_dispatch_total s algTag bitLen ones1 ones2 u1 u2 hspec hfit halg3 hbl
      hleO2 hnu1 hnu2 huC0)
  rcases hce with ⟨f0c, hf0c⟩
  have hpos1 : 0 < ones1.length := Nat.pos_of_ne_zero huC0
  have halg64 : algTag < 18446744073709551616 := by omega
  have hx_bO1 : 1048576 + 8 * ones1.length ≤ 4194304 := by
    simpa [cDO_SELF, cDU_SELF] using hfit.bO1
  have hx_bO2 : 7340032 + 8 * ones2.length ≤ 10485760 := by
    simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
  have hnm1 : ones1.length ≤ 1152921504606846975 := by omega
  have hnm2 : ones2.length ≤ 1152921504606846975 := by omega
  cases u1 with
  | none =>
    cases u2 with
    | none =>
      have hx_bU1 : 4194304 + 8 * 0 ≤ 7340032 := by
        simpa [unkCapOf, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO] using hfit.bU1
      have hx_bU2 : 10485760 + 8 * 0 ≤ 4294967296 := by
        simpa [unkCapOf, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO] using hfit.bU2
      have he := and_arb_ok_full_evalFn_bb (bitLen := bitLen) (algTag := algTag)
        (ones1 := ones1) (ones2 := ones2) (ws1 := ([] : List W)) (ws2 := ([] : List W))
        hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl hnm1 hnm2 (by simp) (by simp)
        (by simpa [unkCapOf] using hfit) halg64 halg3 hpos1 hleO2 s hspec
      refine ⟨max f0c (115 * ones1.length + 1029), fun F hF => ?_⟩
      have hrc := hf0c F (le_trans (Nat.le_max_left _ _) hF)
      have hre := he F (le_trans (Nat.le_max_right _ _) hF)
      rcases hrc with ⟨st, hst⟩
      simp [OutcomeValueEqAnd, hst, hre]
    | some ws2 =>
      have hx_bU1 : 4194304 + 8 * 0 ≤ 7340032 := by
        simpa [unkCapOf, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO] using hfit.bU1
      have hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296 := by
        simpa [unkCapOf, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO] using hfit.bU2
      have hws2lt : ws2.length < 18446744073709551616 := by omega
      have hfit' : InitFitOk ones1.length (unkCapOf none) ones2.length (unkCapOf (some ws2)) := by
        simpa [unkCapOf] using hfit
      have hI' : InitStateSpec s bitLen bitLen ones1 none ones2 (some ws2) := by
        simpa using hspec
      have hnu2' : ones1.length ≤ ws2.length := hnu2 ws2 rfl
      have he := and_arb_ok_full_evalFn_p01 (bitLen := bitLen) (algTag := algTag)
        (ones1 := ones1) (ones2 := ones2) (ws1 := ([] : List W)) (ws2 := ws2)
        hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl hnm1 hnm2 (by simp) hws2lt
        hfit' halg64 halg3 hpos1 hleO2 hnu2' s hI'
      refine ⟨max f0c (139 * ones1.length + 1553), fun F hF => ?_⟩
      have hrc := hf0c F (le_trans (Nat.le_max_left _ _) hF)
      have hre := he F (le_trans (Nat.le_max_right _ _) hF)
      rcases hrc with ⟨st, hst⟩
      simp [OutcomeValueEqAnd, hst, hre]
  | some ws1 =>
    cases u2 with
    | none =>
      have hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032 := by
        simpa [unkCapOf, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO] using hfit.bU1
      have hx_bU2 : 10485760 + 8 * 0 ≤ 4294967296 := by
        simpa [unkCapOf, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO] using hfit.bU2
      have hws1lt : ws1.length < 18446744073709551616 := by omega
      have hfit' : InitFitOk ones1.length (unkCapOf (some ws1)) ones2.length (unkCapOf none) := by
        simpa [unkCapOf] using hfit
      have hI' : InitStateSpec s bitLen bitLen ones1 (some ws1) ones2 none := by
        simpa using hspec
      have hnu1' : ones1.length ≤ ws1.length := hnu1 ws1 rfl
      have he := and_arb_ok_full_evalFn_p10 (bitLen := bitLen) (algTag := algTag)
        (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ([] : List W))
        hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl hnm1 hnm2 hws1lt (by simp)
        hfit' halg64 halg3 hpos1 hleO2 hnu1' s hI'
      refine ⟨max f0c (139 * ones1.length + 1553), fun F hF => ?_⟩
      have hrc := hf0c F (le_trans (Nat.le_max_left _ _) hF)
      have hre := he F (le_trans (Nat.le_max_right _ _) hF)
      rcases hrc with ⟨st, hst⟩
      simp [OutcomeValueEqAnd, hst, hre]
    | some ws2 =>
      have hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032 := by
        simpa [unkCapOf, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO] using hfit.bU1
      have hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296 := by
        simpa [unkCapOf, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO] using hfit.bU2
      have hws1lt : ws1.length < 18446744073709551616 := by omega
      have hws2lt : ws2.length < 18446744073709551616 := by omega
      have hfit' : InitFitOk ones1.length (unkCapOf (some ws1)) ones2.length (unkCapOf (some ws2)) := by
        simpa [unkCapOf] using hfit
      have hI' : InitStateSpec s bitLen bitLen ones1 (some ws1) ones2 (some ws2) := by
        simpa using hspec
      have hnu1' : ones1.length ≤ ws1.length := hnu1 ws1 rfl
      have hnu2' : ones1.length ≤ ws2.length := hnu2 ws2 rfl
      have he := and_arb_ok_full_evalFn_p11 (bitLen := bitLen) (algTag := algTag)
        (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2)
        hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl hnm1 hnm2 hws1lt hws2lt
        hfit' halg64 halg3 hpos1 hleO2 hnu1' hnu2' s hI'
      refine ⟨max f0c (140 * ones1.length + 1553), fun F hF => ?_⟩
      have hrc := hf0c F (le_trans (Nat.le_max_left _ _) hF)
      have hre := he F (le_trans (Nat.le_max_right _ _) hF)
      rcases hrc with ⟨st, hst⟩
      simp [OutcomeValueEqAnd, hst, hre]

end MirAlloc
