import MirCharonCSimExtraLemmas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem storeAtRef_local_nil {s : MState} {locs : List (Nat × MVal)} {r : PRef} {lv nv : MVal}
    (hlr : r.localRoot = true) (hpath : r.path = []) (hlu : lookupL locs r.baseAddr = some lv) :
    storeAtRef s locs r nv = some (setLocal locs r.baseAddr nv, s) := by
  simp [storeAtRef, hlr, hpath, hlu, updateMValPath]

-- Generic readPlace/cEvalRVal lemmas for symbolic frames: never let simp/unfold evaluate
-- `encSlot f k = encSlot f k` (that forces kernel Nat.decEq on f * 1048576 + k, which unfolds
-- Nat.mul 1048576 times and OOMs).  Instead: isolate the lookupL fact, rewrite it, then reduce.
theorem readPlace_nil' (s : MState) (locs : List (Nat × MVal)) (slot : Nat) :
    readPlace s locs (PPlace.mk slot []) = lookupL locs slot := by
  unfold readPlace
  cases h : lookupL locs slot with
  | none => rfl
  | some v0 => simp [goPlace]

theorem readPlace_field0' (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v : MVal)
    (h : lookupL locs slot = some (MVal.prod [v])) :
    readPlace s locs (PPlace.mk slot [PStep.field 0]) = some v := by
  unfold readPlace
  rw [h]
  simp [goPlace, getField, nthOpt]

theorem readPlace_deref' (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef) (v : MVal)
    (hlu : lookupL locs slot = some (MVal.ptr r)) (hr : readAtRef s locs r = some v) :
    readPlace s locs (PPlace.mk slot [PStep.deref]) = some v := by
  unfold readPlace
  rw [hlu]
  simp [goPlace, hr]

theorem readAtRef_heap_nil' {s : MState} {locs : List (Nat × MVal)} {r : PRef} {v : MVal}
    (hlr : r.localRoot = false) (hp : r.path = []) (hha : heapAddrOk s.live r.baseAddr = true)
    (hm : lookupL s.mem r.baseAddr = some v) : readAtRef s locs r = some v := by
  simp [readAtRef, hlr, hp, hha, hm, readPurePath]

theorem cEvalRVal_crUse_move' (s : MState) (locs : List (Nat × MVal)) (f : Nat) (p : CPlace) :
    cEvalRVal s locs f (CRValue.crUse (COperand.coMove p)) = readPlace s locs (mapPPlace f p) := by
  simp [cEvalRVal, mapRV, mapOperandRV, evalR]

theorem cEvalRVal_crUse_copy' (s : MState) (locs : List (Nat × MVal)) (f : Nat) (p : CPlace) :
    cEvalRVal s locs f (CRValue.crUse (COperand.coCopy p)) = readPlace s locs (mapPPlace f p) := by
  simp [cEvalRVal, mapRV, mapOperandRV, evalR]

theorem cEvalRVal_eq_zero' (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) {ew : W}
    (h : lookupL locs (encSlot f slot) = some (MVal.u ew)) :
    cEvalRVal s locs f
        (CRValue.crBinary CBOp.cbEq (COperand.coMove (CPlace.mk slot [])) (COperand.coConst (CConstVal.cIntC 0)))
      = some (MVal.b (ew.toNat == (BitVec.ofNat 64 0).toNat)) := by
  have hrv : mapRV f (CRValue.crBinary CBOp.cbEq (COperand.coMove (CPlace.mk slot [])) (COperand.coConst (CConstVal.cIntC 0)))
      = some (RV.bin BOp.eq (RV.readP (PPlace.mk (encSlot f slot) [])) (RV.constN 0)) := by
    simp [mapRV, mapOperandRV, mapBOp, mapPPlace, cStepsToPSteps]
  unfold cEvalRVal
  rw [hrv]
  simp only [evalR, readPlace_nil', h, evalBin]

theorem applyStore_local_field0 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v nv : MVal)
    (h : lookupL locs slot = some (MVal.prod [v])) :
    applyStore s locs (PPlace.mk slot [PStep.field 0]) nv = some (setLocal locs slot (MVal.prod [nv]), s) := by
  simp only [applyStore]
  rw [h]
  simp only [goWTarget, getField, nthOpt, wtAddStep, h, updateMValPath, setNth, List.nil_append]

