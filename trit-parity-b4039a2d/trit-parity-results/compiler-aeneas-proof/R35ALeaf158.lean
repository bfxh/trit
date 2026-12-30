import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2528 : List Nat := []
def R35ACA_2528 : (Unit) := (())
theorem R35Ahclosed_2528 : (sSkipWsM 999968 (R35ACS_2528 ++ [123])) = some (R35ACA_2528, [123]) := by rfl
theorem hlift_R35A_2528 : ∀ extra : List Nat, (sSkipWsM 999968 (R35ACS_2528 ++ 123 :: extra)) = some (R35ACA_2528, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999968) R35ACS_2528 123 R35ACA_2528 R35Ahclosed_2528

def R35ACS_2529 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 57, 54, 49, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2529 : (CStmt) := ((CStmt.mk 961 CStKind.ckReturn))
theorem R35Ahclosed_2529 : (cStmt 999968 (R35ACS_2529 ++ [93])) = some (R35ACA_2529, [93]) := by rfl
theorem hlift_R35A_2529 : ∀ extra : List Nat, (cStmt 999968 (R35ACS_2529 ++ 93 :: extra)) = some (R35ACA_2529, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999968) R35ACS_2529 93 R35ACA_2529 R35Ahclosed_2529

def R35ACS_2530 : List Nat := []
def R35ACA_2530 : (Unit) := (())
theorem R35Ahclosed_2530 : (sSkipWsM 999968 (R35ACS_2530 ++ [93])) = some (R35ACA_2530, [93]) := by rfl
theorem hlift_R35A_2530 : ∀ extra : List Nat, (sSkipWsM 999968 (R35ACS_2530 ++ 93 :: extra)) = some (R35ACA_2530, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999968) R35ACS_2530 93 R35ACA_2530 R35Ahclosed_2530

def R35ACS_2531 : List Nat := [125]
def R35ACA_2531 : (Unit) := (())
theorem R35Ahclosed_2531 : ((sExpectLitM [125] (999980)) (R35ACS_2531 ++ [93])) = some (R35ACA_2531, [93]) := by rfl
theorem hlift_R35A_2531 : ∀ extra : List Nat, ((sExpectLitM [125] (999980)) (R35ACS_2531 ++ 93 :: extra)) = some (R35ACA_2531, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999980)) R35ACS_2531 93 R35ACA_2531 R35Ahclosed_2531

def R35ACS_2532 : List Nat := []
def R35ACA_2532 : (Unit) := (())
theorem R35Ahclosed_2532 : (sSkipWsM 999981 (R35ACS_2532 ++ [93])) = some (R35ACA_2532, [93]) := by rfl
theorem hlift_R35A_2532 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_2532 ++ 93 :: extra)) = some (R35ACA_2532, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_2532 93 R35ACA_2532 R35Ahclosed_2532

def R35ACS_2533 : List Nat := [125]
def R35ACA_2533 : (Unit) := (())
theorem R35Ahclosed_2533 : ((sExpectLitM [125] (999983)) (R35ACS_2533 ++ [125])) = some (R35ACA_2533, [125]) := by rfl
theorem hlift_R35A_2533 : ∀ extra : List Nat, ((sExpectLitM [125] (999983)) (R35ACS_2533 ++ 125 :: extra)) = some (R35ACA_2533, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999983)) R35ACS_2533 125 R35ACA_2533 R35Ahclosed_2533

def R35ACS_2534 : List Nat := [125]
def R35ACA_2534 : (Unit) := (())
theorem R35Ahclosed_2534 : ((sExpectLitM [125] (999983)) (R35ACS_2534 ++ [44])) = some (R35ACA_2534, [44]) := by rfl
theorem hlift_R35A_2534 : ∀ extra : List Nat, ((sExpectLitM [125] (999983)) (R35ACS_2534 ++ 44 :: extra)) = some (R35ACA_2534, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999983)) R35ACS_2534 44 R35ACA_2534 R35Ahclosed_2534

def R35ACS_2535 : List Nat := [44]
def R35ACA_2535 : (Unit) := (())
theorem R35Ahclosed_2535 : ((sExpectLitM [44] (999984)) (R35ACS_2535 ++ [34])) = some (R35ACA_2535, [34]) := by rfl
theorem hlift_R35A_2535 : ∀ extra : List Nat, ((sExpectLitM [44] (999984)) (R35ACS_2535 ++ 34 :: extra)) = some (R35ACA_2535, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999984)) R35ACS_2535 34 R35ACA_2535 R35Ahclosed_2535

