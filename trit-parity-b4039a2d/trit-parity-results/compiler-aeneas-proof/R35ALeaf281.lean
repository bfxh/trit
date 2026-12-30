import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4496 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_4496 : (Unit) := (())
theorem R35Ahclosed_4496 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_4496 ++ [58])) = some (R35ACA_4496, [58]) := by rfl
theorem hlift_R35A_4496 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_4496 ++ 58 :: extra)) = some (R35ACA_4496, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_4496 58 R35ACA_4496 R35Ahclosed_4496

def R35ACS_4497 : List Nat := [58]
def R35ACA_4497 : (Unit) := (())
theorem R35Ahclosed_4497 : ((sExpectLitM [58] (999999)) (R35ACS_4497 ++ [91])) = some (R35ACA_4497, [91]) := by rfl
theorem hlift_R35A_4497 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4497 ++ 91 :: extra)) = some (R35ACA_4497, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4497 91 R35ACA_4497 R35Ahclosed_4497

def R35ACS_4498 : List Nat := [91, 93]
def R35ACA_4498 : (Unit) := (())
theorem R35Ahclosed_4498 : (cSkipVal 999999 (R35ACS_4498 ++ [125])) = some (R35ACA_4498, [125]) := by rfl
theorem hlift_R35A_4498 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4498 ++ 125 :: extra)) = some (R35ACA_4498, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4498 125 R35ACA_4498 R35Ahclosed_4498

def R35ACS_4499 : List Nat := [125]
def R35ACA_4499 : (Unit) := (())
theorem R35Ahclosed_4499 : ((sExpectLitM [125] (999999)) (R35ACS_4499 ++ [125])) = some (R35ACA_4499, [125]) := by rfl
theorem hlift_R35A_4499 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_4499 ++ 125 :: extra)) = some (R35ACA_4499, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_4499 125 R35ACA_4499 R35Ahclosed_4499

def R35ACS_4500 : List Nat := [123]
def R35ACA_4500 : (Unit) := (())
theorem R35Ahclosed_4500 : ((sExpectLitM [123] (999999)) (R35ACS_4500 ++ [34])) = some (R35ACA_4500, [34]) := by rfl
theorem hlift_R35A_4500 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_4500 ++ 34 :: extra)) = some (R35ACA_4500, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_4500 34 R35ACA_4500 R35Ahclosed_4500

def R35ACS_4501 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4501 : (Unit) := (())
theorem R35Ahclosed_4501 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_4501 ++ [58])) = some (R35ACA_4501, [58]) := by rfl
theorem hlift_R35A_4501 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_4501 ++ 58 :: extra)) = some (R35ACA_4501, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_4501 58 R35ACA_4501 R35Ahclosed_4501

def R35ACS_4502 : List Nat := [58]
def R35ACA_4502 : (Unit) := (())
theorem R35Ahclosed_4502 : ((sExpectLitM [58] (999999)) (R35ACS_4502 ++ [123])) = some (R35ACA_4502, [123]) := by rfl
theorem hlift_R35A_4502 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4502 ++ 123 :: extra)) = some (R35ACA_4502, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4502 123 R35ACA_4502 R35Ahclosed_4502

def R35ACS_4503 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 55, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 51, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4503 : (Unit) := (())
theorem R35Ahclosed_4503 : (cSkipVal 999999 (R35ACS_4503 ++ [44])) = some (R35ACA_4503, [44]) := by rfl
theorem hlift_R35A_4503 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4503 ++ 44 :: extra)) = some (R35ACA_4503, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4503 44 R35ACA_4503 R35Ahclosed_4503

def R35ACS_4504 : List Nat := [44]
def R35ACA_4504 : (Unit) := (())
theorem R35Ahclosed_4504 : ((sExpectLitM [44] (999999)) (R35ACS_4504 ++ [34])) = some (R35ACA_4504, [34]) := by rfl
theorem hlift_R35A_4504 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4504 ++ 34 :: extra)) = some (R35ACA_4504, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4504 34 R35ACA_4504 R35Ahclosed_4504

def R35ACS_4505 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_4505 : (Unit) := (())
theorem R35Ahclosed_4505 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_4505 ++ [58])) = some (R35ACA_4505, [58]) := by rfl
theorem hlift_R35A_4505 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_4505 ++ 58 :: extra)) = some (R35ACA_4505, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_4505 58 R35ACA_4505 R35Ahclosed_4505

def R35ACS_4506 : List Nat := [58]
def R35ACA_4506 : (Unit) := (())
theorem R35Ahclosed_4506 : ((sExpectLitM [58] (999999)) (R35ACS_4506 ++ [55])) = some (R35ACA_4506, [55]) := by rfl
theorem hlift_R35A_4506 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4506 ++ 55 :: extra)) = some (R35ACA_4506, 55 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4506 55 R35ACA_4506 R35Ahclosed_4506

def R35ACS_4507 : List Nat := [55, 50]
def R35ACA_4507 : (Unit) := (())
theorem R35Ahclosed_4507 : (cSkipVal 999999 (R35ACS_4507 ++ [44])) = some (R35ACA_4507, [44]) := by rfl
theorem hlift_R35A_4507 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4507 ++ 44 :: extra)) = some (R35ACA_4507, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4507 44 R35ACA_4507 R35Ahclosed_4507

def R35ACS_4508 : List Nat := [44]
def R35ACA_4508 : (Unit) := (())
theorem R35Ahclosed_4508 : ((sExpectLitM [44] (999999)) (R35ACS_4508 ++ [34])) = some (R35ACA_4508, [34]) := by rfl
theorem hlift_R35A_4508 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4508 ++ 34 :: extra)) = some (R35ACA_4508, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4508 34 R35ACA_4508 R35Ahclosed_4508

def R35ACS_4509 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_4509 : (Unit) := (())
theorem R35Ahclosed_4509 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4509 ++ [58])) = some (R35ACA_4509, [58]) := by rfl
theorem hlift_R35A_4509 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4509 ++ 58 :: extra)) = some (R35ACA_4509, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_4509 58 R35ACA_4509 R35Ahclosed_4509

def R35ACS_4510 : List Nat := [58]
def R35ACA_4510 : (Unit) := (())
theorem R35Ahclosed_4510 : ((sExpectLitM [58] (999999)) (R35ACS_4510 ++ [123])) = some (R35ACA_4510, [123]) := by rfl
theorem hlift_R35A_4510 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4510 ++ 123 :: extra)) = some (R35ACA_4510, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4510 123 R35ACA_4510 R35Ahclosed_4510

def R35ACS_4511 : List Nat := [123]
def R35ACA_4511 : (Unit) := (())
theorem R35Ahclosed_4511 : ((sExpectLitM [123] (999999)) (R35ACS_4511 ++ [34])) = some (R35ACA_4511, [34]) := by rfl
theorem hlift_R35A_4511 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_4511 ++ 34 :: extra)) = some (R35ACA_4511, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_4511 34 R35ACA_4511 R35Ahclosed_4511

end MirAlloc
