import R35ALeavesAll

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35L_260_B20 (extra : List Nat) : List Nat := extra
def R35L_260_B19 (extra : List Nat) : List Nat := 93 :: extra
def R35L_260_B18 (extra : List Nat) : List Nat := 125 :: (R35L_260_B19 extra)
def R35L_260_B17 (extra : List Nat) : List Nat := 93 :: (R35L_260_B18 extra)
def R35L_260_B16 (extra : List Nat) : List Nat := 91 :: (R35L_260_B17 extra)
def R35L_260_B15 (extra : List Nat) : List Nat := 58 :: (R35L_260_B16 extra)
def R35L_260_B14 (extra : List Nat) : List Nat := 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: (R35L_260_B15 extra)
def R35L_260_B13 (extra : List Nat) : List Nat := 34 :: (R35L_260_B14 extra)
def R35L_260_B12 (extra : List Nat) : List Nat := 44 :: (R35L_260_B13 extra)
def R35L_260_B11 (extra : List Nat) : List Nat := 49 :: 54 :: (R35L_260_B12 extra)
def R35L_260_B10 (extra : List Nat) : List Nat := 50 :: (R35L_260_B11 extra)
def R35L_260_B9 (extra : List Nat) : List Nat := 58 :: (R35L_260_B10 extra)
def R35L_260_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_260_B9 extra)
def R35L_260_B7 (extra : List Nat) : List Nat := 34 :: (R35L_260_B8 extra)
def R35L_260_B6 (extra : List Nat) : List Nat := 44 :: (R35L_260_B7 extra)
def R35L_260_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_260_B6 extra)
def R35L_260_B4 (extra : List Nat) : List Nat := 123 :: (R35L_260_B5 extra)
def R35L_260_B3 (extra : List Nat) : List Nat := 58 :: (R35L_260_B4 extra)
def R35L_260_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_260_B3 extra)
def R35L_260_B1 (extra : List Nat) : List Nat := 34 :: (R35L_260_B2 extra)
def R35L_260_B0 (extra : List Nat) : List Nat := 123 :: (R35L_260_B1 extra)
def R35TAST_260 : (CBlock) := ((CBlock.mk (R35ACA_2965) ([])))
theorem R35L_260_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999931))) ((R35L_260_B0 extra)) = some ((), (R35L_260_B1 extra)) := by
  intro extra
  have h1 : (R35L_260_B0 extra) = R35ACS_2958 ++ 34 :: (R35L_260_B2 extra) := by rfl
  have h2 : (R35L_260_B1 extra) = 34 :: (R35L_260_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999931))) u) h1) (Eq.trans (hlift_R35A_2958 (R35L_260_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999931))) ((R35L_260_B1 extra)) = some ((), (R35L_260_B3 extra)) := by
  intro extra
  have h1 : (R35L_260_B1 extra) = R35ACS_2959 ++ 58 :: (R35L_260_B4 extra) := by rfl
  have h2 : (R35L_260_B3 extra) = 58 :: (R35L_260_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999931))) u) h1) (Eq.trans (hlift_R35A_2959 (R35L_260_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999931))) ((R35L_260_B3 extra)) = some ((), (R35L_260_B4 extra)) := by
  intro extra
  have h1 : (R35L_260_B3 extra) = R35ACS_2960 ++ 123 :: (R35L_260_B5 extra) := by rfl
  have h2 : (R35L_260_B4 extra) = 123 :: (R35L_260_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999931))) u) h1) (Eq.trans (hlift_R35A_2960 (R35L_260_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR3 : ∀ extra : List Nat, (cSkipVal 999931) ((R35L_260_B4 extra)) = some (R35ACA_2961, (R35L_260_B6 extra)) := by
  intro extra
  have h1 : (R35L_260_B4 extra) = R35ACS_2961 ++ 44 :: (R35L_260_B7 extra) := by rfl
  have h2 : (R35L_260_B6 extra) = 44 :: (R35L_260_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999931) u) h1) (Eq.trans (hlift_R35A_2961 (R35L_260_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_2961, r)) h2.symm))

theorem R35L_260_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999931))) ((R35L_260_B6 extra)) = some ((), (R35L_260_B7 extra)) := by
  intro extra
  have h1 : (R35L_260_B6 extra) = R35ACS_2962 ++ 34 :: (R35L_260_B8 extra) := by rfl
  have h2 : (R35L_260_B7 extra) = 34 :: (R35L_260_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999931))) u) h1) (Eq.trans (hlift_R35A_2962 (R35L_260_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999931))) ((R35L_260_B7 extra)) = some ((), (R35L_260_B9 extra)) := by
  intro extra
  have h1 : (R35L_260_B7 extra) = R35ACS_2963 ++ 58 :: (R35L_260_B10 extra) := by rfl
  have h2 : (R35L_260_B9 extra) = 58 :: (R35L_260_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999931))) u) h1) (Eq.trans (hlift_R35A_2963 (R35L_260_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999931))) ((R35L_260_B9 extra)) = some ((), (R35L_260_B10 extra)) := by
  intro extra
  have h1 : (R35L_260_B9 extra) = R35ACS_2964 ++ 50 :: (R35L_260_B11 extra) := by rfl
  have h2 : (R35L_260_B10 extra) = 50 :: (R35L_260_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999931))) u) h1) (Eq.trans (hlift_R35A_2964 (R35L_260_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR7 : ∀ extra : List Nat, (cNat 999931) ((R35L_260_B10 extra)) = some (R35ACA_2965, (R35L_260_B12 extra)) := by
  intro extra
  have h1 : (R35L_260_B10 extra) = R35ACS_2965 ++ 44 :: (R35L_260_B13 extra) := by rfl
  have h2 : (R35L_260_B12 extra) = 44 :: (R35L_260_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999931) u) h1) (Eq.trans (hlift_R35A_2965 (R35L_260_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_2965, r)) h2.symm))