theorem cInvalidateRvMoves_use_move_field0 (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (v : MVal)
    (h : lookupL locs (encSlot f slot) = some (MVal.prod [v])) :
    cInvalidateRvMoves s locs f (CRValue.crUse (COperand.coMove (CPlace.mk slot [CPStep.cField none 0])))
      = (setLocal locs (encSlot f slot) (MVal.prod [MVal.undef]), s) := by
  simp only [cInvalidateRvMoves, cInvalidateOpMoves, cInvalidatePlace, mapPPlace, cStepsToPSteps]
  rw [applyStore_local_field0 _ _ _ _ _ h]

def iterAll191IterRef : PRef := PRef.mk (encSlot 1 5) [] true

theorem iterAll191IterRef_root : iterAll191IterRef.localRoot = true := rfl
theorem iterAll191IterRef_path : iterAll191IterRef.path = [] := rfl
theorem iterAll191IterRef_base : iterAll191IterRef.baseAddr = (encSlot 1 5) := rfl

theorem closure191_user_spec (callerEnv : CEnv) (ea envAddr : Nat) (ew : W)
    (hmem_ea : lookupL (callerEnv.st).mem ea = some (MVal.u ew))
    (hha : heapAddrOk (callerEnv.st).live ea = true) :
    ∃ eR : CEnv, eR.st = callerEnv.st ∧ eR.uw = callerEnv.uw ∧ eR.frameId = callerEnv.frameId ∧ eR.nextFrame = callerEnv.nextFrame + 1 ∧
      (∀ k : Nat, (∀ sl : Nat, sl < 1048576 → k ≠ encSlot callerEnv.nextFrame sl) → lookupL eR.locs k = lookupL callerEnv.locs k) ∧
      EvalSpec (.inUserBody charonAst_did191 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv)
        (.cCallOk (MVal.b (ew.toNat == 0)) eR) := by
  have hblk : EvalSpec (.inStmts charonAst_did191.blk.stmts (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) ((CRes.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)))) := by
    have hbeq : charonAst_did191.blk.stmts = [CAS_2113, CAS_2114, CAS_2115, CAS_2116, CAS_2117, CAS_2118, CAS_2119, CAS_2120, CAS_2121, CAS_2122, CAS_2123, CAS_2124, CAS_2125, CAS_2126] := by rfl
    rw [hbeq]
    have h_c191u_2113 : EvalSpec (.inOne CAS_2113 (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_storageLive 2113 0 (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))
    have h_c191u_2114 : EvalSpec (.inOne CAS_2114 (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_storageLive 2114 3 (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))
    have hrv_c191u_2115 : cEvalRVal ((CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).st) ((CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).locs) callerEnv.nextFrame ((CRValue.crUse (COperand.coMove (CPlace.mk 2 [(CPStep.cField (none) 0)])))) = some ((MVal.ptr (PRef.mk (ea) [] (false)))) := by
      rw [cEvalRVal_crUse_move']
      have hlu : lookupL (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) = some (MVal.prod [MVal.ptr (PRef.mk (ea) [] (false))]) := by
        simp (disch := omega) [lookupL, setLocal, cBindSlotsFrom, encSlot]
      exact readPlace_field0' _ _ _ _ hlu
    have hinv_c191u_2115 : cInvalidateRvMoves ((CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).st) ((CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).locs) callerEnv.nextFrame ((CRValue.crUse (COperand.coMove (CPlace.mk 2 [(CPStep.cField (none) 0)])))) = ((setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])), callerEnv.st) := by
      have hlu : lookupL (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) = some (MVal.prod [MVal.ptr (PRef.mk (ea) [] (false))]) := by
        simp (disch := omega) [lookupL, setLocal, cBindSlotsFrom, encSlot]
      exact cInvalidateRvMoves_use_move_field0 _ _ _ _ _ hlu
    have hst_c191u_2115 : applyStore (callerEnv.st) ((setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef]))) (mapPPlace callerEnv.nextFrame ((CPlace.mk 3 []))) ((MVal.ptr (PRef.mk (ea) [] (false)))) = some ((setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))), callerEnv.st) := by simp (disch := omega) [mapPPlace, cStepsToPSteps, encSlot, applyStore_nil_steps, applyStore, goWTarget, wtAddStep, storeAtRef, updateMValPath, setNth, lookupL, setLocal, hmem_ea, hha, BitVec.toNat_ofNat, Nat.mod_eq_of_lt]
    have ha_c191u_2115 : EvalSpec (.inOne CAS_2115 (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_assign hrv_c191u_2115 hinv_c191u_2115 hst_c191u_2115
    have h_c191u_2116 : EvalSpec (.inOne CAS_2116 (CEnv.mk (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_storageLive 2116 4 (CEnv.mk (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))
    have hrv_c191u_2117 : cEvalRVal ((CEnv.mk (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).st) ((CEnv.mk (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).locs) callerEnv.nextFrame ((CRValue.crUse (COperand.coCopy (CPlace.mk 3 [CPStep.cDeref])))) = some ((MVal.u (ew))) := by
      rw [cEvalRVal_crUse_copy']
      have hlu : lookupL (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 3) = some (MVal.ptr (PRef.mk (ea) [] (false))) := by
        simp (disch := omega) [lookupL, setLocal, cBindSlotsFrom, encSlot]
      have hr : readAtRef callerEnv.st (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (PRef.mk (ea) [] (false)) = some (MVal.u (ew)) :=
        readAtRef_heap_nil' rfl rfl hha hmem_ea
      exact readPlace_deref' _ _ _ _ _ hlu hr
    have hinv_c191u_2117 : cInvalidateRvMoves ((CEnv.mk (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).st) ((CEnv.mk (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).locs) callerEnv.nextFrame ((CRValue.crUse (COperand.coCopy (CPlace.mk 3 [CPStep.cDeref])))) = ((setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))), callerEnv.st) := by simp (disch := omega) [cInvalidateRvMoves, cInvalidateOpMoves, cInvalidateOpsMoves, cInvalidatePlace, mapPPlace, cStepsToPSteps, encSlot, applyStore_nil_steps, applyStore, goWTarget, wtAddStep, storeAtRef, updateMValPath, setNth, lookupL, setLocal, cStepsToPSteps, cBindSlotsFrom, getField, projVariant, nthOpt, hmem_ea, hha, BitVec.toNat_ofNat, Nat.mod_eq_of_lt]
    have hst_c191u_2117 : applyStore (callerEnv.st) ((setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false))))) (mapPPlace callerEnv.nextFrame ((CPlace.mk 4 []))) ((MVal.u (ew))) = some ((setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))), callerEnv.st) := by simp (disch := omega) [mapPPlace, cStepsToPSteps, encSlot, applyStore_nil_steps, applyStore, goWTarget, wtAddStep, storeAtRef, updateMValPath, setNth, lookupL, setLocal, hmem_ea, hha, BitVec.toNat_ofNat, Nat.mod_eq_of_lt]
    have ha_c191u_2117 : EvalSpec (.inOne CAS_2117 (CEnv.mk (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_assign hrv_c191u_2117 hinv_c191u_2117 hst_c191u_2117
    have h_c191u_2118 : EvalSpec (.inOne CAS_2118 (CEnv.mk (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_storageLive 2118 5 (CEnv.mk (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))
    have hrv_c191u_2119 : cEvalRVal ((CEnv.mk (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).st) ((CEnv.mk (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).locs) callerEnv.nextFrame ((CRValue.crUse (COperand.coCopy (CPlace.mk 4 [])))) = some ((MVal.u (ew))) := by
      rw [cEvalRVal_crUse_copy']
      have hlu : lookupL (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 4) = some (MVal.u (ew)) := by
        simp (disch := omega) [lookupL, setLocal, cBindSlotsFrom, encSlot]
      exact (readPlace_nil' _ _ _).trans hlu
    have hinv_c191u_2119 : cInvalidateRvMoves ((CEnv.mk (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).st) ((CEnv.mk (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).locs) callerEnv.nextFrame ((CRValue.crUse (COperand.coCopy (CPlace.mk 4 [])))) = ((setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))), callerEnv.st) := by simp (disch := omega) [cInvalidateRvMoves, cInvalidateOpMoves, cInvalidateOpsMoves, cInvalidatePlace, mapPPlace, cStepsToPSteps, encSlot, applyStore_nil_steps, applyStore, goWTarget, wtAddStep, storeAtRef, updateMValPath, setNth, lookupL, setLocal, cStepsToPSteps, cBindSlotsFrom, getField, projVariant, nthOpt, hmem_ea, hha, BitVec.toNat_ofNat, Nat.mod_eq_of_lt]
    have hst_c191u_2119 : applyStore (callerEnv.st) ((setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew)))) (mapPPlace callerEnv.nextFrame ((CPlace.mk 5 []))) ((MVal.u (ew))) = some ((setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))), callerEnv.st) := by simp (disch := omega) [mapPPlace, cStepsToPSteps, encSlot, applyStore_nil_steps, applyStore, goWTarget, wtAddStep, storeAtRef, updateMValPath, setNth, lookupL, setLocal, hmem_ea, hha, BitVec.toNat_ofNat, Nat.mod_eq_of_lt]
    have ha_c191u_2119 : EvalSpec (.inOne CAS_2119 (CEnv.mk (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_assign hrv_c191u_2119 hinv_c191u_2119 hst_c191u_2119
    have hrv_c191u_2120 : cEvalRVal ((CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).st) ((CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).locs) callerEnv.nextFrame ((CRValue.crBinary CBOp.cbEq (COperand.coMove (CPlace.mk 5 [])) (COperand.coConst (CConstVal.cIntC 0)))) = some ((MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) := by
      have hlu : lookupL (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) = some (MVal.u (ew)) := by
        simp (disch := omega) [lookupL, setLocal, cBindSlotsFrom, encSlot]
      exact cEvalRVal_eq_zero' _ _ _ _ hlu
    have hinv_c191u_2120 : cInvalidateRvMoves ((CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).st) ((CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)).locs) callerEnv.nextFrame ((CRValue.crBinary CBOp.cbEq (COperand.coMove (CPlace.mk 5 [])) (COperand.coConst (CConstVal.cIntC 0)))) = ((setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef), callerEnv.st) := by simp (disch := omega) [cInvalidateRvMoves, cInvalidateOpMoves, cInvalidateOpsMoves, cInvalidatePlace, mapPPlace, cStepsToPSteps, encSlot, applyStore_nil_steps, applyStore, goWTarget, wtAddStep, storeAtRef, updateMValPath, setNth, lookupL, setLocal, cStepsToPSteps, cBindSlotsFrom, getField, projVariant, nthOpt, hmem_ea, hha, BitVec.toNat_ofNat, Nat.mod_eq_of_lt]
    have hst_c191u_2120 : applyStore (callerEnv.st) ((setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef)) (mapPPlace callerEnv.nextFrame ((CPlace.mk 0 []))) ((MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) = some ((setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))), callerEnv.st) := by simp (disch := omega) [mapPPlace, cStepsToPSteps, encSlot, applyStore_nil_steps, applyStore, goWTarget, wtAddStep, storeAtRef, updateMValPath, setNth, lookupL, setLocal, hmem_ea, hha, BitVec.toNat_ofNat, Nat.mod_eq_of_lt]
    have ha_c191u_2120 : EvalSpec (.inOne CAS_2120 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_assign hrv_c191u_2120 hinv_c191u_2120 hst_c191u_2120
    have h_c191u_2121 : EvalSpec (.inOne CAS_2121 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_storageDead 2121 5 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))
    have h_c191u_2122 : EvalSpec (.inOne CAS_2122 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_storageDead 2122 4 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))
    have h_c191u_2123 : EvalSpec (.inOne CAS_2123 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_storageDead 2123 3 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))
    have h_c191u_2124 : EvalSpec (.inOne CAS_2124 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_storageDead 2124 2 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))
    have h_c191u_2125 : EvalSpec (.inOne CAS_2125 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_storageDead 2125 1 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))
    have h_c191u_2126 : EvalSpec (.inOne CAS_2126 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) := evalSpec_return 2126 (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))
    exact (evalSpec_stmts_cons h_c191u_2113 (evalSpec_stmts_cons h_c191u_2114 (evalSpec_stmts_cons ha_c191u_2115 (evalSpec_stmts_cons h_c191u_2116 (evalSpec_stmts_cons ha_c191u_2117 (evalSpec_stmts_cons h_c191u_2118 (evalSpec_stmts_cons ha_c191u_2119 (evalSpec_stmts_cons ha_c191u_2120 (evalSpec_stmts_cons h_c191u_2121 (evalSpec_stmts_cons h_c191u_2122 (evalSpec_stmts_cons h_c191u_2123 (evalSpec_stmts_cons h_c191u_2124 (evalSpec_stmts_cons h_c191u_2125 (evalSpec_stmts_stop h_c191u_2126 (by intro e' h; cases h)))))))))))))))
  have hac : (charonAst_did191).argCount = ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]).length := by rfl
  have hret : lookupL ((setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat))))) (encSlot callerEnv.nextFrame 0) = some (MVal.b (ew.toNat == 0)) := by
    rw [lookupL_set_self]
    simp [BitVec.toNat_ofNat]
  refine ⟨{ callerEnv with locs := (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 ([(MVal.ptr (PRef.mk (envAddr) [] (true))), (MVal.prod [(MVal.ptr (PRef.mk (ea) [] (false)))])]) callerEnv.locs) (encSlot callerEnv.nextFrame 2) (MVal.prod [MVal.undef])) (encSlot callerEnv.nextFrame 3) (MVal.ptr (PRef.mk (ea) [] (false)))) (encSlot callerEnv.nextFrame 4) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) (MVal.u (ew))) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 0) (MVal.b (((ew).toNat == ((BitVec.ofNat 64 0)).toNat)))), st := callerEnv.st, nextFrame := (callerEnv.nextFrame + 1) }, rfl, rfl, rfl, rfl, ?_, ?_⟩
  · intro k hk
    have e0 : encSlot callerEnv.nextFrame 0 ≠ k := fun h => hk 0 (by omega) h.symm
    have e1 : encSlot callerEnv.nextFrame 1 ≠ k := fun h => hk 1 (by omega) h.symm
    have e2 : encSlot callerEnv.nextFrame 2 ≠ k := fun h => hk 2 (by omega) h.symm
    have e3 : encSlot callerEnv.nextFrame 3 ≠ k := fun h => hk 3 (by omega) h.symm
    have e4 : encSlot callerEnv.nextFrame 4 ≠ k := fun h => hk 4 (by omega) h.symm
    have e5 : encSlot callerEnv.nextFrame 5 ≠ k := fun h => hk 5 (by omega) h.symm
    simp [lookupL, setLocal, cBindSlotsFrom, e0, e1, e2, e3, e4, e5]
  · exact evalSpec_inUserBody_ret (b := charonAst_did191) (callerEnv := callerEnv) hac hblk hret

theorem iterAll191_all_true (n : Nat) :
    ∀ (curAddr endAddr nf : Nat) (locs : List (Nat × MVal)) (s : MState) (uw : UwState) (fr : Nat) (envV : MVal),
      curAddr + 8 * n = endAddr →
      2 ≤ nf →
      (∃ lv, lookupL locs iterAll191IterRef.baseAddr = some lv) →
      (∀ k : Nat, k < n → (∃ ew : W, lookupL s.mem (curAddr + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s.live (curAddr + 8 * k) = true)) →
      ∃ eF : CEnv, eF.st = s ∧ eF.uw = uw ∧
        (∀ sl : Nat, sl < 1048576 → sl ≠ 5 → lookupL eF.locs (encSlot 1 sl) = lookupL locs (encSlot 1 sl)) ∧
        EvalSpec (.inIterAll charonAst_did191 iterAll191IterRef envV curAddr endAddr (CEnv.mk locs s uw fr nf)) (.cCallOk (MVal.b true) eF) := by
  induction n with
  | zero =>
    intro curAddr endAddr nf locs s uw fr envV halign hnf hiter hwords
    have hge : endAddr ≤ curAddr := by omega
    have hsp := evalSpec_iterAll_done (cb := charonAst_did191) (iterR := iterAll191IterRef) (envV := envV) (curAddr := curAddr) (endAddr := endAddr) (e := CEnv.mk locs s uw fr nf) hge
    exact ⟨CEnv.mk locs s uw fr nf, rfl, rfl, (by intro sl hsl hsl5; rfl), hsp⟩
  | succ m ih =>
    intro curAddr endAddr nf locs s uw fr envV halign hnf hiter hwords
    have hlt : ¬ endAddr ≤ curAddr := by omega
    obtain ⟨ew0, hmem0, hew0, hha0⟩ := hwords 0 (by omega)
    have hcur0 : curAddr + 8 * 0 = curAddr := by omega
    rw [hcur0] at hmem0 hha0
    obtain ⟨lv0, hl0⟩ := hiter
    let e0 : CEnv := CEnv.mk locs s uw fr nf
    let callerE : CEnv := { e0 with locs := setLocal e0.locs (encSlot e0.nextFrame 1) envV, nextFrame := e0.nextFrame + 1 }
    obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_l, hus0⟩ := closure191_user_spec callerE curAddr (encSlot e0.nextFrame 1) ew0
      (by simpa [callerE, e0] using hmem0) (by simpa [callerE, e0] using hha0)
    have hb : (ew0.toNat == 0) = true := by simp [hew0]
    rw [hb] at hus0
    have hnf_eq : eR.nextFrame = nf + 2 := by rw [heR_nf] <;> simp [callerE, e0]
    have hst_eq : eR.st = s := by simpa [callerE, e0] using heR_st
    have hlu_caller : lookupL callerE.locs iterAll191IterRef.baseAddr = some lv0 := by
      change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot 1 5) = some lv0
      rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
      exact hl0
    have hlu_eR : lookupL eR.locs iterAll191IterRef.baseAddr = some lv0 := by
      rw [heR_l _ (by intro sl2 hsl2; simp [callerE, e0, iterAll191IterRef, encSlot] <;> omega)]
      exact hlu_caller
    have hstore : storeAtRef eR.st eR.locs iterAll191IterRef
        (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) =
        some (setLocal eR.locs iterAll191IterRef.baseAddr (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]), eR.st) := by
      exact storeAtRef_local_nil iterAll191IterRef_root iterAll191IterRef_path hlu_eR
    set l2s : List (Nat × MVal) := setLocal eR.locs iterAll191IterRef.baseAddr (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) with hl2s
    have hstore' : storeAtRef eR.st eR.locs iterAll191IterRef
        (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) =
        some (l2s, s) := by
      rw [← hst_eq]
      exact hstore
    have hiter_next : ∃ lv, lookupL l2s iterAll191IterRef.baseAddr = some lv := by
      rw [hl2s]
      exact ⟨_, lookupL_set_self _ _ _⟩
    have hwords_next : ∀ k : Nat, k < m → (∃ ew : W, lookupL s.mem (curAddr + 8 + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s.live (curAddr + 8 + 8 * k) = true) := by
      intro k hk
      have hkk := hwords (k + 1) (by omega)
      have heq : curAddr + 8 * (k + 1) = curAddr + 8 + 8 * k := by omega
      rw [heq] at hkk
      exact hkk
    have halign_next : (curAddr + 8) + 8 * m = endAddr := by omega
    have hen_next : ({ eR with locs := l2s, st := s }) = CEnv.mk l2s s uw fr (nf + 2) := by
      cases eR with | mk l ss u ff nn => simp_all <;> exact ⟨rfl, rfl⟩
    have hrest0 := ih (curAddr + 8) endAddr (nf + 2) l2s s uw fr envV halign_next (by omega) hiter_next hwords_next
    rw [← hen_next] at hrest0
    obtain ⟨eF, heF_st, heF_uw, heF_l, hsp_rest⟩ := hrest0
    have hstep : EvalSpec (.inIterAll charonAst_did191 iterAll191IterRef envV curAddr endAddr e0) (.cCallOk (MVal.b true) eF) := by
      apply evalSpec_iterAll_step_true (l2 := l2s) (s2 := s) (eR := eR) hlt ?_ hstore' hsp_rest
      simpa [callerE, e0] using hus0
    refine ⟨eF, heF_st, heF_uw, ?_, ?_⟩
    · intro sl hsl hsl5
      have h1 := heF_l sl hsl hsl5
      change lookupL eF.locs (encSlot 1 sl) = lookupL l2s (encSlot 1 sl) at h1
      have h2 : lookupL l2s (encSlot 1 sl) = lookupL locs (encSlot 1 sl) := by
        rw [hl2s]
        rw [lookupL_set_ne _ _ _ _ (by simp only [iterAll191IterRef, encSlot]; omega)]
        rw [heR_l (encSlot 1 sl) (by intro sl2 hsl2; simp [callerE, e0, encSlot] <;> omega)]
        change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot 1 sl) = lookupL locs (encSlot 1 sl)
        rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
      exact Eq.trans h1 h2
    · exact hstep

theorem iterAll191_not_all (j : Nat) :
    ∀ (curAddr endAddr nf : Nat) (locs : List (Nat × MVal)) (s : MState) (uw : UwState) (fr : Nat) (envV : MVal),
      curAddr + 8 * j < endAddr →
      2 ≤ nf →
      (∃ lv, lookupL locs iterAll191IterRef.baseAddr = some lv) →
      (∀ k : Nat, k < j → (∃ ew : W, lookupL s.mem (curAddr + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s.live (curAddr + 8 * k) = true)) →
      (∃ ew : W, lookupL s.mem (curAddr + 8 * j) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk s.live (curAddr + 8 * j) = true) →
      ∃ eF : CEnv, eF.st = s ∧ eF.uw = uw ∧
        (∀ sl : Nat, sl < 1048576 → sl ≠ 5 → lookupL eF.locs (encSlot 1 sl) = lookupL locs (encSlot 1 sl)) ∧
        EvalSpec (.inIterAll charonAst_did191 iterAll191IterRef envV curAddr endAddr (CEnv.mk locs s uw fr nf)) (.cCallOk (MVal.b false) eF) := by
  induction j with
  | zero =>
    intro curAddr endAddr nf locs s uw fr envV hlt_a hnf hiter hpre hj
    have hlt : ¬ endAddr ≤ curAddr := by omega
    obtain ⟨ew0, hmem0, hew0, hha0⟩ := hj
    have hcur0 : curAddr + 8 * 0 = curAddr := by omega
    rw [hcur0] at hmem0 hha0
    let e0 : CEnv := CEnv.mk locs s uw fr nf
    let callerE : CEnv := { e0 with locs := setLocal e0.locs (encSlot e0.nextFrame 1) envV, nextFrame := e0.nextFrame + 1 }
    obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_l, hus0⟩ := closure191_user_spec callerE curAddr (encSlot e0.nextFrame 1) ew0
      (by simpa [callerE, e0] using hmem0) (by simpa [callerE, e0] using hha0)
    have hb : (ew0.toNat == 0) = false := by simp [hew0]
    rw [hb] at hus0
    have hstep : EvalSpec (.inIterAll charonAst_did191 iterAll191IterRef envV curAddr endAddr e0) (.cCallOk (MVal.b false) eR) := by
      apply evalSpec_iterAll_step_false (eR := eR) hlt
      simpa [callerE, e0] using hus0
    refine ⟨eR, ?_, ?_, ?_, hstep⟩
    · simpa [callerE, e0] using heR_st
    · simpa [callerE, e0] using heR_uw
    · intro sl hsl hsl5
      rw [heR_l (encSlot 1 sl) (by intro sl2 hsl2; simp [callerE, e0, encSlot] <;> omega)]
      change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot 1 sl) = lookupL locs (encSlot 1 sl)
      rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
  | succ m ih =>
    intro curAddr endAddr nf locs s uw fr envV hlt_a hnf hiter hpre hj
    have hlt : ¬ endAddr ≤ curAddr := by omega
    obtain ⟨ew0, hmem0, hew0, hha0⟩ := hpre 0 (by omega)
    have hcur0 : curAddr + 8 * 0 = curAddr := by omega
    rw [hcur0] at hmem0 hha0
    obtain ⟨lv0, hl0⟩ := hiter
    let e0 : CEnv := CEnv.mk locs s uw fr nf
    let callerE : CEnv := { e0 with locs := setLocal e0.locs (encSlot e0.nextFrame 1) envV, nextFrame := e0.nextFrame + 1 }
    obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_l, hus0⟩ := closure191_user_spec callerE curAddr (encSlot e0.nextFrame 1) ew0
      (by simpa [callerE, e0] using hmem0) (by simpa [callerE, e0] using hha0)
    have hb : (ew0.toNat == 0) = true := by simp [hew0]
    rw [hb] at hus0
    have hnf_eq : eR.nextFrame = nf + 2 := by rw [heR_nf] <;> simp [callerE, e0]
    have hst_eq : eR.st = s := by simpa [callerE, e0] using heR_st
    have hlu_caller : lookupL callerE.locs iterAll191IterRef.baseAddr = some lv0 := by
      change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot 1 5) = some lv0
      rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
      exact hl0
    have hlu_eR : lookupL eR.locs iterAll191IterRef.baseAddr = some lv0 := by
      rw [heR_l _ (by intro sl2 hsl2; simp [callerE, e0, iterAll191IterRef, encSlot] <;> omega)]
      exact hlu_caller
    have hstore : storeAtRef eR.st eR.locs iterAll191IterRef
        (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) =
        some (setLocal eR.locs iterAll191IterRef.baseAddr (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]), eR.st) := by
      exact storeAtRef_local_nil iterAll191IterRef_root iterAll191IterRef_path hlu_eR
    set l2s : List (Nat × MVal) := setLocal eR.locs iterAll191IterRef.baseAddr (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) with hl2s
    have hstore' : storeAtRef eR.st eR.locs iterAll191IterRef
        (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) =
        some (l2s, s) := by
      rw [← hst_eq]
      exact hstore
    have hiter_next : ∃ lv, lookupL l2s iterAll191IterRef.baseAddr = some lv := by
      rw [hl2s]
      exact ⟨_, lookupL_set_self _ _ _⟩
    have hpre_next : ∀ k : Nat, k < m → (∃ ew : W, lookupL s.mem (curAddr + 8 + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s.live (curAddr + 8 + 8 * k) = true) := by
      intro k hk
      have hkk := hpre (k + 1) (by omega)
      have heq : curAddr + 8 * (k + 1) = curAddr + 8 + 8 * k := by omega
      rw [heq] at hkk
      exact hkk
    have hlt_next : (curAddr + 8) + 8 * m < endAddr := by omega
    have hj_next : (∃ ew : W, lookupL s.mem (curAddr + 8 + 8 * m) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk s.live (curAddr + 8 + 8 * m) = true) := by
      have h0 := hj
      have heq : curAddr + 8 * (m + 1) = curAddr + 8 + 8 * m := by omega
      rw [heq] at h0
      exact h0
    have hen_next : ({ eR with locs := l2s, st := s }) = CEnv.mk l2s s uw fr (nf + 2) := by
      cases eR with | mk l ss u ff nn => simp_all <;> exact ⟨rfl, rfl⟩
    have hrest0 := ih (curAddr + 8) endAddr (nf + 2) l2s s uw fr envV hlt_next (by omega) hiter_next hpre_next hj_next
    rw [← hen_next] at hrest0
    obtain ⟨eF, heF_st, heF_uw, heF_l, hsp_rest⟩ := hrest0
    have hstep : EvalSpec (.inIterAll charonAst_did191 iterAll191IterRef envV curAddr endAddr e0) (.cCallOk (MVal.b false) eF) := by
      apply evalSpec_iterAll_step_true (l2 := l2s) (s2 := s) (eR := eR) hlt ?_ hstore' hsp_rest
      simpa [callerE, e0] using hus0
    refine ⟨eF, heF_st, heF_uw, ?_, ?_⟩
    · intro sl hsl hsl5
      have h1 := heF_l sl hsl hsl5
      change lookupL eF.locs (encSlot 1 sl) = lookupL l2s (encSlot 1 sl) at h1
      have h2 : lookupL l2s (encSlot 1 sl) = lookupL locs (encSlot 1 sl) := by
        rw [hl2s]
        rw [lookupL_set_ne _ _ _ _ (by simp only [iterAll191IterRef, encSlot]; omega)]
        rw [heR_l (encSlot 1 sl) (by intro sl2 hsl2; simp [callerE, e0, encSlot] <;> omega)]
        change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot 1 sl) = lookupL locs (encSlot 1 sl)
        rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
      exact Eq.trans h1 h2
    · exact hstep

end MirAlloc
