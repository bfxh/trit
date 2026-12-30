import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4384 : List Nat := [91]
def R35ACA_4384 : (Unit) := (())
theorem R35Ahclosed_4384 : ((sExpectLitM [91] (999988)) (R35ACS_4384 ++ [91])) = some (R35ACA_4384, [91]) := by rfl
theorem hlift_R35A_4384 : ∀ extra : List Nat, ((sExpectLitM [91] (999988)) (R35ACS_4384 ++ 91 :: extra)) = some (R35ACA_4384, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999988)) R35ACS_4384 91 R35ACA_4384 R35Ahclosed_4384

def R35ACS_4385 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 91, 34, 85, 115, 105, 122, 101, 34, 44, 34, 48, 34, 93, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 48, 93, 93]
def R35ACA_4385 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpInt 0) 0)])
theorem R35Ahclosed_4385 : (cPatBrListLoop 999988 (true) (([] : List (CPat × Nat))) (R35ACS_4385 ++ [44])) = some (R35ACA_4385, [44]) := by rfl
theorem hlift_R35A_4385 : ∀ extra : List Nat, (cPatBrListLoop 999988 (true) (([] : List (CPat × Nat))) (R35ACS_4385 ++ 44 :: extra)) = some (R35ACA_4385, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999988 (true) (([] : List (CPat × Nat)))) R35ACS_4385 44 R35ACA_4385 R35Ahclosed_4385

def R35ACS_4386 : List Nat := [44]
def R35ACA_4386 : (Unit) := (())
theorem R35Ahclosed_4386 : ((sExpectLitM [44] (999988)) (R35ACS_4386 ++ [34])) = some (R35ACA_4386, [34]) := by rfl
theorem hlift_R35A_4386 : ∀ extra : List Nat, ((sExpectLitM [44] (999988)) (R35ACS_4386 ++ 34 :: extra)) = some (R35ACA_4386, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999988)) R35ACS_4386 34 R35ACA_4386 R35Ahclosed_4386

def R35ACS_4387 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_4387 : (Unit) := (())
theorem R35Ahclosed_4387 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999988)) (R35ACS_4387 ++ [58])) = some (R35ACA_4387, [58]) := by rfl
theorem hlift_R35A_4387 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999988)) (R35ACS_4387 ++ 58 :: extra)) = some (R35ACA_4387, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999988)) R35ACS_4387 58 R35ACA_4387 R35Ahclosed_4387

def R35ACS_4388 : List Nat := [58]
def R35ACA_4388 : (Unit) := (())
theorem R35Ahclosed_4388 : ((sExpectLitM [58] (999988)) (R35ACS_4388 ++ [49])) = some (R35ACA_4388, [49]) := by rfl
theorem hlift_R35A_4388 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4388 ++ 49 :: extra)) = some (R35ACA_4388, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4388 49 R35ACA_4388 R35Ahclosed_4388

def R35ACS_4389 : List Nat := [49]
def R35ACA_4389 : (Nat) := (1)
theorem R35Ahclosed_4389 : (cNat 999988 (R35ACS_4389 ++ [125])) = some (R35ACA_4389, [125]) := by rfl
theorem hlift_R35A_4389 : ∀ extra : List Nat, (cNat 999988 (R35ACS_4389 ++ 125 :: extra)) = some (R35ACA_4389, 125 :: extra) :=
  SMMono_lift_cons (cNat_SM 999988) R35ACS_4389 125 R35ACA_4389 R35Ahclosed_4389

def R35ACS_4390 : List Nat := [125]
def R35ACA_4390 : (Unit) := (())
theorem R35Ahclosed_4390 : ((sExpectLitM [125] (999988)) (R35ACS_4390 ++ [44])) = some (R35ACA_4390, [44]) := by rfl
theorem hlift_R35A_4390 : ∀ extra : List Nat, ((sExpectLitM [125] (999988)) (R35ACS_4390 ++ 44 :: extra)) = some (R35ACA_4390, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999988)) R35ACS_4390 44 R35ACA_4390 R35Ahclosed_4390

def R35ACS_4391 : List Nat := [44]
def R35ACA_4391 : (Unit) := (())
theorem R35Ahclosed_4391 : ((sExpectLitM [44] (999988)) (R35ACS_4391 ++ [34])) = some (R35ACA_4391, [34]) := by rfl
theorem hlift_R35A_4391 : ∀ extra : List Nat, ((sExpectLitM [44] (999988)) (R35ACS_4391 ++ 34 :: extra)) = some (R35ACA_4391, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999988)) R35ACS_4391 34 R35ACA_4391 R35Ahclosed_4391

