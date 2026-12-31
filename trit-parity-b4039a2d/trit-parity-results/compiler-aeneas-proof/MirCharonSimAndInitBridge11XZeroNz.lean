import MirCharonSimAndInitBridgeP
import MirCharonSimAndPreTotal11XZero
import MirCharonSimAndPreTotal11XZeroNz

set_option maxHeartbeats 100000000
set_option maxRecDepth 2000000
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.deprecated false

namespace MirAlloc

attribute [local instance] Classical.propDecidable

theorem and_init_lp11z_all0_zero_nz
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 ws1 ws2 : List W)
    (hspec : InitStateSpec s bitLen bitLen ones1 (some ws1) ones2 (some ws2))
    (hfit : InitFitOk ones1.length ws1.length ones2.length ws2.length)
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hnu1 : ones1.length ≤ ws1.length)
    (hnu2 : ones1.length ≤ ws2.length)
    (hoLen0 : ones1.length = 0)
    (hsC0 : ws1.length ≠ 0)
    (hrm : bitLen % 64 ≠ 0)
    (hwzero : ∀ k, k < ones1.length → ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k) (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat = 0) :
      ∃ eR : CEnv,
          eR.st = (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (DU_SELF) ((ws1.length) * 8 / 8) ++ (((andLP11State DO_SELF (8) bitLen algTag (specLastMask bitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 bitLen))), ((vecValA DO_SELF 0 0)), MVal.undef])) (((((andLP11State DO_SELF (8) bitLen algTag (specLastMask bitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).live).filter (fun q => !(q.1 == (DU_SELF)))) (((andLP11State DO_SELF (8) bitLen algTag (specLastMask bitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).nextPtr (((andLP11State DO_SELF (8) bitLen algTag (specLastMask bitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).allocLog ((((andLP11State DO_SELF (8) bitLen algTag (specLastMask bitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).freeLog ++ [((DU_SELF), (ws1.length) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 bitLen))), ((vecValA DO_SELF 0 0)), (MVal.opt none)])) (((((andLP11State DO_SELF (8) bitLen algTag (specLastMask bitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).live).filter (fun q => !(q.1 == (DU_SELF)))) (((andLP11State DO_SELF (8) bitLen algTag (specLastMask bitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).nextPtr (((andLP11State DO_SELF (8) bitLen algTag (specLastMask bitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).allocLog ((((andLP11State DO_SELF (8) bitLen algTag (specLastMask bitLen).toNat ones1 ones2 ws1 ws2 0 (s)))).freeLog ++ [((DU_SELF), (ws1.length) * 8)]))))))
      ∧ eR.uw = MirAlloc.initUw ∧
          eR.frameId = 1 ∧
          eR.nextFrame = 4 + 3 * 0 + 1 + 2 * 0 ∧
          (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
            (andLP11EnvSeq s algTag bitLen (specLastMask bitLen).toNat 0 4 ones1 ones2 ws1 ws2 [] DO_SELF 0 0 DO_OTHER ones2.length ones2.length 8 0 DU_SELF ws1.length ws1.length DU_OTHER ws2.length ws2.length (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) bitLen)).locs (encSlot 1 5) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 5) MVal.undef) (encSlot 1 4) (MVal.en 0 [(MVal.prod [])])) (encSlot 1 10) (MVal.prod [])) (encSlot 1 12) (MVal.u ((BitVec.ofNat 64 bitLen)))) (encSlot 1 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) bitLen)).st MirAlloc.initUw 1 ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom 1 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] []) (encSlot 1 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot 1 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot 1 6) MVal.undef) (encSlot 1 7) MVal.undef) s MirAlloc.initUw 1 (1 + 1)) bitLen)).nextFrame) bitLen)).locs (encSlot 1 11) (MVal.u ((specLastMask bitLen)))) (encSlot 1 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot 1 15) MVal.undef) (encSlot 1 14) (MVal.b (false))) (encSlot 1 13) (MVal.b (false))) (encSlot 1 18) (MVal.b (false))) (encSlot 1 21) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 21) MVal.undef) (encSlot 1 20) (MVal.u ((BitVec.ofNat 64 0)))) (encSlot 1 20) MVal.undef) (encSlot 1 19) ((vecValA 8 0 0))) (encSlot 1 19) MVal.undef) (encSlot 1 17) (MVal.opt (some ((vecValA 8 0 0))))) (encSlot 1 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot 1 25) MVal.undef) (encSlot 1 24) (MVal.u ((BitVec.ofNat 64 0)))) (encSlot 1 24) MVal.undef) (encSlot 1 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 0)))])) (encSlot 1 23) MVal.undef) (encSlot 1 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 0)))])) (encSlot 1 22) MVal.undef) (encSlot 1 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 0)))])) 0).locs
            (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
            (encSlot 1 28) MVal.undef)
            (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA 8 0 0)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA 8 0 0)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
          (∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
            cEvalBody F charonAst_did12 s (makeArgs algTag) =
              Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st) := by
  obtain ⟨_, hnext, hmemT0, hmemO0, hmw1, hmw2, hmwU1, hmwU2, _, _, hlivU1, _, _, _, _⟩ := hspec
  have hDS : DO_SELF = 1048576 := rfl
  have hUS : DU_SELF = 4194304 := rfl
  have hDO : DO_OTHER = 7340032 := rfl
  have hUO : DU_OTHER = 10485760 := rfl
  have hHL : HEAP_LO = 4294967296 := rfl
  have hTS : T_SELF = 65536 := rfl
  have hTO : T_OTHER = 131072 := rfl
  have hMX : MAX_LAYOUT_SZ = 9223372036854775800 := rfl
  have hnextv : s.nextPtr = 4294967296 := by rw [hnext]; rfl
  have halign : alignUp s.nextPtr 8 = 4294967296 := by rw [hnextv]; decide
  have hfit1 : DO_SELF + 8 * 0 ≤ DU_SELF := by simpa [hoLen0] using hfit.bO1
  have hfit2 : DO_OTHER + 8 * ones2.length ≤ DU_OTHER := hfit.bO2
  have hfit1b : DU_SELF + 8 * ws1.length ≤ DO_OTHER := hfit.bU1
  have hfit2b : DU_OTHER + 8 * ws2.length ≤ HEAP_LO := hfit.bU2
  have hsz : 0 * 8 ≤ MAX_LAYOUT_SZ := by omega
  have hbound : alignUp s.nextPtr 8 + 0 * 8 < 18446744073709551616 := by rw [halign]; omega
  have hoc : 0 < 18446744073709551616 := by omega
  have hol : 0 < 18446744073709551616 := hoc
  have hoc2 : ones2.length < 18446744073709551616 := by omega
  have hol2 : ones2.length < 18446744073709551616 := hoc2
  have hptr : T_SELF < alignUp s.nextPtr 8 := by rw [halign]; omega
  have hptrO : T_OTHER < alignUp s.nextPtr 8 := by rw [halign]; omega
  have hlo : HEAP_LO ≤ alignUp s.nextPtr 8 := by rw [halign]; omega
  have hones : ∀ i, i < 0 → lookupL s.mem (DO_SELF + 8 * i) = some (MVal.u (nthW ones1 i)) := fun i hi => hmw1 i (by omega)
  have hother : ∀ i, i < 0 → lookupL s.mem (DO_OTHER + 8 * i) = some (MVal.u (nthW ones2 i)) := fun i hi => hmw2 i (by omega)
  have hokOnes : ∀ i, i < 0 → heapAddrOk s.live (DO_SELF + 8 * i) = true := by intro i hi; apply heapAddrOk_of_lt; omega
  have hokOther : ∀ i, i < 0 → heapAddrOk s.live (DO_OTHER + 8 * i) = true := by intro i hi; apply heapAddrOk_of_lt; omega
  have hob : DO_SELF + 8 * 0 ≤ alignUp s.nextPtr 8 := by rw [halign]; omega
  have hob2 : DO_OTHER + 8 * 0 ≤ alignUp s.nextPtr 8 := by rw [halign]; omega
  have hsepT0 : ∀ i, i < 0 → T_SELF ≠ DO_SELF + 8 * i := by intro i hi; omega
  have hsepO0 : ∀ i, i < 0 → T_OTHER ≠ DO_SELF + 8 * i := by intro i hi; omega
  have hsepO2a : ∀ i j, i < 0 → j < 0 → DO_OTHER + 8 * i ≠ DO_SELF + 8 * j := by intro i j hi hj; omega
  have hsepO2b : ∀ i j, i < 0 → j < 0 → DO_OTHER + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j := by intro i j hi hj; rw [halign]; omega
  have hsepOU : ∀ i j, i < 0 → j < 0 → DO_SELF + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j := by intro i j hi hj; rw [halign]; omega
  have hmemT : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA DO_SELF 0 0, MVal.opt (some (vecValA DU_SELF ws1.length ws1.length))]) := by
    simpa [triHdrSpec, uoTriSpec, triValA, hoLen0] using hmemT0
  have hmemO : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA DO_OTHER ones2.length ones2.length, MVal.opt (some (vecValA DU_OTHER ws2.length ws2.length))]) := by
    simpa [triHdrSpec, uoTriSpec, triValA] using hmemO0
  have hsc : ws1.length < 18446744073709551616 := by omega
  have hsl : ws1.length < 18446744073709551616 := hsc
  have hleS : 0 ≤ ws1.length := by omega
  have hws1 : ∀ i, i < 0 → lookupL s.mem (DU_SELF + 8 * i) = some (MVal.u (nthW ws1 i)) := fun i hi => hmwU1 ws1 rfl i (by omega)
  have hokS : ∀ i, i < 0 → heapAddrOk s.live (DU_SELF + 8 * i) = true := by intro i hi; apply heapAddrOk_of_lt; omega
  have hsb : DU_SELF + 8 * 0 ≤ alignUp s.nextPtr 8 := by rw [halign]; omega
  have hsepSOa : ∀ i j, i < 0 → j < 0 → DU_SELF + 8 * i ≠ DO_SELF + 8 * j := by intro i j hi hj; omega
  have hsepSOb : ∀ i j, i < 0 → j < 0 → DU_SELF + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j := by intro i j hi hj; rw [halign]; omega
  have hr1_disjW : T_SELF < DU_SELF ∨ DU_SELF + 8 * ws1.length ≤ T_SELF := Or.inl (by omega)
  have hpilw0 : pairInLive s.live DU_SELF (ws1.length * 8) = true := by
    apply (pairInLive_iff s.live DU_SELF (ws1.length * 8)).mpr
    exact hlivU1 ws1 rfl (by omega)
  have hneSB : alignUp s.nextPtr 8 ≠ DU_SELF := by rw [halign]; omega
  have hsc2 : ws2.length < 18446744073709551616 := by omega
  have hsl2 : ws2.length < 18446744073709551616 := hsc2
  have hleS2 : 0 ≤ ws2.length := by omega
  have hws2 : ∀ i, i < 0 → lookupL s.mem (DU_OTHER + 8 * i) = some (MVal.u (nthW ws2 i)) := fun i hi => hmwU2 ws2 rfl i (by omega)
  have hokS2 : ∀ i, i < 0 → heapAddrOk s.live (DU_OTHER + 8 * i) = true := by intro i hi; apply heapAddrOk_of_lt; omega
  have hsb2 : DU_OTHER + 8 * 0 ≤ alignUp s.nextPtr 8 := by rw [halign]; omega
  have hsepSO2a : ∀ i j, i < 0 → j < 0 → DU_OTHER + 8 * i ≠ DO_SELF + 8 * j := by intro i j hi hj; omega
  have hsepSO2b : ∀ i j, i < 0 → j < 0 → DU_OTHER + 8 * i ≠ alignUp s.nextPtr 8 + 8 * j := by intro i j hi hj; rw [halign]; omega
  exact and_total_lp11z_all0_zero_nz (s := s) (algTag := algTag) (sBitLen := bitLen) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (wsU := []) (oBase := DO_SELF) (oCap := 0) (oLen := 0) (o2Base := DO_OTHER) (o2Cap := ones2.length) (o2Len := ones2.length) (sBase := DU_SELF) (sCap := ws1.length) (sLen := ws1.length) (sBase2 := DU_OTHER) (sCap2 := ws2.length) (sLen2 := ws2.length) (hrm := hrm) (hsz := hsz) (hbound := hbound) (halg3 := halg3) (hbl := hbl) (hoc := hoc) (hol := hol) (hoc2 := hoc2) (hol2 := hol2) (hsc := hsc) (hsl := hsl) (hleO2 := by omega) (hleS := hleS) (hleS2 := hleS2) (hsc2 := hsc2) (hsl2 := hsl2) (hws2 := hws2) (hokS2 := hokS2) (hsb2 := hsb2) (hsepSO2a := hsepSO2a) (hsepSO2b := hsepSO2b) (hws1 := hws1) (hokS := hokS) (hsb := hsb) (hsepSOa := hsepSOa) (hsepSOb := hsepSOb) (hptr := hptr) (hptrO := hptrO) (hlo := hlo) (hmemT := hmemT) (hmemO := hmemO) (hones := hones) (hother := hother) (hokOnes := hokOnes) (hokOther := hokOther) (hob := hob) (hob2 := hob2) (hsepT0 := hsepT0) (hsepO0 := hsepO0) (hsepO2a := hsepO2a) (hsepO2b := hsepO2b) (hsepOU := hsepOU) (hoLen0 := rfl) (hsC0 := hsC0) (hpilw0 := hpilw0) (hr1_disjW := hr1_disjW) (hneSB := hneSB) (hwzero := by intro k hk; omega)
end MirAlloc
