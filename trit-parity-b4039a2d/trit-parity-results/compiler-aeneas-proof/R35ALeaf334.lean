import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5344 : List Nat := [58]
def R35ACA_5344 : (Unit) := (())
theorem R35Ahclosed_5344 : ((sExpectLitM [58] (999999)) (R35ACS_5344 ++ [91])) = some (R35ACA_5344, [91]) := by rfl
theorem hlift_R35A_5344 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5344 ++ 91 :: extra)) = some (R35ACA_5344, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5344 91 R35ACA_5344 R35Ahclosed_5344

def R35ACS_5345 : List Nat := [91, 93]
def R35ACA_5345 : (Unit) := (())
theorem R35Ahclosed_5345 : (cSkipVal 999999 (R35ACS_5345 ++ [125])) = some (R35ACA_5345, [125]) := by rfl
theorem hlift_R35A_5345 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5345 ++ 125 :: extra)) = some (R35ACA_5345, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5345 125 R35ACA_5345 R35Ahclosed_5345

def R35ACS_5346 : List Nat := [125]
def R35ACA_5346 : (Unit) := (())
theorem R35Ahclosed_5346 : ((sExpectLitM [125] (999999)) (R35ACS_5346 ++ [125])) = some (R35ACA_5346, [125]) := by rfl
theorem hlift_R35A_5346 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_5346 ++ 125 :: extra)) = some (R35ACA_5346, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_5346 125 R35ACA_5346 R35Ahclosed_5346

def R35ACS_5347 : List Nat := [123]
def R35ACA_5347 : (Unit) := (())
theorem R35Ahclosed_5347 : ((sExpectLitM [123] (999999)) (R35ACS_5347 ++ [34])) = some (R35ACA_5347, [34]) := by rfl
theorem hlift_R35A_5347 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5347 ++ 34 :: extra)) = some (R35ACA_5347, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5347 34 R35ACA_5347 R35Ahclosed_5347

def R35ACS_5348 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_5348 : (Unit) := (())
theorem R35Ahclosed_5348 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5348 ++ [58])) = some (R35ACA_5348, [58]) := by rfl
theorem hlift_R35A_5348 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5348 ++ 58 :: extra)) = some (R35ACA_5348, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_5348 58 R35ACA_5348 R35Ahclosed_5348

def R35ACS_5349 : List Nat := [58]
def R35ACA_5349 : (Unit) := (())
theorem R35Ahclosed_5349 : ((sExpectLitM [58] (999999)) (R35ACS_5349 ++ [123])) = some (R35ACA_5349, [123]) := by rfl
theorem hlift_R35A_5349 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5349 ++ 123 :: extra)) = some (R35ACA_5349, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5349 123 R35ACA_5349 R35Ahclosed_5349

def R35ACS_5350 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 53, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_5350 : (Unit) := (())
theorem R35Ahclosed_5350 : (cSkipVal 999999 (R35ACS_5350 ++ [44])) = some (R35ACA_5350, [44]) := by rfl
theorem hlift_R35A_5350 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5350 ++ 44 :: extra)) = some (R35ACA_5350, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5350 44 R35ACA_5350 R35Ahclosed_5350

def R35ACS_5351 : List Nat := [44]
def R35ACA_5351 : (Unit) := (())
theorem R35Ahclosed_5351 : ((sExpectLitM [44] (999999)) (R35ACS_5351 ++ [34])) = some (R35ACA_5351, [34]) := by rfl
theorem hlift_R35A_5351 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5351 ++ 34 :: extra)) = some (R35ACA_5351, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5351 34 R35ACA_5351 R35Ahclosed_5351

def R35ACS_5352 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_5352 : (Unit) := (())
theorem R35Ahclosed_5352 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5352 ++ [58])) = some (R35ACA_5352, [58]) := by rfl
theorem hlift_R35A_5352 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5352 ++ 58 :: extra)) = some (R35ACA_5352, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_5352 58 R35ACA_5352 R35Ahclosed_5352

def R35ACS_5353 : List Nat := [58]
def R35ACA_5353 : (Unit) := (())
theorem R35Ahclosed_5353 : ((sExpectLitM [58] (999999)) (R35ACS_5353 ++ [49])) = some (R35ACA_5353, [49]) := by rfl
theorem hlift_R35A_5353 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5353 ++ 49 :: extra)) = some (R35ACA_5353, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5353 49 R35ACA_5353 R35Ahclosed_5353

def R35ACS_5354 : List Nat := [49, 53]
def R35ACA_5354 : (Unit) := (())
theorem R35Ahclosed_5354 : (cSkipVal 999999 (R35ACS_5354 ++ [44])) = some (R35ACA_5354, [44]) := by rfl
theorem hlift_R35A_5354 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5354 ++ 44 :: extra)) = some (R35ACA_5354, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5354 44 R35ACA_5354 R35Ahclosed_5354

def R35ACS_5355 : List Nat := [44]
def R35ACA_5355 : (Unit) := (())
theorem R35Ahclosed_5355 : ((sExpectLitM [44] (999999)) (R35ACS_5355 ++ [34])) = some (R35ACA_5355, [34]) := by rfl
theorem hlift_R35A_5355 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5355 ++ 34 :: extra)) = some (R35ACA_5355, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5355 34 R35ACA_5355 R35Ahclosed_5355

def R35ACS_5356 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_5356 : (Unit) := (())
theorem R35Ahclosed_5356 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5356 ++ [58])) = some (R35ACA_5356, [58]) := by rfl
theorem hlift_R35A_5356 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5356 ++ 58 :: extra)) = some (R35ACA_5356, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_5356 58 R35ACA_5356 R35Ahclosed_5356

def R35ACS_5357 : List Nat := [58]
def R35ACA_5357 : (Unit) := (())
theorem R35Ahclosed_5357 : ((sExpectLitM [58] (999999)) (R35ACS_5357 ++ [123])) = some (R35ACA_5357, [123]) := by rfl
theorem hlift_R35A_5357 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5357 ++ 123 :: extra)) = some (R35ACA_5357, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5357 123 R35ACA_5357 R35Ahclosed_5357

def R35ACS_5358 : List Nat := [123]
def R35ACA_5358 : (Unit) := (())
theorem R35Ahclosed_5358 : ((sExpectLitM [123] (999999)) (R35ACS_5358 ++ [34])) = some (R35ACA_5358, [34]) := by rfl
theorem hlift_R35A_5358 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5358 ++ 34 :: extra)) = some (R35ACA_5358, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5358 34 R35ACA_5358 R35Ahclosed_5358

def R35ACS_5359 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_5359 : (Unit) := (())
theorem R35Ahclosed_5359 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5359 ++ [58])) = some (R35ACA_5359, [58]) := by rfl
theorem hlift_R35A_5359 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5359 ++ 58 :: extra)) = some (R35ACA_5359, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_5359 58 R35ACA_5359 R35Ahclosed_5359

end MirAlloc