def R35ACS_4392 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_4392 : (Unit) := (())
theorem R35Ahclosed_4392 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) (R35ACS_4392 ++ [58])) = some (R35ACA_4392, [58]) := by rfl
theorem hlift_R35A_4392 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) (R35ACS_4392 ++ 58 :: extra)) = some (R35ACA_4392, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) R35ACS_4392 58 R35ACA_4392 R35Ahclosed_4392

def R35ACS_4393 : List Nat := [58]
def R35ACA_4393 : (Unit) := (())
theorem R35Ahclosed_4393 : ((sExpectLitM [58] (999988)) (R35ACS_4393 ++ [91])) = some (R35ACA_4393, [91]) := by rfl
theorem hlift_R35A_4393 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4393 ++ 91 :: extra)) = some (R35ACA_4393, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4393 91 R35ACA_4393 R35Ahclosed_4393

def R35ACS_4394 : List Nat := [91]
def R35ACA_4394 : (Unit) := (())
theorem R35Ahclosed_4394 : ((sExpectLitM [91] (999988)) (R35ACS_4394 ++ [123])) = some (R35ACA_4394, [123]) := by rfl
theorem hlift_R35A_4394 : ∀ extra : List Nat, ((sExpectLitM [91] (999988)) (R35ACS_4394 ++ 123 :: extra)) = some (R35ACA_4394, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999988)) R35ACS_4394 123 R35ACA_4394 R35Ahclosed_4394

def R35ACS_4395 : List Nat := []
def R35ACA_4395 : (Unit) := (())
theorem R35Ahclosed_4395 : (sSkipWsM 999987 (R35ACS_4395 ++ [123])) = some (R35ACA_4395, [123]) := by rfl
theorem hlift_R35A_4395 : ∀ extra : List Nat, (sSkipWsM 999987 (R35ACS_4395 ++ 123 :: extra)) = some (R35ACA_4395, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999987) R35ACS_4395 123 R35ACA_4395 R35Ahclosed_4395

def R35ACS_4396 : List Nat := [123]
def R35ACA_4396 : (Unit) := (())
theorem R35Ahclosed_4396 : ((sExpectLitM [123] (999986)) (R35ACS_4396 ++ [34])) = some (R35ACA_4396, [34]) := by rfl
theorem hlift_R35A_4396 : ∀ extra : List Nat, ((sExpectLitM [123] (999986)) (R35ACS_4396 ++ 34 :: extra)) = some (R35ACA_4396, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999986)) R35ACS_4396 34 R35ACA_4396 R35Ahclosed_4396

def R35ACS_4397 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4397 : (Unit) := (())
theorem R35Ahclosed_4397 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999986)) (R35ACS_4397 ++ [58])) = some (R35ACA_4397, [58]) := by rfl
theorem hlift_R35A_4397 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999986)) (R35ACS_4397 ++ 58 :: extra)) = some (R35ACA_4397, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999986)) R35ACS_4397 58 R35ACA_4397 R35Ahclosed_4397

def R35ACS_4398 : List Nat := [58]
def R35ACA_4398 : (Unit) := (())
theorem R35Ahclosed_4398 : ((sExpectLitM [58] (999986)) (R35ACS_4398 ++ [123])) = some (R35ACA_4398, [123]) := by rfl
theorem hlift_R35A_4398 : ∀ extra : List Nat, ((sExpectLitM [58] (999986)) (R35ACS_4398 ++ 123 :: extra)) = some (R35ACA_4398, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999986)) R35ACS_4398 123 R35ACA_4398 R35Ahclosed_4398

def R35ACS_4399 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 56, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 56, 44, 34, 99, 111, 108, 34, 58, 49, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4399 : (Unit) := (())
theorem R35Ahclosed_4399 : (cSkipVal 999986 (R35ACS_4399 ++ [44])) = some (R35ACA_4399, [44]) := by rfl
theorem hlift_R35A_4399 : ∀ extra : List Nat, (cSkipVal 999986 (R35ACS_4399 ++ 44 :: extra)) = some (R35ACA_4399, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999986) R35ACS_4399 44 R35ACA_4399 R35Ahclosed_4399

end MirAlloc
