import MirCharonSimOrPost

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option linter.deprecated false
set_option maxHeartbeats 4000000
set_option maxRecDepth 100000

namespace MirAlloc

-- ============================================================
-- did12: loop statement 1606 followed by the post-loop tail 716..891.
-- ============================================================

abbrev orFTri (sBitLen oBase oCap oLen : Nat) : MVal :=
  MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]

-- Locals left by the exit round (orLBb_loop_exit) after the fix-up setLocals.
noncomputable def orXLoc (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 : List W)
    (oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal)) : List (Nat × MVal) :=
  let locsE := (orLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords).locs
  let pTr := MVal.ptr (PRef.mk (encSlot 1 26) [] true)
  setLocal (setLocal (setLocal (setLocal locsE (encSlot 1 29) pTr) (encSlot 1 28) pTr) (encSlot 1 28) MVal.undef) (encSlot 1 27) (MVal.opt none)

-- Locals left by the whole post-loop tail.
noncomputable def orFLocs (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 : List W)
    (oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal)) : List (Nat × MVal) :=
  let locsX := orXLoc sInit algTag sBitLen nWords nf0 ones1 ones2 oCap oLen o2Base o2Cap o2Len locs0
  setLocal (setLocal (setLocal (setLocal (setLocal (setLocal locsX (encSlot 1 110) (MVal.opt none)) (encSlot 1 110) MVal.undef) (encSlot 1 106) (MVal.prod [])) (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef) (encSlot 1 0) (MVal.en 0 [MVal.prod []])

-- Final state after the post-loop tail.
def orFState (sBitLen algTag oBase oCap oLen : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase w : Nat) (sInit : MState) : MState :=
  let sE := loopStateAt_or_bb sBitLen algTag ones1 ones2 ws1 ws2 uBase w sInit
  { sE with mem := setLocal sE.mem T_SELF (orFTri sBitLen oBase oCap oLen) }

-- ============================================================
-- Small cEvalF unfolding lemmas.
-- ============================================================

theorem or_cEvalF_inStmts_cons (n : Nat) (st : CStmt) (rest : List CStmt) (e : CEnv) :
    cEvalF (n + 1) (.inStmts (st :: rest) e) =
      match cEvalF n (.inOne st e) with
      | .cNext e1 => cEvalF n (.inStmts rest e1)
      | other => other := by
  rw [cEvalF_succ_eq]
  rfl

theorem cEvalF_inOne_loop_1606 (m : Nat) (e : CEnv) :
    cEvalF (m + 1) (.inOne CAS_1606 e) = cEvalF m (.inLoop CAB_81 e) := by
  rw [cEvalF_succ_eq]
  rfl

theorem or_lookupL_set4_ne (l : List (Nat × MVal)) (k1 k2 k3 k4 j : Nat) (v1 v2 v3 v4 : MVal)
    (h4 : k4 ≠ j) (h3 : k3 ≠ j) (h2 : k2 ≠ j) (h1 : k1 ≠ j) :
    lookupL (setLocal (setLocal (setLocal (setLocal l k1 v1) k2 v2) k3 v3) k4 v4) j = lookupL l j := by
  rw [lookupL_set_ne _ k4 j v4 h4, lookupL_set_ne _ k3 j v3 h3,
    lookupL_set_ne _ k2 j v2 h2, lookupL_set_ne _ k1 j v1 h1]

theorem or_lookupL_set6_ne (l : List (Nat × MVal)) (k1 k2 k3 k4 k5 k6 j : Nat)
    (v1 v2 v3 v4 v5 v6 : MVal)
    (h6 : k6 ≠ j) (h5 : k5 ≠ j) (h4 : k4 ≠ j) (h3 : k3 ≠ j) (h2 : k2 ≠ j) (h1 : k1 ≠ j) :
    lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal l k1 v1) k2 v2) k3 v3) k4 v4) k5 v5) k6 v6) j = lookupL l j := by
  rw [lookupL_set_ne _ k6 j v6 h6, lookupL_set_ne _ k5 j v5 h5, lookupL_set_ne _ k4 j v4 h4,
    lookupL_set_ne _ k3 j v3 h3, lookupL_set_ne _ k2 j v2 h2, lookupL_set_ne _ k1 j v1 h1]

