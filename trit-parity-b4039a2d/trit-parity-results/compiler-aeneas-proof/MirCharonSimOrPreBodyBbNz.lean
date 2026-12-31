import MirCharonSimOrPreCallerBbNz

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.deprecated false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

-- ============================================================
-- bb arm: whole-function cEvalBody result.
-- ============================================================

theorem or_body_bbnz  (callerEnv : CEnv) (algTag sBitLen oCap oLen o2Base o2Cap o2Len : Nat)
    (ones1 ones2 ws1 ws2 : List W) (uBase : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hbl : sBitLen < 18446744073709551616) (hmlt : sBitLen % 64 < 18446744073709551616) (hrm : sBitLen % 64 ≠ 0)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (halg3 : algTag < 3) (hleO2 : oLen ≤ o2Len)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA DO_SELF oCap oLen, MVal.opt none]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (DO_SELF + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (DO_SELF + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ DO_SELF + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ DO_SELF + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ DO_SELF + 8 * j)
    (hlocs : callerEnv.locs = ([] : List (Nat × MVal))) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []]) (orFState sBitLen algTag DO_SELF oCap oLen ones1 ones2 ws1 ws2 uBase oLen callerEnv.st) := by
  obtain ⟨f0, hf0⟩ := orL_pre_bbnz_tail_of_caller callerEnv algTag sBitLen oCap oLen o2Base o2Cap o2Len ones1 ones2 ws1 ws2 uBase hnf hbl hmlt hrm hoc hol hoc2 hol2 halg3 hleO2 hmemT hmemO hones hother hokOnes hokOther hsepT0 hsepO0 hsepO2a
  refine ⟨f0, ?_⟩
  intro F hF
  have hbody : cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) = cOutcomeOfFrame 1 (CRes.cRet (CEnv.mk (orFLocs callerEnv.st algTag sBitLen oLen 4 ones1 ones2 oCap oLen o2Base o2Cap o2Len (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (true))) (encSlot callerEnv.nextFrame 16) (MVal.ptr (PRef.mk (T_OTHER) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 16) MVal.undef) (encSlot callerEnv.nextFrame 13) (MVal.b (true))) (encSlot callerEnv.nextFrame 18) (MVal.b (true))) (encSlot callerEnv.nextFrame 17) (MVal.opt none)) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])))
        (orFState sBitLen algTag DO_SELF oCap oLen ones1 ones2 ws1 ws2 uBase oLen callerEnv.st) initUw 1 (4 + oLen))) := by
    apply cEvalBody_at_fuel_of_evalSpec (body := charonAst_did13) (by rfl) _ hF
    intro f hf
    have hbeq : (charonAst_did13).blk.stmts = [CAS_892, CAS_900, CAS_901, CAS_902, CAS_903, CAS_904, CAS_905, CAS_916, CAS_917, CAS_918, CAS_929, CAS_930, CAS_962, CAS_963, CAS_964, CAS_966, CAS_967, CAS_969, CAS_970, CAS_971, CAS_982, CAS_983, CAS_984, CAS_985, CAS_986, CAS_987, CAS_988, CAS_999, CAS_1019, CAS_1020, CAS_1021, CAS_1022, CAS_1023, CAS_1024, CAS_1069, CAS_1070, CAS_1071, CAS_1073, CAS_1074, CAS_1075, CAS_1076, CAS_1077, CAS_1099, CAS_1100, CAS_1101, CAS_1102, CAS_1124, CAS_1125, CAS_1126, CAS_1127, CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757, CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783] := by rfl
    rw [hbeq]
    have henv : ({ locs := cBindSlotsFrom 1 1 (makeArgs algTag) ([] : List (Nat × MVal)), st := callerEnv.st, uw := initUw, frameId := 1, nextFrame := 2 } : CEnv) = CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1) := by
      rw [hnf, hlocs]
      rfl
    rw [henv]
    rw [hnf, hlocs]
    have h := hf0 f hf
    rw [hnf, hlocs] at h
    exact h
  rw [hbody]
  simp [cOutcomeOfFrame, orFLocs, lookupL_set_self]

end MirAlloc
