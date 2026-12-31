import MirAllocUBase

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem evalStmts_cons_assign (p : PPlace) (e : RV) (rest : List St) (locs : List (Nat × MVal)) (s : MState)
    (uw : UwState) (v : MVal) (l' : List (Nat × MVal)) (s' : MState)
    (he : evalR s locs e = some v) (hst : applyStore s locs p v = some (l', s')) :
    evalStmts (St.assignP p e :: rest) locs s uw = evalStmts rest l' s' uw := by
  simp only [evalStmts, he, hst]

theorem evalStmts_cons_assign_eq (p : PPlace) (e : RV) (rest : List St) (locs : List (Nat × MVal)) (s : MState)
    (uw : UwState) (v : MVal)
    (he : evalR s locs e = some v) (l' : List (Nat × MVal)) (s' : MState)
    (hst : applyStore s locs p v = some (l', s')) :
    evalStmts (St.assignP p e :: rest) locs s uw = evalStmts rest l' s' uw := by
  simp only [evalStmts, he, hst]

theorem evalStmts_cons_assume (e : RV) (rest : List St) (locs : List (Nat × MVal)) (s : MState)
    (uw : UwState)
    (he : evalR s locs e = some (MVal.b true)) :
    evalStmts (St.assume e :: rest) locs s uw = evalStmts rest locs s uw := by
  simp only [evalStmts, he]

theorem evalStmts_nil_u (locs : List (Nat × MVal)) (s : MState) (uw : UwState) :
    evalStmts [] locs s uw = .sOk locs s uw := by
  rfl

theorem stRes_of_match_u {P : List (Nat × MVal) → MState → Prop}
    {locs : List (Nat × MVal)} {s : MState} {stmts : List St} {uw : UwState}
    (h : (match evalStmts stmts locs s uw with
          | .sOk l1 s1 uw1 => uw1 = uw ∧ P l1 s1
          | .sUb _ _ => False)) :
    ∃ l1 s1, evalStmts stmts locs s uw = .sOk l1 s1 uw ∧ P l1 s1 :=
  stRes_of_match_a h

end MirAlloc