-- ============================================================
-- Main combined theorem: Loop 1606 + post-loop tail 716..891.
-- ============================================================

theorem orL_tail1606
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 ws2 : List W)
    (oCap oLen o2Base o2Cap o2Len uBase : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLBbStatic sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLBbInv algTag sBitLen (specLastMask sBitLen).toNat nWords DO_SELF 0 locs0)
    (hwlt : nWords < 18446744073709551616) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inStmts
          [CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
           CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
          (CEnv.mk locs0 sInit initUw 1 nf0))
        = CRes.cRet
            (CEnv.mk (orFLocs sInit algTag sBitLen nWords nf0 ones1 ones2 oCap oLen o2Base o2Cap o2Len locs0)
              (orFState sBitLen algTag DO_SELF oCap oLen ones1 ones2 ws1 ws2 uBase nWords sInit)
              initUw 1 (nf0 + nWords)) := by
  obtain ⟨B0, hB0⟩ :=
    orLBb_loop_exit sInit algTag sBitLen nWords nf0 ones1 ones2 ws1 ws2 oCap oLen o2Base o2Cap o2Len uBase locs0 hstat hnf0 hinv0
  have hinvN :=
    orLBbEnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0
      hstat hnf0 hinv0 nWords (le_refl nWords)
  -- the exit-round locals
  let locsE := (orLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords).locs
  let pTr := MVal.ptr (PRef.mk (encSlot 1 26) [] true)
  let locsX := setLocal (setLocal (setLocal (setLocal locsE (encSlot 1 29) pTr) (encSlot 1 28) pTr) (encSlot 1 28) MVal.undef) (encSlot 1 27) (MVal.opt none)
  let sE := loopStateAt_or_bb sBitLen algTag ones1 ones2 ws1 ws2 uBase nWords sInit
  have h1X : lookupL locsX (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false)) := by
    have h := or_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 1)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot1
  have h17X : lookupL locsX (encSlot 1 17) = some (MVal.opt none) := by
    have h := or_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 17)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot17
  have hstatM : OrLBbStatic sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len := hstat
  have hss : orLBbState DO_SELF sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 nWords sInit = sE :=
    orLBbState_eq_loopStateAt sBitLen algTag ones1 ones2 ws1 ws2 uBase nWords sInit hwlt
  have hmemE : lookupL sE.mem T_SELF = some (orFTri sBitLen DO_SELF oCap oLen) := by
    rw [← hss]
    rw [lookupL_orLBbState_memT DO_SELF sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 nWords sInit (fun j hj => hstatM.hsepT j hj)]
    exact hstatM.hmemT0
  have hliveE : sE.live = sInit.live := by
    rw [← hss]
    exact orLBbState_live DO_SELF sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 nWords sInit
  have hokE : heapAddrOk sE.live T_SELF = true := by
    rw [hliveE]
    exact hstatM.hokT
  have hpost :=
    orL_post_bb locsX sE (nf0 + nWords) sBitLen DO_SELF oCap oLen h1X h17X hmemE hokE (by omega)
  obtain ⟨fb, hfb⟩ := hpost
  refine ⟨max (B0 + 1) fb + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  rw [or_cEvalF_inStmts_cons n CAS_1606
    [CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
     CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
    (CEnv.mk locs0 sInit initUw 1 nf0)]
  obtain ⟨m, rfl⟩ : ∃ m, n = m + 1 := ⟨n - 1, by omega⟩
  have hstep : cEvalF (m + 1) (.inOne CAS_1606 (CEnv.mk locs0 sInit initUw 1 nf0)) =
      CRes.cNext (CEnv.mk locsX sE initUw 1 (nf0 + nWords)) := by
    rw [cEvalF_inOne_loop_1606]
    exact hB0 m (by omega)
  rw [hstep]
  exact hfb (m + 1) (by omega)

end MirAlloc