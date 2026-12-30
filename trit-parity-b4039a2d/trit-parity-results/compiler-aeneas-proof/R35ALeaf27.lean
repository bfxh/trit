import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_432 : List Nat := [44]
def R35ACA_432 : (Unit) := (())
theorem R35Ahclosed_432 : ((sExpectLitM [44] (999983)) (R35ACS_432 ++ [34])) = some (R35ACA_432, [34]) := by rfl
theorem hlift_R35A_432 : ∀ extra : List Nat, ((sExpectLitM [44] (999983)) (R35ACS_432 ++ 34 :: extra)) = some (R35ACA_432, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999983)) R35ACS_432 34 R35ACA_432 R35Ahclosed_432

def R35ACS_433 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_433 : (Unit) := (())
theorem R35Ahclosed_433 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999983)) (R35ACS_433 ++ [58])) = some (R35ACA_433, [58]) := by rfl
theorem hlift_R35A_433 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999983)) (R35ACS_433 ++ 58 :: extra)) = some (R35ACA_433, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999983)) R35ACS_433 58 R35ACA_433 R35Ahclosed_433

def R35ACS_434 : List Nat := [58]
def R35ACA_434 : (Unit) := (())
theorem R35Ahclosed_434 : ((sExpectLitM [58] (999983)) (R35ACS_434 ++ [91])) = some (R35ACA_434, [91]) := by rfl
theorem hlift_R35A_434 : ∀ extra : List Nat, ((sExpectLitM [58] (999983)) (R35ACS_434 ++ 91 :: extra)) = some (R35ACA_434, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999983)) R35ACS_434 91 R35ACA_434 R35Ahclosed_434

def R35ACS_435 : List Nat := [91]
def R35ACA_435 : (Unit) := (())
theorem R35Ahclosed_435 : ((sExpectLitM [91] (999983)) (R35ACS_435 ++ [123])) = some (R35ACA_435, [123]) := by rfl
theorem hlift_R35A_435 : ∀ extra : List Nat, ((sExpectLitM [91] (999983)) (R35ACS_435 ++ 123 :: extra)) = some (R35ACA_435, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999983)) R35ACS_435 123 R35ACA_435 R35Ahclosed_435

def R35ACS_436 : List Nat := []
def R35ACA_436 : (Unit) := (())
theorem R35Ahclosed_436 : (sSkipWsM 999982 (R35ACS_436 ++ [123])) = some (R35ACA_436, [123]) := by rfl
theorem hlift_R35A_436 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_436 ++ 123 :: extra)) = some (R35ACA_436, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_436 123 R35ACA_436 R35Ahclosed_436

def R35ACS_437 : List Nat := [123]
def R35ACA_437 : (Unit) := (())
theorem R35Ahclosed_437 : ((sExpectLitM [123] (999981)) (R35ACS_437 ++ [34])) = some (R35ACA_437, [34]) := by rfl
theorem hlift_R35A_437 : ∀ extra : List Nat, ((sExpectLitM [123] (999981)) (R35ACS_437 ++ 34 :: extra)) = some (R35ACA_437, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999981)) R35ACS_437 34 R35ACA_437 R35Ahclosed_437

def R35ACS_438 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_438 : (Unit) := (())
theorem R35Ahclosed_438 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999981)) (R35ACS_438 ++ [58])) = some (R35ACA_438, [58]) := by rfl
theorem hlift_R35A_438 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999981)) (R35ACS_438 ++ 58 :: extra)) = some (R35ACA_438, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999981)) R35ACS_438 58 R35ACA_438 R35Ahclosed_438

def R35ACS_439 : List Nat := [58]
def R35ACA_439 : (Unit) := (())
theorem R35Ahclosed_439 : ((sExpectLitM [58] (999981)) (R35ACS_439 ++ [123])) = some (R35ACA_439, [123]) := by rfl
theorem hlift_R35A_439 : ∀ extra : List Nat, ((sExpectLitM [58] (999981)) (R35ACS_439 ++ 123 :: extra)) = some (R35ACA_439, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999981)) R35ACS_439 123 R35ACA_439 R35Ahclosed_439

