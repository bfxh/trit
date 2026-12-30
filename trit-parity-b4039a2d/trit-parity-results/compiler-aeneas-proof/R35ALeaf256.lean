import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4096 : List Nat := [44]
def R35ACA_4096 : (Unit) := (())
theorem R35Ahclosed_4096 : ((sExpectLitM [44] (999999)) (R35ACS_4096 ++ [34])) = some (R35ACA_4096, [34]) := by rfl
theorem hlift_R35A_4096 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4096 ++ 34 :: extra)) = some (R35ACA_4096, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4096 34 R35ACA_4096 R35Ahclosed_4096

def R35ACS_4097 : List Nat := [34, 98, 111, 100, 121, 34]
def R35ACA_4097 : (Unit) := (())
theorem R35Ahclosed_4097 : ((sExpectLitM [34, 98, 111, 100, 121, 34] (999999)) (R35ACS_4097 ++ [58])) = some (R35ACA_4097, [58]) := by rfl
theorem hlift_R35A_4097 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 100, 121, 34] (999999)) (R35ACS_4097 ++ 58 :: extra)) = some (R35ACA_4097, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 100, 121, 34] (999999)) R35ACS_4097 58 R35ACA_4097 R35Ahclosed_4097

def R35ACS_4098 : List Nat := [58]
def R35ACA_4098 : (Unit) := (())
theorem R35Ahclosed_4098 : ((sExpectLitM [58] (999999)) (R35ACS_4098 ++ [123])) = some (R35ACA_4098, [123]) := by rfl
theorem hlift_R35A_4098 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4098 ++ 123 :: extra)) = some (R35ACA_4098, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4098 123 R35ACA_4098 R35Ahclosed_4098

def R35ACS_4099 : List Nat := [123]
def R35ACA_4099 : (Unit) := (())
theorem R35Ahclosed_4099 : ((sExpectLitM [123] (999998)) (R35ACS_4099 ++ [34])) = some (R35ACA_4099, [34]) := by rfl
theorem hlift_R35A_4099 : ∀ extra : List Nat, ((sExpectLitM [123] (999998)) (R35ACS_4099 ++ 34 :: extra)) = some (R35ACA_4099, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999998)) R35ACS_4099 34 R35ACA_4099 R35Ahclosed_4099

def R35ACS_4100 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4100 : (Unit) := (())
theorem R35Ahclosed_4100 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999998)) (R35ACS_4100 ++ [58])) = some (R35ACA_4100, [58]) := by rfl
theorem hlift_R35A_4100 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999998)) (R35ACS_4100 ++ 58 :: extra)) = some (R35ACA_4100, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999998)) R35ACS_4100 58 R35ACA_4100 R35Ahclosed_4100

def R35ACS_4101 : List Nat := [58]
def R35ACA_4101 : (Unit) := (())
theorem R35Ahclosed_4101 : ((sExpectLitM [58] (999998)) (R35ACS_4101 ++ [123])) = some (R35ACA_4101, [123]) := by rfl
theorem hlift_R35A_4101 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_4101 ++ 123 :: extra)) = some (R35ACA_4101, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_4101 123 R35ACA_4101 R35Ahclosed_4101

def R35ACS_4102 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 49, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4102 : (Unit) := (())
theorem R35Ahclosed_4102 : (cSkipVal 999998 (R35ACS_4102 ++ [44])) = some (R35ACA_4102, [44]) := by rfl
theorem hlift_R35A_4102 : ∀ extra : List Nat, (cSkipVal 999998 (R35ACS_4102 ++ 44 :: extra)) = some (R35ACA_4102, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999998) R35ACS_4102 44 R35ACA_4102 R35Ahclosed_4102

def R35ACS_4103 : List Nat := [44]
def R35ACA_4103 : (Unit) := (())
theorem R35Ahclosed_4103 : ((sExpectLitM [44] (999998)) (R35ACS_4103 ++ [34])) = some (R35ACA_4103, [34]) := by rfl
theorem hlift_R35A_4103 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_4103 ++ 34 :: extra)) = some (R35ACA_4103, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_4103 34 R35ACA_4103 R35Ahclosed_4103

def R35ACS_4104 : List Nat := [34, 105, 100, 34]
def R35ACA_4104 : (Unit) := (())
theorem R35Ahclosed_4104 : ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_4104 ++ [58])) = some (R35ACA_4104, [58]) := by rfl
theorem hlift_R35A_4104 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_4104 ++ 58 :: extra)) = some (R35ACA_4104, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999998)) R35ACS_4104 58 R35ACA_4104 R35Ahclosed_4104

