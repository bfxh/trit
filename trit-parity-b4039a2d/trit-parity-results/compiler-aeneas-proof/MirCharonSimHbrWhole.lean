import MirCharonSimOrHbrObs
import MirCharonSimAndHbrObs
import MirCharonSimAndHbrObsBb

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.deprecated false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

theorem or_whole_function_evalfn_obs_bridge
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
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did13 s (makeArgs algTag))
        (evalFn PROG F FID_OR s (makeArgs algTag)) := by
  have hnm1 : ones1.length ≤ 1152921504606846975 := by
    have h := hfit.bO1; simp [DO_SELF, DU_SELF] at h; omega
  have hnm2 : ones2.length ≤ 1152921504606846975 := by
    have h := hfit.bO2; simp [DO_OTHER, DU_OTHER] at h; omega
  have hpos1 : 0 < ones1.length := by omega
  cases u1 with
  | none =>
    cases u2 with
    | none =>
      exact or_bb_cEvalBody_lookupEq_evalFn
        (CaseInput.mk true bitLen ones1 none bitLen ones2 none algTag 0) rfl rfl s hspec hfit rfl rfl halg3 hbl hleO2
        (fun ws h => by cases h) (fun ws h => by cases h) huC0 hnm1 hnm2
        (fun ws h => by cases h) (fun ws h => by cases h) (by omega : algTag < 18446744073709551616)
    | some ws2 =>
      have hws2lt : ws2.length < 18446744073709551616 := by
        have h := hfit.bU2; simp [DU_OTHER, HEAP_LO, unkCapOf] at h; omega
      exact or_p01_cEvalBody_lookupEq_evalFn bitLen algTag ones1 ones2 ws2 s
        hspec hfit hbl hnm1 hnm2 hws2lt (by omega : algTag < 18446744073709551616) halg3 hpos1 hleO2 (hnu2 ws2 rfl)
  | some ws1 =>
    cases u2 with
    | none =>
      have hws1lt : ws1.length < 18446744073709551616 := by
        have h := hfit.bU1; simp [DU_SELF, DO_OTHER, unkCapOf] at h; omega
      exact or_p10_cEvalBody_lookupEq_evalFn bitLen algTag ones1 ones2 ws1 s
        hspec hfit hbl hnm1 hnm2 hws1lt (by omega : algTag < 18446744073709551616) halg3 hpos1 hleO2 (hnu1 ws1 rfl)
    | some ws2 =>
      have hws1lt : ws1.length < 18446744073709551616 := by
        have h := hfit.bU1; simp [DU_SELF, DO_OTHER, unkCapOf] at h; omega
      have hws2lt : ws2.length < 18446744073709551616 := by
        have h := hfit.bU2; simp [DU_OTHER, HEAP_LO, unkCapOf] at h; omega
      exact or_p11_cEvalBody_lookupEq_evalFn bitLen algTag ones1 ones2 ws1 ws2 s
        hspec hfit hbl hnm1 hnm2 hws1lt hws2lt (by omega : algTag < 18446744073709551616) halg3 hpos1 hleO2
        (hnu1 ws1 rfl) (hnu2 ws2 rfl)

theorem and_whole_function_evalfn_obs_bridge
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
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did12 s (makeArgs algTag))
        (evalFn PROG F FID_AND s (makeArgs algTag)) := by
  have hnm1 : ones1.length ≤ 1152921504606846975 := by
    have h := hfit.bO1; simp [DO_SELF, DU_SELF] at h; omega
  have hnm2 : ones2.length ≤ 1152921504606846975 := by
    have h := hfit.bO2; simp [DO_OTHER, DU_OTHER] at h; omega
  have hpos1 : 0 < ones1.length := by omega
  cases u1 with
  | none =>
    cases u2 with
    | none =>
      exact and_bb_cEvalBody_lookupEq_evalFn
        (CaseInput.mk false bitLen ones1 none bitLen ones2 none algTag 0) rfl rfl s hspec hfit rfl rfl halg3 hbl hleO2
        (fun ws h => by cases h) (fun ws h => by cases h) huC0 hnm1 hnm2
        (fun ws h => by cases h) (fun ws h => by cases h) (by omega : algTag < 18446744073709551616)
    | some ws2 =>
      have hws2lt : ws2.length < 18446744073709551616 := by
        have h := hfit.bU2; simp [DU_OTHER, HEAP_LO, unkCapOf] at h; omega
      exact and_p01_cEvalBody_lookupEq_evalFn bitLen algTag ones1 ones2 ws2 s
        hspec hfit hbl hnm1 hnm2 hws2lt (by omega : algTag < 18446744073709551616) halg3 hpos1 hleO2 (hnu2 ws2 rfl)
  | some ws1 =>
    cases u2 with
    | none =>
      have hws1lt : ws1.length < 18446744073709551616 := by
        have h := hfit.bU1; simp [DU_SELF, DO_OTHER, unkCapOf] at h; omega
      exact and_p10_cEvalBody_lookupEq_evalFn bitLen algTag ones1 ones2 ws1 s
        hspec hfit hbl hnm1 hnm2 hws1lt (by omega : algTag < 18446744073709551616) halg3 hpos1 hleO2 (hnu1 ws1 rfl)
    | some ws2 =>
      have hws1lt : ws1.length < 18446744073709551616 := by
        have h := hfit.bU1; simp [DU_SELF, DO_OTHER, unkCapOf] at h; omega
      have hws2lt : ws2.length < 18446744073709551616 := by
        have h := hfit.bU2; simp [DU_OTHER, HEAP_LO, unkCapOf] at h; omega
      exact and_p11_cEvalBody_lookupEq_evalFn bitLen algTag ones1 ones2 ws1 ws2 s
        hspec hfit hbl hnm1 hnm2 hws1lt hws2lt (by omega : algTag < 18446744073709551616) halg3 hpos1 hleO2
        (hnu1 ws1 rfl) (hnu2 ws2 rfl)

end MirAlloc