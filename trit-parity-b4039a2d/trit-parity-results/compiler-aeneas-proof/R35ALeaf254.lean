import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4064 : List Nat := [44]
def R35ACA_4064 : (Unit) := (())
theorem R35Ahclosed_4064 : ((sExpectLitM [44] (999999)) (R35ACS_4064 ++ [34])) = some (R35ACA_4064, [34]) := by rfl
theorem hlift_R35A_4064 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4064 ++ 34 :: extra)) = some (R35ACA_4064, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4064 34 R35ACA_4064 R35Ahclosed_4064

def R35ACS_4065 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_4065 : (Unit) := (())
theorem R35Ahclosed_4065 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_4065 ++ [58])) = some (R35ACA_4065, [58]) := by rfl
theorem hlift_R35A_4065 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_4065 ++ 58 :: extra)) = some (R35ACA_4065, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_4065 58 R35ACA_4065 R35Ahclosed_4065

def R35ACS_4066 : List Nat := [58]
def R35ACA_4066 : (Unit) := (())
theorem R35Ahclosed_4066 : ((sExpectLitM [58] (999999)) (R35ACS_4066 ++ [51])) = some (R35ACA_4066, [51]) := by rfl
theorem hlift_R35A_4066 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4066 ++ 51 :: extra)) = some (R35ACA_4066, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4066 51 R35ACA_4066 R35Ahclosed_4066

def R35ACS_4067 : List Nat := [51]
def R35ACA_4067 : (Unit) := (())
theorem R35Ahclosed_4067 : (cSkipVal 999999 (R35ACS_4067 ++ [44])) = some (R35ACA_4067, [44]) := by rfl
theorem hlift_R35A_4067 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4067 ++ 44 :: extra)) = some (R35ACA_4067, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4067 44 R35ACA_4067 R35Ahclosed_4067

def R35ACS_4068 : List Nat := [44]
def R35ACA_4068 : (Unit) := (())
theorem R35Ahclosed_4068 : ((sExpectLitM [44] (999999)) (R35ACS_4068 ++ [34])) = some (R35ACA_4068, [34]) := by rfl
theorem hlift_R35A_4068 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4068 ++ 34 :: extra)) = some (R35ACA_4068, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4068 34 R35ACA_4068 R35Ahclosed_4068

def R35ACS_4069 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_4069 : (Unit) := (())
theorem R35Ahclosed_4069 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4069 ++ [58])) = some (R35ACA_4069, [58]) := by rfl
theorem hlift_R35A_4069 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4069 ++ 58 :: extra)) = some (R35ACA_4069, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_4069 58 R35ACA_4069 R35Ahclosed_4069

def R35ACS_4070 : List Nat := [58]
def R35ACA_4070 : (Unit) := (())
theorem R35Ahclosed_4070 : ((sExpectLitM [58] (999999)) (R35ACS_4070 ++ [123])) = some (R35ACA_4070, [123]) := by rfl
theorem hlift_R35A_4070 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4070 ++ 123 :: extra)) = some (R35ACA_4070, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4070 123 R35ACA_4070 R35Ahclosed_4070

def R35ACS_4071 : List Nat := [123]
def R35ACA_4071 : (Unit) := (())
theorem R35Ahclosed_4071 : ((sExpectLitM [123] (999999)) (R35ACS_4071 ++ [34])) = some (R35ACA_4071, [34]) := by rfl
theorem hlift_R35A_4071 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_4071 ++ 34 :: extra)) = some (R35ACA_4071, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_4071 34 R35ACA_4071 R35Ahclosed_4071

def R35ACS_4072 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_4072 : (Unit) := (())
theorem R35Ahclosed_4072 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_4072 ++ [58])) = some (R35ACA_4072, [58]) := by rfl
theorem hlift_R35A_4072 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_4072 ++ 58 :: extra)) = some (R35ACA_4072, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_4072 58 R35ACA_4072 R35Ahclosed_4072

def R35ACS_4073 : List Nat := [58]
def R35ACA_4073 : (Unit) := (())
theorem R35Ahclosed_4073 : ((sExpectLitM [58] (999999)) (R35ACS_4073 ++ [50])) = some (R35ACA_4073, [50]) := by rfl
theorem hlift_R35A_4073 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4073 ++ 50 :: extra)) = some (R35ACA_4073, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4073 50 R35ACA_4073 R35Ahclosed_4073

def R35ACS_4074 : List Nat := [50]
def R35ACA_4074 : (Nat) := (2)
theorem R35Ahclosed_4074 : (cNat 999999 (R35ACS_4074 ++ [44])) = some (R35ACA_4074, [44]) := by rfl
theorem hlift_R35A_4074 : ∀ extra : List Nat, (cNat 999999 (R35ACS_4074 ++ 44 :: extra)) = some (R35ACA_4074, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999999) R35ACS_4074 44 R35ACA_4074 R35Ahclosed_4074

def R35ACS_4075 : List Nat := [44]
def R35ACA_4075 : (Unit) := (())
theorem R35Ahclosed_4075 : ((sExpectLitM [44] (999999)) (R35ACS_4075 ++ [34])) = some (R35ACA_4075, [34]) := by rfl
theorem hlift_R35A_4075 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4075 ++ 34 :: extra)) = some (R35ACA_4075, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4075 34 R35ACA_4075 R35Ahclosed_4075

def R35ACS_4076 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_4076 : (Unit) := (())
theorem R35Ahclosed_4076 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4076 ++ [58])) = some (R35ACA_4076, [58]) := by rfl
theorem hlift_R35A_4076 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4076 ++ 58 :: extra)) = some (R35ACA_4076, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_4076 58 R35ACA_4076 R35Ahclosed_4076

def R35ACS_4077 : List Nat := [58]
def R35ACA_4077 : (Unit) := (())
theorem R35Ahclosed_4077 : ((sExpectLitM [58] (999999)) (R35ACS_4077 ++ [91])) = some (R35ACA_4077, [91]) := by rfl
theorem hlift_R35A_4077 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4077 ++ 91 :: extra)) = some (R35ACA_4077, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4077 91 R35ACA_4077 R35Ahclosed_4077

def R35ACS_4078 : List Nat := []
def R35ACA_4078 : (Unit) := (())
theorem R35Ahclosed_4078 : ((sSkipWsM (999998)) (R35ACS_4078 ++ [91])) = some (R35ACA_4078, [91]) := by rfl
theorem hlift_R35A_4078 : ∀ extra : List Nat, ((sSkipWsM (999998)) (R35ACS_4078 ++ 91 :: extra)) = some (R35ACA_4078, 91 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999998)) R35ACS_4078 91 R35ACA_4078 R35Ahclosed_4078

def R35ACS_4079 : List Nat := []
def R35ACA_4079 : (Unit) := (())
theorem R35Ahclosed_4079 : ((sSkipWsM (999997)) (R35ACS_4079 ++ [123])) = some (R35ACA_4079, [123]) := by rfl
theorem hlift_R35A_4079 : ∀ extra : List Nat, ((sSkipWsM (999997)) (R35ACS_4079 ++ 123 :: extra)) = some (R35ACA_4079, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999997)) R35ACS_4079 123 R35ACA_4079 R35Ahclosed_4079

end MirAlloc
