import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2736 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_2736 : (Unit) := (())
theorem R35Ahclosed_2736 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999959)) (R35ACS_2736 ++ [58])) = some (R35ACA_2736, [58]) := by rfl
theorem hlift_R35A_2736 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999959)) (R35ACS_2736 ++ 58 :: extra)) = some (R35ACA_2736, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999959)) R35ACS_2736 58 R35ACA_2736 R35Ahclosed_2736

def R35ACS_2737 : List Nat := [58]
def R35ACA_2737 : (Unit) := (())
theorem R35Ahclosed_2737 : ((sExpectLitM [58] (999959)) (R35ACS_2737 ++ [123])) = some (R35ACA_2737, [123]) := by rfl
theorem hlift_R35A_2737 : ∀ extra : List Nat, ((sExpectLitM [58] (999959)) (R35ACS_2737 ++ 123 :: extra)) = some (R35ACA_2737, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999959)) R35ACS_2737 123 R35ACA_2737 R35Ahclosed_2737

def R35ACS_2738 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 49, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 53, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2738 : (Unit) := (())
theorem R35Ahclosed_2738 : (cSkipVal 999959 (R35ACS_2738 ++ [44])) = some (R35ACA_2738, [44]) := by rfl
theorem hlift_R35A_2738 : ∀ extra : List Nat, (cSkipVal 999959 (R35ACS_2738 ++ 44 :: extra)) = some (R35ACA_2738, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999959) R35ACS_2738 44 R35ACA_2738 R35Ahclosed_2738

def R35ACS_2739 : List Nat := [44]
def R35ACA_2739 : (Unit) := (())
theorem R35Ahclosed_2739 : ((sExpectLitM [44] (999959)) (R35ACS_2739 ++ [34])) = some (R35ACA_2739, [34]) := by rfl
theorem hlift_R35A_2739 : ∀ extra : List Nat, ((sExpectLitM [44] (999959)) (R35ACS_2739 ++ 34 :: extra)) = some (R35ACA_2739, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999959)) R35ACS_2739 34 R35ACA_2739 R35Ahclosed_2739

def R35ACS_2740 : List Nat := [34, 105, 100, 34]
def R35ACA_2740 : (Unit) := (())
theorem R35Ahclosed_2740 : ((sExpectLitM [34, 105, 100, 34] (999959)) (R35ACS_2740 ++ [58])) = some (R35ACA_2740, [58]) := by rfl
theorem hlift_R35A_2740 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999959)) (R35ACS_2740 ++ 58 :: extra)) = some (R35ACA_2740, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999959)) R35ACS_2740 58 R35ACA_2740 R35Ahclosed_2740

def R35ACS_2741 : List Nat := [58]
def R35ACA_2741 : (Unit) := (())
theorem R35Ahclosed_2741 : ((sExpectLitM [58] (999959)) (R35ACS_2741 ++ [49])) = some (R35ACA_2741, [49]) := by rfl
theorem hlift_R35A_2741 : ∀ extra : List Nat, ((sExpectLitM [58] (999959)) (R35ACS_2741 ++ 49 :: extra)) = some (R35ACA_2741, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999959)) R35ACS_2741 49 R35ACA_2741 R35Ahclosed_2741

def R35ACS_2742 : List Nat := [49, 56, 57]
def R35ACA_2742 : (Nat) := (189)
theorem R35Ahclosed_2742 : (cNat 999959 (R35ACS_2742 ++ [44])) = some (R35ACA_2742, [44]) := by rfl
theorem hlift_R35A_2742 : ∀ extra : List Nat, (cNat 999959 (R35ACS_2742 ++ 44 :: extra)) = some (R35ACA_2742, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999959) R35ACS_2742 44 R35ACA_2742 R35Ahclosed_2742

def R35ACS_2743 : List Nat := [44]
def R35ACA_2743 : (Unit) := (())
theorem R35Ahclosed_2743 : ((sExpectLitM [44] (999959)) (R35ACS_2743 ++ [34])) = some (R35ACA_2743, [34]) := by rfl
theorem hlift_R35A_2743 : ∀ extra : List Nat, ((sExpectLitM [44] (999959)) (R35ACS_2743 ++ 34 :: extra)) = some (R35ACA_2743, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999959)) R35ACS_2743 34 R35ACA_2743 R35Ahclosed_2743

def R35ACS_2744 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_2744 : (Unit) := (())
theorem R35Ahclosed_2744 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999959)) (R35ACS_2744 ++ [58])) = some (R35ACA_2744, [58]) := by rfl
theorem hlift_R35A_2744 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999959)) (R35ACS_2744 ++ 58 :: extra)) = some (R35ACA_2744, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999959)) R35ACS_2744 58 R35ACA_2744 R35Ahclosed_2744