theorem R35L_260_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999931))) ((R35L_260_B12 extra)) = some ((), (R35L_260_B13 extra)) := by
  intro extra
  have h1 : (R35L_260_B12 extra) = R35ACS_2966 ++ 34 :: (R35L_260_B14 extra) := by rfl
  have h2 : (R35L_260_B13 extra) = 34 :: (R35L_260_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999931))) u) h1) (Eq.trans (hlift_R35A_2966 (R35L_260_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999931))) ((R35L_260_B13 extra)) = some ((), (R35L_260_B15 extra)) := by
  intro extra
  have h1 : (R35L_260_B13 extra) = R35ACS_2967 ++ 58 :: (R35L_260_B16 extra) := by rfl
  have h2 : (R35L_260_B15 extra) = 58 :: (R35L_260_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999931))) u) h1) (Eq.trans (hlift_R35A_2967 (R35L_260_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999931))) ((R35L_260_B15 extra)) = some ((), (R35L_260_B16 extra)) := by
  intro extra
  have h1 : (R35L_260_B15 extra) = R35ACS_2968 ++ 91 :: (R35L_260_B17 extra) := by rfl
  have h2 : (R35L_260_B16 extra) = 91 :: (R35L_260_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999931))) u) h1) (Eq.trans (hlift_R35A_2968 (R35L_260_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR11 : ∀ extra : List Nat, ((sExpectLitM [91] (999931))) ((R35L_260_B16 extra)) = some ((), (R35L_260_B17 extra)) := by
  intro extra
  have h1 : (R35L_260_B16 extra) = R35ACS_2969 ++ 93 :: (R35L_260_B18 extra) := by rfl
  have h2 : (R35L_260_B17 extra) = 93 :: (R35L_260_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999931))) u) h1) (Eq.trans (hlift_R35A_2969 (R35L_260_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR12 : ∀ extra : List Nat, (sSkipWsM 999930) ((R35L_260_B17 extra)) = some ((), (R35L_260_B17 extra)) := by
  intro extra
  have h1 : (R35L_260_B17 extra) = R35ACS_2970 ++ 93 :: (R35L_260_B18 extra) := by rfl
  have h2 : (R35L_260_B17 extra) = 93 :: (R35L_260_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999930) u) h1) (Eq.trans (hlift_R35A_2970 (R35L_260_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_260_LR13 : ∀ extra : List Nat, ((sExpectLitM [125] (999931))) ((R35L_260_B18 extra)) = some ((), (R35L_260_B19 extra)) := by
  intro extra
  have h1 : (R35L_260_B18 extra) = R35ACS_2971 ++ 93 :: (R35L_260_B20 extra) := by rfl
  have h2 : (R35L_260_B19 extra) = 93 :: (R35L_260_B20 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999931))) u) h1) (Eq.trans (hlift_R35A_2971 (R35L_260_B20 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_260 : ∀ extra : List Nat, (cBlock 999932 (R35L_260_B0 extra)) = some (R35TAST_260, (R35L_260_B19 extra)) := by
  intro extra
  unfold cBlock
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B1 extra))) ?_ ?_
  exact (R35L_260_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B3 extra))) ?_ ?_
  exact (R35L_260_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B4 extra))) ?_ ?_
  exact (R35L_260_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_2961)) (r1 := ((R35L_260_B6 extra))) ?_ ?_
  exact (R35L_260_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B7 extra))) ?_ ?_
  exact (R35L_260_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B9 extra))) ?_ ?_
  exact (R35L_260_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B10 extra))) ?_ ?_
  exact (R35L_260_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_2965)) (r1 := ((R35L_260_B12 extra))) ?_ ?_
  exact (R35L_260_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B13 extra))) ?_ ?_
  exact (R35L_260_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B15 extra))) ?_ ?_
  exact (R35L_260_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B16 extra))) ?_ ?_
  exact (R35L_260_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B17 extra))) ?_ ?_
  exact (R35L_260_LR11 extra)
  try dsimp only
  refine sBind_run (a := ([])) (r1 := ((R35L_260_B18 extra))) ?_ ?_
  exact (cStmtsLoop_end (fuel := 999930) (allowEnd := true) (accRev := (([] : List CStmt))) (buf := ((R35L_260_B17 extra))) (r1 := ((R35L_260_B17 extra))) (r2 := ((R35L_260_B18 extra))) (hws := (R35L_260_LR12 extra)) (hpeek := (sPeek_run_all 93 (R35L_260_B18 extra))) (hb := (by rfl)) (hread := (sRead_run_all 93 (R35L_260_B18 extra))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_260_B19 extra))) ?_ ?_
  exact (R35L_260_LR13 extra)
  exact sPure_run


def R35L_279_B20 (extra : List Nat) : List Nat := extra
def R35L_279_B19 (extra : List Nat) : List Nat := 44 :: extra
def R35L_279_B18 (extra : List Nat) : List Nat := 125 :: (R35L_279_B19 extra)
def R35L_279_B17 (extra : List Nat) : List Nat := 93 :: (R35L_279_B18 extra)
def R35L_279_B16 (extra : List Nat) : List Nat := 91 :: (R35L_279_B17 extra)
def R35L_279_B15 (extra : List Nat) : List Nat := 58 :: (R35L_279_B16 extra)
def R35L_279_B14 (extra : List Nat) : List Nat := 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: (R35L_279_B15 extra)
def R35L_279_B13 (extra : List Nat) : List Nat := 34 :: (R35L_279_B14 extra)
def R35L_279_B12 (extra : List Nat) : List Nat := 44 :: (R35L_279_B13 extra)
def R35L_279_B11 (extra : List Nat) : List Nat := 50 :: 54 :: (R35L_279_B12 extra)
def R35L_279_B10 (extra : List Nat) : List Nat := 51 :: (R35L_279_B11 extra)
def R35L_279_B9 (extra : List Nat) : List Nat := 58 :: (R35L_279_B10 extra)
def R35L_279_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_279_B9 extra)
def R35L_279_B7 (extra : List Nat) : List Nat := 34 :: (R35L_279_B8 extra)
def R35L_279_B6 (extra : List Nat) : List Nat := 44 :: (R35L_279_B7 extra)
def R35L_279_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 49 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 49 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 49 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 50 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_279_B6 extra)
def R35L_279_B4 (extra : List Nat) : List Nat := 123 :: (R35L_279_B5 extra)
def R35L_279_B3 (extra : List Nat) : List Nat := 58 :: (R35L_279_B4 extra)
def R35L_279_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_279_B3 extra)
def R35L_279_B1 (extra : List Nat) : List Nat := 34 :: (R35L_279_B2 extra)
def R35L_279_B0 (extra : List Nat) : List Nat := 123 :: (R35L_279_B1 extra)
def R35TAST_279 : (CBlock) := ((CBlock.mk (R35ACA_4177) ([])))
theorem R35L_279_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999986))) ((R35L_279_B0 extra)) = some ((), (R35L_279_B1 extra)) := by
  intro extra
  have h1 : (R35L_279_B0 extra) = R35ACS_4170 ++ 34 :: (R35L_279_B2 extra) := by rfl
  have h2 : (R35L_279_B1 extra) = 34 :: (R35L_279_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999986))) u) h1) (Eq.trans (hlift_R35A_4170 (R35L_279_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999986))) ((R35L_279_B1 extra)) = some ((), (R35L_279_B3 extra)) := by
  intro extra
  have h1 : (R35L_279_B1 extra) = R35ACS_4171 ++ 58 :: (R35L_279_B4 extra) := by rfl
  have h2 : (R35L_279_B3 extra) = 58 :: (R35L_279_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999986))) u) h1) (Eq.trans (hlift_R35A_4171 (R35L_279_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999986))) ((R35L_279_B3 extra)) = some ((), (R35L_279_B4 extra)) := by
  intro extra
  have h1 : (R35L_279_B3 extra) = R35ACS_4172 ++ 123 :: (R35L_279_B5 extra) := by rfl
  have h2 : (R35L_279_B4 extra) = 123 :: (R35L_279_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999986))) u) h1) (Eq.trans (hlift_R35A_4172 (R35L_279_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR3 : ∀ extra : List Nat, (cSkipVal 999986) ((R35L_279_B4 extra)) = some (R35ACA_4173, (R35L_279_B6 extra)) := by
  intro extra
  have h1 : (R35L_279_B4 extra) = R35ACS_4173 ++ 44 :: (R35L_279_B7 extra) := by rfl
  have h2 : (R35L_279_B6 extra) = 44 :: (R35L_279_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999986) u) h1) (Eq.trans (hlift_R35A_4173 (R35L_279_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_4173, r)) h2.symm))

