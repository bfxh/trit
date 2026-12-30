import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2464 : List Nat := [58]
def R35ACA_2464 : (Unit) := (())
theorem R35Ahclosed_2464 : ((sExpectLitM [58] (999983)) (R35ACS_2464 ++ [91])) = some (R35ACA_2464, [91]) := by rfl
theorem hlift_R35A_2464 : ∀ extra : List Nat, ((sExpectLitM [58] (999983)) (R35ACS_2464 ++ 91 :: extra)) = some (R35ACA_2464, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999983)) R35ACS_2464 91 R35ACA_2464 R35Ahclosed_2464

def R35ACS_2465 : List Nat := [91]
def R35ACA_2465 : (Unit) := (())
theorem R35Ahclosed_2465 : ((sExpectLitM [91] (999983)) (R35ACS_2465 ++ [123])) = some (R35ACA_2465, [123]) := by rfl
theorem hlift_R35A_2465 : ∀ extra : List Nat, ((sExpectLitM [91] (999983)) (R35ACS_2465 ++ 123 :: extra)) = some (R35ACA_2465, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999983)) R35ACS_2465 123 R35ACA_2465 R35Ahclosed_2465

def R35ACS_2466 : List Nat := []
def R35ACA_2466 : (Unit) := (())
theorem R35Ahclosed_2466 : (sSkipWsM 999982 (R35ACS_2466 ++ [123])) = some (R35ACA_2466, [123]) := by rfl
theorem hlift_R35A_2466 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_2466 ++ 123 :: extra)) = some (R35ACA_2466, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_2466 123 R35ACA_2466 R35Ahclosed_2466

def R35ACS_2467 : List Nat := [123]
def R35ACA_2467 : (Unit) := (())
theorem R35Ahclosed_2467 : ((sExpectLitM [123] (999981)) (R35ACS_2467 ++ [34])) = some (R35ACA_2467, [34]) := by rfl
theorem hlift_R35A_2467 : ∀ extra : List Nat, ((sExpectLitM [123] (999981)) (R35ACS_2467 ++ 34 :: extra)) = some (R35ACA_2467, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999981)) R35ACS_2467 34 R35ACA_2467 R35Ahclosed_2467

def R35ACS_2468 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_2468 : (Unit) := (())
theorem R35Ahclosed_2468 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999981)) (R35ACS_2468 ++ [58])) = some (R35ACA_2468, [58]) := by rfl
theorem hlift_R35A_2468 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999981)) (R35ACS_2468 ++ 58 :: extra)) = some (R35ACA_2468, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999981)) R35ACS_2468 58 R35ACA_2468 R35Ahclosed_2468

def R35ACS_2469 : List Nat := [58]
def R35ACA_2469 : (Unit) := (())
theorem R35Ahclosed_2469 : ((sExpectLitM [58] (999981)) (R35ACS_2469 ++ [123])) = some (R35ACA_2469, [123]) := by rfl
theorem hlift_R35A_2469 : ∀ extra : List Nat, ((sExpectLitM [58] (999981)) (R35ACS_2469 ++ 123 :: extra)) = some (R35ACA_2469, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999981)) R35ACS_2469 123 R35ACA_2469 R35Ahclosed_2469

def R35ACS_2470 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2470 : (Unit) := (())
theorem R35Ahclosed_2470 : (cSkipVal 999981 (R35ACS_2470 ++ [44])) = some (R35ACA_2470, [44]) := by rfl
theorem hlift_R35A_2470 : ∀ extra : List Nat, (cSkipVal 999981 (R35ACS_2470 ++ 44 :: extra)) = some (R35ACA_2470, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999981) R35ACS_2470 44 R35ACA_2470 R35Ahclosed_2470

def R35ACS_2471 : List Nat := [44]
def R35ACA_2471 : (Unit) := (())
theorem R35Ahclosed_2471 : ((sExpectLitM [44] (999981)) (R35ACS_2471 ++ [34])) = some (R35ACA_2471, [34]) := by rfl
theorem hlift_R35A_2471 : ∀ extra : List Nat, ((sExpectLitM [44] (999981)) (R35ACS_2471 ++ 34 :: extra)) = some (R35ACA_2471, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999981)) R35ACS_2471 34 R35ACA_2471 R35Ahclosed_2471

