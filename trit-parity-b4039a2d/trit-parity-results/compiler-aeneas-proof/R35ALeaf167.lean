import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2672 : List Nat := [125]
def R35ACA_2672 : (Unit) := (())
theorem R35Ahclosed_2672 : ((sExpectLitM [125] (999964)) (R35ACS_2672 ++ [93])) = some (R35ACA_2672, [93]) := by rfl
theorem hlift_R35A_2672 : ∀ extra : List Nat, ((sExpectLitM [125] (999964)) (R35ACS_2672 ++ 93 :: extra)) = some (R35ACA_2672, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999964)) R35ACS_2672 93 R35ACA_2672 R35Ahclosed_2672

def R35ACS_2673 : List Nat := []
def R35ACA_2673 : (Unit) := (())
theorem R35Ahclosed_2673 : (sSkipWsM 999965 (R35ACS_2673 ++ [93])) = some (R35ACA_2673, [93]) := by rfl
theorem hlift_R35A_2673 : ∀ extra : List Nat, (sSkipWsM 999965 (R35ACS_2673 ++ 93 :: extra)) = some (R35ACA_2673, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999965) R35ACS_2673 93 R35ACA_2673 R35Ahclosed_2673

def R35ACS_2674 : List Nat := [125]
def R35ACA_2674 : (Unit) := (())
theorem R35Ahclosed_2674 : ((sExpectLitM [125] (999967)) (R35ACS_2674 ++ [125])) = some (R35ACA_2674, [125]) := by rfl
theorem hlift_R35A_2674 : ∀ extra : List Nat, ((sExpectLitM [125] (999967)) (R35ACS_2674 ++ 125 :: extra)) = some (R35ACA_2674, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999967)) R35ACS_2674 125 R35ACA_2674 R35Ahclosed_2674

def R35ACS_2675 : List Nat := [125]
def R35ACA_2675 : (Unit) := (())
theorem R35Ahclosed_2675 : ((sExpectLitM [125] (999967)) (R35ACS_2675 ++ [44])) = some (R35ACA_2675, [44]) := by rfl
theorem hlift_R35A_2675 : ∀ extra : List Nat, ((sExpectLitM [125] (999967)) (R35ACS_2675 ++ 44 :: extra)) = some (R35ACA_2675, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999967)) R35ACS_2675 44 R35ACA_2675 R35Ahclosed_2675

def R35ACS_2676 : List Nat := [44]
def R35ACA_2676 : (Unit) := (())
theorem R35Ahclosed_2676 : ((sExpectLitM [44] (999968)) (R35ACS_2676 ++ [34])) = some (R35ACA_2676, [34]) := by rfl
theorem hlift_R35A_2676 : ∀ extra : List Nat, ((sExpectLitM [44] (999968)) (R35ACS_2676 ++ 34 :: extra)) = some (R35ACA_2676, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999968)) R35ACS_2676 34 R35ACA_2676 R35Ahclosed_2676

def R35ACS_2677 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_2677 : (Unit) := (())
theorem R35Ahclosed_2677 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999968)) (R35ACS_2677 ++ [58])) = some (R35ACA_2677, [58]) := by rfl
theorem hlift_R35A_2677 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999968)) (R35ACS_2677 ++ 58 :: extra)) = some (R35ACA_2677, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999968)) R35ACS_2677 58 R35ACA_2677 R35Ahclosed_2677

def R35ACS_2678 : List Nat := [58]
def R35ACA_2678 : (Unit) := (())
theorem R35Ahclosed_2678 : ((sExpectLitM [58] (999968)) (R35ACS_2678 ++ [91])) = some (R35ACA_2678, [91]) := by rfl
theorem hlift_R35A_2678 : ∀ extra : List Nat, ((sExpectLitM [58] (999968)) (R35ACS_2678 ++ 91 :: extra)) = some (R35ACA_2678, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999968)) R35ACS_2678 91 R35ACA_2678 R35Ahclosed_2678

def R35ACS_2679 : List Nat := [91, 93]
def R35ACA_2679 : (Unit) := (())
theorem R35Ahclosed_2679 : (cSkipVal 999968 (R35ACS_2679 ++ [125])) = some (R35ACA_2679, [125]) := by rfl
theorem hlift_R35A_2679 : ∀ extra : List Nat, (cSkipVal 999968 (R35ACS_2679 ++ 125 :: extra)) = some (R35ACA_2679, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999968) R35ACS_2679 125 R35ACA_2679 R35Ahclosed_2679

