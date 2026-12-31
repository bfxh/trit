import MirCharonSimAndPreM
import MirCharonSimPBase
import MirCharonSimOrPreLiftBb
import MirCharonSimAndPreLiftPBase

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 20000

namespace MirAlloc

theorem orL_readAtRef_field2_any_self {s : MState} {locs : List (Nat × MVal)} {bitLen oBase oCap oLen : Nat} {c : MVal}
    (hm : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, c])) :
    readAtRef s locs (PRef.mk T_SELF [PStep.field 2] false) = some c := by
  have hm' : lookupL s.mem 65536 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA oBase oCap oLen, c]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_SELF, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

theorem orL_readAtRef_field2_any_other {s : MState} {locs : List (Nat × MVal)} {bitLen o2Base o2Cap o2Len : Nat} {c : MVal}
    (hm : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, c])) :
    readAtRef s locs (PRef.mk T_OTHER [PStep.field 2] false) = some c := by
  have hm' : lookupL s.mem 131072 = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA o2Base o2Cap o2Len, c]) := hm
  simp only [readAtRef, PRef.localRoot, PRef.path, PRef.baseAddr, Bool.false_eq_true, reduceIte,
    heapAddrOk, HEAP_LO, T_OTHER, Nat.reduceLT, Bool.not_true]
  rw [hm']
  simp [readPurePath, getField, nthOpt]

end MirAlloc
