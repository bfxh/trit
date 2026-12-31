import MirCharonSimOrLoopExitP
import MirCharonSimPBase
import MirCharonSimReplaceUnknownsSomeLift

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

-- ============================================================
-- lemmas for the p-branch post-loop (did34 call at 835)
-- ============================================================

theorem or_bv64_toNat_eq (x : Nat) (h : x < 18446744073709551616) :
    (BitVec.ofNat 64 x).toNat = x := by
  simp [BitVec.toNat_ofNat, Nat.mod_eq_of_lt h]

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

theorem orL_applyStore_opt_v1f0 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (x nv : MVal)
    (h : lookupL locs slot = some (MVal.opt (some x))) :
    applyStore s locs (PPlace.mk slot [PStep.variant 1, PStep.field 0]) nv =
      some (setLocal locs slot (MVal.opt (some nv)), s) := by
  simp only [applyStore]
  rw [h]
  simp only [goWTarget, projVariant, getField, nthOpt, wtAddStep, updateMValPath, setNth, h, ↓reduceIte, List.singleton_append, List.append_nil, List.nil_append, beq_self_eq_true]

theorem orL_cInvalidateOpMoves_move_v1f0 (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (x : MVal)
    (h : lookupL locs (encSlot f slot) = some (MVal.opt (some x))) :
    cInvalidateOpMoves s locs f (COperand.coMove (CPlace.mk slot [CPStep.cField (some 1) 0])) =
      (setLocal locs (encSlot f slot) (MVal.opt (some MVal.undef)), s) := by
  simp only [cInvalidateOpMoves, cInvalidatePlace, mapPPlace, cStepsToPSteps]
  simp only [orL_applyStore_opt_v1f0 s locs (encSlot f slot) x MVal.undef h]

theorem orL_cInvalidateOpsMoves_move2_nil (s : MState) (locs : List (Nat × MVal)) (f a b : Nat) :
    cInvalidateOpsMoves s locs f [COperand.coMove (CPlace.mk a []), COperand.coMove (CPlace.mk b [])] =
      (setLocal (setLocal locs (encSlot f a) MVal.undef) (encSlot f b) MVal.undef, s) := by
  rw [cInvalidateOpsMoves_cons_move_nil, cInvalidateOpsMoves_cons_move_nil, cInvalidateOpsMoves_nil]

-- ============================================================
-- core: 716..891 from a post-loop state, given the did34 call result
-- ============================================================

theorem orL_post_p_core
    (locs0 : List (Nat × MVal)) (s0 : MState) (nf0 : Nat)
    (f0v f1v : MVal) (r1B l2B l2C l2L w0B w0C w0L : Nat)
    (h1 : lookupL locs0 (encSlot 1 1) = some (MVal.ptr (PRef.mk r1B [] false)))
    (h17 : lookupL locs0 (encSlot 1 17) = some (MVal.opt (some (vecValA l2B l2C l2L))))
    (hmem1 : lookupL s0.mem r1B = some (MVal.prod [f0v, f1v, MVal.opt (some (vecValA w0B w0C w0L))]))
    (hokT : heapAddrOk s0.live r1B = true)
    (eR : CEnv)
    (heR_17 : lookupL eR.locs (encSlot 1 17) = some (MVal.opt (some MVal.undef)))
    (heR_107 : lookupL eR.locs (encSlot 1 107) = some MVal.undef)
    (hru : EvalSpec (.inUserBody charonAst_did34 [MVal.ptr (PRef.mk r1B [] false), vecValA l2B l2C l2L]
             (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA l2B l2C l2L)) (encSlot 1 108) (MVal.ptr (PRef.mk r1B [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA l2B l2C l2L)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) s0 initUw 1 nf0)) (.cCallOk (MVal.prod []) eR)) :
    EvalSpec
      (.inStmts [CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
        (CEnv.mk locs0 s0 initUw 1 nf0))
      (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod [])) (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef) (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame)) := by
  let V : MVal := vecValA l2B l2C l2L
  let P : MVal := MVal.ptr (PRef.mk r1B [] false)
  let l0' : List (Nat × MVal) := setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))
  let lA : List (Nat × MVal) := setLocal l0' (encSlot 1 107) V
  let lB : List (Nat × MVal) := setLocal lA (encSlot 1 108) P
  let lB' : List (Nat × MVal) := setLocal lB (encSlot 1 107) MVal.undef
  let lC : List (Nat × MVal) := setLocal lB' (encSlot 1 109) V
  let lD : List (Nat × MVal) := setLocal (setLocal lC (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef
  let e0 : CEnv := CEnv.mk locs0 s0 initUw 1 nf0
  let l1 : List (Nat × MVal) := setLocal eR.locs (encSlot 1 106) (MVal.prod [])
  let l2 : List (Nat × MVal) := setLocal l1 (encSlot 1 111) (MVal.prod [])
  let l3 : List (Nat × MVal) := setLocal l2 (encSlot 1 111) MVal.undef
  let Lfin : List (Nat × MVal) := setLocal l3 (encSlot 1 0) (MVal.en 0 [MVal.prod []])
  -- ===================== 716..722 storage no-ops =====================
  have h716 : EvalSpec (.inOne CAS_1608 e0) (.cNext e0) := evalSpec_storageDead 1608 29 e0
  have h717 : EvalSpec (.inOne CAS_1609 e0) (.cNext e0) := evalSpec_storageDead 1609 27 e0
  have h719 : EvalSpec (.inOne CAS_1611 e0) (.cNext e0) := evalSpec_storageDead 1611 26 e0
  have h720 : EvalSpec (.inOne CAS_1612 e0) (.cNext e0) := evalSpec_storageDead 1612 22 e0
  have h722 : EvalSpec (.inOne CAS_1614 e0) (.cNext e0) := evalSpec_storageLive 1614 106 e0
  -- ===================== CAB_114 (switch 862 tag 1) =====================
  have h786 : EvalSpec (.inOne CAS_1678 e0) (.cNext e0) := evalSpec_storageLive 1678 107 e0
  -- 787: L107 := move L17[v1, f0]
  have hrp787 : readPlace s0 locs0 (mapPPlace 1 (CPlace.mk 17 [CPStep.cField (some 1) 0])) = some V := by
    rw [show mapPPlace 1 (CPlace.mk 17 [CPStep.cField (some 1) 0]) =
      PPlace.mk (encSlot 1 17) [PStep.variant 1, PStep.field 0] from rfl]
    exact readPlace_variant1_field0 s0 locs0 (encSlot 1 17) V h17
  have hrv787 : cEvalRVal s0 locs0 1
      (CRValue.crUse (COperand.coMove (CPlace.mk 17 [CPStep.cField (some 1) 0]))) = some V := by
    rw [cEvalRVal_crUse_move']
    exact hrp787
  have hinv787 : cInvalidateRvMoves s0 locs0 1
      (CRValue.crUse (COperand.coMove (CPlace.mk 17 [CPStep.cField (some 1) 0]))) = (l0', s0) := by
    simp only [cInvalidateRvMoves, orL_cInvalidateOpMoves_move_v1f0 s0 locs0 1 17 V h17]
    rfl
  have hst787 : applyStore s0 l0' (mapPPlace 1 (CPlace.mk 107 [])) V = some (lA, s0) :=
    applyStore_mapPPlace_nil s0 l0' 1 107 V
  have h787 : EvalSpec (.inOne CAS_1679 e0) (.cNext (CEnv.mk lA s0 initUw 1 nf0)) :=
    evalSpec_assign (e := e0) hrv787 hinv787 hst787
  have h788 : EvalSpec (.inOne CAS_1680 (CEnv.mk lA s0 initUw 1 nf0)) (.cNext (CEnv.mk lA s0 initUw 1 nf0)) :=
    evalSpec_storageLive 1680 108 (CEnv.mk lA s0 initUw 1 nf0)
  -- 789: L108 := &mut L1[deref]
  have hl1_lA : lookupL lA (encSlot 1 1) = some (MVal.ptr (PRef.mk r1B [] false)) := by
    show lookupL (setLocal l0' (encSlot 1 107) V) (encSlot 1 1) = _
    rw [lookupL_set_ne l0' (encSlot 1 107) (encSlot 1 1) V (by decide)]
    show lookupL (setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 1) = _
    rw [lookupL_set_ne locs0 (encSlot 1 17) (encSlot 1 1) (MVal.opt (some MVal.undef)) (by decide)]
    exact h1
  have hrd789 : readAtRef s0 lA (PRef.mk r1B [] false) =
      some (MVal.prod [f0v, f1v, MVal.opt (some (vecValA w0B w0C w0L))]) :=
    andL_readAtRef_addr_nil (s := s0) (locs := lA) (addr := r1B) hokT hmem1
  have hrv789 : cEvalRVal s0 lA 1
      (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref]) CRefKind.crTwoPhaseMut) = some P := by
    rw [cEvalRVal_crRef']
    show addrOfPlace s0 lA (mapPPlace 1 (CPlace.mk 1 [CPStep.cDeref])) = some P
    rw [show mapPPlace 1 (CPlace.mk 1 [CPStep.cDeref]) = PPlace.mk (encSlot 1 1) [PStep.deref] from rfl]
    refine addrOfPlace_deref' s0 lA (encSlot 1 1) (PRef.mk r1B [] false)
      (MVal.prod [f0v, f1v, MVal.opt (some (vecValA w0B w0C w0L))]) hl1_lA hrd789 ?_
    intro sb ln h
    cases h
  have hinv789 : cInvalidateRvMoves s0 lA 1
      (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref]) CRefKind.crTwoPhaseMut) = (lA, s0) := by
    simp only [cInvalidateRvMoves]
  have hst789 : applyStore s0 lA (mapPPlace 1 (CPlace.mk 108 [])) P = some (lB, s0) :=
    applyStore_mapPPlace_nil s0 lA 1 108 P
  have h789 : EvalSpec (.inOne CAS_1681 (CEnv.mk lA s0 initUw 1 nf0)) (.cNext (CEnv.mk lB s0 initUw 1 nf0)) :=
    evalSpec_assign (e := CEnv.mk lA s0 initUw 1 nf0) hrv789 hinv789 hst789
  have h790 : EvalSpec (.inOne CAS_1682 (CEnv.mk lB s0 initUw 1 nf0)) (.cNext (CEnv.mk lB s0 initUw 1 nf0)) :=
    evalSpec_storageLive 1682 109 (CEnv.mk lB s0 initUw 1 nf0)
  -- 791: L109 := move L107
  have hl107_lB : lookupL lB (encSlot 1 107) = some V := by
    show lookupL (setLocal lA (encSlot 1 108) P) (encSlot 1 107) = _
    rw [lookupL_set_ne lA (encSlot 1 108) (encSlot 1 107) P (by decide)]
    show lookupL (setLocal l0' (encSlot 1 107) V) (encSlot 1 107) = _
    exact lookupL_set_self l0' (encSlot 1 107) V
  have hrp791 : readPlace s0 lB (mapPPlace 1 (CPlace.mk 107 [])) = some V := by
    rw [show mapPPlace 1 (CPlace.mk 107 []) = PPlace.mk (encSlot 1 107) [] from rfl, readPlace_nil']
    exact hl107_lB
  have hrv791 : cEvalRVal s0 lB 1 (CRValue.crUse (COperand.coMove (CPlace.mk 107 []))) = some V := by
    rw [cEvalRVal_crUse_move']
    exact hrp791
  have hinv791 : cInvalidateRvMoves s0 lB 1 (CRValue.crUse (COperand.coMove (CPlace.mk 107 []))) = (lB', s0) :=
    cInvalidateRvMoves_move_nil s0 lB 1 107
  have hst791 : applyStore s0 lB' (mapPPlace 1 (CPlace.mk 109 [])) V = some (lC, s0) :=
    applyStore_mapPPlace_nil s0 lB' 1 109 V
  have h791 : EvalSpec (.inOne CAS_1683 (CEnv.mk lB s0 initUw 1 nf0)) (.cNext (CEnv.mk lC s0 initUw 1 nf0)) :=
    evalSpec_assign (e := CEnv.mk lB s0 initUw 1 nf0) hrv791 hinv791 hst791
  -- 835: L106 := did34(&mut *L108, move L109)
  have hl108_lC : lookupL lC (encSlot 1 108) = some P := by
    show lookupL (setLocal lB' (encSlot 1 109) V) (encSlot 1 108) = _
    rw [lookupL_set_ne lB' (encSlot 1 109) (encSlot 1 108) V (by decide)]
    show lookupL (setLocal lB (encSlot 1 107) MVal.undef) (encSlot 1 108) = _
    rw [lookupL_set_ne lB (encSlot 1 107) (encSlot 1 108) MVal.undef (by decide)]
    show lookupL (setLocal lA (encSlot 1 108) P) (encSlot 1 108) = _
    exact lookupL_set_self lA (encSlot 1 108) P
  have hl109_lC : lookupL lC (encSlot 1 109) = some V :=
    lookupL_set_self lB' (encSlot 1 109) V
  have hop108 : cEvalOperand s0 lC 1 (COperand.coMove (CPlace.mk 108 [])) = some P := by
    show readPlace s0 lC (mapPPlace 1 (CPlace.mk 108 [])) = some P
    rw [show mapPPlace 1 (CPlace.mk 108 []) = PPlace.mk (encSlot 1 108) [] from rfl, readPlace_nil']
    exact hl108_lC
  have hop109 : cEvalOperand s0 lC 1 (COperand.coMove (CPlace.mk 109 [])) = some V := by
    show readPlace s0 lC (mapPPlace 1 (CPlace.mk 109 [])) = some V
    rw [show mapPPlace 1 (CPlace.mk 109 []) = PPlace.mk (encSlot 1 109) [] from rfl, readPlace_nil']
    exact hl109_lC
  have hargs835 : cEvalOperands s0 lC 1
      [COperand.coMove (CPlace.mk 108 []), COperand.coMove (CPlace.mk 109 [])] = some [P, V] :=
    cEvalOperands_two s0 lC 1 _ _ P V hop108 hop109
  have hinv835 : cInvalidateOpsMoves s0 lC 1
      [COperand.coMove (CPlace.mk 108 []), COperand.coMove (CPlace.mk 109 [])] = (lD, s0) :=
    orL_cInvalidateOpsMoves_move2_nil s0 lC 1 108 109
  have hmc835 : EvalSpec (.inModelCall 1727 34 [P, V] (CEnv.mk lD s0 initUw 1 nf0))
      (.cCallOk (MVal.prod []) eR) :=
    evalSpec_inModelCall_user (sid := 1727) (funId := 34) (did := 34) (b := charonAst_did34)
      (vals := [P, V]) (e := CEnv.mk lD s0 initUw 1 nf0) (r := .cCallOk (MVal.prod []) eR)
      (by rfl) (by rfl) hru
  have hst835 : applyStore eR.st eR.locs (mapPPlace 1 (CPlace.mk 106 [])) (MVal.prod []) = some (l1, eR.st) :=
    applyStore_mapPPlace_nil eR.st eR.locs 1 106 (MVal.prod [])
  have h835 : EvalSpec (.inOne CAS_1727 (CEnv.mk lC s0 initUw 1 nf0))
      (.cNext (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)) := by
    refine evalSpec_call_ok (sid := 1727) (funId := 34) (dest := CPlace.mk 106 []) (ou := CAB_115)
      (e := CEnv.mk lC s0 initUw 1 nf0) hargs835 hinv835 ?_ hst835
    exact hmc835
  have h836 : EvalSpec (.inOne CAS_1728 (CEnv.mk l1 eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_storageDead 1728 109 (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)
  have h837 : EvalSpec (.inOne CAS_1729 (CEnv.mk l1 eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_storageDead 1729 108 (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)
  -- 859: drop L107 (dkVec, undef -> skip)
  have hrp859 : readPlace eR.st l1 (mapPPlace 1 (CPlace.mk 107 [])) = some MVal.undef := by
    rw [show mapPPlace 1 (CPlace.mk 107 []) = PPlace.mk (encSlot 1 107) [] from rfl, readPlace_nil']
    show lookupL (setLocal eR.locs (encSlot 1 106) (MVal.prod [])) (encSlot 1 107) = _
    rw [lookupL_set_ne eR.locs (encSlot 1 106) (encSlot 1 107) (MVal.prod []) (by decide)]
    exact heR_107
  have h859 : EvalSpec (.inOne CAS_1751 (CEnv.mk l1 eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_drop_skip (dk := DropKind.dkVec) (e := CEnv.mk l1 eR.st initUw 1 eR.nextFrame)
      (v := MVal.undef) rfl hrp859 rfl
  have h860 : EvalSpec (.inOne CAS_1752 (CEnv.mk l1 eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_storageDead 1752 107 (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)
  -- block fold
  have hblk53 : EvalSpec (.inStmts CAB_114.stmts e0) (.cNext (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)) := by
    show EvalSpec (.inStmts [CAS_1678, CAS_1679, CAS_1680, CAS_1681, CAS_1682, CAS_1683, CAS_1727,
      CAS_1728, CAS_1729, CAS_1751, CAS_1752] e0) _
    exact evalSpec_stmts_cons h786
      (evalSpec_stmts_cons h787
        (evalSpec_stmts_cons h788
          (evalSpec_stmts_cons h789
            (evalSpec_stmts_cons h790
              (evalSpec_stmts_cons h791
                (evalSpec_stmts_cons h835
                  (evalSpec_stmts_cons h836
                    (evalSpec_stmts_cons h837
                      (evalSpec_stmts_cons h859
                        (evalSpec_stmts_cons h860 (evalSpec_stmts_nil _)))))))))))
  -- switch 862
  have hscr862 : cScrTag s0 locs0 1 (CScrutinee.csDisc (CPlace.mk 17 [])) = some 1 :=
    cScrTag_csDisc_opt_some s0 locs0 1 17 V h17
  have hsel862 : cSelectBranch 1
      ([(Prod.mk (CPat.cpDisc 5 0) 0), (Prod.mk (CPat.cpDisc 5 1) 1)] : List (CPat × Nat)) (none : Option Nat) = some 1 := by
    simp [cSelectBranch, cPatTag]
  have hnth862 : nthOpt [CAB_108, CAB_114] 1 = some CAB_114 := rfl
  have h862 : EvalSpec (.inOne CAS_1754 e0) (.cNext (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_switch (sid := 1754) hscr862 hsel862 hnth862 hblk53
  -- ===================== 863..891 =====================
  have h863 : EvalSpec (.inOne CAS_1755 (CEnv.mk l1 eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_storageDead 1755 106 _
  have h864 : EvalSpec (.inOne CAS_1756 (CEnv.mk l1 eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_storageLive 1756 111 _
  have hrv865 : cEvalRVal eR.st l1 1 (CRValue.crAggregate 0 true (none : Option Nat) []) = some (MVal.prod []) :=
    or_cEvalRVal_crAggregate_unit eR.st l1 1
  have hinv865 : cInvalidateRvMoves eR.st l1 1 (CRValue.crAggregate 0 true (none : Option Nat) []) = (l1, eR.st) := by
    simp only [cInvalidateRvMoves, cInvalidateOpsMoves]
  have hst865 : applyStore eR.st l1 (mapPPlace 1 (CPlace.mk 111 [])) (MVal.prod []) = some (l2, eR.st) :=
    applyStore_mapPPlace_nil eR.st l1 1 111 (MVal.prod [])
  have h865 : EvalSpec (.inOne CAS_1757 (CEnv.mk l1 eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk l2 eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_assign (e := CEnv.mk l1 eR.st initUw 1 eR.nextFrame) hrv865 hinv865 hst865
  have hl111 : lookupL l2 (encSlot 1 111) = some (MVal.prod []) :=
    lookupL_set_self l1 (encSlot 1 111) (MVal.prod [])
  have hrv866 : cEvalRVal eR.st l2 1
      (CRValue.crAggregate 10 false (some 0 : Option Nat) [COperand.coMove (CPlace.mk 111 [])]) =
      some (MVal.en 0 [MVal.prod []]) :=
    or_cEvalRVal_crAggregate_en0_single eR.st l2 1 111 (MVal.prod []) hl111
  have hinv866 : cInvalidateRvMoves eR.st l2 1
      (CRValue.crAggregate 10 false (some 0 : Option Nat) [COperand.coMove (CPlace.mk 111 [])]) = (l3, eR.st) := by
    show cInvalidateOpsMoves eR.st l2 1 [COperand.coMove (CPlace.mk 111 [])] = (l3, eR.st)
    simp only [cInvalidateOpsMoves, cInvalidateOpsMoves_nil, cInvalidateOpMoves_move_nil]
    rfl
  have hst866 : applyStore eR.st l3 (mapPPlace 1 (CPlace.mk 0 [])) (MVal.en 0 [MVal.prod []]) = some (Lfin, eR.st) :=
    applyStore_mapPPlace_nil eR.st l3 1 0 (MVal.en 0 [MVal.prod []])
  have h866 : EvalSpec (.inOne CAS_1758 (CEnv.mk l2 eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_assign (e := CEnv.mk l2 eR.st initUw 1 eR.nextFrame) hrv866 hinv866 hst866
  have h867 : EvalSpec (.inOne CAS_1759 (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_storageDead 1759 111 _
  -- 878: drop L17 (opt (some undef) -> skip)
  have hl17fin : lookupL Lfin (encSlot 1 17) = some (MVal.opt (some MVal.undef)) := by
    show lookupL (setLocal l3 (encSlot 1 0) (MVal.en 0 [MVal.prod []])) (encSlot 1 17) = _
    rw [lookupL_set_ne l3 (encSlot 1 0) (encSlot 1 17) (MVal.en 0 [MVal.prod []]) (by decide)]
    show lookupL (setLocal l2 (encSlot 1 111) MVal.undef) (encSlot 1 17) = _
    rw [lookupL_set_ne l2 (encSlot 1 111) (encSlot 1 17) MVal.undef (by decide)]
    show lookupL (setLocal l1 (encSlot 1 111) (MVal.prod [])) (encSlot 1 17) = _
    rw [lookupL_set_ne l1 (encSlot 1 111) (encSlot 1 17) (MVal.prod []) (by decide)]
    show lookupL (setLocal eR.locs (encSlot 1 106) (MVal.prod [])) (encSlot 1 17) = _
    rw [lookupL_set_ne eR.locs (encSlot 1 106) (encSlot 1 17) (MVal.prod []) (by decide)]
    exact heR_17
  have hrp878 : readPlace eR.st Lfin (mapPPlace 1 (CPlace.mk 17 [])) = some (MVal.opt (some MVal.undef)) := by
    rw [show mapPPlace 1 (CPlace.mk 17 []) = PPlace.mk (encSlot 1 17) [] from rfl, readPlace_nil']
    exact hl17fin
  have h878 : EvalSpec (.inOne CAS_1770 (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_drop_skip (dk := DropKind.dkOptVec) (e := CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)
      (v := MVal.opt (some MVal.undef)) rfl hrp878 rfl
  have h879 : EvalSpec (.inOne CAS_1771 (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) := evalSpec_storageDead 1771 17 _
  have h880 : EvalSpec (.inOne CAS_1772 (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) := evalSpec_storageDead 1772 13 _
  have h881 : EvalSpec (.inOne CAS_1773 (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) := evalSpec_storageDead 1773 11 _
  have h888 : EvalSpec (.inOne CAS_1780 (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) := evalSpec_storageDead 1780 3 _
  have h889 : EvalSpec (.inOne CAS_1781 (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) := evalSpec_storageDead 1781 2 _
  have h890 : EvalSpec (.inOne CAS_1782 (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame))
      (.cNext (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) := evalSpec_storageDead 1782 1 _
  have h891 : EvalSpec (.inOne CAS_1783 (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame))
      (.cRet (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_return 1783 (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)

  have htail : EvalSpec (.inStmts
      [CAS_1755, CAS_1756, CAS_1757, CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
      (CEnv.mk l1 eR.st initUw 1 eR.nextFrame)) (.cRet (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) :=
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
      e0) (.cRet (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_stmts_cons h862 htail
  have hall : EvalSpec (.inStmts [CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783] e0) (.cRet (CEnv.mk Lfin eR.st initUw 1 eR.nextFrame)) :=
    evalSpec_stmts_cons h716 (evalSpec_stmts_cons h717 (evalSpec_stmts_cons h719 (evalSpec_stmts_cons h720
      (evalSpec_stmts_cons h722 hrest))))
  exact hall


theorem orL_post_p_all0
    (locs0 : List (Nat × MVal)) (s0 : MState) (nf0 : Nat)
    (f0v f1v : MVal) (r1B l2B l2C l2L w0B w0C w0L : Nat)
    (h1 : lookupL locs0 (encSlot 1 1) = some (MVal.ptr (PRef.mk r1B [] false)))
    (h17 : lookupL locs0 (encSlot 1 17) = some (MVal.opt (some (vecValA l2B l2C l2L))))
    (hmem1 : lookupL s0.mem r1B = some (MVal.prod [f0v, f1v, MVal.opt (some (vecValA w0B w0C w0L))]))
    (hokT : heapAddrOk s0.live r1B = true)
    (hnf0 : 2 ≤ nf0)
    (hl2C_lt : l2C < 18446744073709551616) (hl2L_lt : l2L < 18446744073709551616) (hl2B_lt : l2B < 18446744073709551616)
    (hw0C_lt : w0C < 18446744073709551616) (hw0L_lt : w0L < 18446744073709551616)
    (hw0C0 : w0C ≠ 0)
    (hpilw : pairInLive s0.live w0B (w0C * 8) = true)
    (hr1_disjW : r1B < w0B ∨ w0B + 8 * w0C ≤ r1B)
    (hha1 : heapAddrOk (s0.live.filter (fun q => !(q.1 == w0B))) r1B = true)
    (halign : (BitVec.ofNat 64 l2B).toNat + 8 * l2L = (BitVec.ofNat 64 (l2B + 8 * (BitVec.ofNat 64 (BitVec.ofNat 64 l2L).toNat).toNat)).toNat)
    (hwords0 : ∀ k : Nat, k < l2L → (∃ ew : W, lookupL s0.mem ((BitVec.ofNat 64 l2B).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s0.live ((BitVec.ofNat 64 l2B).toNat + 8 * k) = true))
    (hl2C0 : l2C ≠ 0)
    (hpil2w : pairInLive (s0.live.filter (fun q => !(q.1 == w0B))) l2B (l2C * 8) = true)
  : ∃ eR : CEnv, eR.st = (MState.mk (uninitWordsFrom (l2B) ((l2C) * 8 / 8) ++ ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (w0B) ((w0C) * 8 / 8) ++ ((s0)).mem) (r1B) (MVal.prod [(f0v), (f1v), MVal.undef])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))).mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))))).mem) ((((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (w0B) ((w0C) * 8 / 8) ++ ((s0)).mem) (r1B) (MVal.prod [(f0v), (f1v), MVal.undef])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))).mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))))).live).filter (fun q => !(q.1 == (l2B)))) ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (w0B) ((w0C) * 8 / 8) ++ ((s0)).mem) (r1B) (MVal.prod [(f0v), (f1v), MVal.undef])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))).mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))))).nextPtr ((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (w0B) ((w0C) * 8 / 8) ++ ((s0)).mem) (r1B) (MVal.prod [(f0v), (f1v), MVal.undef])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))).mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))))).allocLog (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (w0B) ((w0C) * 8 / 8) ++ ((s0)).mem) (r1B) (MVal.prod [(f0v), (f1v), MVal.undef])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))).mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))))).freeLog ++ [((l2B), (l2C) * 8)])) ∧ eR.uw = initUw ∧ eR.frameId = 1 ∧ eR.nextFrame = nf0 + 1 + 2 * l2L ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA l2B l2C l2L)) (encSlot 1 108) (MVal.ptr (PRef.mk r1B [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA l2B l2C l2L)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts [CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
          (CEnv.mk locs0 s0 initUw 1 nf0))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod [])) (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef) (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame)) := by
  let V : MVal := vecValA l2B l2C l2L
  let P : MVal := MVal.ptr (PRef.mk r1B [] false)
  let l0' : List (Nat × MVal) := setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))
  let lA : List (Nat × MVal) := setLocal l0' (encSlot 1 107) V
  let lB : List (Nat × MVal) := setLocal lA (encSlot 1 108) P
  let lB' : List (Nat × MVal) := setLocal lB (encSlot 1 107) MVal.undef
  let lC : List (Nat × MVal) := setLocal lB' (encSlot 1 109) V
  let lD : List (Nat × MVal) := setLocal (setLocal lC (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef
  let cE : CEnv := CEnv.mk lD s0 initUw 1 nf0
  obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, hru⟩ :=
    ru_all0_some_lift_user cE hnf0 f0v f1v r1B l2B l2C l2L w0B w0C w0L hl2C_lt hl2L_lt hl2B_lt hw0C_lt hw0L_lt hmem1 hokT hw0C0 hpilw hr1_disjW hha1 halign hwords0 hl2C0 hpil2w
  have hD17 : lookupL lD (encSlot 1 17) = some (MVal.opt (some MVal.undef)) := by
    show lookupL (setLocal (setLocal lC (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 17) = _
    rw [lookupL_set_ne _ (encSlot 1 109) (encSlot 1 17) MVal.undef (by decide)]
    rw [lookupL_set_ne _ (encSlot 1 108) (encSlot 1 17) MVal.undef (by decide)]
    show lookupL (setLocal lB' (encSlot 1 109) V) (encSlot 1 17) = _
    rw [lookupL_set_ne lB' (encSlot 1 109) (encSlot 1 17) V (by decide)]
    show lookupL (setLocal lB (encSlot 1 107) MVal.undef) (encSlot 1 17) = _
    rw [lookupL_set_ne lB (encSlot 1 107) (encSlot 1 17) MVal.undef (by decide)]
    show lookupL (setLocal lA (encSlot 1 108) P) (encSlot 1 17) = _
    rw [lookupL_set_ne lA (encSlot 1 108) (encSlot 1 17) P (by decide)]
    show lookupL (setLocal l0' (encSlot 1 107) V) (encSlot 1 17) = _
    rw [lookupL_set_ne l0' (encSlot 1 107) (encSlot 1 17) V (by decide)]
    show lookupL (setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 17) = _
    exact lookupL_set_self locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))
  have hD107 : lookupL lD (encSlot 1 107) = some MVal.undef := by
    show lookupL (setLocal (setLocal lC (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 107) = _
    rw [lookupL_set_ne _ (encSlot 1 109) (encSlot 1 107) MVal.undef (by decide)]
    rw [lookupL_set_ne _ (encSlot 1 108) (encSlot 1 107) MVal.undef (by decide)]
    show lookupL (setLocal lB' (encSlot 1 109) V) (encSlot 1 107) = _
    rw [lookupL_set_ne lB' (encSlot 1 109) (encSlot 1 107) V (by decide)]
    show lookupL (setLocal lB (encSlot 1 107) MVal.undef) (encSlot 1 107) = _
    exact lookupL_set_self lB (encSlot 1 107) MVal.undef
  have heR_17 : lookupL eR.locs (encSlot 1 17) = some (MVal.opt (some MVal.undef)) := by
    rw [heR_locs 17 (by decide)]
    exact hD17
  have heR_107 : lookupL eR.locs (encSlot 1 107) = some MVal.undef := by
    rw [heR_locs 107 (by decide)]
    exact hD107
  have heval := orL_post_p_core locs0 s0 nf0 f0v f1v r1B l2B l2C l2L w0B w0C w0L h1 h17 hmem1 hokT
    eR heR_17 heR_107 hru
  exact ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, heval⟩


theorem orL_post_p_hasnz
    (locs0 : List (Nat × MVal)) (s0 : MState) (nf0 : Nat)
    (f0v f1v : MVal) (r1B l2B l2C l2L w0B w0C w0L : Nat)
    (h1 : lookupL locs0 (encSlot 1 1) = some (MVal.ptr (PRef.mk r1B [] false)))
    (h17 : lookupL locs0 (encSlot 1 17) = some (MVal.opt (some (vecValA l2B l2C l2L))))
    (hmem1 : lookupL s0.mem r1B = some (MVal.prod [f0v, f1v, MVal.opt (some (vecValA w0B w0C w0L))]))
    (hokT : heapAddrOk s0.live r1B = true)
    (hnf0 : 2 ≤ nf0)
    (hl2C_lt : l2C < 18446744073709551616) (hl2L_lt : l2L < 18446744073709551616) (hl2B_lt : l2B < 18446744073709551616)
    (hw0C_lt : w0C < 18446744073709551616) (hw0L_lt : w0L < 18446744073709551616)
    (hw0C0 : w0C ≠ 0)
    (hpilw : pairInLive s0.live w0B (w0C * 8) = true)
    (hr1_disjW : r1B < w0B ∨ w0B + 8 * w0C ≤ r1B)
    (hha1 : heapAddrOk (s0.live.filter (fun q => !(q.1 == w0B))) r1B = true)
    (j : Nat)
    (hltj : ((BitVec.ofNat 64 ((l2B)))).toNat + 8 * j < ((BitVec.ofNat 64 ((l2B) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 l2L)).toNat))).toNat))).toNat)
    (hpre0 : ∀ k : Nat, k < j → (∃ ew : W, lookupL s0.mem (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s0.live (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * k) = true))
    (hj0 : ∃ ew : W, lookupL s0.mem (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * j) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk s0.live (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * j) = true)
  : ∃ eR : CEnv, eR.st = (MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (w0B) ((w0C) * 8 / 8) ++ ((s0)).mem) (r1B) (MVal.prod [(f0v), (f1v), MVal.undef])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))).mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (l2B) [] (false))), (MVal.u ((BitVec.ofNat 64 l2C))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 l2L)))])))])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)])) ∧ eR.uw = initUw ∧ eR.frameId = 1 ∧ eR.nextFrame = nf0 + 2 * j + 3 ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA l2B l2C l2L)) (encSlot 1 108) (MVal.ptr (PRef.mk r1B [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA l2B l2C l2L)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts [CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
          (CEnv.mk locs0 s0 initUw 1 nf0))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod [])) (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef) (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame)) := by
  let V : MVal := vecValA l2B l2C l2L
  let P : MVal := MVal.ptr (PRef.mk r1B [] false)
  let l0' : List (Nat × MVal) := setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))
  let lA : List (Nat × MVal) := setLocal l0' (encSlot 1 107) V
  let lB : List (Nat × MVal) := setLocal lA (encSlot 1 108) P
  let lB' : List (Nat × MVal) := setLocal lB (encSlot 1 107) MVal.undef
  let lC : List (Nat × MVal) := setLocal lB' (encSlot 1 109) V
  let lD : List (Nat × MVal) := setLocal (setLocal lC (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef
  let cE : CEnv := CEnv.mk lD s0 initUw 1 nf0
  obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, hru⟩ :=
    ru_hasnz_some_lift_user cE hnf0 f0v f1v r1B l2B l2C l2L w0B w0C w0L hl2C_lt hl2L_lt hl2B_lt hw0C_lt hw0L_lt hmem1 hokT hw0C0 hpilw hr1_disjW hha1 j hltj hpre0 hj0
  have hD17 : lookupL lD (encSlot 1 17) = some (MVal.opt (some MVal.undef)) := by
    show lookupL (setLocal (setLocal lC (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 17) = _
    rw [lookupL_set_ne _ (encSlot 1 109) (encSlot 1 17) MVal.undef (by decide)]
    rw [lookupL_set_ne _ (encSlot 1 108) (encSlot 1 17) MVal.undef (by decide)]
    show lookupL (setLocal lB' (encSlot 1 109) V) (encSlot 1 17) = _
    rw [lookupL_set_ne lB' (encSlot 1 109) (encSlot 1 17) V (by decide)]
    show lookupL (setLocal lB (encSlot 1 107) MVal.undef) (encSlot 1 17) = _
    rw [lookupL_set_ne lB (encSlot 1 107) (encSlot 1 17) MVal.undef (by decide)]
    show lookupL (setLocal lA (encSlot 1 108) P) (encSlot 1 17) = _
    rw [lookupL_set_ne lA (encSlot 1 108) (encSlot 1 17) P (by decide)]
    show lookupL (setLocal l0' (encSlot 1 107) V) (encSlot 1 17) = _
    rw [lookupL_set_ne l0' (encSlot 1 107) (encSlot 1 17) V (by decide)]
    show lookupL (setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 17) = _
    exact lookupL_set_self locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))
  have hD107 : lookupL lD (encSlot 1 107) = some MVal.undef := by
    show lookupL (setLocal (setLocal lC (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 107) = _
    rw [lookupL_set_ne _ (encSlot 1 109) (encSlot 1 107) MVal.undef (by decide)]
    rw [lookupL_set_ne _ (encSlot 1 108) (encSlot 1 107) MVal.undef (by decide)]
    show lookupL (setLocal lB' (encSlot 1 109) V) (encSlot 1 107) = _
    rw [lookupL_set_ne lB' (encSlot 1 109) (encSlot 1 107) V (by decide)]
    show lookupL (setLocal lB (encSlot 1 107) MVal.undef) (encSlot 1 107) = _
    exact lookupL_set_self lB (encSlot 1 107) MVal.undef
  have heR_17 : lookupL eR.locs (encSlot 1 17) = some (MVal.opt (some MVal.undef)) := by
    rw [heR_locs 17 (by decide)]
    exact hD17
  have heR_107 : lookupL eR.locs (encSlot 1 107) = some MVal.undef := by
    rw [heR_locs 107 (by decide)]
    exact hD107
  have heval := orL_post_p_core locs0 s0 nf0 f0v f1v r1B l2B l2C l2L w0B w0C w0L h1 h17 hmem1 hokT
    eR heR_17 heR_107 hru
  exact ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, heval⟩

end MirAlloc
