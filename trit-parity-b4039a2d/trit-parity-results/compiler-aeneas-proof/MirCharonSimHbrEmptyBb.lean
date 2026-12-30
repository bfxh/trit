import MirCharonSimOrHbrObs
import MirCharonSimAndHbrObsBb

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySimpa false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

theorem or_bb_empty_cEvalBody_lookupEq_evalFn (c : CaseInput) (hOr : c.isOr = true)
    (hbl : c.bitLen1 = c.bitLen2)
    (s : MState) (hI : InitStateSpec s c.bitLen1 c.bitLen2 c.ones1 c.unk1 c.ones2 c.unk2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hunk1 : c.unk1 = none) (hunk2 : c.unk2 = none)
    (halg3 : c.algTag < 3)
    (hbl64 : c.bitLen1 < 18446744073709551616)
    (hle : c.ones1.length ≤ c.ones2.length)
    (hnu1 : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hn0 : c.ones1.length = 0)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (halg64 : c.algTag < 18446744073709551616) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq
        (cEvalBody F charonAst_did13 s (makeArgs c.algTag))
        (evalFn PROG F FID_OR s (makeArgs c.algTag)) := by
  have hI' : InitStateSpec s c.bitLen1 c.bitLen1 c.ones1 none c.ones2 none := by
    rw [← hbl] at hI; rw [hunk1, hunk2] at hI; exact hI
  have hfit' : InitFitOk c.ones1.length (unkCapOf none) c.ones2.length (unkCapOf none) := by
    simpa [hunk1, hunk2] using hfit
  have hce := or_init_bb_total s c.algTag c.bitLen1 c.ones1 c.ones2 hI' hfit' halg3 hbl64 hle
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
  refine ⟨max f0c (20 * c.ones1.length + 1013), fun F hF => ?_⟩
  have hFc : f0c ≤ F := by omega
  have hF2 : 20 * c.ones1.length + 1013 ≤ F := by omega
  have hc := hf0c F hFc
  have he := or_arb_ok_empty_evalFn_bb (bitLen := c.bitLen1) (algTag := c.algTag)
    (ones1 := c.ones1) (ones2 := c.ones2) (ws1 := ([] : List W)) (ws2 := ([] : List W))
    hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl64 hnm1 hnm2 (by simp) (by simp) hfit' halg64 hn0 s hI' F hF2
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

