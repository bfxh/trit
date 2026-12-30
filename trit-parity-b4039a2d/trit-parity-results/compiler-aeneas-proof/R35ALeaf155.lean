import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2480 : List Nat := [125]
def R35ACA_2480 : (Unit) := (())
theorem R35Ahclosed_2480 : ((sExpectLitM [125] (999981)) (R35ACS_2480 ++ [44])) = some (R35ACA_2480, [44]) := by rfl
theorem hlift_R35A_2480 : ∀ extra : List Nat, ((sExpectLitM [125] (999981)) (R35ACS_2480 ++ 44 :: extra)) = some (R35ACA_2480, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999981)) R35ACS_2480 44 R35ACA_2480 R35Ahclosed_2480

def R35ACS_2481 : List Nat := []
def R35ACA_2481 : (Unit) := (())
theorem R35Ahclosed_2481 : (sSkipWsM 999982 (R35ACS_2481 ++ [44])) = some (R35ACA_2481, [44]) := by rfl
theorem hlift_R35A_2481 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_2481 ++ 44 :: extra)) = some (R35ACA_2481, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_2481 44 R35ACA_2481 R35Ahclosed_2481

def R35ACS_2482 : List Nat := []
def R35ACA_2482 : (Unit) := (())
theorem R35Ahclosed_2482 : (sSkipWsM 999981 (R35ACS_2482 ++ [123])) = some (R35ACA_2482, [123]) := by rfl
theorem hlift_R35A_2482 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_2482 ++ 123 :: extra)) = some (R35ACA_2482, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_2482 123 R35ACA_2482 R35Ahclosed_2482

def R35ACS_2483 : List Nat := [123]
def R35ACA_2483 : (Unit) := (())
theorem R35Ahclosed_2483 : ((sExpectLitM [123] (999980)) (R35ACS_2483 ++ [34])) = some (R35ACA_2483, [34]) := by rfl
theorem hlift_R35A_2483 : ∀ extra : List Nat, ((sExpectLitM [123] (999980)) (R35ACS_2483 ++ 34 :: extra)) = some (R35ACA_2483, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999980)) R35ACS_2483 34 R35ACA_2483 R35Ahclosed_2483

def R35ACS_2484 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_2484 : (Unit) := (())
theorem R35Ahclosed_2484 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999980)) (R35ACS_2484 ++ [58])) = some (R35ACA_2484, [58]) := by rfl
theorem hlift_R35A_2484 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999980)) (R35ACS_2484 ++ 58 :: extra)) = some (R35ACA_2484, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999980)) R35ACS_2484 58 R35ACA_2484 R35Ahclosed_2484

def R35ACS_2485 : List Nat := [58]
def R35ACA_2485 : (Unit) := (())
theorem R35Ahclosed_2485 : ((sExpectLitM [58] (999980)) (R35ACS_2485 ++ [123])) = some (R35ACA_2485, [123]) := by rfl
theorem hlift_R35A_2485 : ∀ extra : List Nat, ((sExpectLitM [58] (999980)) (R35ACS_2485 ++ 123 :: extra)) = some (R35ACA_2485, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999980)) R35ACS_2485 123 R35ACA_2485 R35Ahclosed_2485

def R35ACS_2486 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2486 : (Unit) := (())
theorem R35Ahclosed_2486 : (cSkipVal 999980 (R35ACS_2486 ++ [44])) = some (R35ACA_2486, [44]) := by rfl
theorem hlift_R35A_2486 : ∀ extra : List Nat, (cSkipVal 999980 (R35ACS_2486 ++ 44 :: extra)) = some (R35ACA_2486, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999980) R35ACS_2486 44 R35ACA_2486 R35Ahclosed_2486

def R35ACS_2487 : List Nat := [44]
def R35ACA_2487 : (Unit) := (())
theorem R35Ahclosed_2487 : ((sExpectLitM [44] (999980)) (R35ACS_2487 ++ [34])) = some (R35ACA_2487, [34]) := by rfl
theorem hlift_R35A_2487 : ∀ extra : List Nat, ((sExpectLitM [44] (999980)) (R35ACS_2487 ++ 34 :: extra)) = some (R35ACA_2487, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999980)) R35ACS_2487 34 R35ACA_2487 R35Ahclosed_2487

