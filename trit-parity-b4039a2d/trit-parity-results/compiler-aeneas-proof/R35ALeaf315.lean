import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5040 : List Nat := [125]
def R35ACA_5040 : (Unit) := (())
theorem R35Ahclosed_5040 : ((sExpectLitM [125] (999999)) (R35ACS_5040 ++ [125])) = some (R35ACA_5040, [125]) := by rfl
theorem hlift_R35A_5040 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_5040 ++ 125 :: extra)) = some (R35ACA_5040, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_5040 125 R35ACA_5040 R35Ahclosed_5040

def R35ACS_5041 : List Nat := [123]
def R35ACA_5041 : (Unit) := (())
theorem R35Ahclosed_5041 : ((sExpectLitM [123] (999999)) (R35ACS_5041 ++ [34])) = some (R35ACA_5041, [34]) := by rfl
theorem hlift_R35A_5041 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5041 ++ 34 :: extra)) = some (R35ACA_5041, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5041 34 R35ACA_5041 R35Ahclosed_5041

def R35ACS_5042 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_5042 : (Unit) := (())
theorem R35Ahclosed_5042 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5042 ++ [58])) = some (R35ACA_5042, [58]) := by rfl
theorem hlift_R35A_5042 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5042 ++ 58 :: extra)) = some (R35ACA_5042, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_5042 58 R35ACA_5042 R35Ahclosed_5042

def R35ACS_5043 : List Nat := [58]
def R35ACA_5043 : (Unit) := (())
theorem R35Ahclosed_5043 : ((sExpectLitM [58] (999999)) (R35ACS_5043 ++ [123])) = some (R35ACA_5043, [123]) := by rfl
theorem hlift_R35A_5043 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5043 ++ 123 :: extra)) = some (R35ACA_5043, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5043 123 R35ACA_5043 R35Ahclosed_5043

def R35ACS_5044 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 53, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_5044 : (Unit) := (())
theorem R35Ahclosed_5044 : (cSkipVal 999999 (R35ACS_5044 ++ [44])) = some (R35ACA_5044, [44]) := by rfl
theorem hlift_R35A_5044 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5044 ++ 44 :: extra)) = some (R35ACA_5044, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5044 44 R35ACA_5044 R35Ahclosed_5044

def R35ACS_5045 : List Nat := [44]
def R35ACA_5045 : (Unit) := (())
theorem R35Ahclosed_5045 : ((sExpectLitM [44] (999999)) (R35ACS_5045 ++ [34])) = some (R35ACA_5045, [34]) := by rfl
theorem hlift_R35A_5045 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5045 ++ 34 :: extra)) = some (R35ACA_5045, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5045 34 R35ACA_5045 R35Ahclosed_5045

def R35ACS_5046 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_5046 : (Unit) := (())
theorem R35Ahclosed_5046 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5046 ++ [58])) = some (R35ACA_5046, [58]) := by rfl
theorem hlift_R35A_5046 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5046 ++ 58 :: extra)) = some (R35ACA_5046, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_5046 58 R35ACA_5046 R35Ahclosed_5046

def R35ACS_5047 : List Nat := [58]
def R35ACA_5047 : (Unit) := (())
theorem R35Ahclosed_5047 : ((sExpectLitM [58] (999999)) (R35ACS_5047 ++ [49])) = some (R35ACA_5047, [49]) := by rfl
theorem hlift_R35A_5047 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5047 ++ 49 :: extra)) = some (R35ACA_5047, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5047 49 R35ACA_5047 R35Ahclosed_5047

def R35ACS_5048 : List Nat := [49, 53]
def R35ACA_5048 : (Unit) := (())
theorem R35Ahclosed_5048 : (cSkipVal 999999 (R35ACS_5048 ++ [44])) = some (R35ACA_5048, [44]) := by rfl
theorem hlift_R35A_5048 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5048 ++ 44 :: extra)) = some (R35ACA_5048, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5048 44 R35ACA_5048 R35Ahclosed_5048

def R35ACS_5049 : List Nat := [44]
def R35ACA_5049 : (Unit) := (())
theorem R35Ahclosed_5049 : ((sExpectLitM [44] (999999)) (R35ACS_5049 ++ [34])) = some (R35ACA_5049, [34]) := by rfl
theorem hlift_R35A_5049 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5049 ++ 34 :: extra)) = some (R35ACA_5049, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5049 34 R35ACA_5049 R35Ahclosed_5049

def R35ACS_5050 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_5050 : (Unit) := (())
theorem R35Ahclosed_5050 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5050 ++ [58])) = some (R35ACA_5050, [58]) := by rfl
theorem hlift_R35A_5050 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5050 ++ 58 :: extra)) = some (R35ACA_5050, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_5050 58 R35ACA_5050 R35Ahclosed_5050

def R35ACS_5051 : List Nat := [58]
def R35ACA_5051 : (Unit) := (())
theorem R35Ahclosed_5051 : ((sExpectLitM [58] (999999)) (R35ACS_5051 ++ [123])) = some (R35ACA_5051, [123]) := by rfl
theorem hlift_R35A_5051 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5051 ++ 123 :: extra)) = some (R35ACA_5051, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5051 123 R35ACA_5051 R35Ahclosed_5051

def R35ACS_5052 : List Nat := [123]
def R35ACA_5052 : (Unit) := (())
theorem R35Ahclosed_5052 : ((sExpectLitM [123] (999999)) (R35ACS_5052 ++ [34])) = some (R35ACA_5052, [34]) := by rfl
theorem hlift_R35A_5052 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5052 ++ 34 :: extra)) = some (R35ACA_5052, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5052 34 R35ACA_5052 R35Ahclosed_5052

def R35ACS_5053 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_5053 : (Unit) := (())
theorem R35Ahclosed_5053 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5053 ++ [58])) = some (R35ACA_5053, [58]) := by rfl
theorem hlift_R35A_5053 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5053 ++ 58 :: extra)) = some (R35ACA_5053, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_5053 58 R35ACA_5053 R35Ahclosed_5053

def R35ACS_5054 : List Nat := [58]
def R35ACA_5054 : (Unit) := (())
theorem R35Ahclosed_5054 : ((sExpectLitM [58] (999999)) (R35ACS_5054 ++ [50])) = some (R35ACA_5054, [50]) := by rfl
theorem hlift_R35A_5054 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5054 ++ 50 :: extra)) = some (R35ACA_5054, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5054 50 R35ACA_5054 R35Ahclosed_5054

def R35ACS_5055 : List Nat := [50]
def R35ACA_5055 : (Nat) := (2)
theorem R35Ahclosed_5055 : (cNat 999999 (R35ACS_5055 ++ [44])) = some (R35ACA_5055, [44]) := by rfl
theorem hlift_R35A_5055 : ∀ extra : List Nat, (cNat 999999 (R35ACS_5055 ++ 44 :: extra)) = some (R35ACA_5055, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999999) R35ACS_5055 44 R35ACA_5055 R35Ahclosed_5055

end MirAlloc
