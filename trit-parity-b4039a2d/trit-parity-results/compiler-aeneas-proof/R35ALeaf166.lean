import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2656 : List Nat := [58]
def R35ACA_2656 : (Unit) := (())
theorem R35Ahclosed_2656 : ((sExpectLitM [58] (999964)) (R35ACS_2656 ++ [123])) = some (R35ACA_2656, [123]) := by rfl
theorem hlift_R35A_2656 : ∀ extra : List Nat, ((sExpectLitM [58] (999964)) (R35ACS_2656 ++ 123 :: extra)) = some (R35ACA_2656, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999964)) R35ACS_2656 123 R35ACA_2656 R35Ahclosed_2656

def R35ACS_2657 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 50, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 55, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2657 : (Unit) := (())
theorem R35Ahclosed_2657 : (cSkipVal 999964 (R35ACS_2657 ++ [44])) = some (R35ACA_2657, [44]) := by rfl
theorem hlift_R35A_2657 : ∀ extra : List Nat, (cSkipVal 999964 (R35ACS_2657 ++ 44 :: extra)) = some (R35ACA_2657, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999964) R35ACS_2657 44 R35ACA_2657 R35Ahclosed_2657

def R35ACS_2658 : List Nat := [44]
def R35ACA_2658 : (Unit) := (())
theorem R35Ahclosed_2658 : ((sExpectLitM [44] (999964)) (R35ACS_2658 ++ [34])) = some (R35ACA_2658, [34]) := by rfl
theorem hlift_R35A_2658 : ∀ extra : List Nat, ((sExpectLitM [44] (999964)) (R35ACS_2658 ++ 34 :: extra)) = some (R35ACA_2658, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999964)) R35ACS_2658 34 R35ACA_2658 R35Ahclosed_2658

def R35ACS_2659 : List Nat := [34, 105, 100, 34]
def R35ACA_2659 : (Unit) := (())
theorem R35Ahclosed_2659 : ((sExpectLitM [34, 105, 100, 34] (999964)) (R35ACS_2659 ++ [58])) = some (R35ACA_2659, [58]) := by rfl
theorem hlift_R35A_2659 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999964)) (R35ACS_2659 ++ 58 :: extra)) = some (R35ACA_2659, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999964)) R35ACS_2659 58 R35ACA_2659 R35Ahclosed_2659

def R35ACS_2660 : List Nat := [58]
def R35ACA_2660 : (Unit) := (())
theorem R35Ahclosed_2660 : ((sExpectLitM [58] (999964)) (R35ACS_2660 ++ [49])) = some (R35ACA_2660, [49]) := by rfl
theorem hlift_R35A_2660 : ∀ extra : List Nat, ((sExpectLitM [58] (999964)) (R35ACS_2660 ++ 49 :: extra)) = some (R35ACA_2660, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999964)) R35ACS_2660 49 R35ACA_2660 R35Ahclosed_2660

def R35ACS_2661 : List Nat := [49, 56, 54]
def R35ACA_2661 : (Nat) := (186)
theorem R35Ahclosed_2661 : (cNat 999964 (R35ACS_2661 ++ [44])) = some (R35ACA_2661, [44]) := by rfl
theorem hlift_R35A_2661 : ∀ extra : List Nat, (cNat 999964 (R35ACS_2661 ++ 44 :: extra)) = some (R35ACA_2661, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999964) R35ACS_2661 44 R35ACA_2661 R35Ahclosed_2661

def R35ACS_2662 : List Nat := [44]
def R35ACA_2662 : (Unit) := (())
theorem R35Ahclosed_2662 : ((sExpectLitM [44] (999964)) (R35ACS_2662 ++ [34])) = some (R35ACA_2662, [34]) := by rfl
theorem hlift_R35A_2662 : ∀ extra : List Nat, ((sExpectLitM [44] (999964)) (R35ACS_2662 ++ 34 :: extra)) = some (R35ACA_2662, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999964)) R35ACS_2662 34 R35ACA_2662 R35Ahclosed_2662

def R35ACS_2663 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_2663 : (Unit) := (())
theorem R35Ahclosed_2663 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999964)) (R35ACS_2663 ++ [58])) = some (R35ACA_2663, [58]) := by rfl
theorem hlift_R35A_2663 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999964)) (R35ACS_2663 ++ 58 :: extra)) = some (R35ACA_2663, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999964)) R35ACS_2663 58 R35ACA_2663 R35Ahclosed_2663

