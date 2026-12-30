import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2512 : List Nat := []
def R35ACA_2512 : (Unit) := (())
theorem R35Ahclosed_2512 : (sSkipWsM 999974 (R35ACS_2512 ++ [44])) = some (R35ACA_2512, [44]) := by rfl
theorem hlift_R35A_2512 : ∀ extra : List Nat, (sSkipWsM 999974 (R35ACS_2512 ++ 44 :: extra)) = some (R35ACA_2512, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999974) R35ACS_2512 44 R35ACA_2512 R35Ahclosed_2512

def R35ACS_2513 : List Nat := []
def R35ACA_2513 : (Unit) := (())
theorem R35Ahclosed_2513 : (sSkipWsM 999973 (R35ACS_2513 ++ [123])) = some (R35ACA_2513, [123]) := by rfl
theorem hlift_R35A_2513 : ∀ extra : List Nat, (sSkipWsM 999973 (R35ACS_2513 ++ 123 :: extra)) = some (R35ACA_2513, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999973) R35ACS_2513 123 R35ACA_2513 R35Ahclosed_2513

def R35ACS_2514 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 57, 52, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 56, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2514 : (CStmt) := ((CStmt.mk 949 (CStKind.ckStorageDead 8)))
theorem R35Ahclosed_2514 : (cStmt 999973 (R35ACS_2514 ++ [44])) = some (R35ACA_2514, [44]) := by rfl
theorem hlift_R35A_2514 : ∀ extra : List Nat, (cStmt 999973 (R35ACS_2514 ++ 44 :: extra)) = some (R35ACA_2514, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999973) R35ACS_2514 44 R35ACA_2514 R35Ahclosed_2514

def R35ACS_2515 : List Nat := []
def R35ACA_2515 : (Unit) := (())
theorem R35Ahclosed_2515 : (sSkipWsM 999973 (R35ACS_2515 ++ [44])) = some (R35ACA_2515, [44]) := by rfl
theorem hlift_R35A_2515 : ∀ extra : List Nat, (sSkipWsM 999973 (R35ACS_2515 ++ 44 :: extra)) = some (R35ACA_2515, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999973) R35ACS_2515 44 R35ACA_2515 R35Ahclosed_2515

def R35ACS_2516 : List Nat := []
def R35ACA_2516 : (Unit) := (())
theorem R35Ahclosed_2516 : (sSkipWsM 999972 (R35ACS_2516 ++ [123])) = some (R35ACA_2516, [123]) := by rfl
theorem hlift_R35A_2516 : ∀ extra : List Nat, (sSkipWsM 999972 (R35ACS_2516 ++ 123 :: extra)) = some (R35ACA_2516, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999972) R35ACS_2516 123 R35ACA_2516 R35Ahclosed_2516

def R35ACS_2517 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 51, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 57, 53, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2517 : (CStmt) := ((CStmt.mk 950 (CStKind.ckStorageDead 4)))
theorem R35Ahclosed_2517 : (cStmt 999972 (R35ACS_2517 ++ [44])) = some (R35ACA_2517, [44]) := by rfl
theorem hlift_R35A_2517 : ∀ extra : List Nat, (cStmt 999972 (R35ACS_2517 ++ 44 :: extra)) = some (R35ACA_2517, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999972) R35ACS_2517 44 R35ACA_2517 R35Ahclosed_2517

def R35ACS_2518 : List Nat := []
def R35ACA_2518 : (Unit) := (())
theorem R35Ahclosed_2518 : (sSkipWsM 999972 (R35ACS_2518 ++ [44])) = some (R35ACA_2518, [44]) := by rfl
theorem hlift_R35A_2518 : ∀ extra : List Nat, (sSkipWsM 999972 (R35ACS_2518 ++ 44 :: extra)) = some (R35ACA_2518, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999972) R35ACS_2518 44 R35ACA_2518 R35Ahclosed_2518

