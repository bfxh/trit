import MirCharonSimAndUnrollSpec
import MirCharonSimAndExit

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

/--
BB exit: unroll the main loop `nWords` times and then take the exit iteration
(`Range::next` returns `none` at `Switch 268`, tag 0 -> `Break 0`), giving
`cEvalF F (.inLoop CAB_20 e0) = cNext eExit` for large enough fuel `F`.
-/
theorem andLBb_loop_exit
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 ws2 : List W)
    (oCap oLen o2Base o2Cap o2Len uBase : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLBbStatic sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLBbInv algTag sBitLen (specLastMask sBitLen).toNat nWords DO_SELF 0 locs0) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_20 (CEnv.mk locs0 sInit initUw 1 nf0))
        = CRes.cNext
            (CEnv.mk
              (setLocal (setLocal (setLocal (setLocal
                (andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords).locs
                (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
                (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
                (encSlot 1 28) MVal.undef)
                (encSlot 1 27) (MVal.opt none))
              (loopStateAt_and_bb sBitLen algTag ones1 ones2 ws1 ws2 uBase nWords sInit)
              initUw 1 (nf0 + nWords)) := by
  have hstep : ∀ w, w < nWords → ∀ F,
      andLBbFst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_20 (andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_20 (andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 (w + 1))) := by
    intro w hwltw F hF
    have hE := andLBbEnvSeq_evalSpec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2
      DO_SELF oCap oLen o2Base o2Cap o2Len locs0 hstat hnf0 hinv0 w hwltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := andLBbFst_spec sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2
      DO_SELF oCap oLen o2Base o2Cap o2Len locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_20)
      (e := andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 w)
      (e' := andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 (w + 1))
      (f0 := andLBbFst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 w)
      hprop F hF
  -- exit iteration from the state after nWords iterations
  have hinvN := andLBbEnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2
    DO_SELF oCap oLen o2Base o2Cap o2Len locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  have hEexit := andL_exit_bb
    (locs0 := (andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords).locs)
    (s0 := loopStateAt_and_bb sBitLen algTag ones1 ones2 ws1 ws2 uBase nWords sInit)
    (nf0 := nf0 + nWords) (w := nWords) (nWords := nWords) (algTag := algTag) (sBitLen := sBitLen)
    (oBase := DO_SELF) (oCap := oCap) (oLen := oLen) (o2Base := o2Base) (o2Cap := o2Cap) (o2Len := o2Len)
    (lastM := (specLastMask sBitLen).toNat)
    (by omega) hstat.hnb hstat.hnb rfl
    hinvN.slot1 hinvN.slot2 hinvN.slot3 hinvN.slot11 hinvN.slot17 hinvN.slot26
  obtain ⟨f0, hf0⟩ := hEexit
  let eExit : CEnv :=
    CEnv.mk
      (setLocal (setLocal (setLocal (setLocal
        (andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none))
      (loopStateAt_and_bb sBitLen algTag ones1 ones2 ws1 ws2 uBase nWords sInit)
      initUw 1 (nf0 + nWords)
  have hexit : ∀ F : Nat, f0 + 1 ≤ F → cEvalF F (.inLoop CAB_20
      (andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords)) = CRes.cNext eExit := by
    intro F hF
    have hb : ∀ f : Nat, f0 ≤ f → cEvalF f (.inStmts CAB_20.stmts
        (andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords)) = CRes.cBreak 0 eExit := by
      intro f hf
      rw [andLBbEnvSeq_eq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords]
      have hstt := andLBbState_eq_loopStateAt sBitLen algTag ones1 ones2 ws1 ws2 uBase nWords sInit hstat.hnb
      -- equate envs via hstt
      have hcongr : CEnv.mk
          (andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords).locs
          (andLBbState DO_SELF sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 nWords sInit) initUw 1 (nf0 + nWords)
          = CEnv.mk (andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords).locs
            (loopStateAt_and_bb sBitLen algTag ones1 ones2 ws1 ws2 uBase nWords sInit) initUw 1 (nf0 + nWords) := by
        rw [hstt]
      rw [hcongr]
      exact hf0 f hf
    exact cEvalF_inLoop_break (body := CAB_20)
      (e := andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 nWords)
      (e' := eExit) (f0 := f0) hb F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_terminates (body := CAB_20)
    (e := fun w => andLBbEnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 w)
    (fst := fun w => andLBbFst sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 w)
    (r := CRes.cNext eExit) (fe := f0 + 1) hstep hexit
  refine ⟨B, fun F hF => ?_⟩
  have h0 := hB F hF
  simpa only [andLBbEnvSeq_zero, andLBbState_zero, eExit] using h0

end MirAlloc