theorem R35L_279_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999986))) ((R35L_279_B6 extra)) = some ((), (R35L_279_B7 extra)) := by
  intro extra
  have h1 : (R35L_279_B6 extra) = R35ACS_4174 ++ 34 :: (R35L_279_B8 extra) := by rfl
  have h2 : (R35L_279_B7 extra) = 34 :: (R35L_279_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999986))) u) h1) (Eq.trans (hlift_R35A_4174 (R35L_279_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999986))) ((R35L_279_B7 extra)) = some ((), (R35L_279_B9 extra)) := by
  intro extra
  have h1 : (R35L_279_B7 extra) = R35ACS_4175 ++ 58 :: (R35L_279_B10 extra) := by rfl
  have h2 : (R35L_279_B9 extra) = 58 :: (R35L_279_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999986))) u) h1) (Eq.trans (hlift_R35A_4175 (R35L_279_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999986))) ((R35L_279_B9 extra)) = some ((), (R35L_279_B10 extra)) := by
  intro extra
  have h1 : (R35L_279_B9 extra) = R35ACS_4176 ++ 51 :: (R35L_279_B11 extra) := by rfl
  have h2 : (R35L_279_B10 extra) = 51 :: (R35L_279_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999986))) u) h1) (Eq.trans (hlift_R35A_4176 (R35L_279_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR7 : ∀ extra : List Nat, (cNat 999986) ((R35L_279_B10 extra)) = some (R35ACA_4177, (R35L_279_B12 extra)) := by
  intro extra
  have h1 : (R35L_279_B10 extra) = R35ACS_4177 ++ 44 :: (R35L_279_B13 extra) := by rfl
  have h2 : (R35L_279_B12 extra) = 44 :: (R35L_279_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999986) u) h1) (Eq.trans (hlift_R35A_4177 (R35L_279_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_4177, r)) h2.symm))

theorem R35L_279_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999986))) ((R35L_279_B12 extra)) = some ((), (R35L_279_B13 extra)) := by
  intro extra
  have h1 : (R35L_279_B12 extra) = R35ACS_4178 ++ 34 :: (R35L_279_B14 extra) := by rfl
  have h2 : (R35L_279_B13 extra) = 34 :: (R35L_279_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999986))) u) h1) (Eq.trans (hlift_R35A_4178 (R35L_279_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999986))) ((R35L_279_B13 extra)) = some ((), (R35L_279_B15 extra)) := by
  intro extra
  have h1 : (R35L_279_B13 extra) = R35ACS_4179 ++ 58 :: (R35L_279_B16 extra) := by rfl
  have h2 : (R35L_279_B15 extra) = 58 :: (R35L_279_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999986))) u) h1) (Eq.trans (hlift_R35A_4179 (R35L_279_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999986))) ((R35L_279_B15 extra)) = some ((), (R35L_279_B16 extra)) := by
  intro extra
  have h1 : (R35L_279_B15 extra) = R35ACS_4180 ++ 91 :: (R35L_279_B17 extra) := by rfl
  have h2 : (R35L_279_B16 extra) = 91 :: (R35L_279_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999986))) u) h1) (Eq.trans (hlift_R35A_4180 (R35L_279_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR11 : ∀ extra : List Nat, ((sExpectLitM [91] (999986))) ((R35L_279_B16 extra)) = some ((), (R35L_279_B17 extra)) := by
  intro extra
  have h1 : (R35L_279_B16 extra) = R35ACS_4181 ++ 93 :: (R35L_279_B18 extra) := by rfl
  have h2 : (R35L_279_B17 extra) = 93 :: (R35L_279_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999986))) u) h1) (Eq.trans (hlift_R35A_4181 (R35L_279_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR12 : ∀ extra : List Nat, (sSkipWsM 999985) ((R35L_279_B17 extra)) = some ((), (R35L_279_B17 extra)) := by
  intro extra
  have h1 : (R35L_279_B17 extra) = R35ACS_4182 ++ 93 :: (R35L_279_B18 extra) := by rfl
  have h2 : (R35L_279_B17 extra) = 93 :: (R35L_279_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999985) u) h1) (Eq.trans (hlift_R35A_4182 (R35L_279_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_279_LR13 : ∀ extra : List Nat, ((sExpectLitM [125] (999986))) ((R35L_279_B18 extra)) = some ((), (R35L_279_B19 extra)) := by
  intro extra
  have h1 : (R35L_279_B18 extra) = R35ACS_4183 ++ 44 :: (R35L_279_B20 extra) := by rfl
  have h2 : (R35L_279_B19 extra) = 44 :: (R35L_279_B20 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999986))) u) h1) (Eq.trans (hlift_R35A_4183 (R35L_279_B20 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_279 : ∀ extra : List Nat, (cBlock 999987 (R35L_279_B0 extra)) = some (R35TAST_279, (R35L_279_B19 extra)) := by
  intro extra
  unfold cBlock
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B1 extra))) ?_ ?_
  exact (R35L_279_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B3 extra))) ?_ ?_
  exact (R35L_279_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B4 extra))) ?_ ?_
  exact (R35L_279_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_4173)) (r1 := ((R35L_279_B6 extra))) ?_ ?_
  exact (R35L_279_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B7 extra))) ?_ ?_
  exact (R35L_279_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B9 extra))) ?_ ?_
  exact (R35L_279_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B10 extra))) ?_ ?_
  exact (R35L_279_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_4177)) (r1 := ((R35L_279_B12 extra))) ?_ ?_
  exact (R35L_279_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B13 extra))) ?_ ?_
  exact (R35L_279_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B15 extra))) ?_ ?_
  exact (R35L_279_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B16 extra))) ?_ ?_
  exact (R35L_279_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B17 extra))) ?_ ?_
  exact (R35L_279_LR11 extra)
  try dsimp only
  refine sBind_run (a := ([])) (r1 := ((R35L_279_B18 extra))) ?_ ?_
  exact (cStmtsLoop_end (fuel := 999985) (allowEnd := true) (accRev := (([] : List CStmt))) (buf := ((R35L_279_B17 extra))) (r1 := ((R35L_279_B17 extra))) (r2 := ((R35L_279_B18 extra))) (hws := (R35L_279_LR12 extra)) (hpeek := (sPeek_run_all 93 (R35L_279_B18 extra))) (hb := (by rfl)) (hread := (sRead_run_all 93 (R35L_279_B18 extra))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_279_B19 extra))) ?_ ?_
  exact (R35L_279_LR13 extra)
  exact sPure_run


