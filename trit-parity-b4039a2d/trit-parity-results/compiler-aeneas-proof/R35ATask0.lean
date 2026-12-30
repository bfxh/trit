import R35ALeavesAll

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35L_113_B19 (extra : List Nat) : List Nat := extra
def R35L_113_B18 (extra : List Nat) : List Nat := 44 :: extra
def R35L_113_B17 (extra : List Nat) : List Nat := 125 :: (R35L_113_B18 extra)
def R35L_113_B16 (extra : List Nat) : List Nat := 93 :: (R35L_113_B17 extra)
def R35L_113_B15 (extra : List Nat) : List Nat := 91 :: (R35L_113_B16 extra)
def R35L_113_B14 (extra : List Nat) : List Nat := 58 :: (R35L_113_B15 extra)
def R35L_113_B13 (extra : List Nat) : List Nat := 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: (R35L_113_B14 extra)
def R35L_113_B12 (extra : List Nat) : List Nat := 34 :: (R35L_113_B13 extra)
def R35L_113_B11 (extra : List Nat) : List Nat := 44 :: (R35L_113_B12 extra)
def R35L_113_B10 (extra : List Nat) : List Nat := 52 :: (R35L_113_B11 extra)
def R35L_113_B9 (extra : List Nat) : List Nat := 58 :: (R35L_113_B10 extra)
def R35L_113_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_113_B9 extra)
def R35L_113_B7 (extra : List Nat) : List Nat := 34 :: (R35L_113_B8 extra)
def R35L_113_B6 (extra : List Nat) : List Nat := 44 :: (R35L_113_B7 extra)
def R35L_113_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 50 :: 55 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 56 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 50 :: 55 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 50 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_113_B6 extra)
def R35L_113_B4 (extra : List Nat) : List Nat := 123 :: (R35L_113_B5 extra)
def R35L_113_B3 (extra : List Nat) : List Nat := 58 :: (R35L_113_B4 extra)
def R35L_113_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_113_B3 extra)
def R35L_113_B1 (extra : List Nat) : List Nat := 34 :: (R35L_113_B2 extra)
def R35L_113_B0 (extra : List Nat) : List Nat := 123 :: (R35L_113_B1 extra)
def R35TAST_113 : (CBlock) := ((CBlock.mk (R35ACA_444) ([])))
theorem R35L_113_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999981))) ((R35L_113_B0 extra)) = some ((), (R35L_113_B1 extra)) := by
  intro extra
  have h1 : (R35L_113_B0 extra) = R35ACS_437 ++ 34 :: (R35L_113_B2 extra) := by rfl
  have h2 : (R35L_113_B1 extra) = 34 :: (R35L_113_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999981))) u) h1) (Eq.trans (hlift_R35A_437 (R35L_113_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999981))) ((R35L_113_B1 extra)) = some ((), (R35L_113_B3 extra)) := by
  intro extra
  have h1 : (R35L_113_B1 extra) = R35ACS_438 ++ 58 :: (R35L_113_B4 extra) := by rfl
  have h2 : (R35L_113_B3 extra) = 58 :: (R35L_113_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999981))) u) h1) (Eq.trans (hlift_R35A_438 (R35L_113_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999981))) ((R35L_113_B3 extra)) = some ((), (R35L_113_B4 extra)) := by
  intro extra
  have h1 : (R35L_113_B3 extra) = R35ACS_439 ++ 123 :: (R35L_113_B5 extra) := by rfl
  have h2 : (R35L_113_B4 extra) = 123 :: (R35L_113_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999981))) u) h1) (Eq.trans (hlift_R35A_439 (R35L_113_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR3 : ∀ extra : List Nat, (cSkipVal 999981) ((R35L_113_B4 extra)) = some (R35ACA_440, (R35L_113_B6 extra)) := by
  intro extra
  have h1 : (R35L_113_B4 extra) = R35ACS_440 ++ 44 :: (R35L_113_B7 extra) := by rfl
  have h2 : (R35L_113_B6 extra) = 44 :: (R35L_113_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999981) u) h1) (Eq.trans (hlift_R35A_440 (R35L_113_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_440, r)) h2.symm))

