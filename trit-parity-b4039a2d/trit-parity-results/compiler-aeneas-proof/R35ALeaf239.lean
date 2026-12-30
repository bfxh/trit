import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3824 : List Nat := [44]
def R35ACA_3824 : (Unit) := (())
theorem R35Ahclosed_3824 : ((sExpectLitM [44] (999844)) (R35ACS_3824 ++ [34])) = some (R35ACA_3824, [34]) := by rfl
theorem hlift_R35A_3824 : ∀ extra : List Nat, ((sExpectLitM [44] (999844)) (R35ACS_3824 ++ 34 :: extra)) = some (R35ACA_3824, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999844)) R35ACS_3824 34 R35ACA_3824 R35Ahclosed_3824

def R35ACS_3825 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_3825 : (Unit) := (())
theorem R35Ahclosed_3825 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999844)) (R35ACS_3825 ++ [58])) = some (R35ACA_3825, [58]) := by rfl
theorem hlift_R35A_3825 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999844)) (R35ACS_3825 ++ 58 :: extra)) = some (R35ACA_3825, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999844)) R35ACS_3825 58 R35ACA_3825 R35Ahclosed_3825

def R35ACS_3826 : List Nat := [58]
def R35ACA_3826 : (Unit) := (())
theorem R35Ahclosed_3826 : ((sExpectLitM [58] (999844)) (R35ACS_3826 ++ [91])) = some (R35ACA_3826, [91]) := by rfl
theorem hlift_R35A_3826 : ∀ extra : List Nat, ((sExpectLitM [58] (999844)) (R35ACS_3826 ++ 91 :: extra)) = some (R35ACA_3826, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999844)) R35ACS_3826 91 R35ACA_3826 R35Ahclosed_3826

def R35ACS_3827 : List Nat := [91, 93]
def R35ACA_3827 : (Unit) := (())
theorem R35Ahclosed_3827 : (cSkipVal 999844 (R35ACS_3827 ++ [125])) = some (R35ACA_3827, [125]) := by rfl
theorem hlift_R35A_3827 : ∀ extra : List Nat, (cSkipVal 999844 (R35ACS_3827 ++ 125 :: extra)) = some (R35ACA_3827, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999844) R35ACS_3827 125 R35ACA_3827 R35Ahclosed_3827

def R35ACS_3828 : List Nat := [125]
def R35ACA_3828 : (Unit) := (())
theorem R35Ahclosed_3828 : ((sExpectLitM [125] (999844)) (R35ACS_3828 ++ [44])) = some (R35ACA_3828, [44]) := by rfl
theorem hlift_R35A_3828 : ∀ extra : List Nat, ((sExpectLitM [125] (999844)) (R35ACS_3828 ++ 44 :: extra)) = some (R35ACA_3828, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999844)) R35ACS_3828 44 R35ACA_3828 R35Ahclosed_3828

def R35ACS_3829 : List Nat := []
def R35ACA_3829 : (Unit) := (())
theorem R35Ahclosed_3829 : (sSkipWsM 999845 (R35ACS_3829 ++ [44])) = some (R35ACA_3829, [44]) := by rfl
theorem hlift_R35A_3829 : ∀ extra : List Nat, (sSkipWsM 999845 (R35ACS_3829 ++ 44 :: extra)) = some (R35ACA_3829, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999845) R35ACS_3829 44 R35ACA_3829 R35Ahclosed_3829

def R35ACS_3830 : List Nat := []
def R35ACA_3830 : (Unit) := (())
theorem R35Ahclosed_3830 : (sSkipWsM 999844 (R35ACS_3830 ++ [123])) = some (R35ACA_3830, [123]) := by rfl
theorem hlift_R35A_3830 : ∀ extra : List Nat, (sSkipWsM 999844 (R35ACS_3830 ++ 123 :: extra)) = some (R35ACA_3830, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999844) R35ACS_3830 123 R35ACA_3830 R35Ahclosed_3830

def R35ACS_3831 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 53, 57, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 53, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3831 : (CStmt) := ((CStmt.mk 1593 (CStKind.ckStorageDead 54)))
theorem R35Ahclosed_3831 : (cStmt 999844 (R35ACS_3831 ++ [44])) = some (R35ACA_3831, [44]) := by rfl
theorem hlift_R35A_3831 : ∀ extra : List Nat, (cStmt 999844 (R35ACS_3831 ++ 44 :: extra)) = some (R35ACA_3831, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999844) R35ACS_3831 44 R35ACA_3831 R35Ahclosed_3831

