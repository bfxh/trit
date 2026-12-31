import MirCharonSimOrLoopExit

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option linter.deprecated false
set_option maxHeartbeats 4000000
set_option maxRecDepth 100000

namespace MirAlloc

-- ============================================================
-- Helpers for the did12 post-loop tail (716..891).
-- ============================================================

theorem or_cEvalRVal_crAggregate_unit (s : MState) (locs : List (Nat × MVal)) (f : Nat) :
    cEvalRVal s locs f (CRValue.crAggregate 0 true (none : Option Nat) []) =
      some (MVal.prod []) := by
  simp [cEvalRVal, mapRV, cEvalOperands, cWrapAggregate]

theorem or_cEvalRVal_crAggregate_en0_single (s : MState) (locs : List (Nat × MVal)) (f slot : Nat)
    (v : MVal) (h : lookupL locs (encSlot f slot) = some v) :
    cEvalRVal s locs f
        (CRValue.crAggregate 10 false (some 0 : Option Nat) [COperand.coMove (CPlace.mk slot [])]) =
      some (MVal.en 0 [v]) := by
  have hop : cEvalOperand s locs f (COperand.coMove (CPlace.mk slot [])) = some v := by
    simp only [cEvalOperand, mapPPlace, cStepsToPSteps]
    rw [readPlace_nil']
    exact h
  simp [cEvalRVal, mapRV, cEvalOperands, cWrapAggregate, hop]

theorem or_applyStore_deref_field2_prod3 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef)
    (a b c nv : MVal) (hl : lookupL locs slot = some (MVal.ptr r))
    (hlr : r.localRoot = false) (hp : r.path = [])
    (hok : heapAddrOk s.live r.baseAddr = true)
    (hm : lookupL s.mem r.baseAddr = some (MVal.prod [a, b, c])) :
    applyStore s locs (PPlace.mk slot [PStep.deref, PStep.field 2]) nv =
      some (locs, { s with mem := setLocal s.mem r.baseAddr (MVal.prod [a, b, nv]) }) := by
  have hread : readAtRef s locs r = some (MVal.prod [a, b, c]) := by
    simp [readAtRef, hlr, hp, hok, hm, readPurePath]
  have hgo : goWTarget s locs (WTarget.lLoc slot []) none (MVal.ptr r) [PStep.deref, PStep.field 2] =
      some (WTarget.lMem { baseAddr := r.baseAddr, path := [PStep.field 2], localRoot := false }) := by
    simp [goWTarget, hread, getField, nthOpt, wtAddStep, hp, hlr]
  simp only [applyStore]
  rw [hl]
  dsimp only []
  rw [hgo]
  dsimp only []
  simp [storeAtRef, updateMValPath, nthOpt, setNth, hok, hm]

-- ============================================================
-- Post-loop tail of did12: 716..891 from the loop-exit state.
-- ============================================================

