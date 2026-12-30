import MirCharonSimAndUnroll
import MirAllocLoopStateDefsC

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

theorem andL_ofNat_toNat_lastMask (bitLen : Nat) :
    BitVec.ofNat 64 (specLastMask bitLen).toNat = specLastMask bitLen := by
  apply BitVec.eq_of_toNat_eq
  rw [BitVec.toNat_ofNat, Nat.mod_eq_of_lt (BitVec.isLt (specLastMask bitLen))]

theorem andLBbState_eq_loopStateAt (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat)
    (w : Nat) (s : MState) (hw : w < 18446744073709551616) :
    andLBbState DO_SELF bitLen algTag (specLastMask bitLen).toNat ones1 ones2 w s =
      loopStateAt_and_bb bitLen algTag ones1 ones2 ws1 ws2 uBase w s := by
  induction w with
  | zero => rfl
  | succ n ih =>
      have hw' : n < 18446744073709551616 := by omega
      rw [andLBbState_succ, loopStateAt_and_bb_succ, ih hw']
      have hto : (BitVec.ofNat 64 n).toNat = n := andL_bv64_toNat n hw'
      have hm : BitVec.ofNat 64 (specLastMask bitLen).toNat = specLastMask bitLen := andL_ofNat_toNat_lastMask bitLen
      simp only [andLBbStepS, loopStepS_and_bb, hto, hm, unkAtW]

theorem andLBb_unroll_spec
    (sInit : MState) (bitLen algTag nWords nf0 : Nat) (ones1 ones2 ws1 ws2 : List W)
    (oCap oLen o2Base o2Cap o2Len uBase : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLBbStatic sInit algTag bitLen (specLastMask bitLen).toNat nWords ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLBbInv algTag bitLen (specLastMask bitLen).toNat nWords DO_SELF 0 locs0)
    (n : Nat) (hn : n ≤ nWords) (hn64 : n < 18446744073709551616) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_20 (CEnv.mk locs0 sInit initUw 1 nf0))
        = cEvalF (F - n) (.inLoop CAB_20 (CEnv.mk
            (andLBbEnvSeq sInit algTag bitLen (specLastMask bitLen).toNat nWords nf0 ones1 ones2 DO_SELF oCap oLen o2Base o2Cap o2Len locs0 n).locs
            (loopStateAt_and_bb bitLen algTag ones1 ones2 ws1 ws2 uBase n sInit) initUw 1 (nf0 + n))) := by
  obtain ⟨B, hB⟩ := andLBb_unroll sInit algTag bitLen (specLastMask bitLen).toNat nWords nf0 ones1 ones2
    DO_SELF oCap oLen o2Base o2Cap o2Len locs0 hstat hnf0 hinv0 n hn
  refine ⟨B, fun F hF => ?_⟩
  have h0 := hB F hF
  have heq := andLBbEnvSeq_eq sInit algTag bitLen (specLastMask bitLen).toNat nWords nf0 ones1 ones2
    DO_SELF oCap oLen o2Base o2Cap o2Len locs0 n
  have hst := andLBbState_eq_loopStateAt bitLen algTag ones1 ones2 ws1 ws2 uBase n sInit hn64
  rw [heq, hst] at h0
  exact h0

end MirAlloc