def R35L_124_B23 (extra : List Nat) : List Nat := extra
def R35L_124_B22 (extra : List Nat) : List Nat := 44 :: extra
def R35L_124_B21 (extra : List Nat) : List Nat := 125 :: (R35L_124_B22 extra)
def R35L_124_B20 (extra : List Nat) : List Nat := 93 :: (R35L_124_B21 extra)
def R35L_124_B19 (extra : List Nat) : List Nat := 100 :: 34 :: 58 :: 50 :: 54 :: 54 :: 44 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 66 :: 114 :: 101 :: 97 :: 107 :: 34 :: 58 :: 48 :: 125 :: 44 :: 34 :: 99 :: 111 :: 109 :: 109 :: 101 :: 110 :: 116 :: 115 :: 95 :: 98 :: 101 :: 102 :: 111 :: 114 :: 101 :: 34 :: 58 :: 91 :: 93 :: 125 :: (R35L_124_B20 extra)
def R35L_124_B18 (extra : List Nat) : List Nat := 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 105 :: (R35L_124_B19 extra)
def R35L_124_B17 (extra : List Nat) : List Nat := 123 :: (R35L_124_B18 extra)
def R35L_124_B16 (extra : List Nat) : List Nat := 91 :: (R35L_124_B17 extra)
def R35L_124_B15 (extra : List Nat) : List Nat := 58 :: (R35L_124_B16 extra)
def R35L_124_B14 (extra : List Nat) : List Nat := 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: (R35L_124_B15 extra)
def R35L_124_B13 (extra : List Nat) : List Nat := 34 :: (R35L_124_B14 extra)
def R35L_124_B12 (extra : List Nat) : List Nat := 44 :: (R35L_124_B13 extra)
def R35L_124_B11 (extra : List Nat) : List Nat := 50 :: (R35L_124_B12 extra)
def R35L_124_B10 (extra : List Nat) : List Nat := 53 :: (R35L_124_B11 extra)
def R35L_124_B9 (extra : List Nat) : List Nat := 58 :: (R35L_124_B10 extra)
def R35L_124_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_124_B9 extra)
def R35L_124_B7 (extra : List Nat) : List Nat := 34 :: (R35L_124_B8 extra)
def R35L_124_B6 (extra : List Nat) : List Nat := 44 :: (R35L_124_B7 extra)
def R35L_124_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_124_B6 extra)
def R35L_124_B4 (extra : List Nat) : List Nat := 123 :: (R35L_124_B5 extra)
def R35L_124_B3 (extra : List Nat) : List Nat := 58 :: (R35L_124_B4 extra)
def R35L_124_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_124_B3 extra)
def R35L_124_B1 (extra : List Nat) : List Nat := 34 :: (R35L_124_B2 extra)
def R35L_124_B0 (extra : List Nat) : List Nat := 123 :: (R35L_124_B1 extra)
def R35TAST_124 : (CBlock) := ((CBlock.mk (R35ACA_917) ([R35ACA_923])))
theorem R35L_124_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999932))) ((R35L_124_B0 extra)) = some ((), (R35L_124_B1 extra)) := by
  intro extra
  have h1 : (R35L_124_B0 extra) = R35ACS_910 ++ 34 :: (R35L_124_B2 extra) := by rfl
  have h2 : (R35L_124_B1 extra) = 34 :: (R35L_124_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999932))) u) h1) (Eq.trans (hlift_R35A_910 (R35L_124_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999932))) ((R35L_124_B1 extra)) = some ((), (R35L_124_B3 extra)) := by
  intro extra
  have h1 : (R35L_124_B1 extra) = R35ACS_911 ++ 58 :: (R35L_124_B4 extra) := by rfl
  have h2 : (R35L_124_B3 extra) = 58 :: (R35L_124_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999932))) u) h1) (Eq.trans (hlift_R35A_911 (R35L_124_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999932))) ((R35L_124_B3 extra)) = some ((), (R35L_124_B4 extra)) := by
  intro extra
  have h1 : (R35L_124_B3 extra) = R35ACS_912 ++ 123 :: (R35L_124_B5 extra) := by rfl
  have h2 : (R35L_124_B4 extra) = 123 :: (R35L_124_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999932))) u) h1) (Eq.trans (hlift_R35A_912 (R35L_124_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR3 : ∀ extra : List Nat, (cSkipVal 999932) ((R35L_124_B4 extra)) = some (R35ACA_913, (R35L_124_B6 extra)) := by
  intro extra
  have h1 : (R35L_124_B4 extra) = R35ACS_913 ++ 44 :: (R35L_124_B7 extra) := by rfl
  have h2 : (R35L_124_B6 extra) = 44 :: (R35L_124_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999932) u) h1) (Eq.trans (hlift_R35A_913 (R35L_124_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_913, r)) h2.symm))

theorem R35L_124_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999932))) ((R35L_124_B6 extra)) = some ((), (R35L_124_B7 extra)) := by
  intro extra
  have h1 : (R35L_124_B6 extra) = R35ACS_914 ++ 34 :: (R35L_124_B8 extra) := by rfl
  have h2 : (R35L_124_B7 extra) = 34 :: (R35L_124_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999932))) u) h1) (Eq.trans (hlift_R35A_914 (R35L_124_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999932))) ((R35L_124_B7 extra)) = some ((), (R35L_124_B9 extra)) := by
  intro extra
  have h1 : (R35L_124_B7 extra) = R35ACS_915 ++ 58 :: (R35L_124_B10 extra) := by rfl
  have h2 : (R35L_124_B9 extra) = 58 :: (R35L_124_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999932))) u) h1) (Eq.trans (hlift_R35A_915 (R35L_124_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999932))) ((R35L_124_B9 extra)) = some ((), (R35L_124_B10 extra)) := by
  intro extra
  have h1 : (R35L_124_B9 extra) = R35ACS_916 ++ 53 :: (R35L_124_B11 extra) := by rfl
  have h2 : (R35L_124_B10 extra) = 53 :: (R35L_124_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999932))) u) h1) (Eq.trans (hlift_R35A_916 (R35L_124_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR7 : ∀ extra : List Nat, (cNat 999932) ((R35L_124_B10 extra)) = some (R35ACA_917, (R35L_124_B12 extra)) := by
  intro extra
  have h1 : (R35L_124_B10 extra) = R35ACS_917 ++ 44 :: (R35L_124_B13 extra) := by rfl
  have h2 : (R35L_124_B12 extra) = 44 :: (R35L_124_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999932) u) h1) (Eq.trans (hlift_R35A_917 (R35L_124_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_917, r)) h2.symm))

