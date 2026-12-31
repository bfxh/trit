import MirCharonSimAndPreTotal
import MirCharonSimAndPreInst11XZero
import MirCharonSimAndPreInst11XZeroNz

set_option maxHeartbeats 100000000
set_option maxRecDepth 2000000
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.deprecated false

namespace MirAlloc

attribute [local instance] Classical.propDecidable

theorem and_total_lp11z_all0_zero_nz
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
    (hoLen0 : oLen = 0)
    (hsC0 : sCap ≠ 0)
    (hpilw0 : pairInLive s.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hneSB : alignUp s.nextPtr 8 ≠ sBase)
    (hwzero : ∀ k, k < oLen → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k sBitLen (BitVec.ofNat 64 (specLastMask sBitLen).toNat)) algTag).2).toNat = 0)
    : ∃ eR : CEnv,
          eR.st = (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap 0)), MVal.undef])) (((((andLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).nextPtr (((andLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).allocLog ((((andLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap 0)), (MVal.opt none)])) (((((andLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).nextPtr (((andLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).allocLog ((((andLP11State oBase (8) sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).freeLog ++ [((sBase), (sCap) * 8)]))))))
          ∧ eR.uw = MirAlloc.initUw ∧
          eR.frameId = 1 ∧
          eR.nextFrame = 4 + 3 * 0 + 1 + 2 * 0 ∧
          (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
            (andLP11EnvSeq s algTag sBitLen (specLastMask sBitLen).toNat 0 4 ones1 ones2 ws1 ws2 wsU oBase oCap 0 o2Base o2Cap o2Len 8 0 sBase sCap sLen sBase2 sCap2 sLen2 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).locs (encSlot 1 5) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 5) MVal.undef) (encSlot 1 4) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 10) (MVal.prod [])) (encSlot 1 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot 1 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).st MirAlloc.initUw 1 ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot 1 11) (MVal.u ((specLastMask sBitLen)))) (encSlot 1 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot 1 15) MVal.undef) (encSlot 1 14) (MVal.b (false))) (encSlot 1 13) (MVal.b (false))) (encSlot 1 18) (MVal.b (false))) (encSlot 1 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 21) MVal.undef) (encSlot 1 20) (MVal.u ((BitVec.ofNat 64 0)))) (encSlot 1 20) MVal.undef) (encSlot 1 19) ((vecValA 8 0 0))) (encSlot 1 19) MVal.undef) (encSlot 1 17) (MVal.opt (some ((vecValA 8 0 0))))) (encSlot 1 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 25) MVal.undef) (encSlot 1 24) (MVal.u ((BitVec.ofNat 64 0)))) (encSlot 1 24) MVal.undef) (encSlot 1 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 0)))])) (encSlot 1 23) MVal.undef) (encSlot 1 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 0)))])) (encSlot 1 22) MVal.undef) (encSlot 1 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 0)))])) 0).locs
            (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) MVal.undef)
            (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA 8 0 0)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA 8 0 0)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
          (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
            cEvalBody F charonAst_did12 s (makeArgs algTag) =
              Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st)
 := by
  subst hoLen0
  exact and_inst_lp11z_all0_zero_nz (s := s) (algTag := algTag) (sBitLen := sBitLen) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (wsU := wsU) (oBase := oBase) (oCap := oCap) (oLen := 0) (o2Base := o2Base) (o2Cap := o2Cap) (o2Len := o2Len) (sBase := sBase) (sCap := sCap) (sLen := sLen) (sBase2 := sBase2) (sCap2 := sCap2) (sLen2 := sLen2) (hrm := hrm) (hsz := hsz) (hbound := hbound) (halg3 := halg3) (hbl := hbl) (hoc := hoc) (hol := hol) (hoc2 := hoc2) (hol2 := hol2) (hsc := hsc) (hsl := hsl) (hsc2 := hsc2) (hsl2 := hsl2) (hleO2 := hleO2) (hleS := hleS) (hleS2 := hleS2) (hws1 := hws1) (hws2 := hws2) (hokS := hokS) (hokS2 := hokS2) (hsb := hsb) (hsb2 := hsb2) (hsepSOa := hsepSOa) (hsepSOb := hsepSOb) (hsepSO2a := hsepSO2a) (hsepSO2b := hsepSO2b) (hptr := hptr) (hptrO := hptrO) (hlo := hlo) (hmemT := hmemT) (hmemO := hmemO) (hones := hones) (hother := hother) (hokOnes := hokOnes) (hokOther := hokOther) (hob := hob) (hob2 := hob2) (hsepT0 := hsepT0) (hsepO0 := hsepO0) (hsepO2a := hsepO2a) (hsepO2b := hsepO2b) (hsepOU := hsepOU) (hoLen0 := rfl) (hsC0 := hsC0) (hpilw0 := hpilw0) (hr1_disjW := hr1_disjW) (hneSB := hneSB) (hwzero := by intro k hk; omega)
end MirAlloc
