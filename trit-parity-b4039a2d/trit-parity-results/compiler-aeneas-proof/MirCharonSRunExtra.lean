import MirCharonSBodyParse

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem sRead_run_all (b : Nat) (rest : List Nat) : sReadM (b :: rest) = some (b, rest) := rfl

theorem sPeek_run_all (b : Nat) (rest : List Nat) : sPeekM (b :: rest) = some (b, b :: rest) := rfl

end MirAlloc
