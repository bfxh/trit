import MirCharonSimAndPreBodyBbNz

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.deprecated false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

-- ============================================================
-- inst bbnz: callerEnv := CEnv.mk [] s initUw 1 1 (locs = [], nextFrame = 1)
-- ============================================================

theorem and_inst_bbnz
    (s : MState)
    (algTag sBitLen oCap oLen o2Base o2Cap o2Len : Nat)
    (ones1 ones2 ws1 ws2 : List W)
    (uBase : Nat)
    (hbl : sBitLen < 18446744073709551616)
    (hmlt : sBitLen % 64 < 18446744073709551616)
    (hrm : sBitLen % 64 ≠ 0)
    (hoc : oCap < 18446744073709551616)
    (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616)
    (hol2 : o2Len < 18446744073709551616)
    (halg3 : algTag < 3)
    (hleO2 : oLen ≤ o2Len)
    (hmemT : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA DO_SELF oCap oLen, MVal.opt none]))
    (hmemO : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]))
    (hones : ∀ i, i < oLen → lookupL s.mem (DO_SELF + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL s.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk s.live (DO_SELF + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk s.live (o2Base + 8 * i) = true)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ DO_SELF + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ DO_SELF + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ DO_SELF + 8 * j)
    : ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
          cEvalBody F charonAst_did12 s (makeArgs algTag) =
            Outcome.ok (MVal.en 0 [MVal.prod []]) (andFState sBitLen algTag DO_SELF oCap oLen ones1 ones2 ws1 ws2 uBase oLen s) := by
  exact and_body_bbnz (CEnv.mk ([] : List (Nat × MVal)) s initUw 1 1) algTag sBitLen oCap oLen o2Base o2Cap o2Len ones1 ones2 ws1 ws2 uBase rfl hbl hmlt hrm hoc hol hoc2 hol2 halg3 hleO2 hmemT hmemO hones hother hokOnes hokOther hsepT0 hsepO0 hsepO2a rfl

end MirAlloc
