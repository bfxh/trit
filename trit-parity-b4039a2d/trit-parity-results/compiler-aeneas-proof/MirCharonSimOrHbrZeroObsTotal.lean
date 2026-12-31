import MirCharonSimHbrObs
import MirCharonSimHbrObsAlign
import MirCharonSimHbrEmptyBb
import MirCharonSimOrHbrEmptyDzero
import MirCharonSimOrHbrEmptyZero
import MirCharonSimOrHbrEmptyDzeroNz
import MirCharonSimOrHbrEmptyZeroNz
import MirCharonSimOrInitBridge
import MirCharonSimOrInitBridgePDzero
import MirCharonSimOrInitBridgePZero
import MirCharonSimOrInitBridge01XDzero
import MirCharonSimOrInitBridge11XDzero
import MirCharonSimOrInitBridge11XZero
import MirCharonSimOrInitBridgePDzeroNz
import MirCharonSimOrInitBridgePZeroNz
import MirCharonSimOrInitBridge01XDzeroNz
import MirCharonSimOrInitBridge11XDzeroNz
import MirCharonSimOrInitBridge11XZeroNz

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.deprecated false
set_option maxHeartbeats 100000000
set_option maxRecDepth 2000000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

/-- Zero-capacity (`ones1.length = 0`) observational conclusion for `or_assign`.

The positive-capacity `or_initShapeConclObsEvalFn` branches encode `andPreAlloc s ones1.length`
with `alignUp s.nextPtr 8`.  At capacity zero the MIR model `cModelWithCapacity` instead uses
`vecValA 8 0 0` and leaves the state unchanged (`cModelWithCapacity_ok_zero`), so a separate
zero-capacity statement is necessary.  The compiled body is asserted to return the normal
zero-length result, and its outcome is observationally bridged to `evalFn`. -/
def or_initShapeConclZeroObsEvalFn (s : MState) (algTag bitLen : Nat)
    (ones1 ones2 : List W) (_u1 _u2 : Option (List W)) : Prop :=
  ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
    (∃ st : MState,
      cEvalBody F charonAst_did13 s (makeArgs algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []]) st) ∧
    OutcomeLookupEq (cEvalBody F charonAst_did13 s (makeArgs algTag))
      (evalFn PROG F FID_OR s (makeArgs algTag))

theorem or_initShapeConclZeroObsEvalFn_of_parts
    {s : MState} {algTag bitLen : Nat} {ones1 ones2 : List W}
    {u1 u2 : Option (List W)} {f0c f0b : Nat}
    (hce : ∀ F : Nat, f0c ≤ F → ∃ st : MState,
      cEvalBody F charonAst_did13 s (makeArgs algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []]) st)
    (hobs : ∀ F : Nat, f0b ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did13 s (makeArgs algTag))
        (evalFn PROG F FID_OR s (makeArgs algTag))) :
    or_initShapeConclZeroObsEvalFn s algTag bitLen ones1 ones2 u1 u2 := by
  refine ⟨max f0c f0b, fun F hF => ?_⟩
  exact ⟨hce F (le_trans (Nat.le_max_left _ _) hF),
    hobs F (le_trans (Nat.le_max_right _ _) hF)⟩

