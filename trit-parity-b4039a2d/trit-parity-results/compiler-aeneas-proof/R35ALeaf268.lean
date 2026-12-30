import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4288 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_4288 : (Unit) := (())
theorem R35Ahclosed_4288 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_4288 ++ [58])) = some (R35ACA_4288, [58]) := by rfl
theorem hlift_R35A_4288 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_4288 ++ 58 :: extra)) = some (R35ACA_4288, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_4288 58 R35ACA_4288 R35Ahclosed_4288

def R35ACS_4289 : List Nat := [58]
def R35ACA_4289 : (Unit) := (())
theorem R35Ahclosed_4289 : ((sExpectLitM [58] (999999)) (R35ACS_4289 ++ [91])) = some (R35ACA_4289, [91]) := by rfl
theorem hlift_R35A_4289 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4289 ++ 91 :: extra)) = some (R35ACA_4289, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4289 91 R35ACA_4289 R35Ahclosed_4289

def R35ACS_4290 : List Nat := [91, 93]
def R35ACA_4290 : (Unit) := (())
theorem R35Ahclosed_4290 : (cSkipVal 999999 (R35ACS_4290 ++ [125])) = some (R35ACA_4290, [125]) := by rfl
theorem hlift_R35A_4290 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4290 ++ 125 :: extra)) = some (R35ACA_4290, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4290 125 R35ACA_4290 R35Ahclosed_4290

def R35ACS_4291 : List Nat := [125]
def R35ACA_4291 : (Unit) := (())
theorem R35Ahclosed_4291 : ((sExpectLitM [125] (999999)) (R35ACS_4291 ++ [125])) = some (R35ACA_4291, [125]) := by rfl
theorem hlift_R35A_4291 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_4291 ++ 125 :: extra)) = some (R35ACA_4291, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_4291 125 R35ACA_4291 R35Ahclosed_4291

def R35ACS_4292 : List Nat := [123]
def R35ACA_4292 : (Unit) := (())
theorem R35Ahclosed_4292 : ((sExpectLitM [123] (999999)) (R35ACS_4292 ++ [34])) = some (R35ACA_4292, [34]) := by rfl
theorem hlift_R35A_4292 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_4292 ++ 34 :: extra)) = some (R35ACA_4292, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_4292 34 R35ACA_4292 R35Ahclosed_4292

def R35ACS_4293 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4293 : (Unit) := (())
theorem R35Ahclosed_4293 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_4293 ++ [58])) = some (R35ACA_4293, [58]) := by rfl
theorem hlift_R35A_4293 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_4293 ++ 58 :: extra)) = some (R35ACA_4293, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_4293 58 R35ACA_4293 R35Ahclosed_4293

def R35ACS_4294 : List Nat := [58]
def R35ACA_4294 : (Unit) := (())
theorem R35Ahclosed_4294 : ((sExpectLitM [58] (999999)) (R35ACS_4294 ++ [123])) = some (R35ACA_4294, [123]) := by rfl
theorem hlift_R35A_4294 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4294 ++ 123 :: extra)) = some (R35ACA_4294, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4294 123 R35ACA_4294 R35Ahclosed_4294

def R35ACS_4295 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 55, 44, 34, 99, 111, 108, 34, 58, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 50, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4295 : (Unit) := (())
theorem R35Ahclosed_4295 : (cSkipVal 999999 (R35ACS_4295 ++ [44])) = some (R35ACA_4295, [44]) := by rfl
theorem hlift_R35A_4295 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4295 ++ 44 :: extra)) = some (R35ACA_4295, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4295 44 R35ACA_4295 R35Ahclosed_4295

def R35ACS_4296 : List Nat := [44]
def R35ACA_4296 : (Unit) := (())
theorem R35Ahclosed_4296 : ((sExpectLitM [44] (999999)) (R35ACS_4296 ++ [34])) = some (R35ACA_4296, [34]) := by rfl
theorem hlift_R35A_4296 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4296 ++ 34 :: extra)) = some (R35ACA_4296, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4296 34 R35ACA_4296 R35Ahclosed_4296

def R35ACS_4297 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_4297 : (Unit) := (())
theorem R35Ahclosed_4297 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_4297 ++ [58])) = some (R35ACA_4297, [58]) := by rfl
theorem hlift_R35A_4297 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_4297 ++ 58 :: extra)) = some (R35ACA_4297, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_4297 58 R35ACA_4297 R35Ahclosed_4297

def R35ACS_4298 : List Nat := [58]
def R35ACA_4298 : (Unit) := (())
theorem R35Ahclosed_4298 : ((sExpectLitM [58] (999999)) (R35ACS_4298 ++ [48])) = some (R35ACA_4298, [48]) := by rfl
theorem hlift_R35A_4298 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4298 ++ 48 :: extra)) = some (R35ACA_4298, 48 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4298 48 R35ACA_4298 R35Ahclosed_4298

def R35ACS_4299 : List Nat := [48]
def R35ACA_4299 : (Unit) := (())
theorem R35Ahclosed_4299 : (cSkipVal 999999 (R35ACS_4299 ++ [44])) = some (R35ACA_4299, [44]) := by rfl
theorem hlift_R35A_4299 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4299 ++ 44 :: extra)) = some (R35ACA_4299, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4299 44 R35ACA_4299 R35Ahclosed_4299

def R35ACS_4300 : List Nat := [44]
def R35ACA_4300 : (Unit) := (())
theorem R35Ahclosed_4300 : ((sExpectLitM [44] (999999)) (R35ACS_4300 ++ [34])) = some (R35ACA_4300, [34]) := by rfl
theorem hlift_R35A_4300 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4300 ++ 34 :: extra)) = some (R35ACA_4300, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4300 34 R35ACA_4300 R35Ahclosed_4300

def R35ACS_4301 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_4301 : (Unit) := (())
theorem R35Ahclosed_4301 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4301 ++ [58])) = some (R35ACA_4301, [58]) := by rfl
theorem hlift_R35A_4301 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4301 ++ 58 :: extra)) = some (R35ACA_4301, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_4301 58 R35ACA_4301 R35Ahclosed_4301

def R35ACS_4302 : List Nat := [58]
def R35ACA_4302 : (Unit) := (())
theorem R35Ahclosed_4302 : ((sExpectLitM [58] (999999)) (R35ACS_4302 ++ [123])) = some (R35ACA_4302, [123]) := by rfl
theorem hlift_R35A_4302 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4302 ++ 123 :: extra)) = some (R35ACA_4302, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4302 123 R35ACA_4302 R35Ahclosed_4302

def R35ACS_4303 : List Nat := [123]
def R35ACA_4303 : (Unit) := (())
theorem R35Ahclosed_4303 : ((sExpectLitM [123] (999999)) (R35ACS_4303 ++ [34])) = some (R35ACA_4303, [34]) := by rfl
theorem hlift_R35A_4303 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_4303 ++ 34 :: extra)) = some (R35ACA_4303, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_4303 34 R35ACA_4303 R35Ahclosed_4303

end MirAlloc
