import MirCharonSimLoopAux

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

-- ---------- addrOfPlace / crRef (nil place) ----------
theorem addrOfPlace_nil' (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v0 : MVal)
    (h : lookupL locs slot = some v0) (hnf : ∀ sb ln, v0 ≠ MVal.fat sb ln) :
    addrOfPlace s locs (PPlace.mk slot []) = some (MVal.ptr (PRef.mk slot [] true)) := by
  unfold addrOfPlace
  rw [h]
  simp only [goPlace]

theorem cEvalRVal_crRef_nil (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (rk : CRefKind)
    (v0 : MVal) (h : lookupL locs (encSlot f slot) = some v0)
    (hnf : ∀ sb ln, v0 ≠ MVal.fat sb ln) :
    cEvalRVal s locs f (CRValue.crRef (CPlace.mk slot []) rk) =
      some (MVal.ptr (PRef.mk (encSlot f slot) [] true)) := by
  rw [cEvalRVal_crRef']
  simp only [mapPPlace, cStepsToPSteps]
  exact addrOfPlace_nil' s locs (encSlot f slot) v0 h hnf

-- ---------- cScrTag for csDisc ----------
theorem cScrTag_csDisc_opt_none (s : MState) (locs : List (Nat × MVal)) (f slot : Nat)
    (h : lookupL locs (encSlot f slot) = some (MVal.opt none)) :
    cScrTag s locs f (CScrutinee.csDisc (CPlace.mk slot [])) = some 0 := by
  simp only [cScrTag, mapPPlace, cStepsToPSteps, evalR, readPlace_nil', h]
  simp [switchTagOf]

theorem cScrTag_csDisc_opt_some (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (x : MVal)
    (h : lookupL locs (encSlot f slot) = some (MVal.opt (some x))) :
    cScrTag s locs f (CScrutinee.csDisc (CPlace.mk slot [])) = some 1 := by
  simp only [cScrTag, mapPPlace, cStepsToPSteps, evalR, readPlace_nil', h]
  simp [switchTagOf]

theorem cScrTag_csDisc_en (s : MState) (locs : List (Nat × MVal)) (f slot t : Nat) (fs : List MVal)
    (h : lookupL locs (encSlot f slot) = some (MVal.en t fs))
    (ht : t < 18446744073709551616) :
    cScrTag s locs f (CScrutinee.csDisc (CPlace.mk slot [])) = some t := by
  simp only [cScrTag, mapPPlace, cStepsToPSteps, evalR, readPlace_nil', h]
  simp [switchTagOf, Nat.mod_eq_of_lt ht]

-- ---------- crNot ----------
theorem cEvalRVal_crNot_move_u (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (w : W)
    (h : lookupL locs (encSlot f slot) = some (MVal.u w)) :
    cEvalRVal s locs f (CRValue.crNot (COperand.coMove (CPlace.mk slot []))) = some (MVal.u (BitVec.not w)) := by
  simp only [cEvalRVal, mapRV, mapOperandRV, mapPPlace, cStepsToPSteps, evalR, readPlace_nil', h]

theorem cEvalRVal_crNot_copy_u (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (w : W)
    (h : lookupL locs (encSlot f slot) = some (MVal.u w)) :
    cEvalRVal s locs f (CRValue.crNot (COperand.coCopy (CPlace.mk slot []))) = some (MVal.u (BitVec.not w)) := by
  simp only [cEvalRVal, mapRV, mapOperandRV, mapPPlace, cStepsToPSteps, evalR, readPlace_nil', h]

-- ---------- crAggregate ----------
theorem cEvalRVal_crAggregate_tuple2 (s : MState) (locs : List (Nat × MVal)) (f : Nat)
    (a b : COperand) (v1 v2 : MVal)
    (h1 : cEvalOperand s locs f a = some v1) (h2 : cEvalOperand s locs f b = some v2) :
    cEvalRVal s locs f (CRValue.crAggregate 0 true (none : Option Nat) [a, b]) =
      some (MVal.prod [v1, v2]) := by
  simp [cEvalRVal, mapRV, cEvalOperands, cWrapAggregate, h1, h2]

theorem cEvalRVal_crAggregate_prod1 (s : MState) (locs : List (Nat × MVal)) (f adt : Nat)
    (a : COperand) (v1 : MVal) (h1 : cEvalOperand s locs f a = some v1) :
    cEvalRVal s locs f (CRValue.crAggregate adt false (none : Option Nat) [a]) =
      some (MVal.prod [v1]) := by
  simp [cEvalRVal, mapRV, cEvalOperands, cWrapAggregate, h1]

theorem cEvalRVal_crAggregate_opt_none (s : MState) (locs : List (Nat × MVal)) (f : Nat) :
    cEvalRVal s locs f (CRValue.crAggregate 5 false (some 0 : Option Nat) []) =
      some (MVal.opt none) := by
  simp [cEvalRVal, mapRV, cEvalOperands, cWrapAggregate]

theorem cEvalRVal_crAggregate_opt_some (s : MState) (locs : List (Nat × MVal)) (f : Nat)
    (a : COperand) (v : MVal) (h : cEvalOperand s locs f a = some v) :
    cEvalRVal s locs f (CRValue.crAggregate 5 false (some 1 : Option Nat) [a]) =
      some (MVal.opt (some v)) := by
  simp [cEvalRVal, mapRV, cEvalOperands, cWrapAggregate, h]

-- ---------- readPlace on non-nil places ----------
theorem readPlace_variant1_field0 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (x : MVal)
    (h : lookupL locs slot = some (MVal.opt (some x))) :
    readPlace s locs (PPlace.mk slot [PStep.variant 1, PStep.field 0]) = some x := by
  unfold readPlace
  rw [h]
  simp [goPlace, projVariant, getField, nthOpt]

theorem readPlace_deref_field0_prod3 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef)
    (a b c : MVal) (hl : lookupL locs slot = some (MVal.ptr r))
    (hr : readAtRef s locs r = some (MVal.prod [a, b, c])) :
    readPlace s locs (PPlace.mk slot [PStep.deref, PStep.field 0]) = some a := by
  unfold readPlace
  rw [hl]
  simp [goPlace, hr, getField, nthOpt]

theorem readPlace_deref_field1_prod3 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef)
    (a b c : MVal) (hl : lookupL locs slot = some (MVal.ptr r))
    (hr : readAtRef s locs r = some (MVal.prod [a, b, c])) :
    readPlace s locs (PPlace.mk slot [PStep.deref, PStep.field 1]) = some b := by
  unfold readPlace
  rw [hl]
  simp [goPlace, hr, getField, nthOpt]

theorem readPlace_deref_field2_prod3 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef)
    (a b c : MVal) (hl : lookupL locs slot = some (MVal.ptr r))
    (hr : readAtRef s locs r = some (MVal.prod [a, b, c])) :
    readPlace s locs (PPlace.mk slot [PStep.deref, PStep.field 2]) = some c := by
  unfold readPlace
  rw [hl]
  simp [goPlace, hr, getField, nthOpt]

-- ---------- addrOfPlace on deref.field ----------
theorem addrOfPlace_deref_field1 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef)
    (a b c : MVal) (hl : lookupL locs slot = some (MVal.ptr r))
    (hr : readAtRef s locs r = some (MVal.prod [a, b, c]))
    (hnf : ∀ sb ln, b ≠ MVal.fat sb ln) :
    addrOfPlace s locs (PPlace.mk slot [PStep.deref, PStep.field 1]) =
      some (MVal.ptr { r with path := r.path ++ [PStep.field 1] }) := by
  unfold addrOfPlace
  rw [hl]
  simp [goPlace, hr, getField, nthOpt, addPath]

-- ---------- applyStore on deref place ----------
theorem applyStore_deref (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef)
    (w : MVal) (hl : lookupL locs slot = some (MVal.ptr r))
    (hr : readAtRef s locs r = some w) (nv : MVal) :
    applyStore s locs (PPlace.mk slot [PStep.deref]) nv = storeAtRef s locs r nv := by
  simp only [applyStore]
  rw [hl]
  simp [goWTarget, hr]

-- ---------- cInvalidateRvMoves for crNot / crAggregate ----------
theorem cInvalidateRvMoves_not_move_nil (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) :
    cInvalidateRvMoves s locs f (CRValue.crNot (COperand.coMove (CPlace.mk slot []))) =
      (setLocal locs (encSlot f slot) MVal.undef, s) := by
  simp only [cInvalidateRvMoves, cInvalidateOpMoves_move_nil]

theorem cInvalidateRvMoves_agg2_move (s : MState) (locs : List (Nat × MVal)) (f adt : Nat)
    (ist : Bool) (vo : Option Nat) (slot1 slot2 : Nat) :
    cInvalidateRvMoves s locs f
      (CRValue.crAggregate adt ist vo [COperand.coMove (CPlace.mk slot1 []), COperand.coMove (CPlace.mk slot2 [])]) =
      (setLocal (setLocal locs (encSlot f slot1) MVal.undef) (encSlot f slot2) MVal.undef, s) := by
  simp only [cInvalidateRvMoves, cInvalidateOpsMoves, cInvalidateOpMoves_move_nil]

theorem cInvalidateRvMoves_agg1_move (s : MState) (locs : List (Nat × MVal)) (f adt : Nat)
    (ist : Bool) (vo : Option Nat) (slot1 : Nat) :
    cInvalidateRvMoves s locs f
      (CRValue.crAggregate adt ist vo [COperand.coMove (CPlace.mk slot1 [])]) =
      (setLocal locs (encSlot f slot1) MVal.undef, s) := by
  simp only [cInvalidateRvMoves, cInvalidateOpsMoves, cInvalidateOpMoves_move_nil]

end MirAlloc