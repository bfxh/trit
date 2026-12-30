import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3712 : List Nat := []
def R35ACA_3712 : (Unit) := (())
theorem R35Ahclosed_3712 : (sSkipWsM 999846 (R35ACS_3712 ++ [44])) = some (R35ACA_3712, [44]) := by rfl
theorem hlift_R35A_3712 : ∀ extra : List Nat, (sSkipWsM 999846 (R35ACS_3712 ++ 44 :: extra)) = some (R35ACA_3712, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999846) R35ACS_3712 44 R35ACA_3712 R35Ahclosed_3712

def R35ACS_3713 : List Nat := []
def R35ACA_3713 : (Unit) := (())
theorem R35Ahclosed_3713 : (sSkipWsM 999845 (R35ACS_3713 ++ [123])) = some (R35ACA_3713, [123]) := by rfl
theorem hlift_R35A_3713 : ∀ extra : List Nat, (sSkipWsM 999845 (R35ACS_3713 ++ 123 :: extra)) = some (R35ACA_3713, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999845) R35ACS_3713 123 R35ACA_3713 R35Ahclosed_3713

def R35ACS_3714 : List Nat := [123]
def R35ACA_3714 : (Unit) := (())
theorem R35Ahclosed_3714 : ((sExpectLitM [123] (999844)) (R35ACS_3714 ++ [34])) = some (R35ACA_3714, [34]) := by rfl
theorem hlift_R35A_3714 : ∀ extra : List Nat, ((sExpectLitM [123] (999844)) (R35ACS_3714 ++ 34 :: extra)) = some (R35ACA_3714, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999844)) R35ACS_3714 34 R35ACA_3714 R35Ahclosed_3714

def R35ACS_3715 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_3715 : (Unit) := (())
theorem R35Ahclosed_3715 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999844)) (R35ACS_3715 ++ [58])) = some (R35ACA_3715, [58]) := by rfl
theorem hlift_R35A_3715 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999844)) (R35ACS_3715 ++ 58 :: extra)) = some (R35ACA_3715, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999844)) R35ACS_3715 58 R35ACA_3715 R35Ahclosed_3715

def R35ACS_3716 : List Nat := [58]
def R35ACA_3716 : (Unit) := (())
theorem R35Ahclosed_3716 : ((sExpectLitM [58] (999844)) (R35ACS_3716 ++ [123])) = some (R35ACA_3716, [123]) := by rfl
theorem hlift_R35A_3716 : ∀ extra : List Nat, ((sExpectLitM [58] (999844)) (R35ACS_3716 ++ 123 :: extra)) = some (R35ACA_3716, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999844)) R35ACS_3716 123 R35ACA_3716 R35Ahclosed_3716

def R35ACS_3717 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 54, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 56, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_3717 : (Unit) := (())
theorem R35Ahclosed_3717 : (cSkipVal 999844 (R35ACS_3717 ++ [44])) = some (R35ACA_3717, [44]) := by rfl
theorem hlift_R35A_3717 : ∀ extra : List Nat, (cSkipVal 999844 (R35ACS_3717 ++ 44 :: extra)) = some (R35ACA_3717, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999844) R35ACS_3717 44 R35ACA_3717 R35Ahclosed_3717

def R35ACS_3718 : List Nat := [44]
def R35ACA_3718 : (Unit) := (())
theorem R35Ahclosed_3718 : ((sExpectLitM [44] (999844)) (R35ACS_3718 ++ [34])) = some (R35ACA_3718, [34]) := by rfl
theorem hlift_R35A_3718 : ∀ extra : List Nat, ((sExpectLitM [44] (999844)) (R35ACS_3718 ++ 34 :: extra)) = some (R35ACA_3718, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999844)) R35ACS_3718 34 R35ACA_3718 R35Ahclosed_3718

def R35ACS_3719 : List Nat := [34, 105, 100, 34]
def R35ACA_3719 : (Unit) := (())
theorem R35Ahclosed_3719 : ((sExpectLitM [34, 105, 100, 34] (999844)) (R35ACS_3719 ++ [58])) = some (R35ACA_3719, [58]) := by rfl
theorem hlift_R35A_3719 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999844)) (R35ACS_3719 ++ 58 :: extra)) = some (R35ACA_3719, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999844)) R35ACS_3719 58 R35ACA_3719 R35Ahclosed_3719

