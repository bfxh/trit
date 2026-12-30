import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3216 : List Nat := [44]
def R35ACA_3216 : (Unit) := (())
theorem R35Ahclosed_3216 : ((sExpectLitM [44] (999864)) (R35ACS_3216 ++ [34])) = some (R35ACA_3216, [34]) := by rfl
theorem hlift_R35A_3216 : ∀ extra : List Nat, ((sExpectLitM [44] (999864)) (R35ACS_3216 ++ 34 :: extra)) = some (R35ACA_3216, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999864)) R35ACS_3216 34 R35ACA_3216 R35Ahclosed_3216

def R35ACS_3217 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_3217 : (Unit) := (())
theorem R35Ahclosed_3217 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999864)) (R35ACS_3217 ++ [58])) = some (R35ACA_3217, [58]) := by rfl
theorem hlift_R35A_3217 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999864)) (R35ACS_3217 ++ 58 :: extra)) = some (R35ACA_3217, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999864)) R35ACS_3217 58 R35ACA_3217 R35Ahclosed_3217

def R35ACS_3218 : List Nat := [58]
def R35ACA_3218 : (Unit) := (())
theorem R35Ahclosed_3218 : ((sExpectLitM [58] (999864)) (R35ACS_3218 ++ [110])) = some (R35ACA_3218, [110]) := by rfl
theorem hlift_R35A_3218 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_3218 ++ 110 :: extra)) = some (R35ACA_3218, 110 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_3218 110 R35ACA_3218 R35Ahclosed_3218

def R35ACS_3219 : List Nat := [110, 117, 108, 108]
def R35ACA_3219 : (Unit) := (())
theorem R35Ahclosed_3219 : ((sExpectLitM [110, 117, 108, 108] (999864)) (R35ACS_3219 ++ [125])) = some (R35ACA_3219, [125]) := by rfl
theorem hlift_R35A_3219 : ∀ extra : List Nat, ((sExpectLitM [110, 117, 108, 108] (999864)) (R35ACS_3219 ++ 125 :: extra)) = some (R35ACA_3219, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [110, 117, 108, 108] (999864)) R35ACS_3219 125 R35ACA_3219 R35Ahclosed_3219

def R35ACS_3220 : List Nat := [125]
def R35ACA_3220 : (Unit) := (())
theorem R35Ahclosed_3220 : ((sExpectLitM [125] (999864)) (R35ACS_3220 ++ [44])) = some (R35ACA_3220, [44]) := by rfl
theorem hlift_R35A_3220 : ∀ extra : List Nat, ((sExpectLitM [125] (999864)) (R35ACS_3220 ++ 44 :: extra)) = some (R35ACA_3220, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999864)) R35ACS_3220 44 R35ACA_3220 R35Ahclosed_3220

def R35ACS_3221 : List Nat := [44]
def R35ACA_3221 : (Unit) := (())
theorem R35Ahclosed_3221 : ((sExpectLitM [44] (999864)) (R35ACS_3221 ++ [34])) = some (R35ACA_3221, [34]) := by rfl
theorem hlift_R35A_3221 : ∀ extra : List Nat, ((sExpectLitM [44] (999864)) (R35ACS_3221 ++ 34 :: extra)) = some (R35ACA_3221, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999864)) R35ACS_3221 34 R35ACA_3221 R35Ahclosed_3221

def R35ACS_3222 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_3222 : (Unit) := (())
theorem R35Ahclosed_3222 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) (R35ACS_3222 ++ [58])) = some (R35ACA_3222, [58]) := by rfl
theorem hlift_R35A_3222 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) (R35ACS_3222 ++ 58 :: extra)) = some (R35ACA_3222, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) R35ACS_3222 58 R35ACA_3222 R35Ahclosed_3222

def R35ACS_3223 : List Nat := [58]
def R35ACA_3223 : (Unit) := (())
theorem R35Ahclosed_3223 : ((sExpectLitM [58] (999864)) (R35ACS_3223 ++ [91])) = some (R35ACA_3223, [91]) := by rfl
theorem hlift_R35A_3223 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_3223 ++ 91 :: extra)) = some (R35ACA_3223, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_3223 91 R35ACA_3223 R35Ahclosed_3223

def R35ACS_3224 : List Nat := [91]
def R35ACA_3224 : (Unit) := (())
theorem R35Ahclosed_3224 : ((sExpectLitM [91] (999864)) (R35ACS_3224 ++ [123])) = some (R35ACA_3224, [123]) := by rfl
theorem hlift_R35A_3224 : ∀ extra : List Nat, ((sExpectLitM [91] (999864)) (R35ACS_3224 ++ 123 :: extra)) = some (R35ACA_3224, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999864)) R35ACS_3224 123 R35ACA_3224 R35Ahclosed_3224