theorem orL_post_bb
    (locs0 : List (Nat × MVal)) (s0 : MState) (nf0 sBitLen oBase oCap oLen : Nat)
    (h1 : lookupL locs0 (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false)))
    (h17 : lookupL locs0 (encSlot 1 17) = some (MVal.opt none))
    (hmemT : lookupL s0.mem T_SELF =
      some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]))
    (hokT : heapAddrOk s0.live T_SELF = true)
    (hnf0 : 2 ≤ nf0) :
    EvalSpec
      (.inStmts
        [CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
        (CEnv.mk locs0 s0 initUw 1 nf0))
      (.cRet
        (CEnv.mk
          (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal locs0
            (encSlot 1 110) (MVal.opt none))
            (encSlot 1 110) MVal.undef)
            (encSlot 1 106) (MVal.prod []))
            (encSlot 1 111) (MVal.prod []))
            (encSlot 1 111) MVal.undef)
            (encSlot 1 0) (MVal.en 0 [MVal.prod []]))
          { s0 with mem := setLocal s0.mem T_SELF (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]) }
          initUw 1 nf0)) := by
  let Sfin : MState :=
    { s0 with mem := setLocal s0.mem T_SELF (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]) }
  let l1 : List (Nat × MVal) := setLocal locs0 (encSlot 1 110) (MVal.opt none)
  let l2 : List (Nat × MVal) := setLocal l1 (encSlot 1 110) MVal.undef
  let l3 : List (Nat × MVal) := setLocal l2 (encSlot 1 106) (MVal.prod [])
  let l4 : List (Nat × MVal) := setLocal l3 (encSlot 1 111) (MVal.prod [])
  let l5 : List (Nat × MVal) := setLocal l4 (encSlot 1 111) MVal.undef
  let Lfin : List (Nat × MVal) := setLocal l5 (encSlot 1 0) (MVal.en 0 [MVal.prod []])
  -- ===================== 716..722 : storage no-ops =====================
  have h716 : EvalSpec (.inOne CAS_1608 (CEnv.mk locs0 s0 initUw 1 nf0)) (.cNext (CEnv.mk locs0 s0 initUw 1 nf0)) :=
    evalSpec_storageDead 1608 29 (CEnv.mk locs0 s0 initUw 1 nf0)
  have h717 : EvalSpec (.inOne CAS_1609 (CEnv.mk locs0 s0 initUw 1 nf0)) (.cNext (CEnv.mk locs0 s0 initUw 1 nf0)) :=
    evalSpec_storageDead 1609 27 (CEnv.mk locs0 s0 initUw 1 nf0)
  have h719 : EvalSpec (.inOne CAS_1611 (CEnv.mk locs0 s0 initUw 1 nf0)) (.cNext (CEnv.mk locs0 s0 initUw 1 nf0)) :=
    evalSpec_storageDead 1611 26 (CEnv.mk locs0 s0 initUw 1 nf0)
  have h720 : EvalSpec (.inOne CAS_1612 (CEnv.mk locs0 s0 initUw 1 nf0)) (.cNext (CEnv.mk locs0 s0 initUw 1 nf0)) :=
    evalSpec_storageDead 1612 22 (CEnv.mk locs0 s0 initUw 1 nf0)
  have h722 : EvalSpec (.inOne CAS_1614 (CEnv.mk locs0 s0 initUw 1 nf0)) (.cNext (CEnv.mk locs0 s0 initUw 1 nf0)) :=
    evalSpec_storageLive 1614 106 (CEnv.mk locs0 s0 initUw 1 nf0)

  -- ===================== block CAB_108 (Switch 862 tag 0 path) =====================
  have h724 : EvalSpec (.inOne CAS_1616 (CEnv.mk locs0 s0 initUw 1 nf0)) (.cNext (CEnv.mk locs0 s0 initUw 1 nf0)) :=
    evalSpec_storageLive 1616 110 (CEnv.mk locs0 s0 initUw 1 nf0)
  -- 725: L110 := None
  have hrv725 : cEvalRVal s0 locs0 1 (CRValue.crAggregate 5 false (some 0 : Option Nat) []) = some (MVal.opt none) :=
    cEvalRVal_crAggregate_opt_none s0 locs0 1
  have hinv725 : cInvalidateRvMoves s0 locs0 1 (CRValue.crAggregate 5 false (some 0 : Option Nat) []) = (locs0, s0) := by
    simp only [cInvalidateRvMoves, cInvalidateOpsMoves]
  have hst725 : applyStore s0 locs0 (mapPPlace 1 (CPlace.mk 110 [])) (MVal.opt none) = some (l1, s0) :=
    applyStore_mapPPlace_nil s0 locs0 1 110 (MVal.opt none)
  have h725 : EvalSpec (.inOne CAS_1617 (CEnv.mk locs0 s0 initUw 1 nf0)) (.cNext (CEnv.mk l1 s0 initUw 1 nf0)) :=
    evalSpec_assign (e := CEnv.mk locs0 s0 initUw 1 nf0) hrv725 hinv725 hst725
  -- 759: drop L1[deref,2] (dkOptVec, opt none -> skip)
  have hmp759 : mapPPlace 1 (CPlace.mk 1 [CPStep.cDeref, CPStep.cField (none) 2]) =
      PPlace.mk (encSlot 1 1) [PStep.deref, PStep.field 2] := rfl
  have hl1_1 : lookupL l1 (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false)) := by
    rw [lookupL_set_ne locs0 (encSlot 1 110) (encSlot 1 1) (MVal.opt none) (by decide)]
    exact h1
  have hrd759 : readAtRef s0 l1 (PRef.mk T_SELF [] false) =
      some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]) :=
    andL_readAtRef_addr_nil hokT hmemT
  have hrp759 : readPlace s0 l1 (mapPPlace 1 (CPlace.mk 1 [CPStep.cDeref, CPStep.cField (none) 2])) = some (MVal.opt none) := by
    rw [hmp759]
    exact readPlace_deref_field2_prod3 s0 l1 (encSlot 1 1) (PRef.mk T_SELF [] false)
      (MVal.u (BitVec.ofNat 64 sBitLen)) (vecValA oBase oCap oLen) (MVal.opt none) hl1_1 hrd759
  have h759 : EvalSpec (.inOne CAS_1651 (CEnv.mk l1 s0 initUw 1 nf0)) (.cNext (CEnv.mk l1 s0 initUw 1 nf0)) :=
    evalSpec_drop_skip (dk := DropKind.dkOptVec) (e := CEnv.mk l1 s0 initUw 1 nf0) (v := MVal.opt none)
      rfl hrp759 rfl
  -- 760: L1[deref,2] := move L110
  have hl110 : lookupL l1 (encSlot 1 110) = some (MVal.opt none) :=
    lookupL_set_self locs0 (encSlot 1 110) (MVal.opt none)
  have hmp110 : mapPPlace 1 (CPlace.mk 110 []) = PPlace.mk (encSlot 1 110) [] := rfl
  have hrp110 : readPlace s0 l1 (mapPPlace 1 (CPlace.mk 110 [])) = some (MVal.opt none) := by
    rw [hmp110, readPlace_nil']
    exact hl110
  have hrv760 : cEvalRVal s0 l1 1 (CRValue.crUse (COperand.coMove (CPlace.mk 110 []))) = some (MVal.opt none) := by
    rw [cEvalRVal_crUse_move']
    exact hrp110
  have hinv760 : cInvalidateRvMoves s0 l1 1 (CRValue.crUse (COperand.coMove (CPlace.mk 110 []))) = (l2, s0) :=
    cInvalidateRvMoves_move_nil s0 l1 1 110
  have hmp760 : mapPPlace 1 (CPlace.mk 1 [CPStep.cDeref, CPStep.cField (none) 2]) =
      PPlace.mk (encSlot 1 1) [PStep.deref, PStep.field 2] := rfl
  have hl2_1 : lookupL l2 (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false)) := by
    rw [lookupL_set_ne l1 (encSlot 1 110) (encSlot 1 1) MVal.undef (by decide)]
    exact hl1_1
  have hst760 : applyStore s0 l2 (mapPPlace 1 (CPlace.mk 1 [CPStep.cDeref, CPStep.cField (none) 2])) (MVal.opt none) =
      some (l2, Sfin) := by
    rw [hmp760]
    exact or_applyStore_deref_field2_prod3 s0 l2 (encSlot 1 1) (PRef.mk T_SELF [] false)
      (MVal.u (BitVec.ofNat 64 sBitLen)) (vecValA oBase oCap oLen) (MVal.opt none) (MVal.opt none)
      hl2_1 rfl rfl hokT hmemT
  have h760 : EvalSpec (.inOne CAS_1652 (CEnv.mk l1 s0 initUw 1 nf0)) (.cNext (CEnv.mk l2 Sfin initUw 1 nf0)) :=
    evalSpec_assign (e := CEnv.mk l1 s0 initUw 1 nf0) hrv760 hinv760 hst760
  -- 761: L106 := ()
  have hrv761 : cEvalRVal Sfin l2 1 (CRValue.crAggregate 0 true (none : Option Nat) []) = some (MVal.prod []) :=
    or_cEvalRVal_crAggregate_unit Sfin l2 1
  have hinv761 : cInvalidateRvMoves Sfin l2 1 (CRValue.crAggregate 0 true (none : Option Nat) []) = (l2, Sfin) := by
    simp only [cInvalidateRvMoves, cInvalidateOpsMoves]
  have hst761 : applyStore Sfin l2 (mapPPlace 1 (CPlace.mk 106 [])) (MVal.prod []) = some (l3, Sfin) :=
    applyStore_mapPPlace_nil Sfin l2 1 106 (MVal.prod [])
  have h761 : EvalSpec (.inOne CAS_1653 (CEnv.mk l2 Sfin initUw 1 nf0)) (.cNext (CEnv.mk l3 Sfin initUw 1 nf0)) :=
    evalSpec_assign (e := CEnv.mk l2 Sfin initUw 1 nf0) hrv761 hinv761 hst761
  -- 783: drop L110 (undef -> skip)
  have hrp783 : readPlace Sfin l3 (mapPPlace 1 (CPlace.mk 110 [])) = some MVal.undef := by
    have hmp : mapPPlace 1 (CPlace.mk 110 []) = PPlace.mk (encSlot 1 110) [] := rfl
    rw [hmp, readPlace_nil']
    rw [lookupL_set_ne l2 (encSlot 1 106) (encSlot 1 110) (MVal.prod []) (by decide)]
    exact lookupL_set_self l1 (encSlot 1 110) MVal.undef
  have h783 : EvalSpec (.inOne CAS_1675 (CEnv.mk l3 Sfin initUw 1 nf0)) (.cNext (CEnv.mk l3 Sfin initUw 1 nf0)) :=
    evalSpec_drop_skip (dk := DropKind.dkOptVec) (e := CEnv.mk l3 Sfin initUw 1 nf0) (v := MVal.undef)
      rfl hrp783 rfl
  have h784 : EvalSpec (.inOne CAS_1676 (CEnv.mk l3 Sfin initUw 1 nf0)) (.cNext (CEnv.mk l3 Sfin initUw 1 nf0)) :=
    evalSpec_storageDead 1676 110 (CEnv.mk l3 Sfin initUw 1 nf0)
  -- block fold
  have hblk47 : EvalSpec (.inStmts CAB_108.stmts (CEnv.mk locs0 s0 initUw 1 nf0))
      (.cNext (CEnv.mk l3 Sfin initUw 1 nf0)) := by
    show EvalSpec (.inStmts [CAS_1616, CAS_1617, CAS_1651, CAS_1652, CAS_1653, CAS_1675, CAS_1676] (CEnv.mk locs0 s0 initUw 1 nf0)) _
    exact evalSpec_stmts_cons h724
      (evalSpec_stmts_cons h725
        (evalSpec_stmts_cons h759
          (evalSpec_stmts_cons h760
            (evalSpec_stmts_cons h761
              (evalSpec_stmts_cons h783 (evalSpec_stmts_cons h784 (evalSpec_stmts_nil _)))))))
  -- switch 862
  have hscr862 : cScrTag s0 locs0 1 (CScrutinee.csDisc (CPlace.mk 17 [])) = some 0 :=
    cScrTag_csDisc_opt_none s0 locs0 1 17 h17
  have hsel862 : cSelectBranch 0
      ([(Prod.mk (CPat.cpDisc 5 0) 0), (Prod.mk (CPat.cpDisc 5 1) 1)] : List (CPat × Nat)) (none : Option Nat) = some 0 := by
    simp [cSelectBranch, cPatTag]
  have hnth862 : nthOpt [CAB_108, CAB_114] 0 = some CAB_108 := rfl
  have h862 : EvalSpec (.inOne CAS_1754 (CEnv.mk locs0 s0 initUw 1 nf0)) (.cNext (CEnv.mk l3 Sfin initUw 1 nf0)) :=
    evalSpec_switch (sid := 1754) hscr862 hsel862 hnth862 hblk47

  -- ===================== 863..891 =====================
  have h863 : EvalSpec (.inOne CAS_1755 (CEnv.mk l3 Sfin initUw 1 nf0)) (.cNext (CEnv.mk l3 Sfin initUw 1 nf0)) :=
    evalSpec_storageDead 1755 106 _
  have h864 : EvalSpec (.inOne CAS_1756 (CEnv.mk l3 Sfin initUw 1 nf0)) (.cNext (CEnv.mk l3 Sfin initUw 1 nf0)) :=
    evalSpec_storageLive 1756 111 _
  -- 865: L111 := ()
  have hrv865 : cEvalRVal Sfin l3 1 (CRValue.crAggregate 0 true (none : Option Nat) []) = some (MVal.prod []) :=
    or_cEvalRVal_crAggregate_unit Sfin l3 1
  have hinv865 : cInvalidateRvMoves Sfin l3 1 (CRValue.crAggregate 0 true (none : Option Nat) []) = (l3, Sfin) := by
    simp only [cInvalidateRvMoves, cInvalidateOpsMoves]
  have hst865 : applyStore Sfin l3 (mapPPlace 1 (CPlace.mk 111 [])) (MVal.prod []) = some (l4, Sfin) :=
    applyStore_mapPPlace_nil Sfin l3 1 111 (MVal.prod [])
  have h865 : EvalSpec (.inOne CAS_1757 (CEnv.mk l3 Sfin initUw 1 nf0)) (.cNext (CEnv.mk l4 Sfin initUw 1 nf0)) :=
    evalSpec_assign (e := CEnv.mk l3 Sfin initUw 1 nf0) hrv865 hinv865 hst865
  -- 866: L0 := (10, v0)[move L111]
  have hl111 : lookupL l4 (encSlot 1 111) = some (MVal.prod []) :=
    lookupL_set_self l3 (encSlot 1 111) (MVal.prod [])
  have hrv866 : cEvalRVal Sfin l4 1
      (CRValue.crAggregate 10 false (some 0 : Option Nat) [COperand.coMove (CPlace.mk 111 [])]) =
      some (MVal.en 0 [MVal.prod []]) :=
    or_cEvalRVal_crAggregate_en0_single Sfin l4 1 111 (MVal.prod []) hl111
  have hinv866 : cInvalidateRvMoves Sfin l4 1
      (CRValue.crAggregate 10 false (some 0 : Option Nat) [COperand.coMove (CPlace.mk 111 [])]) =
      (l5, Sfin) := by
    show cInvalidateOpsMoves Sfin l4 1 [COperand.coMove (CPlace.mk 111 [])] = (l5, Sfin)
    simp only [cInvalidateOpsMoves, cInvalidateOpsMoves_nil, cInvalidateOpMoves_move_nil]
    rfl
  have hst866 : applyStore Sfin l5 (mapPPlace 1 (CPlace.mk 0 [])) (MVal.en 0 [MVal.prod []]) =
      some (Lfin, Sfin) :=
    applyStore_mapPPlace_nil Sfin l5 1 0 (MVal.en 0 [MVal.prod []])
  have h866 : EvalSpec (.inOne CAS_1758 (CEnv.mk l4 Sfin initUw 1 nf0)) (.cNext (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_assign (e := CEnv.mk l4 Sfin initUw 1 nf0) hrv866 hinv866 hst866
  have h867 : EvalSpec (.inOne CAS_1759 (CEnv.mk Lfin Sfin initUw 1 nf0)) (.cNext (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_storageDead 1759 111 _
  -- 878: drop L17 (None -> skip)
  have hl17fin : lookupL Lfin (encSlot 1 17) = some (MVal.opt none) := by
    show lookupL (setLocal l5 (encSlot 1 0) (MVal.en 0 [MVal.prod []])) (encSlot 1 17) = _
    rw [lookupL_set_ne l5 (encSlot 1 0) (encSlot 1 17) (MVal.en 0 [MVal.prod []]) (by decide)]
    show lookupL (setLocal l4 (encSlot 1 111) MVal.undef) (encSlot 1 17) = _
    rw [lookupL_set_ne l4 (encSlot 1 111) (encSlot 1 17) MVal.undef (by decide)]
    show lookupL (setLocal l3 (encSlot 1 111) (MVal.prod [])) (encSlot 1 17) = _
    rw [lookupL_set_ne l3 (encSlot 1 111) (encSlot 1 17) (MVal.prod []) (by decide)]
    show lookupL (setLocal l2 (encSlot 1 106) (MVal.prod [])) (encSlot 1 17) = _
    rw [lookupL_set_ne l2 (encSlot 1 106) (encSlot 1 17) (MVal.prod []) (by decide)]
    show lookupL (setLocal l1 (encSlot 1 110) MVal.undef) (encSlot 1 17) = _
    rw [lookupL_set_ne l1 (encSlot 1 110) (encSlot 1 17) MVal.undef (by decide)]
    show lookupL (setLocal locs0 (encSlot 1 110) (MVal.opt none)) (encSlot 1 17) = _
    rw [lookupL_set_ne locs0 (encSlot 1 110) (encSlot 1 17) (MVal.opt none) (by decide)]
    exact h17
  have hrp878 : readPlace Sfin Lfin (mapPPlace 1 (CPlace.mk 17 [])) = some (MVal.opt none) := by
    have hmp : mapPPlace 1 (CPlace.mk 17 []) = PPlace.mk (encSlot 1 17) [] := rfl
    rw [hmp, readPlace_nil']
    exact hl17fin
  have h878 : EvalSpec (.inOne CAS_1770 (CEnv.mk Lfin Sfin initUw 1 nf0)) (.cNext (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_drop_skip (dk := DropKind.dkOptVec) (e := CEnv.mk Lfin Sfin initUw 1 nf0) (v := MVal.opt none)
      rfl hrp878 rfl
  have h879 : EvalSpec (.inOne CAS_1771 (CEnv.mk Lfin Sfin initUw 1 nf0)) (.cNext (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_storageDead 1771 17 _
  have h880 : EvalSpec (.inOne CAS_1772 (CEnv.mk Lfin Sfin initUw 1 nf0)) (.cNext (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_storageDead 1772 13 _
  have h881 : EvalSpec (.inOne CAS_1773 (CEnv.mk Lfin Sfin initUw 1 nf0)) (.cNext (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_storageDead 1773 11 _
  have h888 : EvalSpec (.inOne CAS_1780 (CEnv.mk Lfin Sfin initUw 1 nf0)) (.cNext (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_storageDead 1780 3 _
  have h889 : EvalSpec (.inOne CAS_1781 (CEnv.mk Lfin Sfin initUw 1 nf0)) (.cNext (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_storageDead 1781 2 _
  have h890 : EvalSpec (.inOne CAS_1782 (CEnv.mk Lfin Sfin initUw 1 nf0)) (.cNext (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_storageDead 1782 1 _
  have h891 : EvalSpec (.inOne CAS_1783 (CEnv.mk Lfin Sfin initUw 1 nf0)) (.cRet (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_return 1783 (CEnv.mk Lfin Sfin initUw 1 nf0)

  have htail : EvalSpec (.inStmts
      [CAS_1755, CAS_1756, CAS_1757, CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
      (CEnv.mk l3 Sfin initUw 1 nf0)) (.cRet (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_stmts_cons h863
      (evalSpec_stmts_cons h864
        (evalSpec_stmts_cons h865
          (evalSpec_stmts_cons h866
            (evalSpec_stmts_cons h867
              (evalSpec_stmts_cons h878
                (evalSpec_stmts_cons h879
                  (evalSpec_stmts_cons h880
                    (evalSpec_stmts_cons h881
                      (evalSpec_stmts_cons h888
                        (evalSpec_stmts_cons h889
                          (evalSpec_stmts_cons h890 (evalSpec_stmts_stop h891 (by intro e' h'; cases h')))))))))))))
  have hrest : EvalSpec (.inStmts
      [CAS_1754, CAS_1755, CAS_1756, CAS_1757, CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
      (CEnv.mk locs0 s0 initUw 1 nf0)) (.cRet (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_stmts_cons h862 htail
  have hall : EvalSpec (.inStmts
      [CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
       CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
      (CEnv.mk locs0 s0 initUw 1 nf0)) (.cRet (CEnv.mk Lfin Sfin initUw 1 nf0)) :=
    evalSpec_stmts_cons h716 (evalSpec_stmts_cons h717 (evalSpec_stmts_cons h719 (evalSpec_stmts_cons h720
      (evalSpec_stmts_cons h722 hrest))))
  exact hall

end MirAlloc