import MirAllocCheck

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def oobDropList (u1 u2 : Option (List W)) : List Nat :=
  if bothBinB u1 u2 then [] else [11]

theorem oobDropList_none_none : oobDropList none none = [] := rfl

theorem oobDropList_some_none (ws1 : List W) : oobDropList (some ws1) none = [11] := rfl

theorem oobDropList_none_some (ws2 : List W) : oobDropList none (some ws2) = [11] := rfl

theorem oobDropList_some_some (ws1 ws2 : List W) : oobDropList (some ws1) (some ws2) = [11] := rfl

end MirAlloc
