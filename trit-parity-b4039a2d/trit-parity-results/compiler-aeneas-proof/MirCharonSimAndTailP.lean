import MirCharonSimAndPostP
import MirCharonSimAndLoopExitP

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem andLP10_cEvalF_inStmts_cons (n : Nat) (st : CStmt) (rest : List CStmt) (e : CEnv) :
    cEvalF (n + 1) (.inStmts (st :: rest) e) =
      match cEvalF n (.inOne st e) with
      | .cNext e1 => cEvalF n (.inStmts rest e1)
      | other => other := by
  rw [cEvalF_succ_eq]
  rfl

theorem andLP10_cEvalF_inOne_loop_714 (m : Nat) (e : CEnv) :
    cEvalF (m + 1) (.inOne CAS_714 e) = cEvalF m (.inLoop CAB_20 e) := by
  rw [cEvalF_succ_eq]
  rfl

theorem andLP10_lookupL_set4_ne (l : List (Nat × MVal)) (k1 k2 k3 k4 j : Nat) (v1 v2 v3 v4 : MVal)
    (h4 : k4 ≠ j) (h3 : k3 ≠ j) (h2 : k2 ≠ j) (h1 : k1 ≠ j) :
    lookupL (setLocal (setLocal (setLocal (setLocal l k1 v1) k2 v2) k3 v3) k4 v4) j = lookupL l j := by
  rw [lookupL_set_ne _ k4 j v4 h4, lookupL_set_ne _ k3 j v3 h3,
    lookupL_set_ne _ k2 j v2 h2, lookupL_set_ne _ k1 j v1 h1]

theorem andLP10_tail_core
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 wsU)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLP10Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLP10Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0)
    (eR : CEnv)
    (hpost : EvalSpec
      (.inStmts [CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]
        (CEnv.mk (setLocal (setLocal (setLocal (setLocal
        (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit) initUw 1 (nf0 + 2 * nWords)))
      (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame))) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inStmts [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]
        (CEnv.mk locs0 sInit initUw 1 nf0))
      = CRes.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame) := by
  obtain ⟨B0, hB0⟩ := andLP10_loop_exit sInit algTag sBitLen nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0
  obtain ⟨fb, hfb⟩ := hpost
  refine ⟨max (B0 + 1) fb + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  rw [andLP10_cEvalF_inStmts_cons n CAS_714 [CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]
    (CEnv.mk locs0 sInit initUw 1 nf0)]
  obtain ⟨m, rfl⟩ : ∃ m, n = m + 1 := ⟨n - 1, by omega⟩
  have hstep : cEvalF (m + 1) (.inOne CAS_714 (CEnv.mk locs0 sInit initUw 1 nf0)) =
      CRes.cNext (CEnv.mk (setLocal (setLocal (setLocal (setLocal
        (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit) initUw 1 (nf0 + 2 * nWords)) := by
    rw [andLP10_cEvalF_inOne_loop_714]
    exact hB0 m (by omega)
  rw [hstep]
  exact hfb (m + 1) (by omega)

theorem andLP10_tail_all0
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 wsU)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLP10Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLP10Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0)
    (huB_lt : uBase < 18446744073709551616)
    (hsC0 : sCap ≠ 0)
    (hpilw : pairInLive sInit.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hha1 : heapAddrOk (sInit.live.filter (fun q => !(q.1 == sBase))) T_SELF = true)
    (huC0 : uCap ≠ 0)
    (hpil2w : pairInLive (sInit.live.filter (fun q => !(q.1 == sBase))) uBase (uCap * 8) = true)
    (halign : ((BitVec.ofNat 64 ((uBase)))).toNat + 8 * nWords = ((BitVec.ofNat 64 ((uBase) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 nWords)).toNat))).toNat))).toNat)
    (hwords0 : ∀ k : Nat, k < nWords → (∃ ew : W, lookupL ((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)).mem (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk sInit.live (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * k) = true))
    (hl2C0 : uCap ≠ 0)
  : ∃ eR : CEnv,
      eR.st = (MState.mk (uninitWordsFrom (uBase) ((uCap) * 8 / 8) ++ ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))))).mem) ((((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))))).live).filter (fun q => !(q.1 == (uBase)))) ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))))).nextPtr ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))))).allocLog (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))))).freeLog ++ [((uBase), (uCap) * 8)])) ∧ eR.uw = initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = nf0 + 2 * nWords + 1 + 2 * nWords ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA uBase uCap nWords)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA uBase uCap nWords)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]
          (CEnv.mk locs0 sInit initUw 1 nf0))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame)) := by
  have hinvN := andLP10EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  let locsE := (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs
  let pTr := MVal.ptr (PRef.mk (encSlot 1 26) [] true)
  let locsX := setLocal (setLocal (setLocal (setLocal locsE (encSlot 1 29) pTr) (encSlot 1 28) pTr) (encSlot 1 28) MVal.undef) (encSlot 1 27) (MVal.opt none)
  let sE := (andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)
  have h1X : lookupL locsX (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false)) := by
    have h := andLP10_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 1)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot1
  have h17X : lookupL locsX (encSlot 1 17) = some (MVal.opt (some (vecValA uBase uCap nWords))) := by
    have h := andLP10_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 17)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot17
  have hmemE : lookupL sE.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]) := by
    show lookupL (andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit).mem T_SELF = _
    rw [lookupL_andLP10State_of_ne oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit T_SELF
      (fun j hj => (hstat.hsepT j hj).1) (fun j hj => (hstat.hsepT j hj).2)]
    exact hstat.hmemT0
  have hliveE : sE.live = sInit.live := andLP10State_live oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit
  have hokE : heapAddrOk sE.live T_SELF = true := by
    rw [hliveE]
    exact hstat.hokT
  obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, hru⟩ :=
    andL_post_p_all0 locsX sE (nf0 + 2 * nWords)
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
      (by rw [hliveE]; exact hpil2w)
  have hcore := andLP10_tail_core sInit algTag sBitLen nWords nf0 ones1 ones2 ws1 wsU
    oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0 eR hru
  obtain ⟨B, hB⟩ := hcore
  exact ⟨eR, heR_st, heR_uw, heR_fid, by omega, heR_locs, ⟨B, hB⟩⟩

