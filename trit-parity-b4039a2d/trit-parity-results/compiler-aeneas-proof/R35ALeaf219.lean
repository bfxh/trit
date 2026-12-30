import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3504 : List Nat := [34, 105, 100, 34]
def R35ACA_3504 : (Unit) := (())
theorem R35Ahclosed_3504 : ((sExpectLitM [34, 105, 100, 34] (999861)) (R35ACS_3504 ++ [58])) = some (R35ACA_3504, [58]) := by rfl
theorem hlift_R35A_3504 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999861)) (R35ACS_3504 ++ 58 :: extra)) = some (R35ACA_3504, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999861)) R35ACS_3504 58 R35ACA_3504 R35Ahclosed_3504

def R35ACS_3505 : List Nat := [58]
def R35ACA_3505 : (Unit) := (())
theorem R35Ahclosed_3505 : ((sExpectLitM [58] (999861)) (R35ACS_3505 ++ [50])) = some (R35ACA_3505, [50]) := by rfl
theorem hlift_R35A_3505 : ∀ extra : List Nat, ((sExpectLitM [58] (999861)) (R35ACS_3505 ++ 50 :: extra)) = some (R35ACA_3505, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999861)) R35ACS_3505 50 R35ACA_3505 R35Ahclosed_3505

def R35ACS_3506 : List Nat := [50, 53, 48]
def R35ACA_3506 : (Nat) := (250)
theorem R35Ahclosed_3506 : (cNat 999861 (R35ACS_3506 ++ [44])) = some (R35ACA_3506, [44]) := by rfl
theorem hlift_R35A_3506 : ∀ extra : List Nat, (cNat 999861 (R35ACS_3506 ++ 44 :: extra)) = some (R35ACA_3506, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999861) R35ACS_3506 44 R35ACA_3506 R35Ahclosed_3506

def R35ACS_3507 : List Nat := [44]
def R35ACA_3507 : (Unit) := (())
theorem R35Ahclosed_3507 : ((sExpectLitM [44] (999861)) (R35ACS_3507 ++ [34])) = some (R35ACA_3507, [34]) := by rfl
theorem hlift_R35A_3507 : ∀ extra : List Nat, ((sExpectLitM [44] (999861)) (R35ACS_3507 ++ 34 :: extra)) = some (R35ACA_3507, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999861)) R35ACS_3507 34 R35ACA_3507 R35Ahclosed_3507

def R35ACS_3508 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_3508 : (Unit) := (())
theorem R35Ahclosed_3508 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999861)) (R35ACS_3508 ++ [58])) = some (R35ACA_3508, [58]) := by rfl
theorem hlift_R35A_3508 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999861)) (R35ACS_3508 ++ 58 :: extra)) = some (R35ACA_3508, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999861)) R35ACS_3508 58 R35ACA_3508 R35Ahclosed_3508

def R35ACS_3509 : List Nat := [58]
def R35ACA_3509 : (Unit) := (())
theorem R35Ahclosed_3509 : ((sExpectLitM [58] (999861)) (R35ACS_3509 ++ [91])) = some (R35ACA_3509, [91]) := by rfl
theorem hlift_R35A_3509 : ∀ extra : List Nat, ((sExpectLitM [58] (999861)) (R35ACS_3509 ++ 91 :: extra)) = some (R35ACA_3509, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999861)) R35ACS_3509 91 R35ACA_3509 R35Ahclosed_3509

def R35ACS_3510 : List Nat := [91]
def R35ACA_3510 : (Unit) := (())
theorem R35Ahclosed_3510 : ((sExpectLitM [91] (999861)) (R35ACS_3510 ++ [123])) = some (R35ACA_3510, [123]) := by rfl
theorem hlift_R35A_3510 : ∀ extra : List Nat, ((sExpectLitM [91] (999861)) (R35ACS_3510 ++ 123 :: extra)) = some (R35ACA_3510, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999861)) R35ACS_3510 123 R35ACA_3510 R35Ahclosed_3510

def R35ACS_3511 : List Nat := []
def R35ACA_3511 : (Unit) := (())
theorem R35Ahclosed_3511 : (sSkipWsM 999860 (R35ACS_3511 ++ [123])) = some (R35ACA_3511, [123]) := by rfl
theorem hlift_R35A_3511 : ∀ extra : List Nat, (sSkipWsM 999860 (R35ACS_3511 ++ 123 :: extra)) = some (R35ACA_3511, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999860) R35ACS_3511 123 R35ACA_3511 R35Ahclosed_3511

