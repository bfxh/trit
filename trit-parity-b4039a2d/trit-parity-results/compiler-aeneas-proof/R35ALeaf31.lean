import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_496 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 54, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_496 : (CStmt) := ((CStmt.mk 68 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_496 : (cStmt 999969 (R35ACS_496 ++ [44])) = some (R35ACA_496, [44]) := by rfl
theorem hlift_R35A_496 : ∀ extra : List Nat, (cStmt 999969 (R35ACS_496 ++ 44 :: extra)) = some (R35ACA_496, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999969) R35ACS_496 44 R35ACA_496 R35Ahclosed_496

def R35ACS_497 : List Nat := []
def R35ACA_497 : (Unit) := (())
theorem R35Ahclosed_497 : (sSkipWsM 999969 (R35ACS_497 ++ [44])) = some (R35ACA_497, [44]) := by rfl
theorem hlift_R35A_497 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_497 ++ 44 :: extra)) = some (R35ACA_497, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_497 44 R35ACA_497 R35Ahclosed_497

def R35ACS_498 : List Nat := []
def R35ACA_498 : (Unit) := (())
theorem R35Ahclosed_498 : (sSkipWsM 999968 (R35ACS_498 ++ [123])) = some (R35ACA_498, [123]) := by rfl
theorem hlift_R35A_498 : ∀ extra : List Nat, (sSkipWsM 999968 (R35ACS_498 ++ 123 :: extra)) = some (R35ACA_498, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999968) R35ACS_498 123 R35ACA_498 R35Ahclosed_498

def R35ACS_499 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 54, 57, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_499 : (CStmt) := ((CStmt.mk 69 CStKind.ckReturn))
theorem R35Ahclosed_499 : (cStmt 999968 (R35ACS_499 ++ [93])) = some (R35ACA_499, [93]) := by rfl
theorem hlift_R35A_499 : ∀ extra : List Nat, (cStmt 999968 (R35ACS_499 ++ 93 :: extra)) = some (R35ACA_499, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999968) R35ACS_499 93 R35ACA_499 R35Ahclosed_499

def R35ACS_500 : List Nat := []
def R35ACA_500 : (Unit) := (())
theorem R35Ahclosed_500 : (sSkipWsM 999968 (R35ACS_500 ++ [93])) = some (R35ACA_500, [93]) := by rfl
theorem hlift_R35A_500 : ∀ extra : List Nat, (sSkipWsM 999968 (R35ACS_500 ++ 93 :: extra)) = some (R35ACA_500, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999968) R35ACS_500 93 R35ACA_500 R35Ahclosed_500

def R35ACS_501 : List Nat := [125]
def R35ACA_501 : (Unit) := (())
theorem R35Ahclosed_501 : ((sExpectLitM [125] (999980)) (R35ACS_501 ++ [93])) = some (R35ACA_501, [93]) := by rfl
theorem hlift_R35A_501 : ∀ extra : List Nat, ((sExpectLitM [125] (999980)) (R35ACS_501 ++ 93 :: extra)) = some (R35ACA_501, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999980)) R35ACS_501 93 R35ACA_501 R35Ahclosed_501

def R35ACS_502 : List Nat := []
def R35ACA_502 : (Unit) := (())
theorem R35Ahclosed_502 : (sSkipWsM 999981 (R35ACS_502 ++ [93])) = some (R35ACA_502, [93]) := by rfl
theorem hlift_R35A_502 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_502 ++ 93 :: extra)) = some (R35ACA_502, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_502 93 R35ACA_502 R35Ahclosed_502

def R35ACS_503 : List Nat := [125]
def R35ACA_503 : (Unit) := (())
theorem R35Ahclosed_503 : ((sExpectLitM [125] (999983)) (R35ACS_503 ++ [125])) = some (R35ACA_503, [125]) := by rfl
theorem hlift_R35A_503 : ∀ extra : List Nat, ((sExpectLitM [125] (999983)) (R35ACS_503 ++ 125 :: extra)) = some (R35ACA_503, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999983)) R35ACS_503 125 R35ACA_503 R35Ahclosed_503

