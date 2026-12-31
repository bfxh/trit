import MirCharonSimT40

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

-- ---------- readAtRef local helper ----------
theorem readAtRef_local_nil (s : MState) (locs : List (Nat × MVal)) (r : PRef) (v : MVal)
    (hlr : r.localRoot = true) (hp : r.path = []) (h : lookupL locs r.baseAddr = some v) :
    readAtRef s locs r = some v := by
  simp [readAtRef, readPurePath, hlr, hp, h]

-- ---------- Range::next (funId 31, cmRangeNext) ----------
theorem andL_inModelCall_rangeNext_some (sid : Nat) (e : CEnv) (r : PRef) (sN eN : Nat)
    (l2 : List (Nat × MVal)) (s2 : MState)
    (hsN : sN < 18446744073709551616) (heN : eN < 18446744073709551616)
    (hr : readAtRef e.st e.locs r = some (MVal.prod [MVal.u (BitVec.ofNat 64 sN), MVal.u (BitVec.ofNat 64 eN)]))
    (hlt : sN < eN)
    (hst : storeAtRef e.st e.locs r (MVal.prod [MVal.u (BitVec.ofNat 64 (sN + 1)), MVal.u (BitVec.ofNat 64 eN)]) = some (l2, s2)) :
    EvalSpec (.inModelCall sid 31 [MVal.ptr r] e)
      (.cCallOk (MVal.opt (some (MVal.u (BitVec.ofNat 64 sN)))) { e with locs := l2, st := s2 }) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 31 = some CFunModel.cmRangeNext := rfl
  simp only [cEvalStep, hm]
  exact cModelRangeNext_lt hsN heN hr hlt hst

theorem andL_inModelCall_rangeNext_none (sid : Nat) (e : CEnv) (r : PRef) (sN eN : Nat)
    (hsN : sN < 18446744073709551616) (heN : eN < 18446744073709551616)
    (hr : readAtRef e.st e.locs r = some (MVal.prod [MVal.u (BitVec.ofNat 64 sN), MVal.u (BitVec.ofNat 64 eN)]))
    (hge : eN ≤ sN) :
    EvalSpec (.inModelCall sid 31 [MVal.ptr r] e) (.cCallOk (MVal.opt none) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 31 = some CFunModel.cmRangeNext := rfl
  simp only [cEvalStep, hm]
  exact cModelRangeNext_ge hsN heN hr hge

-- ---------- Vec::index / index_mut (funId 32 / 37, cModelIndex) ----------
theorem andL_inModelCall_vecIndex (sid : Nat) (e : CEnv) (r : PRef) (iw : W) (vv : MVal)
    (base cap len idx : Nat)
    (hread : readAtRef e.st e.locs r = some vv)
    (hparts : cVecParts vv = some (base, cap, len))
    (hiw : iw.toNat = idx) (hlt : idx < len) :
    EvalSpec (.inModelCall sid 32 [MVal.ptr r, MVal.u iw] e)
      (.cCallOk (MVal.ptr (PRef.mk (base + 8 * idx) [] false)) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 32 = some CFunModel.cmVecIndex := rfl
  simp only [cEvalStep, hm]
  exact cModelIndex_ok hread hparts hiw hlt

theorem andL_inModelCall_vecIndexMut (sid : Nat) (e : CEnv) (r : PRef) (iw : W) (vv : MVal)
    (base cap len idx : Nat)
    (hread : readAtRef e.st e.locs r = some vv)
    (hparts : cVecParts vv = some (base, cap, len))
    (hiw : iw.toNat = idx) (hlt : idx < len) :
    EvalSpec (.inModelCall sid 37 [MVal.ptr r, MVal.u iw] e)
      (.cCallOk (MVal.ptr (PRef.mk (base + 8 * idx) [] false)) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 37 = some CFunModel.cmVecIndexMut := rfl
  simp only [cEvalStep, hm]
  exact cModelIndex_ok hread hparts hiw hlt

-- ---------- Option::as_ref (funId 33, cmOptionAsRef) ----------
theorem andL_inModelCall_optionAsRef_none (sid : Nat) (e : CEnv) (r : PRef)
    (hread : readAtRef e.st e.locs r = some (MVal.opt none)) :
    EvalSpec (.inModelCall sid 33 [MVal.ptr r] e) (.cCallOk (MVal.opt none) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 33 = some CFunModel.cmOptionAsRef := rfl
  simp only [cEvalStep, hm]
  exact cModelOptionAsRef_none hread

theorem andL_inModelCall_optionAsRef_some (sid : Nat) (e : CEnv) (r : PRef) (inner : MVal)
    (hread : readAtRef e.st e.locs r = some (MVal.opt (some inner))) :
    EvalSpec (.inModelCall sid 33 [MVal.ptr r] e)
      (.cCallOk (MVal.opt (some (MVal.ptr { r with path := r.path ++ [PStep.variant 1, PStep.field 0] }))) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 33 = some CFunModel.cmOptionAsRef := rfl
  simp only [cEvalStep, hm]
  exact cModelOptionAsRef_some hread

end MirAlloc