theorem R35L_113_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999981))) ((R35L_113_B6 extra)) = some ((), (R35L_113_B7 extra)) := by
  intro extra
  have h1 : (R35L_113_B6 extra) = R35ACS_441 ++ 34 :: (R35L_113_B8 extra) := by rfl
  have h2 : (R35L_113_B7 extra) = 34 :: (R35L_113_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999981))) u) h1) (Eq.trans (hlift_R35A_441 (R35L_113_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999981))) ((R35L_113_B7 extra)) = some ((), (R35L_113_B9 extra)) := by
  intro extra
  have h1 : (R35L_113_B7 extra) = R35ACS_442 ++ 58 :: (R35L_113_B10 extra) := by rfl
  have h2 : (R35L_113_B9 extra) = 58 :: (R35L_113_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999981))) u) h1) (Eq.trans (hlift_R35A_442 (R35L_113_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999981))) ((R35L_113_B9 extra)) = some ((), (R35L_113_B10 extra)) := by
  intro extra
  have h1 : (R35L_113_B9 extra) = R35ACS_443 ++ 52 :: (R35L_113_B11 extra) := by rfl
  have h2 : (R35L_113_B10 extra) = 52 :: (R35L_113_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999981))) u) h1) (Eq.trans (hlift_R35A_443 (R35L_113_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR7 : ∀ extra : List Nat, (cNat 999981) ((R35L_113_B10 extra)) = some (R35ACA_444, (R35L_113_B11 extra)) := by
  intro extra
  have h1 : (R35L_113_B10 extra) = R35ACS_444 ++ 44 :: (R35L_113_B12 extra) := by rfl
  have h2 : (R35L_113_B11 extra) = 44 :: (R35L_113_B12 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999981) u) h1) (Eq.trans (hlift_R35A_444 (R35L_113_B12 extra)) (congrArg (fun r : List Nat => some (R35ACA_444, r)) h2.symm))

theorem R35L_113_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999981))) ((R35L_113_B11 extra)) = some ((), (R35L_113_B12 extra)) := by
  intro extra
  have h1 : (R35L_113_B11 extra) = R35ACS_445 ++ 34 :: (R35L_113_B13 extra) := by rfl
  have h2 : (R35L_113_B12 extra) = 34 :: (R35L_113_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999981))) u) h1) (Eq.trans (hlift_R35A_445 (R35L_113_B13 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999981))) ((R35L_113_B12 extra)) = some ((), (R35L_113_B14 extra)) := by
  intro extra
  have h1 : (R35L_113_B12 extra) = R35ACS_446 ++ 58 :: (R35L_113_B15 extra) := by rfl
  have h2 : (R35L_113_B14 extra) = 58 :: (R35L_113_B15 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999981))) u) h1) (Eq.trans (hlift_R35A_446 (R35L_113_B15 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999981))) ((R35L_113_B14 extra)) = some ((), (R35L_113_B15 extra)) := by
  intro extra
  have h1 : (R35L_113_B14 extra) = R35ACS_447 ++ 91 :: (R35L_113_B16 extra) := by rfl
  have h2 : (R35L_113_B15 extra) = 91 :: (R35L_113_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999981))) u) h1) (Eq.trans (hlift_R35A_447 (R35L_113_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR11 : ∀ extra : List Nat, ((sExpectLitM [91] (999981))) ((R35L_113_B15 extra)) = some ((), (R35L_113_B16 extra)) := by
  intro extra
  have h1 : (R35L_113_B15 extra) = R35ACS_448 ++ 93 :: (R35L_113_B17 extra) := by rfl
  have h2 : (R35L_113_B16 extra) = 93 :: (R35L_113_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999981))) u) h1) (Eq.trans (hlift_R35A_448 (R35L_113_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR12 : ∀ extra : List Nat, (sSkipWsM 999980) ((R35L_113_B16 extra)) = some ((), (R35L_113_B16 extra)) := by
  intro extra
  have h1 : (R35L_113_B16 extra) = R35ACS_449 ++ 93 :: (R35L_113_B17 extra) := by rfl
  have h2 : (R35L_113_B16 extra) = 93 :: (R35L_113_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999980) u) h1) (Eq.trans (hlift_R35A_449 (R35L_113_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_113_LR13 : ∀ extra : List Nat, ((sExpectLitM [125] (999981))) ((R35L_113_B17 extra)) = some ((), (R35L_113_B18 extra)) := by
  intro extra
  have h1 : (R35L_113_B17 extra) = R35ACS_450 ++ 44 :: (R35L_113_B19 extra) := by rfl
  have h2 : (R35L_113_B18 extra) = 44 :: (R35L_113_B19 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999981))) u) h1) (Eq.trans (hlift_R35A_450 (R35L_113_B19 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_113 : ∀ extra : List Nat, (cBlock 999982 (R35L_113_B0 extra)) = some (R35TAST_113, (R35L_113_B18 extra)) := by
  intro extra
  unfold cBlock
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B1 extra))) ?_ ?_
  exact (R35L_113_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B3 extra))) ?_ ?_
  exact (R35L_113_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B4 extra))) ?_ ?_
  exact (R35L_113_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_440)) (r1 := ((R35L_113_B6 extra))) ?_ ?_
  exact (R35L_113_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B7 extra))) ?_ ?_
  exact (R35L_113_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B9 extra))) ?_ ?_
  exact (R35L_113_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B10 extra))) ?_ ?_
  exact (R35L_113_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_444)) (r1 := ((R35L_113_B11 extra))) ?_ ?_
  exact (R35L_113_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B12 extra))) ?_ ?_
  exact (R35L_113_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B15 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B14 extra))) ?_ ?_
  exact (R35L_113_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B15 extra))) ?_ ?_
  exact (R35L_113_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B16 extra))) ?_ ?_
  exact (R35L_113_LR11 extra)
  try dsimp only
  refine sBind_run (a := ([])) (r1 := ((R35L_113_B17 extra))) ?_ ?_
  exact (cStmtsLoop_end (fuel := 999980) (allowEnd := true) (accRev := (([] : List CStmt))) (buf := ((R35L_113_B16 extra))) (r1 := ((R35L_113_B16 extra))) (r2 := ((R35L_113_B17 extra))) (hws := (R35L_113_LR12 extra)) (hpeek := (sPeek_run_all 93 (R35L_113_B17 extra))) (hb := (by rfl)) (hread := (sRead_run_all 93 (R35L_113_B17 extra))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_113_B18 extra))) ?_ ?_
  exact (R35L_113_LR13 extra)
  exact sPure_run


def R35L_125_B20 (extra : List Nat) : List Nat := extra
def R35L_125_B19 (extra : List Nat) : List Nat := 93 :: extra
def R35L_125_B18 (extra : List Nat) : List Nat := 125 :: (R35L_125_B19 extra)
def R35L_125_B17 (extra : List Nat) : List Nat := 93 :: (R35L_125_B18 extra)
def R35L_125_B16 (extra : List Nat) : List Nat := 91 :: (R35L_125_B17 extra)
def R35L_125_B15 (extra : List Nat) : List Nat := 58 :: (R35L_125_B16 extra)
def R35L_125_B14 (extra : List Nat) : List Nat := 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: (R35L_125_B15 extra)
def R35L_125_B13 (extra : List Nat) : List Nat := 34 :: (R35L_125_B14 extra)
def R35L_125_B12 (extra : List Nat) : List Nat := 44 :: (R35L_125_B13 extra)
def R35L_125_B11 (extra : List Nat) : List Nat := 51 :: (R35L_125_B12 extra)
def R35L_125_B10 (extra : List Nat) : List Nat := 53 :: (R35L_125_B11 extra)
def R35L_125_B9 (extra : List Nat) : List Nat := 58 :: (R35L_125_B10 extra)
def R35L_125_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_125_B9 extra)
def R35L_125_B7 (extra : List Nat) : List Nat := 34 :: (R35L_125_B8 extra)
def R35L_125_B6 (extra : List Nat) : List Nat := 44 :: (R35L_125_B7 extra)
def R35L_125_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_125_B6 extra)
def R35L_125_B4 (extra : List Nat) : List Nat := 123 :: (R35L_125_B5 extra)
def R35L_125_B3 (extra : List Nat) : List Nat := 58 :: (R35L_125_B4 extra)
def R35L_125_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_125_B3 extra)
def R35L_125_B1 (extra : List Nat) : List Nat := 34 :: (R35L_125_B2 extra)
def R35L_125_B0 (extra : List Nat) : List Nat := 123 :: (R35L_125_B1 extra)
def R35TAST_125 : (CBlock) := ((CBlock.mk (R35ACA_935) ([])))
theorem R35L_125_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999931))) ((R35L_125_B0 extra)) = some ((), (R35L_125_B1 extra)) := by
  intro extra
  have h1 : (R35L_125_B0 extra) = R35ACS_928 ++ 34 :: (R35L_125_B2 extra) := by rfl
  have h2 : (R35L_125_B1 extra) = 34 :: (R35L_125_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999931))) u) h1) (Eq.trans (hlift_R35A_928 (R35L_125_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999931))) ((R35L_125_B1 extra)) = some ((), (R35L_125_B3 extra)) := by
  intro extra
  have h1 : (R35L_125_B1 extra) = R35ACS_929 ++ 58 :: (R35L_125_B4 extra) := by rfl
  have h2 : (R35L_125_B3 extra) = 58 :: (R35L_125_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999931))) u) h1) (Eq.trans (hlift_R35A_929 (R35L_125_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999931))) ((R35L_125_B3 extra)) = some ((), (R35L_125_B4 extra)) := by
  intro extra
  have h1 : (R35L_125_B3 extra) = R35ACS_930 ++ 123 :: (R35L_125_B5 extra) := by rfl
  have h2 : (R35L_125_B4 extra) = 123 :: (R35L_125_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999931))) u) h1) (Eq.trans (hlift_R35A_930 (R35L_125_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR3 : ∀ extra : List Nat, (cSkipVal 999931) ((R35L_125_B4 extra)) = some (R35ACA_931, (R35L_125_B6 extra)) := by
  intro extra
  have h1 : (R35L_125_B4 extra) = R35ACS_931 ++ 44 :: (R35L_125_B7 extra) := by rfl
  have h2 : (R35L_125_B6 extra) = 44 :: (R35L_125_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999931) u) h1) (Eq.trans (hlift_R35A_931 (R35L_125_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_931, r)) h2.symm))

