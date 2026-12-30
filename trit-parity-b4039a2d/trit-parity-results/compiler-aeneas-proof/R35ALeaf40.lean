import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_640 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 50, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 55, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 50, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 51, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 44, 123, 34, 85, 115, 101, 34, 58, 91, 123, 34, 67, 111, 110, 115, 116, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 111, 108, 34, 58, 102, 97, 108, 115, 101, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 125, 44, 34, 89, 101, 115, 34, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_640 : (CStmt) := ((CStmt.mk 125 (CStKind.ckAssign (CPlace.mk 13 []) (CRValue.crUse (COperand.coConst (CConstVal.cBoolC false))))))
theorem R35Ahclosed_640 : (cStmt 999962 (R35ACS_640 ++ [93])) = some (R35ACA_640, [93]) := by rfl
theorem hlift_R35A_640 : ∀ extra : List Nat, (cStmt 999962 (R35ACS_640 ++ 93 :: extra)) = some (R35ACA_640, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999962) R35ACS_640 93 R35ACA_640 R35Ahclosed_640

def R35ACS_641 : List Nat := []
def R35ACA_641 : (Unit) := (())
theorem R35Ahclosed_641 : (sSkipWsM 999962 (R35ACS_641 ++ [93])) = some (R35ACA_641, [93]) := by rfl
theorem hlift_R35A_641 : ∀ extra : List Nat, (sSkipWsM 999962 (R35ACS_641 ++ 93 :: extra)) = some (R35ACA_641, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999962) R35ACS_641 93 R35ACA_641 R35Ahclosed_641

def R35ACS_642 : List Nat := [125]
def R35ACA_642 : (Unit) := (())
theorem R35Ahclosed_642 : ((sExpectLitM [125] (999964)) (R35ACS_642 ++ [93])) = some (R35ACA_642, [93]) := by rfl
theorem hlift_R35A_642 : ∀ extra : List Nat, ((sExpectLitM [125] (999964)) (R35ACS_642 ++ 93 :: extra)) = some (R35ACA_642, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999964)) R35ACS_642 93 R35ACA_642 R35Ahclosed_642

def R35ACS_643 : List Nat := []
def R35ACA_643 : (Unit) := (())
theorem R35Ahclosed_643 : (sSkipWsM 999965 (R35ACS_643 ++ [93])) = some (R35ACA_643, [93]) := by rfl
theorem hlift_R35A_643 : ∀ extra : List Nat, (sSkipWsM 999965 (R35ACS_643 ++ 93 :: extra)) = some (R35ACA_643, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999965) R35ACS_643 93 R35ACA_643 R35Ahclosed_643

def R35ACS_644 : List Nat := [125]
def R35ACA_644 : (Unit) := (())
theorem R35Ahclosed_644 : ((sExpectLitM [125] (999967)) (R35ACS_644 ++ [125])) = some (R35ACA_644, [125]) := by rfl
theorem hlift_R35A_644 : ∀ extra : List Nat, ((sExpectLitM [125] (999967)) (R35ACS_644 ++ 125 :: extra)) = some (R35ACA_644, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999967)) R35ACS_644 125 R35ACA_644 R35Ahclosed_644

def R35ACS_645 : List Nat := [125]
def R35ACA_645 : (Unit) := (())
theorem R35Ahclosed_645 : ((sExpectLitM [125] (999967)) (R35ACS_645 ++ [44])) = some (R35ACA_645, [44]) := by rfl
theorem hlift_R35A_645 : ∀ extra : List Nat, ((sExpectLitM [125] (999967)) (R35ACS_645 ++ 44 :: extra)) = some (R35ACA_645, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999967)) R35ACS_645 44 R35ACA_645 R35Ahclosed_645

def R35ACS_646 : List Nat := [44]
def R35ACA_646 : (Unit) := (())
theorem R35Ahclosed_646 : ((sExpectLitM [44] (999968)) (R35ACS_646 ++ [34])) = some (R35ACA_646, [34]) := by rfl
theorem hlift_R35A_646 : ∀ extra : List Nat, ((sExpectLitM [44] (999968)) (R35ACS_646 ++ 34 :: extra)) = some (R35ACA_646, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999968)) R35ACS_646 34 R35ACA_646 R35Ahclosed_646