def R35ACS_3512 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 52, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 52, 44, 34, 99, 111, 108, 34, 58, 50, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 52, 54, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 53, 54, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3512 : (CStmt) := ((CStmt.mk 1465 (CStKind.ckStorageLive 56)))
theorem R35Ahclosed_3512 : (cStmt 999860 (R35ACS_3512 ++ [44])) = some (R35ACA_3512, [44]) := by rfl
theorem hlift_R35A_3512 : ∀ extra : List Nat, (cStmt 999860 (R35ACS_3512 ++ 44 :: extra)) = some (R35ACA_3512, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999860) R35ACS_3512 44 R35ACA_3512 R35Ahclosed_3512

def R35ACS_3513 : List Nat := []
def R35ACA_3513 : (Unit) := (())
theorem R35Ahclosed_3513 : (sSkipWsM 999860 (R35ACS_3513 ++ [44])) = some (R35ACA_3513, [44]) := by rfl
theorem hlift_R35A_3513 : ∀ extra : List Nat, (sSkipWsM 999860 (R35ACS_3513 ++ 44 :: extra)) = some (R35ACA_3513, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999860) R35ACS_3513 44 R35ACA_3513 R35Ahclosed_3513

def R35ACS_3514 : List Nat := []
def R35ACA_3514 : (Unit) := (())
theorem R35Ahclosed_3514 : (sSkipWsM 999859 (R35ACS_3514 ++ [123])) = some (R35ACA_3514, [123]) := by rfl
theorem hlift_R35A_3514 : ∀ extra : List Nat, (sSkipWsM 999859 (R35ACS_3514 ++ 123 :: extra)) = some (R35ACA_3514, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999859) R35ACS_3514 123 R35ACA_3514 R35Ahclosed_3514

def R35ACS_3515 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 52, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 52, 44, 34, 99, 111, 108, 34, 58, 52, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 52, 54, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 53, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3515 : (CStmt) := ((CStmt.mk 1466 (CStKind.ckStorageLive 57)))
theorem R35Ahclosed_3515 : (cStmt 999859 (R35ACS_3515 ++ [44])) = some (R35ACA_3515, [44]) := by rfl
theorem hlift_R35A_3515 : ∀ extra : List Nat, (cStmt 999859 (R35ACS_3515 ++ 44 :: extra)) = some (R35ACA_3515, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999859) R35ACS_3515 44 R35ACA_3515 R35Ahclosed_3515

def R35ACS_3516 : List Nat := []
def R35ACA_3516 : (Unit) := (())
theorem R35Ahclosed_3516 : (sSkipWsM 999859 (R35ACS_3516 ++ [44])) = some (R35ACA_3516, [44]) := by rfl
theorem hlift_R35A_3516 : ∀ extra : List Nat, (sSkipWsM 999859 (R35ACS_3516 ++ 44 :: extra)) = some (R35ACA_3516, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999859) R35ACS_3516 44 R35ACA_3516 R35Ahclosed_3516

def R35ACS_3517 : List Nat := []
def R35ACA_3517 : (Unit) := (())
theorem R35Ahclosed_3517 : (sSkipWsM 999858 (R35ACS_3517 ++ [123])) = some (R35ACA_3517, [123]) := by rfl
theorem hlift_R35A_3517 : ∀ extra : List Nat, (sSkipWsM 999858 (R35ACS_3517 ++ 123 :: extra)) = some (R35ACA_3517, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999858) R35ACS_3517 123 R35ACA_3517 R35Ahclosed_3517

def R35ACS_3518 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 52, 44, 34, 99, 111, 108, 34, 58, 51, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 52, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 52, 54, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 53, 56, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3518 : (CStmt) := ((CStmt.mk 1467 (CStKind.ckStorageLive 58)))
theorem R35Ahclosed_3518 : (cStmt 999858 (R35ACS_3518 ++ [44])) = some (R35ACA_3518, [44]) := by rfl
theorem hlift_R35A_3518 : ∀ extra : List Nat, (cStmt 999858 (R35ACS_3518 ++ 44 :: extra)) = some (R35ACA_3518, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999858) R35ACS_3518 44 R35ACA_3518 R35Ahclosed_3518

def R35ACS_3519 : List Nat := []
def R35ACA_3519 : (Unit) := (())
theorem R35Ahclosed_3519 : (sSkipWsM 999858 (R35ACS_3519 ++ [44])) = some (R35ACA_3519, [44]) := by rfl
theorem hlift_R35A_3519 : ∀ extra : List Nat, (sSkipWsM 999858 (R35ACS_3519 ++ 44 :: extra)) = some (R35ACA_3519, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999858) R35ACS_3519 44 R35ACA_3519 R35Ahclosed_3519

end MirAlloc