theorem R35L_125_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999931))) ((R35L_125_B6 extra)) = some ((), (R35L_125_B7 extra)) := by
  intro extra
  have h1 : (R35L_125_B6 extra) = R35ACS_932 ++ 34 :: (R35L_125_B8 extra) := by rfl
  have h2 : (R35L_125_B7 extra) = 34 :: (R35L_125_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999931))) u) h1) (Eq.trans (hlift_R35A_932 (R35L_125_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999931))) ((R35L_125_B7 extra)) = some ((), (R35L_125_B9 extra)) := by
  intro extra
  have h1 : (R35L_125_B7 extra) = R35ACS_933 ++ 58 :: (R35L_125_B10 extra) := by rfl
  have h2 : (R35L_125_B9 extra) = 58 :: (R35L_125_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999931))) u) h1) (Eq.trans (hlift_R35A_933 (R35L_125_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999931))) ((R35L_125_B9 extra)) = some ((), (R35L_125_B10 extra)) := by
  intro extra
  have h1 : (R35L_125_B9 extra) = R35ACS_934 ++ 53 :: (R35L_125_B11 extra) := by rfl
  have h2 : (R35L_125_B10 extra) = 53 :: (R35L_125_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999931))) u) h1) (Eq.trans (hlift_R35A_934 (R35L_125_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR7 : ∀ extra : List Nat, (cNat 999931) ((R35L_125_B10 extra)) = some (R35ACA_935, (R35L_125_B12 extra)) := by
  intro extra
  have h1 : (R35L_125_B10 extra) = R35ACS_935 ++ 44 :: (R35L_125_B13 extra) := by rfl
  have h2 : (R35L_125_B12 extra) = 44 :: (R35L_125_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999931) u) h1) (Eq.trans (hlift_R35A_935 (R35L_125_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_935, r)) h2.symm))

theorem R35L_125_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999931))) ((R35L_125_B12 extra)) = some ((), (R35L_125_B13 extra)) := by
  intro extra
  have h1 : (R35L_125_B12 extra) = R35ACS_936 ++ 34 :: (R35L_125_B14 extra) := by rfl
  have h2 : (R35L_125_B13 extra) = 34 :: (R35L_125_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999931))) u) h1) (Eq.trans (hlift_R35A_936 (R35L_125_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999931))) ((R35L_125_B13 extra)) = some ((), (R35L_125_B15 extra)) := by
  intro extra
  have h1 : (R35L_125_B13 extra) = R35ACS_937 ++ 58 :: (R35L_125_B16 extra) := by rfl
  have h2 : (R35L_125_B15 extra) = 58 :: (R35L_125_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999931))) u) h1) (Eq.trans (hlift_R35A_937 (R35L_125_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999931))) ((R35L_125_B15 extra)) = some ((), (R35L_125_B16 extra)) := by
  intro extra
  have h1 : (R35L_125_B15 extra) = R35ACS_938 ++ 91 :: (R35L_125_B17 extra) := by rfl
  have h2 : (R35L_125_B16 extra) = 91 :: (R35L_125_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999931))) u) h1) (Eq.trans (hlift_R35A_938 (R35L_125_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR11 : ∀ extra : List Nat, ((sExpectLitM [91] (999931))) ((R35L_125_B16 extra)) = some ((), (R35L_125_B17 extra)) := by
  intro extra
  have h1 : (R35L_125_B16 extra) = R35ACS_939 ++ 93 :: (R35L_125_B18 extra) := by rfl
  have h2 : (R35L_125_B17 extra) = 93 :: (R35L_125_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999931))) u) h1) (Eq.trans (hlift_R35A_939 (R35L_125_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR12 : ∀ extra : List Nat, (sSkipWsM 999930) ((R35L_125_B17 extra)) = some ((), (R35L_125_B17 extra)) := by
  intro extra
  have h1 : (R35L_125_B17 extra) = R35ACS_940 ++ 93 :: (R35L_125_B18 extra) := by rfl
  have h2 : (R35L_125_B17 extra) = 93 :: (R35L_125_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999930) u) h1) (Eq.trans (hlift_R35A_940 (R35L_125_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_125_LR13 : ∀ extra : List Nat, ((sExpectLitM [125] (999931))) ((R35L_125_B18 extra)) = some ((), (R35L_125_B19 extra)) := by
  intro extra
  have h1 : (R35L_125_B18 extra) = R35ACS_941 ++ 93 :: (R35L_125_B20 extra) := by rfl
  have h2 : (R35L_125_B19 extra) = 93 :: (R35L_125_B20 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999931))) u) h1) (Eq.trans (hlift_R35A_941 (R35L_125_B20 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_125 : ∀ extra : List Nat, (cBlock 999932 (R35L_125_B0 extra)) = some (R35TAST_125, (R35L_125_B19 extra)) := by
  intro extra
  unfold cBlock
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B1 extra))) ?_ ?_
  exact (R35L_125_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B3 extra))) ?_ ?_
  exact (R35L_125_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B4 extra))) ?_ ?_
  exact (R35L_125_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_931)) (r1 := ((R35L_125_B6 extra))) ?_ ?_
  exact (R35L_125_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B7 extra))) ?_ ?_
  exact (R35L_125_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B9 extra))) ?_ ?_
  exact (R35L_125_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B10 extra))) ?_ ?_
  exact (R35L_125_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_935)) (r1 := ((R35L_125_B12 extra))) ?_ ?_
  exact (R35L_125_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B13 extra))) ?_ ?_
  exact (R35L_125_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B15 extra))) ?_ ?_
  exact (R35L_125_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B16 extra))) ?_ ?_
  exact (R35L_125_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B17 extra))) ?_ ?_
  exact (R35L_125_LR11 extra)
  try dsimp only
  refine sBind_run (a := ([])) (r1 := ((R35L_125_B18 extra))) ?_ ?_
  exact (cStmtsLoop_end (fuel := 999930) (allowEnd := true) (accRev := (([] : List CStmt))) (buf := ((R35L_125_B17 extra))) (r1 := ((R35L_125_B17 extra))) (r2 := ((R35L_125_B18 extra))) (hws := (R35L_125_LR12 extra)) (hpeek := (sPeek_run_all 93 (R35L_125_B18 extra))) (hb := (by rfl)) (hread := (sRead_run_all 93 (R35L_125_B18 extra))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_125_B19 extra))) ?_ ?_
  exact (R35L_125_LR13 extra)
  exact sPure_run


