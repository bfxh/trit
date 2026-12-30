import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2800 : List Nat := [125]
def R35ACA_2800 : (Unit) := (())
theorem R35Ahclosed_2800 : ((sExpectLitM [125] (999961)) (R35ACS_2800 ++ [125])) = some (R35ACA_2800, [125]) := by rfl
theorem hlift_R35A_2800 : ∀ extra : List Nat, ((sExpectLitM [125] (999961)) (R35ACS_2800 ++ 125 :: extra)) = some (R35ACA_2800, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999961)) R35ACS_2800 125 R35ACA_2800 R35Ahclosed_2800

def R35ACS_2801 : List Nat := [125]
def R35ACA_2801 : (Unit) := (())
theorem R35Ahclosed_2801 : ((sExpectLitM [125] (999961)) (R35ACS_2801 ++ [44])) = some (R35ACA_2801, [44]) := by rfl
theorem hlift_R35A_2801 : ∀ extra : List Nat, ((sExpectLitM [125] (999961)) (R35ACS_2801 ++ 44 :: extra)) = some (R35ACA_2801, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999961)) R35ACS_2801 44 R35ACA_2801 R35Ahclosed_2801

def R35ACS_2802 : List Nat := [44]
def R35ACA_2802 : (Unit) := (())
theorem R35Ahclosed_2802 : ((sExpectLitM [44] (999962)) (R35ACS_2802 ++ [34])) = some (R35ACA_2802, [34]) := by rfl
theorem hlift_R35A_2802 : ∀ extra : List Nat, ((sExpectLitM [44] (999962)) (R35ACS_2802 ++ 34 :: extra)) = some (R35ACA_2802, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999962)) R35ACS_2802 34 R35ACA_2802 R35Ahclosed_2802

def R35ACS_2803 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_2803 : (Unit) := (())
theorem R35Ahclosed_2803 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999962)) (R35ACS_2803 ++ [58])) = some (R35ACA_2803, [58]) := by rfl
theorem hlift_R35A_2803 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999962)) (R35ACS_2803 ++ 58 :: extra)) = some (R35ACA_2803, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999962)) R35ACS_2803 58 R35ACA_2803 R35Ahclosed_2803

def R35ACS_2804 : List Nat := [58]
def R35ACA_2804 : (Unit) := (())
theorem R35Ahclosed_2804 : ((sExpectLitM [58] (999962)) (R35ACS_2804 ++ [91])) = some (R35ACA_2804, [91]) := by rfl
theorem hlift_R35A_2804 : ∀ extra : List Nat, ((sExpectLitM [58] (999962)) (R35ACS_2804 ++ 91 :: extra)) = some (R35ACA_2804, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999962)) R35ACS_2804 91 R35ACA_2804 R35Ahclosed_2804

def R35ACS_2805 : List Nat := [91, 93]
def R35ACA_2805 : (Unit) := (())
theorem R35Ahclosed_2805 : (cSkipVal 999962 (R35ACS_2805 ++ [125])) = some (R35ACA_2805, [125]) := by rfl
theorem hlift_R35A_2805 : ∀ extra : List Nat, (cSkipVal 999962 (R35ACS_2805 ++ 125 :: extra)) = some (R35ACA_2805, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999962) R35ACS_2805 125 R35ACA_2805 R35Ahclosed_2805

def R35ACS_2806 : List Nat := [125]
def R35ACA_2806 : (Unit) := (())
theorem R35Ahclosed_2806 : ((sExpectLitM [125] (999962)) (R35ACS_2806 ++ [44])) = some (R35ACA_2806, [44]) := by rfl
theorem hlift_R35A_2806 : ∀ extra : List Nat, ((sExpectLitM [125] (999962)) (R35ACS_2806 ++ 44 :: extra)) = some (R35ACA_2806, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999962)) R35ACS_2806 44 R35ACA_2806 R35Ahclosed_2806

def R35ACS_2807 : List Nat := []
def R35ACA_2807 : (Unit) := (())
theorem R35Ahclosed_2807 : (sSkipWsM 999963 (R35ACS_2807 ++ [44])) = some (R35ACA_2807, [44]) := by rfl
theorem hlift_R35A_2807 : ∀ extra : List Nat, (sSkipWsM 999963 (R35ACS_2807 ++ 44 :: extra)) = some (R35ACA_2807, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999963) R35ACS_2807 44 R35ACA_2807 R35Ahclosed_2807