theorem R35L_124_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999932))) ((R35L_124_B12 extra)) = some ((), (R35L_124_B13 extra)) := by
  intro extra
  have h1 : (R35L_124_B12 extra) = R35ACS_918 ++ 34 :: (R35L_124_B14 extra) := by rfl
  have h2 : (R35L_124_B13 extra) = 34 :: (R35L_124_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999932))) u) h1) (Eq.trans (hlift_R35A_918 (R35L_124_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999932))) ((R35L_124_B13 extra)) = some ((), (R35L_124_B15 extra)) := by
  intro extra
  have h1 : (R35L_124_B13 extra) = R35ACS_919 ++ 58 :: (R35L_124_B16 extra) := by rfl
  have h2 : (R35L_124_B15 extra) = 58 :: (R35L_124_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999932))) u) h1) (Eq.trans (hlift_R35A_919 (R35L_124_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999932))) ((R35L_124_B15 extra)) = some ((), (R35L_124_B16 extra)) := by
  intro extra
  have h1 : (R35L_124_B15 extra) = R35ACS_920 ++ 91 :: (R35L_124_B17 extra) := by rfl
  have h2 : (R35L_124_B16 extra) = 91 :: (R35L_124_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999932))) u) h1) (Eq.trans (hlift_R35A_920 (R35L_124_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR11 : ∀ extra : List Nat, ((sExpectLitM [91] (999932))) ((R35L_124_B16 extra)) = some ((), (R35L_124_B17 extra)) := by
  intro extra
  have h1 : (R35L_124_B16 extra) = R35ACS_921 ++ 123 :: (R35L_124_B18 extra) := by rfl
  have h2 : (R35L_124_B17 extra) = 123 :: (R35L_124_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999932))) u) h1) (Eq.trans (hlift_R35A_921 (R35L_124_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR12 : ∀ extra : List Nat, (sSkipWsM 999931) ((R35L_124_B17 extra)) = some ((), (R35L_124_B17 extra)) := by
  intro extra
  have h1 : (R35L_124_B17 extra) = R35ACS_922 ++ 123 :: (R35L_124_B18 extra) := by rfl
  have h2 : (R35L_124_B17 extra) = 123 :: (R35L_124_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999931) u) h1) (Eq.trans (hlift_R35A_922 (R35L_124_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR13 : ∀ extra : List Nat, (cStmt 999931) ((R35L_124_B17 extra)) = some (R35ACA_923, (R35L_124_B20 extra)) := by
  intro extra
  have h1 : (R35L_124_B17 extra) = R35ACS_923 ++ 93 :: (R35L_124_B21 extra) := by rfl
  have h2 : (R35L_124_B20 extra) = 93 :: (R35L_124_B21 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cStmt 999931) u) h1) (Eq.trans (hlift_R35A_923 (R35L_124_B21 extra)) (congrArg (fun r : List Nat => some (R35ACA_923, r)) h2.symm))

theorem R35L_124_LR14 : ∀ extra : List Nat, (sSkipWsM 999931) ((R35L_124_B20 extra)) = some ((), (R35L_124_B20 extra)) := by
  intro extra
  have h1 : (R35L_124_B20 extra) = R35ACS_924 ++ 93 :: (R35L_124_B21 extra) := by rfl
  have h2 : (R35L_124_B20 extra) = 93 :: (R35L_124_B21 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999931) u) h1) (Eq.trans (hlift_R35A_924 (R35L_124_B21 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_124_LR15 : ∀ extra : List Nat, ((sExpectLitM [125] (999932))) ((R35L_124_B21 extra)) = some ((), (R35L_124_B22 extra)) := by
  intro extra
  have h1 : (R35L_124_B21 extra) = R35ACS_925 ++ 44 :: (R35L_124_B23 extra) := by rfl
  have h2 : (R35L_124_B22 extra) = 44 :: (R35L_124_B23 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999932))) u) h1) (Eq.trans (hlift_R35A_925 (R35L_124_B23 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_124 : ∀ extra : List Nat, (cBlock 999933 (R35L_124_B0 extra)) = some (R35TAST_124, (R35L_124_B22 extra)) := by
  intro extra
  unfold cBlock
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B1 extra))) ?_ ?_
  exact (R35L_124_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B3 extra))) ?_ ?_
  exact (R35L_124_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B4 extra))) ?_ ?_
  exact (R35L_124_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_913)) (r1 := ((R35L_124_B6 extra))) ?_ ?_
  exact (R35L_124_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B7 extra))) ?_ ?_
  exact (R35L_124_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B9 extra))) ?_ ?_
  exact (R35L_124_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B10 extra))) ?_ ?_
  exact (R35L_124_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_917)) (r1 := ((R35L_124_B12 extra))) ?_ ?_
  exact (R35L_124_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B13 extra))) ?_ ?_
  exact (R35L_124_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B15 extra))) ?_ ?_
  exact (R35L_124_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B16 extra))) ?_ ?_
  exact (R35L_124_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B17 extra))) ?_ ?_
  exact (R35L_124_LR11 extra)
  try dsimp only
  refine sBind_run (a := ([R35ACA_923])) (r1 := ((R35L_124_B21 extra))) ?_ ?_
  exact (cStmtsLoop_last (fuel := 999931) (allowEnd := true) (accRev := (([] : List CStmt))) (buf := ((R35L_124_B17 extra))) (r1 := ((R35L_124_B17 extra))) (r2 := ((R35L_124_B20 extra))) (r3 := ((R35L_124_B20 extra))) (r4 := ((R35L_124_B21 extra))) (b := 123) (d := 93) (v := R35ACA_923) (hws := (R35L_124_LR12 extra)) (hpeek := (sPeek_run_all 123 (R35L_124_B18 extra))) (hb := (by rfl)) (hitem := (R35L_124_LR13 extra)) (hws2 := (R35L_124_LR14 extra)) (hpeek2 := (sPeek_run_all 93 (R35L_124_B21 extra))) (hcomma := (by rfl)) (hbr := (by rfl)) (hread2 := (sRead_run_all 93 (R35L_124_B21 extra))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_124_B22 extra))) ?_ ?_
  exact (R35L_124_LR15 extra)
  exact sPure_run


def R35L_259_B23 (extra : List Nat) : List Nat := extra
def R35L_259_B22 (extra : List Nat) : List Nat := 44 :: extra
def R35L_259_B21 (extra : List Nat) : List Nat := 125 :: (R35L_259_B22 extra)
def R35L_259_B20 (extra : List Nat) : List Nat := 93 :: (R35L_259_B21 extra)
def R35L_259_B19 (extra : List Nat) : List Nat := 100 :: 34 :: 58 :: 49 :: 49 :: 53 :: 56 :: 44 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 66 :: 114 :: 101 :: 97 :: 107 :: 34 :: 58 :: 48 :: 125 :: 44 :: 34 :: 99 :: 111 :: 109 :: 109 :: 101 :: 110 :: 116 :: 115 :: 95 :: 98 :: 101 :: 102 :: 111 :: 114 :: 101 :: 34 :: 58 :: 91 :: 93 :: 125 :: (R35L_259_B20 extra)
def R35L_259_B18 (extra : List Nat) : List Nat := 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 105 :: (R35L_259_B19 extra)
def R35L_259_B17 (extra : List Nat) : List Nat := 123 :: (R35L_259_B18 extra)
def R35L_259_B16 (extra : List Nat) : List Nat := 91 :: (R35L_259_B17 extra)
def R35L_259_B15 (extra : List Nat) : List Nat := 58 :: (R35L_259_B16 extra)
def R35L_259_B14 (extra : List Nat) : List Nat := 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: (R35L_259_B15 extra)
def R35L_259_B13 (extra : List Nat) : List Nat := 34 :: (R35L_259_B14 extra)
def R35L_259_B12 (extra : List Nat) : List Nat := 44 :: (R35L_259_B13 extra)
def R35L_259_B11 (extra : List Nat) : List Nat := 49 :: 53 :: (R35L_259_B12 extra)
def R35L_259_B10 (extra : List Nat) : List Nat := 50 :: (R35L_259_B11 extra)
def R35L_259_B9 (extra : List Nat) : List Nat := 58 :: (R35L_259_B10 extra)
def R35L_259_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_259_B9 extra)
def R35L_259_B7 (extra : List Nat) : List Nat := 34 :: (R35L_259_B8 extra)
def R35L_259_B6 (extra : List Nat) : List Nat := 44 :: (R35L_259_B7 extra)
def R35L_259_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_259_B6 extra)
def R35L_259_B4 (extra : List Nat) : List Nat := 123 :: (R35L_259_B5 extra)
def R35L_259_B3 (extra : List Nat) : List Nat := 58 :: (R35L_259_B4 extra)
def R35L_259_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_259_B3 extra)
def R35L_259_B1 (extra : List Nat) : List Nat := 34 :: (R35L_259_B2 extra)
def R35L_259_B0 (extra : List Nat) : List Nat := 123 :: (R35L_259_B1 extra)
def R35TAST_259 : (CBlock) := ((CBlock.mk (R35ACA_2947) ([R35ACA_2953])))
theorem R35L_259_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999932))) ((R35L_259_B0 extra)) = some ((), (R35L_259_B1 extra)) := by
  intro extra
  have h1 : (R35L_259_B0 extra) = R35ACS_2940 ++ 34 :: (R35L_259_B2 extra) := by rfl
  have h2 : (R35L_259_B1 extra) = 34 :: (R35L_259_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999932))) u) h1) (Eq.trans (hlift_R35A_2940 (R35L_259_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999932))) ((R35L_259_B1 extra)) = some ((), (R35L_259_B3 extra)) := by
  intro extra
  have h1 : (R35L_259_B1 extra) = R35ACS_2941 ++ 58 :: (R35L_259_B4 extra) := by rfl
  have h2 : (R35L_259_B3 extra) = 58 :: (R35L_259_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999932))) u) h1) (Eq.trans (hlift_R35A_2941 (R35L_259_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999932))) ((R35L_259_B3 extra)) = some ((), (R35L_259_B4 extra)) := by
  intro extra
  have h1 : (R35L_259_B3 extra) = R35ACS_2942 ++ 123 :: (R35L_259_B5 extra) := by rfl
  have h2 : (R35L_259_B4 extra) = 123 :: (R35L_259_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999932))) u) h1) (Eq.trans (hlift_R35A_2942 (R35L_259_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR3 : ∀ extra : List Nat, (cSkipVal 999932) ((R35L_259_B4 extra)) = some (R35ACA_2943, (R35L_259_B6 extra)) := by
  intro extra
  have h1 : (R35L_259_B4 extra) = R35ACS_2943 ++ 44 :: (R35L_259_B7 extra) := by rfl
  have h2 : (R35L_259_B6 extra) = 44 :: (R35L_259_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999932) u) h1) (Eq.trans (hlift_R35A_2943 (R35L_259_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_2943, r)) h2.symm))

