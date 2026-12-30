import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_592 : List Nat := [91]
def R35ACA_592 : (Unit) := (())
theorem R35Ahclosed_592 : ((sExpectLitM [91] (999967)) (R35ACS_592 ++ [123])) = some (R35ACA_592, [123]) := by rfl
theorem hlift_R35A_592 : ∀ extra : List Nat, ((sExpectLitM [91] (999967)) (R35ACS_592 ++ 123 :: extra)) = some (R35ACA_592, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999967)) R35ACS_592 123 R35ACA_592 R35Ahclosed_592

def R35ACS_593 : List Nat := []
def R35ACA_593 : (Unit) := (())
theorem R35Ahclosed_593 : (sSkipWsM 999966 (R35ACS_593 ++ [123])) = some (R35ACA_593, [123]) := by rfl
theorem hlift_R35A_593 : ∀ extra : List Nat, (sSkipWsM 999966 (R35ACS_593 ++ 123 :: extra)) = some (R35ACA_593, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999966) R35ACS_593 123 R35ACA_593 R35Ahclosed_593

def R35ACS_594 : List Nat := [123]
def R35ACA_594 : (Unit) := (())
theorem R35Ahclosed_594 : ((sExpectLitM [123] (999965)) (R35ACS_594 ++ [34])) = some (R35ACA_594, [34]) := by rfl
theorem hlift_R35A_594 : ∀ extra : List Nat, ((sExpectLitM [123] (999965)) (R35ACS_594 ++ 34 :: extra)) = some (R35ACA_594, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999965)) R35ACS_594 34 R35ACA_594 R35Ahclosed_594

def R35ACS_595 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_595 : (Unit) := (())
theorem R35Ahclosed_595 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999965)) (R35ACS_595 ++ [58])) = some (R35ACA_595, [58]) := by rfl
theorem hlift_R35A_595 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999965)) (R35ACS_595 ++ 58 :: extra)) = some (R35ACA_595, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999965)) R35ACS_595 58 R35ACA_595 R35Ahclosed_595

def R35ACS_596 : List Nat := [58]
def R35ACA_596 : (Unit) := (())
theorem R35Ahclosed_596 : ((sExpectLitM [58] (999965)) (R35ACS_596 ++ [123])) = some (R35ACA_596, [123]) := by rfl
theorem hlift_R35A_596 : ∀ extra : List Nat, ((sExpectLitM [58] (999965)) (R35ACS_596 ++ 123 :: extra)) = some (R35ACA_596, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999965)) R35ACS_596 123 R35ACA_596 R35Ahclosed_596

def R35ACS_597 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 50, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 55, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_597 : (Unit) := (())
theorem R35Ahclosed_597 : (cSkipVal 999965 (R35ACS_597 ++ [44])) = some (R35ACA_597, [44]) := by rfl
theorem hlift_R35A_597 : ∀ extra : List Nat, (cSkipVal 999965 (R35ACS_597 ++ 44 :: extra)) = some (R35ACA_597, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999965) R35ACS_597 44 R35ACA_597 R35Ahclosed_597

def R35ACS_598 : List Nat := [44]
def R35ACA_598 : (Unit) := (())
theorem R35Ahclosed_598 : ((sExpectLitM [44] (999965)) (R35ACS_598 ++ [34])) = some (R35ACA_598, [34]) := by rfl
theorem hlift_R35A_598 : ∀ extra : List Nat, ((sExpectLitM [44] (999965)) (R35ACS_598 ++ 34 :: extra)) = some (R35ACA_598, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999965)) R35ACS_598 34 R35ACA_598 R35Ahclosed_598

def R35ACS_599 : List Nat := [34, 105, 100, 34]
def R35ACA_599 : (Unit) := (())
theorem R35Ahclosed_599 : ((sExpectLitM [34, 105, 100, 34] (999965)) (R35ACS_599 ++ [58])) = some (R35ACA_599, [58]) := by rfl
theorem hlift_R35A_599 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999965)) (R35ACS_599 ++ 58 :: extra)) = some (R35ACA_599, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999965)) R35ACS_599 58 R35ACA_599 R35Ahclosed_599

