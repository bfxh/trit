import MirCharonSimAndUnrollP
import MirCharonSimAndExitP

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

theorem andLP10_loop_exit
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLP10Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLP10Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_20 (CEnv.mk locs0 sInit initUw 1 nf0))
        = CRes.cNext
            (CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)
              initUw 1 (nf0 + 2 * nWords)) := by
  have hstep : ∀ w, w < nWords → ∀ F,
      andLP10Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_20 (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_20 (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1))) := by
    intro w hwltw F hF
    have hE := andLP10EnvSeq_evalSpec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0 w hwltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := andLP10Fst_spec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_20)
      (e := andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
      (e' := andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1))
      (f0 := andLP10Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
      hprop F hF
  have hinvN := andLP10EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  have hEexit := andL_exit_p
    (locs0 := (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs)
    (s0 := andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)
    (nf0 := nf0 + 2 * nWords) (w := nWords) (nWords := nWords) (algTag := algTag) (sBitLen := sBitLen)
    (oBase := oBase) (oCap := oCap) (oLen := oLen) (o2Base := o2Base) (o2Cap := o2Cap) (o2Len := o2Len)
    (lastM := (specLastMask sBitLen).toNat) (uBase := uBase) (uCap := uCap)
    (by omega) hstat.hnb hstat.hnb rfl
    hinvN.slot1 hinvN.slot2 hinvN.slot3 hinvN.slot11 hinvN.slot17 hinvN.slot26
  obtain ⟨f0, hf0⟩ := hEexit
  let eExit : CEnv :=
    CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)
              initUw 1 (nf0 + 2 * nWords)
  have hexit : ∀ F : Nat, f0 + 1 ≤ F → cEvalF F (.inLoop CAB_20 (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords)) = CRes.cNext eExit := by
    intro F hF
    have hb : ∀ f : Nat, f0 ≤ f → cEvalF f (.inStmts CAB_20.stmts
        (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords)) = CRes.cBreak 0 eExit := by
      intro f hf
      rw [andLP10EnvSeq_eq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords]
      exact hf0 f hf
    exact cEvalF_inLoop_break (body := CAB_20)
      (e := andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords)
      (e' := eExit) (f0 := f0) hb F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_terminates (body := CAB_20)
    (e := fun w => andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
    (fst := fun w => andLP10Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
    (r := CRes.cNext eExit) (fe := f0 + 1) hstep hexit
  refine ⟨B, fun F hF => ?_⟩
  have h0 := hB F hF
  simpa only [andLP10EnvSeq_zero, andLP10State_zero, eExit] using h0

theorem andLP01_loop_exit
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLP01Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLP01Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_20 (CEnv.mk locs0 sInit initUw 1 nf0))
        = CRes.cNext
            (CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (andLP01State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 nWords sInit)
              initUw 1 (nf0 + 2 * nWords)) := by
  have hstep : ∀ w, w < nWords → ∀ F,
      andLP01Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_20 (andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_20 (andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1))) := by
    intro w hwltw F hF
    have hE := andLP01EnvSeq_evalSpec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 w hwltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := andLP01Fst_spec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_20)
      (e := andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
      (e' := andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1))
      (f0 := andLP01Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
      hprop F hF
  have hinvN := andLP01EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  have hEexit := andL_exit_p
    (locs0 := (andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords).locs)
    (s0 := andLP01State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 nWords sInit)
    (nf0 := nf0 + 2 * nWords) (w := nWords) (nWords := nWords) (algTag := algTag) (sBitLen := sBitLen)
    (oBase := oBase) (oCap := oCap) (oLen := oLen) (o2Base := o2Base) (o2Cap := o2Cap) (o2Len := o2Len)
    (lastM := (specLastMask sBitLen).toNat) (uBase := uBase) (uCap := uCap)
    (by omega) hstat.hnb hstat.hnb rfl
    hinvN.slot1 hinvN.slot2 hinvN.slot3 hinvN.slot11 hinvN.slot17 hinvN.slot26
  obtain ⟨f0, hf0⟩ := hEexit
  let eExit : CEnv :=
    CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (andLP01State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 nWords sInit)
              initUw 1 (nf0 + 2 * nWords)
  have hexit : ∀ F : Nat, f0 + 1 ≤ F → cEvalF F (.inLoop CAB_20 (andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords)) = CRes.cNext eExit := by
    intro F hF
    have hb : ∀ f : Nat, f0 ≤ f → cEvalF f (.inStmts CAB_20.stmts
        (andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords)) = CRes.cBreak 0 eExit := by
      intro f hf
      rw [andLP01EnvSeq_eq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords]
      exact hf0 f hf
    exact cEvalF_inLoop_break (body := CAB_20)
      (e := andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 nWords)
      (e' := eExit) (f0 := f0) hb F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_terminates (body := CAB_20)
    (e := fun w => andLP01EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
    (fst := fun w => andLP01Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
    (r := CRes.cNext eExit) (fe := f0 + 1) hstep hexit
  refine ⟨B, fun F hF => ?_⟩
  have h0 := hB F hF
  simpa only [andLP01EnvSeq_zero, andLP01State_zero, eExit] using h0

theorem andLP11_loop_exit
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLP11Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLP11Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_20 (CEnv.mk locs0 sInit initUw 1 nf0))
        = CRes.cNext
            (CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)
              initUw 1 (nf0 + 3 * nWords)) := by
  have hstep : ∀ w, w < nWords → ∀ F,
      andLP11Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_20 (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_20 (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1))) := by
    intro w hwltw F hF
    have hE := andLP11EnvSeq_evalSpec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 w hwltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := andLP11Fst_spec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_20)
      (e := andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
      (e' := andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1))
      (f0 := andLP11Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
      hprop F hF
  have hinvN := andLP11EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  have hEexit := andL_exit_p
    (locs0 := (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs)
    (s0 := andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)
    (nf0 := nf0 + 3 * nWords) (w := nWords) (nWords := nWords) (algTag := algTag) (sBitLen := sBitLen)
    (oBase := oBase) (oCap := oCap) (oLen := oLen) (o2Base := o2Base) (o2Cap := o2Cap) (o2Len := o2Len)
    (lastM := (specLastMask sBitLen).toNat) (uBase := uBase) (uCap := uCap)
    (by omega) hstat.hnb hstat.hnb rfl
    hinvN.slot1 hinvN.slot2 hinvN.slot3 hinvN.slot11 hinvN.slot17 hinvN.slot26
  obtain ⟨f0, hf0⟩ := hEexit
  let eExit : CEnv :=
    CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
        (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
              (andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)
              initUw 1 (nf0 + 3 * nWords)
  have hexit : ∀ F : Nat, f0 + 1 ≤ F → cEvalF F (.inLoop CAB_20 (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords)) = CRes.cNext eExit := by
    intro F hF
    have hb : ∀ f : Nat, f0 ≤ f → cEvalF f (.inStmts CAB_20.stmts
        (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords)) = CRes.cBreak 0 eExit := by
      intro f hf
      rw [andLP11EnvSeq_eq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords]
      exact hf0 f hf
    exact cEvalF_inLoop_break (body := CAB_20)
      (e := andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords)
      (e' := eExit) (f0 := f0) hb F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_terminates (body := CAB_20)
    (e := fun w => andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
    (fst := fun w => andLP11Fst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
    (r := CRes.cNext eExit) (fe := f0 + 1) hstep hexit
  refine ⟨B, fun F hF => ?_⟩
  have h0 := hB F hF
  simpa only [andLP11EnvSeq_zero, andLP11State_zero, eExit] using h0

end MirAlloc
