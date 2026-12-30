import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_448 : List Nat := [91]
def R35ACA_448 : (Unit) := (())
theorem R35Ahclosed_448 : ((sExpectLitM [91] (999981)) (R35ACS_448 ++ [93])) = some (R35ACA_448, [93]) := by rfl
theorem hlift_R35A_448 : ∀ extra : List Nat, ((sExpectLitM [91] (999981)) (R35ACS_448 ++ 93 :: extra)) = some (R35ACA_448, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999981)) R35ACS_448 93 R35ACA_448 R35Ahclosed_448

def R35ACS_449 : List Nat := []
def R35ACA_449 : (Unit) := (())
theorem R35Ahclosed_449 : (sSkipWsM 999980 (R35ACS_449 ++ [93])) = some (R35ACA_449, [93]) := by rfl
theorem hlift_R35A_449 : ∀ extra : List Nat, (sSkipWsM 999980 (R35ACS_449 ++ 93 :: extra)) = some (R35ACA_449, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999980) R35ACS_449 93 R35ACA_449 R35Ahclosed_449

def R35ACS_450 : List Nat := [125]
def R35ACA_450 : (Unit) := (())
theorem R35Ahclosed_450 : ((sExpectLitM [125] (999981)) (R35ACS_450 ++ [44])) = some (R35ACA_450, [44]) := by rfl
theorem hlift_R35A_450 : ∀ extra : List Nat, ((sExpectLitM [125] (999981)) (R35ACS_450 ++ 44 :: extra)) = some (R35ACA_450, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999981)) R35ACS_450 44 R35ACA_450 R35Ahclosed_450

def R35ACS_451 : List Nat := []
def R35ACA_451 : (Unit) := (())
theorem R35Ahclosed_451 : (sSkipWsM 999982 (R35ACS_451 ++ [44])) = some (R35ACA_451, [44]) := by rfl
theorem hlift_R35A_451 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_451 ++ 44 :: extra)) = some (R35ACA_451, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_451 44 R35ACA_451 R35Ahclosed_451

def R35ACS_452 : List Nat := []
def R35ACA_452 : (Unit) := (())
theorem R35Ahclosed_452 : (sSkipWsM 999981 (R35ACS_452 ++ [123])) = some (R35ACA_452, [123]) := by rfl
theorem hlift_R35A_452 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_452 ++ 123 :: extra)) = some (R35ACA_452, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_452 123 R35ACA_452 R35Ahclosed_452

def R35ACS_453 : List Nat := [123]
def R35ACA_453 : (Unit) := (())
theorem R35Ahclosed_453 : ((sExpectLitM [123] (999980)) (R35ACS_453 ++ [34])) = some (R35ACA_453, [34]) := by rfl
theorem hlift_R35A_453 : ∀ extra : List Nat, ((sExpectLitM [123] (999980)) (R35ACS_453 ++ 34 :: extra)) = some (R35ACA_453, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999980)) R35ACS_453 34 R35ACA_453 R35Ahclosed_453

def R35ACS_454 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_454 : (Unit) := (())
theorem R35Ahclosed_454 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999980)) (R35ACS_454 ++ [58])) = some (R35ACA_454, [58]) := by rfl
theorem hlift_R35A_454 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999980)) (R35ACS_454 ++ 58 :: extra)) = some (R35ACA_454, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999980)) R35ACS_454 58 R35ACA_454 R35Ahclosed_454

def R35ACS_455 : List Nat := [58]
def R35ACA_455 : (Unit) := (())
theorem R35Ahclosed_455 : ((sExpectLitM [58] (999980)) (R35ACS_455 ++ [123])) = some (R35ACA_455, [123]) := by rfl
theorem hlift_R35A_455 : ∀ extra : List Nat, ((sExpectLitM [58] (999980)) (R35ACS_455 ++ 123 :: extra)) = some (R35ACA_455, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999980)) R35ACS_455 123 R35ACA_455 R35Ahclosed_455

