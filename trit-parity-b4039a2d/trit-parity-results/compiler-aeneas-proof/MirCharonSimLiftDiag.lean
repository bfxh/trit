import MirCharonCSimIterAll
import MirCharonCSimIterAllLift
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

theorem cEvalOperands_cons2 (s : MState) (locs : List (Nat × MVal)) (frameId : Nat)
    (v1 v2 : MVal) (op1 op2 : COperand)
    (h1 : cEvalOperand s locs frameId op1 = some v1)
    (h2 : cEvalOperand s locs frameId op2 = some v2) :
    cEvalOperands s locs frameId [op1, op2] = some [v1, v2] := by
  simp only [cEvalOperands]
  rw [h1, h2]

theorem cEvalOperands_cons1 (s : MState) (locs : List (Nat × MVal)) (frameId : Nat)
    (v : MVal) (op : COperand)
    (h : cEvalOperand s locs frameId op = some v) :
    cEvalOperands s locs frameId [op] = some [v] := by
  simp only [cEvalOperands]
  rw [h]


theorem addrOfPlace_nil_diag (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v0 : MVal)
    (h : lookupL locs slot = some v0) (hnf : ∀ sb ln, v0 ≠ MVal.fat sb ln) :
    addrOfPlace s locs (PPlace.mk slot []) = some (MVal.ptr (PRef.mk slot [] true)) := by
  unfold addrOfPlace
  rw [h]
  simp only [goPlace]

