import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4464 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 50, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 50, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 52, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4464 : (CStmt) := ((CStmt.mk 1849 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_4464 : (cStmt 999971 (R35ACS_4464 ++ [44])) = some (R35ACA_4464, [44]) := by rfl
theorem hlift_R35A_4464 : ∀ extra : List Nat, (cStmt 999971 (R35ACS_4464 ++ 44 :: extra)) = some (R35ACA_4464, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999971) R35ACS_4464 44 R35ACA_4464 R35Ahclosed_4464

def R35ACS_4465 : List Nat := []
def R35ACA_4465 : (Unit) := (())
theorem R35Ahclosed_4465 : (sSkipWsM 999971 (R35ACS_4465 ++ [44])) = some (R35ACA_4465, [44]) := by rfl
theorem hlift_R35A_4465 : ∀ extra : List Nat, (sSkipWsM 999971 (R35ACS_4465 ++ 44 :: extra)) = some (R35ACA_4465, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999971) R35ACS_4465 44 R35ACA_4465 R35Ahclosed_4465

def R35ACS_4466 : List Nat := []
def R35ACA_4466 : (Unit) := (())
theorem R35Ahclosed_4466 : (sSkipWsM 999970 (R35ACS_4466 ++ [123])) = some (R35ACA_4466, [123]) := by rfl
theorem hlift_R35A_4466 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_4466 ++ 123 :: extra)) = some (R35ACA_4466, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_4466 123 R35ACA_4466 R35Ahclosed_4466

def R35ACS_4467 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 50, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 50, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 53, 48, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4467 : (CStmt) := ((CStmt.mk 1850 CStKind.ckReturn))
theorem R35Ahclosed_4467 : (cStmt 999970 (R35ACS_4467 ++ [93])) = some (R35ACA_4467, [93]) := by rfl
theorem hlift_R35A_4467 : ∀ extra : List Nat, (cStmt 999970 (R35ACS_4467 ++ 93 :: extra)) = some (R35ACA_4467, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999970) R35ACS_4467 93 R35ACA_4467 R35Ahclosed_4467

def R35ACS_4468 : List Nat := []
def R35ACA_4468 : (Unit) := (())
theorem R35Ahclosed_4468 : (sSkipWsM 999970 (R35ACS_4468 ++ [93])) = some (R35ACA_4468, [93]) := by rfl
theorem hlift_R35A_4468 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_4468 ++ 93 :: extra)) = some (R35ACA_4468, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_4468 93 R35ACA_4468 R35Ahclosed_4468

def R35ACS_4469 : List Nat := [125]
def R35ACA_4469 : (Unit) := (())
theorem R35Ahclosed_4469 : ((sExpectLitM [125] (999985)) (R35ACS_4469 ++ [93])) = some (R35ACA_4469, [93]) := by rfl
theorem hlift_R35A_4469 : ∀ extra : List Nat, ((sExpectLitM [125] (999985)) (R35ACS_4469 ++ 93 :: extra)) = some (R35ACA_4469, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999985)) R35ACS_4469 93 R35ACA_4469 R35Ahclosed_4469

def R35ACS_4470 : List Nat := []
def R35ACA_4470 : (Unit) := (())
theorem R35Ahclosed_4470 : (sSkipWsM 999986 (R35ACS_4470 ++ [93])) = some (R35ACA_4470, [93]) := by rfl
theorem hlift_R35A_4470 : ∀ extra : List Nat, (sSkipWsM 999986 (R35ACS_4470 ++ 93 :: extra)) = some (R35ACA_4470, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999986) R35ACS_4470 93 R35ACA_4470 R35Ahclosed_4470

def R35ACS_4471 : List Nat := [125]
def R35ACA_4471 : (Unit) := (())
theorem R35Ahclosed_4471 : ((sExpectLitM [125] (999988)) (R35ACS_4471 ++ [125])) = some (R35ACA_4471, [125]) := by rfl
theorem hlift_R35A_4471 : ∀ extra : List Nat, ((sExpectLitM [125] (999988)) (R35ACS_4471 ++ 125 :: extra)) = some (R35ACA_4471, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999988)) R35ACS_4471 125 R35ACA_4471 R35Ahclosed_4471