theorem or_initShapeConclZeroObsEvalFn_total
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (u1 u2 : Option (List W))
    (hspec : InitStateSpec s bitLen bitLen ones1 u1 ones2 u2)
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hn0 : ones1.length = 0) :
    or_initShapeConclZeroObsEvalFn s algTag bitLen ones1 ones2 u1 u2 := by
  have hwzero : ∀ (u1' u2' : Option (List W)) (k : Nat), k < ones1.length →
        ((specWordOr (nthW ones1 k) (nthW ones2 k) (unkAtW u1' k) (unkAtW u2' k)
          (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat = 0 := by
    intro u1' u2' k hk
    omega
  cases u1 with
  | none =>
    cases u2 with
    | none =>
      -- bb branch
      have hfit0 : InitFitOk ones1.length 0 ones2.length 0 := by
        simpa [unkCapOf] using hfit
      have hfe := or_bb_empty_initShapeConclObsEvalFn s algTag bitLen ones1 ones2
        hspec hfit halg3 hbl hleO2 hn0
      have hfeU : (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
          ∃ eR' : MState, evalFn PROG F FID_OR s (makeArgs algTag) =
            Outcome.ok (MVal.en 0 [MVal.prod []]) eR' ∧
            StateLookupEq eR'
              (orFState bitLen algTag DO_SELF ones1.length ones1.length ones1 ones2 [] [] 0 ones1.length s)) := by
        by_cases hmod : bitLen % 64 = 0
        · simpa [or_initShapeConclObsEvalFn, hmod] using hfe
        · simpa [or_initShapeConclObsEvalFn, hmod] using hfe
      obtain ⟨f0e', hfe'⟩ := hfeU
      have hbb := or_init_bb_total s algTag bitLen ones1 ones2 hspec hfit0 halg3 hbl hleO2
      have hbb' : ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
          cEvalBody F charonAst_did13 s (makeArgs algTag) =
            Outcome.ok (MVal.en 0 [MVal.prod []])
              (orFState bitLen algTag DO_SELF ones1.length ones1.length ones1 ones2 [] [] 0 ones1.length s) := by
        by_cases hmod : bitLen % 64 = 0
        · simpa [hmod] using hbb
        · simpa [hmod] using hbb
      obtain ⟨f0c, hfc⟩ := hbb'
      refine ⟨max f0c f0e', fun F hF => ?_⟩
      have hFc : f0c ≤ F := le_trans (Nat.le_max_left _ _) hF
      have hFe : f0e' ≤ F := le_trans (Nat.le_max_right _ _) hF
      have hc := hfc F hFc
      obtain ⟨eR', hev, hs⟩ := hfe' F hFe
      refine ⟨⟨_, hc⟩, ?_⟩
      rw [hc, hev]
      exact ⟨rfl, stateLookupEq_symm hs⟩
    | some ws2 =>
      -- p01 branch: ones1.length = 0, ws1 absent, ws2 arbitrary
      by_cases hrm : bitLen % 64 = 0
      · have hfit0 : InitFitOk ones1.length 0 ones2.length ws2.length := by
          simpa [unkCapOf] using hfit
        obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
          or_init_lp01z_all0_dzero s algTag bitLen ones1 ones2 ws2 hspec hfit0 halg3 hbl hleO2
            (by omega) hn0 hrm (hwzero none (some ws2))
        obtain ⟨f0b, hfb⟩ :=
          or_p01_empty_dzero_cEvalBody_outcomeLookupEq_evalFn s algTag bitLen ones1 ones2 ws2
            hspec hfit halg3 hbl hleO2 (by omega) hn0 hrm
        exact or_initShapeConclZeroObsEvalFn_of_parts
          (fun F hF => ⟨eR.st, hfc F hF⟩) hfb
      · have hrm' : bitLen % 64 ≠ 0 := hrm
        have hfit0 : InitFitOk ones1.length 0 ones2.length ws2.length := by
          simpa [unkCapOf] using hfit
        obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
          or_init_lp01z_all0_dzero_nz s algTag bitLen ones1 ones2 ws2 hspec hfit0 halg3 hbl hleO2
            (by omega) hn0 hrm' (hwzero none (some ws2))
        obtain ⟨f0b, hfb⟩ :=
          or_p01_empty_dzero_cEvalBody_outcomeLookupEq_evalFn_nz s algTag bitLen ones1 ones2 ws2
            hspec hfit halg3 hbl hleO2 (by omega) hn0 hrm'
        exact or_initShapeConclZeroObsEvalFn_of_parts
          (fun F hF => ⟨eR.st, hfc F hF⟩) hfb
  | some ws1 =>
    cases u2 with
    | none =>
      -- p10 branch
      by_cases hs0 : ws1.length = 0
      · by_cases hrm : bitLen % 64 = 0
        · have hfit0 : InitFitOk ones1.length ws1.length ones2.length 0 := by
            simpa [unkCapOf] using hfit
          obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
            or_init_lp10z_all0_dzero s algTag bitLen ones1 ones2 ws1 hspec hfit0 halg3 hbl hleO2
              (by omega) hn0 hs0 hrm (hwzero (some ws1) none)
          obtain ⟨f0b, hfb⟩ :=
            or_p10_empty_dzero_cEvalBody_outcomeLookupEq_evalFn s algTag bitLen ones1 ones2 ws1
              hspec hfit halg3 hbl hleO2 (by omega) hn0 hs0 hrm
          exact or_initShapeConclZeroObsEvalFn_of_parts
            (fun F hF => ⟨eR.st, hfc F hF⟩) hfb
        · have hrm' : bitLen % 64 ≠ 0 := hrm
          have hfit0 : InitFitOk ones1.length ws1.length ones2.length 0 := by
            simpa [unkCapOf] using hfit
          obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
            or_init_lp10z_all0_dzero_nz s algTag bitLen ones1 ones2 ws1 hspec hfit0 halg3 hbl hleO2
              (by omega) hn0 hs0 hrm' (hwzero (some ws1) none)
          obtain ⟨f0b, hfb⟩ :=
            or_p10_empty_dzero_cEvalBody_outcomeLookupEq_evalFn_nz s algTag bitLen ones1 ones2 ws1
              hspec hfit halg3 hbl hleO2 (by omega) hn0 hs0 hrm'
          exact or_initShapeConclZeroObsEvalFn_of_parts
            (fun F hF => ⟨eR.st, hfc F hF⟩) hfb
      · have hsne : ws1.length ≠ 0 := hs0
        by_cases hrm : bitLen % 64 = 0
        · have hfit0 : InitFitOk ones1.length ws1.length ones2.length 0 := by
            simpa [unkCapOf] using hfit
          obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
            or_init_lp10z_all0_zero s algTag bitLen ones1 ones2 ws1 hspec hfit0 halg3 hbl hleO2
              (by omega) hn0 hsne hrm (hwzero (some ws1) none)
          obtain ⟨f0b, hfb⟩ :=
            or_p10_empty_zero_cEvalBody_outcomeLookupEq_evalFn s algTag bitLen ones1 ones2 ws1
              hspec hfit halg3 hbl hleO2 (by omega) hn0 hsne hrm
          exact or_initShapeConclZeroObsEvalFn_of_parts
            (fun F hF => ⟨eR.st, hfc F hF⟩) hfb
        · have hrm' : bitLen % 64 ≠ 0 := hrm
          have hfit0 : InitFitOk ones1.length ws1.length ones2.length 0 := by
            simpa [unkCapOf] using hfit
          obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
            or_init_lp10z_all0_zero_nz s algTag bitLen ones1 ones2 ws1 hspec hfit0 halg3 hbl hleO2
              (by omega) hn0 hsne hrm' (hwzero (some ws1) none)
          obtain ⟨f0b, hfb⟩ :=
            or_p10_empty_zero_cEvalBody_outcomeLookupEq_evalFn_nz s algTag bitLen ones1 ones2 ws1
              hspec hfit halg3 hbl hleO2 (by omega) hn0 hsne hrm'
          exact or_initShapeConclZeroObsEvalFn_of_parts
            (fun F hF => ⟨eR.st, hfc F hF⟩) hfb
    | some ws2 =>
      -- p11 branch
      by_cases hs0 : ws1.length = 0
      · by_cases hrm : bitLen % 64 = 0
        · have hfit0 : InitFitOk ones1.length ws1.length ones2.length ws2.length := by
            simpa [unkCapOf] using hfit
          obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
            or_init_lp11z_all0_dzero s algTag bitLen ones1 ones2 ws1 ws2 hspec hfit0 halg3 hbl hleO2
              (by omega) (by omega) hn0 hs0 hrm (hwzero (some ws1) (some ws2))
          obtain ⟨f0b, hfb⟩ :=
            or_p11_empty_dzero_cEvalBody_outcomeLookupEq_evalFn s algTag bitLen ones1 ones2 ws1 ws2
              hspec hfit halg3 hbl hleO2 (by omega) (by omega) hn0 hs0 hrm
          exact or_initShapeConclZeroObsEvalFn_of_parts
            (fun F hF => ⟨eR.st, hfc F hF⟩) hfb
        · have hrm' : bitLen % 64 ≠ 0 := hrm
          have hfit0 : InitFitOk ones1.length ws1.length ones2.length ws2.length := by
            simpa [unkCapOf] using hfit
          obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
            or_init_lp11z_all0_dzero_nz s algTag bitLen ones1 ones2 ws1 ws2 hspec hfit0 halg3 hbl hleO2
              (by omega) (by omega) hn0 hs0 hrm' (hwzero (some ws1) (some ws2))
          obtain ⟨f0b, hfb⟩ :=
            or_p11_empty_dzero_cEvalBody_outcomeLookupEq_evalFn_nz s algTag bitLen ones1 ones2 ws1 ws2
              hspec hfit halg3 hbl hleO2 (by omega) (by omega) hn0 hs0 hrm'
          exact or_initShapeConclZeroObsEvalFn_of_parts
            (fun F hF => ⟨eR.st, hfc F hF⟩) hfb
      · have hsne : ws1.length ≠ 0 := hs0
        by_cases hrm : bitLen % 64 = 0
        · have hfit0 : InitFitOk ones1.length ws1.length ones2.length ws2.length := by
            simpa [unkCapOf] using hfit
          obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
            or_init_lp11z_all0_zero s algTag bitLen ones1 ones2 ws1 ws2 hspec hfit0 halg3 hbl hleO2
              (by omega) (by omega) hn0 hsne hrm (hwzero (some ws1) (some ws2))
          obtain ⟨f0b, hfb⟩ :=
            or_p11_empty_zero_cEvalBody_outcomeLookupEq_evalFn s algTag bitLen ones1 ones2 ws1 ws2
              hspec hfit halg3 hbl hleO2 (by omega) (by omega) hn0 hsne hrm
          exact or_initShapeConclZeroObsEvalFn_of_parts
            (fun F hF => ⟨eR.st, hfc F hF⟩) hfb
        · have hrm' : bitLen % 64 ≠ 0 := hrm
          have hfit0 : InitFitOk ones1.length ws1.length ones2.length ws2.length := by
            simpa [unkCapOf] using hfit
          obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
            or_init_lp11z_all0_zero_nz s algTag bitLen ones1 ones2 ws1 ws2 hspec hfit0 halg3 hbl hleO2
              (by omega) (by omega) hn0 hsne hrm' (hwzero (some ws1) (some ws2))
          obtain ⟨f0b, hfb⟩ :=
            or_p11_empty_zero_cEvalBody_outcomeLookupEq_evalFn_nz s algTag bitLen ones1 ones2 ws1 ws2
              hspec hfit halg3 hbl hleO2 (by omega) (by omega) hn0 hsne hrm'
          exact or_initShapeConclZeroObsEvalFn_of_parts
            (fun F hF => ⟨eR.st, hfc F hF⟩) hfb

end MirAlloc
