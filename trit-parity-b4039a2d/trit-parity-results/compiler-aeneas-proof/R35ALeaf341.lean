import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5456 : List Nat := [54]
def R35ACA_5456 : (Unit) := (())
theorem R35Ahclosed_5456 : (cSkipVal 999999 (R35ACS_5456 ++ [44])) = some (R35ACA_5456, [44]) := by rfl
theorem hlift_R35A_5456 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5456 ++ 44 :: extra)) = some (R35ACA_5456, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5456 44 R35ACA_5456 R35Ahclosed_5456

def R35ACS_5457 : List Nat := [44]
def R35ACA_5457 : (Unit) := (())
theorem R35Ahclosed_5457 : ((sExpectLitM [44] (999999)) (R35ACS_5457 ++ [34])) = some (R35ACA_5457, [34]) := by rfl
theorem hlift_R35A_5457 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5457 ++ 34 :: extra)) = some (R35ACA_5457, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5457 34 R35ACA_5457 R35Ahclosed_5457

def R35ACS_5458 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_5458 : (Unit) := (())
theorem R35Ahclosed_5458 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5458 ++ [58])) = some (R35ACA_5458, [58]) := by rfl
theorem hlift_R35A_5458 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5458 ++ 58 :: extra)) = some (R35ACA_5458, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_5458 58 R35ACA_5458 R35Ahclosed_5458

def R35ACS_5459 : List Nat := [58]
def R35ACA_5459 : (Unit) := (())
theorem R35Ahclosed_5459 : ((sExpectLitM [58] (999999)) (R35ACS_5459 ++ [123])) = some (R35ACA_5459, [123]) := by rfl
theorem hlift_R35A_5459 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5459 ++ 123 :: extra)) = some (R35ACA_5459, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5459 123 R35ACA_5459 R35Ahclosed_5459

def R35ACS_5460 : List Nat := [123]
def R35ACA_5460 : (Unit) := (())
theorem R35Ahclosed_5460 : ((sExpectLitM [123] (999999)) (R35ACS_5460 ++ [34])) = some (R35ACA_5460, [34]) := by rfl
theorem hlift_R35A_5460 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5460 ++ 34 :: extra)) = some (R35ACA_5460, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5460 34 R35ACA_5460 R35Ahclosed_5460

def R35ACS_5461 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_5461 : (Unit) := (())
theorem R35Ahclosed_5461 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5461 ++ [58])) = some (R35ACA_5461, [58]) := by rfl
theorem hlift_R35A_5461 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5461 ++ 58 :: extra)) = some (R35ACA_5461, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_5461 58 R35ACA_5461 R35Ahclosed_5461

def R35ACS_5462 : List Nat := [58]
def R35ACA_5462 : (Unit) := (())
theorem R35Ahclosed_5462 : ((sExpectLitM [58] (999999)) (R35ACS_5462 ++ [50])) = some (R35ACA_5462, [50]) := by rfl
theorem hlift_R35A_5462 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5462 ++ 50 :: extra)) = some (R35ACA_5462, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5462 50 R35ACA_5462 R35Ahclosed_5462

def R35ACS_5463 : List Nat := [50]
def R35ACA_5463 : (Nat) := (2)
theorem R35Ahclosed_5463 : (cNat 999999 (R35ACS_5463 ++ [44])) = some (R35ACA_5463, [44]) := by rfl
theorem hlift_R35A_5463 : ∀ extra : List Nat, (cNat 999999 (R35ACS_5463 ++ 44 :: extra)) = some (R35ACA_5463, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999999) R35ACS_5463 44 R35ACA_5463 R35Ahclosed_5463

def R35ACS_5464 : List Nat := [44]
def R35ACA_5464 : (Unit) := (())
theorem R35Ahclosed_5464 : ((sExpectLitM [44] (999999)) (R35ACS_5464 ++ [34])) = some (R35ACA_5464, [34]) := by rfl
theorem hlift_R35A_5464 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5464 ++ 34 :: extra)) = some (R35ACA_5464, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5464 34 R35ACA_5464 R35Ahclosed_5464

def R35ACS_5465 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_5465 : (Unit) := (())
theorem R35Ahclosed_5465 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5465 ++ [58])) = some (R35ACA_5465, [58]) := by rfl
theorem hlift_R35A_5465 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5465 ++ 58 :: extra)) = some (R35ACA_5465, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_5465 58 R35ACA_5465 R35Ahclosed_5465

def R35ACS_5466 : List Nat := [58]
def R35ACA_5466 : (Unit) := (())
theorem R35Ahclosed_5466 : ((sExpectLitM [58] (999999)) (R35ACS_5466 ++ [91])) = some (R35ACA_5466, [91]) := by rfl
theorem hlift_R35A_5466 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5466 ++ 91 :: extra)) = some (R35ACA_5466, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5466 91 R35ACA_5466 R35Ahclosed_5466

def R35ACS_5467 : List Nat := []
def R35ACA_5467 : (Unit) := (())
theorem R35Ahclosed_5467 : ((sSkipWsM (999998)) (R35ACS_5467 ++ [91])) = some (R35ACA_5467, [91]) := by rfl
theorem hlift_R35A_5467 : ∀ extra : List Nat, ((sSkipWsM (999998)) (R35ACS_5467 ++ 91 :: extra)) = some (R35ACA_5467, 91 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999998)) R35ACS_5467 91 R35ACA_5467 R35Ahclosed_5467