def R35ACS_2472 : List Nat := [34, 105, 100, 34]
def R35ACA_2472 : (Unit) := (())
theorem R35Ahclosed_2472 : ((sExpectLitM [34, 105, 100, 34] (999981)) (R35ACS_2472 ++ [58])) = some (R35ACA_2472, [58]) := by rfl
theorem hlift_R35A_2472 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999981)) (R35ACS_2472 ++ 58 :: extra)) = some (R35ACA_2472, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999981)) R35ACS_2472 58 R35ACA_2472 R35Ahclosed_2472

def R35ACS_2473 : List Nat := [58]
def R35ACA_2473 : (Unit) := (())
theorem R35Ahclosed_2473 : ((sExpectLitM [58] (999981)) (R35ACS_2473 ++ [49])) = some (R35ACA_2473, [49]) := by rfl
theorem hlift_R35A_2473 : ∀ extra : List Nat, ((sExpectLitM [58] (999981)) (R35ACS_2473 ++ 49 :: extra)) = some (R35ACA_2473, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999981)) R35ACS_2473 49 R35ACA_2473 R35Ahclosed_2473

def R35ACS_2474 : List Nat := [49, 54, 55]
def R35ACA_2474 : (Nat) := (167)
theorem R35Ahclosed_2474 : (cNat 999981 (R35ACS_2474 ++ [44])) = some (R35ACA_2474, [44]) := by rfl
theorem hlift_R35A_2474 : ∀ extra : List Nat, (cNat 999981 (R35ACS_2474 ++ 44 :: extra)) = some (R35ACA_2474, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999981) R35ACS_2474 44 R35ACA_2474 R35Ahclosed_2474

def R35ACS_2475 : List Nat := [44]
def R35ACA_2475 : (Unit) := (())
theorem R35Ahclosed_2475 : ((sExpectLitM [44] (999981)) (R35ACS_2475 ++ [34])) = some (R35ACA_2475, [34]) := by rfl
theorem hlift_R35A_2475 : ∀ extra : List Nat, ((sExpectLitM [44] (999981)) (R35ACS_2475 ++ 34 :: extra)) = some (R35ACA_2475, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999981)) R35ACS_2475 34 R35ACA_2475 R35Ahclosed_2475

def R35ACS_2476 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_2476 : (Unit) := (())
theorem R35Ahclosed_2476 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999981)) (R35ACS_2476 ++ [58])) = some (R35ACA_2476, [58]) := by rfl
theorem hlift_R35A_2476 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999981)) (R35ACS_2476 ++ 58 :: extra)) = some (R35ACA_2476, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999981)) R35ACS_2476 58 R35ACA_2476 R35Ahclosed_2476

def R35ACS_2477 : List Nat := [58]
def R35ACA_2477 : (Unit) := (())
theorem R35Ahclosed_2477 : ((sExpectLitM [58] (999981)) (R35ACS_2477 ++ [91])) = some (R35ACA_2477, [91]) := by rfl
theorem hlift_R35A_2477 : ∀ extra : List Nat, ((sExpectLitM [58] (999981)) (R35ACS_2477 ++ 91 :: extra)) = some (R35ACA_2477, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999981)) R35ACS_2477 91 R35ACA_2477 R35Ahclosed_2477

def R35ACS_2478 : List Nat := [91]
def R35ACA_2478 : (Unit) := (())
theorem R35Ahclosed_2478 : ((sExpectLitM [91] (999981)) (R35ACS_2478 ++ [93])) = some (R35ACA_2478, [93]) := by rfl
theorem hlift_R35A_2478 : ∀ extra : List Nat, ((sExpectLitM [91] (999981)) (R35ACS_2478 ++ 93 :: extra)) = some (R35ACA_2478, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999981)) R35ACS_2478 93 R35ACA_2478 R35Ahclosed_2478

def R35ACS_2479 : List Nat := []
def R35ACA_2479 : (Unit) := (())
theorem R35Ahclosed_2479 : (sSkipWsM 999980 (R35ACS_2479 ++ [93])) = some (R35ACA_2479, [93]) := by rfl
theorem hlift_R35A_2479 : ∀ extra : List Nat, (sSkipWsM 999980 (R35ACS_2479 ++ 93 :: extra)) = some (R35ACA_2479, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999980) R35ACS_2479 93 R35ACA_2479 R35Ahclosed_2479

end MirAlloc
