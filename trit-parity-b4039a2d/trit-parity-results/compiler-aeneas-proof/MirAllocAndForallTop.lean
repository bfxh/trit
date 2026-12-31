import MirAllocAndTopBB
import MirAllocAndTopP10
import MirAllocAndTopP01
import MirAllocAndTopP11
import MirAllocHeapAcct
import MirAllocAndTopPure
import MirAllocWholeBridge
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
theorem runGoodOn_fuel_irrel (isOr : Bool) (b1 : Nat) (o1 : List W) (u1 : Option (List W))
    (b2 : Nat) (o2 : List W) (u2 : Option (List W)) (a f1 f2 : Nat) (r : Outcome) :
    RunGoodOn (CaseInput.mk isOr b1 o1 u1 b2 o2 u2 a f1) r ↔
      RunGoodOn (CaseInput.mk isOr b1 o1 u1 b2 o2 u2 a f2) r := by
  unfold RunGoodOn
  cases r <;> simp only [okFieldsProp, errFieldsProp, s0Of, expectedAllocCount, otherLiveProp, otherLiveListOf]

theorem and_assign_forall_ok_evalFn (c : CaseInput)    (hOr : c.isOr = false) (hbl : c.bitLen1 = c.bitLen2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length)
    (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616) :
    ∀ f, (120 * c.ones1.length + 552) ≤ f → RunGoodOn c (evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag)) := by
  cases c with
  | mk isOr b1 o1 u1 b2 o2 u2 a fuel =>
    dsimp only at hOr hbl hfit hhl hnm1 hnm2 hn12 halg hu1l hu2l hws1lt hws2lt ⊢
    subst isOr
    subst b2
    intro f hf
    cases u1 with
    | none =>
      cases u2 with
      | none =>
        have hx_bO1 : 1048576 + 8 * o1.length ≤ 4194304 := by
          simpa [cDO_SELF, cDU_SELF] using hfit.bO1
        have hx_bU1 : 4194304 + 8 * 0 ≤ 7340032 := by
          simpa [cDU_SELF, cDO_OTHER, unkCapOf] using hfit.bU1
        have hx_bO2 : 7340032 + 8 * o2.length ≤ 10485760 := by
          simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
        have hx_bU2 : 10485760 + 8 * 0 ≤ 4294967296 := by
          simpa [cDU_OTHER, cHEAP_LO, unkCapOf] using hfit.bU2
        have hx_hl : b1 < 18446744073709551616 := by
          exact hhl
        have hx_nm : o1.length ≤ 1152921504606846975 := by
          exact hnm1
        have hx_nm2 : o2.length ≤ 1152921504606846975 := by
          exact hnm2
        have hx_n12 : o1.length ≤ o2.length := by
          exact hn12
        have hx_halg : a < 3 := by
          exact halg
        have hx_ws1lt : ([] : List W).length < 18446744073709551616 := by
          simp
        have hx_ws2lt : ([] : List W).length < 18446744073709551616 := by
          simp
        have hfit_c : InitFitOk o1.length (unkCapOf none) o2.length (unkCapOf none) := hfit
        exact (runGoodOn_fuel_irrel false b1 o1 none b1 o2 none a 0 fuel _).mp (and_assign_top_bb (bitLen := b1) (algTag := a) (ones1 := o1) (ones2 := o2) (ws1 := ([] : List W)) (ws2 := ([] : List W)) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_n12 := hx_n12) (hx_halg := hx_halg) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit_c) f (by omega))
      | some ws2 =>
        have hx_bO1 : 1048576 + 8 * o1.length ≤ 4194304 := by
          simpa [cDO_SELF, cDU_SELF] using hfit.bO1
        have hx_bU1 : 4194304 + 8 * 0 ≤ 7340032 := by
          simpa [cDU_SELF, cDO_OTHER, unkCapOf] using hfit.bU1
        have hx_bO2 : 7340032 + 8 * o2.length ≤ 10485760 := by
          simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
        have hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296 := by
          simpa [cDU_OTHER, cHEAP_LO, unkCapOf] using hfit.bU2
        have hx_hl : b1 < 18446744073709551616 := by
          exact hhl
        have hx_nm : o1.length ≤ 1152921504606846975 := by
          exact hnm1
        have hx_nm2 : o2.length ≤ 1152921504606846975 := by
          exact hnm2
        have hx_n12 : o1.length ≤ o2.length := by
          exact hn12
        have hx_halg : a < 3 := by
          exact halg
        have hx_u2l : o1.length ≤ ws2.length := by
          exact hu2l ws2 rfl
        have hx_ws1lt : ([] : List W).length < 18446744073709551616 := by
          simp
        have hx_ws2lt : ws2.length < 18446744073709551616 := by
          exact hws2lt ws2 rfl
        have hfit_c : InitFitOk o1.length (unkCapOf none) o2.length (unkCapOf (some ws2)) := hfit
        exact (runGoodOn_fuel_irrel false b1 o1 none b1 o2 (some ws2) a 0 fuel _).mp (and_assign_top_p01 (bitLen := b1) (algTag := a) (ones1 := o1) (ones2 := o2) (ws1 := ([] : List W)) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_n12 := hx_n12) (hx_halg := hx_halg) (hx_u2l := hx_u2l) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit_c) f (by omega))
    | some ws1 =>
      cases u2 with
      | none =>
        have hx_bO1 : 1048576 + 8 * o1.length ≤ 4194304 := by
          simpa [cDO_SELF, cDU_SELF] using hfit.bO1
        have hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032 := by
          simpa [cDU_SELF, cDO_OTHER, unkCapOf] using hfit.bU1
        have hx_bO2 : 7340032 + 8 * o2.length ≤ 10485760 := by
          simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
        have hx_bU2 : 10485760 + 8 * 0 ≤ 4294967296 := by
          simpa [cDU_OTHER, cHEAP_LO, unkCapOf] using hfit.bU2
        have hx_hl : b1 < 18446744073709551616 := by
          exact hhl
        have hx_nm : o1.length ≤ 1152921504606846975 := by
          exact hnm1
        have hx_nm2 : o2.length ≤ 1152921504606846975 := by
          exact hnm2
        have hx_n12 : o1.length ≤ o2.length := by
          exact hn12
        have hx_halg : a < 3 := by
          exact halg
        have hx_u1l : o1.length ≤ ws1.length := by
          exact hu1l ws1 rfl
        have hx_ws1lt : ws1.length < 18446744073709551616 := by
          exact hws1lt ws1 rfl
        have hx_ws2lt : ([] : List W).length < 18446744073709551616 := by
          simp
        have hfit_c : InitFitOk o1.length (unkCapOf (some ws1)) o2.length (unkCapOf none) := hfit
        exact (runGoodOn_fuel_irrel false b1 o1 (some ws1) b1 o2 none a 0 fuel _).mp (and_assign_top_p10 (bitLen := b1) (algTag := a) (ones1 := o1) (ones2 := o2) (ws1 := ws1) (ws2 := ([] : List W)) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_n12 := hx_n12) (hx_halg := hx_halg) (hx_u1l := hx_u1l) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit_c) f (by omega))
      | some ws2 =>
        have hx_bO1 : 1048576 + 8 * o1.length ≤ 4194304 := by
          simpa [cDO_SELF, cDU_SELF] using hfit.bO1
        have hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032 := by
          simpa [cDU_SELF, cDO_OTHER, unkCapOf] using hfit.bU1
        have hx_bO2 : 7340032 + 8 * o2.length ≤ 10485760 := by
          simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
        have hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296 := by
          simpa [cDU_OTHER, cHEAP_LO, unkCapOf] using hfit.bU2
        have hx_hl : b1 < 18446744073709551616 := by
          exact hhl
        have hx_nm : o1.length ≤ 1152921504606846975 := by
          exact hnm1
        have hx_nm2 : o2.length ≤ 1152921504606846975 := by
          exact hnm2
        have hx_n12 : o1.length ≤ o2.length := by
          exact hn12
        have hx_halg : a < 3 := by
          exact halg
        have hx_u1l : o1.length ≤ ws1.length := by
          exact hu1l ws1 rfl
        have hx_u2l : o1.length ≤ ws2.length := by
          exact hu2l ws2 rfl
        have hx_ws1lt : ws1.length < 18446744073709551616 := by
          exact hws1lt ws1 rfl
        have hx_ws2lt : ws2.length < 18446744073709551616 := by
          exact hws2lt ws2 rfl
        have hfit_c : InitFitOk o1.length (unkCapOf (some ws1)) o2.length (unkCapOf (some ws2)) := hfit
        exact (runGoodOn_fuel_irrel false b1 o1 (some ws1) b1 o2 (some ws2) a 0 fuel _).mp (and_assign_top_p11 (bitLen := b1) (algTag := a) (ones1 := o1) (ones2 := o2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_n12 := hx_n12) (hx_halg := hx_halg) (hx_u1l := hx_u1l) (hx_u2l := hx_u2l) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit_c) f (by omega))