def R35ACS_440 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_440 : (Unit) := (())
theorem R35Ahclosed_440 : (cSkipVal 999981 (R35ACS_440 ++ [44])) = some (R35ACA_440, [44]) := by rfl
theorem hlift_R35A_440 : ∀ extra : List Nat, (cSkipVal 999981 (R35ACS_440 ++ 44 :: extra)) = some (R35ACA_440, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999981) R35ACS_440 44 R35ACA_440 R35Ahclosed_440

def R35ACS_441 : List Nat := [44]
def R35ACA_441 : (Unit) := (())
theorem R35Ahclosed_441 : ((sExpectLitM [44] (999981)) (R35ACS_441 ++ [34])) = some (R35ACA_441, [34]) := by rfl
theorem hlift_R35A_441 : ∀ extra : List Nat, ((sExpectLitM [44] (999981)) (R35ACS_441 ++ 34 :: extra)) = some (R35ACA_441, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999981)) R35ACS_441 34 R35ACA_441 R35Ahclosed_441

def R35ACS_442 : List Nat := [34, 105, 100, 34]
def R35ACA_442 : (Unit) := (())
theorem R35Ahclosed_442 : ((sExpectLitM [34, 105, 100, 34] (999981)) (R35ACS_442 ++ [58])) = some (R35ACA_442, [58]) := by rfl
theorem hlift_R35A_442 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999981)) (R35ACS_442 ++ 58 :: extra)) = some (R35ACA_442, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999981)) R35ACS_442 58 R35ACA_442 R35Ahclosed_442

def R35ACS_443 : List Nat := [58]
def R35ACA_443 : (Unit) := (())
theorem R35Ahclosed_443 : ((sExpectLitM [58] (999981)) (R35ACS_443 ++ [52])) = some (R35ACA_443, [52]) := by rfl
theorem hlift_R35A_443 : ∀ extra : List Nat, ((sExpectLitM [58] (999981)) (R35ACS_443 ++ 52 :: extra)) = some (R35ACA_443, 52 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999981)) R35ACS_443 52 R35ACA_443 R35Ahclosed_443

def R35ACS_444 : List Nat := [52]
def R35ACA_444 : (Nat) := (4)
theorem R35Ahclosed_444 : (cNat 999981 (R35ACS_444 ++ [44])) = some (R35ACA_444, [44]) := by rfl
theorem hlift_R35A_444 : ∀ extra : List Nat, (cNat 999981 (R35ACS_444 ++ 44 :: extra)) = some (R35ACA_444, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999981) R35ACS_444 44 R35ACA_444 R35Ahclosed_444

def R35ACS_445 : List Nat := [44]
def R35ACA_445 : (Unit) := (())
theorem R35Ahclosed_445 : ((sExpectLitM [44] (999981)) (R35ACS_445 ++ [34])) = some (R35ACA_445, [34]) := by rfl
theorem hlift_R35A_445 : ∀ extra : List Nat, ((sExpectLitM [44] (999981)) (R35ACS_445 ++ 34 :: extra)) = some (R35ACA_445, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999981)) R35ACS_445 34 R35ACA_445 R35Ahclosed_445

def R35ACS_446 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_446 : (Unit) := (())
theorem R35Ahclosed_446 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999981)) (R35ACS_446 ++ [58])) = some (R35ACA_446, [58]) := by rfl
theorem hlift_R35A_446 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999981)) (R35ACS_446 ++ 58 :: extra)) = some (R35ACA_446, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999981)) R35ACS_446 58 R35ACA_446 R35Ahclosed_446

def R35ACS_447 : List Nat := [58]
def R35ACA_447 : (Unit) := (())
theorem R35Ahclosed_447 : ((sExpectLitM [58] (999981)) (R35ACS_447 ++ [91])) = some (R35ACA_447, [91]) := by rfl
theorem hlift_R35A_447 : ∀ extra : List Nat, ((sExpectLitM [58] (999981)) (R35ACS_447 ++ 91 :: extra)) = some (R35ACA_447, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999981)) R35ACS_447 91 R35ACA_447 R35Ahclosed_447

end MirAlloc
