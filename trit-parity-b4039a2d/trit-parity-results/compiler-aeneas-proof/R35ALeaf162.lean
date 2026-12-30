import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2592 : List Nat := [34, 105, 100, 34]
def R35ACA_2592 : (Unit) := (())
theorem R35Ahclosed_2592 : ((sExpectLitM [34, 105, 100, 34] (999968)) (R35ACS_2592 ++ [58])) = some (R35ACA_2592, [58]) := by rfl
theorem hlift_R35A_2592 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999968)) (R35ACS_2592 ++ 58 :: extra)) = some (R35ACA_2592, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999968)) R35ACS_2592 58 R35ACA_2592 R35Ahclosed_2592

def R35ACS_2593 : List Nat := [58]
def R35ACA_2593 : (Unit) := (())
theorem R35Ahclosed_2593 : ((sExpectLitM [58] (999968)) (R35ACS_2593 ++ [49])) = some (R35ACA_2593, [49]) := by rfl
theorem hlift_R35A_2593 : ∀ extra : List Nat, ((sExpectLitM [58] (999968)) (R35ACS_2593 ++ 49 :: extra)) = some (R35ACA_2593, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999968)) R35ACS_2593 49 R35ACA_2593 R35Ahclosed_2593

def R35ACS_2594 : List Nat := [49, 48, 49, 57]
def R35ACA_2594 : (Nat) := (1019)
theorem R35Ahclosed_2594 : (cNat 999968 (R35ACS_2594 ++ [44])) = some (R35ACA_2594, [44]) := by rfl
theorem hlift_R35A_2594 : ∀ extra : List Nat, (cNat 999968 (R35ACS_2594 ++ 44 :: extra)) = some (R35ACA_2594, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999968) R35ACS_2594 44 R35ACA_2594 R35Ahclosed_2594

def R35ACS_2595 : List Nat := [44]
def R35ACA_2595 : (Unit) := (())
theorem R35Ahclosed_2595 : ((sExpectLitM [44] (999968)) (R35ACS_2595 ++ [34])) = some (R35ACA_2595, [34]) := by rfl
theorem hlift_R35A_2595 : ∀ extra : List Nat, ((sExpectLitM [44] (999968)) (R35ACS_2595 ++ 34 :: extra)) = some (R35ACA_2595, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999968)) R35ACS_2595 34 R35ACA_2595 R35Ahclosed_2595

def R35ACS_2596 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_2596 : (Unit) := (())
theorem R35Ahclosed_2596 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999968)) (R35ACS_2596 ++ [58])) = some (R35ACA_2596, [58]) := by rfl
theorem hlift_R35A_2596 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999968)) (R35ACS_2596 ++ 58 :: extra)) = some (R35ACA_2596, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999968)) R35ACS_2596 58 R35ACA_2596 R35Ahclosed_2596

def R35ACS_2597 : List Nat := [58]
def R35ACA_2597 : (Unit) := (())
theorem R35Ahclosed_2597 : ((sExpectLitM [58] (999968)) (R35ACS_2597 ++ [123])) = some (R35ACA_2597, [123]) := by rfl
theorem hlift_R35A_2597 : ∀ extra : List Nat, ((sExpectLitM [58] (999968)) (R35ACS_2597 ++ 123 :: extra)) = some (R35ACA_2597, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999968)) R35ACS_2597 123 R35ACA_2597 R35Ahclosed_2597

def R35ACS_2598 : List Nat := []
def R35ACA_2598 : (Unit) := (())
theorem R35Ahclosed_2598 : ((sSkipWsM (999967)) (R35ACS_2598 ++ [123])) = some (R35ACA_2598, [123]) := by rfl
theorem hlift_R35A_2598 : ∀ extra : List Nat, ((sSkipWsM (999967)) (R35ACS_2598 ++ 123 :: extra)) = some (R35ACA_2598, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999967)) R35ACS_2598 123 R35ACA_2598 R35Ahclosed_2598

