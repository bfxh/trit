import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5536 : List Nat := [58]
def R35ACA_5536 : (Unit) := (())
theorem R35Ahclosed_5536 : ((sExpectLitM [58] (999999)) (R35ACS_5536 ++ [91])) = some (R35ACA_5536, [91]) := by rfl
theorem hlift_R35A_5536 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5536 ++ 91 :: extra)) = some (R35ACA_5536, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5536 91 R35ACA_5536 R35Ahclosed_5536

def R35ACS_5537 : List Nat := [91, 93]
def R35ACA_5537 : (Unit) := (())
theorem R35Ahclosed_5537 : (cSkipVal 999999 (R35ACS_5537 ++ [125])) = some (R35ACA_5537, [125]) := by rfl
theorem hlift_R35A_5537 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5537 ++ 125 :: extra)) = some (R35ACA_5537, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5537 125 R35ACA_5537 R35Ahclosed_5537

def R35ACS_5538 : List Nat := [125]
def R35ACA_5538 : (Unit) := (())
theorem R35Ahclosed_5538 : ((sExpectLitM [125] (999999)) (R35ACS_5538 ++ [125])) = some (R35ACA_5538, [125]) := by rfl
theorem hlift_R35A_5538 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_5538 ++ 125 :: extra)) = some (R35ACA_5538, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_5538 125 R35ACA_5538 R35Ahclosed_5538

def R35ACS_5539 : List Nat := [123]
def R35ACA_5539 : (Unit) := (())
theorem R35Ahclosed_5539 : ((sExpectLitM [123] (999999)) (R35ACS_5539 ++ [34])) = some (R35ACA_5539, [34]) := by rfl
theorem hlift_R35A_5539 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5539 ++ 34 :: extra)) = some (R35ACA_5539, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5539 34 R35ACA_5539 R35Ahclosed_5539

def R35ACS_5540 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_5540 : (Unit) := (())
theorem R35Ahclosed_5540 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5540 ++ [58])) = some (R35ACA_5540, [58]) := by rfl
theorem hlift_R35A_5540 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5540 ++ 58 :: extra)) = some (R35ACA_5540, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_5540 58 R35ACA_5540 R35Ahclosed_5540

def R35ACS_5541 : List Nat := [58]
def R35ACA_5541 : (Unit) := (())
theorem R35Ahclosed_5541 : ((sExpectLitM [58] (999999)) (R35ACS_5541 ++ [123])) = some (R35ACA_5541, [123]) := by rfl
theorem hlift_R35A_5541 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5541 ++ 123 :: extra)) = some (R35ACA_5541, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5541 123 R35ACA_5541 R35Ahclosed_5541

def R35ACS_5542 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 50, 55, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 50, 53, 48, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 50, 53, 48, 44, 34, 99, 111, 108, 34, 58, 55, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_5542 : (Unit) := (())
theorem R35Ahclosed_5542 : (cSkipVal 999999 (R35ACS_5542 ++ [44])) = some (R35ACA_5542, [44]) := by rfl
theorem hlift_R35A_5542 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5542 ++ 44 :: extra)) = some (R35ACA_5542, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5542 44 R35ACA_5542 R35Ahclosed_5542

def R35ACS_5543 : List Nat := [44]
def R35ACA_5543 : (Unit) := (())
theorem R35Ahclosed_5543 : ((sExpectLitM [44] (999999)) (R35ACS_5543 ++ [34])) = some (R35ACA_5543, [34]) := by rfl
theorem hlift_R35A_5543 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5543 ++ 34 :: extra)) = some (R35ACA_5543, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5543 34 R35ACA_5543 R35Ahclosed_5543

def R35ACS_5544 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_5544 : (Unit) := (())
theorem R35Ahclosed_5544 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5544 ++ [58])) = some (R35ACA_5544, [58]) := by rfl
theorem hlift_R35A_5544 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5544 ++ 58 :: extra)) = some (R35ACA_5544, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_5544 58 R35ACA_5544 R35Ahclosed_5544

def R35ACS_5545 : List Nat := [58]
def R35ACA_5545 : (Unit) := (())
theorem R35Ahclosed_5545 : ((sExpectLitM [58] (999999)) (R35ACS_5545 ++ [50])) = some (R35ACA_5545, [50]) := by rfl
theorem hlift_R35A_5545 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5545 ++ 50 :: extra)) = some (R35ACA_5545, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5545 50 R35ACA_5545 R35Ahclosed_5545

def R35ACS_5546 : List Nat := [50, 49]
def R35ACA_5546 : (Unit) := (())
theorem R35Ahclosed_5546 : (cSkipVal 999999 (R35ACS_5546 ++ [44])) = some (R35ACA_5546, [44]) := by rfl
theorem hlift_R35A_5546 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5546 ++ 44 :: extra)) = some (R35ACA_5546, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5546 44 R35ACA_5546 R35Ahclosed_5546

def R35ACS_5547 : List Nat := [44]
def R35ACA_5547 : (Unit) := (())
theorem R35Ahclosed_5547 : ((sExpectLitM [44] (999999)) (R35ACS_5547 ++ [34])) = some (R35ACA_5547, [34]) := by rfl
theorem hlift_R35A_5547 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5547 ++ 34 :: extra)) = some (R35ACA_5547, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5547 34 R35ACA_5547 R35Ahclosed_5547

def R35ACS_5548 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_5548 : (Unit) := (())
theorem R35Ahclosed_5548 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5548 ++ [58])) = some (R35ACA_5548, [58]) := by rfl
theorem hlift_R35A_5548 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5548 ++ 58 :: extra)) = some (R35ACA_5548, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_5548 58 R35ACA_5548 R35Ahclosed_5548

def R35ACS_5549 : List Nat := [58]
def R35ACA_5549 : (Unit) := (())
theorem R35Ahclosed_5549 : ((sExpectLitM [58] (999999)) (R35ACS_5549 ++ [123])) = some (R35ACA_5549, [123]) := by rfl
theorem hlift_R35A_5549 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5549 ++ 123 :: extra)) = some (R35ACA_5549, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5549 123 R35ACA_5549 R35Ahclosed_5549

def R35ACS_5550 : List Nat := [123]
def R35ACA_5550 : (Unit) := (())
theorem R35Ahclosed_5550 : ((sExpectLitM [123] (999999)) (R35ACS_5550 ++ [34])) = some (R35ACA_5550, [34]) := by rfl
theorem hlift_R35A_5550 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5550 ++ 34 :: extra)) = some (R35ACA_5550, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5550 34 R35ACA_5550 R35Ahclosed_5550

def R35ACS_5551 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_5551 : (Unit) := (())
theorem R35Ahclosed_5551 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5551 ++ [58])) = some (R35ACA_5551, [58]) := by rfl
theorem hlift_R35A_5551 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5551 ++ 58 :: extra)) = some (R35ACA_5551, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_5551 58 R35ACA_5551 R35Ahclosed_5551

end MirAlloc
