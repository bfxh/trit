import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3808 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 54, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 56, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_3808 : (Unit) := (())
theorem R35Ahclosed_3808 : (cSkipVal 999840 (R35ACS_3808 ++ [44])) = some (R35ACA_3808, [44]) := by rfl
theorem hlift_R35A_3808 : ∀ extra : List Nat, (cSkipVal 999840 (R35ACS_3808 ++ 44 :: extra)) = some (R35ACA_3808, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999840) R35ACS_3808 44 R35ACA_3808 R35Ahclosed_3808

def R35ACS_3809 : List Nat := [44]
def R35ACA_3809 : (Unit) := (())
theorem R35Ahclosed_3809 : ((sExpectLitM [44] (999840)) (R35ACS_3809 ++ [34])) = some (R35ACA_3809, [34]) := by rfl
theorem hlift_R35A_3809 : ∀ extra : List Nat, ((sExpectLitM [44] (999840)) (R35ACS_3809 ++ 34 :: extra)) = some (R35ACA_3809, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999840)) R35ACS_3809 34 R35ACA_3809 R35Ahclosed_3809

def R35ACS_3810 : List Nat := [34, 105, 100, 34]
def R35ACA_3810 : (Unit) := (())
theorem R35Ahclosed_3810 : ((sExpectLitM [34, 105, 100, 34] (999840)) (R35ACS_3810 ++ [58])) = some (R35ACA_3810, [58]) := by rfl
theorem hlift_R35A_3810 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999840)) (R35ACS_3810 ++ 58 :: extra)) = some (R35ACA_3810, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999840)) R35ACS_3810 58 R35ACA_3810 R35Ahclosed_3810

def R35ACS_3811 : List Nat := [58]
def R35ACA_3811 : (Unit) := (())
theorem R35Ahclosed_3811 : ((sExpectLitM [58] (999840)) (R35ACS_3811 ++ [50])) = some (R35ACA_3811, [50]) := by rfl
theorem hlift_R35A_3811 : ∀ extra : List Nat, ((sExpectLitM [58] (999840)) (R35ACS_3811 ++ 50 :: extra)) = some (R35ACA_3811, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999840)) R35ACS_3811 50 R35ACA_3811 R35Ahclosed_3811

def R35ACS_3812 : List Nat := [50, 54, 53]
def R35ACA_3812 : (Nat) := (265)
theorem R35Ahclosed_3812 : (cNat 999840 (R35ACS_3812 ++ [44])) = some (R35ACA_3812, [44]) := by rfl
theorem hlift_R35A_3812 : ∀ extra : List Nat, (cNat 999840 (R35ACS_3812 ++ 44 :: extra)) = some (R35ACA_3812, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999840) R35ACS_3812 44 R35ACA_3812 R35Ahclosed_3812

def R35ACS_3813 : List Nat := [44]
def R35ACA_3813 : (Unit) := (())
theorem R35Ahclosed_3813 : ((sExpectLitM [44] (999840)) (R35ACS_3813 ++ [34])) = some (R35ACA_3813, [34]) := by rfl
theorem hlift_R35A_3813 : ∀ extra : List Nat, ((sExpectLitM [44] (999840)) (R35ACS_3813 ++ 34 :: extra)) = some (R35ACA_3813, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999840)) R35ACS_3813 34 R35ACA_3813 R35Ahclosed_3813

def R35ACS_3814 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_3814 : (Unit) := (())
theorem R35Ahclosed_3814 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999840)) (R35ACS_3814 ++ [58])) = some (R35ACA_3814, [58]) := by rfl
theorem hlift_R35A_3814 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999840)) (R35ACS_3814 ++ 58 :: extra)) = some (R35ACA_3814, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999840)) R35ACS_3814 58 R35ACA_3814 R35Ahclosed_3814

def R35ACS_3815 : List Nat := [58]
def R35ACA_3815 : (Unit) := (())
theorem R35Ahclosed_3815 : ((sExpectLitM [58] (999840)) (R35ACS_3815 ++ [91])) = some (R35ACA_3815, [91]) := by rfl
theorem hlift_R35A_3815 : ∀ extra : List Nat, ((sExpectLitM [58] (999840)) (R35ACS_3815 ++ 91 :: extra)) = some (R35ACA_3815, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999840)) R35ACS_3815 91 R35ACA_3815 R35Ahclosed_3815

