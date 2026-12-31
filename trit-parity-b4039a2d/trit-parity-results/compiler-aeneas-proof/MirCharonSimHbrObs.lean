import MirCharonSimOrEvalFnAlign
import MirCharonSimOrInitAlign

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

/-- Observational equality of machine states: identical heap bookkeeping and
identical results for every local lookup (local lists may differ by shadowed
duplicate bindings). -/
def StateLookupEq (s1 s2 : MState) : Prop :=
  s1.live = s2.live ∧ s1.nextPtr = s2.nextPtr ∧
  s1.allocLog = s2.allocLog ∧ s1.freeLog = s2.freeLog ∧
  (∀ k : Nat, lookupL s1.mem k = lookupL s2.mem k)

theorem stateLookupEq_refl (s : MState) : StateLookupEq s s := by
  simp [StateLookupEq]

theorem stateLookupEq_symm {s1 s2 : MState} (h : StateLookupEq s1 s2) : StateLookupEq s2 s1 := by
  rcases h with ⟨hl, hn, ha, hf, hk⟩
  exact ⟨hl.symm, hn.symm, ha.symm, hf.symm, fun k => (hk k).symm⟩

theorem stateLookupEq_trans {s1 s2 s3 : MState} (h12 : StateLookupEq s1 s2)
    (h23 : StateLookupEq s2 s3) : StateLookupEq s1 s3 := by
  rcases h12 with ⟨hl1, hn1, ha1, hf1, hk1⟩
  rcases h23 with ⟨hl2, hn2, ha2, hf2, hk2⟩
  exact ⟨hl1.trans hl2, hn1.trans hn2, ha1.trans ha2, hf1.trans hf2,
    fun k => (hk1 k).trans (hk2 k)⟩

/-- Lift state observational equality to whole outcomes. -/
def OutcomeLookupEq : Outcome → Outcome → Prop
  | .ok v1 s1, .ok v2 s2 => v1 = v2 ∧ StateLookupEq s1 s2
  | .panicked c1 b1 d1 s1, .panicked c2 b2 d2 s2 =>
      c1 = c2 ∧ b1 = b2 ∧ d1 = d2 ∧ StateLookupEq s1 s2
  | .ub c1 s1, .ub c2 s2 => c1 = c2 ∧ StateLookupEq s1 s2
  | .terminated c1 s1, .terminated c2 s2 => c1 = c2 ∧ StateLookupEq s1 s2
  | .outOfBudget s1, .outOfBudget s2 => StateLookupEq s1 s2
  | _, _ => False

/-- Generic transfer: if `cE F` and `eF F` are observationally equal for all
large `F`, then success at a given value with a state lookup-equivalent to `st`
transfers in both directions. -/
theorem outcome_ok_obs_bicond (cE eF : Nat → Outcome) (v : MVal) (st : MState) (F0 : Nat)
    (hbr : ∀ F, F0 ≤ F → OutcomeLookupEq (cE F) (eF F)) :
    (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F → ∃ s1 : MState, cE F = .ok v s1 ∧ StateLookupEq s1 st)
      ↔ (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F → ∃ s2 : MState, eF F = .ok v s2 ∧ StateLookupEq s2 st) := by
  constructor
  · rintro ⟨f0, hf0⟩
    refine ⟨max f0 F0, fun F hF => ?_⟩
    obtain ⟨s1, hc, hs1⟩ := hf0 F (le_trans (Nat.le_max_left f0 F0) hF)
    have hb := hbr F (le_trans (Nat.le_max_right f0 F0) hF)
    rw [hc] at hb
    cases he : eF F with
    | ok v2 s2 =>
        simp [OutcomeLookupEq, he] at hb
        rcases hb with ⟨rfl, h12⟩
        exact ⟨s2, rfl, stateLookupEq_trans (stateLookupEq_symm h12) hs1⟩
    | panicked _ _ _ _ => simp [OutcomeLookupEq, he] at hb
    | ub _ _ => simp [OutcomeLookupEq, he] at hb
    | terminated _ _ => simp [OutcomeLookupEq, he] at hb
    | outOfBudget _ => simp [OutcomeLookupEq, he] at hb
  · rintro ⟨f0, hf0⟩
    refine ⟨max f0 F0, fun F hF => ?_⟩
    obtain ⟨s2, he, hs2⟩ := hf0 F (le_trans (Nat.le_max_left f0 F0) hF)
    have hb := hbr F (le_trans (Nat.le_max_right f0 F0) hF)
    rw [he] at hb
    cases hc : cE F with
    | ok v1 s1 =>
        simp [OutcomeLookupEq, hc] at hb
        rcases hb with ⟨rfl, h12⟩
        exact ⟨s1, rfl, stateLookupEq_trans h12 hs2⟩
    | panicked _ _ _ _ => simp [OutcomeLookupEq, hc] at hb
    | ub _ _ => simp [OutcomeLookupEq, hc] at hb
    | terminated _ _ => simp [OutcomeLookupEq, hc] at hb
    | outOfBudget _ => simp [OutcomeLookupEq, hc] at hb