def R35ACS_2536 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_2536 : (Unit) := (())
theorem R35Ahclosed_2536 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999984)) (R35ACS_2536 ++ [58])) = some (R35ACA_2536, [58]) := by rfl
theorem hlift_R35A_2536 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999984)) (R35ACS_2536 ++ 58 :: extra)) = some (R35ACA_2536, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999984)) R35ACS_2536 58 R35ACA_2536 R35Ahclosed_2536

def R35ACS_2537 : List Nat := [58]
def R35ACA_2537 : (Unit) := (())
theorem R35Ahclosed_2537 : ((sExpectLitM [58] (999984)) (R35ACS_2537 ++ [91])) = some (R35ACA_2537, [91]) := by rfl
theorem hlift_R35A_2537 : ∀ extra : List Nat, ((sExpectLitM [58] (999984)) (R35ACS_2537 ++ 91 :: extra)) = some (R35ACA_2537, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999984)) R35ACS_2537 91 R35ACA_2537 R35Ahclosed_2537

def R35ACS_2538 : List Nat := [91, 93]
def R35ACA_2538 : (Unit) := (())
theorem R35Ahclosed_2538 : (cSkipVal 999984 (R35ACS_2538 ++ [125])) = some (R35ACA_2538, [125]) := by rfl
theorem hlift_R35A_2538 : ∀ extra : List Nat, (cSkipVal 999984 (R35ACS_2538 ++ 125 :: extra)) = some (R35ACA_2538, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999984) R35ACS_2538 125 R35ACA_2538 R35Ahclosed_2538

def R35ACS_2539 : List Nat := [125]
def R35ACA_2539 : (Unit) := (())
theorem R35Ahclosed_2539 : ((sExpectLitM [125] (999984)) (R35ACS_2539 ++ [44])) = some (R35ACA_2539, [44]) := by rfl
theorem hlift_R35A_2539 : ∀ extra : List Nat, ((sExpectLitM [125] (999984)) (R35ACS_2539 ++ 44 :: extra)) = some (R35ACA_2539, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999984)) R35ACS_2539 44 R35ACA_2539 R35Ahclosed_2539

def R35ACS_2540 : List Nat := []
def R35ACA_2540 : (Unit) := (())
theorem R35Ahclosed_2540 : (sSkipWsM 999985 (R35ACS_2540 ++ [44])) = some (R35ACA_2540, [44]) := by rfl
theorem hlift_R35A_2540 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_2540 ++ 44 :: extra)) = some (R35ACA_2540, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_2540 44 R35ACA_2540 R35Ahclosed_2540

def R35ACS_2541 : List Nat := []
def R35ACA_2541 : (Unit) := (())
theorem R35Ahclosed_2541 : (sSkipWsM 999984 (R35ACS_2541 ++ [123])) = some (R35ACA_2541, [123]) := by rfl
theorem hlift_R35A_2541 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_2541 ++ 123 :: extra)) = some (R35ACA_2541, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_2541 123 R35ACA_2541 R35Ahclosed_2541

def R35ACS_2542 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 57, 54, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 49, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2542 : (CStmt) := ((CStmt.mk 963 (CStKind.ckStorageLive 10)))
theorem R35Ahclosed_2542 : (cStmt 999984 (R35ACS_2542 ++ [44])) = some (R35ACA_2542, [44]) := by rfl
theorem hlift_R35A_2542 : ∀ extra : List Nat, (cStmt 999984 (R35ACS_2542 ++ 44 :: extra)) = some (R35ACA_2542, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999984) R35ACS_2542 44 R35ACA_2542 R35Ahclosed_2542

def R35ACS_2543 : List Nat := []
def R35ACA_2543 : (Unit) := (())
theorem R35Ahclosed_2543 : (sSkipWsM 999984 (R35ACS_2543 ++ [44])) = some (R35ACA_2543, [44]) := by rfl
theorem hlift_R35A_2543 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_2543 ++ 44 :: extra)) = some (R35ACA_2543, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_2543 44 R35ACA_2543 R35Ahclosed_2543

end MirAlloc
