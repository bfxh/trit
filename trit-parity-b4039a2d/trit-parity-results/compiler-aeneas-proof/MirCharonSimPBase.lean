import MirCharonSimT42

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
-- p-branch (option Some) base lemmas for the did12 loop body.
-- ============================================================

-- ---------- readAtRef at T_SELF/T_OTHER field 1 (third component arbitrary) ----------

theorem andL_readAtRef_field1_any_self {s : MState} {locs : List (Nat × MVal)}
    {bitLen oBase oCap oLen : Nat} {c : MVal}
    (hm : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, c])) :
    readAtRef s locs (PRef.mk T_SELF [PStep.field 1] false) = some (vecValA oBase oCap oLen) := by
  have hm' : lookupL s.mem 65536 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, c]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_SELF, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

theorem andL_readAtRef_field1_any_other {s : MState} {locs : List (Nat × MVal)}
    {bitLen o2Base o2Cap o2Len : Nat} {c : MVal}
    (hm : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, c])) :
    readAtRef s locs (PRef.mk T_OTHER [PStep.field 1] false) = some (vecValA o2Base o2Cap o2Len) := by
  have hm' : lookupL s.mem 131072 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, c]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_OTHER, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

-- ---------- readAtRef at T_SELF/T_OTHER field 2 when the option is Some ----------

theorem andL_readAtRef_field2_some_self {s : MState} {locs : List (Nat × MVal)}
    {bitLen oBase oCap oLen : Nat} {vv : MVal}
    (hm : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, MVal.opt (some vv)])) :
    readAtRef s locs (PRef.mk T_SELF [PStep.field 2] false) = some (MVal.opt (some vv)) := by
  have hm' : lookupL s.mem 65536 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, MVal.opt (some vv)]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_SELF, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

theorem andL_readAtRef_field2_some_other {s : MState} {locs : List (Nat × MVal)}
    {bitLen o2Base o2Cap o2Len : Nat} {vv : MVal}
    (hm : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some vv)])) :
    readAtRef s locs (PRef.mk T_OTHER [PStep.field 2] false) = some (MVal.opt (some vv)) := by
  have hm' : lookupL s.mem 131072 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some vv)]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_OTHER, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

-- ---------- readAtRef at T_SELF/T_OTHER path [field 2, variant 1, field 0] ----------

theorem andL_readAtRef_field2_v1f0_self {s : MState} {locs : List (Nat × MVal)}
    {bitLen oBase oCap oLen : Nat} {vv : MVal}
    (hm : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, MVal.opt (some vv)])) :
    readAtRef s locs (PRef.mk T_SELF [PStep.field 2, PStep.variant 1, PStep.field 0] false) = some vv := by
  have hm' : lookupL s.mem 65536 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, MVal.opt (some vv)]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_SELF, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt, projVariant]

theorem andL_readAtRef_field2_v1f0_other {s : MState} {locs : List (Nat × MVal)}
    {bitLen o2Base o2Cap o2Len : Nat} {vv : MVal}
    (hm : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some vv)])) :
    readAtRef s locs (PRef.mk T_OTHER [PStep.field 2, PStep.variant 1, PStep.field 0] false) = some vv := by
  have hm' : lookupL s.mem 131072 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some vv)]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_OTHER, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt, projVariant]

-- ---------- local [variant 1, field 0] read / store ----------

theorem andL_readAtRef_local_v1f0 {s : MState} {locs : List (Nat × MVal)} {slot : Nat} {x : MVal}
    (h : lookupL locs slot = some (MVal.opt (some x))) :
    readAtRef s locs (PRef.mk slot [PStep.variant 1, PStep.field 0] true) = some x := by
  simp [readAtRef, h, readPurePath, projVariant, getField, nthOpt]

theorem andL_storeAtRef_local_v1f0 {s : MState} {locs : List (Nat × MVal)} {slot : Nat} {x nv : MVal}
    (h : lookupL locs slot = some (MVal.opt (some x))) :
    storeAtRef s locs (PRef.mk slot [PStep.variant 1, PStep.field 0] true) nv
      = some (setLocal locs slot (MVal.opt (some nv)), s) := by
  simp [storeAtRef, h, updateMValPath, setNth, nthOpt]

-- ---------- readPlace for prod-1 field 0 ----------

theorem andL_readPlace_field0_prod1 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (x : MVal)
    (h : lookupL locs slot = some (MVal.prod [x])) :
    readPlace s locs (PPlace.mk slot [PStep.field 0]) = some x := by
  unfold readPlace
  rw [h]
  simp [goPlace, getField, nthOpt]

-- ---------- applyStore for prod-1 field 0 ----------

theorem andL_applyStore_field0_prod1 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (x nv : MVal)
    (h : lookupL locs slot = some (MVal.prod [x])) :
    applyStore s locs (PPlace.mk slot [PStep.field 0]) nv = some (setLocal locs slot (MVal.prod [nv]), s) := by
  simp only [applyStore]
  rw [h]
  simp only [goWTarget, getField, nthOpt, wtAddStep, h, updateMValPath, setNth, List.nil_append]

-- ---------- readPlace for prod-1 [field 0, deref] (copy through env-held ref) ----------

theorem andL_readPlace_field0_deref_prod1 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef) (v : MVal)
    (h : lookupL locs slot = some (MVal.prod [MVal.ptr r])) (hr : readAtRef s locs r = some v) :
    readPlace s locs (PPlace.mk slot [PStep.field 0, PStep.deref]) = some v := by
  unfold readPlace
  rw [h]
  simp [goPlace, getField, nthOpt, hr]

-- ---------- invalidation of a move out of prod-1 field 0 ----------