def R35ACS_504 : List Nat := [125]
def R35ACA_504 : (Unit) := (())
theorem R35Ahclosed_504 : ((sExpectLitM [125] (999983)) (R35ACS_504 ++ [44])) = some (R35ACA_504, [44]) := by rfl
theorem hlift_R35A_504 : ∀ extra : List Nat, ((sExpectLitM [125] (999983)) (R35ACS_504 ++ 44 :: extra)) = some (R35ACA_504, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999983)) R35ACS_504 44 R35ACA_504 R35Ahclosed_504

def R35ACS_505 : List Nat := [44]
def R35ACA_505 : (Unit) := (())
theorem R35Ahclosed_505 : ((sExpectLitM [44] (999984)) (R35ACS_505 ++ [34])) = some (R35ACA_505, [34]) := by rfl
theorem hlift_R35A_505 : ∀ extra : List Nat, ((sExpectLitM [44] (999984)) (R35ACS_505 ++ 34 :: extra)) = some (R35ACA_505, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999984)) R35ACS_505 34 R35ACA_505 R35Ahclosed_505

def R35ACS_506 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_506 : (Unit) := (())
theorem R35Ahclosed_506 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999984)) (R35ACS_506 ++ [58])) = some (R35ACA_506, [58]) := by rfl
theorem hlift_R35A_506 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999984)) (R35ACS_506 ++ 58 :: extra)) = some (R35ACA_506, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999984)) R35ACS_506 58 R35ACA_506 R35Ahclosed_506

def R35ACS_507 : List Nat := [58]
def R35ACA_507 : (Unit) := (())
theorem R35Ahclosed_507 : ((sExpectLitM [58] (999984)) (R35ACS_507 ++ [91])) = some (R35ACA_507, [91]) := by rfl
theorem hlift_R35A_507 : ∀ extra : List Nat, ((sExpectLitM [58] (999984)) (R35ACS_507 ++ 91 :: extra)) = some (R35ACA_507, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999984)) R35ACS_507 91 R35ACA_507 R35Ahclosed_507

def R35ACS_508 : List Nat := [91, 93]
def R35ACA_508 : (Unit) := (())
theorem R35Ahclosed_508 : (cSkipVal 999984 (R35ACS_508 ++ [125])) = some (R35ACA_508, [125]) := by rfl
theorem hlift_R35A_508 : ∀ extra : List Nat, (cSkipVal 999984 (R35ACS_508 ++ 125 :: extra)) = some (R35ACA_508, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999984) R35ACS_508 125 R35ACA_508 R35Ahclosed_508

def R35ACS_509 : List Nat := [125]
def R35ACA_509 : (Unit) := (())
theorem R35Ahclosed_509 : ((sExpectLitM [125] (999984)) (R35ACS_509 ++ [44])) = some (R35ACA_509, [44]) := by rfl
theorem hlift_R35A_509 : ∀ extra : List Nat, ((sExpectLitM [125] (999984)) (R35ACS_509 ++ 44 :: extra)) = some (R35ACA_509, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999984)) R35ACS_509 44 R35ACA_509 R35Ahclosed_509

def R35ACS_510 : List Nat := []
def R35ACA_510 : (Unit) := (())
theorem R35Ahclosed_510 : (sSkipWsM 999985 (R35ACS_510 ++ [44])) = some (R35ACA_510, [44]) := by rfl
theorem hlift_R35A_510 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_510 ++ 44 :: extra)) = some (R35ACA_510, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_510 44 R35ACA_510 R35Ahclosed_510

def R35ACS_511 : List Nat := []
def R35ACA_511 : (Unit) := (())
theorem R35Ahclosed_511 : (sSkipWsM 999984 (R35ACS_511 ++ [123])) = some (R35ACA_511, [123]) := by rfl
theorem hlift_R35A_511 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_511 ++ 123 :: extra)) = some (R35ACA_511, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_511 123 R35ACA_511 R35Ahclosed_511

end MirAlloc