def R35ACS_2745 : List Nat := [58]
def R35ACA_2745 : (Unit) := (())
theorem R35Ahclosed_2745 : ((sExpectLitM [58] (999959)) (R35ACS_2745 ++ [91])) = some (R35ACA_2745, [91]) := by rfl
theorem hlift_R35A_2745 : ∀ extra : List Nat, ((sExpectLitM [58] (999959)) (R35ACS_2745 ++ 91 :: extra)) = some (R35ACA_2745, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999959)) R35ACS_2745 91 R35ACA_2745 R35Ahclosed_2745

def R35ACS_2746 : List Nat := [91]
def R35ACA_2746 : (Unit) := (())
theorem R35Ahclosed_2746 : ((sExpectLitM [91] (999959)) (R35ACS_2746 ++ [123])) = some (R35ACA_2746, [123]) := by rfl
theorem hlift_R35A_2746 : ∀ extra : List Nat, ((sExpectLitM [91] (999959)) (R35ACS_2746 ++ 123 :: extra)) = some (R35ACA_2746, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999959)) R35ACS_2746 123 R35ACA_2746 R35Ahclosed_2746

def R35ACS_2747 : List Nat := []
def R35ACA_2747 : (Unit) := (())
theorem R35Ahclosed_2747 : (sSkipWsM 999958 (R35ACS_2747 ++ [123])) = some (R35ACA_2747, [123]) := by rfl
theorem hlift_R35A_2747 : ∀ extra : List Nat, (sSkipWsM 999958 (R35ACS_2747 ++ 123 :: extra)) = some (R35ACA_2747, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999958) R35ACS_2747 123 R35ACA_2747 R35Ahclosed_2747

def R35ACS_2748 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 50, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 50, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 50, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 55, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 55, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 44, 123, 34, 65, 103, 103, 114, 101, 103, 97, 116, 101, 34, 58, 91, 123, 34, 65, 100, 116, 34, 58, 91, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 55, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 44, 48, 44, 110, 117, 108, 108, 93, 125, 44, 91, 93, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2748 : (CStmt) := ((CStmt.mk 1025 (CStKind.ckAssign (CPlace.mk 17 []) (CRValue.crAggregate 5 false (some 0 : Option Nat) []))))
theorem R35Ahclosed_2748 : (cStmt 999958 (R35ACS_2748 ++ [93])) = some (R35ACA_2748, [93]) := by rfl
theorem hlift_R35A_2748 : ∀ extra : List Nat, (cStmt 999958 (R35ACS_2748 ++ 93 :: extra)) = some (R35ACA_2748, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999958) R35ACS_2748 93 R35ACA_2748 R35Ahclosed_2748

def R35ACS_2749 : List Nat := []
def R35ACA_2749 : (Unit) := (())
theorem R35Ahclosed_2749 : (sSkipWsM 999958 (R35ACS_2749 ++ [93])) = some (R35ACA_2749, [93]) := by rfl
theorem hlift_R35A_2749 : ∀ extra : List Nat, (sSkipWsM 999958 (R35ACS_2749 ++ 93 :: extra)) = some (R35ACA_2749, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999958) R35ACS_2749 93 R35ACA_2749 R35Ahclosed_2749

def R35ACS_2750 : List Nat := [125]
def R35ACA_2750 : (Unit) := (())
theorem R35Ahclosed_2750 : ((sExpectLitM [125] (999959)) (R35ACS_2750 ++ [44])) = some (R35ACA_2750, [44]) := by rfl
theorem hlift_R35A_2750 : ∀ extra : List Nat, ((sExpectLitM [125] (999959)) (R35ACS_2750 ++ 44 :: extra)) = some (R35ACA_2750, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999959)) R35ACS_2750 44 R35ACA_2750 R35Ahclosed_2750

def R35ACS_2751 : List Nat := []
def R35ACA_2751 : (Unit) := (())
theorem R35Ahclosed_2751 : (sSkipWsM 999960 (R35ACS_2751 ++ [44])) = some (R35ACA_2751, [44]) := by rfl
theorem hlift_R35A_2751 : ∀ extra : List Nat, (sSkipWsM 999960 (R35ACS_2751 ++ 44 :: extra)) = some (R35ACA_2751, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999960) R35ACS_2751 44 R35ACA_2751 R35Ahclosed_2751

end MirAlloc
