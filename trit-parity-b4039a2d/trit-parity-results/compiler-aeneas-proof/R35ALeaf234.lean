import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3744 : List Nat := [49]
def R35ACA_3744 : (Nat) := (1)
theorem R35Ahclosed_3744 : (cNat 999843 (R35ACS_3744 ++ [125])) = some (R35ACA_3744, [125]) := by rfl
theorem hlift_R35A_3744 : ∀ extra : List Nat, (cNat 999843 (R35ACS_3744 ++ 125 :: extra)) = some (R35ACA_3744, 125 :: extra) :=
  SMMono_lift_cons (cNat_SM 999843) R35ACS_3744 125 R35ACA_3744 R35Ahclosed_3744

def R35ACS_3745 : List Nat := [125]
def R35ACA_3745 : (Unit) := (())
theorem R35Ahclosed_3745 : ((sExpectLitM [125] (999843)) (R35ACS_3745 ++ [44])) = some (R35ACA_3745, [44]) := by rfl
theorem hlift_R35A_3745 : ∀ extra : List Nat, ((sExpectLitM [125] (999843)) (R35ACS_3745 ++ 44 :: extra)) = some (R35ACA_3745, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999843)) R35ACS_3745 44 R35ACA_3745 R35Ahclosed_3745

def R35ACS_3746 : List Nat := [44]
def R35ACA_3746 : (Unit) := (())
theorem R35Ahclosed_3746 : ((sExpectLitM [44] (999843)) (R35ACS_3746 ++ [34])) = some (R35ACA_3746, [34]) := by rfl
theorem hlift_R35A_3746 : ∀ extra : List Nat, ((sExpectLitM [44] (999843)) (R35ACS_3746 ++ 34 :: extra)) = some (R35ACA_3746, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999843)) R35ACS_3746 34 R35ACA_3746 R35Ahclosed_3746

def R35ACS_3747 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_3747 : (Unit) := (())
theorem R35Ahclosed_3747 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999843)) (R35ACS_3747 ++ [58])) = some (R35ACA_3747, [58]) := by rfl
theorem hlift_R35A_3747 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999843)) (R35ACS_3747 ++ 58 :: extra)) = some (R35ACA_3747, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999843)) R35ACS_3747 58 R35ACA_3747 R35Ahclosed_3747

def R35ACS_3748 : List Nat := [58]
def R35ACA_3748 : (Unit) := (())
theorem R35Ahclosed_3748 : ((sExpectLitM [58] (999843)) (R35ACS_3748 ++ [91])) = some (R35ACA_3748, [91]) := by rfl
theorem hlift_R35A_3748 : ∀ extra : List Nat, ((sExpectLitM [58] (999843)) (R35ACS_3748 ++ 91 :: extra)) = some (R35ACA_3748, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999843)) R35ACS_3748 91 R35ACA_3748 R35Ahclosed_3748

def R35ACS_3749 : List Nat := [91]
def R35ACA_3749 : (Unit) := (())
theorem R35Ahclosed_3749 : ((sExpectLitM [91] (999843)) (R35ACS_3749 ++ [123])) = some (R35ACA_3749, [123]) := by rfl
theorem hlift_R35A_3749 : ∀ extra : List Nat, ((sExpectLitM [91] (999843)) (R35ACS_3749 ++ 123 :: extra)) = some (R35ACA_3749, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999843)) R35ACS_3749 123 R35ACA_3749 R35Ahclosed_3749

def R35ACS_3750 : List Nat := []
def R35ACA_3750 : (Unit) := (())
theorem R35Ahclosed_3750 : (sSkipWsM 999842 (R35ACS_3750 ++ [123])) = some (R35ACA_3750, [123]) := by rfl
theorem hlift_R35A_3750 : ∀ extra : List Nat, (sSkipWsM 999842 (R35ACS_3750 ++ 123 :: extra)) = some (R35ACA_3750, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999842) R35ACS_3750 123 R35ACA_3750 R35Ahclosed_3750

def R35ACS_3751 : List Nat := [123]
def R35ACA_3751 : (Unit) := (())
theorem R35Ahclosed_3751 : ((sExpectLitM [123] (999841)) (R35ACS_3751 ++ [34])) = some (R35ACA_3751, [34]) := by rfl
theorem hlift_R35A_3751 : ∀ extra : List Nat, ((sExpectLitM [123] (999841)) (R35ACS_3751 ++ 34 :: extra)) = some (R35ACA_3751, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999841)) R35ACS_3751 34 R35ACA_3751 R35Ahclosed_3751