def R35ACS_2599 : List Nat := [123]
def R35ACA_2599 : (Unit) := (())
theorem R35Ahclosed_2599 : ((sExpectLitM [123] (999967)) (R35ACS_2599 ++ [34])) = some (R35ACA_2599, [34]) := by rfl
theorem hlift_R35A_2599 : ∀ extra : List Nat, ((sExpectLitM [123] (999967)) (R35ACS_2599 ++ 34 :: extra)) = some (R35ACA_2599, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999967)) R35ACS_2599 34 R35ACA_2599 R35Ahclosed_2599

def R35ACS_2600 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_2600 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_2600 : (cStrBytes 999967 (R35ACS_2600 ++ [58])) = some (R35ACA_2600, [58]) := by rfl
theorem hlift_R35A_2600 : ∀ extra : List Nat, (cStrBytes 999967 (R35ACS_2600 ++ 58 :: extra)) = some (R35ACA_2600, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999967) R35ACS_2600 58 R35ACA_2600 R35Ahclosed_2600

def R35ACS_2601 : List Nat := [58]
def R35ACA_2601 : (Unit) := (())
theorem R35Ahclosed_2601 : ((sExpectLitM [58] (999967)) (R35ACS_2601 ++ [123])) = some (R35ACA_2601, [123]) := by rfl
theorem hlift_R35A_2601 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_2601 ++ 123 :: extra)) = some (R35ACA_2601, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_2601 123 R35ACA_2601 R35Ahclosed_2601

def R35ACS_2602 : List Nat := [123]
def R35ACA_2602 : (Unit) := (())
theorem R35Ahclosed_2602 : ((sExpectLitM [123] (999967)) (R35ACS_2602 ++ [34])) = some (R35ACA_2602, [34]) := by rfl
theorem hlift_R35A_2602 : ∀ extra : List Nat, ((sExpectLitM [123] (999967)) (R35ACS_2602 ++ 34 :: extra)) = some (R35ACA_2602, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999967)) R35ACS_2602 34 R35ACA_2602 R35Ahclosed_2602

def R35ACS_2603 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_2603 : (Unit) := (())
theorem R35Ahclosed_2603 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999967)) (R35ACS_2603 ++ [58])) = some (R35ACA_2603, [58]) := by rfl
theorem hlift_R35A_2603 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999967)) (R35ACS_2603 ++ 58 :: extra)) = some (R35ACA_2603, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999967)) R35ACS_2603 58 R35ACA_2603 R35Ahclosed_2603

def R35ACS_2604 : List Nat := [58]
def R35ACA_2604 : (Unit) := (())
theorem R35Ahclosed_2604 : ((sExpectLitM [58] (999967)) (R35ACS_2604 ++ [123])) = some (R35ACA_2604, [123]) := by rfl
theorem hlift_R35A_2604 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_2604 ++ 123 :: extra)) = some (R35ACA_2604, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_2604 123 R35ACA_2604 R35Ahclosed_2604

def R35ACS_2605 : List Nat := [123]
def R35ACA_2605 : (Unit) := (())
theorem R35Ahclosed_2605 : ((sExpectLitM [123] (999967)) (R35ACS_2605 ++ [34])) = some (R35ACA_2605, [34]) := by rfl
theorem hlift_R35A_2605 : ∀ extra : List Nat, ((sExpectLitM [123] (999967)) (R35ACS_2605 ++ 34 :: extra)) = some (R35ACA_2605, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999967)) R35ACS_2605 34 R35ACA_2605 R35Ahclosed_2605

def R35ACS_2606 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_2606 : (Unit) := (())
theorem R35Ahclosed_2606 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999967)) (R35ACS_2606 ++ [58])) = some (R35ACA_2606, [58]) := by rfl
theorem hlift_R35A_2606 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999967)) (R35ACS_2606 ++ 58 :: extra)) = some (R35ACA_2606, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999967)) R35ACS_2606 58 R35ACA_2606 R35Ahclosed_2606

def R35ACS_2607 : List Nat := [58]
def R35ACA_2607 : (Unit) := (())
theorem R35Ahclosed_2607 : ((sExpectLitM [58] (999967)) (R35ACS_2607 ++ [123])) = some (R35ACA_2607, [123]) := by rfl
theorem hlift_R35A_2607 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_2607 ++ 123 :: extra)) = some (R35ACA_2607, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_2607 123 R35ACA_2607 R35Ahclosed_2607

end MirAlloc