theorem andLP10_tail_hasnz
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 wsU)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLP10Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLP10Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0)
    (huB_lt : uBase < 18446744073709551616)
    (hsC0 : sCap ≠ 0)
    (hpilw : pairInLive sInit.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hha1 : heapAddrOk (sInit.live.filter (fun q => !(q.1 == sBase))) T_SELF = true)
    (huC0 : uCap ≠ 0)
    (hpil2w : pairInLive (sInit.live.filter (fun q => !(q.1 == sBase))) uBase (uCap * 8) = true)
    (j : Nat)
    (hltj : ((BitVec.ofNat 64 ((uBase)))).toNat + 8 * j < ((BitVec.ofNat 64 ((uBase) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 nWords)).toNat))).toNat))).toNat)
    (hpre0 : ∀ k : Nat, k < j → (∃ ew : W, lookupL ((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)).mem (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk sInit.live (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * k) = true))
    (hj0 : ∃ ew : W, lookupL ((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)).mem (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * j) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk sInit.live (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * j) = true)
  : ∃ eR : CEnv,
      eR.st = (MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] (false))), (MVal.u ((BitVec.ofNat 64 uCap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 nWords)))])))])) (((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).nextPtr (((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).allocLog ((((andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)])) ∧ eR.uw = initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = nf0 + 2 * nWords + 2 * j + 3 ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA uBase uCap nWords)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA uBase uCap nWords)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]
          (CEnv.mk locs0 sInit initUw 1 nf0))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame)) := by
  have hinvN := andLP10EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  let locsE := (andLP10EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 nWords).locs
  let pTr := MVal.ptr (PRef.mk (encSlot 1 26) [] true)
  let locsX := setLocal (setLocal (setLocal (setLocal locsE (encSlot 1 29) pTr) (encSlot 1 28) pTr) (encSlot 1 28) MVal.undef) (encSlot 1 27) (MVal.opt none)
  let sE := (andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit)
  have h1X : lookupL locsX (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false)) := by
    have h := andLP10_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 1)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot1
  have h17X : lookupL locsX (encSlot 1 17) = some (MVal.opt (some (vecValA uBase uCap nWords))) := by
    have h := andLP10_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 17)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot17
  have hmemE : lookupL sE.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]) := by
    show lookupL (andLP10State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit).mem T_SELF = _
    rw [lookupL_andLP10State_of_ne oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit T_SELF
      (fun j hj => (hstat.hsepT j hj).1) (fun j hj => (hstat.hsepT j hj).2)]
    exact hstat.hmemT0
  have hliveE : sE.live = sInit.live := andLP10State_live oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 nWords sInit
  have hokE : heapAddrOk sE.live T_SELF = true := by
    rw [hliveE]
    exact hstat.hokT
  obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, hru⟩ :=
    andL_post_p_hasnz locsX sE (nf0 + 2 * nWords)
      (MVal.u (BitVec.ofNat 64 sBitLen)) (vecValA oBase oCap oLen)
      T_SELF uBase uCap nWords sBase sCap sLen
      h1X h17X hmemE hokE (by omega)
      hstat.huc hstat.hnb huB_lt hstat.hsc hstat.hsl hsC0
      (by rw [hliveE]; exact hpilw)
      hr1_disjW
      (by rw [hliveE]; exact hha1)
      j hltj
      (by intro k hk; obtain ⟨ew, h1, h2, h3⟩ := hpre0 k hk; exact ⟨ew, h1, h2, by rw [hliveE]; exact h3⟩)
      (by obtain ⟨ew, h1, h2, h3⟩ := hj0; exact ⟨ew, h1, h2, by rw [hliveE]; exact h3⟩)
  have hcore := andLP10_tail_core sInit algTag sBitLen nWords nf0 ones1 ones2 ws1 wsU
    oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0 eR hru
  obtain ⟨B, hB⟩ := hcore
  exact ⟨eR, heR_st, heR_uw, heR_fid, by omega, heR_locs, ⟨B, hB⟩⟩

