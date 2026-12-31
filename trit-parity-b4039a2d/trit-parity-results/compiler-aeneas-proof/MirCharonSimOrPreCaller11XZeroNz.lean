import MirCharonSimOrPreCallerZ
import MirCharonSimOrPrepTail11XZero
import MirCharonSimOrPreStatic01X
import MirCharonSimOrPrepJoin01X
import MirCharonSimOrPrepTail11XZeroNz

set_option maxHeartbeats 100000000
set_option maxRecDepth 2000000
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.deprecated false

namespace MirAlloc

attribute [local instance] Classical.propDecidable

theorem orL_pre_lp11z_all0_of_caller_zero_nz (callerEnv : CEnv) (algTag sBitLen : Nat)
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
    (hoLen0 : oLen = 0)
    (hsC0 : sCap ≠ 0)
    (hpilw0 : pairInLive callerEnv.st.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hneSB : alignUp callerEnv.st.nextPtr 8 ≠ sBase)
    (hwzero : ∀ k, k < oLen → ((specWordOr (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    :
    ∃ eR : CEnv,
      eR.st = (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (callerEnv.st)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap 0)), MVal.undef])) (((((orLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (callerEnv.st)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (callerEnv.st)))).nextPtr (((orLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (callerEnv.st)))).allocLog ((((orLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (callerEnv.st)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap 0)), (MVal.opt none)])) (((((orLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (callerEnv.st)))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (callerEnv.st)))).nextPtr (((orLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (callerEnv.st)))).allocLog ((((orLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (callerEnv.st)))).freeLog ++ [((sBase), (sCap) * 8)]))))))
      ∧ eR.uw = MirAlloc.initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = 4 + 3 * 0 + 1 + 2 * 0 ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (orLP11EnvSeq callerEnv.st algTag sBitLen (specLastMask sBitLen).toNat 0 4 ones1 ones2 ws1 ws2 wsU oBase oCap 0 o2Base o2Cap o2Len 8 0 sBase sCap sLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st MirAlloc.initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (false))) (encSlot callerEnv.nextFrame 13) (MVal.b (false))) (encSlot callerEnv.nextFrame 18) (MVal.b (false))) (encSlot callerEnv.nextFrame 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 21) MVal.undef) (encSlot callerEnv.nextFrame 20) (MVal.u ((BitVec.ofNat 64 0)))) (encSlot callerEnv.nextFrame 20) MVal.undef) (encSlot callerEnv.nextFrame 19) ((vecValA 8 0 0))) (encSlot callerEnv.nextFrame 19) MVal.undef) (encSlot callerEnv.nextFrame 17) (MVal.opt (some ((vecValA 8 0 0))))) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 0)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 0)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 0)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 0)))])) 0).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA 8 0 0)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA 8 0 0)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts ([CAS_892, CAS_900, CAS_901, CAS_902, CAS_903, CAS_904, CAS_905, CAS_916, CAS_917, CAS_918, CAS_929, CAS_930, CAS_962, CAS_963, CAS_964, CAS_966, CAS_967, CAS_969, CAS_970, CAS_971, CAS_982, CAS_983, CAS_984, CAS_985, CAS_986, CAS_987, CAS_988, CAS_999, CAS_1019, CAS_1020, CAS_1021, CAS_1022, CAS_1023, CAS_1024, CAS_1069, CAS_1070, CAS_1071, CAS_1073, CAS_1074, CAS_1075, CAS_1076, CAS_1077, CAS_1099, CAS_1100, CAS_1101, CAS_1102, CAS_1124, CAS_1125, CAS_1126, CAS_1127] ++ [CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]) (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st MirAlloc.initUw 1 eR.nextFrame)) := by
  subst hoLen0
  have hstat := orL_pre_lp11_static_zero callerEnv algTag sBitLen ones1 ones2 ws1 ws2 wsU oBase oCap 0 o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 halg3 hbl hoc rfl hoc2 hol2 hsc hsl hsc2 hsl2 hmemT hmemO
  have huB_lt : alignUp callerEnv.st.nextPtr 8 < 18446744073709551616 := by omega
  have hpilw : pairInLive callerEnv.st.live sBase (sCap * 8) = true := hpilw0
  have hha1 : heapAddrOk (callerEnv.st.live.filter (fun q => !(q.1 == sBase))) T_SELF = true := by
    simp [heapAddrOk, T_SELF_lt_HEAP_LO]
  have halign : ((BitVec.ofNat 64 ((8)))).toNat + 8 * 0 = ((BitVec.ofNat 64 ((8) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 0)).toNat))).toNat))).toNat := by
    simp [BitVec.toNat_ofNat]
  have hwords0 : ∀ k : Nat, k < 0 → (∃ ew : W, lookupL ((orLP11State oBase 8 sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (callerEnv.st))).mem (((BitVec.ofNat 64 ((8)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk callerEnv.st.live (((BitVec.ofNat 64 ((8)))).toNat + 8 * k) = true) := by
    intro k hk; omega
  exact orL_pre_lp11z_tail_zero_all0_nz (oLen := 0)
    (hstat := hstat) (huB_lt := huB_lt) (hsC0 := hsC0) (hpilw := hpilw) (hr1_disjW := hr1_disjW)
    (hha1 := hha1) (halign := halign) (hwords0 := hwords0)
    (sBase2 := sBase2) (sCap2 := sCap2) (sLen2 := sLen2) (hnf := hnf) (hbl := hbl) (hrm := hrm)
    (hoc := hoc) (hol := by decide) (hoc2 := hoc2) (hol2 := hol2) (hptr := hptr) (hsz := hsz)
    (hbound := hbound) (hmemT := hmemT) (hmemO := hmemO)
end MirAlloc