def R35ACS_4105 : List Nat := [58]
def R35ACA_4105 : (Unit) := (())
theorem R35Ahclosed_4105 : ((sExpectLitM [58] (999998)) (R35ACS_4105 ++ [51])) = some (R35ACA_4105, [51]) := by rfl
theorem hlift_R35A_4105 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_4105 ++ 51 :: extra)) = some (R35ACA_4105, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_4105 51 R35ACA_4105 R35Ahclosed_4105

def R35ACS_4106 : List Nat := [51, 51, 49]
def R35ACA_4106 : (Nat) := (331)
theorem R35Ahclosed_4106 : (cNat 999998 (R35ACS_4106 ++ [44])) = some (R35ACA_4106, [44]) := by rfl
theorem hlift_R35A_4106 : ∀ extra : List Nat, (cNat 999998 (R35ACS_4106 ++ 44 :: extra)) = some (R35ACA_4106, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999998) R35ACS_4106 44 R35ACA_4106 R35Ahclosed_4106

def R35ACS_4107 : List Nat := [44]
def R35ACA_4107 : (Unit) := (())
theorem R35Ahclosed_4107 : ((sExpectLitM [44] (999998)) (R35ACS_4107 ++ [34])) = some (R35ACA_4107, [34]) := by rfl
theorem hlift_R35A_4107 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_4107 ++ 34 :: extra)) = some (R35ACA_4107, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_4107 34 R35ACA_4107 R35Ahclosed_4107

def R35ACS_4108 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_4108 : (Unit) := (())
theorem R35Ahclosed_4108 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_4108 ++ [58])) = some (R35ACA_4108, [58]) := by rfl
theorem hlift_R35A_4108 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_4108 ++ 58 :: extra)) = some (R35ACA_4108, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) R35ACS_4108 58 R35ACA_4108 R35Ahclosed_4108

def R35ACS_4109 : List Nat := [58]
def R35ACA_4109 : (Unit) := (())
theorem R35Ahclosed_4109 : ((sExpectLitM [58] (999998)) (R35ACS_4109 ++ [91])) = some (R35ACA_4109, [91]) := by rfl
theorem hlift_R35A_4109 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_4109 ++ 91 :: extra)) = some (R35ACA_4109, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_4109 91 R35ACA_4109 R35Ahclosed_4109

def R35ACS_4110 : List Nat := [91]
def R35ACA_4110 : (Unit) := (())
theorem R35Ahclosed_4110 : ((sExpectLitM [91] (999998)) (R35ACS_4110 ++ [123])) = some (R35ACA_4110, [123]) := by rfl
theorem hlift_R35A_4110 : ∀ extra : List Nat, ((sExpectLitM [91] (999998)) (R35ACS_4110 ++ 123 :: extra)) = some (R35ACA_4110, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999998)) R35ACS_4110 123 R35ACA_4110 R35Ahclosed_4110

def R35ACS_4111 : List Nat := []
def R35ACA_4111 : (Unit) := (())
theorem R35Ahclosed_4111 : (sSkipWsM 999997 (R35ACS_4111 ++ [123])) = some (R35ACA_4111, [123]) := by rfl
theorem hlift_R35A_4111 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_4111 ++ 123 :: extra)) = some (R35ACA_4111, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_4111 123 R35ACA_4111 R35Ahclosed_4111

end MirAlloc