def R35ACS_2680 : List Nat := [125]
def R35ACA_2680 : (Unit) := (())
theorem R35Ahclosed_2680 : ((sExpectLitM [125] (999968)) (R35ACS_2680 ++ [44])) = some (R35ACA_2680, [44]) := by rfl
theorem hlift_R35A_2680 : ∀ extra : List Nat, ((sExpectLitM [125] (999968)) (R35ACS_2680 ++ 44 :: extra)) = some (R35ACA_2680, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999968)) R35ACS_2680 44 R35ACA_2680 R35Ahclosed_2680

def R35ACS_2681 : List Nat := []
def R35ACA_2681 : (Unit) := (())
theorem R35Ahclosed_2681 : (sSkipWsM 999969 (R35ACS_2681 ++ [44])) = some (R35ACA_2681, [44]) := by rfl
theorem hlift_R35A_2681 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_2681 ++ 44 :: extra)) = some (R35ACA_2681, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_2681 44 R35ACA_2681 R35Ahclosed_2681

def R35ACS_2682 : List Nat := []
def R35ACA_2682 : (Unit) := (())
theorem R35Ahclosed_2682 : (sSkipWsM 999968 (R35ACS_2682 ++ [123])) = some (R35ACA_2682, [123]) := by rfl
theorem hlift_R35A_2682 : ∀ extra : List Nat, (sSkipWsM 999968 (R35ACS_2682 ++ 123 :: extra)) = some (R35ACA_2682, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999968) R35ACS_2682 123 R35ACA_2682 R35Ahclosed_2682

def R35ACS_2683 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 55, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 55, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 50, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2683 : (CStmt) := ((CStmt.mk 1020 (CStKind.ckStorageDead 14)))
theorem R35Ahclosed_2683 : (cStmt 999968 (R35ACS_2683 ++ [44])) = some (R35ACA_2683, [44]) := by rfl
theorem hlift_R35A_2683 : ∀ extra : List Nat, (cStmt 999968 (R35ACS_2683 ++ 44 :: extra)) = some (R35ACA_2683, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999968) R35ACS_2683 44 R35ACA_2683 R35Ahclosed_2683

def R35ACS_2684 : List Nat := []
def R35ACA_2684 : (Unit) := (())
theorem R35Ahclosed_2684 : (sSkipWsM 999968 (R35ACS_2684 ++ [44])) = some (R35ACA_2684, [44]) := by rfl
theorem hlift_R35A_2684 : ∀ extra : List Nat, (sSkipWsM 999968 (R35ACS_2684 ++ 44 :: extra)) = some (R35ACA_2684, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999968) R35ACS_2684 44 R35ACA_2684 R35Ahclosed_2684

def R35ACS_2685 : List Nat := []
def R35ACA_2685 : (Unit) := (())
theorem R35Ahclosed_2685 : (sSkipWsM 999967 (R35ACS_2685 ++ [123])) = some (R35ACA_2685, [123]) := by rfl
theorem hlift_R35A_2685 : ∀ extra : List Nat, (sSkipWsM 999967 (R35ACS_2685 ++ 123 :: extra)) = some (R35ACA_2685, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999967) R35ACS_2685 123 R35ACA_2685 R35Ahclosed_2685

def R35ACS_2686 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 50, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 50, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 114, 114, 111, 119, 99, 107, 34, 58, 123, 34, 70, 97, 107, 101, 82, 101, 97, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 51, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2686 : (CStmt) := ((CStmt.mk 1021 CStKind.ckBorrowck))
theorem R35Ahclosed_2686 : (cStmt 999967 (R35ACS_2686 ++ [44])) = some (R35ACA_2686, [44]) := by rfl
theorem hlift_R35A_2686 : ∀ extra : List Nat, (cStmt 999967 (R35ACS_2686 ++ 44 :: extra)) = some (R35ACA_2686, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999967) R35ACS_2686 44 R35ACA_2686 R35Ahclosed_2686

def R35ACS_2687 : List Nat := []
def R35ACA_2687 : (Unit) := (())
theorem R35Ahclosed_2687 : (sSkipWsM 999967 (R35ACS_2687 ++ [44])) = some (R35ACA_2687, [44]) := by rfl
theorem hlift_R35A_2687 : ∀ extra : List Nat, (sSkipWsM 999967 (R35ACS_2687 ++ 44 :: extra)) = some (R35ACA_2687, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999967) R35ACS_2687 44 R35ACA_2687 R35Ahclosed_2687

end MirAlloc
