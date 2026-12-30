import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2624 : List Nat := [123]
def R35ACA_2624 : (Unit) := (())
theorem R35Ahclosed_2624 : ((sExpectLitM [123] (999965)) (R35ACS_2624 ++ [34])) = some (R35ACA_2624, [34]) := by rfl
theorem hlift_R35A_2624 : ∀ extra : List Nat, ((sExpectLitM [123] (999965)) (R35ACS_2624 ++ 34 :: extra)) = some (R35ACA_2624, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999965)) R35ACS_2624 34 R35ACA_2624 R35Ahclosed_2624

def R35ACS_2625 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_2625 : (Unit) := (())
theorem R35Ahclosed_2625 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999965)) (R35ACS_2625 ++ [58])) = some (R35ACA_2625, [58]) := by rfl
theorem hlift_R35A_2625 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999965)) (R35ACS_2625 ++ 58 :: extra)) = some (R35ACA_2625, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999965)) R35ACS_2625 58 R35ACA_2625 R35Ahclosed_2625

def R35ACS_2626 : List Nat := [58]
def R35ACA_2626 : (Unit) := (())
theorem R35Ahclosed_2626 : ((sExpectLitM [58] (999965)) (R35ACS_2626 ++ [123])) = some (R35ACA_2626, [123]) := by rfl
theorem hlift_R35A_2626 : ∀ extra : List Nat, ((sExpectLitM [58] (999965)) (R35ACS_2626 ++ 123 :: extra)) = some (R35ACA_2626, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999965)) R35ACS_2626 123 R35ACA_2626 R35Ahclosed_2626

def R35ACS_2627 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 50, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 55, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2627 : (Unit) := (())
theorem R35Ahclosed_2627 : (cSkipVal 999965 (R35ACS_2627 ++ [44])) = some (R35ACA_2627, [44]) := by rfl
theorem hlift_R35A_2627 : ∀ extra : List Nat, (cSkipVal 999965 (R35ACS_2627 ++ 44 :: extra)) = some (R35ACA_2627, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999965) R35ACS_2627 44 R35ACA_2627 R35Ahclosed_2627

def R35ACS_2628 : List Nat := [44]
def R35ACA_2628 : (Unit) := (())
theorem R35Ahclosed_2628 : ((sExpectLitM [44] (999965)) (R35ACS_2628 ++ [34])) = some (R35ACA_2628, [34]) := by rfl
theorem hlift_R35A_2628 : ∀ extra : List Nat, ((sExpectLitM [44] (999965)) (R35ACS_2628 ++ 34 :: extra)) = some (R35ACA_2628, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999965)) R35ACS_2628 34 R35ACA_2628 R35Ahclosed_2628

def R35ACS_2629 : List Nat := [34, 105, 100, 34]
def R35ACA_2629 : (Unit) := (())
theorem R35Ahclosed_2629 : ((sExpectLitM [34, 105, 100, 34] (999965)) (R35ACS_2629 ++ [58])) = some (R35ACA_2629, [58]) := by rfl
theorem hlift_R35A_2629 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999965)) (R35ACS_2629 ++ 58 :: extra)) = some (R35ACA_2629, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999965)) R35ACS_2629 58 R35ACA_2629 R35Ahclosed_2629

def R35ACS_2630 : List Nat := [58]
def R35ACA_2630 : (Unit) := (())
theorem R35Ahclosed_2630 : ((sExpectLitM [58] (999965)) (R35ACS_2630 ++ [49])) = some (R35ACA_2630, [49]) := by rfl
theorem hlift_R35A_2630 : ∀ extra : List Nat, ((sExpectLitM [58] (999965)) (R35ACS_2630 ++ 49 :: extra)) = some (R35ACA_2630, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999965)) R35ACS_2630 49 R35ACA_2630 R35Ahclosed_2630

def R35ACS_2631 : List Nat := [49, 56, 52]
def R35ACA_2631 : (Nat) := (184)
theorem R35Ahclosed_2631 : (cNat 999965 (R35ACS_2631 ++ [44])) = some (R35ACA_2631, [44]) := by rfl
theorem hlift_R35A_2631 : ∀ extra : List Nat, (cNat 999965 (R35ACS_2631 ++ 44 :: extra)) = some (R35ACA_2631, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999965) R35ACS_2631 44 R35ACA_2631 R35Ahclosed_2631

