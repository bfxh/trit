import MirAllocAndLoopMem
import MirAllocPChain

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem bv64_add_ofNat_eq (a b : Nat) : BitVec.ofNat 64 a + BitVec.ofNat 64 b = BitVec.ofNat 64 (a + b) := by
  exact (BitVec.ofNat_add a b).symm

theorem bv64_div64_ofNat (x : Nat) (hx : x < 18446744073709551616) :
    (BitVec.ofNat 64 x / (64#64 : BitVec 64)) = BitVec.ofNat 64 (x / 64) := by
  exact bv64_udiv_64 x hx

theorem bv64_toNat_64lit : (64#64 : BitVec 64).toNat = 64 := by decide
theorem bv64_toNat_0lit : (0#64 : BitVec 64).toNat = 0 := by decide

end MirAlloc
