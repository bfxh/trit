import MirAllocDualCallsA

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def dualEvalStmts (stmts : List St) (locs : List (Nat × MVal)) (s : MState) (uw : UwState) (acc : SAcc) : StRes × SAcc :=
  match stmts with
  | [] => (.sOk locs s uw, acc)
  | st :: rest =>
      match st with
      | .assignP p e =>
          match evalR s locs e with
          | some v =>
              match applyStore s locs p v with
              | some (locs', s') => dualEvalStmts rest locs' s' uw acc
              | none => (.sUb UB_BADVAL s, acc)
          | none => (.sUb UB_BADVAL s, acc)
      | .assume e =>
          match evalR s locs e with
          | some (.b true) => dualEvalStmts rest locs s uw acc
          | some (.b false) => (.sUb UB_ASSUME s, acc)
          | _ => (.sUb UB_BADVAL s, acc)
      | .dropS dk p =>
          match doDrop s locs dk p with
          | .dOk l' s' => dualEvalStmts rest l' s' { uw with drops := uw.drops ++ [p.slot] } (dualDoDrop s locs dk p acc).2
          | .dUb c s' => (.sUb c s', (dualDoDrop s locs dk p acc).2)

theorem dualEvalStmts_sr (stmts : List St) (locs : List (Nat × MVal)) (s : MState) (uw : UwState) (acc : SAcc) :
    (dualEvalStmts stmts locs s uw acc).1 = evalStmts stmts locs s uw := by
  induction stmts generalizing locs s uw acc with
  | nil => rfl
  | cons st rest ih =>
      cases st with
      | assignP p e =>
          cases her : evalR s locs e with
          | none => simp [dualEvalStmts, evalStmts, her]
          | some v =>
              cases has : applyStore s locs p v with
              | none => simp [dualEvalStmts, evalStmts, her, has]
              | some pair =>
                  cases pair with
                  | mk l' s' => simpa [dualEvalStmts, evalStmts, her, has] using ih l' s' uw acc
      | assume e =>
          cases her : evalR s locs e with
          | none => simp [dualEvalStmts, evalStmts, her]
          | some v =>
              cases v with
              | b bv =>
                  cases bv with
                  | true => simpa [dualEvalStmts, evalStmts, her] using ih locs s uw acc
                  | false => simp [dualEvalStmts, evalStmts, her]
              | _ => simp [dualEvalStmts, evalStmts, her]
      | dropS dk p =>
          cases hdd : doDrop s locs dk p with
          | dOk l' s' => simpa [dualEvalStmts, evalStmts, hdd] using ih l' s' _ _
          | dUb c s' => simp [dualEvalStmts, evalStmts, hdd]

theorem dualEvalStmts_inv_eval {stmts : List St} {locs : List (Nat × MVal)} {s : MState} {uw : UwState} {acc : SAcc}
    {c0 : List (Nat × List StdChain.SVal)} (hinv : accInv acc s c0) :
    accInv (dualEvalStmts stmts locs s uw acc).2 (stResState (evalStmts stmts locs s uw)) c0 := by
  induction stmts generalizing locs s uw acc with
  | nil => exact hinv
  | cons st rest ih =>
      cases st with
      | assignP p e =>
          cases her : evalR s locs e with
          | none => simpa [dualEvalStmts, evalStmts, stResState, her] using hinv
          | some v =>
              cases has : applyStore s locs p v with
              | none => simpa [dualEvalStmts, evalStmts, stResState, her, has] using hinv
              | some pair =>
                  cases pair with
                  | mk l' s' =>
                      have hmb := applyStore_mBookEq s locs p v l' s' has
                      have hi' := ih (locs := l') (s := s') (uw := uw) (acc := acc) (hinv := ⟨srel_of_mBookEq hinv.1 hmb, hinv.2⟩)
                      simpa [dualEvalStmts, evalStmts, stResState, her, has] using hi'
      | assume e =>
          cases her : evalR s locs e with
          | none => simpa [dualEvalStmts, evalStmts, stResState, her] using hinv
          | some v =>
              cases v with
              | b bv =>
                  cases bv with
                  | true => simpa [dualEvalStmts, evalStmts, stResState, her] using ih (locs := locs) (s := s) (uw := uw) (acc := acc) hinv
                  | false => simpa [dualEvalStmts, evalStmts, stResState, her] using hinv
              | _ => simpa [dualEvalStmts, evalStmts, stResState, her] using hinv
      | dropS dk p =>
          cases hdd : doDrop s locs dk p with
          | dUb c s' =>
              have hdi := dualDoDrop_inv (s := s) (locs := locs) (dk := dk) (p := p) (acc := acc) (c0 := c0) hinv
              have hdi' : accInv (dualDoDrop s locs dk p acc).2 (dropResState (doDrop s locs dk p)) c0 := hdi
              rw [hdd] at hdi'
              have hdi'' : accInv (dualDoDrop s locs dk p acc).2 s' c0 := hdi'
              simpa [dualEvalStmts, evalStmts, stResState, hdd] using hdi''
          | dOk l' s' =>
              have hdi := dualDoDrop_inv (s := s) (locs := locs) (dk := dk) (p := p) (acc := acc) (c0 := c0) hinv
              have hdi' : accInv (dualDoDrop s locs dk p acc).2 (dropResState (doDrop s locs dk p)) c0 := hdi
              rw [hdd] at hdi'
              have hdi'' : accInv (dualDoDrop s locs dk p acc).2 s' c0 := hdi'
              have hi' := ih (locs := l') (s := s') (uw := { uw with drops := uw.drops ++ [p.slot] }) (acc := (dualDoDrop s locs dk p acc).2) (hinv := hdi'')
              simpa [dualEvalStmts, evalStmts, stResState, hdd] using hi'

theorem dualEvalStmts_inv {stmts : List St} {locs : List (Nat × MVal)} {s : MState} {uw : UwState} {acc : SAcc}
    {c0 : List (Nat × List StdChain.SVal)} (hinv : accInv acc s c0) :
    accInv (dualEvalStmts stmts locs s uw acc).2 (stResState (dualEvalStmts stmts locs s uw acc).1) c0 := by
  have hsr := dualEvalStmts_sr stmts locs s uw acc
  rw [hsr]
  exact dualEvalStmts_inv_eval hinv

end MirAlloc