def R35ACS_2632 : List Nat := [44]
def R35ACA_2632 : (Unit) := (())
theorem R35Ahclosed_2632 : ((sExpectLitM [44] (999965)) (R35ACS_2632 ++ [34])) = some (R35ACA_2632, [34]) := by rfl
theorem hlift_R35A_2632 : ∀ extra : List Nat, ((sExpectLitM [44] (999965)) (R35ACS_2632 ++ 34 :: extra)) = some (R35ACA_2632, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999965)) R35ACS_2632 34 R35ACA_2632 R35Ahclosed_2632

def R35ACS_2633 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_2633 : (Unit) := (())
theorem R35Ahclosed_2633 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999965)) (R35ACS_2633 ++ [58])) = some (R35ACA_2633, [58]) := by rfl
theorem hlift_R35A_2633 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999965)) (R35ACS_2633 ++ 58 :: extra)) = some (R35ACA_2633, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999965)) R35ACS_2633 58 R35ACA_2633 R35Ahclosed_2633

def R35ACS_2634 : List Nat := [58]
def R35ACA_2634 : (Unit) := (())
theorem R35Ahclosed_2634 : ((sExpectLitM [58] (999965)) (R35ACS_2634 ++ [91])) = some (R35ACA_2634, [91]) := by rfl
theorem hlift_R35A_2634 : ∀ extra : List Nat, ((sExpectLitM [58] (999965)) (R35ACS_2634 ++ 91 :: extra)) = some (R35ACA_2634, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999965)) R35ACS_2634 91 R35ACA_2634 R35Ahclosed_2634

def R35ACS_2635 : List Nat := [91]
def R35ACA_2635 : (Unit) := (())
theorem R35Ahclosed_2635 : ((sExpectLitM [91] (999965)) (R35ACS_2635 ++ [123])) = some (R35ACA_2635, [123]) := by rfl
theorem hlift_R35A_2635 : ∀ extra : List Nat, ((sExpectLitM [91] (999965)) (R35ACS_2635 ++ 123 :: extra)) = some (R35ACA_2635, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999965)) R35ACS_2635 123 R35ACA_2635 R35Ahclosed_2635

def R35ACS_2636 : List Nat := []
def R35ACA_2636 : (Unit) := (())
theorem R35Ahclosed_2636 : (sSkipWsM 999964 (R35ACS_2636 ++ [123])) = some (R35ACA_2636, [123]) := by rfl
theorem hlift_R35A_2636 : ∀ extra : List Nat, (sSkipWsM 999964 (R35ACS_2636 ++ 123 :: extra)) = some (R35ACA_2636, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999964) R35ACS_2636 123 R35ACA_2636 R35Ahclosed_2636

def R35ACS_2637 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 52, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 52, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 48, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2637 : (CStmt) := ((CStmt.mk 1000 (CStKind.ckStorageDead 15)))
theorem R35Ahclosed_2637 : (cStmt 999964 (R35ACS_2637 ++ [44])) = some (R35ACA_2637, [44]) := by rfl
theorem hlift_R35A_2637 : ∀ extra : List Nat, (cStmt 999964 (R35ACS_2637 ++ 44 :: extra)) = some (R35ACA_2637, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999964) R35ACS_2637 44 R35ACA_2637 R35Ahclosed_2637

def R35ACS_2638 : List Nat := []
def R35ACA_2638 : (Unit) := (())
theorem R35Ahclosed_2638 : (sSkipWsM 999964 (R35ACS_2638 ++ [44])) = some (R35ACA_2638, [44]) := by rfl
theorem hlift_R35A_2638 : ∀ extra : List Nat, (sSkipWsM 999964 (R35ACS_2638 ++ 44 :: extra)) = some (R35ACA_2638, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999964) R35ACS_2638 44 R35ACA_2638 R35Ahclosed_2638

def R35ACS_2639 : List Nat := []
def R35ACA_2639 : (Unit) := (())
theorem R35Ahclosed_2639 : (sSkipWsM 999963 (R35ACS_2639 ++ [123])) = some (R35ACA_2639, [123]) := by rfl
theorem hlift_R35A_2639 : ∀ extra : List Nat, (sSkipWsM 999963 (R35ACS_2639 ++ 123 :: extra)) = some (R35ACA_2639, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999963) R35ACS_2639 123 R35ACA_2639 R35Ahclosed_2639

end MirAlloc