def R35ACS_3816 : List Nat := [91]
def R35ACA_3816 : (Unit) := (())
theorem R35Ahclosed_3816 : ((sExpectLitM [91] (999840)) (R35ACS_3816 ++ [123])) = some (R35ACA_3816, [123]) := by rfl
theorem hlift_R35A_3816 : ∀ extra : List Nat, ((sExpectLitM [91] (999840)) (R35ACS_3816 ++ 123 :: extra)) = some (R35ACA_3816, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999840)) R35ACS_3816 123 R35ACA_3816 R35Ahclosed_3816

def R35ACS_3817 : List Nat := []
def R35ACA_3817 : (Unit) := (())
theorem R35Ahclosed_3817 : (sSkipWsM 999839 (R35ACS_3817 ++ [123])) = some (R35ACA_3817, [123]) := by rfl
theorem hlift_R35A_3817 : ∀ extra : List Nat, (sSkipWsM 999839 (R35ACS_3817 ++ 123 :: extra)) = some (R35ACA_3817, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999839) R35ACS_3817 123 R35ACA_3817 R35Ahclosed_3817

def R35ACS_3818 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 56, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 56, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 53, 56, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3818 : (CStmt) := ((CStmt.mk 1589 (CStKind.ckStorageDead 101)))
theorem R35Ahclosed_3818 : (cStmt 999839 (R35ACS_3818 ++ [93])) = some (R35ACA_3818, [93]) := by rfl
theorem hlift_R35A_3818 : ∀ extra : List Nat, (cStmt 999839 (R35ACS_3818 ++ 93 :: extra)) = some (R35ACA_3818, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999839) R35ACS_3818 93 R35ACA_3818 R35Ahclosed_3818

def R35ACS_3819 : List Nat := []
def R35ACA_3819 : (Unit) := (())
theorem R35Ahclosed_3819 : (sSkipWsM 999839 (R35ACS_3819 ++ [93])) = some (R35ACA_3819, [93]) := by rfl
theorem hlift_R35A_3819 : ∀ extra : List Nat, (sSkipWsM 999839 (R35ACS_3819 ++ 93 :: extra)) = some (R35ACA_3819, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999839) R35ACS_3819 93 R35ACA_3819 R35Ahclosed_3819

def R35ACS_3820 : List Nat := [125]
def R35ACA_3820 : (Unit) := (())
theorem R35Ahclosed_3820 : ((sExpectLitM [125] (999840)) (R35ACS_3820 ++ [93])) = some (R35ACA_3820, [93]) := by rfl
theorem hlift_R35A_3820 : ∀ extra : List Nat, ((sExpectLitM [125] (999840)) (R35ACS_3820 ++ 93 :: extra)) = some (R35ACA_3820, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999840)) R35ACS_3820 93 R35ACA_3820 R35Ahclosed_3820

def R35ACS_3821 : List Nat := []
def R35ACA_3821 : (Unit) := (())
theorem R35Ahclosed_3821 : (sSkipWsM 999841 (R35ACS_3821 ++ [93])) = some (R35ACA_3821, [93]) := by rfl
theorem hlift_R35A_3821 : ∀ extra : List Nat, (sSkipWsM 999841 (R35ACS_3821 ++ 93 :: extra)) = some (R35ACA_3821, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999841) R35ACS_3821 93 R35ACA_3821 R35Ahclosed_3821

def R35ACS_3822 : List Nat := [125]
def R35ACA_3822 : (Unit) := (())
theorem R35Ahclosed_3822 : ((sExpectLitM [125] (999843)) (R35ACS_3822 ++ [125])) = some (R35ACA_3822, [125]) := by rfl
theorem hlift_R35A_3822 : ∀ extra : List Nat, ((sExpectLitM [125] (999843)) (R35ACS_3822 ++ 125 :: extra)) = some (R35ACA_3822, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999843)) R35ACS_3822 125 R35ACA_3822 R35Ahclosed_3822

def R35ACS_3823 : List Nat := [125]
def R35ACA_3823 : (Unit) := (())
theorem R35Ahclosed_3823 : ((sExpectLitM [125] (999843)) (R35ACS_3823 ++ [44])) = some (R35ACA_3823, [44]) := by rfl
theorem hlift_R35A_3823 : ∀ extra : List Nat, ((sExpectLitM [125] (999843)) (R35ACS_3823 ++ 44 :: extra)) = some (R35ACA_3823, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999843)) R35ACS_3823 44 R35ACA_3823 R35Ahclosed_3823

end MirAlloc
