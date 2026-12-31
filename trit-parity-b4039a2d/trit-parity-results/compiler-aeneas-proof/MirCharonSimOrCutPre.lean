import MirCharonSimT41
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


theorem andL_bv64_toNat (x : Nat) (hx : x < 18446744073709551616) : (BitVec.ofNat 64 x).toNat = x := by
  simp [BitVec.toNat_ofNat, Nat.mod_eq_of_lt hx]

theorem andL_readAtRef_field1_tri {s : MState} {locs : List (Nat × MVal)} {bitLen oBase oCap oLen : Nat}
    (hm : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, MVal.opt none])) :
    readAtRef s locs (PRef.mk T_SELF [PStep.field 1] false) = some (vecValA oBase oCap oLen) := by
  have hm' : lookupL s.mem 65536 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, MVal.opt none]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_SELF, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

theorem andL_readAtRef_field1_tri2 {s : MState} {locs : List (Nat × MVal)} {bitLen o2Base o2Cap o2Len : Nat}
    (hm : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, MVal.opt none])) :
    readAtRef s locs (PRef.mk T_OTHER [PStep.field 1] false) = some (vecValA o2Base o2Cap o2Len) := by
  have hm' : lookupL s.mem 131072 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_OTHER, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

theorem andL_addrOfPlace_deref_field2 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef)
    (a b c : MVal) (hl : lookupL locs slot = some (MVal.ptr r))
    (hr : readAtRef s locs r = some (MVal.prod [a, b, c]))
    (hnf : ∀ sb ln, c ≠ MVal.fat sb ln) :
    addrOfPlace s locs (PPlace.mk slot [PStep.deref, PStep.field 2]) =
      some (MVal.ptr { r with path := r.path ++ [PStep.field 2] }) := by
  unfold addrOfPlace
  rw [hl]
  simp [goPlace, hr, getField, nthOpt, addPath]

theorem andL_readAtRef_field2_tri {s : MState} {locs : List (Nat × MVal)} {bitLen oBase oCap oLen : Nat}
    (hm : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, MVal.opt none])) :
    readAtRef s locs (PRef.mk T_SELF [PStep.field 2] false) = some (MVal.opt none) := by
  have hm' : lookupL s.mem 65536 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, MVal.opt none]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_SELF, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

theorem andL_readAtRef_field2_tri2 {s : MState} {locs : List (Nat × MVal)} {bitLen o2Base o2Cap o2Len : Nat}
    (hm : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, MVal.opt none])) :
    readAtRef s locs (PRef.mk T_OTHER [PStep.field 2] false) = some (MVal.opt none) := by
  have hm' : lookupL s.mem 131072 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_OTHER, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

theorem andL_readAtRef_addr_nil {s : MState} {locs : List (Nat × MVal)} {addr : Nat} {v : MVal}
    (hok : heapAddrOk s.live addr = true) (hm : lookupL s.mem addr = some v) :
    readAtRef s locs (PRef.mk addr [] false) = some v := by
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    hok, Bool.not_true]
  rw [hm]
  simp [readPurePath]

theorem storeAtRef_heap_nil' {s : MState} {locs : List (Nat × MVal)} {r : PRef} {v nv : MVal}
    (hlr : r.localRoot = false) (hp : r.path = []) (hha : heapAddrOk s.live r.baseAddr = true)
    (hm : lookupL s.mem r.baseAddr = some v) :
    storeAtRef s locs r nv = some (locs, { s with mem := setLocal s.mem r.baseAddr nv }) := by
  simp [storeAtRef, hlr, hp, hha, hm, updateMValPath]

theorem andL_cScrTag_csDisc_deref_opt_none (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) (r : PRef)
    (hl : lookupL locs (encSlot f slot) = some (MVal.ptr r))
    (hlr : r.localRoot = true) (hp : r.path = [])
    (hv : lookupL locs r.baseAddr = some (MVal.opt none)) :
    cScrTag s locs f (CScrutinee.csDisc (CPlace.mk slot [CPStep.cDeref])) = some 0 := by
  have hv' : readAtRef s locs r = some (MVal.opt none) := by
    simp [readAtRef, hlr, hp, hv, readPurePath]
  simp [cScrTag, mapPPlace, cStepsToPSteps, evalR, readPlace, goPlace, hl, hv', switchTagOf]

theorem andL_readPlace_field0_prod2 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (a b : MVal)
    (h : lookupL locs slot = some (MVal.prod [a, b])) :
    readPlace s locs (PPlace.mk slot [PStep.field 0]) = some a := by
  unfold readPlace
  rw [h]
  simp [goPlace, getField, nthOpt]

theorem andL_readPlace_field1_prod2 (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (a b : MVal)
    (h : lookupL locs slot = some (MVal.prod [a, b])) :
    readPlace s locs (PPlace.mk slot [PStep.field 1]) = some b := by
  unfold readPlace
  rw [h]
  simp [goPlace, getField, nthOpt]

end MirAlloc
