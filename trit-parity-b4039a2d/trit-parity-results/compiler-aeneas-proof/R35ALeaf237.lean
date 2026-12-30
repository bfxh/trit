import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3792 : List Nat := []
def R35ACA_3792 : (Unit) := (())
theorem R35Ahclosed_3792 : (sSkipWsM 999831 (R35ACS_3792 ++ [44])) = some (R35ACA_3792, [44]) := by rfl
theorem hlift_R35A_3792 : ∀ extra : List Nat, (sSkipWsM 999831 (R35ACS_3792 ++ 44 :: extra)) = some (R35ACA_3792, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999831) R35ACS_3792 44 R35ACA_3792 R35Ahclosed_3792

def R35ACS_3793 : List Nat := []
def R35ACA_3793 : (Unit) := (())
theorem R35Ahclosed_3793 : (sSkipWsM 999830 (R35ACS_3793 ++ [123])) = some (R35ACA_3793, [123]) := by rfl
theorem hlift_R35A_3793 : ∀ extra : List Nat, (sSkipWsM 999830 (R35ACS_3793 ++ 123 :: extra)) = some (R35ACA_3793, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999830) R35ACS_3793 123 R35ACA_3793 R35Ahclosed_3793

def R35ACS_3794 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 55, 44, 34, 99, 111, 108, 34, 58, 51, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 55, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 53, 56, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3794 : (CStmt) := ((CStmt.mk 1584 (CStKind.ckStorageDead 103)))
theorem R35Ahclosed_3794 : (cStmt 999830 (R35ACS_3794 ++ [44])) = some (R35ACA_3794, [44]) := by rfl
theorem hlift_R35A_3794 : ∀ extra : List Nat, (cStmt 999830 (R35ACS_3794 ++ 44 :: extra)) = some (R35ACA_3794, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999830) R35ACS_3794 44 R35ACA_3794 R35Ahclosed_3794

def R35ACS_3795 : List Nat := []
def R35ACA_3795 : (Unit) := (())
theorem R35Ahclosed_3795 : (sSkipWsM 999830 (R35ACS_3795 ++ [44])) = some (R35ACA_3795, [44]) := by rfl
theorem hlift_R35A_3795 : ∀ extra : List Nat, (sSkipWsM 999830 (R35ACS_3795 ++ 44 :: extra)) = some (R35ACA_3795, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999830) R35ACS_3795 44 R35ACA_3795 R35Ahclosed_3795

def R35ACS_3796 : List Nat := []
def R35ACA_3796 : (Unit) := (())
theorem R35Ahclosed_3796 : (sSkipWsM 999829 (R35ACS_3796 ++ [123])) = some (R35ACA_3796, [123]) := by rfl
theorem hlift_R35A_3796 : ∀ extra : List Nat, (sSkipWsM 999829 (R35ACS_3796 ++ 123 :: extra)) = some (R35ACA_3796, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999829) R35ACS_3796 123 R35ACA_3796 R35Ahclosed_3796

def R35ACS_3797 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 56, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 56, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 53, 56, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3797 : (CStmt) := ((CStmt.mk 1586 (CStKind.ckStorageDead 102)))
theorem R35Ahclosed_3797 : (cStmt 999829 (R35ACS_3797 ++ [44])) = some (R35ACA_3797, [44]) := by rfl
theorem hlift_R35A_3797 : ∀ extra : List Nat, (cStmt 999829 (R35ACS_3797 ++ 44 :: extra)) = some (R35ACA_3797, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999829) R35ACS_3797 44 R35ACA_3797 R35Ahclosed_3797

def R35ACS_3798 : List Nat := []
def R35ACA_3798 : (Unit) := (())
theorem R35Ahclosed_3798 : (sSkipWsM 999829 (R35ACS_3798 ++ [44])) = some (R35ACA_3798, [44]) := by rfl
theorem hlift_R35A_3798 : ∀ extra : List Nat, (sSkipWsM 999829 (R35ACS_3798 ++ 44 :: extra)) = some (R35ACA_3798, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999829) R35ACS_3798 44 R35ACA_3798 R35Ahclosed_3798

def R35ACS_3799 : List Nat := []
def R35ACA_3799 : (Unit) := (())
theorem R35Ahclosed_3799 : (sSkipWsM 999828 (R35ACS_3799 ++ [123])) = some (R35ACA_3799, [123]) := by rfl
theorem hlift_R35A_3799 : ∀ extra : List Nat, (sSkipWsM 999828 (R35ACS_3799 ++ 123 :: extra)) = some (R35ACA_3799, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999828) R35ACS_3799 123 R35ACA_3799 R35Ahclosed_3799