theorem andLP11_tail_core
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLP11Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLP11Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0)
    (eR : CEnv)
    (hpost : EvalSpec
      (.inStmts [CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]
        (CEnv.mk (setLocal (setLocal (setLocal (setLocal
        (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit) initUw 1 (nf0 + 3 * nWords)))
      (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame))) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inStmts [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]
        (CEnv.mk locs0 sInit initUw 1 nf0))
      = CRes.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame) := by
  obtain ⟨B0, hB0⟩ := andLP11_loop_exit sInit algTag sBitLen nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0
  obtain ⟨fb, hfb⟩ := hpost
  refine ⟨max (B0 + 1) fb + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  rw [andLP10_cEvalF_inStmts_cons n CAS_714 [CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]
    (CEnv.mk locs0 sInit initUw 1 nf0)]
  obtain ⟨m, rfl⟩ : ∃ m, n = m + 1 := ⟨n - 1, by omega⟩
  have hstep : cEvalF (m + 1) (.inOne CAS_714 (CEnv.mk locs0 sInit initUw 1 nf0)) =
      CRes.cNext (CEnv.mk (setLocal (setLocal (setLocal (setLocal
        (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit) initUw 1 (nf0 + 3 * nWords)) := by
    rw [andLP10_cEvalF_inOne_loop_714]
    exact hB0 m (by omega)
  rw [hstep]
  exact hfb (m + 1) (by omega)

theorem andLP11_tail_all0
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLP11Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLP11Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0)
    (huB_lt : uBase < 18446744073709551616)
    (hsC0 : sCap ≠ 0)
    (hpilw : pairInLive sInit.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hha1 : heapAddrOk (sInit.live.filter (fun q => !(q.1 == sBase))) T_SELF = true)
    (huC0 : uCap ≠ 0)
    (hpil2w : pairInLive (sInit.live.filter (fun q => !(q.1 == sBase))) uBase (uCap * 8) = true)
    (halign : ((BitVec.ofNat 64 ((uBase)))).toNat + 8 * nWords = ((BitVec.ofNat 64 ((uBase) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 nWords)).toNat))).toNat))).toNat)
    (hwords0 : ∀ k : Nat, k < nWords → (∃ ew : W, lookupL ((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)).mem (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk sInit.live (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * k) = true))
    (hl2C0 : uCap ≠ 0)
  : ∃ eR : CEnv,
      eR.st = (MState.mk (uninitWordsFrom (uBase) ((uCap) * 8 / 8) ++ ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))))).mem) ((((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))))).live).filter (fun q => !(q.1 == (uBase)))) ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))))).nextPtr ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))))).allocLog (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt none)])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))))).freeLog ++ [((uBase), (uCap) * 8)])) ∧ eR.uw = initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = nf0 + 3 * nWords + 1 + 2 * nWords ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA uBase uCap nWords)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA uBase uCap nWords)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]
          (CEnv.mk locs0 sInit initUw 1 nf0))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame)) := by
  have hinvN := andLP11EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  let locsE := (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
  let pTr := MVal.ptr (PRef.mk (encSlot 1 26) [] true)
  let locsX := setLocal (setLocal (setLocal (setLocal locsE (encSlot 1 29) pTr) (encSlot 1 28) pTr) (encSlot 1 28) MVal.undef) (encSlot 1 27) (MVal.opt none)
  let sE := (andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)
  have h1X : lookupL locsX (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false)) := by
    have h := andLP10_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 1)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot1
  have h17X : lookupL locsX (encSlot 1 17) = some (MVal.opt (some (vecValA uBase uCap nWords))) := by
    have h := andLP10_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 17)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot17
  have hmemE : lookupL sE.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]) := by
    show lookupL (andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit).mem T_SELF = _
    rw [lookupL_andLP11State_of_ne oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit T_SELF
      (fun j hj => (hstat.hsepT j hj).1) (fun j hj => (hstat.hsepT j hj).2)]
    exact hstat.hmemT0
  have hliveE : sE.live = sInit.live := andLP11State_live oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit
  have hokE : heapAddrOk sE.live T_SELF = true := by
    rw [hliveE]
    exact hstat.hokT
  obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, hru⟩ :=
    andL_post_p_all0 locsX sE (nf0 + 3 * nWords)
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
      (by rw [hliveE]; exact hpil2w)
  have hcore := andLP11_tail_core sInit algTag sBitLen nWords nf0 ones1 ones2 ws1 ws2 wsU
    oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 eR hru
  obtain ⟨B, hB⟩ := hcore
  exact ⟨eR, heR_st, heR_uw, heR_fid, by omega, heR_locs, ⟨B, hB⟩⟩

