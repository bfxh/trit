import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4560 : List Nat := [58]
def R35ACA_4560 : (Unit) := (())
theorem R35Ahclosed_4560 : ((sExpectLitM [58] (999998)) (R35ACS_4560 ++ [52])) = some (R35ACA_4560, [52]) := by rfl
theorem hlift_R35A_4560 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_4560 ++ 52 :: extra)) = some (R35ACA_4560, 52 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_4560 52 R35ACA_4560 R35Ahclosed_4560

def R35ACS_4561 : List Nat := [52, 48, 49]
def R35ACA_4561 : (Nat) := (401)
theorem R35Ahclosed_4561 : (cNat 999998 (R35ACS_4561 ++ [44])) = some (R35ACA_4561, [44]) := by rfl
theorem hlift_R35A_4561 : ∀ extra : List Nat, (cNat 999998 (R35ACS_4561 ++ 44 :: extra)) = some (R35ACA_4561, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999998) R35ACS_4561 44 R35ACA_4561 R35Ahclosed_4561

def R35ACS_4562 : List Nat := [44]
def R35ACA_4562 : (Unit) := (())
theorem R35Ahclosed_4562 : ((sExpectLitM [44] (999998)) (R35ACS_4562 ++ [34])) = some (R35ACA_4562, [34]) := by rfl
theorem hlift_R35A_4562 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_4562 ++ 34 :: extra)) = some (R35ACA_4562, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_4562 34 R35ACA_4562 R35Ahclosed_4562

def R35ACS_4563 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_4563 : (Unit) := (())
theorem R35Ahclosed_4563 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_4563 ++ [58])) = some (R35ACA_4563, [58]) := by rfl
theorem hlift_R35A_4563 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_4563 ++ 58 :: extra)) = some (R35ACA_4563, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) R35ACS_4563 58 R35ACA_4563 R35Ahclosed_4563

def R35ACS_4564 : List Nat := [58]
def R35ACA_4564 : (Unit) := (())
theorem R35Ahclosed_4564 : ((sExpectLitM [58] (999998)) (R35ACS_4564 ++ [91])) = some (R35ACA_4564, [91]) := by rfl
theorem hlift_R35A_4564 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_4564 ++ 91 :: extra)) = some (R35ACA_4564, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_4564 91 R35ACA_4564 R35Ahclosed_4564

def R35ACS_4565 : List Nat := [91]
def R35ACA_4565 : (Unit) := (())
theorem R35Ahclosed_4565 : ((sExpectLitM [91] (999998)) (R35ACS_4565 ++ [123])) = some (R35ACA_4565, [123]) := by rfl
theorem hlift_R35A_4565 : ∀ extra : List Nat, ((sExpectLitM [91] (999998)) (R35ACS_4565 ++ 123 :: extra)) = some (R35ACA_4565, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999998)) R35ACS_4565 123 R35ACA_4565 R35Ahclosed_4565

