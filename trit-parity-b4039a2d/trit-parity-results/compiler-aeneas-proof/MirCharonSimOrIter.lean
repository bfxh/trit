import MirCharonSimOrCutFull01
import MirCharonSimOrCutFull2
import MirCharonSimOrLoopSpec

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 4000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem orL_step_bb
    (locs0 : List (Nat × MVal)) (s0 : MState) (nf0 : Nat) (w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM : Nat)
    (onesWord otherWord : W)
    (halg3 : algTag < 3)
    (hnf0 : 2 ≤ nf0) (hw1 : w + 1 < 18446744073709551616) (hbl : sBitLen < 18446744073709551616)
    (hwb : w < 18446744073709551616) (hnb : nWords < 18446744073709551616) (hwlt : w < nWords)
    (hwlo : w < oLen) (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hwlo2 : w < o2Len) (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (h1 : lookupL locs0 1048577 = some (MVal.ptr (PRef.mk T_SELF [] false)))
    (h2 : lookupL locs0 1048578 = some (MVal.ptr (PRef.mk T_OTHER [] false)))
    (h3 : lookupL locs0 1048579 = some (MVal.en algTag []))
    (h11 : lookupL locs0 1048587 = some (MVal.u (BitVec.ofNat 64 lastM)))
    (h17 : lookupL locs0 1048593 = some (MVal.opt none))
    (h26 : lookupL locs0 1048602 = some (MVal.prod [MVal.u (BitVec.ofNat 64 w), MVal.u (BitVec.ofNat 64 nWords)]))
    (hself : readAtRef s0 locs0 (PRef.mk T_SELF [] false) = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]))
    (hmemT : lookupL s0.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]))
    (hokOnes : heapAddrOk s0.live (oBase + 8 * w) = true)
    (honesW : lookupL s0.mem (oBase + 8 * w) = some (MVal.u onesWord))
    (hmemO : lookupL s0.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]))
    (hokOther : heapAddrOk s0.live (o2Base + 8 * w) = true)
    (hOtherW : lookupL s0.mem (o2Base + 8 * w) = some (MVal.u otherWord))
    
: ∃ (locsF : List (Nat × MVal)),
      lookupL locsF (encSlot 1 1) = some (MVal.ptr (PRef.mk (T_SELF) [] (false))) ∧
      lookupL locsF (encSlot 1 2) = some (MVal.ptr (PRef.mk (T_OTHER) [] (false))) ∧
      lookupL locsF (encSlot 1 3) = some (MVal.en algTag []) ∧
      lookupL locsF (encSlot 1 11) = some (MVal.u ((BitVec.ofNat 64 lastM))) ∧
      lookupL locsF (encSlot 1 17) = some (MVal.opt none) ∧
      lookupL locsF (encSlot 1 26) = some (MVal.prod [(MVal.u ((BitVec.ofNat 64 (w + 1)))), (MVal.u ((BitVec.ofNat 64 nWords)))]) ∧
      lookupL locsF (encSlot 1 49) = some (MVal.u ((specMaskOf w sBitLen (BitVec.ofNat 64 lastM))))
      ∧ EvalSpec (.inStmts OR_BODY (CEnv.mk locs0 s0 initUw 1 nf0)) (.cCont 0 (CEnv.mk locsF { s0 with mem := setLocal (s0).mem (oBase + 8 * w) (MVal.u ((specWordOr onesWord otherWord (unkAtW none w) (unkAtW none w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1)) } initUw 1 (nf0 + 1)))
:= by
  by_cases halg2 : algTag = 2
  · obtain ⟨locsF, hS, hE⟩ := orL_prefix_1605_alg2 locs0 s0 nf0 w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM onesWord otherWord halg2 hnf0 hw1 hbl hwb hnb hwlt hwlo hoc hol hwlo2 hoc2 hol2 h1 h2 h3 h11 h17 h26 hself hmemT hokOnes honesW hmemO hokOther hOtherW
    refine ⟨locsF, hS, ?_⟩
    simpa [OR_BODY, specWordOr, halg2, unkAtW] using hE
  · have halg01 : algTag = 0 ∨ algTag = 1 := by omega
    obtain ⟨locsF, hS, hE⟩ := orL_prefix_1605_alg01 locs0 s0 nf0 w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM onesWord otherWord halg01 hnf0 hw1 hbl hwb hnb hwlt hwlo hoc hol hwlo2 hoc2 hol2 h1 h2 h3 h11 h17 h26 hself hmemT hokOnes honesW hmemO hokOther hOtherW
    refine ⟨locsF, hS, ?_⟩
    simpa [OR_BODY, specWordOr, halg2, unkAtW] using hE

end MirAlloc
