import MirCharonSimAndPreM
import MirCharonSimPBase
import MirCharonSimAndPreLiftBb

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 20000

namespace MirAlloc

theorem andL_readAtRef_field2_any_self {s : MState} {locs : List (Nat × MVal)} {bitLen oBase oCap oLen : Nat} {c : MVal}
    (hm : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, c])) :
    readAtRef s locs (PRef.mk T_SELF [PStep.field 2] false) = some c := by
  have hm' : lookupL s.mem 65536 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, c]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_SELF, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

theorem andL_readAtRef_field2_any_other {s : MState} {locs : List (Nat × MVal)} {bitLen o2Base o2Cap o2Len : Nat} {c : MVal}
    (hm : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, c])) :
    readAtRef s locs (PRef.mk T_OTHER [PStep.field 2] false) = some c := by
  have hm' : lookupL s.mem 131072 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, c]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_OTHER, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

theorem andPreAlloc_mem_T_SELF (s : MState) (cap : Nat) (h : T_SELF < alignUp s.nextPtr 8) :
    lookupL (andPreAlloc s cap).mem T_SELF = lookupL s.mem T_SELF :=
  andPreAlloc_mem_lt s cap T_SELF h

theorem andPreAlloc_mem_T_OTHER (s : MState) (cap : Nat) (h : T_OTHER < alignUp s.nextPtr 8) :
    lookupL (andPreAlloc s cap).mem T_OTHER = lookupL s.mem T_OTHER :=
  andPreAlloc_mem_lt s cap T_OTHER h

def andPreDid25nzEnv (e : CEnv) (bitLen : Nat) : CEnv :=
  { e with
    locs := (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom e.nextFrame 1 [MVal.u (BitVec.ofNat 64 bitLen)] e.locs) (encSlot e.nextFrame 3) (MVal.u ((BitVec.ofNat 64 bitLen)))) (encSlot e.nextFrame 3) MVal.undef) (encSlot e.nextFrame 2) (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) (encSlot e.nextFrame 4) (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) (encSlot e.nextFrame 6) (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) (encSlot e.nextFrame 6) MVal.undef) (encSlot e.nextFrame 5) (MVal.u ((BitVec.shiftLeft ((BitVec.ofNat 64 1)) ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat)))) (encSlot e.nextFrame 7) (MVal.u ((((BitVec.shiftLeft ((BitVec.ofNat 64 1)) ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat)) - ((BitVec.ofNat 64 1)))))) (encSlot e.nextFrame 7) MVal.undef) (encSlot e.nextFrame 0) (MVal.u ((((BitVec.shiftLeft ((BitVec.ofNat 64 1)) ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat)) - ((BitVec.ofNat 64 1)))))),
    nextFrame := e.nextFrame + 1 }

end MirAlloc