theorem and_bb_empty_cEvalBody_lookupEq_evalFn (c : CaseInput) (hOr : c.isOr = false)
    (hbl : c.bitLen1 = c.bitLen2)
    (s : MState) (hI : InitStateSpec s c.bitLen1 c.bitLen2 c.ones1 c.unk1 c.ones2 c.unk2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hunk1 : c.unk1 = none) (hunk2 : c.unk2 = none)
    (halg3 : c.algTag < 3)
    (hbl64 : c.bitLen1 < 18446744073709551616)
    (hle : c.ones1.length ≤ c.ones2.length)
    (hnu1 : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hn0 : c.ones1.length = 0)
    (hnm1 : c.ones1.length ≤ 1152921504606846975)
    (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (halg64 : c.algTag < 18446744073709551616) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq
        (cEvalBody F charonAst_did12 s (makeArgs c.algTag))
        (evalFn PROG F FID_AND s (makeArgs c.algTag)) := by
  have hI' : InitStateSpec s c.bitLen1 c.bitLen1 c.ones1 none c.ones2 none := by
    rw [← hbl] at hI; rw [hunk1, hunk2] at hI; exact hI
  have hfit' : InitFitOk c.ones1.length (unkCapOf none) c.ones2.length (unkCapOf none) := by
    simpa [hunk1, hunk2] using hfit
  have hce := init_bb_total s c.algTag c.bitLen1 c.ones1 c.ones2 hI' hfit' halg3 hbl64 hle
  have hce' : ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      cEvalBody F charonAst_did12 s (makeArgs c.algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []])
          (andFState c.bitLen1 c.algTag DO_SELF c.ones1.length c.ones1.length c.ones1 c.ones2 [] [] 0 c.ones1.length s) := by
    by_cases hmod : c.bitLen1 % 64 = 0
    · simpa [initShapeConcl, hunk1, hunk2, hmod] using hce
    · simpa [initShapeConcl, hunk1, hunk2, hmod] using hce
  rcases hce' with ⟨f0c, hf0c⟩
  have hx_bO1 : 1048576 + 8 * c.ones1.length ≤ 4194304 := by
    simpa [cDO_SELF, cDU_SELF] using hfit.bO1
  have hx_bU1 : 4194304 + 8 * 0 ≤ 7340032 := by
    simpa [hunk1, cDU_SELF, cDO_OTHER, unkCapOf] using hfit.bU1
  have hx_bO2 : 7340032 + 8 * c.ones2.length ≤ 10485760 := by
    simpa [cDO_OTHER, cDU_OTHER] using hfit.bO2
  have hx_bU2 : 10485760 + 8 * 0 ≤ 4294967296 := by
    simpa [hunk2, cDU_OTHER, cHEAP_LO, unkCapOf] using hfit.bU2
  refine ⟨max f0c (20 * c.ones1.length + 1013), fun F hF => ?_⟩
  have hFc : f0c ≤ F := by omega
  have hF2 : 20 * c.ones1.length + 1013 ≤ F := by omega
  have hc := hf0c F hFc
  have he := and_arb_ok_empty_evalFn_bb (bitLen := c.bitLen1) (algTag := c.algTag)
    (ones1 := c.ones1) (ones2 := c.ones2) (ws1 := ([] : List W)) (ws2 := ([] : List W))
    hx_bO1 hx_bU1 hx_bO2 hx_bU2 hbl64 hnm1 hnm2 (by simp) (by simp) hfit' halg64 hn0 s hI' F hF2
  let base := loopStateAt_and_bb c.bitLen1 c.algTag c.ones1 c.ones2 ([] : List W) ([] : List W) 0 (c.ones1.length) s
  let v1 := MVal.prod [(MVal.u ((BitVec.ofNat 64 c.bitLen1))),
    (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DO_SELF) [] false)),
      (MVal.u ((BitVec.ofNat 64 c.ones1.length))), (MVal.prod [])]), (MVal.prod [])]),
      (MVal.u ((BitVec.ofNat 64 c.ones1.length)))]), MVal.undef]
  let tri := andFTri c.bitLen1 DO_SELF c.ones1.length c.ones1.length
  let s1 := andFState c.bitLen1 c.algTag DO_SELF c.ones1.length c.ones1.length c.ones1 c.ones2 [] [] 0 c.ones1.length s
  let s2 := { { base with mem := setLocal base.mem T_SELF v1 } with
    mem := setLocal { base with mem := setLocal base.mem T_SELF v1 }.mem T_SELF tri }
  have htri : tri = MVal.prod [(MVal.u ((BitVec.ofNat 64 c.bitLen1))),
    (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DO_SELF) [] false)),
      (MVal.u ((BitVec.ofNat 64 c.ones1.length))), (MVal.prod [])]), (MVal.prod [])]),
      (MVal.u ((BitVec.ofNat 64 c.ones1.length)))]), (MVal.opt none)] := rfl
  have he' : evalFn PROG F FID_AND s (makeArgs c.algTag) = .ok (MVal.en 0 [MVal.prod []]) s2 := by
    simpa [s2, base, v1, tri, htri] using he
  have hstate : StateLookupEq s1 s2 := by
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · simp [s1, s2, andFState, base]
    · simp [s1, s2, andFState, base]
    · simp [s1, s2, andFState, base]
    · simp [s1, s2, andFState, base]
    · intro j
      simp [s1, s2, andFState, base, tri, v1, lookupL_setLocal_shadow]
  show OutcomeLookupEq (cEvalBody F charonAst_did12 s (makeArgs c.algTag))
    (evalFn PROG F FID_AND s (makeArgs c.algTag))
  rw [hc, he']
  exact ⟨rfl, hstate⟩

end MirAlloc