theorem cEvalRVal_crRef_nil_diag (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (rk : CRefKind)
    {v0 : MVal} (h : lookupL locs (encSlot f slot) = some v0)
    (hnf : ∀ sb ln, v0 ≠ MVal.fat sb ln) :
    cEvalRVal s locs f (CRValue.crRef (CPlace.mk slot []) rk) =
      some (MVal.ptr (PRef.mk (encSlot f slot) [] true)) := by
  rw [cEvalRVal_crRef']
  simp only [mapPPlace, cStepsToPSteps]
  exact addrOfPlace_nil_diag s locs (encSlot f slot) v0 h hnf

theorem cEvalOperand_coMove_nil_diag (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (v : MVal)
    (h : lookupL locs (encSlot f slot) = some v) :
    cEvalOperand s locs f (COperand.coMove (CPlace.mk slot [])) = some v := by
  simp only [cEvalOperand, readPlace_mapPPlace_nil, h]

theorem cEvalOperands_one_diag (s : MState) (locs : List (Nat × MVal)) (f : Nat) (op : COperand) (v : MVal)
    (h : cEvalOperand s locs f op = some v) : cEvalOperands s locs f [op] = some [v] := by
  simp [cEvalOperands, h]

theorem cEvalRVal_crAggregate_opt_some_diag (s : MState) (locs : List (Nat × MVal)) (f : Nat)
    (a : COperand) (v : MVal) (h : cEvalOperand s locs f a = some v) :
    cEvalRVal s locs f (CRValue.crAggregate 5 false (some 1 : Option Nat) [a]) =
      some (MVal.opt (some v)) := by
  simp [cEvalRVal, mapRV, cEvalOperands, cWrapAggregate, h]

theorem readAtRef_local_nil_diag (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v : MVal)
    (h : lookupL locs slot = some v) :
    readAtRef s locs (PRef.mk slot [] true) = some v := by
  simp [readAtRef, readPurePath, h]

theorem evalSpec_inModelCall_vecDeref_diag (sid : Nat) (e : CEnv) (r : PRef) (vv : MVal)
    (base cap len : Nat) (hread : readAtRef e.st e.locs r = some vv)
    (hvp : cVecParts vv = some (base, cap, len)) :
    EvalSpec (.inModelCall sid 149 [MVal.ptr r] e)
      (.cCallOk (MVal.fat base (BitVec.ofNat 64 len)) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  simp [cEvalStep, cCallModelMap, cModelVecDeref_ok hread hvp]

theorem addrOfPlace_fat_deref_diag (s : MState) (locs : List (Nat × MVal)) (slot sb : Nat) (ln : BitVec 64)
    (h : lookupL locs slot = some (MVal.fat sb ln)) :
    addrOfPlace s locs (PPlace.mk slot [PStep.deref]) = some (MVal.fat sb ln) := by
  unfold addrOfPlace
  rw [h]
  simp only [goPlace]

theorem applyStore_mapPPlace_deref_field_diag (s : MState) (locs : List (Nat × MVal))
    (f slot idx : Nat) {r : PRef} {obj obj' newVal : MVal}
    (hlu : lookupL locs (encSlot f slot) = some (MVal.ptr r))
    (hlr : r.localRoot = false) (hp : r.path = [])
    (hha : heapAddrOk s.live r.baseAddr = true)
    (hmem : lookupL s.mem r.baseAddr = some obj)
    (hget : ∃ fv, getField obj idx = some fv)
    (hupd : updateMValPath obj [PStep.field idx] newVal = some obj') :
    applyStore s locs (mapPPlace f (CPlace.mk slot [CPStep.cDeref, CPStep.cField none idx])) newVal =
      some (locs, { s with mem := setLocal s.mem r.baseAddr obj' }) := by
  obtain ⟨fv, hfv⟩ := hget
  have hr : readAtRef s locs r = some obj := readAtRef_heap_nil' hlr hp hha hmem
  unfold mapPPlace
  simp only [cStepsToPSteps]
  unfold applyStore
  simp only [hlu, goWTarget, hr, hfv, wtAddStep, hupd]
  simp [storeAtRef, hlr, hp, hha, hmem, hupd]

theorem readPlace_mapPPlace_deref_field_diag (s : MState) (locs : List (Nat × MVal)) (f slot idx : Nat)
    {r : PRef} {memVal v : MVal}
    (hlu : lookupL locs (encSlot f slot) = some (MVal.ptr r))
    (hr : readAtRef s locs r = some memVal)
    (hf : getField memVal idx = some v) :
    readPlace s locs (mapPPlace f (CPlace.mk slot [CPStep.cDeref, CPStep.cField none idx])) = some v := by
  simp [mapPPlace, cStepsToPSteps, readPlace, goPlace, hlu, hr, hf]

theorem cEvalRVal_crRef_deref_fat_diag (s : MState) (locs : List (Nat × MVal)) (f slot sb : Nat) (ln : BitVec 64)
    (rk : CRefKind) (h : lookupL locs (encSlot f slot) = some (MVal.fat sb ln)) :
    cEvalRVal s locs f (CRValue.crRef (CPlace.mk slot [CPStep.cDeref]) rk) =
      some (MVal.fat sb ln) := by
  rw [cEvalRVal_crRef']
  simp only [mapPPlace, cStepsToPSteps]
  exact addrOfPlace_fat_deref_diag s locs (encSlot f slot) sb ln h

theorem evalSpec_inModelCall_sliceIter_diag (sid : Nat) (e : CEnv) (base : Nat) (len : BitVec 64) :
    EvalSpec (.inModelCall sid 150 [MVal.fat base len] e)
      (.cCallOk (MVal.prod [MVal.u (BitVec.ofNat 64 base),
        MVal.u (BitVec.ofNat 64 (base + 8 * len.toNat))]) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  simp [cEvalStep, cCallModelMap, cModelSliceIter]

theorem cEvalOperands_two_diag (s : MState) (locs : List (Nat × MVal)) (f : Nat) (op1 op2 : COperand) (v1 v2 : MVal)
    (h1 : cEvalOperand s locs f op1 = some v1) (h2 : cEvalOperand s locs f op2 = some v2) :
    cEvalOperands s locs f [op1, op2] = some [v1, v2] := by
  simp [cEvalOperands, h1, h2]

theorem cInvalidateOpsMoves_two_moves_nil_diag (s : MState) (locs : List (Nat × MVal)) (f slot1 slot2 : Nat) :
    cInvalidateOpsMoves s locs f [COperand.coMove (CPlace.mk slot1 []), COperand.coMove (CPlace.mk slot2 [])] =
      (setLocal (setLocal locs (encSlot f slot1) MVal.undef) (encSlot f slot2) MVal.undef, s) := by
  simp [cInvalidateOpsMoves_cons_move_nil, cInvalidateOpsMoves_nil]

theorem cInvalidateOpsMoves_one_move_nil_diag (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) :
    cInvalidateOpsMoves s locs f [COperand.coMove (CPlace.mk slot [])] =
      (setLocal locs (encSlot f slot) MVal.undef, s) := by
  simp only [cInvalidateOpsMoves_cons_move_nil, cInvalidateOpsMoves_nil]

theorem cInvalidateRvMoves_crUse_coMove_nil_diag (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) :
    cInvalidateRvMoves s locs f (CRValue.crUse (COperand.coMove (CPlace.mk slot []))) =
      (setLocal locs (encSlot f slot) MVal.undef, s) := by
  simp only [cInvalidateRvMoves, cInvalidateOpMoves, cInvalidatePlace, mapPPlace, cStepsToPSteps]
  simp [applyStore, goWTarget, wtAddStep, storeAtRef, lookupL_set_self]

theorem doDrop_vec_diag (s : MState) (locs locs' : List (Nat × MVal)) (p : PPlace) (v : MVal) (s1 s2 : MState)
    (hrp : readPlace s locs p = some v)
    (hfree : freeVecVal s v = some s1)
    (hstd : applyStore s1 locs p MVal.undef = some (locs', s2)) :
    doDrop s locs DropKind.dkVec p = .dOk locs' s2 := by
  cases hc : vecPtrCap v with
  | none => simp [freeVecVal, hc] at hfree
  | some bc =>
      unfold doDrop
      rw [hrp]
      simp only [hc, hfree, hstd]

theorem doDrop_optVec_diag (s : MState) (locs locs' : List (Nat × MVal)) (p : PPlace) (tv : MVal) (s1 s2 : MState)
    (hrp : readPlace s locs p = some (MVal.opt (some tv)))
    (hfree : freeVecVal s tv = some s1)
    (hstd : applyStore s1 locs p MVal.undef = some (locs', s2)) :
    doDrop s locs DropKind.dkOptVec p = .dOk locs' s2 := by
  cases hc : vecPtrCap tv with
  | none => simp [freeVecVal, hc] at hfree
  | some bc =>
      unfold doDrop
      rw [hrp]
      simp only [hc, hfree, hstd]

theorem lookupL_uninitWordsFrom_append_disj (cur n k : Nat) (mem : List (Nat × MVal)) (h : k < cur ∨ cur + 8 * n ≤ k) :
    lookupL (uninitWordsFrom cur n ++ mem) k = lookupL mem k := by
  rcases h with h | h
  · exact lookupL_uninitWordsFrom_append_below cur n k mem h
  · exact lookupL_uninitWordsFrom_append_above cur n k mem h

end MirAlloc
