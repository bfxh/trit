import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5376 : List Nat := [125]
def R35ACA_5376 : (Unit) := (())
theorem R35Ahclosed_5376 : ((sExpectLitM [125] (999999)) (R35ACS_5376 ++ [44])) = some (R35ACA_5376, [44]) := by rfl
theorem hlift_R35A_5376 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_5376 ++ 44 :: extra)) = some (R35ACA_5376, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_5376 44 R35ACA_5376 R35Ahclosed_5376

def R35ACS_5377 : List Nat := [44]
def R35ACA_5377 : (Unit) := (())
theorem R35Ahclosed_5377 : ((sExpectLitM [44] (999999)) (R35ACS_5377 ++ [34])) = some (R35ACA_5377, [34]) := by rfl
theorem hlift_R35A_5377 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5377 ++ 34 :: extra)) = some (R35ACA_5377, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5377 34 R35ACA_5377 R35Ahclosed_5377

def R35ACS_5378 : List Nat := [34, 98, 111, 100, 121, 34]
def R35ACA_5378 : (Unit) := (())
theorem R35Ahclosed_5378 : ((sExpectLitM [34, 98, 111, 100, 121, 34] (999999)) (R35ACS_5378 ++ [58])) = some (R35ACA_5378, [58]) := by rfl
theorem hlift_R35A_5378 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 100, 121, 34] (999999)) (R35ACS_5378 ++ 58 :: extra)) = some (R35ACA_5378, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 100, 121, 34] (999999)) R35ACS_5378 58 R35ACA_5378 R35Ahclosed_5378

def R35ACS_5379 : List Nat := [58]
def R35ACA_5379 : (Unit) := (())
theorem R35Ahclosed_5379 : ((sExpectLitM [58] (999999)) (R35ACS_5379 ++ [123])) = some (R35ACA_5379, [123]) := by rfl
theorem hlift_R35A_5379 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5379 ++ 123 :: extra)) = some (R35ACA_5379, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5379 123 R35ACA_5379 R35Ahclosed_5379

def R35ACS_5380 : List Nat := [123]
def R35ACA_5380 : (Unit) := (())
theorem R35Ahclosed_5380 : ((sExpectLitM [123] (999998)) (R35ACS_5380 ++ [34])) = some (R35ACA_5380, [34]) := by rfl
theorem hlift_R35A_5380 : ∀ extra : List Nat, ((sExpectLitM [123] (999998)) (R35ACS_5380 ++ 34 :: extra)) = some (R35ACA_5380, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999998)) R35ACS_5380 34 R35ACA_5380 R35Ahclosed_5380

def R35ACS_5381 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_5381 : (Unit) := (())
theorem R35Ahclosed_5381 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999998)) (R35ACS_5381 ++ [58])) = some (R35ACA_5381, [58]) := by rfl
theorem hlift_R35A_5381 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999998)) (R35ACS_5381 ++ 58 :: extra)) = some (R35ACA_5381, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999998)) R35ACS_5381 58 R35ACA_5381 R35Ahclosed_5381