def R35ACS_2488 : List Nat := [34, 105, 100, 34]
def R35ACA_2488 : (Unit) := (())
theorem R35Ahclosed_2488 : ((sExpectLitM [34, 105, 100, 34] (999980)) (R35ACS_2488 ++ [58])) = some (R35ACA_2488, [58]) := by rfl
theorem hlift_R35A_2488 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999980)) (R35ACS_2488 ++ 58 :: extra)) = some (R35ACA_2488, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999980)) R35ACS_2488 58 R35ACA_2488 R35Ahclosed_2488

def R35ACS_2489 : List Nat := [58]
def R35ACA_2489 : (Unit) := (())
theorem R35Ahclosed_2489 : ((sExpectLitM [58] (999980)) (R35ACS_2489 ++ [49])) = some (R35ACA_2489, [49]) := by rfl
theorem hlift_R35A_2489 : ∀ extra : List Nat, ((sExpectLitM [58] (999980)) (R35ACS_2489 ++ 49 :: extra)) = some (R35ACA_2489, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999980)) R35ACS_2489 49 R35ACA_2489 R35Ahclosed_2489

def R35ACS_2490 : List Nat := [49, 55, 51]
def R35ACA_2490 : (Nat) := (173)
theorem R35Ahclosed_2490 : (cNat 999980 (R35ACS_2490 ++ [44])) = some (R35ACA_2490, [44]) := by rfl
theorem hlift_R35A_2490 : ∀ extra : List Nat, (cNat 999980 (R35ACS_2490 ++ 44 :: extra)) = some (R35ACA_2490, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999980) R35ACS_2490 44 R35ACA_2490 R35Ahclosed_2490

def R35ACS_2491 : List Nat := [44]
def R35ACA_2491 : (Unit) := (())
theorem R35Ahclosed_2491 : ((sExpectLitM [44] (999980)) (R35ACS_2491 ++ [34])) = some (R35ACA_2491, [34]) := by rfl
theorem hlift_R35A_2491 : ∀ extra : List Nat, ((sExpectLitM [44] (999980)) (R35ACS_2491 ++ 34 :: extra)) = some (R35ACA_2491, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999980)) R35ACS_2491 34 R35ACA_2491 R35Ahclosed_2491

def R35ACS_2492 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_2492 : (Unit) := (())
theorem R35Ahclosed_2492 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999980)) (R35ACS_2492 ++ [58])) = some (R35ACA_2492, [58]) := by rfl
theorem hlift_R35A_2492 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999980)) (R35ACS_2492 ++ 58 :: extra)) = some (R35ACA_2492, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999980)) R35ACS_2492 58 R35ACA_2492 R35Ahclosed_2492

def R35ACS_2493 : List Nat := [58]
def R35ACA_2493 : (Unit) := (())
theorem R35Ahclosed_2493 : ((sExpectLitM [58] (999980)) (R35ACS_2493 ++ [91])) = some (R35ACA_2493, [91]) := by rfl
theorem hlift_R35A_2493 : ∀ extra : List Nat, ((sExpectLitM [58] (999980)) (R35ACS_2493 ++ 91 :: extra)) = some (R35ACA_2493, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999980)) R35ACS_2493 91 R35ACA_2493 R35Ahclosed_2493

def R35ACS_2494 : List Nat := [91]
def R35ACA_2494 : (Unit) := (())
theorem R35Ahclosed_2494 : ((sExpectLitM [91] (999980)) (R35ACS_2494 ++ [123])) = some (R35ACA_2494, [123]) := by rfl
theorem hlift_R35A_2494 : ∀ extra : List Nat, ((sExpectLitM [91] (999980)) (R35ACS_2494 ++ 123 :: extra)) = some (R35ACA_2494, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999980)) R35ACS_2494 123 R35ACA_2494 R35Ahclosed_2494

def R35ACS_2495 : List Nat := []
def R35ACA_2495 : (Unit) := (())
theorem R35Ahclosed_2495 : (sSkipWsM 999979 (R35ACS_2495 ++ [123])) = some (R35ACA_2495, [123]) := by rfl
theorem hlift_R35A_2495 : ∀ extra : List Nat, (sSkipWsM 999979 (R35ACS_2495 ++ 123 :: extra)) = some (R35ACA_2495, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999979) R35ACS_2495 123 R35ACA_2495 R35Ahclosed_2495

end MirAlloc
