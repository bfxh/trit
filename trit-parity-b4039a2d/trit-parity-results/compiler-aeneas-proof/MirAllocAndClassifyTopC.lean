import MirAllocAndClassBrBB
import MirAllocAndClassBrP10
import MirAllocAndClassBrP01
import MirAllocAndClassBrP11
import MirAllocClassDefsC
import MirAllocShapeExact
import MirAllocAndForallTop
import MirAllocWholeBridge
import MirAllocHeapAcct
import MirAllocAndTopPure

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem and_assign_classify_shape_eq_evalFn (c : CaseInput) (hOr : c.isOr = false) (hbl : c.bitLen1 = c.bitLen2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (halg64 : c.algTag < 18446744073709551616) :
    ∀ f, ((140 * c.ones1.length + 1553)) ≤ f → ((RunGoodOn c (evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag))) ∨ ((∃ s_fin : MState, evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7043 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ ((∃ s_fin : MState, evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7046 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ ((∃ s_fin : MState, evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7050 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ (∃ s_fin : MState, evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag) = .ub UB_UNREACH s_fin))))) := by
  intro f hf
  cases c with
  | mk isOr b1 o1 u1 b2 o2 u2 a fuel =>
    dsimp only at hOr hbl hfit hhl hnm1 hnm2 hws1lt hws2lt halg64 ⊢
    subst isOr
    subst b2
    cases u1 with
    | none =>
      cases u2 with
      | none =>
          try dsimp only at hf ⊢
          have hx_bO1 : 1048576 + 8 * o1.length ≤ 4194304 := by simpa [cDO_SELF, cDU_SELF] using hfit.bO1
          have hx_bU1 : 4194304 + 8 * 0 ≤ 7340032 := by simpa [cDU_SELF, cDO_OTHER, unkCapOf] using hfit.bU1
          have hx_bO2 : 7340032 + 8 * o2.length ≤ 10485760 := by simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
          have hx_bU2 : 10485760 + 8 * 0 ≤ 4294967296 := by simpa [cDU_OTHER, cHEAP_LO, unkCapOf] using hfit.bU2
          have hx_hl : b1 < 18446744073709551616 := hhl
          have hx_nm : o1.length ≤ 1152921504606846975 := hnm1
          have hx_nm2 : o2.length ≤ 1152921504606846975 := hnm2
          have hx_ws1lt : ([] : List W).length < 18446744073709551616 := by simp
          have hx_ws2lt : ([] : List W).length < 18446744073709551616 := by simp
          have hfit_c : InitFitOk o1.length (unkCapOf none) o2.length (unkCapOf none) := hfit
          have h5 := (and_tag_classify_evalFn_bb (bitLen := b1) (algTag := a) (ones1 := o1) (ones2 := o2) (ws1 := ([] : List W)) (ws2 := ([] : List W)) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit_c) (halg64 := halg64)) f (by omega)
          rcases h5 with h | h | h | h | h
          · exact (Or.inl ((runGoodOn_fuel_irrel false b1 o1 none b1 o2 none a f fuel _).mp h))
          · exact (Or.inr (Or.inl h))
          · exact (Or.inr (Or.inr (Or.inl h)))
          · exact (Or.inr (Or.inr (Or.inr (Or.inl h))))
          · exact (Or.inr (Or.inr (Or.inr (Or.inr h))))
      | some ws2 =>
          try dsimp only at hf ⊢
          have hx_bO1 : 1048576 + 8 * o1.length ≤ 4194304 := by simpa [cDO_SELF, cDU_SELF] using hfit.bO1
          have hx_bU1 : 4194304 + 8 * 0 ≤ 7340032 := by simpa [cDU_SELF, cDO_OTHER, unkCapOf] using hfit.bU1
          have hx_bO2 : 7340032 + 8 * o2.length ≤ 10485760 := by simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
          have hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296 := by simpa [cDU_OTHER, cHEAP_LO, unkCapOf] using hfit.bU2
          have hx_hl : b1 < 18446744073709551616 := hhl
          have hx_nm : o1.length ≤ 1152921504606846975 := hnm1
          have hx_nm2 : o2.length ≤ 1152921504606846975 := hnm2
          have hx_ws1lt : ([] : List W).length < 18446744073709551616 := by simp
          have hx_ws2lt : ws2.length < 18446744073709551616 := hws2lt ws2 rfl
          have hfit_c : InitFitOk o1.length (unkCapOf none) o2.length (unkCapOf (some ws2)) := hfit
          have h5 := (and_tag_classify_evalFn_p01 (bitLen := b1) (algTag := a) (ones1 := o1) (ones2 := o2) (ws1 := ([] : List W)) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit_c) (halg64 := halg64)) f (by omega)
          rcases h5 with h | h | h | h | h
          · exact (Or.inl ((runGoodOn_fuel_irrel false b1 o1 none b1 o2 (some ws2) a f fuel _).mp h))
          · exact (Or.inr (Or.inl h))
          · exact (Or.inr (Or.inr (Or.inl h)))
          · exact (Or.inr (Or.inr (Or.inr (Or.inl h))))
          · exact (Or.inr (Or.inr (Or.inr (Or.inr h))))
    | some ws1 =>
      cases u2 with
      | none =>
          try dsimp only at hf ⊢
          have hx_bO1 : 1048576 + 8 * o1.length ≤ 4194304 := by simpa [cDO_SELF, cDU_SELF] using hfit.bO1
          have hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032 := by simpa [cDU_SELF, cDO_OTHER, unkCapOf] using hfit.bU1
          have hx_bO2 : 7340032 + 8 * o2.length ≤ 10485760 := by simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
          have hx_bU2 : 10485760 + 8 * 0 ≤ 4294967296 := by simpa [cDU_OTHER, cHEAP_LO, unkCapOf] using hfit.bU2
          have hx_hl : b1 < 18446744073709551616 := hhl
          have hx_nm : o1.length ≤ 1152921504606846975 := hnm1
          have hx_nm2 : o2.length ≤ 1152921504606846975 := hnm2
          have hx_ws1lt : ws1.length < 18446744073709551616 := hws1lt ws1 rfl
          have hx_ws2lt : ([] : List W).length < 18446744073709551616 := by simp
          have hfit_c : InitFitOk o1.length (unkCapOf (some ws1)) o2.length (unkCapOf none) := hfit
          have h5 := (and_tag_classify_evalFn_p10 (bitLen := b1) (algTag := a) (ones1 := o1) (ones2 := o2) (ws1 := ws1) (ws2 := ([] : List W)) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit_c) (halg64 := halg64)) f (by omega)
          rcases h5 with h | h | h | h | h
          · exact (Or.inl ((runGoodOn_fuel_irrel false b1 o1 (some ws1) b1 o2 none a f fuel _).mp h))
          · exact (Or.inr (Or.inl h))
          · exact (Or.inr (Or.inr (Or.inl h)))
          · exact (Or.inr (Or.inr (Or.inr (Or.inl h))))
          · exact (Or.inr (Or.inr (Or.inr (Or.inr h))))
      | some ws2 =>
          try dsimp only at hf ⊢
          have hx_bO1 : 1048576 + 8 * o1.length ≤ 4194304 := by simpa [cDO_SELF, cDU_SELF] using hfit.bO1
          have hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032 := by simpa [cDU_SELF, cDO_OTHER, unkCapOf] using hfit.bU1
          have hx_bO2 : 7340032 + 8 * o2.length ≤ 10485760 := by simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
          have hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296 := by simpa [cDU_OTHER, cHEAP_LO, unkCapOf] using hfit.bU2
          have hx_hl : b1 < 18446744073709551616 := hhl
          have hx_nm : o1.length ≤ 1152921504606846975 := hnm1
          have hx_nm2 : o2.length ≤ 1152921504606846975 := hnm2
          have hx_ws1lt : ws1.length < 18446744073709551616 := hws1lt ws1 rfl
          have hx_ws2lt : ws2.length < 18446744073709551616 := hws2lt ws2 rfl
          have hfit_c : InitFitOk o1.length (unkCapOf (some ws1)) o2.length (unkCapOf (some ws2)) := hfit
          have h5 := (and_tag_classify_evalFn_p11 (bitLen := b1) (algTag := a) (ones1 := o1) (ones2 := o2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit_c) (halg64 := halg64)) f (by omega)
          rcases h5 with h | h | h | h | h
          · exact (Or.inl ((runGoodOn_fuel_irrel false b1 o1 (some ws1) b1 o2 (some ws2) a f fuel _).mp h))
          · exact (Or.inr (Or.inl h))
          · exact (Or.inr (Or.inr (Or.inl h)))
          · exact (Or.inr (Or.inr (Or.inr (Or.inl h))))
          · exact (Or.inr (Or.inr (Or.inr (Or.inr h))))