theorem R35L_259_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999932))) ((R35L_259_B6 extra)) = some ((), (R35L_259_B7 extra)) := by
  intro extra
  have h1 : (R35L_259_B6 extra) = R35ACS_2944 ++ 34 :: (R35L_259_B8 extra) := by rfl
  have h2 : (R35L_259_B7 extra) = 34 :: (R35L_259_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999932))) u) h1) (Eq.trans (hlift_R35A_2944 (R35L_259_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999932))) ((R35L_259_B7 extra)) = some ((), (R35L_259_B9 extra)) := by
  intro extra
  have h1 : (R35L_259_B7 extra) = R35ACS_2945 ++ 58 :: (R35L_259_B10 extra) := by rfl
  have h2 : (R35L_259_B9 extra) = 58 :: (R35L_259_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999932))) u) h1) (Eq.trans (hlift_R35A_2945 (R35L_259_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999932))) ((R35L_259_B9 extra)) = some ((), (R35L_259_B10 extra)) := by
  intro extra
  have h1 : (R35L_259_B9 extra) = R35ACS_2946 ++ 50 :: (R35L_259_B11 extra) := by rfl
  have h2 : (R35L_259_B10 extra) = 50 :: (R35L_259_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999932))) u) h1) (Eq.trans (hlift_R35A_2946 (R35L_259_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR7 : ∀ extra : List Nat, (cNat 999932) ((R35L_259_B10 extra)) = some (R35ACA_2947, (R35L_259_B12 extra)) := by
  intro extra
  have h1 : (R35L_259_B10 extra) = R35ACS_2947 ++ 44 :: (R35L_259_B13 extra) := by rfl
  have h2 : (R35L_259_B12 extra) = 44 :: (R35L_259_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999932) u) h1) (Eq.trans (hlift_R35A_2947 (R35L_259_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_2947, r)) h2.symm))

theorem R35L_259_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999932))) ((R35L_259_B12 extra)) = some ((), (R35L_259_B13 extra)) := by
  intro extra
  have h1 : (R35L_259_B12 extra) = R35ACS_2948 ++ 34 :: (R35L_259_B14 extra) := by rfl
  have h2 : (R35L_259_B13 extra) = 34 :: (R35L_259_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999932))) u) h1) (Eq.trans (hlift_R35A_2948 (R35L_259_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999932))) ((R35L_259_B13 extra)) = some ((), (R35L_259_B15 extra)) := by
  intro extra
  have h1 : (R35L_259_B13 extra) = R35ACS_2949 ++ 58 :: (R35L_259_B16 extra) := by rfl
  have h2 : (R35L_259_B15 extra) = 58 :: (R35L_259_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999932))) u) h1) (Eq.trans (hlift_R35A_2949 (R35L_259_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999932))) ((R35L_259_B15 extra)) = some ((), (R35L_259_B16 extra)) := by
  intro extra
  have h1 : (R35L_259_B15 extra) = R35ACS_2950 ++ 91 :: (R35L_259_B17 extra) := by rfl
  have h2 : (R35L_259_B16 extra) = 91 :: (R35L_259_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999932))) u) h1) (Eq.trans (hlift_R35A_2950 (R35L_259_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR11 : ∀ extra : List Nat, ((sExpectLitM [91] (999932))) ((R35L_259_B16 extra)) = some ((), (R35L_259_B17 extra)) := by
  intro extra
  have h1 : (R35L_259_B16 extra) = R35ACS_2951 ++ 123 :: (R35L_259_B18 extra) := by rfl
  have h2 : (R35L_259_B17 extra) = 123 :: (R35L_259_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999932))) u) h1) (Eq.trans (hlift_R35A_2951 (R35L_259_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR12 : ∀ extra : List Nat, (sSkipWsM 999931) ((R35L_259_B17 extra)) = some ((), (R35L_259_B17 extra)) := by
  intro extra
  have h1 : (R35L_259_B17 extra) = R35ACS_2952 ++ 123 :: (R35L_259_B18 extra) := by rfl
  have h2 : (R35L_259_B17 extra) = 123 :: (R35L_259_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999931) u) h1) (Eq.trans (hlift_R35A_2952 (R35L_259_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR13 : ∀ extra : List Nat, (cStmt 999931) ((R35L_259_B17 extra)) = some (R35ACA_2953, (R35L_259_B20 extra)) := by
  intro extra
  have h1 : (R35L_259_B17 extra) = R35ACS_2953 ++ 93 :: (R35L_259_B21 extra) := by rfl
  have h2 : (R35L_259_B20 extra) = 93 :: (R35L_259_B21 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cStmt 999931) u) h1) (Eq.trans (hlift_R35A_2953 (R35L_259_B21 extra)) (congrArg (fun r : List Nat => some (R35ACA_2953, r)) h2.symm))

theorem R35L_259_LR14 : ∀ extra : List Nat, (sSkipWsM 999931) ((R35L_259_B20 extra)) = some ((), (R35L_259_B20 extra)) := by
  intro extra
  have h1 : (R35L_259_B20 extra) = R35ACS_2954 ++ 93 :: (R35L_259_B21 extra) := by rfl
  have h2 : (R35L_259_B20 extra) = 93 :: (R35L_259_B21 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999931) u) h1) (Eq.trans (hlift_R35A_2954 (R35L_259_B21 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_259_LR15 : ∀ extra : List Nat, ((sExpectLitM [125] (999932))) ((R35L_259_B21 extra)) = some ((), (R35L_259_B22 extra)) := by
  intro extra
  have h1 : (R35L_259_B21 extra) = R35ACS_2955 ++ 44 :: (R35L_259_B23 extra) := by rfl
  have h2 : (R35L_259_B22 extra) = 44 :: (R35L_259_B23 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999932))) u) h1) (Eq.trans (hlift_R35A_2955 (R35L_259_B23 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_259 : ∀ extra : List Nat, (cBlock 999933 (R35L_259_B0 extra)) = some (R35TAST_259, (R35L_259_B22 extra)) := by
  intro extra
  unfold cBlock
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B1 extra))) ?_ ?_
  exact (R35L_259_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B3 extra))) ?_ ?_
  exact (R35L_259_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B4 extra))) ?_ ?_
  exact (R35L_259_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_2943)) (r1 := ((R35L_259_B6 extra))) ?_ ?_
  exact (R35L_259_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B7 extra))) ?_ ?_
  exact (R35L_259_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B9 extra))) ?_ ?_
  exact (R35L_259_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B10 extra))) ?_ ?_
  exact (R35L_259_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_2947)) (r1 := ((R35L_259_B12 extra))) ?_ ?_
  exact (R35L_259_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B13 extra))) ?_ ?_
  exact (R35L_259_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B15 extra))) ?_ ?_
  exact (R35L_259_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B16 extra))) ?_ ?_
  exact (R35L_259_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B17 extra))) ?_ ?_
  exact (R35L_259_LR11 extra)
  try dsimp only
  refine sBind_run (a := ([R35ACA_2953])) (r1 := ((R35L_259_B21 extra))) ?_ ?_
  exact (cStmtsLoop_last (fuel := 999931) (allowEnd := true) (accRev := (([] : List CStmt))) (buf := ((R35L_259_B17 extra))) (r1 := ((R35L_259_B17 extra))) (r2 := ((R35L_259_B20 extra))) (r3 := ((R35L_259_B20 extra))) (r4 := ((R35L_259_B21 extra))) (b := 123) (d := 93) (v := R35ACA_2953) (hws := (R35L_259_LR12 extra)) (hpeek := (sPeek_run_all 123 (R35L_259_B18 extra))) (hb := (by rfl)) (hitem := (R35L_259_LR13 extra)) (hws2 := (R35L_259_LR14 extra)) (hpeek2 := (sPeek_run_all 93 (R35L_259_B21 extra))) (hcomma := (by rfl)) (hbr := (by rfl)) (hread2 := (sRead_run_all 93 (R35L_259_B21 extra))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_259_B22 extra))) ?_ ?_
  exact (R35L_259_LR15 extra)
  exact sPure_run