def R35L_248_B20 (extra : List Nat) : List Nat := extra
def R35L_248_B19 (extra : List Nat) : List Nat := 44 :: extra
def R35L_248_B18 (extra : List Nat) : List Nat := 125 :: (R35L_248_B19 extra)
def R35L_248_B17 (extra : List Nat) : List Nat := 93 :: (R35L_248_B18 extra)
def R35L_248_B16 (extra : List Nat) : List Nat := 91 :: (R35L_248_B17 extra)
def R35L_248_B15 (extra : List Nat) : List Nat := 58 :: (R35L_248_B16 extra)
def R35L_248_B14 (extra : List Nat) : List Nat := 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: (R35L_248_B15 extra)
def R35L_248_B13 (extra : List Nat) : List Nat := 34 :: (R35L_248_B14 extra)
def R35L_248_B12 (extra : List Nat) : List Nat := 44 :: (R35L_248_B13 extra)
def R35L_248_B11 (extra : List Nat) : List Nat := 54 :: 55 :: (R35L_248_B12 extra)
def R35L_248_B10 (extra : List Nat) : List Nat := 49 :: (R35L_248_B11 extra)
def R35L_248_B9 (extra : List Nat) : List Nat := 58 :: (R35L_248_B10 extra)
def R35L_248_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_248_B9 extra)
def R35L_248_B7 (extra : List Nat) : List Nat := 34 :: (R35L_248_B8 extra)
def R35L_248_B6 (extra : List Nat) : List Nat := 44 :: (R35L_248_B7 extra)
def R35L_248_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 54 :: 56 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 56 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 54 :: 56 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 50 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_248_B6 extra)
def R35L_248_B4 (extra : List Nat) : List Nat := 123 :: (R35L_248_B5 extra)
def R35L_248_B3 (extra : List Nat) : List Nat := 58 :: (R35L_248_B4 extra)
def R35L_248_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_248_B3 extra)
def R35L_248_B1 (extra : List Nat) : List Nat := 34 :: (R35L_248_B2 extra)
def R35L_248_B0 (extra : List Nat) : List Nat := 123 :: (R35L_248_B1 extra)
def R35TAST_248 : (CBlock) := ((CBlock.mk (R35ACA_2474) ([])))
theorem R35L_248_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999981))) ((R35L_248_B0 extra)) = some ((), (R35L_248_B1 extra)) := by
  intro extra
  have h1 : (R35L_248_B0 extra) = R35ACS_2467 ++ 34 :: (R35L_248_B2 extra) := by rfl
  have h2 : (R35L_248_B1 extra) = 34 :: (R35L_248_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999981))) u) h1) (Eq.trans (hlift_R35A_2467 (R35L_248_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999981))) ((R35L_248_B1 extra)) = some ((), (R35L_248_B3 extra)) := by
  intro extra
  have h1 : (R35L_248_B1 extra) = R35ACS_2468 ++ 58 :: (R35L_248_B4 extra) := by rfl
  have h2 : (R35L_248_B3 extra) = 58 :: (R35L_248_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999981))) u) h1) (Eq.trans (hlift_R35A_2468 (R35L_248_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999981))) ((R35L_248_B3 extra)) = some ((), (R35L_248_B4 extra)) := by
  intro extra
  have h1 : (R35L_248_B3 extra) = R35ACS_2469 ++ 123 :: (R35L_248_B5 extra) := by rfl
  have h2 : (R35L_248_B4 extra) = 123 :: (R35L_248_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999981))) u) h1) (Eq.trans (hlift_R35A_2469 (R35L_248_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR3 : ∀ extra : List Nat, (cSkipVal 999981) ((R35L_248_B4 extra)) = some (R35ACA_2470, (R35L_248_B6 extra)) := by
  intro extra
  have h1 : (R35L_248_B4 extra) = R35ACS_2470 ++ 44 :: (R35L_248_B7 extra) := by rfl
  have h2 : (R35L_248_B6 extra) = 44 :: (R35L_248_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999981) u) h1) (Eq.trans (hlift_R35A_2470 (R35L_248_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_2470, r)) h2.symm))

theorem R35L_248_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999981))) ((R35L_248_B6 extra)) = some ((), (R35L_248_B7 extra)) := by
  intro extra
  have h1 : (R35L_248_B6 extra) = R35ACS_2471 ++ 34 :: (R35L_248_B8 extra) := by rfl
  have h2 : (R35L_248_B7 extra) = 34 :: (R35L_248_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999981))) u) h1) (Eq.trans (hlift_R35A_2471 (R35L_248_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999981))) ((R35L_248_B7 extra)) = some ((), (R35L_248_B9 extra)) := by
  intro extra
  have h1 : (R35L_248_B7 extra) = R35ACS_2472 ++ 58 :: (R35L_248_B10 extra) := by rfl
  have h2 : (R35L_248_B9 extra) = 58 :: (R35L_248_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999981))) u) h1) (Eq.trans (hlift_R35A_2472 (R35L_248_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999981))) ((R35L_248_B9 extra)) = some ((), (R35L_248_B10 extra)) := by
  intro extra
  have h1 : (R35L_248_B9 extra) = R35ACS_2473 ++ 49 :: (R35L_248_B11 extra) := by rfl
  have h2 : (R35L_248_B10 extra) = 49 :: (R35L_248_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999981))) u) h1) (Eq.trans (hlift_R35A_2473 (R35L_248_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR7 : ∀ extra : List Nat, (cNat 999981) ((R35L_248_B10 extra)) = some (R35ACA_2474, (R35L_248_B12 extra)) := by
  intro extra
  have h1 : (R35L_248_B10 extra) = R35ACS_2474 ++ 44 :: (R35L_248_B13 extra) := by rfl
  have h2 : (R35L_248_B12 extra) = 44 :: (R35L_248_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999981) u) h1) (Eq.trans (hlift_R35A_2474 (R35L_248_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_2474, r)) h2.symm))