theorem and_assign_classify_shape_eq_parsed (c : CaseInput) (hOr : c.isOr = false) (hbl : c.bitLen1 = c.bitLen2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (halg64 : c.algTag < 18446744073709551616) :
    ∀ f, ((140 * c.ones1.length + 1553)) ≤ f → ((RunGoodOn c (evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag))) ∨ ((∃ s_fin : MState, evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7043 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ ((∃ s_fin : MState, evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7046 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ ((∃ s_fin : MState, evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7050 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ (∃ s_fin : MState, evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) = .ub UB_UNREACH s_fin))))) := by
  intro f hf
  simp only [evalParsedFromWhole_eq]
  exact (and_assign_classify_shape_eq_evalFn c hOr hbl hfit hhl hnm1 hnm2 hws1lt hws2lt halg64 f hf)


theorem and_assign_total_classify_evalFn (c : CaseInput) (hOr : c.isOr = false)     (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616) (hhl2 : c.bitLen2 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (halg64 : c.algTag < 18446744073709551616) :
    ∀ f, ((140 * c.ones1.length + 1553)) ≤ f → ((evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag) = .ok (MVal.en 1 [.prod [.u (BitVec.ofNat 64 c.bitLen1), .u (BitVec.ofNat 64 c.bitLen2)]]) (s0Of c)) ∨ (((c.bitLen1 = c.bitLen2 ∧ RunGoodOn c (evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag)))) ∨ ((∃ s_fin : MState, evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7043 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ ((∃ s_fin : MState, evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7046 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ ((∃ s_fin : MState, evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7050 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ (∃ s_fin : MState, evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag) = .ub UB_UNREACH s_fin)))))) := by
  intro f hf
  by_cases hbl : c.bitLen1 = c.bitLen2
  · have h5 := (and_assign_classify_shape_eq_evalFn c hOr hbl hfit hhl hnm1 hnm2 hws1lt hws2lt halg64 f hf)
    rcases h5 with h | h | h | h | h
    · exact (Or.inr (Or.inl (And.intro hbl h)))
    · exact (Or.inr (Or.inr (Or.inl h)))
    · exact (Or.inr (Or.inr (Or.inr (Or.inl h))))
    · exact (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl h)))))
    · exact (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr h)))))
  · have he := (and_shape_err_exact_evalFn_s0 (fuel := f) c hbl hhl hhl2 (by omega))
    exact (Or.inl he)


theorem and_assign_total_classify_parsed (c : CaseInput) (hOr : c.isOr = false)     (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616) (hhl2 : c.bitLen2 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (halg64 : c.algTag < 18446744073709551616) :
    ∀ f, ((140 * c.ones1.length + 1553)) ≤ f → ((evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) = .ok (MVal.en 1 [.prod [.u (BitVec.ofNat 64 c.bitLen1), .u (BitVec.ofNat 64 c.bitLen2)]]) (s0Of c)) ∨ (((c.bitLen1 = c.bitLen2 ∧ RunGoodOn c (evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag)))) ∨ ((∃ s_fin : MState, evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7043 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ ((∃ s_fin : MState, evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7046 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ ((∃ s_fin : MState, evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) = .panicked 7050 [23] (oobDropList c.unk1 c.unk2) s_fin) ∨ (∃ s_fin : MState, evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) = .ub UB_UNREACH s_fin)))))) := by
  intro f hf
  simp only [evalParsedFromWhole_eq]
  exact (and_assign_total_classify_evalFn c hOr hfit hhl hhl2 hnm1 hnm2 hws1lt hws2lt halg64 f hf)


end MirAlloc
