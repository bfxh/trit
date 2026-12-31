import MirCharonSimOrUnrollP
import MirCharonSimOrUnroll
import MirCharonSimOrPreLiftPBase

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option linter.deprecated false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000
namespace MirAlloc

attribute [local instance] Classical.propDecidable

-- ============================================================
-- did12 pre-loop static layer.
--
-- Caller-level facts (memory shape at T_SELF/T_OTHER, word contents,
-- liveness, separation, bounds) => AndL{Bb,P10,P01,P11}Static at the
-- state produced by the pre-loop allocation `andPreAlloc`.
-- ============================================================

-- ---------- liveness helpers ----------

theorem or_heapWordInLive_cons (b sz : Nat) (live : List (Nat × Nat)) (addr : Nat)
    (h : heapWordInLive live addr = true) : heapWordInLive ((b, sz) :: live) addr = true := by
  simp only [heapWordInLive]
  split
  · rfl
  · exact h

theorem or_heapAddrOk_cons (b sz : Nat) (live : List (Nat × Nat)) (addr : Nat)
    (h : heapAddrOk live addr = true) : heapAddrOk ((b, sz) :: live) addr = true := by
  unfold heapAddrOk at h ⊢
  by_cases ha : addr < HEAP_LO
  · simp [ha]
  · simp only [ha, if_false] at h ⊢
    exact or_heapWordInLive_cons b sz live addr h

theorem or_pairInLive_cons (b sz : Nat) (live : List (Nat × Nat)) (base byteSize : Nat)
    (h : pairInLive live base byteSize = true) : pairInLive ((b, sz) :: live) base byteSize = true := by
  simp only [pairInLive]
  split
  · rfl
  · exact h

theorem or_pairInLive_andPreAlloc_of (s : MState) (cap base byteSize : Nat)
    (h : pairInLive s.live base byteSize = true) :
    pairInLive (andPreAlloc s cap).live base byteSize = true := by
  rw [andPreAlloc_live]
  exact or_pairInLive_cons _ _ _ _ _ h

theorem or_pairInLive_filter_new (s : MState) (cap sBase : Nat)
    (hne : alignUp s.nextPtr 8 ≠ sBase) :
    pairInLive ((andPreAlloc s cap).live.filter (fun q => !(q.1 == sBase)))
      (alignUp s.nextPtr 8) (cap * 8) = true := by
  rw [andPreAlloc_live]
  have hbeq : (alignUp s.nextPtr 8 == sBase) = false := by
    simp [hne]
  simp [List.filter, hbeq, pairInLive]

-- ---------- alignment / address helpers ----------

theorem or_andPreAlloc_halign (s : MState) (n : Nat)
    (hn : n < 18446744073709551616)
    (hbound : alignUp s.nextPtr 8 + n * 8 < 18446744073709551616) :
    ((BitVec.ofNat 64 (alignUp s.nextPtr 8))).toNat + 8 * n =
      ((BitVec.ofNat 64 (alignUp s.nextPtr 8 + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 n)).toNat))).toNat))).toNat := by
  have h1 : (BitVec.ofNat 64 (alignUp s.nextPtr 8)).toNat = alignUp s.nextPtr 8 := by
    rw [BitVec.toNat_ofNat]
    exact Nat.mod_eq_of_lt (by omega)
  have h2 : ((BitVec.ofNat 64 (((BitVec.ofNat 64 n)).toNat))).toNat = n := by
    simp [BitVec.toNat_ofNat, Nat.mod_eq_of_lt hn]
  rw [h1, h2, BitVec.toNat_ofNat]
  exact (Nat.mod_eq_of_lt (by omega)).symm

-- ============================================================
-- BB arm (self = none, other = none).
-- ============================================================

theorem orL_pre_bb_static (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j) :
    OrLBbStatic callerEnv.st algTag sBitLen (specLastMask sBitLen).toNat oLen
      ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len := by
  refine ⟨⟨halg3, hbl, hol, hoc, hol, hoc2, hol2, le_rfl, hleO2, hmemT, hmemO, ?_, ?_, hones, hother,
    hokOnes⟩, hokOther, hsepT0, hsepO0, hsepO2a⟩
  · exact heapAddrOk_of_lt T_SELF_lt_HEAP_LO
  · exact heapAddrOk_of_lt T_OTHER_lt_HEAP_LO

-- ============================================================
-- P-10 arm (self = some, other = none).
-- ============================================================