theorem andL_cInvalidateOpMoves_move_field0_prod1 (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (x : MVal)
    (h : lookupL locs (encSlot f slot) = some (MVal.prod [x])) :
    cInvalidateOpMoves s locs f (COperand.coMove (CPlace.mk slot [(CPStep.cField none 0)])) =
      (setLocal locs (encSlot f slot) (MVal.prod [MVal.undef]), s) := by
  simp only [cInvalidateOpMoves, cInvalidatePlace, mapPPlace, cStepsToPSteps]
  rw [andL_applyStore_field0_prod1 _ _ _ _ _ h]

-- ---------- addrOfPlace for [deref, variant 1, field 0] on a local opt-some slot ----------

theorem andL_addrOfPlace_deref_v1f0' (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef) (x : MVal)
    (hl : lookupL locs slot = some (MVal.ptr r)) (hlr : r.localRoot = true) (hp : r.path = [])
    (hv : lookupL locs r.baseAddr = some (MVal.opt (some x)))
    (hnf : ∀ sb ln, x ≠ MVal.fat sb ln) :
    addrOfPlace s locs (PPlace.mk slot [PStep.deref, PStep.variant 1, PStep.field 0]) =
      some (MVal.ptr { r with path := r.path ++ [PStep.variant 1, PStep.field 0] }) := by
  unfold addrOfPlace
  rw [hl]
  simp [goPlace, readAtRef, hlr, hp, hv, readPurePath, projVariant, getField, nthOpt, addPath]

-- ---------- cScrTag on *(&slot) when the local holds opt (some x) ----------

theorem andL_cScrTag_csDisc_deref_opt_some (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (r : PRef) (x : MVal)
    (hl : lookupL locs (encSlot f slot) = some (MVal.ptr r))
    (hlr : r.localRoot = true) (hp : r.path = [])
    (hv : lookupL locs r.baseAddr = some (MVal.opt (some x))) :
    cScrTag s locs f (CScrutinee.csDisc (CPlace.mk slot [CPStep.cDeref])) = some 1 := by
  have hv' : readAtRef s locs r = some (MVal.opt (some x)) := by
    simp [readAtRef, hlr, hp, hv, readPurePath]
  simp [cScrTag, mapPPlace, cStepsToPSteps, evalR, readPlace, goPlace, hl, hv', switchTagOf]

-- ---------- symbolic-frame setLocal lookup strips (simp-friendly) ----------

theorem lookupL_set_ne_self (locs : List (Nat × MVal)) (f a b : Nat) (v : MVal) (h : a ≠ b) :
    lookupL (setLocal locs (encSlot f a) v) (encSlot f b) = lookupL locs (encSlot f b) := by
  apply lookupL_set_ne; simp only [encSlot]; omega

theorem lookupL_set_ne_frame1 (locs : List (Nat × MVal)) (f : Nat) (hnf : 2 ≤ f) (k : Nat) (v : MVal) :
    lookupL (setLocal locs (encSlot f k) v) (encSlot 1 30) = lookupL locs (encSlot 1 30) := by
  apply lookupL_set_ne; simp only [encSlot]; omega

-- ---------- cross-frame disequality for the frame-1 slot 30 seen from a closure frame ----------

theorem encSlot_self_ne_1_30 (f : Nat) (hnf : 2 ≤ f) (k : Nat) : encSlot f k ≠ encSlot 1 30 := by
  intro h; simp only [encSlot] at h; omega

theorem encSlot_1_30_ne_self (f : Nat) (hnf : 2 ≤ f) (k : Nat) : encSlot 1 30 ≠ encSlot f k := by
  intro h; simp only [encSlot] at h; omega

-- ---------- Vec::push fast path (len < cap) ----------

theorem cModelVecPush_ok {e : CEnv} {r : PRef} {elem vv : MVal} {base cap len : Nat}
    {l1 : List (Nat × MVal)} {s1 : MState} {l2 : List (Nat × MVal)} {s2 : MState}
    (hr : readAtRef e.st e.locs r = some vv)
    (hvp : cVecParts vv = some (base, cap, len))
    (hlt : len < cap)
    (hst1 : storeAtRef e.st e.locs (PRef.mk (base + 8 * len) [] false) elem = some (l1, s1))
    (hst2 : storeAtRef s1 l1 r (vecValA base cap (len + 1)) = some (l2, s2)) :
    cModelVecPush [MVal.ptr r, elem] e = CRes.cCallOk (MVal.prod []) { e with locs := l2, st := s2 } := by
  simp [cModelVecPush, hr, hvp, hlt, hst1, hst2]

theorem andL_inModelCall_vecPush (sid : Nat) (e : CEnv) (r : PRef) (elem vv : MVal) (base cap len : Nat)
    (l1 : List (Nat × MVal)) (s1 : MState) (l2 : List (Nat × MVal)) (s2 : MState)
    (hr : readAtRef e.st e.locs r = some vv)
    (hvp : cVecParts vv = some (base, cap, len))
    (hlt : len < cap)
    (hst1 : storeAtRef e.st e.locs (PRef.mk (base + 8 * len) [] false) elem = some (l1, s1))
    (hst2 : storeAtRef s1 l1 r (vecValA base cap (len + 1)) = some (l2, s2)) :
    EvalSpec (.inModelCall sid 38 [MVal.ptr r, elem] e)
      (.cCallOk (MVal.prod []) { e with locs := l2, st := s2 }) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 38 = some CFunModel.cmVecPush := rfl
  simp only [cEvalStep, hm]
  exact cModelVecPush_ok hr hvp hlt hst1 hst2

end MirAlloc