import MirCharonSimOrTailP
import MirCharonSimOrPostPZero

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem orLP11_tail_zero_all0
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP11Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP11Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0)
    (huB_lt : uBase < 18446744073709551616)
    (hsC0 : sCap ≠ 0)
    (hpilw : pairInLive sInit.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hha1 : heapAddrOk (sInit.live.filter (fun q => !(q.1 == sBase))) T_SELF = true)
    (halign : ((BitVec.ofNat 64 ((uBase)))).toNat + 8 * nWords = ((BitVec.ofNat 64 ((uBase) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 nWords)).toNat))).toNat))).toNat)
    (hwords0 : ∀ k : Nat, k < nWords → (∃ ew : W, lookupL ((orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)).mem (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk sInit.live (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * k) = true))
    (hl2C0 : uCap = 0)
  : ∃ eR : CEnv,
      eR.st = (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)])))))) ∧ eR.uw = initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = nf0 + 3 * nWords + 1 + 2 * nWords ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA uBase uCap nWords)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA uBase uCap nWords)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts [CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
          (CEnv.mk locs0 sInit initUw 1 nf0))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame)) := by
  have hinvN := orLP11EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  let locsE := (orLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
  let pTr := MVal.ptr (PRef.mk (encSlot 1 26) [] true)
  let locsX := setLocal (setLocal (setLocal (setLocal locsE (encSlot 1 29) pTr) (encSlot 1 28) pTr) (encSlot 1 28) MVal.undef) (encSlot 1 27) (MVal.opt none)
  let sE := (orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)
  have h1X : lookupL locsX (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false)) := by
    have h := orLP10_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 1)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot1
  have h17X : lookupL locsX (encSlot 1 17) = some (MVal.opt (some (vecValA uBase uCap nWords))) := by
    have h := orLP10_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 17)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot17
  have hmemE : lookupL sE.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]) := by
    show lookupL (orLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit).mem T_SELF = _
    rw [lookupL_orLP11State_of_ne oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit T_SELF
      (fun j hj => (hstat.hsepT j hj).1) (fun j hj => (hstat.hsepT j hj).2)]
    exact hstat.hmemT0
  have hliveE : sE.live = sInit.live := orLP11State_live oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit
  have hokE : heapAddrOk sE.live T_SELF = true := by
    rw [hliveE]
    exact hstat.hokT
  obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, hru⟩ :=
    orL_post_p_zero_all0 locsX sE (nf0 + 3 * nWords)
      (MVal.u (BitVec.ofNat 64 sBitLen)) (vecValA oBase oCap oLen)
      T_SELF uBase uCap nWords sBase sCap sLen
      h1X h17X hmemE hokE (by omega)
      hstat.huc hstat.hnb huB_lt hstat.hsc hstat.hsl hsC0
      (by rw [hliveE]; exact hpilw)
      hr1_disjW
      (by rw [hliveE]; exact hha1)
      halign
      (by intro k hk; obtain ⟨ew, h1, h2, h3⟩ := hwords0 k hk; exact ⟨ew, h1, h2, by rw [hliveE]; exact h3⟩)
      hl2C0
  have hcore := orLP11_tail_core sInit algTag sBitLen nWords nf0 ones1 ones2 ws1 ws2 wsU
    oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 eR hru
  obtain ⟨B, hB⟩ := hcore
  exact ⟨eR, heR_st, heR_uw, heR_fid, by omega, heR_locs, ⟨B, hB⟩⟩


end MirAlloc
