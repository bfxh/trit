import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5440 : List Nat := []
def R35ACA_5440 : (Unit) := (())
theorem R35Ahclosed_5440 : (sSkipWsM 999981 (R35ACS_5440 ++ [123])) = some (R35ACA_5440, [123]) := by rfl
theorem hlift_R35A_5440 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_5440 ++ 123 :: extra)) = some (R35ACA_5440, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_5440 123 R35ACA_5440 R35Ahclosed_5440

def R35ACS_5441 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 49, 49, 50, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5441 : (CStmt) := ((CStmt.mk 2112 CStKind.ckReturn))
theorem R35Ahclosed_5441 : (cStmt 999981 (R35ACS_5441 ++ [93])) = some (R35ACA_5441, [93]) := by rfl
theorem hlift_R35A_5441 : ∀ extra : List Nat, (cStmt 999981 (R35ACS_5441 ++ 93 :: extra)) = some (R35ACA_5441, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999981) R35ACS_5441 93 R35ACA_5441 R35Ahclosed_5441

def R35ACS_5442 : List Nat := []
def R35ACA_5442 : (Unit) := (())
theorem R35Ahclosed_5442 : (sSkipWsM 999981 (R35ACS_5442 ++ [93])) = some (R35ACA_5442, [93]) := by rfl
theorem hlift_R35A_5442 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_5442 ++ 93 :: extra)) = some (R35ACA_5442, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_5442 93 R35ACA_5442 R35Ahclosed_5442

def R35ACS_5443 : List Nat := [125]
def R35ACA_5443 : (Unit) := (())
theorem R35Ahclosed_5443 : ((sExpectLitM [125] (999998)) (R35ACS_5443 ++ [44])) = some (R35ACA_5443, [44]) := by rfl
theorem hlift_R35A_5443 : ∀ extra : List Nat, ((sExpectLitM [125] (999998)) (R35ACS_5443 ++ 44 :: extra)) = some (R35ACA_5443, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999998)) R35ACS_5443 44 R35ACA_5443 R35Ahclosed_5443

def R35ACS_5444 : List Nat := [44]
def R35ACA_5444 : (Unit) := (())
theorem R35Ahclosed_5444 : ((sExpectLitM [44] (999999)) (R35ACS_5444 ++ [34])) = some (R35ACA_5444, [34]) := by rfl
theorem hlift_R35A_5444 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5444 ++ 34 :: extra)) = some (R35ACA_5444, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5444 34 R35ACA_5444 R35Ahclosed_5444

def R35ACS_5445 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_5445 : (Unit) := (())
theorem R35Ahclosed_5445 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5445 ++ [58])) = some (R35ACA_5445, [58]) := by rfl
theorem hlift_R35A_5445 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5445 ++ 58 :: extra)) = some (R35ACA_5445, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_5445 58 R35ACA_5445 R35Ahclosed_5445

def R35ACS_5446 : List Nat := [58]
def R35ACA_5446 : (Unit) := (())
theorem R35Ahclosed_5446 : ((sExpectLitM [58] (999999)) (R35ACS_5446 ++ [91])) = some (R35ACA_5446, [91]) := by rfl
theorem hlift_R35A_5446 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5446 ++ 91 :: extra)) = some (R35ACA_5446, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5446 91 R35ACA_5446 R35Ahclosed_5446

def R35ACS_5447 : List Nat := [91, 93]
def R35ACA_5447 : (Unit) := (())
theorem R35Ahclosed_5447 : (cSkipVal 999999 (R35ACS_5447 ++ [125])) = some (R35ACA_5447, [125]) := by rfl
theorem hlift_R35A_5447 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5447 ++ 125 :: extra)) = some (R35ACA_5447, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5447 125 R35ACA_5447 R35Ahclosed_5447

def R35ACS_5448 : List Nat := [125]
def R35ACA_5448 : (Unit) := (())
theorem R35Ahclosed_5448 : ((sExpectLitM [125] (999999)) (R35ACS_5448 ++ [125])) = some (R35ACA_5448, [125]) := by rfl
theorem hlift_R35A_5448 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_5448 ++ 125 :: extra)) = some (R35ACA_5448, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_5448 125 R35ACA_5448 R35Ahclosed_5448

def R35ACS_5449 : List Nat := [123]
def R35ACA_5449 : (Unit) := (())
theorem R35Ahclosed_5449 : ((sExpectLitM [123] (999999)) (R35ACS_5449 ++ [34])) = some (R35ACA_5449, [34]) := by rfl
theorem hlift_R35A_5449 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5449 ++ 34 :: extra)) = some (R35ACA_5449, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5449 34 R35ACA_5449 R35Ahclosed_5449

def R35ACS_5450 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_5450 : (Unit) := (())
theorem R35Ahclosed_5450 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5450 ++ [58])) = some (R35ACA_5450, [58]) := by rfl
theorem hlift_R35A_5450 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5450 ++ 58 :: extra)) = some (R35ACA_5450, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_5450 58 R35ACA_5450 R35Ahclosed_5450

def R35ACS_5451 : List Nat := [58]
def R35ACA_5451 : (Unit) := (())
theorem R35Ahclosed_5451 : ((sExpectLitM [58] (999999)) (R35ACS_5451 ++ [123])) = some (R35ACA_5451, [123]) := by rfl
theorem hlift_R35A_5451 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5451 ++ 123 :: extra)) = some (R35ACA_5451, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5451 123 R35ACA_5451 R35Ahclosed_5451

def R35ACS_5452 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 50, 57, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_5452 : (Unit) := (())
theorem R35Ahclosed_5452 : (cSkipVal 999999 (R35ACS_5452 ++ [44])) = some (R35ACA_5452, [44]) := by rfl
theorem hlift_R35A_5452 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5452 ++ 44 :: extra)) = some (R35ACA_5452, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5452 44 R35ACA_5452 R35Ahclosed_5452

def R35ACS_5453 : List Nat := [44]
def R35ACA_5453 : (Unit) := (())
theorem R35Ahclosed_5453 : ((sExpectLitM [44] (999999)) (R35ACS_5453 ++ [34])) = some (R35ACA_5453, [34]) := by rfl
theorem hlift_R35A_5453 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5453 ++ 34 :: extra)) = some (R35ACA_5453, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5453 34 R35ACA_5453 R35Ahclosed_5453

def R35ACS_5454 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_5454 : (Unit) := (())
theorem R35Ahclosed_5454 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5454 ++ [58])) = some (R35ACA_5454, [58]) := by rfl
theorem hlift_R35A_5454 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5454 ++ 58 :: extra)) = some (R35ACA_5454, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_5454 58 R35ACA_5454 R35Ahclosed_5454

def R35ACS_5455 : List Nat := [58]
def R35ACA_5455 : (Unit) := (())
theorem R35Ahclosed_5455 : ((sExpectLitM [58] (999999)) (R35ACS_5455 ++ [54])) = some (R35ACA_5455, [54]) := by rfl
theorem hlift_R35A_5455 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5455 ++ 54 :: extra)) = some (R35ACA_5455, 54 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5455 54 R35ACA_5455 R35Ahclosed_5455

end MirAlloc
