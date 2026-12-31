import MirCharonSimAndPreStatic
import MirCharonSimAndPrepTailZ
import MirCharonSimAndPreVal

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.deprecated false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

-- ============================================================
-- lp10z arm (all0, %64 = 0): caller-level wrapper.
-- ============================================================

theorem andL_pre_lp10z_all0_of_caller (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 = 0)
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
    (hwzero : ∀ k, k < oLen → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    :
    ∃ eR : CEnv,
      eR.st = (MState.mk (uninitWordsFrom ((alignUp callerEnv.st.nextPtr 8)) ((oLen) * 8 / 8) ++ ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).mem) ((((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).live).filter (fun q => !(q.1 == ((alignUp callerEnv.st.nextPtr 8))))) ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).nextPtr ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).allocLog (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).freeLog ++ [(((alignUp callerEnv.st.nextPtr 8)), (oLen) * 8)])) ∧ eR.uw = MirAlloc.initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = 4 + 2 * oLen + 1 + 2 * oLen ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (andLP10EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase sCap sLen (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25zEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (false))) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts ([CAS_0, CAS_8, CAS_9, CAS_10, CAS_11, CAS_12, CAS_13, CAS_24, CAS_25, CAS_26, CAS_37, CAS_38, CAS_70, CAS_71, CAS_72, CAS_74, CAS_75, CAS_77, CAS_78, CAS_79, CAS_90, CAS_91, CAS_92, CAS_93, CAS_94, CAS_95, CAS_96, CAS_107, CAS_127, CAS_128, CAS_129, CAS_130, CAS_131, CAS_132, CAS_177, CAS_178, CAS_179, CAS_181, CAS_182, CAS_183, CAS_184, CAS_185, CAS_207, CAS_208, CAS_209, CAS_210, CAS_232, CAS_233, CAS_234, CAS_235] ++ [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]) (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
  have hstat := andL_pre_lp10_static callerEnv algTag sBitLen ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen halg3 hbl hoc hol hoc2 hol2 hsc hsl hleO2 hleS hptr hptrO hlo hmemT hmemO hones hother hws1 hokOnes hokOther hokS hob hob2 hsb hsepT0 hsepO0 hsepO2a hsepO2b hsepOU hsepSOa hsepSOb
  have huB_lt : alignUp callerEnv.st.nextPtr 8 < 18446744073709551616 := by omega
  have hpilw : pairInLive (andPreAlloc callerEnv.st oLen).live sBase (sCap * 8) = true :=
    pairInLive_andPreAlloc_of callerEnv.st oLen sBase (sCap * 8) hpilw0
  have hha1 : heapAddrOk ((andPreAlloc callerEnv.st oLen).live.filter (fun q => !(q.1 == sBase))) T_SELF = true :=
    by simp [heapAddrOk, T_SELF_lt_HEAP_LO]
  have hpil2w : pairInLive ((andPreAlloc callerEnv.st oLen).live.filter (fun q => !(q.1 == sBase))) (alignUp callerEnv.st.nextPtr 8) (oLen * 8) = true :=
    pairInLive_filter_new callerEnv.st oLen sBase hneSB
  have halign := andPreAlloc_halign callerEnv.st oLen hol hbound
  have hto : (BitVec.ofNat 64 (alignUp callerEnv.st.nextPtr 8)).toNat = alignUp callerEnv.st.nextPtr 8 := by
    rw [BitVec.toNat_ofNat]
    exact Nat.mod_eq_of_lt huB_lt
  have hwords0 : ∀ k : Nat, k < oLen → (∃ ew : W, lookupL ((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen))).mem (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk (andPreAlloc callerEnv.st oLen).live (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = true) := by
    intro k hk
    refine ⟨(specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2, ?_, ?_, ?_⟩
    · rw [hto]; exact lookupL_andLP10State_uBase oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 (andPreAlloc callerEnv.st oLen) oLen hsepOU k hk
    · exact hwzero k hk
    · rw [hto]; exact heapAddrOk_andPreAlloc_word callerEnv.st oLen k hk hlo
  exact andL_pre_lp10z_tail_all0 (hstat := hstat) (huB_lt := huB_lt) (hsC0 := hsC0) (hpilw := hpilw) (hr1_disjW := hr1_disjW) (hha1 := hha1) (huC0 := huC0) (hpil2w := hpil2w) (hl2C0 := huC0) (halign := halign) (hwords0 := hwords0) (sBase2 := 0) (sCap2 := 0) (sLen2 := 0) (hnf := hnf) (hbl := hbl) (hrm := hrm) (hoc := hoc) (hol := hol) (hoc2 := hoc2) (hol2 := hol2) (hptr := hptr) (hsz := hsz) (hbound := hbound) (hmemT := hmemT) (hmemO := hmemO)

-- ============================================================
-- lp10z arm (hasnz, %64 = 0): caller-level wrapper.
-- ============================================================

theorem andL_pre_lp10z_hasnz_of_caller (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 = 0)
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
    (hpre0s : ∀ k, k < j → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hj0s : ((specWordAnd (nthW ones1 j) (nthW ones2 j) (nthW ws1 j) (unkAtW none j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat ≠ 0)
    :
    ∃ eR : CEnv,
      eR.st = (MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk ((alignUp callerEnv.st.nextPtr 8)) [] (false))), (MVal.u ((BitVec.ofNat 64 oLen))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 oLen)))])))])) (((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)])) ∧ eR.uw = MirAlloc.initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = 4 + 2 * oLen + 2 * j + 3 ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (andLP10EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase sCap sLen (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25zEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (false))) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts ([CAS_0, CAS_8, CAS_9, CAS_10, CAS_11, CAS_12, CAS_13, CAS_24, CAS_25, CAS_26, CAS_37, CAS_38, CAS_70, CAS_71, CAS_72, CAS_74, CAS_75, CAS_77, CAS_78, CAS_79, CAS_90, CAS_91, CAS_92, CAS_93, CAS_94, CAS_95, CAS_96, CAS_107, CAS_127, CAS_128, CAS_129, CAS_130, CAS_131, CAS_132, CAS_177, CAS_178, CAS_179, CAS_181, CAS_182, CAS_183, CAS_184, CAS_185, CAS_207, CAS_208, CAS_209, CAS_210, CAS_232, CAS_233, CAS_234, CAS_235] ++ [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]) (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
  have hstat := andL_pre_lp10_static callerEnv algTag sBitLen ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen halg3 hbl hoc hol hoc2 hol2 hsc hsl hleO2 hleS hptr hptrO hlo hmemT hmemO hones hother hws1 hokOnes hokOther hokS hob hob2 hsb hsepT0 hsepO0 hsepO2a hsepO2b hsepOU hsepSOa hsepSOb
  have huB_lt : alignUp callerEnv.st.nextPtr 8 < 18446744073709551616 := by omega
  have hpilw : pairInLive (andPreAlloc callerEnv.st oLen).live sBase (sCap * 8) = true :=
    pairInLive_andPreAlloc_of callerEnv.st oLen sBase (sCap * 8) hpilw0
  have hha1 : heapAddrOk ((andPreAlloc callerEnv.st oLen).live.filter (fun q => !(q.1 == sBase))) T_SELF = true :=
    by simp [heapAddrOk, T_SELF_lt_HEAP_LO]
  have hpil2w : pairInLive ((andPreAlloc callerEnv.st oLen).live.filter (fun q => !(q.1 == sBase))) (alignUp callerEnv.st.nextPtr 8) (oLen * 8) = true :=
    pairInLive_filter_new callerEnv.st oLen sBase hneSB
  have halign := andPreAlloc_halign callerEnv.st oLen hol hbound
  have hto : (BitVec.ofNat 64 (alignUp callerEnv.st.nextPtr 8)).toNat = alignUp callerEnv.st.nextPtr 8 := by
    rw [BitVec.toNat_ofNat]
    exact Nat.mod_eq_of_lt huB_lt
  have hltj' : ((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * j < ((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8)) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 oLen)).toNat))).toNat))).toNat := by
    rw [← halign]
    omega
  have hpre0 : ∀ k : Nat, k < j → (∃ ew : W, lookupL ((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen))).mem (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk (andPreAlloc callerEnv.st oLen).live (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = true) := by
    intro k hk
    refine ⟨(specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2, ?_, ?_, ?_⟩
    · rw [hto]; exact lookupL_andLP10State_uBase oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 (andPreAlloc callerEnv.st oLen) oLen hsepOU k (Nat.lt_trans hk hltj)
    · exact hpre0s k hk
    · rw [hto]; exact heapAddrOk_andPreAlloc_word callerEnv.st oLen k (Nat.lt_trans hk hltj) hlo
  have hj0 : ∃ ew : W, lookupL ((andLP10State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc callerEnv.st oLen))).mem (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * j) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk (andPreAlloc callerEnv.st oLen).live (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * j) = true := by
    refine ⟨(specWordAnd (nthW ones1 j) (nthW ones2 j) (nthW ws1 j) (unkAtW none j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2, ?_, ?_, ?_⟩
    · rw [hto]; exact lookupL_andLP10State_uBase oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 (andPreAlloc callerEnv.st oLen) oLen hsepOU j hltj
    · exact hj0s
    · rw [hto]; exact heapAddrOk_andPreAlloc_word callerEnv.st oLen j hltj hlo
  exact andL_pre_lp10z_tail_hasnz (hstat := hstat) (huB_lt := huB_lt) (hsC0 := hsC0) (hpilw := hpilw) (hr1_disjW := hr1_disjW) (hha1 := hha1) (huC0 := huC0) (hpil2w := hpil2w) (j := j) (hltj := hltj') (hpre0 := hpre0) (hj0 := hj0) (sBase2 := 0) (sCap2 := 0) (sLen2 := 0) (hnf := hnf) (hbl := hbl) (hrm := hrm) (hoc := hoc) (hol := hol) (hoc2 := hoc2) (hol2 := hol2) (hptr := hptr) (hsz := hsz) (hbound := hbound) (hmemT := hmemT) (hmemO := hmemO)

-- ============================================================
-- lp01z arm (all0, %64 = 0): caller-level wrapper.
-- ============================================================

theorem andL_pre_lp01z_all0_of_caller (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 = 0)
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
    (hwzero : ∀ k, k < oLen → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    :
    ∃ eR : CEnv,
      eR.st = (MState.mk (uninitWordsFrom ((alignUp callerEnv.st.nextPtr 8)) ((oLen) * 8 / 8) ++ ((((MState.mk (setLocal (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog)))).mem) ((((((MState.mk (setLocal (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog)))).live).filter (fun q => !(q.1 == ((alignUp callerEnv.st.nextPtr 8))))) ((((MState.mk (setLocal (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog)))).nextPtr ((((MState.mk (setLocal (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog)))).allocLog (((((MState.mk (setLocal (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog)))).freeLog ++ [(((alignUp callerEnv.st.nextPtr 8)), (oLen) * 8)])) ∧ eR.uw = MirAlloc.initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = 4 + 2 * oLen + 1 + 2 * oLen ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (andLP01EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25zEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (true))) (encSlot callerEnv.nextFrame 16) (MVal.ptr (PRef.mk (T_OTHER) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 16) MVal.undef) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts ([CAS_0, CAS_8, CAS_9, CAS_10, CAS_11, CAS_12, CAS_13, CAS_24, CAS_25, CAS_26, CAS_37, CAS_38, CAS_70, CAS_71, CAS_72, CAS_74, CAS_75, CAS_77, CAS_78, CAS_79, CAS_90, CAS_91, CAS_92, CAS_93, CAS_94, CAS_95, CAS_96, CAS_107, CAS_127, CAS_128, CAS_129, CAS_130, CAS_131, CAS_132, CAS_177, CAS_178, CAS_179, CAS_181, CAS_182, CAS_183, CAS_184, CAS_185, CAS_207, CAS_208, CAS_209, CAS_210, CAS_232, CAS_233, CAS_234, CAS_235] ++ [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]) (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
  have hstat := andL_pre_lp01_static callerEnv algTag sBitLen ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 halg3 hbl hoc hol hoc2 hol2 hsc2 hsl2 hleO2 hleS2 hptr hptrO hlo hmemT hmemO hones hother hws2 hokOnes hokOther hokS2 hob hob2 hsb2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU hsepSO2a hsepSO2b
  have huB_lt : alignUp callerEnv.st.nextPtr 8 < 18446744073709551616 := by omega
  have hpil2 : pairInLive (andPreAlloc callerEnv.st oLen).live (alignUp callerEnv.st.nextPtr 8) (oLen * 8) = true := by
    rw [andPreAlloc_live]
    simp [pairInLive]
  have halign := andPreAlloc_halign callerEnv.st oLen hol hbound
  have hto : (BitVec.ofNat 64 (alignUp callerEnv.st.nextPtr 8)).toNat = alignUp callerEnv.st.nextPtr 8 := by
    rw [BitVec.toNat_ofNat]
    exact Nat.mod_eq_of_lt huB_lt
  have hwords0 : ∀ k : Nat, k < oLen → (∃ ew : W, lookupL (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk (andPreAlloc callerEnv.st oLen).live (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = true) := by
    intro k hk
    refine ⟨(specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2, ?_, ?_, ?_⟩
    · rw [hto]; exact lookupL_andLP01State_uBase oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 (andPreAlloc callerEnv.st oLen) oLen hsepOU k hk
    · exact hwzero k hk
    · rw [hto]; exact heapAddrOk_andPreAlloc_word callerEnv.st oLen k hk hlo
  exact andL_pre_lp01z_tail_all0 (hstat := hstat) (huB_lt := huB_lt) (huC0 := huC0) (hpil2 := hpil2) (halign := halign) (hwords0 := hwords0) (sBase := 0) (sCap := 0) (sLen := 0) (hnf := hnf) (hbl := hbl) (hrm := hrm) (hoc := hoc) (hol := hol) (hoc2 := hoc2) (hol2 := hol2) (hptr := hptr) (hsz := hsz) (hbound := hbound) (hmemT := hmemT) (hmemO := hmemO)

-- ============================================================
-- lp01z arm (hasnz, %64 = 0): caller-level wrapper.
-- ============================================================

theorem andL_pre_lp01z_hasnz_of_caller (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 = 0)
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
    (hpre0s : ∀ k, k < j → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hj0s : ((specWordAnd (nthW ones1 j) (nthW ones2 j) (unkAtW none j) (nthW ws2 j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat ≠ 0)
    :
    ∃ eR : CEnv,
      eR.st = (MState.mk (setLocal (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk ((alignUp callerEnv.st.nextPtr 8)) [] (false))), (MVal.u ((BitVec.ofNat 64 oLen))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 oLen)))])))])) (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).live (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).nextPtr (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).allocLog (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).freeLog) ∧ eR.uw = MirAlloc.initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = 4 + 2 * oLen + 2 * j + 3 ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (andLP01EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25zEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (true))) (encSlot callerEnv.nextFrame 16) (MVal.ptr (PRef.mk (T_OTHER) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 16) MVal.undef) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts ([CAS_0, CAS_8, CAS_9, CAS_10, CAS_11, CAS_12, CAS_13, CAS_24, CAS_25, CAS_26, CAS_37, CAS_38, CAS_70, CAS_71, CAS_72, CAS_74, CAS_75, CAS_77, CAS_78, CAS_79, CAS_90, CAS_91, CAS_92, CAS_93, CAS_94, CAS_95, CAS_96, CAS_107, CAS_127, CAS_128, CAS_129, CAS_130, CAS_131, CAS_132, CAS_177, CAS_178, CAS_179, CAS_181, CAS_182, CAS_183, CAS_184, CAS_185, CAS_207, CAS_208, CAS_209, CAS_210, CAS_232, CAS_233, CAS_234, CAS_235] ++ [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]) (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
  have hstat := andL_pre_lp01_static callerEnv algTag sBitLen ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 halg3 hbl hoc hol hoc2 hol2 hsc2 hsl2 hleO2 hleS2 hptr hptrO hlo hmemT hmemO hones hother hws2 hokOnes hokOther hokS2 hob hob2 hsb2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU hsepSO2a hsepSO2b
  have huB_lt : alignUp callerEnv.st.nextPtr 8 < 18446744073709551616 := by omega
  have hpil2 : pairInLive (andPreAlloc callerEnv.st oLen).live (alignUp callerEnv.st.nextPtr 8) (oLen * 8) = true := by
    rw [andPreAlloc_live]
    simp [pairInLive]
  have halign := andPreAlloc_halign callerEnv.st oLen hol hbound
  have hto : (BitVec.ofNat 64 (alignUp callerEnv.st.nextPtr 8)).toNat = alignUp callerEnv.st.nextPtr 8 := by
    rw [BitVec.toNat_ofNat]
    exact Nat.mod_eq_of_lt huB_lt
  have hltj' : ((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * j < ((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8)) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 oLen)).toNat))).toNat))).toNat := by
    rw [← halign]
    omega
  have hpre0 : ∀ k : Nat, k < j → (∃ ew : W, lookupL (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk (andPreAlloc callerEnv.st oLen).live (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = true) := by
    intro k hk
    refine ⟨(specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2, ?_, ?_, ?_⟩
    · rw [hto]; exact lookupL_andLP01State_uBase oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 (andPreAlloc callerEnv.st oLen) oLen hsepOU k (Nat.lt_trans hk hltj)
    · exact hpre0s k hk
    · rw [hto]; exact heapAddrOk_andPreAlloc_word callerEnv.st oLen k (Nat.lt_trans hk hltj) hlo
  have hj0 : ∃ ew : W, lookupL (andLP01State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc callerEnv.st oLen)).mem (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * j) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk (andPreAlloc callerEnv.st oLen).live (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * j) = true := by
    refine ⟨(specWordAnd (nthW ones1 j) (nthW ones2 j) (unkAtW none j) (nthW ws2 j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2, ?_, ?_, ?_⟩
    · rw [hto]; exact lookupL_andLP01State_uBase oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 (andPreAlloc callerEnv.st oLen) oLen hsepOU j hltj
    · exact hj0s
    · rw [hto]; exact heapAddrOk_andPreAlloc_word callerEnv.st oLen j hltj hlo
  exact andL_pre_lp01z_tail_hasnz (hstat := hstat) (huB_lt := huB_lt) (j := j) (hltj := hltj') (hpre0 := hpre0) (hj0 := hj0) (hol0 := huC0) (sBase := 0) (sCap := 0) (sLen := 0) (hnf := hnf) (hbl := hbl) (hrm := hrm) (hoc := hoc) (hol := hol) (hoc2 := hoc2) (hol2 := hol2) (hptr := hptr) (hsz := hsz) (hbound := hbound) (hmemT := hmemT) (hmemO := hmemO)

-- ============================================================
-- lp11z arm (all0, %64 = 0): caller-level wrapper.
-- ============================================================

theorem andL_pre_lp11z_all0_of_caller (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 = 0)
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
    (hwzero : ∀ k, k < oLen → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    :
    ∃ eR : CEnv,
      eR.st = (MState.mk (uninitWordsFrom ((alignUp callerEnv.st.nextPtr 8)) ((oLen) * 8 / 8) ++ ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).mem) ((((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).live).filter (fun q => !(q.1 == ((alignUp callerEnv.st.nextPtr 8))))) ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).nextPtr ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).allocLog (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).freeLog ++ [(((alignUp callerEnv.st.nextPtr 8)), (oLen) * 8)])) ∧ eR.uw = MirAlloc.initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = 4 + 3 * oLen + 1 + 2 * oLen ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (andLP11EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase sCap sLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25zEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (false))) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts ([CAS_0, CAS_8, CAS_9, CAS_10, CAS_11, CAS_12, CAS_13, CAS_24, CAS_25, CAS_26, CAS_37, CAS_38, CAS_70, CAS_71, CAS_72, CAS_74, CAS_75, CAS_77, CAS_78, CAS_79, CAS_90, CAS_91, CAS_92, CAS_93, CAS_94, CAS_95, CAS_96, CAS_107, CAS_127, CAS_128, CAS_129, CAS_130, CAS_131, CAS_132, CAS_177, CAS_178, CAS_179, CAS_181, CAS_182, CAS_183, CAS_184, CAS_185, CAS_207, CAS_208, CAS_209, CAS_210, CAS_232, CAS_233, CAS_234, CAS_235] ++ [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]) (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
  have hstat := andL_pre_lp11_static callerEnv algTag sBitLen ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 halg3 hbl hoc hol hoc2 hol2 hsc hsl hsc2 hsl2 hleO2 hleS hleS2 hptr hptrO hlo hmemT hmemO hones hother hws1 hws2 hokOnes hokOther hokS hokS2 hob hob2 hsb hsb2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU hsepSOa hsepSOb hsepSO2a hsepSO2b
  have huB_lt : alignUp callerEnv.st.nextPtr 8 < 18446744073709551616 := by omega
  have hpilw : pairInLive (andPreAlloc callerEnv.st oLen).live sBase (sCap * 8) = true :=
    pairInLive_andPreAlloc_of callerEnv.st oLen sBase (sCap * 8) hpilw0
  have hha1 : heapAddrOk ((andPreAlloc callerEnv.st oLen).live.filter (fun q => !(q.1 == sBase))) T_SELF = true :=
    by simp [heapAddrOk, T_SELF_lt_HEAP_LO]
  have hpil2w : pairInLive ((andPreAlloc callerEnv.st oLen).live.filter (fun q => !(q.1 == sBase))) (alignUp callerEnv.st.nextPtr 8) (oLen * 8) = true :=
    pairInLive_filter_new callerEnv.st oLen sBase hneSB
  have halign := andPreAlloc_halign callerEnv.st oLen hol hbound
  have hto : (BitVec.ofNat 64 (alignUp callerEnv.st.nextPtr 8)).toNat = alignUp callerEnv.st.nextPtr 8 := by
    rw [BitVec.toNat_ofNat]
    exact Nat.mod_eq_of_lt huB_lt
  have hwords0 : ∀ k : Nat, k < oLen → (∃ ew : W, lookupL ((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen))).mem (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk (andPreAlloc callerEnv.st oLen).live (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = true) := by
    intro k hk
    refine ⟨(specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2, ?_, ?_, ?_⟩
    · rw [hto]; exact lookupL_andLP11State_uBase oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 (andPreAlloc callerEnv.st oLen) oLen hsepOU k hk
    · exact hwzero k hk
    · rw [hto]; exact heapAddrOk_andPreAlloc_word callerEnv.st oLen k hk hlo
  exact andL_pre_lp11z_tail_all0 (hstat := hstat) (huB_lt := huB_lt) (hsC0 := hsC0) (hpilw := hpilw) (hr1_disjW := hr1_disjW) (hha1 := hha1) (huC0 := huC0) (hpil2w := hpil2w) (hl2C0 := huC0) (halign := halign) (hwords0 := hwords0) (hnf := hnf) (hbl := hbl) (hrm := hrm) (hoc := hoc) (hol := hol) (hoc2 := hoc2) (hol2 := hol2) (hptr := hptr) (hsz := hsz) (hbound := hbound) (hmemT := hmemT) (hmemO := hmemO)

-- ============================================================
-- lp11z arm (hasnz, %64 = 0): caller-level wrapper.
-- ============================================================

theorem andL_pre_lp11z_hasnz_of_caller (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hrm : sBitLen % 64 = 0)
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
    (hpre0s : ∀ k, k < j → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hj0s : ((specWordAnd (nthW ones1 j) (nthW ones2 j) (nthW ws1 j) (nthW ws2 j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat ≠ 0)
    :
    ∃ eR : CEnv,
      eR.st = (MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk ((alignUp callerEnv.st.nextPtr 8)) [] (false))), (MVal.u ((BitVec.ofNat 64 oLen))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 oLen)))])))])) (((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).nextPtr (((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).allocLog ((((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen)))).freeLog ++ [((sBase), (sCap) * 8)])) ∧ eR.uw = MirAlloc.initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = 4 + 3 * oLen + 2 * j + 3 ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (andLP11EnvSeq (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase sCap sLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25zEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (false))) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA (alignUp callerEnv.st.nextPtr 8) oLen 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp callerEnv.st.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts ([CAS_0, CAS_8, CAS_9, CAS_10, CAS_11, CAS_12, CAS_13, CAS_24, CAS_25, CAS_26, CAS_37, CAS_38, CAS_70, CAS_71, CAS_72, CAS_74, CAS_75, CAS_77, CAS_78, CAS_79, CAS_90, CAS_91, CAS_92, CAS_93, CAS_94, CAS_95, CAS_96, CAS_107, CAS_127, CAS_128, CAS_129, CAS_130, CAS_131, CAS_132, CAS_177, CAS_178, CAS_179, CAS_181, CAS_182, CAS_183, CAS_184, CAS_185, CAS_207, CAS_208, CAS_209, CAS_210, CAS_232, CAS_233, CAS_234, CAS_235] ++ [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]) (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
  have hstat := andL_pre_lp11_static callerEnv algTag sBitLen ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 halg3 hbl hoc hol hoc2 hol2 hsc hsl hsc2 hsl2 hleO2 hleS hleS2 hptr hptrO hlo hmemT hmemO hones hother hws1 hws2 hokOnes hokOther hokS hokS2 hob hob2 hsb hsb2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU hsepSOa hsepSOb hsepSO2a hsepSO2b
  have huB_lt : alignUp callerEnv.st.nextPtr 8 < 18446744073709551616 := by omega
  have hpilw : pairInLive (andPreAlloc callerEnv.st oLen).live sBase (sCap * 8) = true :=
    pairInLive_andPreAlloc_of callerEnv.st oLen sBase (sCap * 8) hpilw0
  have hha1 : heapAddrOk ((andPreAlloc callerEnv.st oLen).live.filter (fun q => !(q.1 == sBase))) T_SELF = true :=
    by simp [heapAddrOk, T_SELF_lt_HEAP_LO]
  have hpil2w : pairInLive ((andPreAlloc callerEnv.st oLen).live.filter (fun q => !(q.1 == sBase))) (alignUp callerEnv.st.nextPtr 8) (oLen * 8) = true :=
    pairInLive_filter_new callerEnv.st oLen sBase hneSB
  have halign := andPreAlloc_halign callerEnv.st oLen hol hbound
  have hto : (BitVec.ofNat 64 (alignUp callerEnv.st.nextPtr 8)).toNat = alignUp callerEnv.st.nextPtr 8 := by
    rw [BitVec.toNat_ofNat]
    exact Nat.mod_eq_of_lt huB_lt
  have hltj' : ((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * j < ((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8)) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 oLen)).toNat))).toNat))).toNat := by
    rw [← halign]
    omega
  have hpre0 : ∀ k : Nat, k < j → (∃ ew : W, lookupL ((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen))).mem (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk (andPreAlloc callerEnv.st oLen).live (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * k) = true) := by
    intro k hk
    refine ⟨(specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2, ?_, ?_, ?_⟩
    · rw [hto]; exact lookupL_andLP11State_uBase oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 (andPreAlloc callerEnv.st oLen) oLen hsepOU k (Nat.lt_trans hk hltj)
    · exact hpre0s k hk
    · rw [hto]; exact heapAddrOk_andPreAlloc_word callerEnv.st oLen k (Nat.lt_trans hk hltj) hlo
  have hj0 : ∃ ew : W, lookupL ((andLP11State oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc callerEnv.st oLen))).mem (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * j) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk (andPreAlloc callerEnv.st oLen).live (((BitVec.ofNat 64 (((alignUp callerEnv.st.nextPtr 8))))).toNat + 8 * j) = true := by
    refine ⟨(specWordAnd (nthW ones1 j) (nthW ones2 j) (nthW ws1 j) (nthW ws2 j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2, ?_, ?_, ?_⟩
    · rw [hto]; exact lookupL_andLP11State_uBase oBase (alignUp callerEnv.st.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 (andPreAlloc callerEnv.st oLen) oLen hsepOU j hltj
    · exact hj0s
    · rw [hto]; exact heapAddrOk_andPreAlloc_word callerEnv.st oLen j hltj hlo
  exact andL_pre_lp11z_tail_hasnz (hstat := hstat) (huB_lt := huB_lt) (hsC0 := hsC0) (hpilw := hpilw) (hr1_disjW := hr1_disjW) (hha1 := hha1) (huC0 := huC0) (hpil2w := hpil2w) (j := j) (hltj := hltj') (hpre0 := hpre0) (hj0 := hj0) (hnf := hnf) (hbl := hbl) (hrm := hrm) (hoc := hoc) (hol := hol) (hoc2 := hoc2) (hol2 := hol2) (hptr := hptr) (hsz := hsz) (hbound := hbound) (hmemT := hmemT) (hmemO := hmemO)

end MirAlloc
