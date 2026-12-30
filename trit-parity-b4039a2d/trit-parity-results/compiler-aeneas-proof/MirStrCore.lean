import Init

set_option linter.unusedVariables false
set_option maxRecDepth 200000
set_option maxHeartbeats 100000000

namespace MirFull

/-- Convert a `String` line to character code points via `String.toList` (`Char.toNat`). -/
def lineCodesOfStr (s : String) : List Nat :=
  s.toList.map Char.toNat

end MirFull