def R35ACS_4472 : List Nat := [125]
def R35ACA_4472 : (Unit) := (())
theorem R35Ahclosed_4472 : ((sExpectLitM [125] (999988)) (R35ACS_4472 ++ [44])) = some (R35ACA_4472, [44]) := by rfl
theorem hlift_R35A_4472 : ∀ extra : List Nat, ((sExpectLitM [125] (999988)) (R35ACS_4472 ++ 44 :: extra)) = some (R35ACA_4472, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999988)) R35ACS_4472 44 R35ACA_4472 R35Ahclosed_4472

def R35ACS_4473 : List Nat := [44]
def R35ACA_4473 : (Unit) := (())
theorem R35Ahclosed_4473 : ((sExpectLitM [44] (999989)) (R35ACS_4473 ++ [34])) = some (R35ACA_4473, [34]) := by rfl
theorem hlift_R35A_4473 : ∀ extra : List Nat, ((sExpectLitM [44] (999989)) (R35ACS_4473 ++ 34 :: extra)) = some (R35ACA_4473, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999989)) R35ACS_4473 34 R35ACA_4473 R35Ahclosed_4473

def R35ACS_4474 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_4474 : (Unit) := (())
theorem R35Ahclosed_4474 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999989)) (R35ACS_4474 ++ [58])) = some (R35ACA_4474, [58]) := by rfl
theorem hlift_R35A_4474 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999989)) (R35ACS_4474 ++ 58 :: extra)) = some (R35ACA_4474, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999989)) R35ACS_4474 58 R35ACA_4474 R35Ahclosed_4474

def R35ACS_4475 : List Nat := [58]
def R35ACA_4475 : (Unit) := (())
theorem R35Ahclosed_4475 : ((sExpectLitM [58] (999989)) (R35ACS_4475 ++ [91])) = some (R35ACA_4475, [91]) := by rfl
theorem hlift_R35A_4475 : ∀ extra : List Nat, ((sExpectLitM [58] (999989)) (R35ACS_4475 ++ 91 :: extra)) = some (R35ACA_4475, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999989)) R35ACS_4475 91 R35ACA_4475 R35Ahclosed_4475

def R35ACS_4476 : List Nat := [91, 93]
def R35ACA_4476 : (Unit) := (())
theorem R35Ahclosed_4476 : (cSkipVal 999989 (R35ACS_4476 ++ [125])) = some (R35ACA_4476, [125]) := by rfl
theorem hlift_R35A_4476 : ∀ extra : List Nat, (cSkipVal 999989 (R35ACS_4476 ++ 125 :: extra)) = some (R35ACA_4476, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999989) R35ACS_4476 125 R35ACA_4476 R35Ahclosed_4476

def R35ACS_4477 : List Nat := [125]
def R35ACA_4477 : (Unit) := (())
theorem R35Ahclosed_4477 : ((sExpectLitM [125] (999989)) (R35ACS_4477 ++ [44])) = some (R35ACA_4477, [44]) := by rfl
theorem hlift_R35A_4477 : ∀ extra : List Nat, ((sExpectLitM [125] (999989)) (R35ACS_4477 ++ 44 :: extra)) = some (R35ACA_4477, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999989)) R35ACS_4477 44 R35ACA_4477 R35Ahclosed_4477

def R35ACS_4478 : List Nat := []
def R35ACA_4478 : (Unit) := (())
theorem R35Ahclosed_4478 : (sSkipWsM 999990 (R35ACS_4478 ++ [44])) = some (R35ACA_4478, [44]) := by rfl
theorem hlift_R35A_4478 : ∀ extra : List Nat, (sSkipWsM 999990 (R35ACS_4478 ++ 44 :: extra)) = some (R35ACA_4478, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999990) R35ACS_4478 44 R35ACA_4478 R35Ahclosed_4478

def R35ACS_4479 : List Nat := []
def R35ACA_4479 : (Unit) := (())
theorem R35Ahclosed_4479 : (sSkipWsM 999989 (R35ACS_4479 ++ [123])) = some (R35ACA_4479, [123]) := by rfl
theorem hlift_R35A_4479 : ∀ extra : List Nat, (sSkipWsM 999989 (R35ACS_4479 ++ 123 :: extra)) = some (R35ACA_4479, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999989) R35ACS_4479 123 R35ACA_4479 R35Ahclosed_4479

end MirAlloc