theorem R35L_248_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999981))) ((R35L_248_B12 extra)) = some ((), (R35L_248_B13 extra)) := by
  intro extra
  have h1 : (R35L_248_B12 extra) = R35ACS_2475 ++ 34 :: (R35L_248_B14 extra) := by rfl
  have h2 : (R35L_248_B13 extra) = 34 :: (R35L_248_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999981))) u) h1) (Eq.trans (hlift_R35A_2475 (R35L_248_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999981))) ((R35L_248_B13 extra)) = some ((), (R35L_248_B15 extra)) := by
  intro extra
  have h1 : (R35L_248_B13 extra) = R35ACS_2476 ++ 58 :: (R35L_248_B16 extra) := by rfl
  have h2 : (R35L_248_B15 extra) = 58 :: (R35L_248_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999981))) u) h1) (Eq.trans (hlift_R35A_2476 (R35L_248_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999981))) ((R35L_248_B15 extra)) = some ((), (R35L_248_B16 extra)) := by
  intro extra
  have h1 : (R35L_248_B15 extra) = R35ACS_2477 ++ 91 :: (R35L_248_B17 extra) := by rfl
  have h2 : (R35L_248_B16 extra) = 91 :: (R35L_248_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999981))) u) h1) (Eq.trans (hlift_R35A_2477 (R35L_248_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR11 : ∀ extra : List Nat, ((sExpectLitM [91] (999981))) ((R35L_248_B16 extra)) = some ((), (R35L_248_B17 extra)) := by
  intro extra
  have h1 : (R35L_248_B16 extra) = R35ACS_2478 ++ 93 :: (R35L_248_B18 extra) := by rfl
  have h2 : (R35L_248_B17 extra) = 93 :: (R35L_248_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999981))) u) h1) (Eq.trans (hlift_R35A_2478 (R35L_248_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR12 : ∀ extra : List Nat, (sSkipWsM 999980) ((R35L_248_B17 extra)) = some ((), (R35L_248_B17 extra)) := by
  intro extra
  have h1 : (R35L_248_B17 extra) = R35ACS_2479 ++ 93 :: (R35L_248_B18 extra) := by rfl
  have h2 : (R35L_248_B17 extra) = 93 :: (R35L_248_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999980) u) h1) (Eq.trans (hlift_R35A_2479 (R35L_248_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_248_LR13 : ∀ extra : List Nat, ((sExpectLitM [125] (999981))) ((R35L_248_B18 extra)) = some ((), (R35L_248_B19 extra)) := by
  intro extra
  have h1 : (R35L_248_B18 extra) = R35ACS_2480 ++ 44 :: (R35L_248_B20 extra) := by rfl
  have h2 : (R35L_248_B19 extra) = 44 :: (R35L_248_B20 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999981))) u) h1) (Eq.trans (hlift_R35A_2480 (R35L_248_B20 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_248 : ∀ extra : List Nat, (cBlock 999982 (R35L_248_B0 extra)) = some (R35TAST_248, (R35L_248_B19 extra)) := by
  intro extra
  unfold cBlock
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B1 extra))) ?_ ?_
  exact (R35L_248_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B3 extra))) ?_ ?_
  exact (R35L_248_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B4 extra))) ?_ ?_
  exact (R35L_248_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_2470)) (r1 := ((R35L_248_B6 extra))) ?_ ?_
  exact (R35L_248_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B7 extra))) ?_ ?_
  exact (R35L_248_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B9 extra))) ?_ ?_
  exact (R35L_248_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B10 extra))) ?_ ?_
  exact (R35L_248_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_2474)) (r1 := ((R35L_248_B12 extra))) ?_ ?_
  exact (R35L_248_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B13 extra))) ?_ ?_
  exact (R35L_248_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B15 extra))) ?_ ?_
  exact (R35L_248_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B16 extra))) ?_ ?_
  exact (R35L_248_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B17 extra))) ?_ ?_
  exact (R35L_248_LR11 extra)
  try dsimp only
  refine sBind_run (a := ([])) (r1 := ((R35L_248_B18 extra))) ?_ ?_
  exact (cStmtsLoop_end (fuel := 999980) (allowEnd := true) (accRev := (([] : List CStmt))) (buf := ((R35L_248_B17 extra))) (r1 := ((R35L_248_B17 extra))) (r2 := ((R35L_248_B18 extra))) (hws := (R35L_248_LR12 extra)) (hpeek := (sPeek_run_all 93 (R35L_248_B18 extra))) (hb := (by rfl)) (hread := (sRead_run_all 93 (R35L_248_B18 extra))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_248_B19 extra))) ?_ ?_
  exact (R35L_248_LR13 extra)
  exact sPure_run


