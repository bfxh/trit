import MirCharonSimOrPreCaller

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

theorem or_body_bb  (callerEnv : CEnv) (algTag sBitLen oCap oLen o2Base o2Cap o2Len : Nat)
    (ones1 ones2 ws1 ws2 : List W) (uBase : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hbl : sBitLen < 18446744073709551616) (hmlt : sBitLen % 64 < 18446744073709551616) (hrm : sBitLen % 64 = 0)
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
  obtain ⟨f0, hf0⟩ := orL_pre_bb_tail_of_caller callerEnv algTag sBitLen oCap oLen o2Base o2Cap o2Len ones1 ones2 ws1 ws2 uBase hnf hbl hmlt hrm hoc hol hoc2 hol2 halg3 hleO2 hmemT hmemO hones hother hokOnes hokOther hsepT0 hsepO0 hsepO2a
  refine ⟨f0, ?_⟩
  intro F hF
  have hbody : cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) = cOutcomeOfFrame 1 (CRes.cRet (CEnv.mk (orFLocs callerEnv.st algTag sBitLen oLen 4 ones1 ones2 oCap oLen o2Base o2Cap o2Len (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25zEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (true))) (encSlot callerEnv.nextFrame 16) (MVal.ptr (PRef.mk (T_OTHER) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 16) MVal.undef) (encSlot callerEnv.nextFrame 13) (MVal.b (true))) (encSlot callerEnv.nextFrame 18) (MVal.b (true))) (encSlot callerEnv.nextFrame 17) (MVal.opt none)) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])))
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

-- ============================================================
-- or_body_lp10_all0: whole-function cEvalBody result.
-- ============================================================

