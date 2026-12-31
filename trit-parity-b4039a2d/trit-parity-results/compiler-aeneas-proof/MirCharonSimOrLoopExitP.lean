import MirCharonSimOrUnrollP
import MirCharonSimOrExitP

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

theorem orLP10_loop_exit
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP10Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP10Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_81 (CEnv.mk locs0 sInit initUw 1 nf0))
        = CRes.cNext
            (CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (orLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)
              initUw 1 (nf0 + 2 * nWords)) := by
  have hstep : ∀ w, w < nWords → ∀ F,
      orLP10Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_81 (orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_81 (orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1))) := by
    intro w hwltw F hF
    have hE := orLP10EnvSeq_evalSpec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0 w hwltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := orLP10Fst_spec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_81)
      (e := orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
      (e' := orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1))
      (f0 := orLP10Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
      hprop F hF
  have hinvN := orLP10EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  have hEexit := orL_exit_p
    (locs0 := (orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs)
    (s0 := orLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)
    (nf0 := nf0 + 2 * nWords) (w := nWords) (nWords := nWords) (algTag := algTag) (sBitLen := sBitLen)
    (oBase := oBase) (oCap := oCap) (oLen := oLen) (o2Base := o2Base) (o2Cap := o2Cap) (o2Len := o2Len)
    (lastM := (specLastMask sBitLen).toNat) (uBase := uBase) (uCap := uCap)
    (by omega) hstat.hnb hstat.hnb rfl
    hinvN.slot1 hinvN.slot2 hinvN.slot3 hinvN.slot11 hinvN.slot17 hinvN.slot26
  obtain ⟨f0, hf0⟩ := hEexit
  let eExit : CEnv :=
    CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (orLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)
              initUw 1 (nf0 + 2 * nWords)
  have hexit : ∀ F : Nat, f0 + 1 ≤ F → cEvalF F (.inLoop CAB_81 (orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords)) = CRes.cNext eExit := by
    intro F hF
    have hb : ∀ f : Nat, f0 ≤ f → cEvalF f (.inStmts CAB_81.stmts
        (orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords)) = CRes.cBreak 0 eExit := by
      intro f hf
      rw [orLP10EnvSeq_eq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords]
      exact hf0 f hf
    exact cEvalF_inLoop_break (body := CAB_81)
      (e := orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords)
      (e' := eExit) (f0 := f0) hb F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_terminates (body := CAB_81)
    (e := fun w => orLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
    (fst := fun w => orLP10Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
    (r := CRes.cNext eExit) (fe := f0 + 1) hstep hexit
  refine ⟨B, fun F hF => ?_⟩
  have h0 := hB F hF
  simpa only [orLP10EnvSeq_zero, orLP10State_zero, eExit] using h0

theorem orLP01_loop_exit
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP01Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP01Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_81 (CEnv.mk locs0 sInit initUw 1 nf0))
        = CRes.cNext
            (CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (orLP01State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 nWords sInit)
              initUw 1 (nf0 + 2 * nWords)) := by
  have hstep : ∀ w, w < nWords → ∀ F,
      orLP01Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_81 (orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_81 (orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1))) := by
    intro w hwltw F hF
    have hE := orLP01EnvSeq_evalSpec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 w hwltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := orLP01Fst_spec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_81)
      (e := orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
      (e' := orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1))
      (f0 := orLP01Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
      hprop F hF
  have hinvN := orLP01EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  have hEexit := orL_exit_p
    (locs0 := (orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords).locs)
    (s0 := orLP01State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 nWords sInit)
    (nf0 := nf0 + 2 * nWords) (w := nWords) (nWords := nWords) (algTag := algTag) (sBitLen := sBitLen)
    (oBase := oBase) (oCap := oCap) (oLen := oLen) (o2Base := o2Base) (o2Cap := o2Cap) (o2Len := o2Len)
    (lastM := (specLastMask sBitLen).toNat) (uBase := uBase) (uCap := uCap)
    (by omega) hstat.hnb hstat.hnb rfl
    hinvN.slot1 hinvN.slot2 hinvN.slot3 hinvN.slot11 hinvN.slot17 hinvN.slot26
  obtain ⟨f0, hf0⟩ := hEexit
  let eExit : CEnv :=
    CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (orLP01State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 nWords sInit)
              initUw 1 (nf0 + 2 * nWords)
  have hexit : ∀ F : Nat, f0 + 1 ≤ F → cEvalF F (.inLoop CAB_81 (orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords)) = CRes.cNext eExit := by
    intro F hF
    have hb : ∀ f : Nat, f0 ≤ f → cEvalF f (.inStmts CAB_81.stmts
        (orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords)) = CRes.cBreak 0 eExit := by
      intro f hf
      rw [orLP01EnvSeq_eq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords]
      exact hf0 f hf
    exact cEvalF_inLoop_break (body := CAB_81)
      (e := orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords)
      (e' := eExit) (f0 := f0) hb F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_terminates (body := CAB_81)
    (e := fun w => orLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
    (fst := fun w => orLP01Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
    (r := CRes.cNext eExit) (fe := f0 + 1) hstep hexit
  refine ⟨B, fun F hF => ?_⟩
  have h0 := hB F hF
  simpa only [orLP01EnvSeq_zero, orLP01State_zero, eExit] using h0

theorem orLP11_loop_exit
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP11Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP11Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_81 (CEnv.mk locs0 sInit initUw 1 nf0))
        = CRes.cNext
            (CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)
              initUw 1 (nf0 + 3 * nWords)) := by
  have hstep : ∀ w, w < nWords → ∀ F,
      orLP11Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_81 (orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_81 (orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1))) := by
    intro w hwltw F hF
    have hE := orLP11EnvSeq_evalSpec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 w hwltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := orLP11Fst_spec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_81)
      (e := orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
      (e' := orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1))
      (f0 := orLP11Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
      hprop F hF
  have hinvN := orLP11EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  have hEexit := orL_exit_p
    (locs0 := (orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs)
    (s0 := orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)
    (nf0 := nf0 + 3 * nWords) (w := nWords) (nWords := nWords) (algTag := algTag) (sBitLen := sBitLen)
    (oBase := oBase) (oCap := oCap) (oLen := oLen) (o2Base := o2Base) (o2Cap := o2Cap) (o2Len := o2Len)
    (lastM := (specLastMask sBitLen).toNat) (uBase := uBase) (uCap := uCap)
    (by omega) hstat.hnb hstat.hnb rfl
    hinvN.slot1 hinvN.slot2 hinvN.slot3 hinvN.slot11 hinvN.slot17 hinvN.slot26
  obtain ⟨f0, hf0⟩ := hEexit
  let eExit : CEnv :=
    CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)
              initUw 1 (nf0 + 3 * nWords)
  have hexit : ∀ F : Nat, f0 + 1 ≤ F → cEvalF F (.inLoop CAB_81 (orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords)) = CRes.cNext eExit := by
    intro F hF
    have hb : ∀ f : Nat, f0 ≤ f → cEvalF f (.inStmts CAB_81.stmts
        (orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords)) = CRes.cBreak 0 eExit := by
      intro f hf
      rw [orLP11EnvSeq_eq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords]
      exact hf0 f hf
    exact cEvalF_inLoop_break (body := CAB_81)
      (e := orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords)
      (e' := eExit) (f0 := f0) hb F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_terminates (body := CAB_81)
    (e := fun w => orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
    (fst := fun w => orLP11Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
    (r := CRes.cNext eExit) (fe := f0 + 1) hstep hexit
  refine ⟨B, fun F hF => ?_⟩
  have h0 := hB F hF
  simpa only [orLP11EnvSeq_zero, orLP11State_zero, eExit] using h0

end MirAlloc
