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
theorem lookupL_cBindSlotsFrom_two_tmp (f : Nat) (v1 v2 : MVal) (locs : List (Nat × MVal)) :
    lookupL (cBindSlotsFrom f 1 [v1, v2] locs) (encSlot f 2) = some v2 := by
  have h : cBindSlotsFrom f 1 [v1, v2] locs = setLocal (setLocal locs (encSlot f 1) v1) (encSlot f 2) v2 := rfl
  rw [h, lookupL_set_self]

theorem addrOfPlace_setLocal_prod_tmp (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (xs : List MVal) :
    addrOfPlace s (setLocal locs slot (MVal.prod xs)) (PPlace.mk slot []) =
      some (MVal.ptr (PRef.mk slot [] true)) := by
  unfold addrOfPlace goPlace
  rw [lookupL_set_self]

theorem addrOfPlace_cBindSlotsFrom_two_prod_tmp (s : MState) (locs : List (Nat × MVal)) (f : Nat) (v1 : MVal) (xs : List MVal) :
    addrOfPlace s (cBindSlotsFrom f 1 [v1, MVal.prod xs] locs) (PPlace.mk (encSlot f 2) []) =
      some (MVal.ptr (PRef.mk (encSlot f 2) [] true)) := by
  have hloc : cBindSlotsFrom f 1 [v1, MVal.prod xs] locs =
      setLocal (setLocal locs (encSlot f 1) v1) (encSlot f 2) (MVal.prod xs) := rfl
  rw [hloc]
  exact addrOfPlace_setLocal_prod_tmp s (setLocal locs (encSlot f 1) v1) (encSlot f 2) xs

theorem cEvalRVal_crRef_setLocal_prod_tmp (s : MState) (locs : List (Nat × MVal)) (f k : Nat) (xs : List MVal) :
    cEvalRVal s (setLocal locs (encSlot f k) (MVal.prod xs)) f
      (CRValue.crRef (CPlace.mk k []) CRefKind.crShared) =
    some (MVal.ptr (PRef.mk (encSlot f k) [] true)) := by
  exact (cEvalRVal_crRef' s (setLocal locs (encSlot f k) (MVal.prod xs)) f (CPlace.mk k []) CRefKind.crShared).trans
    (addrOfPlace_setLocal_prod_tmp s locs (encSlot f k) xs)

theorem cEvalRVal_crRef_slot2_prod_tmp (s : MState) (locs : List (Nat × MVal)) (f : Nat) (v1 : MVal) (xs : List MVal) :
    cEvalRVal s (cBindSlotsFrom f 1 [v1, MVal.prod xs] locs) f
      (CRValue.crRef (CPlace.mk 2 []) CRefKind.crShared) =
    some (MVal.ptr (PRef.mk (encSlot f 2) [] true)) := by
  have hloc : cBindSlotsFrom f 1 [v1, MVal.prod xs] locs =
      setLocal (setLocal locs (encSlot f 1) v1) (encSlot f 2) (MVal.prod xs) := rfl
  rw [hloc]
  exact cEvalRVal_crRef_setLocal_prod_tmp s (setLocal locs (encSlot f 1) v1) f 2 xs

theorem cInvalidateRvMoves_crRef_tmp (s : MState) (locs : List (Nat × MVal)) (f : Nat) (p : CPlace) (rk : CRefKind) :
    cInvalidateRvMoves s locs f (CRValue.crRef p rk) = (locs, s) := by
  rfl

theorem readPlace_setLocal_self_gen_tmp (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v : MVal) :
    readPlace s (setLocal locs slot v) (PPlace.mk slot []) = some v := by
  unfold readPlace goPlace
  rw [lookupL_set_self]

theorem readPlace_setLocal_self_tmp (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (v : MVal) :
    readPlace s (setLocal locs (encSlot f slot) v) (PPlace.mk (encSlot f slot) []) = some v := by
  exact readPlace_setLocal_self_gen_tmp s locs (encSlot f slot) v

theorem cEvalOperand_coMove_setLocal_tmp (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (v : MVal) :
    cEvalOperand s (setLocal locs (encSlot f slot) v) f (COperand.coMove (CPlace.mk slot [])) = some v := by
  exact readPlace_setLocal_self_tmp s locs f slot v

theorem cEvalOperands_one_setLocal_tmp (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (v : MVal) :
    cEvalOperands s (setLocal locs (encSlot f slot) v) f [COperand.coMove (CPlace.mk slot [])] = some [v] := by
  apply cEvalOperands_cons1
  exact cEvalOperand_coMove_setLocal_tmp s locs f slot v


theorem lookupL_setLocal_other_encSlot (locs : List (Nat × MVal)) (f k j : Nat) (v : MVal) (h : k ≠ j) :
    lookupL (setLocal locs (encSlot f k) v) (encSlot f j) = lookupL locs (encSlot f j) := by
  apply lookupL_set_ne
  intro he
  exact h ((encSlot_eq_iff f k j).mp he)

theorem lookupL_slot2_nested_setLocal8_tmp (locs : List (Nat × MVal)) (f : Nat) (v1 v2 ptrV : MVal) :
    lookupL (setLocal (setLocal (cBindSlotsFrom f 1 [v1, v2] locs) (encSlot f 8) ptrV) (encSlot f 8) MVal.undef) (encSlot f 2) = some v2 := by
  rw [lookupL_setLocal_other_encSlot _ f 8 2 _ (by omega),
      lookupL_setLocal_other_encSlot _ f 8 2 _ (by omega)]
  exact lookupL_cBindSlotsFrom_two_tmp f v1 v2 locs

theorem readAtRef_localRoot_nil_tmp (s : MState) (locs : List (Nat × MVal)) (addr : Nat) (v : MVal)
    (h : lookupL locs addr = some v) :
    readAtRef s locs (PRef.mk addr [] true) = some v := by
  simp [readAtRef, h, readPurePath]

theorem cVecParts_prod_vec_tmp (p : PRef) (cw lw : W) (m : MVal) :
    cVecParts (MVal.prod [MVal.prod [MVal.prod [MVal.ptr p, MVal.u cw, MVal.prod []], m], MVal.u lw]) =
      some (p.baseAddr, cw.toNat, lw.toNat) := by
  rfl

theorem cModelVecDeref_slot2_prod_var_tmp (e : CEnv) (f base cap : Nat) (lw : W) (m : MVal)
    (hlook : lookupL e.locs (encSlot f 2) =
      some (MVal.prod [MVal.prod [MVal.prod [MVal.ptr (PRef.mk base [] false), MVal.u (BitVec.ofNat 64 cap), MVal.prod []], m], MVal.u lw])) :
    cModelVecDeref [MVal.ptr (PRef.mk (encSlot f 2) [] true)] e =
      CRes.cCallOk (MVal.fat base (BitVec.ofNat 64 lw.toNat)) e := by
  unfold cModelVecDeref
  dsimp only
  rw [readAtRef_localRoot_nil_tmp e.st e.locs (encSlot f 2) _ hlook]
  dsimp only
  rw [cVecParts_prod_vec_tmp]

theorem evalSpec_inModelCall_vecDeref_slot2_tmp (sid : Nat) (e : CEnv) (f base cap : Nat) (lw : W) (m : MVal)
    (hlook : lookupL e.locs (encSlot f 2) =
      some (MVal.prod [MVal.prod [MVal.prod [MVal.ptr (PRef.mk base [] false), MVal.u (BitVec.ofNat 64 cap), MVal.prod []], m], MVal.u lw])) :
    EvalSpec (.inModelCall sid 149 [MVal.ptr (PRef.mk (encSlot f 2) [] true)] e)
      (CRes.cCallOk (MVal.fat base (BitVec.ofNat 64 lw.toNat)) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  simp only [cEvalStep, cCallModelMap]
  exact cModelVecDeref_slot2_prod_var_tmp e f base cap lw m hlook

theorem lookupL_slot7_nested_setLocal8_tmp (locs : List (Nat × MVal)) (f : Nat) (v1 v2 ptrV : MVal) (base len : Nat) :
    lookupL (setLocal (setLocal (setLocal (cBindSlotsFrom f 1 [v1, v2] locs) (encSlot f 8) ptrV) (encSlot f 8) MVal.undef) (encSlot f 7) (MVal.fat base len)) (encSlot f 7) = some (MVal.fat base len) := by
  exact lookupL_set_self _ _ _

theorem cEvalRVal_crRef_deref_slot_tmp (s : MState) (locs : List (Nat × MVal)) (f slot base len : Nat)
    (h : lookupL locs (encSlot f slot) = some (MVal.fat base len)) :
    cEvalRVal s locs f (CRValue.crRef (CPlace.mk slot [CPStep.cDeref]) CRefKind.crShared) =
      some (MVal.fat base len) := by
  simp only [cEvalRVal, mapRV, mapPPlace, cStepsToPSteps, evalR, addrOfPlace, goPlace, h]

theorem cEvalRVal_crRef_slot_prod_ptr_tmp (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (xs : List MVal) (rk : CRefKind)
    (h : lookupL locs (encSlot f slot) = some (MVal.prod xs)) :
    cEvalRVal s locs f (CRValue.crRef (CPlace.mk slot []) rk) =
      some (MVal.ptr (PRef.mk (encSlot f slot) [] true)) := by
  simp only [cEvalRVal, mapRV, mapPPlace, cStepsToPSteps, evalR, addrOfPlace, goPlace, h]

theorem readPlace_setLocal_nested_gen_tmp (s : MState) (locs : List (Nat × MVal)) (k1 k2 : Nat) (v1 v2 : MVal) (h : k1 ≠ k2) :
    readPlace s (setLocal (setLocal locs k1 v1) k2 v2) (PPlace.mk k1 []) = some v1 := by
  unfold readPlace goPlace
  rw [lookupL_set_ne _ k2 k1 v2 (Ne.symm h), lookupL_set_self]

theorem readPlace_setLocal_nested_encSlot_tmp (s : MState) (locs : List (Nat × MVal)) (f slot1 slot2 : Nat) (v1 v2 : MVal) (h : slot1 ≠ slot2) :
    readPlace s (setLocal (setLocal locs (encSlot f slot1) v1) (encSlot f slot2) v2) (PPlace.mk (encSlot f slot1) []) = some v1 := by
  apply readPlace_setLocal_nested_gen_tmp
  intro he
  exact h ((encSlot_eq_iff f slot1 slot2).mp he)

theorem cEvalOperand_coMove_nested_setLocal_tmp (s : MState) (locs : List (Nat × MVal)) (f slot1 slot2 : Nat)
    (v1 v2 : MVal) (h : slot1 ≠ slot2) :
    cEvalOperand s (setLocal (setLocal locs (encSlot f slot1) v1) (encSlot f slot2) v2) f
      (COperand.coMove (CPlace.mk slot1 [])) = some v1 := by
  unfold cEvalOperand mapPPlace cStepsToPSteps
  dsimp only
  exact readPlace_setLocal_nested_encSlot_tmp s locs f slot1 slot2 v1 v2 h

theorem cEvalOperands_two_setLocal_tmp (s : MState) (locs : List (Nat × MVal)) (f slot1 slot2 : Nat)
    (v1 v2 : MVal) (h : slot1 ≠ slot2) :
    cEvalOperands s (setLocal (setLocal locs (encSlot f slot1) v1) (encSlot f slot2) v2) f
      [COperand.coMove (CPlace.mk slot1 []), COperand.coMove (CPlace.mk slot2 [])] = some [v1, v2] := by
  apply cEvalOperands_cons2
  · exact cEvalOperand_coMove_nested_setLocal_tmp s locs f slot1 slot2 v1 v2 h
  · exact cEvalOperand_coMove_setLocal_tmp s (setLocal locs (encSlot f slot1) v1) f slot2 v2

theorem readPlace_deref_field_heap_tmp (s : MState) (locs : List (Nat × MVal)) (f slot addr idx : Nat)
    (xs : List MVal) (v : MVal)
    (hslot : lookupL locs (encSlot f slot) = some (MVal.ptr (PRef.mk addr [] false)))
    (hok : heapAddrOk s.live addr = true)
    (hmem : lookupL s.mem addr = some (MVal.prod xs))
    (hfield : getField (MVal.prod xs) idx = some v) :
    readPlace s locs (PPlace.mk (encSlot f slot) [PStep.deref, PStep.field idx]) = some v := by
  simp only [readPlace, goPlace, readAtRef, readPurePath, hslot, hmem, hok, hfield,
    Bool.not_true, Bool.false_eq_true, ↓reduceIte]

theorem readPlace_nil_encSlot_tmp (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) :
    readPlace s locs (PPlace.mk (encSlot f slot) []) = lookupL locs (encSlot f slot) := by
  simp [readPlace, goPlace, lookupL]
  cases lookupL locs (encSlot f slot) <;> rfl
theorem cEvalRVal_crUse_slot_tmp (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (v : MVal)
    (h : lookupL locs (encSlot f slot) = some v) :
    cEvalRVal s locs f (CRValue.crUse (COperand.coMove (CPlace.mk slot []))) = some v := by
  rw [cEvalRVal_crUse_move']
  change readPlace s locs (PPlace.mk (encSlot f slot) []) = some v
  rw [readPlace_nil_encSlot_tmp]
  exact h

theorem applyStore_mapPPlace_deref_field_tmp (s : MState) (locs : List (Nat × MVal))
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

theorem doDrop_dkVec_tmp (s : MState) (locs locs' : List (Nat × MVal)) (p : PPlace) (v : MVal)
    (pcap : Nat × Nat) (s1 s2 : MState)
    (hrp : readPlace s locs p = some v)
    (hcap : vecPtrCap v = some pcap)
    (hfree : freeVecVal s v = some s1)
    (hstd : applyStore s1 locs p MVal.undef = some (locs', s2)) :
    doDrop s locs DropKind.dkVec p = DropRes.dOk locs' s2 := by
  simp only [doDrop, hrp, hcap, hfree, hstd]

theorem cEvalRVal_crAggregate_opt_some_tmp (s : MState) (locs : List (Nat × MVal)) (f : Nat)
    (a : COperand) (v : MVal) (h : cEvalOperand s locs f a = some v) :
    cEvalRVal s locs f (CRValue.crAggregate 5 false (some 1 : Option Nat) [a]) =
      some (MVal.opt (some v)) := by
  simp [cEvalRVal, mapRV, cEvalOperands, cWrapAggregate, h]
theorem cEvalOperand_coMove_lookup_tmp (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (v : MVal)
    (h : lookupL locs (encSlot f slot) = some v) :
    cEvalOperand s locs f (COperand.coMove (CPlace.mk slot [])) = some v := by
  change readPlace s locs (PPlace.mk (encSlot f slot) []) = some v
  rw [readPlace_nil_encSlot_tmp]
  exact h


end MirAlloc