def R35ACS_4566 : List Nat := []
def R35ACA_4566 : (Unit) := (())
theorem R35Ahclosed_4566 : (sSkipWsM 999997 (R35ACS_4566 ++ [123])) = some (R35ACA_4566, [123]) := by rfl
theorem hlift_R35A_4566 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_4566 ++ 123 :: extra)) = some (R35ACA_4566, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_4566 123 R35ACA_4566 R35Ahclosed_4566

def R35ACS_4567 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 49, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 53, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4567 : (CStmt) := ((CStmt.mk 1859 (CStKind.ckStorageLive 0)))
theorem R35Ahclosed_4567 : (cStmt 999997 (R35ACS_4567 ++ [44])) = some (R35ACA_4567, [44]) := by rfl
theorem hlift_R35A_4567 : ∀ extra : List Nat, (cStmt 999997 (R35ACS_4567 ++ 44 :: extra)) = some (R35ACA_4567, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999997) R35ACS_4567 44 R35ACA_4567 R35Ahclosed_4567

def R35ACS_4568 : List Nat := []
def R35ACA_4568 : (Unit) := (())
theorem R35Ahclosed_4568 : (sSkipWsM 999997 (R35ACS_4568 ++ [44])) = some (R35ACA_4568, [44]) := by rfl
theorem hlift_R35A_4568 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_4568 ++ 44 :: extra)) = some (R35ACA_4568, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_4568 44 R35ACA_4568 R35Ahclosed_4568

def R35ACS_4569 : List Nat := []
def R35ACA_4569 : (Unit) := (())
theorem R35Ahclosed_4569 : (sSkipWsM 999996 (R35ACS_4569 ++ [123])) = some (R35ACA_4569, [123]) := by rfl
theorem hlift_R35A_4569 : ∀ extra : List Nat, (sSkipWsM 999996 (R35ACS_4569 ++ 123 :: extra)) = some (R35ACA_4569, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999996) R35ACS_4569 123 R35ACA_4569 R35Ahclosed_4569

def R35ACS_4570 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 49, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 54, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4570 : (CStmt) := ((CStmt.mk 1860 (CStKind.ckStorageLive 3)))
theorem R35Ahclosed_4570 : (cStmt 999996 (R35ACS_4570 ++ [44])) = some (R35ACA_4570, [44]) := by rfl
theorem hlift_R35A_4570 : ∀ extra : List Nat, (cStmt 999996 (R35ACS_4570 ++ 44 :: extra)) = some (R35ACA_4570, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999996) R35ACS_4570 44 R35ACA_4570 R35Ahclosed_4570

def R35ACS_4571 : List Nat := []
def R35ACA_4571 : (Unit) := (())
theorem R35Ahclosed_4571 : (sSkipWsM 999996 (R35ACS_4571 ++ [44])) = some (R35ACA_4571, [44]) := by rfl
theorem hlift_R35A_4571 : ∀ extra : List Nat, (sSkipWsM 999996 (R35ACS_4571 ++ 44 :: extra)) = some (R35ACA_4571, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999996) R35ACS_4571 44 R35ACA_4571 R35Ahclosed_4571

def R35ACS_4572 : List Nat := []
def R35ACA_4572 : (Unit) := (())
theorem R35Ahclosed_4572 : (sSkipWsM 999995 (R35ACS_4572 ++ [123])) = some (R35ACA_4572, [123]) := by rfl
theorem hlift_R35A_4572 : ∀ extra : List Nat, (sSkipWsM 999995 (R35ACS_4572 ++ 123 :: extra)) = some (R35ACA_4572, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999995) R35ACS_4572 123 R35ACA_4572 R35Ahclosed_4572

def R35ACS_4573 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 49, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 54, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4573 : (CStmt) := ((CStmt.mk 1861 (CStKind.ckStorageLive 4)))
theorem R35Ahclosed_4573 : (cStmt 999995 (R35ACS_4573 ++ [44])) = some (R35ACA_4573, [44]) := by rfl
theorem hlift_R35A_4573 : ∀ extra : List Nat, (cStmt 999995 (R35ACS_4573 ++ 44 :: extra)) = some (R35ACA_4573, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999995) R35ACS_4573 44 R35ACA_4573 R35Ahclosed_4573

def R35ACS_4574 : List Nat := []
def R35ACA_4574 : (Unit) := (())
theorem R35Ahclosed_4574 : (sSkipWsM 999995 (R35ACS_4574 ++ [44])) = some (R35ACA_4574, [44]) := by rfl
theorem hlift_R35A_4574 : ∀ extra : List Nat, (sSkipWsM 999995 (R35ACS_4574 ++ 44 :: extra)) = some (R35ACA_4574, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999995) R35ACS_4574 44 R35ACA_4574 R35Ahclosed_4574

def R35ACS_4575 : List Nat := []
def R35ACA_4575 : (Unit) := (())
theorem R35Ahclosed_4575 : (sSkipWsM 999994 (R35ACS_4575 ++ [123])) = some (R35ACA_4575, [123]) := by rfl
theorem hlift_R35A_4575 : ∀ extra : List Nat, (sSkipWsM 999994 (R35ACS_4575 ++ 123 :: extra)) = some (R35ACA_4575, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999994) R35ACS_4575 123 R35ACA_4575 R35Ahclosed_4575

end MirAlloc
