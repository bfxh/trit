import MirCharonSimAndFull
import MirCharonSimAndFull2

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 4000000
set_option maxRecDepth 100000

namespace MirAlloc

def AND_BODY : List CStmt := [CAS_237, CAS_238, CAS_239, CAS_240, CAS_241, CAS_263, CAS_264, CAS_268, CAS_269, CAS_270, CAS_271, CAS_272, CAS_273, CAS_274, CAS_275, CAS_276, CAS_298, CAS_299, CAS_300, CAS_301, CAS_302, CAS_303, CAS_304, CAS_305, CAS_306, CAS_307, CAS_308, CAS_309, CAS_331, CAS_332, CAS_333, CAS_334, CAS_335, CAS_336, CAS_337, CAS_338, CAS_339, CAS_340, CAS_362, CAS_363, CAS_364, CAS_365, CAS_366, CAS_367, CAS_368, CAS_390, CAS_391, CAS_392, CAS_393, CAS_394, CAS_395, CAS_396, CAS_397, CAS_419, CAS_420, CAS_421, CAS_422, CAS_423, CAS_424, CAS_425, CAS_447, CAS_448, CAS_449, CAS_450, CAS_451, CAS_452, CAS_453, CAS_454, CAS_455, CAS_456, CAS_457, CAS_479, CAS_480, CAS_481, CAS_482, CAS_483, CAS_484, CAS_618, CAS_619, CAS_620, CAS_621, CAS_622, CAS_623, CAS_624, CAS_625, CAS_626, CAS_627, CAS_628, CAS_629, CAS_630, CAS_652, CAS_653, CAS_654, CAS_655, CAS_656, CAS_657, CAS_658, CAS_659, CAS_700, CAS_701, CAS_702, CAS_703, CAS_704, CAS_705, CAS_706, CAS_707, CAS_708, CAS_709, CAS_710, CAS_713]

theorem andL_step_bb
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
      ∧ EvalSpec (.inStmts AND_BODY (CEnv.mk locs0 s0 initUw 1 nf0)) (.cCont 0 (CEnv.mk locsF { s0 with mem := setLocal (s0).mem (oBase + 8 * w) (MVal.u ((specWordAnd onesWord otherWord (unkAtW none w) (unkAtW none w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1)) } initUw 1 (nf0 + 1)))
:= by
  by_cases halg2 : algTag = 2
  · obtain ⟨locsF, hS, hE⟩ := andL_prefix_713_alg2 locs0 s0 nf0 w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM onesWord otherWord halg2 hnf0 hw1 hbl hwb hnb hwlt hwlo hoc hol hwlo2 hoc2 hol2 h1 h2 h3 h11 h17 h26 hself hmemT hokOnes honesW hmemO hokOther hOtherW
    refine ⟨locsF, hS, ?_⟩
    simpa [AND_BODY, specWordAnd, halg2, unkAtW] using hE
  · have halg01 : algTag = 0 ∨ algTag = 1 := by omega
    obtain ⟨locsF, hS, hE⟩ := andL_prefix_713_alg01 locs0 s0 nf0 w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM onesWord otherWord halg01 hnf0 hw1 hbl hwb hnb hwlt hwlo hoc hol hwlo2 hoc2 hol2 h1 h2 h3 h11 h17 h26 hself hmemT hokOnes honesW hmemO hokOther hOtherW
    refine ⟨locsF, hS, ?_⟩
    simpa [AND_BODY, specWordAnd, halg2, unkAtW] using hE

end MirAlloc