def R35ACS_5468 : List Nat := []
def R35ACA_5468 : (Unit) := (())
theorem R35Ahclosed_5468 : ((sSkipWsM (999997)) (R35ACS_5468 ++ [123])) = some (R35ACA_5468, [123]) := by rfl
theorem hlift_R35A_5468 : ∀ extra : List Nat, ((sSkipWsM (999997)) (R35ACS_5468 ++ 123 :: extra)) = some (R35ACA_5468, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999997)) R35ACS_5468 123 R35ACA_5468 R35Ahclosed_5468

def R35ACS_5469 : List Nat := [123, 34, 105, 110, 100, 101, 120, 34, 58, 48, 44, 34, 110, 97, 109, 101, 34, 58, 110, 117, 108, 108, 44, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 51, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 51, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 44, 34, 109, 117, 116, 97, 98, 108, 101, 34, 58, 116, 114, 117, 101, 44, 34, 98, 111, 114, 114, 111, 119, 99, 107, 95, 99, 111, 110, 115, 116, 114, 97, 105, 110, 116, 115, 34, 58, 91, 93, 44, 34, 100, 114, 111, 112, 95, 102, 108, 97, 103, 95, 102, 111, 114, 34, 58, 110, 117, 108, 108, 125]
def R35ACA_5469 : (Unit) := (())
theorem R35Ahclosed_5469 : (cSkipVal 999997 (R35ACS_5469 ++ [44])) = some (R35ACA_5469, [44]) := by rfl
theorem hlift_R35A_5469 : ∀ extra : List Nat, (cSkipVal 999997 (R35ACS_5469 ++ 44 :: extra)) = some (R35ACA_5469, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999997) R35ACS_5469 44 R35ACA_5469 R35Ahclosed_5469

def R35ACS_5470 : List Nat := []
def R35ACA_5470 : (Unit) := (())
theorem R35Ahclosed_5470 : ((sSkipWsM (999997)) (R35ACS_5470 ++ [44])) = some (R35ACA_5470, [44]) := by rfl
theorem hlift_R35A_5470 : ∀ extra : List Nat, ((sSkipWsM (999997)) (R35ACS_5470 ++ 44 :: extra)) = some (R35ACA_5470, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999997)) R35ACS_5470 44 R35ACA_5470 R35Ahclosed_5470

def R35ACS_5471 : List Nat := []
def R35ACA_5471 : (Unit) := (())
theorem R35Ahclosed_5471 : ((sSkipWsM (999996)) (R35ACS_5471 ++ [123])) = some (R35ACA_5471, [123]) := by rfl
theorem hlift_R35A_5471 : ∀ extra : List Nat, ((sSkipWsM (999996)) (R35ACS_5471 ++ 123 :: extra)) = some (R35ACA_5471, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999996)) R35ACS_5471 123 R35ACA_5471 R35Ahclosed_5471

end MirAlloc