def R35ACS_2808 : List Nat := []
def R35ACA_2808 : (Unit) := (())
theorem R35Ahclosed_2808 : (sSkipWsM 999962 (R35ACS_2808 ++ [123])) = some (R35ACA_2808, [123]) := by rfl
theorem hlift_R35A_2808 : ∀ extra : List Nat, (sSkipWsM 999962 (R35ACS_2808 ++ 123 :: extra)) = some (R35ACA_2808, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999962) R35ACS_2808 123 R35ACA_2808 R35Ahclosed_2808

def R35ACS_2809 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 53, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 53, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 55, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 56, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2809 : (CStmt) := ((CStmt.mk 1070 (CStKind.ckStorageDead 18)))
theorem R35Ahclosed_2809 : (cStmt 999962 (R35ACS_2809 ++ [44])) = some (R35ACA_2809, [44]) := by rfl
theorem hlift_R35A_2809 : ∀ extra : List Nat, (cStmt 999962 (R35ACS_2809 ++ 44 :: extra)) = some (R35ACA_2809, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999962) R35ACS_2809 44 R35ACA_2809 R35Ahclosed_2809

def R35ACS_2810 : List Nat := []
def R35ACA_2810 : (Unit) := (())
theorem R35Ahclosed_2810 : (sSkipWsM 999962 (R35ACS_2810 ++ [44])) = some (R35ACA_2810, [44]) := by rfl
theorem hlift_R35A_2810 : ∀ extra : List Nat, (sSkipWsM 999962 (R35ACS_2810 ++ 44 :: extra)) = some (R35ACA_2810, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999962) R35ACS_2810 44 R35ACA_2810 R35Ahclosed_2810

def R35ACS_2811 : List Nat := []
def R35ACA_2811 : (Unit) := (())
theorem R35Ahclosed_2811 : (sSkipWsM 999961 (R35ACS_2811 ++ [123])) = some (R35ACA_2811, [123]) := by rfl
theorem hlift_R35A_2811 : ∀ extra : List Nat, (sSkipWsM 999961 (R35ACS_2811 ++ 123 :: extra)) = some (R35ACA_2811, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999961) R35ACS_2811 123 R35ACA_2811 R35Ahclosed_2811

def R35ACS_2812 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 49, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 49, 44, 34, 99, 111, 108, 34, 58, 50, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 55, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 114, 114, 111, 119, 99, 107, 34, 58, 123, 34, 70, 97, 107, 101, 82, 101, 97, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 55, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 55, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 125, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2812 : (CStmt) := ((CStmt.mk 1071 CStKind.ckBorrowck))
theorem R35Ahclosed_2812 : (cStmt 999961 (R35ACS_2812 ++ [44])) = some (R35ACA_2812, [44]) := by rfl
theorem hlift_R35A_2812 : ∀ extra : List Nat, (cStmt 999961 (R35ACS_2812 ++ 44 :: extra)) = some (R35ACA_2812, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999961) R35ACS_2812 44 R35ACA_2812 R35Ahclosed_2812

def R35ACS_2813 : List Nat := []
def R35ACA_2813 : (Unit) := (())
theorem R35Ahclosed_2813 : (sSkipWsM 999961 (R35ACS_2813 ++ [44])) = some (R35ACA_2813, [44]) := by rfl
theorem hlift_R35A_2813 : ∀ extra : List Nat, (sSkipWsM 999961 (R35ACS_2813 ++ 44 :: extra)) = some (R35ACA_2813, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999961) R35ACS_2813 44 R35ACA_2813 R35Ahclosed_2813

def R35ACS_2814 : List Nat := []
def R35ACA_2814 : (Unit) := (())
theorem R35Ahclosed_2814 : (sSkipWsM 999960 (R35ACS_2814 ++ [123])) = some (R35ACA_2814, [123]) := by rfl
theorem hlift_R35A_2814 : ∀ extra : List Nat, (sSkipWsM 999960 (R35ACS_2814 ++ 123 :: extra)) = some (R35ACA_2814, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999960) R35ACS_2814 123 R35ACA_2814 R35Ahclosed_2814

def R35ACS_2815 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 55, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 50, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2815 : (CStmt) := ((CStmt.mk 1073 (CStKind.ckStorageLive 22)))
theorem R35Ahclosed_2815 : (cStmt 999960 (R35ACS_2815 ++ [44])) = some (R35ACA_2815, [44]) := by rfl
theorem hlift_R35A_2815 : ∀ extra : List Nat, (cStmt 999960 (R35ACS_2815 ++ 44 :: extra)) = some (R35ACA_2815, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999960) R35ACS_2815 44 R35ACA_2815 R35Ahclosed_2815

end MirAlloc