def R35ACS_647 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_647 : (Unit) := (())
theorem R35Ahclosed_647 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999968)) (R35ACS_647 ++ [58])) = some (R35ACA_647, [58]) := by rfl
theorem hlift_R35A_647 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999968)) (R35ACS_647 ++ 58 :: extra)) = some (R35ACA_647, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999968)) R35ACS_647 58 R35ACA_647 R35Ahclosed_647

def R35ACS_648 : List Nat := [58]
def R35ACA_648 : (Unit) := (())
theorem R35Ahclosed_648 : ((sExpectLitM [58] (999968)) (R35ACS_648 ++ [91])) = some (R35ACA_648, [91]) := by rfl
theorem hlift_R35A_648 : ∀ extra : List Nat, ((sExpectLitM [58] (999968)) (R35ACS_648 ++ 91 :: extra)) = some (R35ACA_648, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999968)) R35ACS_648 91 R35ACA_648 R35Ahclosed_648

def R35ACS_649 : List Nat := [91, 93]
def R35ACA_649 : (Unit) := (())
theorem R35Ahclosed_649 : (cSkipVal 999968 (R35ACS_649 ++ [125])) = some (R35ACA_649, [125]) := by rfl
theorem hlift_R35A_649 : ∀ extra : List Nat, (cSkipVal 999968 (R35ACS_649 ++ 125 :: extra)) = some (R35ACA_649, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999968) R35ACS_649 125 R35ACA_649 R35Ahclosed_649

def R35ACS_650 : List Nat := [125]
def R35ACA_650 : (Unit) := (())
theorem R35Ahclosed_650 : ((sExpectLitM [125] (999968)) (R35ACS_650 ++ [44])) = some (R35ACA_650, [44]) := by rfl
theorem hlift_R35A_650 : ∀ extra : List Nat, ((sExpectLitM [125] (999968)) (R35ACS_650 ++ 44 :: extra)) = some (R35ACA_650, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999968)) R35ACS_650 44 R35ACA_650 R35Ahclosed_650

def R35ACS_651 : List Nat := []
def R35ACA_651 : (Unit) := (())
theorem R35Ahclosed_651 : (sSkipWsM 999969 (R35ACS_651 ++ [44])) = some (R35ACA_651, [44]) := by rfl
theorem hlift_R35A_651 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_651 ++ 44 :: extra)) = some (R35ACA_651, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_651 44 R35ACA_651 R35Ahclosed_651

def R35ACS_652 : List Nat := []
def R35ACA_652 : (Unit) := (())
theorem R35Ahclosed_652 : (sSkipWsM 999968 (R35ACS_652 ++ [123])) = some (R35ACA_652, [123]) := by rfl
theorem hlift_R35A_652 : ∀ extra : List Nat, (sSkipWsM 999968 (R35ACS_652 ++ 123 :: extra)) = some (R35ACA_652, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999968) R35ACS_652 123 R35ACA_652 R35Ahclosed_652

def R35ACS_653 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 55, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 55, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 50, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_653 : (CStmt) := ((CStmt.mk 128 (CStKind.ckStorageDead 14)))
theorem R35Ahclosed_653 : (cStmt 999968 (R35ACS_653 ++ [44])) = some (R35ACA_653, [44]) := by rfl
theorem hlift_R35A_653 : ∀ extra : List Nat, (cStmt 999968 (R35ACS_653 ++ 44 :: extra)) = some (R35ACA_653, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999968) R35ACS_653 44 R35ACA_653 R35Ahclosed_653

def R35ACS_654 : List Nat := []
def R35ACA_654 : (Unit) := (())
theorem R35Ahclosed_654 : (sSkipWsM 999968 (R35ACS_654 ++ [44])) = some (R35ACA_654, [44]) := by rfl
theorem hlift_R35A_654 : ∀ extra : List Nat, (sSkipWsM 999968 (R35ACS_654 ++ 44 :: extra)) = some (R35ACA_654, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999968) R35ACS_654 44 R35ACA_654 R35Ahclosed_654

def R35ACS_655 : List Nat := []
def R35ACA_655 : (Unit) := (())
theorem R35Ahclosed_655 : (sSkipWsM 999967 (R35ACS_655 ++ [123])) = some (R35ACA_655, [123]) := by rfl
theorem hlift_R35A_655 : ∀ extra : List Nat, (sSkipWsM 999967 (R35ACS_655 ++ 123 :: extra)) = some (R35ACA_655, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999967) R35ACS_655 123 R35ACA_655 R35Ahclosed_655

end MirAlloc