def R35ACS_3225 : List Nat := []
def R35ACA_3225 : (Unit) := (())
theorem R35Ahclosed_3225 : (sSkipWsM 999863 (R35ACS_3225 ++ [123])) = some (R35ACA_3225, [123]) := by rfl
theorem hlift_R35A_3225 : ∀ extra : List Nat, (sSkipWsM 999863 (R35ACS_3225 ++ 123 :: extra)) = some (R35ACA_3225, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999863) R35ACS_3225 123 R35ACA_3225 R35Ahclosed_3225

def R35ACS_3226 : List Nat := [123]
def R35ACA_3226 : (Unit) := (())
theorem R35Ahclosed_3226 : ((sExpectLitM [123] (999862)) (R35ACS_3226 ++ [34])) = some (R35ACA_3226, [34]) := by rfl
theorem hlift_R35A_3226 : ∀ extra : List Nat, ((sExpectLitM [123] (999862)) (R35ACS_3226 ++ 34 :: extra)) = some (R35ACA_3226, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999862)) R35ACS_3226 34 R35ACA_3226 R35Ahclosed_3226

def R35ACS_3227 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_3227 : (Unit) := (())
theorem R35Ahclosed_3227 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999862)) (R35ACS_3227 ++ [58])) = some (R35ACA_3227, [58]) := by rfl
theorem hlift_R35A_3227 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999862)) (R35ACS_3227 ++ 58 :: extra)) = some (R35ACA_3227, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999862)) R35ACS_3227 58 R35ACA_3227 R35Ahclosed_3227

def R35ACS_3228 : List Nat := [58]
def R35ACA_3228 : (Unit) := (())
theorem R35Ahclosed_3228 : ((sExpectLitM [58] (999862)) (R35ACS_3228 ++ [123])) = some (R35ACA_3228, [123]) := by rfl
theorem hlift_R35A_3228 : ∀ extra : List Nat, ((sExpectLitM [58] (999862)) (R35ACS_3228 ++ 123 :: extra)) = some (R35ACA_3228, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999862)) R35ACS_3228 123 R35ACA_3228 R35Ahclosed_3228

def R35ACS_3229 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 56, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 51, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_3229 : (Unit) := (())
theorem R35Ahclosed_3229 : (cSkipVal 999862 (R35ACS_3229 ++ [44])) = some (R35ACA_3229, [44]) := by rfl
theorem hlift_R35A_3229 : ∀ extra : List Nat, (cSkipVal 999862 (R35ACS_3229 ++ 44 :: extra)) = some (R35ACA_3229, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999862) R35ACS_3229 44 R35ACA_3229 R35Ahclosed_3229

def R35ACS_3230 : List Nat := [44]
def R35ACA_3230 : (Unit) := (())
theorem R35Ahclosed_3230 : ((sExpectLitM [44] (999862)) (R35ACS_3230 ++ [34])) = some (R35ACA_3230, [34]) := by rfl
theorem hlift_R35A_3230 : ∀ extra : List Nat, ((sExpectLitM [44] (999862)) (R35ACS_3230 ++ 34 :: extra)) = some (R35ACA_3230, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999862)) R35ACS_3230 34 R35ACA_3230 R35Ahclosed_3230

def R35ACS_3231 : List Nat := [34, 105, 100, 34]
def R35ACA_3231 : (Unit) := (())
theorem R35Ahclosed_3231 : ((sExpectLitM [34, 105, 100, 34] (999862)) (R35ACS_3231 ++ [58])) = some (R35ACA_3231, [58]) := by rfl
theorem hlift_R35A_3231 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999862)) (R35ACS_3231 ++ 58 :: extra)) = some (R35ACA_3231, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999862)) R35ACS_3231 58 R35ACA_3231 R35Ahclosed_3231

end MirAlloc