def R35L_288_B20 (extra : List Nat) : List Nat := extra
def R35L_288_B19 (extra : List Nat) : List Nat := 44 :: extra
def R35L_288_B18 (extra : List Nat) : List Nat := 125 :: (R35L_288_B19 extra)
def R35L_288_B17 (extra : List Nat) : List Nat := 93 :: (R35L_288_B18 extra)
def R35L_288_B16 (extra : List Nat) : List Nat := 91 :: (R35L_288_B17 extra)
def R35L_288_B15 (extra : List Nat) : List Nat := 58 :: (R35L_288_B16 extra)
def R35L_288_B14 (extra : List Nat) : List Nat := 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: (R35L_288_B15 extra)
def R35L_288_B13 (extra : List Nat) : List Nat := 34 :: (R35L_288_B14 extra)
def R35L_288_B12 (extra : List Nat) : List Nat := 44 :: (R35L_288_B13 extra)
def R35L_288_B11 (extra : List Nat) : List Nat := 51 :: 53 :: (R35L_288_B12 extra)
def R35L_288_B10 (extra : List Nat) : List Nat := 51 :: (R35L_288_B11 extra)
def R35L_288_B9 (extra : List Nat) : List Nat := 58 :: (R35L_288_B10 extra)
def R35L_288_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_288_B9 extra)
def R35L_288_B7 (extra : List Nat) : List Nat := 34 :: (R35L_288_B8 extra)
def R35L_288_B6 (extra : List Nat) : List Nat := 44 :: (R35L_288_B7 extra)
def R35L_288_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 50 :: 56 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 52 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 50 :: 56 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 56 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_288_B6 extra)
def R35L_288_B4 (extra : List Nat) : List Nat := 123 :: (R35L_288_B5 extra)
def R35L_288_B3 (extra : List Nat) : List Nat := 58 :: (R35L_288_B4 extra)
def R35L_288_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_288_B3 extra)
def R35L_288_B1 (extra : List Nat) : List Nat := 34 :: (R35L_288_B2 extra)
def R35L_288_B0 (extra : List Nat) : List Nat := 123 :: (R35L_288_B1 extra)
def R35TAST_288 : (CBlock) := ((CBlock.mk (R35ACA_4403) ([])))
theorem R35L_288_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999986))) ((R35L_288_B0 extra)) = some ((), (R35L_288_B1 extra)) := by
  intro extra
  have h1 : (R35L_288_B0 extra) = R35ACS_4396 ++ 34 :: (R35L_288_B2 extra) := by rfl
  have h2 : (R35L_288_B1 extra) = 34 :: (R35L_288_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999986))) u) h1) (Eq.trans (hlift_R35A_4396 (R35L_288_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999986))) ((R35L_288_B1 extra)) = some ((), (R35L_288_B3 extra)) := by
  intro extra
  have h1 : (R35L_288_B1 extra) = R35ACS_4397 ++ 58 :: (R35L_288_B4 extra) := by rfl
  have h2 : (R35L_288_B3 extra) = 58 :: (R35L_288_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999986))) u) h1) (Eq.trans (hlift_R35A_4397 (R35L_288_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999986))) ((R35L_288_B3 extra)) = some ((), (R35L_288_B4 extra)) := by
  intro extra
  have h1 : (R35L_288_B3 extra) = R35ACS_4398 ++ 123 :: (R35L_288_B5 extra) := by rfl
  have h2 : (R35L_288_B4 extra) = 123 :: (R35L_288_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999986))) u) h1) (Eq.trans (hlift_R35A_4398 (R35L_288_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR3 : ∀ extra : List Nat, (cSkipVal 999986) ((R35L_288_B4 extra)) = some (R35ACA_4399, (R35L_288_B6 extra)) := by
  intro extra
  have h1 : (R35L_288_B4 extra) = R35ACS_4399 ++ 44 :: (R35L_288_B7 extra) := by rfl
  have h2 : (R35L_288_B6 extra) = 44 :: (R35L_288_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999986) u) h1) (Eq.trans (hlift_R35A_4399 (R35L_288_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_4399, r)) h2.symm))

theorem R35L_288_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999986))) ((R35L_288_B6 extra)) = some ((), (R35L_288_B7 extra)) := by
  intro extra
  have h1 : (R35L_288_B6 extra) = R35ACS_4400 ++ 34 :: (R35L_288_B8 extra) := by rfl
  have h2 : (R35L_288_B7 extra) = 34 :: (R35L_288_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999986))) u) h1) (Eq.trans (hlift_R35A_4400 (R35L_288_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999986))) ((R35L_288_B7 extra)) = some ((), (R35L_288_B9 extra)) := by
  intro extra
  have h1 : (R35L_288_B7 extra) = R35ACS_4401 ++ 58 :: (R35L_288_B10 extra) := by rfl
  have h2 : (R35L_288_B9 extra) = 58 :: (R35L_288_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999986))) u) h1) (Eq.trans (hlift_R35A_4401 (R35L_288_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999986))) ((R35L_288_B9 extra)) = some ((), (R35L_288_B10 extra)) := by
  intro extra
  have h1 : (R35L_288_B9 extra) = R35ACS_4402 ++ 51 :: (R35L_288_B11 extra) := by rfl
  have h2 : (R35L_288_B10 extra) = 51 :: (R35L_288_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999986))) u) h1) (Eq.trans (hlift_R35A_4402 (R35L_288_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR7 : ∀ extra : List Nat, (cNat 999986) ((R35L_288_B10 extra)) = some (R35ACA_4403, (R35L_288_B12 extra)) := by
  intro extra
  have h1 : (R35L_288_B10 extra) = R35ACS_4403 ++ 44 :: (R35L_288_B13 extra) := by rfl
  have h2 : (R35L_288_B12 extra) = 44 :: (R35L_288_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999986) u) h1) (Eq.trans (hlift_R35A_4403 (R35L_288_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_4403, r)) h2.symm))