def R35L_131_B23 (extra : List Nat) : List Nat := extra
def R35L_131_B22 (extra : List Nat) : List Nat := 93 :: extra
def R35L_131_B21 (extra : List Nat) : List Nat := 125 :: (R35L_131_B22 extra)
def R35L_131_B20 (extra : List Nat) : List Nat := 93 :: (R35L_131_B21 extra)
def R35L_131_B19 (extra : List Nat) : List Nat := 100 :: 34 :: 58 :: 54 :: 57 :: 55 :: 44 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 116 :: 111 :: 114 :: 97 :: 103 :: 101 :: 68 :: 101 :: 97 :: 100 :: 34 :: 58 :: 49 :: 48 :: 49 :: 125 :: 44 :: 34 :: 99 :: 111 :: 109 :: 109 :: 101 :: 110 :: 116 :: 115 :: 95 :: 98 :: 101 :: 102 :: 111 :: 114 :: 101 :: 34 :: 58 :: 91 :: 93 :: 125 :: (R35L_131_B20 extra)
def R35L_131_B18 (extra : List Nat) : List Nat := 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 53 :: 55 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 50 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 53 :: 55 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 51 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 105 :: (R35L_131_B19 extra)
def R35L_131_B17 (extra : List Nat) : List Nat := 123 :: (R35L_131_B18 extra)
def R35L_131_B16 (extra : List Nat) : List Nat := 91 :: (R35L_131_B17 extra)
def R35L_131_B15 (extra : List Nat) : List Nat := 58 :: (R35L_131_B16 extra)
def R35L_131_B14 (extra : List Nat) : List Nat := 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: (R35L_131_B15 extra)
def R35L_131_B13 (extra : List Nat) : List Nat := 34 :: (R35L_131_B14 extra)
def R35L_131_B12 (extra : List Nat) : List Nat := 44 :: (R35L_131_B13 extra)
def R35L_131_B11 (extra : List Nat) : List Nat := 48 :: 50 :: (R35L_131_B12 extra)
def R35L_131_B10 (extra : List Nat) : List Nat := 49 :: (R35L_131_B11 extra)
def R35L_131_B9 (extra : List Nat) : List Nat := 58 :: (R35L_131_B10 extra)
def R35L_131_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_131_B9 extra)
def R35L_131_B7 (extra : List Nat) : List Nat := 34 :: (R35L_131_B8 extra)
def R35L_131_B6 (extra : List Nat) : List Nat := 44 :: (R35L_131_B7 extra)
def R35L_131_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 53 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 50 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 53 :: 55 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 51 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_131_B6 extra)
def R35L_131_B4 (extra : List Nat) : List Nat := 123 :: (R35L_131_B5 extra)
def R35L_131_B3 (extra : List Nat) : List Nat := 58 :: (R35L_131_B4 extra)
def R35L_131_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_131_B3 extra)
def R35L_131_B1 (extra : List Nat) : List Nat := 34 :: (R35L_131_B2 extra)
def R35L_131_B0 (extra : List Nat) : List Nat := 123 :: (R35L_131_B1 extra)
def R35TAST_131 : (CBlock) := ((CBlock.mk (R35ACA_1782) ([R35ACA_1788])))
theorem R35L_131_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999840))) ((R35L_131_B0 extra)) = some ((), (R35L_131_B1 extra)) := by
  intro extra
  have h1 : (R35L_131_B0 extra) = R35ACS_1775 ++ 34 :: (R35L_131_B2 extra) := by rfl
  have h2 : (R35L_131_B1 extra) = 34 :: (R35L_131_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999840))) u) h1) (Eq.trans (hlift_R35A_1775 (R35L_131_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999840))) ((R35L_131_B1 extra)) = some ((), (R35L_131_B3 extra)) := by
  intro extra
  have h1 : (R35L_131_B1 extra) = R35ACS_1776 ++ 58 :: (R35L_131_B4 extra) := by rfl
  have h2 : (R35L_131_B3 extra) = 58 :: (R35L_131_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999840))) u) h1) (Eq.trans (hlift_R35A_1776 (R35L_131_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999840))) ((R35L_131_B3 extra)) = some ((), (R35L_131_B4 extra)) := by
  intro extra
  have h1 : (R35L_131_B3 extra) = R35ACS_1777 ++ 123 :: (R35L_131_B5 extra) := by rfl
  have h2 : (R35L_131_B4 extra) = 123 :: (R35L_131_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999840))) u) h1) (Eq.trans (hlift_R35A_1777 (R35L_131_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR3 : ∀ extra : List Nat, (cSkipVal 999840) ((R35L_131_B4 extra)) = some (R35ACA_1778, (R35L_131_B6 extra)) := by
  intro extra
  have h1 : (R35L_131_B4 extra) = R35ACS_1778 ++ 44 :: (R35L_131_B7 extra) := by rfl
  have h2 : (R35L_131_B6 extra) = 44 :: (R35L_131_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999840) u) h1) (Eq.trans (hlift_R35A_1778 (R35L_131_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_1778, r)) h2.symm))