theorem orL_pre_lp10_static (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen : Nat)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616) (hsl : sLen < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len) (hleS : oLen ≤ sLen)
    (hptr : T_SELF < alignUp callerEnv.st.nextPtr 8)
    (hptrO : T_OTHER < alignUp callerEnv.st.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp callerEnv.st.nextPtr 8)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hws1 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hokS : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsb : sBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepSOa : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ oBase + 8 * j)
    (hsepSOb : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j) :
    OrLP10Static (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen
      ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase sCap sLen := by
  refine ⟨⟨halg3, hbl, hol, hoc, hol, hoc2, hol2, hol, le_rfl, hleO2, le_rfl, hsc, hsl, hleS, ?_, ?_⟩,
    ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [andPreAlloc_mem_T_SELF callerEnv.st oLen hptr]
    exact hmemT
  · rw [andPreAlloc_mem_T_OTHER callerEnv.st oLen hptrO]
    exact hmemO
  · exact heapAddrOk_of_lt T_SELF_lt_HEAP_LO
  · exact heapAddrOk_of_lt T_OTHER_lt_HEAP_LO
  · intro i hi
    rw [andPreAlloc_mem_lt callerEnv.st oLen (oBase + 8 * i) (by omega)]
    exact hones i hi
  · intro i hi
    rw [andPreAlloc_mem_lt callerEnv.st oLen (o2Base + 8 * i) (by omega)]
    exact hother i hi
  · intro i hi
    exact andPreAlloc_word callerEnv.st oLen i hi
  · intro i hi
    rw [andPreAlloc_mem_lt callerEnv.st oLen (sBase + 8 * i) (by omega)]
    exact hws1 i hi
  · intro i hi
    exact or_heapAddrOk_cons _ _ _ _ (hokOnes i hi)
  · intro i hi
    exact or_heapAddrOk_cons _ _ _ _ (hokOther i hi)
  · intro i hi
    exact heapAddrOk_andPreAlloc_word callerEnv.st oLen i hi hlo
  · intro i hi
    exact or_heapAddrOk_cons _ _ _ _ (hokS i hi)
  · intro i hi
    exact ⟨hsepT0 i hi, by omega⟩
  · intro i hi
    exact ⟨hsepO0 i hi, by omega⟩
  · intro i j hi hj
    exact ⟨hsepO2a i j hi hj, hsepO2b i j hi hj⟩
  · intro i j hi hj
    exact hsepOU i j hi hj
  · intro i j hi hj
    exact ⟨hsepSOa i j hi hj, hsepSOb i j hi hj⟩

-- ============================================================
-- P-01 arm (self = none, other = some).
-- ============================================================

theorem orL_pre_lp01_static (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase2 sCap2 sLen2 : Nat)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hsc2 : sCap2 < 18446744073709551616) (hsl2 : sLen2 < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len) (hleS2 : oLen ≤ sLen2)
    (hptr : T_SELF < alignUp callerEnv.st.nextPtr 8)
    (hptrO : T_OTHER < alignUp callerEnv.st.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp callerEnv.st.nextPtr 8)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hws2 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hokS2 : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase2 + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsb2 : sBase2 + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepSO2a : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ oBase + 8 * j)
    (hsepSO2b : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j) :
    OrLP01Static (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen
      ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen sBase2 sCap2 sLen2 := by
  refine ⟨⟨halg3, hbl, hol, hoc, hol, hoc2, hol2, hol, le_rfl, hleO2, le_rfl, hsc2, hsl2, hleS2, ?_, ?_⟩,
    ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [andPreAlloc_mem_T_SELF callerEnv.st oLen hptr]
    exact hmemT
  · rw [andPreAlloc_mem_T_OTHER callerEnv.st oLen hptrO]
    exact hmemO
  · exact heapAddrOk_of_lt T_SELF_lt_HEAP_LO
  · exact heapAddrOk_of_lt T_OTHER_lt_HEAP_LO
  · intro i hi
    rw [andPreAlloc_mem_lt callerEnv.st oLen (oBase + 8 * i) (by omega)]
    exact hones i hi
  · intro i hi
    rw [andPreAlloc_mem_lt callerEnv.st oLen (o2Base + 8 * i) (by omega)]
    exact hother i hi
  · intro i hi
    exact andPreAlloc_word callerEnv.st oLen i hi
  · intro i hi
    rw [andPreAlloc_mem_lt callerEnv.st oLen (sBase2 + 8 * i) (by omega)]
    exact hws2 i hi
  · intro i hi
    exact or_heapAddrOk_cons _ _ _ _ (hokOnes i hi)
  · intro i hi
    exact or_heapAddrOk_cons _ _ _ _ (hokOther i hi)
  · intro i hi
    exact heapAddrOk_andPreAlloc_word callerEnv.st oLen i hi hlo
  · intro i hi
    exact or_heapAddrOk_cons _ _ _ _ (hokS2 i hi)
  · intro i hi
    exact ⟨hsepT0 i hi, by omega⟩
  · intro i hi
    exact ⟨hsepO0 i hi, by omega⟩
  · intro i j hi hj
    exact ⟨hsepO2a i j hi hj, hsepO2b i j hi hj⟩
  · intro i j hi hj
    exact hsepOU i j hi hj
  · intro i j hi hj
    exact ⟨hsepSO2a i j hi hj, hsepSO2b i j hi hj⟩

-- ============================================================
-- P-11 arm (self = some, other = some).
-- ============================================================

theorem orL_pre_lp11_static (callerEnv : CEnv) (algTag sBitLen : Nat)
    (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len sBase sCap sLen sBase2 sCap2 sLen2 : Nat)
    (halg3 : algTag < 3)
    (hbl : sBitLen < 18446744073709551616)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (hsc : sCap < 18446744073709551616) (hsl : sLen < 18446744073709551616)
    (hsc2 : sCap2 < 18446744073709551616) (hsl2 : sLen2 < 18446744073709551616)
    (hleO2 : oLen ≤ o2Len) (hleS : oLen ≤ sLen) (hleS2 : oLen ≤ sLen2)
    (hptr : T_SELF < alignUp callerEnv.st.nextPtr 8)
    (hptrO : T_OTHER < alignUp callerEnv.st.nextPtr 8)
    (hlo : HEAP_LO ≤ alignUp callerEnv.st.nextPtr 8)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hws1 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i)))
    (hws2 : ∀ i, i < oLen → lookupL callerEnv.st.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (oBase + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hokS : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase + 8 * i) = true)
    (hokS2 : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (sBase2 + 8 * i) = true)
    (hob : oBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hob2 : o2Base + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsb : sBase + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsb2 : sBase2 + 8 * oLen ≤ alignUp callerEnv.st.nextPtr 8)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ oBase + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ oBase + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ oBase + 8 * j)
    (hsepO2b : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepOU : ∀ i j, i < oLen → j < oLen → oBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepSOa : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ oBase + 8 * j)
    (hsepSOb : ∀ i j, i < oLen → j < oLen → sBase + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j)
    (hsepSO2a : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ oBase + 8 * j)
    (hsepSO2b : ∀ i j, i < oLen → j < oLen → sBase2 + 8 * i ≠ alignUp callerEnv.st.nextPtr 8 + 8 * j) :
    OrLP11Static (andPreAlloc callerEnv.st oLen) algTag sBitLen (specLastMask sBitLen).toNat oLen
      ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len (alignUp callerEnv.st.nextPtr 8) oLen
      sBase sCap sLen sBase2 sCap2 sLen2 := by
  refine ⟨⟨halg3, hbl, hol, hoc, hol, hoc2, hol2, hol, le_rfl, hleO2, le_rfl, hsc, hsl, hleS, hsc2, hsl2⟩,
    ⟨hleS2, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩,
    ?_, ?_, ?_, ?_, ?_⟩
  · rw [andPreAlloc_mem_T_SELF callerEnv.st oLen hptr]
    exact hmemT
  · rw [andPreAlloc_mem_T_OTHER callerEnv.st oLen hptrO]
    exact hmemO
  · exact heapAddrOk_of_lt T_SELF_lt_HEAP_LO
  · exact heapAddrOk_of_lt T_OTHER_lt_HEAP_LO
  · intro i hi
    rw [andPreAlloc_mem_lt callerEnv.st oLen (oBase + 8 * i) (by omega)]
    exact hones i hi
  · intro i hi
    rw [andPreAlloc_mem_lt callerEnv.st oLen (o2Base + 8 * i) (by omega)]
    exact hother i hi
  · intro i hi
    exact andPreAlloc_word callerEnv.st oLen i hi
  · intro i hi
    rw [andPreAlloc_mem_lt callerEnv.st oLen (sBase + 8 * i) (by omega)]
    exact hws1 i hi
  · intro i hi
    rw [andPreAlloc_mem_lt callerEnv.st oLen (sBase2 + 8 * i) (by omega)]
    exact hws2 i hi
  · intro i hi
    exact or_heapAddrOk_cons _ _ _ _ (hokOnes i hi)
  · intro i hi
    exact or_heapAddrOk_cons _ _ _ _ (hokOther i hi)
  · intro i hi
    exact heapAddrOk_andPreAlloc_word callerEnv.st oLen i hi hlo
  · intro i hi
    exact or_heapAddrOk_cons _ _ _ _ (hokS i hi)
  · intro i hi
    exact or_heapAddrOk_cons _ _ _ _ (hokS2 i hi)
  · intro i hi
    exact ⟨hsepT0 i hi, by omega⟩
  · intro i hi
    exact ⟨hsepO0 i hi, by omega⟩
  · intro i j hi hj
    exact ⟨hsepO2a i j hi hj, hsepO2b i j hi hj⟩
  · intro i j hi hj
    exact hsepOU i j hi hj
  · intro i j hi hj
    exact ⟨hsepSOa i j hi hj, hsepSOb i j hi hj⟩
  · intro i j hi hj
    exact ⟨hsepSO2a i j hi hj, hsepSO2b i j hi hj⟩

end MirAlloc