def R35ACS_600 : List Nat := [58]
def R35ACA_600 : (Unit) := (())
theorem R35Ahclosed_600 : ((sExpectLitM [58] (999965)) (R35ACS_600 ++ [50])) = some (R35ACA_600, [50]) := by rfl
theorem hlift_R35A_600 : ∀ extra : List Nat, ((sExpectLitM [58] (999965)) (R35ACS_600 ++ 50 :: extra)) = some (R35ACA_600, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999965)) R35ACS_600 50 R35ACA_600 R35Ahclosed_600

def R35ACS_601 : List Nat := [50, 49]
def R35ACA_601 : (Nat) := (21)
theorem R35Ahclosed_601 : (cNat 999965 (R35ACS_601 ++ [44])) = some (R35ACA_601, [44]) := by rfl
theorem hlift_R35A_601 : ∀ extra : List Nat, (cNat 999965 (R35ACS_601 ++ 44 :: extra)) = some (R35ACA_601, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999965) R35ACS_601 44 R35ACA_601 R35Ahclosed_601

def R35ACS_602 : List Nat := [44]
def R35ACA_602 : (Unit) := (())
theorem R35Ahclosed_602 : ((sExpectLitM [44] (999965)) (R35ACS_602 ++ [34])) = some (R35ACA_602, [34]) := by rfl
theorem hlift_R35A_602 : ∀ extra : List Nat, ((sExpectLitM [44] (999965)) (R35ACS_602 ++ 34 :: extra)) = some (R35ACA_602, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999965)) R35ACS_602 34 R35ACA_602 R35Ahclosed_602

def R35ACS_603 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_603 : (Unit) := (())
theorem R35Ahclosed_603 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999965)) (R35ACS_603 ++ [58])) = some (R35ACA_603, [58]) := by rfl
theorem hlift_R35A_603 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999965)) (R35ACS_603 ++ 58 :: extra)) = some (R35ACA_603, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999965)) R35ACS_603 58 R35ACA_603 R35Ahclosed_603

def R35ACS_604 : List Nat := [58]
def R35ACA_604 : (Unit) := (())
theorem R35Ahclosed_604 : ((sExpectLitM [58] (999965)) (R35ACS_604 ++ [91])) = some (R35ACA_604, [91]) := by rfl
theorem hlift_R35A_604 : ∀ extra : List Nat, ((sExpectLitM [58] (999965)) (R35ACS_604 ++ 91 :: extra)) = some (R35ACA_604, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999965)) R35ACS_604 91 R35ACA_604 R35Ahclosed_604

def R35ACS_605 : List Nat := [91]
def R35ACA_605 : (Unit) := (())
theorem R35Ahclosed_605 : ((sExpectLitM [91] (999965)) (R35ACS_605 ++ [123])) = some (R35ACA_605, [123]) := by rfl
theorem hlift_R35A_605 : ∀ extra : List Nat, ((sExpectLitM [91] (999965)) (R35ACS_605 ++ 123 :: extra)) = some (R35ACA_605, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999965)) R35ACS_605 123 R35ACA_605 R35Ahclosed_605

def R35ACS_606 : List Nat := []
def R35ACA_606 : (Unit) := (())
theorem R35Ahclosed_606 : (sSkipWsM 999964 (R35ACS_606 ++ [123])) = some (R35ACA_606, [123]) := by rfl
theorem hlift_R35A_606 : ∀ extra : List Nat, (sSkipWsM 999964 (R35ACS_606 ++ 123 :: extra)) = some (R35ACA_606, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999964) R35ACS_606 123 R35ACA_606 R35Ahclosed_606

def R35ACS_607 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 52, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 52, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_607 : (CStmt) := ((CStmt.mk 108 (CStKind.ckStorageDead 15)))
theorem R35Ahclosed_607 : (cStmt 999964 (R35ACS_607 ++ [44])) = some (R35ACA_607, [44]) := by rfl
theorem hlift_R35A_607 : ∀ extra : List Nat, (cStmt 999964 (R35ACS_607 ++ 44 :: extra)) = some (R35ACA_607, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999964) R35ACS_607 44 R35ACA_607 R35Ahclosed_607

end MirAlloc