/-- Duplicate `setLocal` on the same key is observationally invisible to `lookupL`. -/
theorem lookupL_setLocal_shadow (mem : List (Nat × MVal)) (k : Nat) (v1 v2 : MVal) (j : Nat) :
    lookupL (setLocal (setLocal mem k v1) k v2) j =
      lookupL (setLocal mem k v2) j := by
  by_cases hj : j = k
  · subst hj
    simp [setLocal, lookupL]
  · simp [setLocal, lookupL, hj, Ne.symm hj]

/-- Corrected observational bridge on the bb branch: though the literal
MState.mem lists differ (single vs double T_SELF cons), the cEval and evalFn
outcomes agree on the returned value and on every local lookup (as well as all
other MState fields). -/
theorem or_bb_cEvalBody_lookupEq_evalFn (c : CaseInput) (hOr : c.isOr = true)
    (hbl : c.bitLen1 = c.bitLen2)
    (s : MState) (hI : InitStateSpec s c.bitLen1 c.bitLen2 c.ones1 c.unk1 c.ones2 c.unk2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hunk1 : c.unk1 = none) (hunk2 : c.unk2 = none)
    (halg3 : c.algTag < 3)
    (hbl64 : c.bitLen1 < 18446744073709551616)
    (hle : c.ones1.length ≤ c.ones2.length)
    (hnu1 : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (h0 : c.ones1.length ≠ 0)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (halg64 : c.algTag < 18446744073709551616) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq
        (cEvalBody F charonAst_did13 s (makeArgs c.algTag))
        (evalFn PROG F FID_OR s (makeArgs c.algTag)) := by
  have hce := or_assign_shape_cEvalBody_total c hOr hbl s hI hfit halg3 hbl64 hle hnu1 hnu2 h0
  have hce' : ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      cEvalBody F charonAst_did13 s (makeArgs c.algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []])
          (orFState c.bitLen1 c.algTag DO_SELF c.ones1.length c.ones1.length c.ones1 c.ones2 [] [] 0 c.ones1.length s) := by
    by_cases hmod : c.bitLen1 % 64 = 0
    · simpa [or_initShapeConcl, hunk1, hunk2, hmod] using hce
    · simpa [or_initShapeConcl, hunk1, hunk2, hmod] using hce
  rcases hce' with ⟨f0c, hf0c⟩
  have hx_bO1 : 1048576 + 8 * c.ones1.length ≤ 4194304 := by
    simpa [cDO_SELF, cDU_SELF] using hfit.bO1
  have hx_bU1 : 4194304 + 8 * 0 ≤ 7340032 := by
    simpa [hunk1, cDU_SELF, cDO_OTHER, unkCapOf] using hfit.bU1
  have hx_bO2 : 7340032 + 8 * c.ones2.length ≤ 10485760 := by
    simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
  have hx_bU2 : 10485760 + 8 * 0 ≤ 4294967296 := by
    simpa [hunk2, cDU_OTHER, cHEAP_LO, unkCapOf] using hfit.bU2
  have hI' : InitStateSpec s c.bitLen1 c.bitLen1 c.ones1 none c.ones2 none := by
    rw [← hbl] at hI
    rw [hunk1, hunk2] at hI
    exact hI
  have hfit' : InitFitOk c.ones1.length (unkCapOf none) c.ones2.length (unkCapOf none) := by
    simpa [hunk1, hunk2] using hfit
  refine ⟨max f0c (140 * c.ones1.length + 1553), fun F hF => ?_⟩
  have hFc : f0c ≤ F := by omega
  have hF2 : 115 * c.ones1.length + 1029 ≤ F := by omega
  have hc := hf0c F hFc
  have he := or_arb_ok_full_evalFn_bb (bitLen := c.bitLen1) (algTag := c.algTag)
    (ones1 := c.ones1) (ones2 := c.ones2) (ws1 := ([] : List W)) (ws2 := ([] : List W))
    hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl64 hnm1 hnm2 (by simp) (by simp) hfit' halg64 halg3
    (by omega) hle s hI' F hF2
  let base := loopStateAt_or_bb c.bitLen1 c.algTag c.ones1 c.ones2 ([] : List W) ([] : List W) 0 (c.ones1.length) s
  let v1 := MVal.prod [(MVal.u ((BitVec.ofNat 64 c.bitLen1))),
    (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DO_SELF) [] false)),
      (MVal.u ((BitVec.ofNat 64 c.ones1.length))), (MVal.prod [])]), (MVal.prod [])]),
      (MVal.u ((BitVec.ofNat 64 c.ones1.length)))]), MVal.undef]
  let tri := orFTri c.bitLen1 DO_SELF c.ones1.length c.ones1.length
  let s1 := orFState c.bitLen1 c.algTag DO_SELF c.ones1.length c.ones1.length c.ones1 c.ones2 [] [] 0 c.ones1.length s
  let s2 := { { base with mem := setLocal base.mem T_SELF v1 } with
    mem := setLocal { base with mem := setLocal base.mem T_SELF v1 }.mem T_SELF tri }
  have htri : tri = MVal.prod [(MVal.u ((BitVec.ofNat 64 c.bitLen1))),
    (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DO_SELF) [] false)),
      (MVal.u ((BitVec.ofNat 64 c.ones1.length))), (MVal.prod [])]), (MVal.prod [])]),
      (MVal.u ((BitVec.ofNat 64 c.ones1.length)))]), (MVal.opt none)] := rfl
  have he' : evalFn PROG F FID_OR s (makeArgs c.algTag) = .ok (MVal.en 0 [MVal.prod []]) s2 := by
    simpa [s2, base, v1, tri, htri] using he
  have hstate : StateLookupEq s1 s2 := by
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · simp [s1, s2, orFState, base]
    · simp [s1, s2, orFState, base]
    · simp [s1, s2, orFState, base]
    · simp [s1, s2, orFState, base]
    · intro j
      simp [s1, s2, orFState, base, tri, v1, lookupL_setLocal_shadow]
  show OutcomeLookupEq (cEvalBody F charonAst_did13 s (makeArgs c.algTag))
    (evalFn PROG F FID_OR s (makeArgs c.algTag))
  rw [hc, he']
  exact ⟨rfl, hstate⟩

/-- Corrected bb-branch shape conclusion on the evalFn side: `evalFn` returns
the same value as the cEval shape theorem, with its final state lookup-equivalent
to `orFState`. -/
theorem or_bb_evalFn_obs_shape (c : CaseInput) (hOr : c.isOr = true)
    (hbl : c.bitLen1 = c.bitLen2)
    (s : MState) (hI : InitStateSpec s c.bitLen1 c.bitLen2 c.ones1 c.unk1 c.ones2 c.unk2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hunk1 : c.unk1 = none) (hunk2 : c.unk2 = none)
    (halg3 : c.algTag < 3)
    (hbl64 : c.bitLen1 < 18446744073709551616)
    (hle : c.ones1.length ≤ c.ones2.length)
    (hnu1 : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (h0 : c.ones1.length ≠ 0)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (halg64 : c.algTag < 18446744073709551616) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      ∃ s2 : MState,
        evalFn PROG F FID_OR s (makeArgs c.algTag) =
          Outcome.ok (MVal.en 0 [MVal.prod []]) s2 ∧
        StateLookupEq s2
          (orFState c.bitLen1 c.algTag DO_SELF c.ones1.length c.ones1.length
            c.ones1 c.ones2 [] [] 0 c.ones1.length s) := by
  have hce := or_assign_shape_cEvalBody_total c hOr hbl s hI hfit halg3 hbl64 hle hnu1 hnu2 h0
  have hce' : ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      cEvalBody F charonAst_did13 s (makeArgs c.algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []])
          (orFState c.bitLen1 c.algTag DO_SELF c.ones1.length c.ones1.length
            c.ones1 c.ones2 [] [] 0 c.ones1.length s) := by
    by_cases hmod : c.bitLen1 % 64 = 0
    · simpa [or_initShapeConcl, hunk1, hunk2, hmod] using hce
    · simpa [or_initShapeConcl, hunk1, hunk2, hmod] using hce
  rcases hce' with ⟨f0c, hf0c⟩
  obtain ⟨f0b, hf0b⟩ := or_bb_cEvalBody_lookupEq_evalFn c hOr hbl s hI hfit hunk1 hunk2
    halg3 hbl64 hle hnu1 hnu2 h0 hnm1 hnm2 hws1lt hws2lt halg64
  refine ⟨max f0c f0b, fun F hF => ?_⟩
  have hc := hf0c F (le_trans (Nat.le_max_left f0c f0b) hF)
  have hb := hf0b F (le_trans (Nat.le_max_right f0c f0b) hF)
  rw [hc] at hb
  cases he : evalFn PROG F FID_OR s (makeArgs c.algTag) with
  | ok v2 s2 =>
      simp [OutcomeLookupEq, he] at hb
      rcases hb with ⟨rfl, h12⟩
      exact ⟨s2, rfl, stateLookupEq_symm h12⟩
  | panicked _ _ _ _ => simp [OutcomeLookupEq, he] at hb
  | ub _ _ => simp [OutcomeLookupEq, he] at hb
  | terminated _ _ => simp [OutcomeLookupEq, he] at hb
  | outOfBudget _ => simp [OutcomeLookupEq, he] at hb

end MirAlloc