def R35ACS_3832 : List Nat := []
def R35ACA_3832 : (Unit) := (())
theorem R35Ahclosed_3832 : (sSkipWsM 999844 (R35ACS_3832 ++ [44])) = some (R35ACA_3832, [44]) := by rfl
theorem hlift_R35A_3832 : ∀ extra : List Nat, (sSkipWsM 999844 (R35ACS_3832 ++ 44 :: extra)) = some (R35ACA_3832, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999844) R35ACS_3832 44 R35ACA_3832 R35Ahclosed_3832

def R35ACS_3833 : List Nat := []
def R35ACA_3833 : (Unit) := (())
theorem R35Ahclosed_3833 : (sSkipWsM 999843 (R35ACS_3833 ++ [123])) = some (R35ACA_3833, [123]) := by rfl
theorem hlift_R35A_3833 : ∀ extra : List Nat, (sSkipWsM 999843 (R35ACS_3833 ++ 123 :: extra)) = some (R35ACA_3833, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999843) R35ACS_3833 123 R35ACA_3833 R35Ahclosed_3833

def R35ACS_3834 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 53, 57, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 53, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3834 : (CStmt) := ((CStmt.mk 1594 (CStKind.ckStorageDead 53)))
theorem R35Ahclosed_3834 : (cStmt 999843 (R35ACS_3834 ++ [44])) = some (R35ACA_3834, [44]) := by rfl
theorem hlift_R35A_3834 : ∀ extra : List Nat, (cStmt 999843 (R35ACS_3834 ++ 44 :: extra)) = some (R35ACA_3834, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999843) R35ACS_3834 44 R35ACA_3834 R35Ahclosed_3834

def R35ACS_3835 : List Nat := []
def R35ACA_3835 : (Unit) := (())
theorem R35Ahclosed_3835 : (sSkipWsM 999843 (R35ACS_3835 ++ [44])) = some (R35ACA_3835, [44]) := by rfl
theorem hlift_R35A_3835 : ∀ extra : List Nat, (sSkipWsM 999843 (R35ACS_3835 ++ 44 :: extra)) = some (R35ACA_3835, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999843) R35ACS_3835 44 R35ACA_3835 R35Ahclosed_3835

def R35ACS_3836 : List Nat := []
def R35ACA_3836 : (Unit) := (())
theorem R35Ahclosed_3836 : (sSkipWsM 999842 (R35ACS_3836 ++ [123])) = some (R35ACA_3836, [123]) := by rfl
theorem hlift_R35A_3836 : ∀ extra : List Nat, (sSkipWsM 999842 (R35ACS_3836 ++ 123 :: extra)) = some (R35ACA_3836, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999842) R35ACS_3836 123 R35ACA_3836 R35Ahclosed_3836

def R35ACS_3837 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 53, 57, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 52, 57, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3837 : (CStmt) := ((CStmt.mk 1595 (CStKind.ckStorageDead 49)))
theorem R35Ahclosed_3837 : (cStmt 999842 (R35ACS_3837 ++ [44])) = some (R35ACA_3837, [44]) := by rfl
theorem hlift_R35A_3837 : ∀ extra : List Nat, (cStmt 999842 (R35ACS_3837 ++ 44 :: extra)) = some (R35ACA_3837, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999842) R35ACS_3837 44 R35ACA_3837 R35Ahclosed_3837

def R35ACS_3838 : List Nat := []
def R35ACA_3838 : (Unit) := (())
theorem R35Ahclosed_3838 : (sSkipWsM 999842 (R35ACS_3838 ++ [44])) = some (R35ACA_3838, [44]) := by rfl
theorem hlift_R35A_3838 : ∀ extra : List Nat, (sSkipWsM 999842 (R35ACS_3838 ++ 44 :: extra)) = some (R35ACA_3838, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999842) R35ACS_3838 44 R35ACA_3838 R35Ahclosed_3838

def R35ACS_3839 : List Nat := []
def R35ACA_3839 : (Unit) := (())
theorem R35Ahclosed_3839 : (sSkipWsM 999841 (R35ACS_3839 ++ [123])) = some (R35ACA_3839, [123]) := by rfl
theorem hlift_R35A_3839 : ∀ extra : List Nat, (sSkipWsM 999841 (R35ACS_3839 ++ 123 :: extra)) = some (R35ACA_3839, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999841) R35ACS_3839 123 R35ACA_3839 R35Ahclosed_3839

end MirAlloc