theorem and_assign_forall_runGood (c : CaseInput)    (hOr : c.isOr = false) (hbl : c.bitLen1 = c.bitLen2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length)
    (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (hfuel : (120 * c.ones1.length + 552) ≤ c.fuel) : RunGood c := by
  have h := and_assign_forall_ok_evalFn c (hOr := hOr) (hbl := hbl) (hfit := hfit) (hhl := hhl) (hnm1 := hnm1) (hnm2 := hnm2) (hn12 := hn12) (halg := halg) (hu1l := hu1l) (hu2l := hu2l) (hws1lt := hws1lt) (hws2lt := hws2lt) c.fuel hfuel
  simpa [RunGood, runOfCase, hOr] using h

theorem and_assign_forall_parsed_ok (c : CaseInput)    (hOr : c.isOr = false) (hbl : c.bitLen1 = c.bitLen2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length)
    (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (hfuel : (120 * c.ones1.length + 552) ≤ c.fuel) :
    RunGoodOn c (evalParsedFromWhole c.fuel FID_AND (s0Of c) (makeArgs c.algTag)) := by
  have h := and_assign_forall_ok_evalFn c (hOr := hOr) (hbl := hbl) (hfit := hfit) (hhl := hhl) (hnm1 := hnm1) (hnm2 := hnm2) (hn12 := hn12) (halg := halg) (hu1l := hu1l) (hu2l := hu2l) (hws1lt := hws1lt) (hws2lt := hws2lt) c.fuel hfuel
  rw [evalParsedFromWhole_eq]
  exact h

end MirAlloc
