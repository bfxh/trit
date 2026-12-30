import MirCharonSBodyParse

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

-- Unfold only LHS of equation
theorem cStmtsLoop_end (fuel : Nat) (allowEnd : Bool) (accRev : List CStmt)
    (buf r1 r2 : List Nat) (b : Nat)
    (hws : sSkipWsM fuel buf = some ((), r1))
    (hpeek : sPeekM r1 = some (b, r1))
    (hb : (allowEnd && Nat.beq b 93) = true)
    (hread : sReadM r1 = some (b, r2)) :
    cStmtsLoop (fuel + 1) allowEnd accRev buf = some (List.reverse accRev, r2) := by
  rw [cStmtsLoop]
  simp only [sBindCJ, sBoolCJ, sPureCJ, hws, hpeek, hb, hread]

theorem cStmtsLoop_step (fuel : Nat) (allowEnd : Bool) (accRev : List CStmt)
    (buf r1 r2 r3 r4 : List Nat) (b d : Nat) (v : CStmt)
    (hws : sSkipWsM fuel buf = some ((), r1))
    (hpeek : sPeekM r1 = some (b, r1))
    (hb : (allowEnd && Nat.beq b 93) = false)
    (hitem : cStmt fuel r1 = some (v, r2))
    (hws2 : sSkipWsM fuel r2 = some ((), r3))
    (hpeek2 : sPeekM r3 = some (d, r3))
    (hcomma : Nat.beq d 44 = true)
    (hread2 : sReadM r3 = some (d, r4)) :
    cStmtsLoop (fuel + 1) allowEnd accRev buf = cStmtsLoop fuel false (v :: accRev) r4 := by
  rw [cStmtsLoop]
  simp only [sBindCJ, sBoolCJ, sPureCJ, hws, hpeek, hb, hitem, hws2, hpeek2, hcomma, hread2]

theorem cStmtsLoop_last (fuel : Nat) (allowEnd : Bool) (accRev : List CStmt)
    (buf r1 r2 r3 r4 : List Nat) (b d : Nat) (v : CStmt)
    (hws : sSkipWsM fuel buf = some ((), r1))
    (hpeek : sPeekM r1 = some (b, r1))
    (hb : (allowEnd && Nat.beq b 93) = false)
    (hitem : cStmt fuel r1 = some (v, r2))
    (hws2 : sSkipWsM fuel r2 = some ((), r3))
    (hpeek2 : sPeekM r3 = some (d, r3))
    (hcomma : Nat.beq d 44 = false)
    (hbr : Nat.beq d 93 = true)
    (hread2 : sReadM r3 = some (d, r4)) :
    cStmtsLoop (fuel + 1) allowEnd accRev buf = some (List.reverse (v :: accRev), r4) := by
  rw [cStmtsLoop]
  simp only [sBindCJ, sBoolCJ, sPureCJ, hws, hpeek, hb, hitem, hws2, hpeek2, hcomma, hbr, hread2]


theorem cBlockListLoop_end (fuel : Nat) (allowEnd : Bool) (accRev : List CBlock)
    (buf r1 r2 : List Nat) (b : Nat)
    (hws : sSkipWsM fuel buf = some ((), r1))
    (hpeek : sPeekM r1 = some (b, r1))
    (hb : (allowEnd && Nat.beq b 93) = true)
    (hread : sReadM r1 = some (b, r2)) :
    cBlockListLoop (fuel + 1) allowEnd accRev buf = some (List.reverse accRev, r2) := by
  rw [cBlockListLoop]
  simp only [sBindCJ, sBoolCJ, sPureCJ, hws, hpeek, hb, hread]

theorem cBlockListLoop_step (fuel : Nat) (allowEnd : Bool) (accRev : List CBlock)
    (buf r1 r2 r3 r4 : List Nat) (b d : Nat) (v : CBlock)
    (hws : sSkipWsM fuel buf = some ((), r1))
    (hpeek : sPeekM r1 = some (b, r1))
    (hb : (allowEnd && Nat.beq b 93) = false)
    (hitem : cBlock fuel r1 = some (v, r2))
    (hws2 : sSkipWsM fuel r2 = some ((), r3))
    (hpeek2 : sPeekM r3 = some (d, r3))
    (hcomma : Nat.beq d 44 = true)
    (hread2 : sReadM r3 = some (d, r4)) :
    cBlockListLoop (fuel + 1) allowEnd accRev buf = cBlockListLoop fuel false (v :: accRev) r4 := by
  rw [cBlockListLoop]
  simp only [sBindCJ, sBoolCJ, sPureCJ, hws, hpeek, hb, hitem, hws2, hpeek2, hcomma, hread2]

theorem cBlockListLoop_last (fuel : Nat) (allowEnd : Bool) (accRev : List CBlock)
    (buf r1 r2 r3 r4 : List Nat) (b d : Nat) (v : CBlock)
    (hws : sSkipWsM fuel buf = some ((), r1))
    (hpeek : sPeekM r1 = some (b, r1))
    (hb : (allowEnd && Nat.beq b 93) = false)
    (hitem : cBlock fuel r1 = some (v, r2))
    (hws2 : sSkipWsM fuel r2 = some ((), r3))
    (hpeek2 : sPeekM r3 = some (d, r3))
    (hcomma : Nat.beq d 44 = false)
    (hbr : Nat.beq d 93 = true)
    (hread2 : sReadM r3 = some (d, r4)) :
    cBlockListLoop (fuel + 1) allowEnd accRev buf = some (List.reverse (v :: accRev), r4) := by
  rw [cBlockListLoop]
  simp only [sBindCJ, sBoolCJ, sPureCJ, hws, hpeek, hb, hitem, hws2, hpeek2, hcomma, hbr, hread2]

end MirAlloc
