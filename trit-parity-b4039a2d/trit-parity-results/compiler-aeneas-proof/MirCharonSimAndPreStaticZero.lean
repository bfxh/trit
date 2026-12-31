import MirCharonSimAndPreStatic

set_option maxHeartbeats 100000000
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false

namespace MirAlloc

theorem andL_pre_lp10_static_zero (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen : Nat)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen = 0)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616) (hsl : sLen < 18446744073709551616)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none])) :
    AndLP10Static callerEnv.st algTag sBitLen (specLastMask sBitLen).toNat 0
      ones1 ones2 ws1 wsU oBase oCap 0 o2Base o2Cap o2Len 8 0 sBase sCap sLen := by
  subst hol
  refine ⟨⟨halg3, hbl, by decide, hoc, by decide, hoc2, hol2, by decide,
    by decide, by omega, by decide, hsc, hsl, by omega, hmemT, hmemO⟩,
    heapAddrOk_of_lt T_SELF_lt_HEAP_LO, heapAddrOk_of_lt T_OTHER_lt_HEAP_LO,
    ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro i hi; omega
  · intro i hi; omega
  · intro i hi; omega
  · intro i hi; omega
  · intro i hi; omega
  · intro i hi; omega
  · intro i hi; omega
  · intro i hi; omega
  · intro i hi; omega
  · intro i hi; omega
  · intro i j hi hj; omega
  · intro i j hi hj; omega
  · intro i j hi hj; omega

end MirAlloc