def R35ACS_2664 : List Nat := [58]
def R35ACA_2664 : (Unit) := (())
theorem R35Ahclosed_2664 : ((sExpectLitM [58] (999964)) (R35ACS_2664 ++ [91])) = some (R35ACA_2664, [91]) := by rfl
theorem hlift_R35A_2664 : ∀ extra : List Nat, ((sExpectLitM [58] (999964)) (R35ACS_2664 ++ 91 :: extra)) = some (R35ACA_2664, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999964)) R35ACS_2664 91 R35ACA_2664 R35Ahclosed_2664

def R35ACS_2665 : List Nat := [91]
def R35ACA_2665 : (Unit) := (())
theorem R35Ahclosed_2665 : ((sExpectLitM [91] (999964)) (R35ACS_2665 ++ [123])) = some (R35ACA_2665, [123]) := by rfl
theorem hlift_R35A_2665 : ∀ extra : List Nat, ((sExpectLitM [91] (999964)) (R35ACS_2665 ++ 123 :: extra)) = some (R35ACA_2665, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999964)) R35ACS_2665 123 R35ACA_2665 R35Ahclosed_2665

def R35ACS_2666 : List Nat := []
def R35ACA_2666 : (Unit) := (())
theorem R35Ahclosed_2666 : (sSkipWsM 999963 (R35ACS_2666 ++ [123])) = some (R35ACA_2666, [123]) := by rfl
theorem hlift_R35A_2666 : ∀ extra : List Nat, (sSkipWsM 999963 (R35ACS_2666 ++ 123 :: extra)) = some (R35ACA_2666, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999963) R35ACS_2666 123 R35ACA_2666 R35Ahclosed_2666

def R35ACS_2667 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 52, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 52, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 49, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2667 : (CStmt) := ((CStmt.mk 1016 (CStKind.ckStorageDead 15)))
theorem R35Ahclosed_2667 : (cStmt 999963 (R35ACS_2667 ++ [44])) = some (R35ACA_2667, [44]) := by rfl
theorem hlift_R35A_2667 : ∀ extra : List Nat, (cStmt 999963 (R35ACS_2667 ++ 44 :: extra)) = some (R35ACA_2667, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999963) R35ACS_2667 44 R35ACA_2667 R35Ahclosed_2667

def R35ACS_2668 : List Nat := []
def R35ACA_2668 : (Unit) := (())
theorem R35Ahclosed_2668 : (sSkipWsM 999963 (R35ACS_2668 ++ [44])) = some (R35ACA_2668, [44]) := by rfl
theorem hlift_R35A_2668 : ∀ extra : List Nat, (sSkipWsM 999963 (R35ACS_2668 ++ 44 :: extra)) = some (R35ACA_2668, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999963) R35ACS_2668 44 R35ACA_2668 R35Ahclosed_2668

def R35ACS_2669 : List Nat := []
def R35ACA_2669 : (Unit) := (())
theorem R35Ahclosed_2669 : (sSkipWsM 999962 (R35ACS_2669 ++ [123])) = some (R35ACA_2669, [123]) := by rfl
theorem hlift_R35A_2669 : ∀ extra : List Nat, (sSkipWsM 999962 (R35ACS_2669 ++ 123 :: extra)) = some (R35ACA_2669, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999962) R35ACS_2669 123 R35ACA_2669 R35Ahclosed_2669

def R35ACS_2670 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 50, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 48, 44, 34, 99, 111, 108, 34, 58, 55, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 49, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 51, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 44, 123, 34, 85, 115, 101, 34, 58, 91, 123, 34, 67, 111, 110, 115, 116, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 111, 108, 34, 58, 102, 97, 108, 115, 101, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 125, 44, 34, 89, 101, 115, 34, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2670 : (CStmt) := ((CStmt.mk 1017 (CStKind.ckAssign (CPlace.mk 13 []) (CRValue.crUse (COperand.coConst (CConstVal.cBoolC false))))))
theorem R35Ahclosed_2670 : (cStmt 999962 (R35ACS_2670 ++ [93])) = some (R35ACA_2670, [93]) := by rfl
theorem hlift_R35A_2670 : ∀ extra : List Nat, (cStmt 999962 (R35ACS_2670 ++ 93 :: extra)) = some (R35ACA_2670, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999962) R35ACS_2670 93 R35ACA_2670 R35Ahclosed_2670

def R35ACS_2671 : List Nat := []
def R35ACA_2671 : (Unit) := (())
theorem R35Ahclosed_2671 : (sSkipWsM 999962 (R35ACS_2671 ++ [93])) = some (R35ACA_2671, [93]) := by rfl
theorem hlift_R35A_2671 : ∀ extra : List Nat, (sSkipWsM 999962 (R35ACS_2671 ++ 93 :: extra)) = some (R35ACA_2671, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999962) R35ACS_2671 93 R35ACA_2671 R35Ahclosed_2671

end MirAlloc