def R35ACS_456 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_456 : (Unit) := (())
theorem R35Ahclosed_456 : (cSkipVal 999980 (R35ACS_456 ++ [44])) = some (R35ACA_456, [44]) := by rfl
theorem hlift_R35A_456 : ∀ extra : List Nat, (cSkipVal 999980 (R35ACS_456 ++ 44 :: extra)) = some (R35ACA_456, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999980) R35ACS_456 44 R35ACA_456 R35Ahclosed_456

def R35ACS_457 : List Nat := [44]
def R35ACA_457 : (Unit) := (())
theorem R35Ahclosed_457 : ((sExpectLitM [44] (999980)) (R35ACS_457 ++ [34])) = some (R35ACA_457, [34]) := by rfl
theorem hlift_R35A_457 : ∀ extra : List Nat, ((sExpectLitM [44] (999980)) (R35ACS_457 ++ 34 :: extra)) = some (R35ACA_457, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999980)) R35ACS_457 34 R35ACA_457 R35Ahclosed_457

def R35ACS_458 : List Nat := [34, 105, 100, 34]
def R35ACA_458 : (Unit) := (())
theorem R35Ahclosed_458 : ((sExpectLitM [34, 105, 100, 34] (999980)) (R35ACS_458 ++ [58])) = some (R35ACA_458, [58]) := by rfl
theorem hlift_R35A_458 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999980)) (R35ACS_458 ++ 58 :: extra)) = some (R35ACA_458, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999980)) R35ACS_458 58 R35ACA_458 R35Ahclosed_458

def R35ACS_459 : List Nat := [58]
def R35ACA_459 : (Unit) := (())
theorem R35Ahclosed_459 : ((sExpectLitM [58] (999980)) (R35ACS_459 ++ [49])) = some (R35ACA_459, [49]) := by rfl
theorem hlift_R35A_459 : ∀ extra : List Nat, ((sExpectLitM [58] (999980)) (R35ACS_459 ++ 49 :: extra)) = some (R35ACA_459, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999980)) R35ACS_459 49 R35ACA_459 R35Ahclosed_459

def R35ACS_460 : List Nat := [49, 48]
def R35ACA_460 : (Nat) := (10)
theorem R35Ahclosed_460 : (cNat 999980 (R35ACS_460 ++ [44])) = some (R35ACA_460, [44]) := by rfl
theorem hlift_R35A_460 : ∀ extra : List Nat, (cNat 999980 (R35ACS_460 ++ 44 :: extra)) = some (R35ACA_460, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999980) R35ACS_460 44 R35ACA_460 R35Ahclosed_460

def R35ACS_461 : List Nat := [44]
def R35ACA_461 : (Unit) := (())
theorem R35Ahclosed_461 : ((sExpectLitM [44] (999980)) (R35ACS_461 ++ [34])) = some (R35ACA_461, [34]) := by rfl
theorem hlift_R35A_461 : ∀ extra : List Nat, ((sExpectLitM [44] (999980)) (R35ACS_461 ++ 34 :: extra)) = some (R35ACA_461, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999980)) R35ACS_461 34 R35ACA_461 R35Ahclosed_461

def R35ACS_462 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_462 : (Unit) := (())
theorem R35Ahclosed_462 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999980)) (R35ACS_462 ++ [58])) = some (R35ACA_462, [58]) := by rfl
theorem hlift_R35A_462 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999980)) (R35ACS_462 ++ 58 :: extra)) = some (R35ACA_462, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999980)) R35ACS_462 58 R35ACA_462 R35Ahclosed_462

def R35ACS_463 : List Nat := [58]
def R35ACA_463 : (Unit) := (())
theorem R35Ahclosed_463 : ((sExpectLitM [58] (999980)) (R35ACS_463 ++ [91])) = some (R35ACA_463, [91]) := by rfl
theorem hlift_R35A_463 : ∀ extra : List Nat, ((sExpectLitM [58] (999980)) (R35ACS_463 ++ 91 :: extra)) = some (R35ACA_463, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999980)) R35ACS_463 91 R35ACA_463 R35Ahclosed_463

end MirAlloc