def R35ACS_5382 : List Nat := [58]
def R35ACA_5382 : (Unit) := (())
theorem R35Ahclosed_5382 : ((sExpectLitM [58] (999998)) (R35ACS_5382 ++ [123])) = some (R35ACA_5382, [123]) := by rfl
theorem hlift_R35A_5382 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_5382 ++ 123 :: extra)) = some (R35ACA_5382, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_5382 123 R35ACA_5382 R35Ahclosed_5382

def R35ACS_5383 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 53, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_5383 : (Unit) := (())
theorem R35Ahclosed_5383 : (cSkipVal 999998 (R35ACS_5383 ++ [44])) = some (R35ACA_5383, [44]) := by rfl
theorem hlift_R35A_5383 : ∀ extra : List Nat, (cSkipVal 999998 (R35ACS_5383 ++ 44 :: extra)) = some (R35ACA_5383, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999998) R35ACS_5383 44 R35ACA_5383 R35Ahclosed_5383

def R35ACS_5384 : List Nat := [44]
def R35ACA_5384 : (Unit) := (())
theorem R35Ahclosed_5384 : ((sExpectLitM [44] (999998)) (R35ACS_5384 ++ [34])) = some (R35ACA_5384, [34]) := by rfl
theorem hlift_R35A_5384 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_5384 ++ 34 :: extra)) = some (R35ACA_5384, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_5384 34 R35ACA_5384 R35Ahclosed_5384

def R35ACS_5385 : List Nat := [34, 105, 100, 34]
def R35ACA_5385 : (Unit) := (())
theorem R35Ahclosed_5385 : ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_5385 ++ [58])) = some (R35ACA_5385, [58]) := by rfl
theorem hlift_R35A_5385 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_5385 ++ 58 :: extra)) = some (R35ACA_5385, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999998)) R35ACS_5385 58 R35ACA_5385 R35Ahclosed_5385

def R35ACS_5386 : List Nat := [58]
def R35ACA_5386 : (Unit) := (())
theorem R35Ahclosed_5386 : ((sExpectLitM [58] (999998)) (R35ACS_5386 ++ [52])) = some (R35ACA_5386, [52]) := by rfl
theorem hlift_R35A_5386 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_5386 ++ 52 :: extra)) = some (R35ACA_5386, 52 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_5386 52 R35ACA_5386 R35Ahclosed_5386

def R35ACS_5387 : List Nat := [52, 51, 51]
def R35ACA_5387 : (Nat) := (433)
theorem R35Ahclosed_5387 : (cNat 999998 (R35ACS_5387 ++ [44])) = some (R35ACA_5387, [44]) := by rfl
theorem hlift_R35A_5387 : ∀ extra : List Nat, (cNat 999998 (R35ACS_5387 ++ 44 :: extra)) = some (R35ACA_5387, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999998) R35ACS_5387 44 R35ACA_5387 R35Ahclosed_5387

def R35ACS_5388 : List Nat := [44]
def R35ACA_5388 : (Unit) := (())
theorem R35Ahclosed_5388 : ((sExpectLitM [44] (999998)) (R35ACS_5388 ++ [34])) = some (R35ACA_5388, [34]) := by rfl
theorem hlift_R35A_5388 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_5388 ++ 34 :: extra)) = some (R35ACA_5388, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_5388 34 R35ACA_5388 R35Ahclosed_5388

def R35ACS_5389 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_5389 : (Unit) := (())
theorem R35Ahclosed_5389 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_5389 ++ [58])) = some (R35ACA_5389, [58]) := by rfl
theorem hlift_R35A_5389 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_5389 ++ 58 :: extra)) = some (R35ACA_5389, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) R35ACS_5389 58 R35ACA_5389 R35Ahclosed_5389

def R35ACS_5390 : List Nat := [58]
def R35ACA_5390 : (Unit) := (())
theorem R35Ahclosed_5390 : ((sExpectLitM [58] (999998)) (R35ACS_5390 ++ [91])) = some (R35ACA_5390, [91]) := by rfl
theorem hlift_R35A_5390 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_5390 ++ 91 :: extra)) = some (R35ACA_5390, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_5390 91 R35ACA_5390 R35Ahclosed_5390

def R35ACS_5391 : List Nat := [91]
def R35ACA_5391 : (Unit) := (())
theorem R35Ahclosed_5391 : ((sExpectLitM [91] (999998)) (R35ACS_5391 ++ [123])) = some (R35ACA_5391, [123]) := by rfl
theorem hlift_R35A_5391 : ∀ extra : List Nat, ((sExpectLitM [91] (999998)) (R35ACS_5391 ++ 123 :: extra)) = some (R35ACA_5391, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999998)) R35ACS_5391 123 R35ACA_5391 R35Ahclosed_5391

end MirAlloc