theorem R35L_131_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999840))) ((R35L_131_B6 extra)) = some ((), (R35L_131_B7 extra)) := by
  intro extra
  have h1 : (R35L_131_B6 extra) = R35ACS_1779 ++ 34 :: (R35L_131_B8 extra) := by rfl
  have h2 : (R35L_131_B7 extra) = 34 :: (R35L_131_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999840))) u) h1) (Eq.trans (hlift_R35A_1779 (R35L_131_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999840))) ((R35L_131_B7 extra)) = some ((), (R35L_131_B9 extra)) := by
  intro extra
  have h1 : (R35L_131_B7 extra) = R35ACS_1780 ++ 58 :: (R35L_131_B10 extra) := by rfl
  have h2 : (R35L_131_B9 extra) = 58 :: (R35L_131_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999840))) u) h1) (Eq.trans (hlift_R35A_1780 (R35L_131_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999840))) ((R35L_131_B9 extra)) = some ((), (R35L_131_B10 extra)) := by
  intro extra
  have h1 : (R35L_131_B9 extra) = R35ACS_1781 ++ 49 :: (R35L_131_B11 extra) := by rfl
  have h2 : (R35L_131_B10 extra) = 49 :: (R35L_131_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999840))) u) h1) (Eq.trans (hlift_R35A_1781 (R35L_131_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR7 : ∀ extra : List Nat, (cNat 999840) ((R35L_131_B10 extra)) = some (R35ACA_1782, (R35L_131_B12 extra)) := by
  intro extra
  have h1 : (R35L_131_B10 extra) = R35ACS_1782 ++ 44 :: (R35L_131_B13 extra) := by rfl
  have h2 : (R35L_131_B12 extra) = 44 :: (R35L_131_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999840) u) h1) (Eq.trans (hlift_R35A_1782 (R35L_131_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_1782, r)) h2.symm))

theorem R35L_131_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999840))) ((R35L_131_B12 extra)) = some ((), (R35L_131_B13 extra)) := by
  intro extra
  have h1 : (R35L_131_B12 extra) = R35ACS_1783 ++ 34 :: (R35L_131_B14 extra) := by rfl
  have h2 : (R35L_131_B13 extra) = 34 :: (R35L_131_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999840))) u) h1) (Eq.trans (hlift_R35A_1783 (R35L_131_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999840))) ((R35L_131_B13 extra)) = some ((), (R35L_131_B15 extra)) := by
  intro extra
  have h1 : (R35L_131_B13 extra) = R35ACS_1784 ++ 58 :: (R35L_131_B16 extra) := by rfl
  have h2 : (R35L_131_B15 extra) = 58 :: (R35L_131_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999840))) u) h1) (Eq.trans (hlift_R35A_1784 (R35L_131_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999840))) ((R35L_131_B15 extra)) = some ((), (R35L_131_B16 extra)) := by
  intro extra
  have h1 : (R35L_131_B15 extra) = R35ACS_1785 ++ 91 :: (R35L_131_B17 extra) := by rfl
  have h2 : (R35L_131_B16 extra) = 91 :: (R35L_131_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999840))) u) h1) (Eq.trans (hlift_R35A_1785 (R35L_131_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR11 : ∀ extra : List Nat, ((sExpectLitM [91] (999840))) ((R35L_131_B16 extra)) = some ((), (R35L_131_B17 extra)) := by
  intro extra
  have h1 : (R35L_131_B16 extra) = R35ACS_1786 ++ 123 :: (R35L_131_B18 extra) := by rfl
  have h2 : (R35L_131_B17 extra) = 123 :: (R35L_131_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999840))) u) h1) (Eq.trans (hlift_R35A_1786 (R35L_131_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR12 : ∀ extra : List Nat, (sSkipWsM 999839) ((R35L_131_B17 extra)) = some ((), (R35L_131_B17 extra)) := by
  intro extra
  have h1 : (R35L_131_B17 extra) = R35ACS_1787 ++ 123 :: (R35L_131_B18 extra) := by rfl
  have h2 : (R35L_131_B17 extra) = 123 :: (R35L_131_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999839) u) h1) (Eq.trans (hlift_R35A_1787 (R35L_131_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR13 : ∀ extra : List Nat, (cStmt 999839) ((R35L_131_B17 extra)) = some (R35ACA_1788, (R35L_131_B20 extra)) := by
  intro extra
  have h1 : (R35L_131_B17 extra) = R35ACS_1788 ++ 93 :: (R35L_131_B21 extra) := by rfl
  have h2 : (R35L_131_B20 extra) = 93 :: (R35L_131_B21 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cStmt 999839) u) h1) (Eq.trans (hlift_R35A_1788 (R35L_131_B21 extra)) (congrArg (fun r : List Nat => some (R35ACA_1788, r)) h2.symm))

theorem R35L_131_LR14 : ∀ extra : List Nat, (sSkipWsM 999839) ((R35L_131_B20 extra)) = some ((), (R35L_131_B20 extra)) := by
  intro extra
  have h1 : (R35L_131_B20 extra) = R35ACS_1789 ++ 93 :: (R35L_131_B21 extra) := by rfl
  have h2 : (R35L_131_B20 extra) = 93 :: (R35L_131_B21 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999839) u) h1) (Eq.trans (hlift_R35A_1789 (R35L_131_B21 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_131_LR15 : ∀ extra : List Nat, ((sExpectLitM [125] (999840))) ((R35L_131_B21 extra)) = some ((), (R35L_131_B22 extra)) := by
  intro extra
  have h1 : (R35L_131_B21 extra) = R35ACS_1790 ++ 93 :: (R35L_131_B23 extra) := by rfl
  have h2 : (R35L_131_B22 extra) = 93 :: (R35L_131_B23 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999840))) u) h1) (Eq.trans (hlift_R35A_1790 (R35L_131_B23 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_131 : ∀ extra : List Nat, (cBlock 999841 (R35L_131_B0 extra)) = some (R35TAST_131, (R35L_131_B22 extra)) := by
  intro extra
  unfold cBlock
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B1 extra))) ?_ ?_
  exact (R35L_131_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B3 extra))) ?_ ?_
  exact (R35L_131_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B4 extra))) ?_ ?_
  exact (R35L_131_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_1778)) (r1 := ((R35L_131_B6 extra))) ?_ ?_
  exact (R35L_131_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B7 extra))) ?_ ?_
  exact (R35L_131_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B9 extra))) ?_ ?_
  exact (R35L_131_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B10 extra))) ?_ ?_
  exact (R35L_131_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_1782)) (r1 := ((R35L_131_B12 extra))) ?_ ?_
  exact (R35L_131_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B13 extra))) ?_ ?_
  exact (R35L_131_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B15 extra))) ?_ ?_
  exact (R35L_131_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B16 extra))) ?_ ?_
  exact (R35L_131_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B17 extra))) ?_ ?_
  exact (R35L_131_LR11 extra)
  try dsimp only
  refine sBind_run (a := ([R35ACA_1788])) (r1 := ((R35L_131_B21 extra))) ?_ ?_
  exact (cStmtsLoop_last (fuel := 999839) (allowEnd := true) (accRev := (([] : List CStmt))) (buf := ((R35L_131_B17 extra))) (r1 := ((R35L_131_B17 extra))) (r2 := ((R35L_131_B20 extra))) (r3 := ((R35L_131_B20 extra))) (r4 := ((R35L_131_B21 extra))) (b := 123) (d := 93) (v := R35ACA_1788) (hws := (R35L_131_LR12 extra)) (hpeek := (sPeek_run_all 123 (R35L_131_B18 extra))) (hb := (by rfl)) (hitem := (R35L_131_LR13 extra)) (hws2 := (R35L_131_LR14 extra)) (hpeek2 := (sPeek_run_all 93 (R35L_131_B21 extra))) (hcomma := (by rfl)) (hbr := (by rfl)) (hread2 := (sRead_run_all 93 (R35L_131_B21 extra))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_131_B22 extra))) ?_ ?_
  exact (R35L_131_LR15 extra)
  exact sPure_run

end MirAlloc