theorem R35L_288_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999986))) ((R35L_288_B12 extra)) = some ((), (R35L_288_B13 extra)) := by
  intro extra
  have h1 : (R35L_288_B12 extra) = R35ACS_4404 ++ 34 :: (R35L_288_B14 extra) := by rfl
  have h2 : (R35L_288_B13 extra) = 34 :: (R35L_288_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999986))) u) h1) (Eq.trans (hlift_R35A_4404 (R35L_288_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999986))) ((R35L_288_B13 extra)) = some ((), (R35L_288_B15 extra)) := by
  intro extra
  have h1 : (R35L_288_B13 extra) = R35ACS_4405 ++ 58 :: (R35L_288_B16 extra) := by rfl
  have h2 : (R35L_288_B15 extra) = 58 :: (R35L_288_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999986))) u) h1) (Eq.trans (hlift_R35A_4405 (R35L_288_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999986))) ((R35L_288_B15 extra)) = some ((), (R35L_288_B16 extra)) := by
  intro extra
  have h1 : (R35L_288_B15 extra) = R35ACS_4406 ++ 91 :: (R35L_288_B17 extra) := by rfl
  have h2 : (R35L_288_B16 extra) = 91 :: (R35L_288_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999986))) u) h1) (Eq.trans (hlift_R35A_4406 (R35L_288_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR11 : ∀ extra : List Nat, ((sExpectLitM [91] (999986))) ((R35L_288_B16 extra)) = some ((), (R35L_288_B17 extra)) := by
  intro extra
  have h1 : (R35L_288_B16 extra) = R35ACS_4407 ++ 93 :: (R35L_288_B18 extra) := by rfl
  have h2 : (R35L_288_B17 extra) = 93 :: (R35L_288_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999986))) u) h1) (Eq.trans (hlift_R35A_4407 (R35L_288_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR12 : ∀ extra : List Nat, (sSkipWsM 999985) ((R35L_288_B17 extra)) = some ((), (R35L_288_B17 extra)) := by
  intro extra
  have h1 : (R35L_288_B17 extra) = R35ACS_4408 ++ 93 :: (R35L_288_B18 extra) := by rfl
  have h2 : (R35L_288_B17 extra) = 93 :: (R35L_288_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999985) u) h1) (Eq.trans (hlift_R35A_4408 (R35L_288_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_288_LR13 : ∀ extra : List Nat, ((sExpectLitM [125] (999986))) ((R35L_288_B18 extra)) = some ((), (R35L_288_B19 extra)) := by
  intro extra
  have h1 : (R35L_288_B18 extra) = R35ACS_4409 ++ 44 :: (R35L_288_B20 extra) := by rfl
  have h2 : (R35L_288_B19 extra) = 44 :: (R35L_288_B20 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999986))) u) h1) (Eq.trans (hlift_R35A_4409 (R35L_288_B20 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_288 : ∀ extra : List Nat, (cBlock 999987 (R35L_288_B0 extra)) = some (R35TAST_288, (R35L_288_B19 extra)) := by
  intro extra
  unfold cBlock
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B1 extra))) ?_ ?_
  exact (R35L_288_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B3 extra))) ?_ ?_
  exact (R35L_288_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B4 extra))) ?_ ?_
  exact (R35L_288_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_4399)) (r1 := ((R35L_288_B6 extra))) ?_ ?_
  exact (R35L_288_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B7 extra))) ?_ ?_
  exact (R35L_288_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B9 extra))) ?_ ?_
  exact (R35L_288_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B10 extra))) ?_ ?_
  exact (R35L_288_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_4403)) (r1 := ((R35L_288_B12 extra))) ?_ ?_
  exact (R35L_288_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B13 extra))) ?_ ?_
  exact (R35L_288_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B15 extra))) ?_ ?_
  exact (R35L_288_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B16 extra))) ?_ ?_
  exact (R35L_288_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B17 extra))) ?_ ?_
  exact (R35L_288_LR11 extra)
  try dsimp only
  refine sBind_run (a := ([])) (r1 := ((R35L_288_B18 extra))) ?_ ?_
  exact (cStmtsLoop_end (fuel := 999985) (allowEnd := true) (accRev := (([] : List CStmt))) (buf := ((R35L_288_B17 extra))) (r1 := ((R35L_288_B17 extra))) (r2 := ((R35L_288_B18 extra))) (hws := (R35L_288_LR12 extra)) (hpeek := (sPeek_run_all 93 (R35L_288_B18 extra))) (hb := (by rfl)) (hread := (sRead_run_all 93 (R35L_288_B18 extra))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_288_B19 extra))) ?_ ?_
  exact (R35L_288_LR13 extra)
  exact sPure_run


def R35L_316_B20 (extra : List Nat) : List Nat := extra
def R35L_316_B19 (extra : List Nat) : List Nat := 44 :: extra
def R35L_316_B18 (extra : List Nat) : List Nat := 125 :: (R35L_316_B19 extra)
def R35L_316_B17 (extra : List Nat) : List Nat := 93 :: (R35L_316_B18 extra)
def R35L_316_B16 (extra : List Nat) : List Nat := 91 :: (R35L_316_B17 extra)
def R35L_316_B15 (extra : List Nat) : List Nat := 58 :: (R35L_316_B16 extra)
def R35L_316_B14 (extra : List Nat) : List Nat := 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: (R35L_316_B15 extra)
def R35L_316_B13 (extra : List Nat) : List Nat := 34 :: (R35L_316_B14 extra)
def R35L_316_B12 (extra : List Nat) : List Nat := 44 :: (R35L_316_B13 extra)
def R35L_316_B11 (extra : List Nat) : List Nat := 48 :: 52 :: (R35L_316_B12 extra)
def R35L_316_B10 (extra : List Nat) : List Nat := 52 :: (R35L_316_B11 extra)
def R35L_316_B9 (extra : List Nat) : List Nat := 58 :: (R35L_316_B10 extra)
def R35L_316_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_316_B9 extra)
def R35L_316_B7 (extra : List Nat) : List Nat := 34 :: (R35L_316_B8 extra)
def R35L_316_B6 (extra : List Nat) : List Nat := 44 :: (R35L_316_B7 extra)
def R35L_316_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 50 :: 52 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_316_B6 extra)
def R35L_316_B4 (extra : List Nat) : List Nat := 123 :: (R35L_316_B5 extra)
def R35L_316_B3 (extra : List Nat) : List Nat := 58 :: (R35L_316_B4 extra)
def R35L_316_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_316_B3 extra)
def R35L_316_B1 (extra : List Nat) : List Nat := 34 :: (R35L_316_B2 extra)
def R35L_316_B0 (extra : List Nat) : List Nat := 123 :: (R35L_316_B1 extra)
def R35TAST_316 : (CBlock) := ((CBlock.mk (R35ACA_4944) ([])))
theorem R35L_316_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999975))) ((R35L_316_B0 extra)) = some ((), (R35L_316_B1 extra)) := by
  intro extra
  have h1 : (R35L_316_B0 extra) = R35ACS_4937 ++ 34 :: (R35L_316_B2 extra) := by rfl
  have h2 : (R35L_316_B1 extra) = 34 :: (R35L_316_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999975))) u) h1) (Eq.trans (hlift_R35A_4937 (R35L_316_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999975))) ((R35L_316_B1 extra)) = some ((), (R35L_316_B3 extra)) := by
  intro extra
  have h1 : (R35L_316_B1 extra) = R35ACS_4938 ++ 58 :: (R35L_316_B4 extra) := by rfl
  have h2 : (R35L_316_B3 extra) = 58 :: (R35L_316_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999975))) u) h1) (Eq.trans (hlift_R35A_4938 (R35L_316_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999975))) ((R35L_316_B3 extra)) = some ((), (R35L_316_B4 extra)) := by
  intro extra
  have h1 : (R35L_316_B3 extra) = R35ACS_4939 ++ 123 :: (R35L_316_B5 extra) := by rfl
  have h2 : (R35L_316_B4 extra) = 123 :: (R35L_316_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999975))) u) h1) (Eq.trans (hlift_R35A_4939 (R35L_316_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR3 : ∀ extra : List Nat, (cSkipVal 999975) ((R35L_316_B4 extra)) = some (R35ACA_4940, (R35L_316_B6 extra)) := by
  intro extra
  have h1 : (R35L_316_B4 extra) = R35ACS_4940 ++ 44 :: (R35L_316_B7 extra) := by rfl
  have h2 : (R35L_316_B6 extra) = 44 :: (R35L_316_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999975) u) h1) (Eq.trans (hlift_R35A_4940 (R35L_316_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_4940, r)) h2.symm))

