import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_0 : List Nat := [123]
def R35ACA_0 : (Unit) := (())
theorem R35Ahclosed_0 : ((sExpectLitM [123] (999999)) (R35ACS_0 ++ [34])) = some (R35ACA_0, [34]) := by rfl
theorem hlift_R35A_0 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_0 ++ 34 :: extra)) = some (R35ACA_0, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_0 34 R35ACA_0 R35Ahclosed_0

def R35ACS_1 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_1 : (Unit) := (())
theorem R35Ahclosed_1 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_1 ++ [58])) = some (R35ACA_1, [58]) := by rfl
theorem hlift_R35A_1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_1 ++ 58 :: extra)) = some (R35ACA_1, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_1 58 R35ACA_1 R35Ahclosed_1

def R35ACS_2 : List Nat := [58]
def R35ACA_2 : (Unit) := (())
theorem R35Ahclosed_2 : ((sExpectLitM [58] (999999)) (R35ACS_2 ++ [123])) = some (R35ACA_2, [123]) := by rfl
theorem hlift_R35A_2 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_2 ++ 123 :: extra)) = some (R35ACA_2, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_2 123 R35ACA_2 R35Ahclosed_2

def R35ACS_3 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 54, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_3 : (Unit) := (())
theorem R35Ahclosed_3 : (cSkipVal 999999 (R35ACS_3 ++ [44])) = some (R35ACA_3, [44]) := by rfl
theorem hlift_R35A_3 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_3 ++ 44 :: extra)) = some (R35ACA_3, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_3 44 R35ACA_3 R35Ahclosed_3

def R35ACS_4 : List Nat := [44]
def R35ACA_4 : (Unit) := (())
theorem R35Ahclosed_4 : ((sExpectLitM [44] (999999)) (R35ACS_4 ++ [34])) = some (R35ACA_4, [34]) := by rfl
theorem hlift_R35A_4 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4 ++ 34 :: extra)) = some (R35ACA_4, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4 34 R35ACA_4 R35Ahclosed_4

def R35ACS_5 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_5 : (Unit) := (())
theorem R35Ahclosed_5 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5 ++ [58])) = some (R35ACA_5, [58]) := by rfl
theorem hlift_R35A_5 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5 ++ 58 :: extra)) = some (R35ACA_5, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_5 58 R35ACA_5 R35Ahclosed_5

def R35ACS_6 : List Nat := [58]
def R35ACA_6 : (Unit) := (())
theorem R35Ahclosed_6 : ((sExpectLitM [58] (999999)) (R35ACS_6 ++ [50])) = some (R35ACA_6, [50]) := by rfl
theorem hlift_R35A_6 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_6 ++ 50 :: extra)) = some (R35ACA_6, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_6 50 R35ACA_6 R35Ahclosed_6

def R35ACS_7 : List Nat := [50, 55, 48]
def R35ACA_7 : (Unit) := (())
theorem R35Ahclosed_7 : (cSkipVal 999999 (R35ACS_7 ++ [44])) = some (R35ACA_7, [44]) := by rfl
theorem hlift_R35A_7 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_7 ++ 44 :: extra)) = some (R35ACA_7, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_7 44 R35ACA_7 R35Ahclosed_7

def R35ACS_8 : List Nat := [44]
def R35ACA_8 : (Unit) := (())
theorem R35Ahclosed_8 : ((sExpectLitM [44] (999999)) (R35ACS_8 ++ [34])) = some (R35ACA_8, [34]) := by rfl
theorem hlift_R35A_8 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_8 ++ 34 :: extra)) = some (R35ACA_8, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_8 34 R35ACA_8 R35Ahclosed_8

def R35ACS_9 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_9 : (Unit) := (())
theorem R35Ahclosed_9 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_9 ++ [58])) = some (R35ACA_9, [58]) := by rfl
theorem hlift_R35A_9 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_9 ++ 58 :: extra)) = some (R35ACA_9, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_9 58 R35ACA_9 R35Ahclosed_9

def R35ACS_10 : List Nat := [58]
def R35ACA_10 : (Unit) := (())
theorem R35Ahclosed_10 : ((sExpectLitM [58] (999999)) (R35ACS_10 ++ [123])) = some (R35ACA_10, [123]) := by rfl
theorem hlift_R35A_10 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_10 ++ 123 :: extra)) = some (R35ACA_10, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_10 123 R35ACA_10 R35Ahclosed_10

def R35ACS_11 : List Nat := [123]
def R35ACA_11 : (Unit) := (())
theorem R35Ahclosed_11 : ((sExpectLitM [123] (999999)) (R35ACS_11 ++ [34])) = some (R35ACA_11, [34]) := by rfl
theorem hlift_R35A_11 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_11 ++ 34 :: extra)) = some (R35ACA_11, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_11 34 R35ACA_11 R35Ahclosed_11

def R35ACS_12 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_12 : (Unit) := (())
theorem R35Ahclosed_12 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_12 ++ [58])) = some (R35ACA_12, [58]) := by rfl
theorem hlift_R35A_12 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_12 ++ 58 :: extra)) = some (R35ACA_12, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_12 58 R35ACA_12 R35Ahclosed_12

def R35ACS_13 : List Nat := [58]
def R35ACA_13 : (Unit) := (())
theorem R35Ahclosed_13 : ((sExpectLitM [58] (999999)) (R35ACS_13 ++ [51])) = some (R35ACA_13, [51]) := by rfl
theorem hlift_R35A_13 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_13 ++ 51 :: extra)) = some (R35ACA_13, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_13 51 R35ACA_13 R35Ahclosed_13

def R35ACS_14 : List Nat := [51]
def R35ACA_14 : (Nat) := (3)
theorem R35Ahclosed_14 : (cNat 999999 (R35ACS_14 ++ [44])) = some (R35ACA_14, [44]) := by rfl
theorem hlift_R35A_14 : ∀ extra : List Nat, (cNat 999999 (R35ACS_14 ++ 44 :: extra)) = some (R35ACA_14, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999999) R35ACS_14 44 R35ACA_14 R35Ahclosed_14

def R35ACS_15 : List Nat := [44]
def R35ACA_15 : (Unit) := (())
theorem R35Ahclosed_15 : ((sExpectLitM [44] (999999)) (R35ACS_15 ++ [34])) = some (R35ACA_15, [34]) := by rfl
theorem hlift_R35A_15 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_15 ++ 34 :: extra)) = some (R35ACA_15, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_15 34 R35ACA_15 R35Ahclosed_15

end MirAlloc