def R35ACS_2519 : List Nat := []
def R35ACA_2519 : (Unit) := (())
theorem R35Ahclosed_2519 : (sSkipWsM 999971 (R35ACS_2519 ++ [123])) = some (R35ACA_2519, [123]) := by rfl
theorem hlift_R35A_2519 : ∀ extra : List Nat, (sSkipWsM 999971 (R35ACS_2519 ++ 123 :: extra)) = some (R35ACA_2519, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999971) R35ACS_2519 123 R35ACA_2519 R35Ahclosed_2519

def R35ACS_2520 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 57, 53, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2520 : (CStmt) := ((CStmt.mk 958 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_2520 : (cStmt 999971 (R35ACS_2520 ++ [44])) = some (R35ACA_2520, [44]) := by rfl
theorem hlift_R35A_2520 : ∀ extra : List Nat, (cStmt 999971 (R35ACS_2520 ++ 44 :: extra)) = some (R35ACA_2520, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999971) R35ACS_2520 44 R35ACA_2520 R35Ahclosed_2520

def R35ACS_2521 : List Nat := []
def R35ACA_2521 : (Unit) := (())
theorem R35Ahclosed_2521 : (sSkipWsM 999971 (R35ACS_2521 ++ [44])) = some (R35ACA_2521, [44]) := by rfl
theorem hlift_R35A_2521 : ∀ extra : List Nat, (sSkipWsM 999971 (R35ACS_2521 ++ 44 :: extra)) = some (R35ACA_2521, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999971) R35ACS_2521 44 R35ACA_2521 R35Ahclosed_2521

def R35ACS_2522 : List Nat := []
def R35ACA_2522 : (Unit) := (())
theorem R35Ahclosed_2522 : (sSkipWsM 999970 (R35ACS_2522 ++ [123])) = some (R35ACA_2522, [123]) := by rfl
theorem hlift_R35A_2522 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_2522 ++ 123 :: extra)) = some (R35ACA_2522, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_2522 123 R35ACA_2522 R35Ahclosed_2522

def R35ACS_2523 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 57, 53, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2523 : (CStmt) := ((CStmt.mk 959 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_2523 : (cStmt 999970 (R35ACS_2523 ++ [44])) = some (R35ACA_2523, [44]) := by rfl
theorem hlift_R35A_2523 : ∀ extra : List Nat, (cStmt 999970 (R35ACS_2523 ++ 44 :: extra)) = some (R35ACA_2523, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999970) R35ACS_2523 44 R35ACA_2523 R35Ahclosed_2523

def R35ACS_2524 : List Nat := []
def R35ACA_2524 : (Unit) := (())
theorem R35Ahclosed_2524 : (sSkipWsM 999970 (R35ACS_2524 ++ [44])) = some (R35ACA_2524, [44]) := by rfl
theorem hlift_R35A_2524 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_2524 ++ 44 :: extra)) = some (R35ACA_2524, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_2524 44 R35ACA_2524 R35Ahclosed_2524

def R35ACS_2525 : List Nat := []
def R35ACA_2525 : (Unit) := (())
theorem R35Ahclosed_2525 : (sSkipWsM 999969 (R35ACS_2525 ++ [123])) = some (R35ACA_2525, [123]) := by rfl
theorem hlift_R35A_2525 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_2525 ++ 123 :: extra)) = some (R35ACA_2525, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_2525 123 R35ACA_2525 R35Ahclosed_2525

def R35ACS_2526 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 57, 54, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2526 : (CStmt) := ((CStmt.mk 960 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_2526 : (cStmt 999969 (R35ACS_2526 ++ [44])) = some (R35ACA_2526, [44]) := by rfl
theorem hlift_R35A_2526 : ∀ extra : List Nat, (cStmt 999969 (R35ACS_2526 ++ 44 :: extra)) = some (R35ACA_2526, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999969) R35ACS_2526 44 R35ACA_2526 R35Ahclosed_2526

def R35ACS_2527 : List Nat := []
def R35ACA_2527 : (Unit) := (())
theorem R35Ahclosed_2527 : (sSkipWsM 999969 (R35ACS_2527 ++ [44])) = some (R35ACA_2527, [44]) := by rfl
theorem hlift_R35A_2527 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_2527 ++ 44 :: extra)) = some (R35ACA_2527, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_2527 44 R35ACA_2527 R35Ahclosed_2527

end MirAlloc