theorem R35L_316_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999975))) ((R35L_316_B6 extra)) = some ((), (R35L_316_B7 extra)) := by
  intro extra
  have h1 : (R35L_316_B6 extra) = R35ACS_4941 ++ 34 :: (R35L_316_B8 extra) := by rfl
  have h2 : (R35L_316_B7 extra) = 34 :: (R35L_316_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999975))) u) h1) (Eq.trans (hlift_R35A_4941 (R35L_316_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999975))) ((R35L_316_B7 extra)) = some ((), (R35L_316_B9 extra)) := by
  intro extra
  have h1 : (R35L_316_B7 extra) = R35ACS_4942 ++ 58 :: (R35L_316_B10 extra) := by rfl
  have h2 : (R35L_316_B9 extra) = 58 :: (R35L_316_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999975))) u) h1) (Eq.trans (hlift_R35A_4942 (R35L_316_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999975))) ((R35L_316_B9 extra)) = some ((), (R35L_316_B10 extra)) := by
  intro extra
  have h1 : (R35L_316_B9 extra) = R35ACS_4943 ++ 52 :: (R35L_316_B11 extra) := by rfl
  have h2 : (R35L_316_B10 extra) = 52 :: (R35L_316_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999975))) u) h1) (Eq.trans (hlift_R35A_4943 (R35L_316_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR7 : ∀ extra : List Nat, (cNat 999975) ((R35L_316_B10 extra)) = some (R35ACA_4944, (R35L_316_B12 extra)) := by
  intro extra
  have h1 : (R35L_316_B10 extra) = R35ACS_4944 ++ 44 :: (R35L_316_B13 extra) := by rfl
  have h2 : (R35L_316_B12 extra) = 44 :: (R35L_316_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999975) u) h1) (Eq.trans (hlift_R35A_4944 (R35L_316_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_4944, r)) h2.symm))

theorem R35L_316_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999975))) ((R35L_316_B12 extra)) = some ((), (R35L_316_B13 extra)) := by
  intro extra
  have h1 : (R35L_316_B12 extra) = R35ACS_4945 ++ 34 :: (R35L_316_B14 extra) := by rfl
  have h2 : (R35L_316_B13 extra) = 34 :: (R35L_316_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999975))) u) h1) (Eq.trans (hlift_R35A_4945 (R35L_316_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999975))) ((R35L_316_B13 extra)) = some ((), (R35L_316_B15 extra)) := by
  intro extra
  have h1 : (R35L_316_B13 extra) = R35ACS_4946 ++ 58 :: (R35L_316_B16 extra) := by rfl
  have h2 : (R35L_316_B15 extra) = 58 :: (R35L_316_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999975))) u) h1) (Eq.trans (hlift_R35A_4946 (R35L_316_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999975))) ((R35L_316_B15 extra)) = some ((), (R35L_316_B16 extra)) := by
  intro extra
  have h1 : (R35L_316_B15 extra) = R35ACS_4947 ++ 91 :: (R35L_316_B17 extra) := by rfl
  have h2 : (R35L_316_B16 extra) = 91 :: (R35L_316_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999975))) u) h1) (Eq.trans (hlift_R35A_4947 (R35L_316_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR11 : ∀ extra : List Nat, ((sExpectLitM [91] (999975))) ((R35L_316_B16 extra)) = some ((), (R35L_316_B17 extra)) := by
  intro extra
  have h1 : (R35L_316_B16 extra) = R35ACS_4948 ++ 93 :: (R35L_316_B18 extra) := by rfl
  have h2 : (R35L_316_B17 extra) = 93 :: (R35L_316_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999975))) u) h1) (Eq.trans (hlift_R35A_4948 (R35L_316_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR12 : ∀ extra : List Nat, (sSkipWsM 999974) ((R35L_316_B17 extra)) = some ((), (R35L_316_B17 extra)) := by
  intro extra
  have h1 : (R35L_316_B17 extra) = R35ACS_4949 ++ 93 :: (R35L_316_B18 extra) := by rfl
  have h2 : (R35L_316_B17 extra) = 93 :: (R35L_316_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999974) u) h1) (Eq.trans (hlift_R35A_4949 (R35L_316_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_316_LR13 : ∀ extra : List Nat, ((sExpectLitM [125] (999975))) ((R35L_316_B18 extra)) = some ((), (R35L_316_B19 extra)) := by
  intro extra
  have h1 : (R35L_316_B18 extra) = R35ACS_4950 ++ 44 :: (R35L_316_B20 extra) := by rfl
  have h2 : (R35L_316_B19 extra) = 44 :: (R35L_316_B20 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999975))) u) h1) (Eq.trans (hlift_R35A_4950 (R35L_316_B20 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_316 : ∀ extra : List Nat, (cBlock 999976 (R35L_316_B0 extra)) = some (R35TAST_316, (R35L_316_B19 extra)) := by
  intro extra
  unfold cBlock
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B1 extra))) ?_ ?_
  exact (R35L_316_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B3 extra))) ?_ ?_
  exact (R35L_316_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B4 extra))) ?_ ?_
  exact (R35L_316_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_4940)) (r1 := ((R35L_316_B6 extra))) ?_ ?_
  exact (R35L_316_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B7 extra))) ?_ ?_
  exact (R35L_316_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B9 extra))) ?_ ?_
  exact (R35L_316_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B10 extra))) ?_ ?_
  exact (R35L_316_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_4944)) (r1 := ((R35L_316_B12 extra))) ?_ ?_
  exact (R35L_316_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B13 extra))) ?_ ?_
  exact (R35L_316_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B15 extra))) ?_ ?_
  exact (R35L_316_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B16 extra))) ?_ ?_
  exact (R35L_316_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B17 extra))) ?_ ?_
  exact (R35L_316_LR11 extra)
  try dsimp only
  refine sBind_run (a := ([])) (r1 := ((R35L_316_B18 extra))) ?_ ?_
  exact (cStmtsLoop_end (fuel := 999974) (allowEnd := true) (accRev := (([] : List CStmt))) (buf := ((R35L_316_B17 extra))) (r1 := ((R35L_316_B17 extra))) (r2 := ((R35L_316_B18 extra))) (hws := (R35L_316_LR12 extra)) (hpeek := (sPeek_run_all 93 (R35L_316_B18 extra))) (hb := (by rfl)) (hread := (sRead_run_all 93 (R35L_316_B18 extra))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_316_B19 extra))) ?_ ?_
  exact (R35L_316_LR13 extra)
  exact sPure_run

end MirAlloc