def R35ACS_3752 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_3752 : (Unit) := (())
theorem R35Ahclosed_3752 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999841)) (R35ACS_3752 ++ [58])) = some (R35ACA_3752, [58]) := by rfl
theorem hlift_R35A_3752 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999841)) (R35ACS_3752 ++ 58 :: extra)) = some (R35ACA_3752, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999841)) R35ACS_3752 58 R35ACA_3752 R35Ahclosed_3752

def R35ACS_3753 : List Nat := [58]
def R35ACA_3753 : (Unit) := (())
theorem R35Ahclosed_3753 : ((sExpectLitM [58] (999841)) (R35ACS_3753 ++ [123])) = some (R35ACA_3753, [123]) := by rfl
theorem hlift_R35A_3753 : ∀ extra : List Nat, ((sExpectLitM [58] (999841)) (R35ACS_3753 ++ 123 :: extra)) = some (R35ACA_3753, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999841)) R35ACS_3753 123 R35ACA_3753 R35Ahclosed_3753

def R35ACS_3754 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 54, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 56, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_3754 : (Unit) := (())
theorem R35Ahclosed_3754 : (cSkipVal 999841 (R35ACS_3754 ++ [44])) = some (R35ACA_3754, [44]) := by rfl
theorem hlift_R35A_3754 : ∀ extra : List Nat, (cSkipVal 999841 (R35ACS_3754 ++ 44 :: extra)) = some (R35ACA_3754, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999841) R35ACS_3754 44 R35ACA_3754 R35Ahclosed_3754

def R35ACS_3755 : List Nat := [44]
def R35ACA_3755 : (Unit) := (())
theorem R35Ahclosed_3755 : ((sExpectLitM [44] (999841)) (R35ACS_3755 ++ [34])) = some (R35ACA_3755, [34]) := by rfl
theorem hlift_R35A_3755 : ∀ extra : List Nat, ((sExpectLitM [44] (999841)) (R35ACS_3755 ++ 34 :: extra)) = some (R35ACA_3755, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999841)) R35ACS_3755 34 R35ACA_3755 R35Ahclosed_3755

def R35ACS_3756 : List Nat := [34, 105, 100, 34]
def R35ACA_3756 : (Unit) := (())
theorem R35Ahclosed_3756 : ((sExpectLitM [34, 105, 100, 34] (999841)) (R35ACS_3756 ++ [58])) = some (R35ACA_3756, [58]) := by rfl
theorem hlift_R35A_3756 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999841)) (R35ACS_3756 ++ 58 :: extra)) = some (R35ACA_3756, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999841)) R35ACS_3756 58 R35ACA_3756 R35Ahclosed_3756

def R35ACS_3757 : List Nat := [58]
def R35ACA_3757 : (Unit) := (())
theorem R35Ahclosed_3757 : ((sExpectLitM [58] (999841)) (R35ACS_3757 ++ [50])) = some (R35ACA_3757, [50]) := by rfl
theorem hlift_R35A_3757 : ∀ extra : List Nat, ((sExpectLitM [58] (999841)) (R35ACS_3757 ++ 50 :: extra)) = some (R35ACA_3757, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999841)) R35ACS_3757 50 R35ACA_3757 R35Ahclosed_3757

def R35ACS_3758 : List Nat := [50, 54, 51]
def R35ACA_3758 : (Nat) := (263)
theorem R35Ahclosed_3758 : (cNat 999841 (R35ACS_3758 ++ [44])) = some (R35ACA_3758, [44]) := by rfl
theorem hlift_R35A_3758 : ∀ extra : List Nat, (cNat 999841 (R35ACS_3758 ++ 44 :: extra)) = some (R35ACA_3758, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999841) R35ACS_3758 44 R35ACA_3758 R35Ahclosed_3758

def R35ACS_3759 : List Nat := [44]
def R35ACA_3759 : (Unit) := (())
theorem R35Ahclosed_3759 : ((sExpectLitM [44] (999841)) (R35ACS_3759 ++ [34])) = some (R35ACA_3759, [34]) := by rfl
theorem hlift_R35A_3759 : ∀ extra : List Nat, ((sExpectLitM [44] (999841)) (R35ACS_3759 ++ 34 :: extra)) = some (R35ACA_3759, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999841)) R35ACS_3759 34 R35ACA_3759 R35Ahclosed_3759

end MirAlloc
