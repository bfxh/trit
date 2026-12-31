import MirCharonSimAndPreBody

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.deprecated false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

-- ============================================================
-- inst bb: callerEnv := CEnv.mk [] s initUw 1 1 (locs = [], nextFrame = 1)
-- ============================================================

theorem and_inst_bb
    (s : MState)
    (algTag sBitLen oCap oLen o2Base o2Cap o2Len : Nat)
    (ones1 ones2 ws1 ws2 : List W)
    (uBase : Nat)
    (hbl : sBitLen < 18446744073709551616)
    (hmlt : sBitLen % 64 < 18446744073709551616)
    (hrm : sBitLen % 64 = 0)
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
  exact and_body_bb (CEnv.mk ([] : List (Nat × MVal)) s initUw 1 1) algTag sBitLen oCap oLen o2Base o2Cap o2Len ones1 ones2 ws1 ws2 uBase rfl hbl hmlt hrm hoc hol hoc2 hol2 halg3 hleO2 hmemT hmemO hones hother hokOnes hokOther hsepT0 hsepO0 hsepO2a rfl

-- ============================================================
-- inst lp10_all0: callerEnv := CEnv.mk [] s initUw 1 1 (locs = [], nextFrame = 1)
-- ============================================================

theorem and_inst_lp10_all0
    (s : MState)
    (algTag sBitLen : Nat)
    (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen : Nat)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp s.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616)
    (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616)
    (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616)
    (hsl : sLen < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len)
    (hleS : oLen ≤ sLen)
    (hws1 : ∀ i, i < oLen → lookupL s.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i)))
    (hokS : ∀ i, i < oLen → heapAddrOk s.live (sBase + 8 * i) = true)
    (hsb : sBase + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepSOa : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ oBase + 8 * j)
    (hsepSOb : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp s.nextPtr 8)
    (hptrO : T_OTHER < alignUp s.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp s.nextPtr 8)
    (hmemT : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]))
    (hones : ∀ i, i < oLen → lookupL s.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL s.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk s.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk s.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (hsC0 : sCap ≠ 0)
    (hpilw0 : pairInLive s.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hneSB : alignUp s.nextPtr 8 ≠ sBase)
    (hwzero : ∀ k, k < oLen → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    : ∃ eR : CEnv,
          eR.st = (MState.mk (uninitWordsFrom ((alignUp s.nextPtr 8)) ((oLen) * 8 / 8) ++ ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).mem) ((((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).live).filter (fun q => !(q.1 == ((alignUp s.nextPtr 8))))) ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).nextPtr ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).allocLog (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).freeLog ++ [(((alignUp s.nextPtr 8)), (oLen) * 8)])) ∧
          eR.uw = MirAlloc.initUw ∧
          eR.frameId = 1 ∧
          eR.nextFrame = 4 + 2 * oLen + 1 + 2 * oLen ∧
          (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
            (andLP10EnvSeq (andPreAlloc s oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp s.nextPtr 8) oLen sBase sCap sLen (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).locs (encSlot 1 5) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 5) MVal.undef) (encSlot 1 4) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 10) (MVal.prod [])) (encSlot 1 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot 1 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).st MirAlloc.initUw 1 ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot 1 11) (MVal.u ((specLastMask sBitLen)))) (encSlot 1 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot 1 15) MVal.undef) (encSlot 1 14) (MVal.b (false))) (encSlot 1 13) (MVal.b (false))) (encSlot 1 18) (MVal.b (false))) (encSlot 1 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 21) MVal.undef) (encSlot 1 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 20) MVal.undef) (encSlot 1 19) ((vecValA (alignUp s.nextPtr 8) oLen 0))) (encSlot 1 19) MVal.undef) (encSlot 1 17) (MVal.opt (some ((vecValA (alignUp s.nextPtr 8) oLen 0))))) (encSlot 1 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 25) MVal.undef) (encSlot 1 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 24) MVal.undef) (encSlot 1 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 23) MVal.undef) (encSlot 1 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 22) MVal.undef) (encSlot 1 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
            (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) MVal.undef)
            (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
          (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
            cEvalBody F charonAst_did12 s (makeArgs algTag) =
              Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  exact and_body_lp10_all0 (CEnv.mk ([] : List (Nat × MVal)) s initUw 1 1) algTag sBitLen ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen rfl hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc hsl hleO2 hleS hws1 hokS hsb hsepSOa hsepSOb hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 hsC0 hpilw0 hr1_disjW hneSB hwzero rfl

-- ============================================================
-- inst lp10_hasnz: callerEnv := CEnv.mk [] s initUw 1 1 (locs = [], nextFrame = 1)
-- ============================================================

theorem and_inst_lp10_hasnz
    (s : MState)
    (algTag sBitLen : Nat)
    (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen : Nat)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp s.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616)
    (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616)
    (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616)
    (hsl : sLen < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len)
    (hleS : oLen ≤ sLen)
    (hws1 : ∀ i, i < oLen → lookupL s.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i)))
    (hokS : ∀ i, i < oLen → heapAddrOk s.live (sBase + 8 * i) = true)
    (hsb : sBase + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepSOa : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ oBase + 8 * j)
    (hsepSOb : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp s.nextPtr 8)
    (hptrO : T_OTHER < alignUp s.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp s.nextPtr 8)
    (hmemT : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]))
    (hones : ∀ i, i < oLen → lookupL s.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL s.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk s.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk s.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (hsC0 : sCap ≠ 0)
    (hpilw0 : pairInLive s.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hneSB : alignUp s.nextPtr 8 ≠ sBase)
    (j : Nat)
    (hltj : j < oLen)
    (hpre0s : ∀ k, k < j → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hj0s : ((specWordAnd (nthW ones1 j) (nthW ones2 j) (nthW ws1 j) (unkAtW none j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat ≠ 0)
    : ∃ eR : CEnv,
          eR.st = (MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk ((alignUp s.nextPtr 8)) [] (false))), (MVal.u ((BitVec.ofNat 64 oLen))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 oLen)))])))])) (((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).nextPtr (((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).allocLog ((((andLP10State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)])) ∧
          eR.uw = MirAlloc.initUw ∧
          eR.frameId = 1 ∧
          eR.nextFrame = 4 + 2 * oLen + 2 * j + 3 ∧
          (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
            (andLP10EnvSeq (andPreAlloc s oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp s.nextPtr 8) oLen sBase sCap sLen (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).locs (encSlot 1 5) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 5) MVal.undef) (encSlot 1 4) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 10) (MVal.prod [])) (encSlot 1 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot 1 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).st MirAlloc.initUw 1 ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot 1 11) (MVal.u ((specLastMask sBitLen)))) (encSlot 1 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot 1 15) MVal.undef) (encSlot 1 14) (MVal.b (false))) (encSlot 1 13) (MVal.b (false))) (encSlot 1 18) (MVal.b (false))) (encSlot 1 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 21) MVal.undef) (encSlot 1 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 20) MVal.undef) (encSlot 1 19) ((vecValA (alignUp s.nextPtr 8) oLen 0))) (encSlot 1 19) MVal.undef) (encSlot 1 17) (MVal.opt (some ((vecValA (alignUp s.nextPtr 8) oLen 0))))) (encSlot 1 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 25) MVal.undef) (encSlot 1 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 24) MVal.undef) (encSlot 1 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 23) MVal.undef) (encSlot 1 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 22) MVal.undef) (encSlot 1 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
            (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) MVal.undef)
            (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
          (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
            cEvalBody F charonAst_did12 s (makeArgs algTag) =
              Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  exact and_body_lp10_hasnz (CEnv.mk ([] : List (Nat × MVal)) s initUw 1 1) algTag sBitLen ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen rfl hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc hsl hleO2 hleS hws1 hokS hsb hsepSOa hsepSOb hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 hsC0 hpilw0 hr1_disjW hneSB j hltj hpre0s hj0s rfl

-- ============================================================
-- inst lp01_all0: callerEnv := CEnv.mk [] s initUw 1 1 (locs = [], nextFrame = 1)
-- ============================================================

theorem and_inst_lp01_all0
    (s : MState)
    (algTag sBitLen : Nat)
    (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 : Nat)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp s.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616)
    (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616)
    (hol2 : o2Len < 18446744073709551616)
    (hsc2 : sCap2 < 18446744073709551616)
    (hsl2 : sLen2 < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len)
    (hleS2 : oLen ≤ sLen2)
    (hws2 : ∀ i, i < oLen → lookupL s.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i)))
    (hokS2 : ∀ i, i < oLen → heapAddrOk s.live (sBase2 + 8 * i) = true)
    (hsb2 : sBase2 + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepSO2a : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ oBase + 8 * j)
    (hsepSO2b : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp s.nextPtr 8)
    (hptrO : T_OTHER < alignUp s.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp s.nextPtr 8)
    (hmemT : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]))
    (hmemO : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]))
    (hones : ∀ i, i < oLen → lookupL s.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL s.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk s.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk s.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (hwzero : ∀ k, k < oLen → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    : ∃ eR : CEnv,
          eR.st = (MState.mk (uninitWordsFrom ((alignUp s.nextPtr 8)) ((oLen) * 8 / 8) ++ ((((MState.mk (setLocal (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).live (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).nextPtr (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).allocLog (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).freeLog)))).mem) ((((((MState.mk (setLocal (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).live (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).nextPtr (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).allocLog (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).freeLog)))).live).filter (fun q => !(q.1 == ((alignUp s.nextPtr 8))))) ((((MState.mk (setLocal (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).live (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).nextPtr (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).allocLog (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).freeLog)))).nextPtr ((((MState.mk (setLocal (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).live (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).nextPtr (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).allocLog (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).freeLog)))).allocLog (((((MState.mk (setLocal (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).live (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).nextPtr (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).allocLog (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).freeLog)))).freeLog ++ [(((alignUp s.nextPtr 8)), (oLen) * 8)])) ∧
          eR.uw = MirAlloc.initUw ∧
          eR.frameId = 1 ∧
          eR.nextFrame = 4 + 2 * oLen + 1 + 2 * oLen ∧
          (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
            (andLP01EnvSeq (andPreAlloc s oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp s.nextPtr 8) oLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).locs (encSlot 1 5) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 5) MVal.undef) (encSlot 1 4) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 10) (MVal.prod [])) (encSlot 1 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot 1 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).st MirAlloc.initUw 1 ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot 1 11) (MVal.u ((specLastMask sBitLen)))) (encSlot 1 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot 1 15) MVal.undef) (encSlot 1 14) (MVal.b (true))) (encSlot 1 16) (MVal.ptr (PRef.mk (T_OTHER) [(PStep.field 2)] (false)))) (encSlot 1 16) MVal.undef) (encSlot 1 13) (MVal.b (false))) (encSlot 1 18) (MVal.b (false))) (encSlot 1 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 21) MVal.undef) (encSlot 1 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 20) MVal.undef) (encSlot 1 19) ((vecValA (alignUp s.nextPtr 8) oLen 0))) (encSlot 1 19) MVal.undef) (encSlot 1 17) (MVal.opt (some ((vecValA (alignUp s.nextPtr 8) oLen 0))))) (encSlot 1 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 25) MVal.undef) (encSlot 1 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 24) MVal.undef) (encSlot 1 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 23) MVal.undef) (encSlot 1 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 22) MVal.undef) (encSlot 1 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
            (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) MVal.undef)
            (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
          (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
            cEvalBody F charonAst_did12 s (makeArgs algTag) =
              Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  exact and_body_lp01_all0 (CEnv.mk ([] : List (Nat × MVal)) s initUw 1 1) algTag sBitLen ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 rfl hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc2 hsl2 hleO2 hleS2 hws2 hokS2 hsb2 hsepSO2a hsepSO2b hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 hwzero rfl

-- ============================================================
-- inst lp01_hasnz: callerEnv := CEnv.mk [] s initUw 1 1 (locs = [], nextFrame = 1)
-- ============================================================

theorem and_inst_lp01_hasnz
    (s : MState)
    (algTag sBitLen : Nat)
    (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 : Nat)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp s.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616)
    (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616)
    (hol2 : o2Len < 18446744073709551616)
    (hsc2 : sCap2 < 18446744073709551616)
    (hsl2 : sLen2 < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len)
    (hleS2 : oLen ≤ sLen2)
    (hws2 : ∀ i, i < oLen → lookupL s.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i)))
    (hokS2 : ∀ i, i < oLen → heapAddrOk s.live (sBase2 + 8 * i) = true)
    (hsb2 : sBase2 + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepSO2a : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ oBase + 8 * j)
    (hsepSO2b : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp s.nextPtr 8)
    (hptrO : T_OTHER < alignUp s.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp s.nextPtr 8)
    (hmemT : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]))
    (hmemO : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]))
    (hones : ∀ i, i < oLen → lookupL s.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL s.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk s.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk s.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (j : Nat)
    (hltj : j < oLen)
    (hpre0s : ∀ k, k < j → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hj0s : ((specWordAnd (nthW ones1 j) (nthW ones2 j) (unkAtW none j) (nthW ws2 j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat ≠ 0)
    : ∃ eR : CEnv,
          eR.st = (MState.mk (setLocal (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk ((alignUp s.nextPtr 8)) [] (false))), (MVal.u ((BitVec.ofNat 64 oLen))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 oLen)))])))])) (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).live (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).nextPtr (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).allocLog (andLP01State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws2 oLen (andPreAlloc s oLen)).freeLog) ∧
          eR.uw = MirAlloc.initUw ∧
          eR.frameId = 1 ∧
          eR.nextFrame = 4 + 2 * oLen + 2 * j + 3 ∧
          (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
            (andLP01EnvSeq (andPreAlloc s oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp s.nextPtr 8) oLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).locs (encSlot 1 5) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 5) MVal.undef) (encSlot 1 4) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 10) (MVal.prod [])) (encSlot 1 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot 1 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).st MirAlloc.initUw 1 ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot 1 11) (MVal.u ((specLastMask sBitLen)))) (encSlot 1 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot 1 15) MVal.undef) (encSlot 1 14) (MVal.b (true))) (encSlot 1 16) (MVal.ptr (PRef.mk (T_OTHER) [(PStep.field 2)] (false)))) (encSlot 1 16) MVal.undef) (encSlot 1 13) (MVal.b (false))) (encSlot 1 18) (MVal.b (false))) (encSlot 1 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 21) MVal.undef) (encSlot 1 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 20) MVal.undef) (encSlot 1 19) ((vecValA (alignUp s.nextPtr 8) oLen 0))) (encSlot 1 19) MVal.undef) (encSlot 1 17) (MVal.opt (some ((vecValA (alignUp s.nextPtr 8) oLen 0))))) (encSlot 1 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 25) MVal.undef) (encSlot 1 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 24) MVal.undef) (encSlot 1 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 23) MVal.undef) (encSlot 1 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 22) MVal.undef) (encSlot 1 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
            (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) MVal.undef)
            (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
          (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
            cEvalBody F charonAst_did12 s (makeArgs algTag) =
              Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  exact and_body_lp01_hasnz (CEnv.mk ([] : List (Nat × MVal)) s initUw 1 1) algTag sBitLen ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 rfl hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc2 hsl2 hleO2 hleS2 hws2 hokS2 hsb2 hsepSO2a hsepSO2b hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 j hltj hpre0s hj0s rfl

-- ============================================================
-- inst lp11_all0: callerEnv := CEnv.mk [] s initUw 1 1 (locs = [], nextFrame = 1)
-- ============================================================

theorem and_inst_lp11_all0
    (s : MState)
    (algTag sBitLen : Nat)
    (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 : Nat)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp s.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616)
    (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616)
    (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616)
    (hsl : sLen < 18446744073709551616)
    (hsc2 : sCap2 < 18446744073709551616)
    (hsl2 : sLen2 < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len)
    (hleS : oLen ≤ sLen)
    (hleS2 : oLen ≤ sLen2)
    (hws1 : ∀ i, i < oLen → lookupL s.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i)))
    (hws2 : ∀ i, i < oLen → lookupL s.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i)))
    (hokS : ∀ i, i < oLen → heapAddrOk s.live (sBase + 8 * i) = true)
    (hokS2 : ∀ i, i < oLen → heapAddrOk s.live (sBase2 + 8 * i) = true)
    (hsb : sBase + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsb2 : sBase2 + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepSOa : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ oBase + 8 * j)
    (hsepSOb : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hsepSO2a : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ oBase + 8 * j)
    (hsepSO2b : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp s.nextPtr 8)
    (hptrO : T_OTHER < alignUp s.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp s.nextPtr 8)
    (hmemT : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]))
    (hones : ∀ i, i < oLen → lookupL s.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL s.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk s.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk s.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (hsC0 : sCap ≠ 0)
    (hpilw0 : pairInLive s.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hneSB : alignUp s.nextPtr 8 ≠ sBase)
    (hwzero : ∀ k, k < oLen → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    : ∃ eR : CEnv,
          eR.st = (MState.mk (uninitWordsFrom ((alignUp s.nextPtr 8)) ((oLen) * 8 / 8) ++ ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).mem) ((((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).live).filter (fun q => !(q.1 == ((alignUp s.nextPtr 8))))) ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).nextPtr ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).allocLog (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))))).freeLog ++ [(((alignUp s.nextPtr 8)), (oLen) * 8)])) ∧
          eR.uw = MirAlloc.initUw ∧
          eR.frameId = 1 ∧
          eR.nextFrame = 4 + 3 * oLen + 1 + 2 * oLen ∧
          (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
            (andLP11EnvSeq (andPreAlloc s oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp s.nextPtr 8) oLen sBase sCap sLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).locs (encSlot 1 5) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 5) MVal.undef) (encSlot 1 4) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 10) (MVal.prod [])) (encSlot 1 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot 1 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).st MirAlloc.initUw 1 ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot 1 11) (MVal.u ((specLastMask sBitLen)))) (encSlot 1 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot 1 15) MVal.undef) (encSlot 1 14) (MVal.b (false))) (encSlot 1 13) (MVal.b (false))) (encSlot 1 18) (MVal.b (false))) (encSlot 1 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 21) MVal.undef) (encSlot 1 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 20) MVal.undef) (encSlot 1 19) ((vecValA (alignUp s.nextPtr 8) oLen 0))) (encSlot 1 19) MVal.undef) (encSlot 1 17) (MVal.opt (some ((vecValA (alignUp s.nextPtr 8) oLen 0))))) (encSlot 1 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 25) MVal.undef) (encSlot 1 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 24) MVal.undef) (encSlot 1 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 23) MVal.undef) (encSlot 1 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 22) MVal.undef) (encSlot 1 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
            (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) MVal.undef)
            (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
          (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
            cEvalBody F charonAst_did12 s (makeArgs algTag) =
              Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  exact and_body_lp11_all0 (CEnv.mk ([] : List (Nat × MVal)) s initUw 1 1) algTag sBitLen ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 rfl hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc hsl hsc2 hsl2 hleO2 hleS hleS2 hws1 hws2 hokS hokS2 hsb hsb2 hsepSOa hsepSOb hsepSO2a hsepSO2b hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 hsC0 hpilw0 hr1_disjW hneSB hwzero rfl

-- ============================================================
-- inst lp11_hasnz: callerEnv := CEnv.mk [] s initUw 1 1 (locs = [], nextFrame = 1)
-- ============================================================

theorem and_inst_lp11_hasnz
    (s : MState)
    (algTag sBitLen : Nat)
    (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 : Nat)
    (hrm : sBitLen % 64 ≠ 0)
    (hsz : oLen * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp s.nextPtr 8 + oLen * 8 < 18446744073709551616)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616)
    (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616)
    (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616)
    (hsl : sLen < 18446744073709551616)
    (hsc2 : sCap2 < 18446744073709551616)
    (hsl2 : sLen2 < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len)
    (hleS : oLen ≤ sLen)
    (hleS2 : oLen ≤ sLen2)
    (hws1 : ∀ i, i < oLen → lookupL s.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i)))
    (hws2 : ∀ i, i < oLen → lookupL s.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i)))
    (hokS : ∀ i, i < oLen → heapAddrOk s.live (sBase + 8 * i) = true)
    (hokS2 : ∀ i, i < oLen → heapAddrOk s.live (sBase2 + 8 * i) = true)
    (hsb : sBase + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsb2 : sBase2 + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepSOa : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ oBase + 8 * j)
    (hsepSOb : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hsepSO2a : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ oBase + 8 * j)
    (hsepSO2b : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hptr : T_SELF < alignUp s.nextPtr 8)
    (hptrO : T_OTHER < alignUp s.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp s.nextPtr 8)
    (hmemT : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]))
    (hones : ∀ i, i < oLen → lookupL s.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL s.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk s.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk s.live (o2Base + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp s.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j)
    (huC0 : oLen ≠ 0)
    (hsC0 : sCap ≠ 0)
    (hpilw0 : pairInLive s.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hneSB : alignUp s.nextPtr 8 ≠ sBase)
    (j : Nat)
    (hltj : j < oLen)
    (hpre0s : ∀ k, k < j → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    (hj0s : ((specWordAnd (nthW ones1 j) (nthW ones2 j) (nthW ws1 j) (nthW ws2 j) (specMaskOf j sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat ≠ 0)
    : ∃ eR : CEnv,
          eR.st = (MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk ((alignUp s.nextPtr 8)) [] (false))), (MVal.u ((BitVec.ofNat 64 oLen))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 oLen)))])))])) (((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).nextPtr (((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).allocLog ((((andLP11State oBase (alignUp s.nextPtr 8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 oLen (andPreAlloc s oLen)))).freeLog ++ [((sBase), (sCap) * 8)])) ∧
          eR.uw = MirAlloc.initUw ∧
          eR.frameId = 1 ∧
          eR.nextFrame = 4 + 3 * oLen + 2 * j + 3 ∧
          (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
            (andLP11EnvSeq (andPreAlloc s oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen 4 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp s.nextPtr 8) oLen sBase sCap sLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).locs (encSlot 1 5) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 5) MVal.undef) (encSlot 1 4) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 10) (MVal.prod [])) (encSlot 1 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot 1 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).st MirAlloc.initUw 1 ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot 1 11) (MVal.u ((specLastMask sBitLen)))) (encSlot 1 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot 1 15) MVal.undef) (encSlot 1 14) (MVal.b (false))) (encSlot 1 13) (MVal.b (false))) (encSlot 1 18) (MVal.b (false))) (encSlot 1 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 21) MVal.undef) (encSlot 1 20) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 20) MVal.undef) (encSlot 1 19) ((vecValA (alignUp s.nextPtr 8) oLen 0))) (encSlot 1 19) MVal.undef) (encSlot 1 17) (MVal.opt (some ((vecValA (alignUp s.nextPtr 8) oLen 0))))) (encSlot 1 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 25) MVal.undef) (encSlot 1 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot 1 24) MVal.undef) (encSlot 1 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 23) MVal.undef) (encSlot 1 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot 1 22) MVal.undef) (encSlot 1 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) oLen).locs
            (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) MVal.undef)
            (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA (alignUp s.nextPtr 8) oLen oLen)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
          (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
            cEvalBody F charonAst_did12 s (makeArgs algTag) =
              Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  exact and_body_lp11_hasnz (CEnv.mk ([] : List (Nat × MVal)) s initUw 1 1) algTag sBitLen ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 rfl hrm hsz hbound halg3 hbl hoc hol hoc2 hol2 hsc hsl hsc2 hsl2 hleO2 hleS hleS2 hws1 hws2 hokS hokS2 hsb hsb2 hsepSOa hsepSOb hsepSO2a hsepSO2b hptr hptrO hlo hmemT hmemO hones hother hokOnes hokOther hob hob2 hsepT0 hsepO0 hsepO2a hsepO2b hsepOU huC0 hsC0 hpilw0 hr1_disjW hneSB j hltj hpre0s hj0s rfl

end MirAlloc
