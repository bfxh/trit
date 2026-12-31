import MirCharonCEval_Part01

namespace MirAlloc

theorem operandDiag_cons1 (s : MState) (locs : List (Nat × MVal)) (frameId : Nat)
    (v : MVal) (op : COperand)
    (h : cEvalOperand s locs frameId op = some v) :
    cEvalOperands s locs frameId [op] = some [v] := by
  simp only [cEvalOperands]
  rw [h]

theorem operandDiag_cons2 (s : MState) (locs : List (Nat × MVal)) (frameId : Nat)
    (v1 v2 : MVal) (op1 op2 : COperand)
    (h1 : cEvalOperand s locs frameId op1 = some v1)
    (h2 : cEvalOperand s locs frameId op2 = some v2) :
    cEvalOperands s locs frameId [op1, op2] = some [v1, v2] := by
  simp only [cEvalOperands]
  rw [h1, h2]

theorem operandDiag_one (s : MState) (locs : List (Nat × MVal)) (f : Nat) (op : COperand) (v : MVal)
    (h : cEvalOperand s locs f op = some v) :
    cEvalOperands s locs f [op] = some [v] := by
  simp [cEvalOperands, h]

theorem operandDiag_two (s : MState) (locs : List (Nat × MVal)) (f : Nat) (op1 op2 : COperand) (v1 v2 : MVal)
    (h1 : cEvalOperand s locs f op1 = some v1) (h2 : cEvalOperand s locs f op2 = some v2) :
    cEvalOperands s locs f [op1, op2] = some [v1, v2] := by
  simp [cEvalOperands, h1, h2]

end MirAlloc