theorem andLP11_tail_hasnz
    (sInit : MState) (algTag sBitLen nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLP11Static sInit algTag sBitLen (specLastMask sBitLen).toNat nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLP11Inv algTag sBitLen (specLastMask sBitLen).toNat nWords uBase uCap 0 locs0)
    (huB_lt : uBase < 18446744073709551616)
    (hsC0 : sCap ≠ 0)
    (hpilw : pairInLive sInit.live sBase (sCap * 8) = true)
    (hr1_disjW : T_SELF < sBase ∨ sBase + 8 * sCap ≤ T_SELF)
    (hha1 : heapAddrOk (sInit.live.filter (fun q => !(q.1 == sBase))) T_SELF = true)
    (huC0 : uCap ≠ 0)
    (hpil2w : pairInLive (sInit.live.filter (fun q => !(q.1 == sBase))) uBase (uCap * 8) = true)
    (j : Nat)
    (hltj : ((BitVec.ofNat 64 ((uBase)))).toNat + 8 * j < ((BitVec.ofNat 64 ((uBase) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 nWords)).toNat))).toNat))).toNat)
    (hpre0 : ∀ k : Nat, k < j → (∃ ew : W, lookupL ((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)).mem (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk sInit.live (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * k) = true))
    (hj0 : ∃ ew : W, lookupL ((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)).mem (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * j) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk sInit.live (((BitVec.ofNat 64 ((uBase)))).toNat + 8 * j) = true)
  : ∃ eR : CEnv,
      eR.st = (MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (sBase) ((sCap) * 8 / 8) ++ (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).mem) (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), MVal.undef])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)]))).mem (T_SELF) (MVal.prod [((MVal.u (BitVec.ofNat 64 sBitLen))), ((vecValA oBase oCap oLen)), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] (false))), (MVal.u ((BitVec.ofNat 64 uCap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 nWords)))])))])) (((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).live).filter (fun q => !(q.1 == (sBase)))) (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).nextPtr (((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).allocLog ((((andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit))).freeLog ++ [((sBase), (sCap) * 8)])) ∧ eR.uw = initUw ∧ eR.frameId = 1 ∧
      eR.nextFrame = nf0 + 3 * nWords + 2 * j + 3 ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal
        (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
        (encSlot 1 29) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) (MVal.ptr (PRef.mk (encSlot 1 26) [] true)))
        (encSlot 1 28) MVal.undef)
        (encSlot 1 27) (MVal.opt none)) (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA uBase uCap nWords)) (encSlot 1 108) (MVal.ptr (PRef.mk T_SELF [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA uBase uCap nWords)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts [CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865,
         CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891]
          (CEnv.mk locs0 sInit initUw 1 nf0))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod []))
        (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef)
        (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame)) := by
  have hinvN := andLP11EnvSeq_inv sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 nWords (le_refl nWords)
  let locsE := (andLP11EnvSeq sInit algTag sBitLen (specLastMask sBitLen).toNat nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 nWords).locs
  let pTr := MVal.ptr (PRef.mk (encSlot 1 26) [] true)
  let locsX := setLocal (setLocal (setLocal (setLocal locsE (encSlot 1 29) pTr) (encSlot 1 28) pTr) (encSlot 1 28) MVal.undef) (encSlot 1 27) (MVal.opt none)
  let sE := (andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit)
  have h1X : lookupL locsX (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false)) := by
    have h := andLP10_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 1)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot1
  have h17X : lookupL locsX (encSlot 1 17) = some (MVal.opt (some (vecValA uBase uCap nWords))) := by
    have h := andLP10_lookupL_set4_ne locsE (encSlot 1 29) (encSlot 1 28) (encSlot 1 28) (encSlot 1 27) (encSlot 1 17)
      pTr pTr MVal.undef (MVal.opt none) (by decide) (by decide) (by decide) (by decide)
    rw [h]
    exact hinvN.slot17
  have hmemE : lookupL sE.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]) := by
    show lookupL (andLP11State oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit).mem T_SELF = _
    rw [lookupL_andLP11State_of_ne oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit T_SELF
      (fun j hj => (hstat.hsepT j hj).1) (fun j hj => (hstat.hsepT j hj).2)]
    exact hstat.hmemT0
  have hliveE : sE.live = sInit.live := andLP11State_live oBase uBase sBitLen algTag (specLastMask sBitLen).toNat ones1 ones2 ws1 ws2 nWords sInit
  have hokE : heapAddrOk sE.live T_SELF = true := by
    rw [hliveE]
    exact hstat.hokT
  obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, hru⟩ :=
    andL_post_p_hasnz locsX sE (nf0 + 3 * nWords)
      (MVal.u (BitVec.ofNat 64 sBitLen)) (vecValA oBase oCap oLen)
      T_SELF uBase uCap nWords sBase sCap sLen
      h1X h17X hmemE hokE (by omega)
      hstat.huc hstat.hnb huB_lt hstat.hsc hstat.hsl hsC0
      (by rw [hliveE]; exact hpilw)
      hr1_disjW
      (by rw [hliveE]; exact hha1)
      j hltj
      (by intro k hk; obtain ⟨ew, h1, h2, h3⟩ := hpre0 k hk; exact ⟨ew, h1, h2, by rw [hliveE]; exact h3⟩)
      (by obtain ⟨ew, h1, h2, h3⟩ := hj0; exact ⟨ew, h1, h2, by rw [hliveE]; exact h3⟩)
  have hcore := andLP11_tail_core sInit algTag sBitLen nWords nf0 ones1 ones2 ws1 ws2 wsU
    oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 eR hru
  obtain ⟨B, hB⟩ := hcore
  exact ⟨eR, heR_st, heR_uw, heR_fid, by omega, heR_locs, ⟨B, hB⟩⟩

end MirAlloc