def R35ACS_3800 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 56, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 56, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 53, 56, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3800 : (CStmt) := ((CStmt.mk 1587 (CStKind.ckStorageDead 101)))
theorem R35Ahclosed_3800 : (cStmt 999828 (R35ACS_3800 ++ [93])) = some (R35ACA_3800, [93]) := by rfl
theorem hlift_R35A_3800 : ∀ extra : List Nat, (cStmt 999828 (R35ACS_3800 ++ 93 :: extra)) = some (R35ACA_3800, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999828) R35ACS_3800 93 R35ACA_3800 R35Ahclosed_3800

def R35ACS_3801 : List Nat := []
def R35ACA_3801 : (Unit) := (())
theorem R35Ahclosed_3801 : (sSkipWsM 999828 (R35ACS_3801 ++ [93])) = some (R35ACA_3801, [93]) := by rfl
theorem hlift_R35A_3801 : ∀ extra : List Nat, (sSkipWsM 999828 (R35ACS_3801 ++ 93 :: extra)) = some (R35ACA_3801, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999828) R35ACS_3801 93 R35ACA_3801 R35Ahclosed_3801

def R35ACS_3802 : List Nat := [125]
def R35ACA_3802 : (Unit) := (())
theorem R35Ahclosed_3802 : ((sExpectLitM [125] (999841)) (R35ACS_3802 ++ [44])) = some (R35ACA_3802, [44]) := by rfl
theorem hlift_R35A_3802 : ∀ extra : List Nat, ((sExpectLitM [125] (999841)) (R35ACS_3802 ++ 44 :: extra)) = some (R35ACA_3802, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999841)) R35ACS_3802 44 R35ACA_3802 R35Ahclosed_3802

def R35ACS_3803 : List Nat := []
def R35ACA_3803 : (Unit) := (())
theorem R35Ahclosed_3803 : (sSkipWsM 999842 (R35ACS_3803 ++ [44])) = some (R35ACA_3803, [44]) := by rfl
theorem hlift_R35A_3803 : ∀ extra : List Nat, (sSkipWsM 999842 (R35ACS_3803 ++ 44 :: extra)) = some (R35ACA_3803, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999842) R35ACS_3803 44 R35ACA_3803 R35Ahclosed_3803

def R35ACS_3804 : List Nat := []
def R35ACA_3804 : (Unit) := (())
theorem R35Ahclosed_3804 : (sSkipWsM 999841 (R35ACS_3804 ++ [123])) = some (R35ACA_3804, [123]) := by rfl
theorem hlift_R35A_3804 : ∀ extra : List Nat, (sSkipWsM 999841 (R35ACS_3804 ++ 123 :: extra)) = some (R35ACA_3804, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999841) R35ACS_3804 123 R35ACA_3804 R35Ahclosed_3804

def R35ACS_3805 : List Nat := [123]
def R35ACA_3805 : (Unit) := (())
theorem R35Ahclosed_3805 : ((sExpectLitM [123] (999840)) (R35ACS_3805 ++ [34])) = some (R35ACA_3805, [34]) := by rfl
theorem hlift_R35A_3805 : ∀ extra : List Nat, ((sExpectLitM [123] (999840)) (R35ACS_3805 ++ 34 :: extra)) = some (R35ACA_3805, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999840)) R35ACS_3805 34 R35ACA_3805 R35Ahclosed_3805

def R35ACS_3806 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_3806 : (Unit) := (())
theorem R35Ahclosed_3806 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999840)) (R35ACS_3806 ++ [58])) = some (R35ACA_3806, [58]) := by rfl
theorem hlift_R35A_3806 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999840)) (R35ACS_3806 ++ 58 :: extra)) = some (R35ACA_3806, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999840)) R35ACS_3806 58 R35ACA_3806 R35Ahclosed_3806

def R35ACS_3807 : List Nat := [58]
def R35ACA_3807 : (Unit) := (())
theorem R35Ahclosed_3807 : ((sExpectLitM [58] (999840)) (R35ACS_3807 ++ [123])) = some (R35ACA_3807, [123]) := by rfl
theorem hlift_R35A_3807 : ∀ extra : List Nat, ((sExpectLitM [58] (999840)) (R35ACS_3807 ++ 123 :: extra)) = some (R35ACA_3807, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999840)) R35ACS_3807 123 R35ACA_3807 R35Ahclosed_3807

end MirAlloc