theorem or_body_lp10_all0  (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp callerEnv.st.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616) (hsl : sLen < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len) (hleS : oLen ≤ sLen)
    (hws1 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i)))
    (hokS : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase + 8 * i) = true)
    (hsb : sBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepSOa : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ oBase + 8 * j)
    (hsepSOb : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp callerEnv.st.nextPtr 8)
    (hptrO : T_OTHER < alignUp callerEnv.st.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp callerEnv.st.nextPtr 8)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (hsC0 : sCap ≠ 0)
    (hpilw0 : pairInLive callerEnv.st.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hneSB : alignUp callerEnv.st.nextPtr 8 ≠ sBase)
    (hwzero : ∀ k, k < oLen → ((specWordOr (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hlocs : callerEnv.locs = ([] : List (Nat × MVal))) :
    ∃ eR : CEnv,
      eR.st = (MState.mk (uninitWordsFrom ((alignUp callerEnv.st.nextPtr 8)) ((oLen) * 8 / 8) ++ ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).mem) ((((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).live).filter (fun q => !(q.1 == ((alignUp callerEnv.st.nextPtr 8))))) ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).nextPtr ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).allocLog (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).freeLog ++ [(((alignUp callerEnv.st.nextPtr 8)), (oLen) * 8)])) ∧
      eR.uw = MirAlloc.initUw ∧
      eR.frameId = 1 ∧
      eR.nextFrame = 4 + 2 * oLen + 1 + 2 * oLen ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (orLP10EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase sCap sLen (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (false))) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
        cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) =
          Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  obtain ⟨eR, h1, h2, h3, h4, h5, hspec⟩ := orL_pre_lp10_all0_of_caller callerEnv algTag sBitLen ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen hnf hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc hsl hleO2 hleS hws1 hokS hsb hsepSOa hsepSOb hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 hsC0 hpilw0 hr1_disjW hneSB hwzero
  refine ⟨eR, h1, h2, h3, h4, h5, ?_⟩
  obtain ⟨f0, hf0⟩ := hspec
  refine ⟨f0, ?_⟩
  intro F hF
  have hbody : cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) = cOutcomeOfFrame 1 (CRes.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
    apply cEvalBody_at_fuel_of_evalSpec (body := charonAst_did13) (by rfl) _ hF
    intro f hf
    have hbeq : (charonAst_did13).blk.stmts = ([CAS_892, CAS_900, CAS_901, CAS_902, CAS_903, CAS_904, CAS_905, CAS_916, CAS_917, CAS_918, CAS_929, CAS_930, CAS_962, CAS_963, CAS_964, CAS_966, CAS_967, CAS_969, CAS_970, CAS_971, CAS_982, CAS_983, CAS_984, CAS_985, CAS_986, CAS_987, CAS_988, CAS_999, CAS_1019, CAS_1020, CAS_1021, CAS_1022, CAS_1023, CAS_1024, CAS_1069, CAS_1070, CAS_1071, CAS_1073, CAS_1074, CAS_1075, CAS_1076, CAS_1077, CAS_1099, CAS_1100, CAS_1101, CAS_1102, CAS_1124, CAS_1125, CAS_1126, CAS_1127] ++ [CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]) := by rfl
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
  simp [cOutcomeOfFrame, lookupL_set_self]

-- ============================================================
-- or_body_lp10_hasnz: whole-function cEvalBody result.
-- ============================================================

theorem or_body_lp10_hasnz  (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp callerEnv.st.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616) (hsl : sLen < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len) (hleS : oLen ≤ sLen)
    (hws1 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i)))
    (hokS : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase + 8 * i) = true)
    (hsb : sBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepSOa : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ oBase + 8 * j)
    (hsepSOb : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp callerEnv.st.nextPtr 8)
    (hptrO : T_OTHER < alignUp callerEnv.st.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp callerEnv.st.nextPtr 8)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (hsC0 : sCap ≠ 0)
    (hpilw0 : pairInLive callerEnv.st.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hneSB : alignUp callerEnv.st.nextPtr 8 ≠ sBase)
    (j : Nat)
    (hltj : j < oLen)
    (hpre0s : ∀ k, k < j → ((specWordOr (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hj0s : ((specWordOr (nthW ones1 j) (nthW ones2 j) (nthW ws1 j) (unkAtW none j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat ≠ 0)
    (hlocs : callerEnv.locs = ([] : List (Nat × MVal))) :
    ∃ eR : CEnv,
      eR.st = (MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk ((alignUp callerEnv.st.nextPtr 8)) [] (false))), (MVal.u ((BitVec.ofNat 64 oLen))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 oLen)))])))])) (((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)])) ∧
      eR.uw = MirAlloc.initUw ∧
      eR.frameId = 1 ∧
      eR.nextFrame = 4 + 2 * oLen + 2 * j + 3 ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (orLP10EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase sCap sLen (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (false))) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
        cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) =
          Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  obtain ⟨eR, h1, h2, h3, h4, h5, hspec⟩ := orL_pre_lp10_hasnz_of_caller callerEnv algTag sBitLen ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen hnf hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc hsl hleO2 hleS hws1 hokS hsb hsepSOa hsepSOb hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 hsC0 hpilw0 hr1_disjW hneSB j hltj hpre0s hj0s
  refine ⟨eR, h1, h2, h3, h4, h5, ?_⟩
  obtain ⟨f0, hf0⟩ := hspec
  refine ⟨f0, ?_⟩
  intro F hF
  have hbody : cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) = cOutcomeOfFrame 1 (CRes.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
    apply cEvalBody_at_fuel_of_evalSpec (body := charonAst_did13) (by rfl) _ hF
    intro f hf
    have hbeq : (charonAst_did13).blk.stmts = ([CAS_892, CAS_900, CAS_901, CAS_902, CAS_903, CAS_904, CAS_905, CAS_916, CAS_917, CAS_918, CAS_929, CAS_930, CAS_962, CAS_963, CAS_964, CAS_966, CAS_967, CAS_969, CAS_970, CAS_971, CAS_982, CAS_983, CAS_984, CAS_985, CAS_986, CAS_987, CAS_988, CAS_999, CAS_1019, CAS_1020, CAS_1021, CAS_1022, CAS_1023, CAS_1024, CAS_1069, CAS_1070, CAS_1071, CAS_1073, CAS_1074, CAS_1075, CAS_1076, CAS_1077, CAS_1099, CAS_1100, CAS_1101, CAS_1102, CAS_1124, CAS_1125, CAS_1126, CAS_1127] ++ [CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]) := by rfl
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
  simp [cOutcomeOfFrame, lookupL_set_self]

-- ============================================================
-- or_body_lp01_all0: whole-function cEvalBody result.
-- ============================================================

theorem or_body_lp01_all0  (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp callerEnv.st.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hsc2 : sCap2 < 18446744073709551616) (hsl2 : sLen2 < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len) (hleS2 : oLen ≤ sLen2)
    (hws2 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i)))
    (hokS2 : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase2 + 8 * i) = true)
    (hsb2 : sBase2 + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepSO2a : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ oBase + 8 * j)
    (hsepSO2b : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp callerEnv.st.nextPtr 8)
    (hptrO : T_OTHER < alignUp callerEnv.st.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp callerEnv.st.nextPtr 8)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (hwzero : ∀ k, k < oLen → ((specWordOr (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hlocs : callerEnv.locs = ([] : List (Nat × MVal))) :
    ∃ eR : CEnv,
      eR.st = (MState.mk (uninitWordsFrom ((alignUp callerEnv.st.nextPtr 8)) ((oLen) * 8 / 8) ++ ((((MState.mk (setLocal (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog)))).mem) ((((((MState.mk (setLocal (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog)))).live).filter (fun q => !(q.1 == ((alignUp callerEnv.st.nextPtr 8))))) ((((MState.mk (setLocal (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog)))).nextPtr ((((MState.mk (setLocal (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog)))).allocLog (((((MState.mk (setLocal (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog)))).freeLog ++ [(((alignUp callerEnv.st.nextPtr 8)), (oLen) * 8)])) ∧
      eR.uw = MirAlloc.initUw ∧
      eR.frameId = 1 ∧
      eR.nextFrame = 4 + 2 * oLen + 1 + 2 * oLen ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (orLP01EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (true))) (encSlot callerEnv.nextFrame 16) (MVal.ptr (PRef.mk (T_OTHER) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 16) MVal.undef) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
        cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) =
          Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  obtain ⟨eR, h1, h2, h3, h4, h5, hspec⟩ := orL_pre_lp01_all0_of_caller callerEnv algTag sBitLen ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 hnf hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc2 hsl2 hleO2 hleS2 hws2 hokS2 hsb2 hsepSO2a hsepSO2b hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 hwzero
  refine ⟨eR, h1, h2, h3, h4, h5, ?_⟩
  obtain ⟨f0, hf0⟩ := hspec
  refine ⟨f0, ?_⟩
  intro F hF
  have hbody : cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) = cOutcomeOfFrame 1 (CRes.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
    apply cEvalBody_at_fuel_of_evalSpec (body := charonAst_did13) (by rfl) _ hF
    intro f hf
    have hbeq : (charonAst_did13).blk.stmts = ([CAS_892, CAS_900, CAS_901, CAS_902, CAS_903, CAS_904, CAS_905, CAS_916, CAS_917, CAS_918, CAS_929, CAS_930, CAS_962, CAS_963, CAS_964, CAS_966, CAS_967, CAS_969, CAS_970, CAS_971, CAS_982, CAS_983, CAS_984, CAS_985, CAS_986, CAS_987, CAS_988, CAS_999, CAS_1019, CAS_1020, CAS_1021, CAS_1022, CAS_1023, CAS_1024, CAS_1069, CAS_1070, CAS_1071, CAS_1073, CAS_1074, CAS_1075, CAS_1076, CAS_1077, CAS_1099, CAS_1100, CAS_1101, CAS_1102, CAS_1124, CAS_1125, CAS_1126, CAS_1127] ++ [CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]) := by rfl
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
  simp [cOutcomeOfFrame, lookupL_set_self]

-- ============================================================
-- or_body_lp01_hasnz: whole-function cEvalBody result.
-- ============================================================

theorem or_body_lp01_hasnz  (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp callerEnv.st.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hsc2 : sCap2 < 18446744073709551616) (hsl2 : sLen2 < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len) (hleS2 : oLen ≤ sLen2)
    (hws2 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i)))
    (hokS2 : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase2 + 8 * i) = true)
    (hsb2 : sBase2 + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepSO2a : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ oBase + 8 * j)
    (hsepSO2b : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp callerEnv.st.nextPtr 8)
    (hptrO : T_OTHER < alignUp callerEnv.st.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp callerEnv.st.nextPtr 8)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (j : Nat)
    (hltj : j < oLen)
    (hpre0s : ∀ k, k < j → ((specWordOr (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hj0s : ((specWordOr (nthW ones1 j) (nthW ones2 j) (unkAtW none j) (nthW ws2 j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat ≠ 0)
    (hlocs : callerEnv.locs = ([] : List (Nat × MVal))) :
    ∃ eR : CEnv,
      eR.st = (MState.mk (setLocal (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk ((alignUp callerEnv.st.nextPtr 8)) [] (false))), (MVal.u ((BitVec.ofNat 64 oLen))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 oLen)))])))])) (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (orLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog) ∧
      eR.uw = MirAlloc.initUw ∧
      eR.frameId = 1 ∧
      eR.nextFrame = 4 + 2 * oLen + 2 * j + 3 ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (orLP01EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (true))) (encSlot callerEnv.nextFrame 16) (MVal.ptr (PRef.mk (T_OTHER) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 16) MVal.undef) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
        cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) =
          Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  obtain ⟨eR, h1, h2, h3, h4, h5, hspec⟩ := orL_pre_lp01_hasnz_of_caller callerEnv algTag sBitLen ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 hnf hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc2 hsl2 hleO2 hleS2 hws2 hokS2 hsb2 hsepSO2a hsepSO2b hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 j hltj hpre0s hj0s
  refine ⟨eR, h1, h2, h3, h4, h5, ?_⟩
  obtain ⟨f0, hf0⟩ := hspec
  refine ⟨f0, ?_⟩
  intro F hF
  have hbody : cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) = cOutcomeOfFrame 1 (CRes.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
    apply cEvalBody_at_fuel_of_evalSpec (body := charonAst_did13) (by rfl) _ hF
    intro f hf
    have hbeq : (charonAst_did13).blk.stmts = ([CAS_892, CAS_900, CAS_901, CAS_902, CAS_903, CAS_904, CAS_905, CAS_916, CAS_917, CAS_918, CAS_929, CAS_930, CAS_962, CAS_963, CAS_964, CAS_966, CAS_967, CAS_969, CAS_970, CAS_971, CAS_982, CAS_983, CAS_984, CAS_985, CAS_986, CAS_987, CAS_988, CAS_999, CAS_1019, CAS_1020, CAS_1021, CAS_1022, CAS_1023, CAS_1024, CAS_1069, CAS_1070, CAS_1071, CAS_1073, CAS_1074, CAS_1075, CAS_1076, CAS_1077, CAS_1099, CAS_1100, CAS_1101, CAS_1102, CAS_1124, CAS_1125, CAS_1126, CAS_1127] ++ [CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]) := by rfl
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
  simp [cOutcomeOfFrame, lookupL_set_self]

-- ============================================================
-- or_body_lp11_all0: whole-function cEvalBody result.
-- ============================================================

theorem or_body_lp11_all0  (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp callerEnv.st.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616) (hsl : sLen < 18446744073709551616)
    (hsc2 : sCap2 < 18446744073709551616) (hsl2 : sLen2 < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len) (hleS : oLen ≤ sLen) (hleS2 : oLen ≤ sLen2)
    (hws1 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i)))
    (hws2 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i)))
    (hokS : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase + 8 * i) = true)
    (hokS2 : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase2 + 8 * i) = true)
    (hsb : sBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsb2 : sBase2 + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepSOa : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ oBase + 8 * j)
    (hsepSOb : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepSO2a : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ oBase + 8 * j)
    (hsepSO2b : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp callerEnv.st.nextPtr 8)
    (hptrO : T_OTHER < alignUp callerEnv.st.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp callerEnv.st.nextPtr 8)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (hsC0 : sCap ≠ 0)
    (hpilw0 : pairInLive callerEnv.st.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hneSB : alignUp callerEnv.st.nextPtr 8 ≠ sBase)
    (hwzero : ∀ k, k < oLen → ((specWordOr (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hlocs : callerEnv.locs = ([] : List (Nat × MVal))) :
    ∃ eR : CEnv,
      eR.st = (MState.mk (uninitWordsFrom ((alignUp callerEnv.st.nextPtr 8)) ((oLen) * 8 / 8) ++ ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).mem) ((((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).live).filter (fun q => !(q.1 == ((alignUp callerEnv.st.nextPtr 8))))) ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).nextPtr ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).allocLog (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).freeLog ++ [(((alignUp callerEnv.st.nextPtr 8)), (oLen) * 8)])) ∧
      eR.uw = MirAlloc.initUw ∧
      eR.frameId = 1 ∧
      eR.nextFrame = 4 + 3 * oLen + 1 + 2 * oLen ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (orLP11EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase sCap sLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (false))) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
        cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) =
          Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  obtain ⟨eR, h1, h2, h3, h4, h5, hspec⟩ := orL_pre_lp11_all0_of_caller callerEnv algTag sBitLen ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 hnf hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc hsl hsc2 hsl2 hleO2 hleS hleS2 hws1 hws2 hokS hokS2 hsb hsb2 hsepSOa hsepSOb hsepSO2a hsepSO2b hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 hsC0 hpilw0 hr1_disjW hneSB hwzero
  refine ⟨eR, h1, h2, h3, h4, h5, ?_⟩
  obtain ⟨f0, hf0⟩ := hspec
  refine ⟨f0, ?_⟩
  intro F hF
  have hbody : cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) = cOutcomeOfFrame 1 (CRes.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
    apply cEvalBody_at_fuel_of_evalSpec (body := charonAst_did13) (by rfl) _ hF
    intro f hf
    have hbeq : (charonAst_did13).blk.stmts = ([CAS_892, CAS_900, CAS_901, CAS_902, CAS_903, CAS_904, CAS_905, CAS_916, CAS_917, CAS_918, CAS_929, CAS_930, CAS_962, CAS_963, CAS_964, CAS_966, CAS_967, CAS_969, CAS_970, CAS_971, CAS_982, CAS_983, CAS_984, CAS_985, CAS_986, CAS_987, CAS_988, CAS_999, CAS_1019, CAS_1020, CAS_1021, CAS_1022, CAS_1023, CAS_1024, CAS_1069, CAS_1070, CAS_1071, CAS_1073, CAS_1074, CAS_1075, CAS_1076, CAS_1077, CAS_1099, CAS_1100, CAS_1101, CAS_1102, CAS_1124, CAS_1125, CAS_1126, CAS_1127] ++ [CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]) := by rfl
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
  simp [cOutcomeOfFrame, lookupL_set_self]

-- ============================================================
-- or_body_lp11_hasnz: whole-function cEvalBody result.
-- ============================================================

theorem or_body_lp11_hasnz  (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp callerEnv.st.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616) (hsl : sLen < 18446744073709551616)
    (hsc2 : sCap2 < 18446744073709551616) (hsl2 : sLen2 < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len) (hleS : oLen ≤ sLen) (hleS2 : oLen ≤ sLen2)
    (hws1 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i)))
    (hws2 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i)))
    (hokS : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase + 8 * i) = true)
    (hokS2 : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase2 + 8 * i) = true)
    (hsb : sBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsb2 : sBase2 + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepSOa : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ oBase + 8 * j)
    (hsepSOb : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepSO2a : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ oBase + 8 * j)
    (hsepSO2b : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp callerEnv.st.nextPtr 8)
    (hptrO : T_OTHER < alignUp callerEnv.st.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp callerEnv.st.nextPtr 8)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (hsC0 : sCap ≠ 0)
    (hpilw0 : pairInLive callerEnv.st.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hneSB : alignUp callerEnv.st.nextPtr 8 ≠ sBase)
    (j : Nat)
    (hltj : j < oLen)
    (hpre0s : ∀ k, k < j → ((specWordOr (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hj0s : ((specWordOr (nthW ones1 j) (nthW ones2 j) (nthW ws1 j) (nthW ws2 j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat ≠ 0)
    (hlocs : callerEnv.locs = ([] : List (Nat × MVal))) :
    ∃ eR : CEnv,
      eR.st = (MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk ((alignUp callerEnv.st.nextPtr 8)) [] (false))), (MVal.u ((BitVec.ofNat 64 oLen))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 oLen)))])))])) (((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((orLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)])) ∧
      eR.uw = MirAlloc.initUw ∧
      eR.frameId = 1 ∧
      eR.nextFrame = 4 + 3 * oLen + 2 * j + 3 ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (orLP11EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase sCap sLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (false))) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
        cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) =
          Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  obtain ⟨eR, h1, h2, h3, h4, h5, hspec⟩ := orL_pre_lp11_hasnz_of_caller callerEnv algTag sBitLen ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 hnf hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc hsl hsc2 hsl2 hleO2 hleS hleS2 hws1 hws2 hokS hokS2 hsb hsb2 hsepSOa hsepSOb hsepSO2a hsepSO2b hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 hsC0 hpilw0 hr1_disjW hneSB j hltj hpre0s hj0s
  refine ⟨eR, h1, h2, h3, h4, h5, ?_⟩
  obtain ⟨f0, hf0⟩ := hspec
  refine ⟨f0, ?_⟩
  intro F hF
  have hbody : cEvalBody F charonAst_did13 callerEnv.st (makeArgs algTag) = cOutcomeOfFrame 1 (CRes.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
    apply cEvalBody_at_fuel_of_evalSpec (body := charonAst_did13) (by rfl) _ hF
    intro f hf
    have hbeq : (charonAst_did13).blk.stmts = ([CAS_892, CAS_900, CAS_901, CAS_902, CAS_903, CAS_904, CAS_905, CAS_916, CAS_917, CAS_918, CAS_929, CAS_930, CAS_962, CAS_963, CAS_964, CAS_966, CAS_967, CAS_969, CAS_970, CAS_971, CAS_982, CAS_983, CAS_984, CAS_985, CAS_986, CAS_987, CAS_988, CAS_999, CAS_1019, CAS_1020, CAS_1021, CAS_1022, CAS_1023, CAS_1024, CAS_1069, CAS_1070, CAS_1071, CAS_1073, CAS_1074, CAS_1075, CAS_1076, CAS_1077, CAS_1099, CAS_1100, CAS_1101, CAS_1102, CAS_1124, CAS_1125, CAS_1126, CAS_1127] ++ [CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]) := by rfl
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
  simp [cOutcomeOfFrame, lookupL_set_self]

end MirAlloc