def R35ACS_3720 : List Nat := [58]
def R35ACA_3720 : (Unit) := (())
theorem R35Ahclosed_3720 : ((sExpectLitM [58] (999844)) (R35ACS_3720 ++ [49])) = some (R35ACA_3720, [49]) := by rfl
theorem hlift_R35A_3720 : ∀ extra : List Nat, ((sExpectLitM [58] (999844)) (R35ACS_3720 ++ 49 :: extra)) = some (R35ACA_3720, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999844)) R35ACS_3720 49 R35ACA_3720 R35Ahclosed_3720

def R35ACS_3721 : List Nat := [49, 53, 57, 50]
def R35ACA_3721 : (Nat) := (1592)
theorem R35Ahclosed_3721 : (cNat 999844 (R35ACS_3721 ++ [44])) = some (R35ACA_3721, [44]) := by rfl
theorem hlift_R35A_3721 : ∀ extra : List Nat, (cNat 999844 (R35ACS_3721 ++ 44 :: extra)) = some (R35ACA_3721, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999844) R35ACS_3721 44 R35ACA_3721 R35Ahclosed_3721

def R35ACS_3722 : List Nat := [44]
def R35ACA_3722 : (Unit) := (())
theorem R35Ahclosed_3722 : ((sExpectLitM [44] (999844)) (R35ACS_3722 ++ [34])) = some (R35ACA_3722, [34]) := by rfl
theorem hlift_R35A_3722 : ∀ extra : List Nat, ((sExpectLitM [44] (999844)) (R35ACS_3722 ++ 34 :: extra)) = some (R35ACA_3722, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999844)) R35ACS_3722 34 R35ACA_3722 R35Ahclosed_3722

def R35ACS_3723 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_3723 : (Unit) := (())
theorem R35Ahclosed_3723 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999844)) (R35ACS_3723 ++ [58])) = some (R35ACA_3723, [58]) := by rfl
theorem hlift_R35A_3723 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999844)) (R35ACS_3723 ++ 58 :: extra)) = some (R35ACA_3723, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999844)) R35ACS_3723 58 R35ACA_3723 R35Ahclosed_3723

def R35ACS_3724 : List Nat := [58]
def R35ACA_3724 : (Unit) := (())
theorem R35Ahclosed_3724 : ((sExpectLitM [58] (999844)) (R35ACS_3724 ++ [123])) = some (R35ACA_3724, [123]) := by rfl
theorem hlift_R35A_3724 : ∀ extra : List Nat, ((sExpectLitM [58] (999844)) (R35ACS_3724 ++ 123 :: extra)) = some (R35ACA_3724, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999844)) R35ACS_3724 123 R35ACA_3724 R35Ahclosed_3724

def R35ACS_3725 : List Nat := []
def R35ACA_3725 : (Unit) := (())
theorem R35Ahclosed_3725 : ((sSkipWsM (999843)) (R35ACS_3725 ++ [123])) = some (R35ACA_3725, [123]) := by rfl
theorem hlift_R35A_3725 : ∀ extra : List Nat, ((sSkipWsM (999843)) (R35ACS_3725 ++ 123 :: extra)) = some (R35ACA_3725, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999843)) R35ACS_3725 123 R35ACA_3725 R35Ahclosed_3725

def R35ACS_3726 : List Nat := [123]
def R35ACA_3726 : (Unit) := (())
theorem R35Ahclosed_3726 : ((sExpectLitM [123] (999843)) (R35ACS_3726 ++ [34])) = some (R35ACA_3726, [34]) := by rfl
theorem hlift_R35A_3726 : ∀ extra : List Nat, ((sExpectLitM [123] (999843)) (R35ACS_3726 ++ 34 :: extra)) = some (R35ACA_3726, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999843)) R35ACS_3726 34 R35ACA_3726 R35Ahclosed_3726

def R35ACS_3727 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_3727 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_3727 : (cStrBytes 999843 (R35ACS_3727 ++ [58])) = some (R35ACA_3727, [58]) := by rfl
theorem hlift_R35A_3727 : ∀ extra : List Nat, (cStrBytes 999843 (R35ACS_3727 ++ 58 :: extra)) = some (R35ACA_3727, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999843) R35ACS_3727 58 R35ACA_3727 R35Ahclosed_3727

end MirAlloc
