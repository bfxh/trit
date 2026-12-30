import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5136 : List Nat := []
def R35ACA_5136 : (Unit) := (())
theorem R35Ahclosed_5136 : (sSkipWsM 999981 (R35ACS_5136 ++ [93])) = some (R35ACA_5136, [93]) := by rfl
theorem hlift_R35A_5136 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_5136 ++ 93 :: extra)) = some (R35ACA_5136, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_5136 93 R35ACA_5136 R35Ahclosed_5136

def R35ACS_5137 : List Nat := [125]
def R35ACA_5137 : (Unit) := (())
theorem R35Ahclosed_5137 : ((sExpectLitM [125] (999998)) (R35ACS_5137 ++ [44])) = some (R35ACA_5137, [44]) := by rfl
theorem hlift_R35A_5137 : ∀ extra : List Nat, ((sExpectLitM [125] (999998)) (R35ACS_5137 ++ 44 :: extra)) = some (R35ACA_5137, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999998)) R35ACS_5137 44 R35ACA_5137 R35Ahclosed_5137

def R35ACS_5138 : List Nat := [44]
def R35ACA_5138 : (Unit) := (())
theorem R35Ahclosed_5138 : ((sExpectLitM [44] (999999)) (R35ACS_5138 ++ [34])) = some (R35ACA_5138, [34]) := by rfl
theorem hlift_R35A_5138 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5138 ++ 34 :: extra)) = some (R35ACA_5138, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5138 34 R35ACA_5138 R35Ahclosed_5138

def R35ACS_5139 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_5139 : (Unit) := (())
theorem R35Ahclosed_5139 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5139 ++ [58])) = some (R35ACA_5139, [58]) := by rfl
theorem hlift_R35A_5139 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5139 ++ 58 :: extra)) = some (R35ACA_5139, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_5139 58 R35ACA_5139 R35Ahclosed_5139

def R35ACS_5140 : List Nat := [58]
def R35ACA_5140 : (Unit) := (())
theorem R35Ahclosed_5140 : ((sExpectLitM [58] (999999)) (R35ACS_5140 ++ [91])) = some (R35ACA_5140, [91]) := by rfl
theorem hlift_R35A_5140 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5140 ++ 91 :: extra)) = some (R35ACA_5140, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5140 91 R35ACA_5140 R35Ahclosed_5140

def R35ACS_5141 : List Nat := [91, 93]
def R35ACA_5141 : (Unit) := (())
theorem R35Ahclosed_5141 : (cSkipVal 999999 (R35ACS_5141 ++ [125])) = some (R35ACA_5141, [125]) := by rfl
theorem hlift_R35A_5141 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5141 ++ 125 :: extra)) = some (R35ACA_5141, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5141 125 R35ACA_5141 R35Ahclosed_5141

def R35ACS_5142 : List Nat := [125]
def R35ACA_5142 : (Unit) := (())
theorem R35Ahclosed_5142 : ((sExpectLitM [125] (999999)) (R35ACS_5142 ++ [125])) = some (R35ACA_5142, [125]) := by rfl
theorem hlift_R35A_5142 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_5142 ++ 125 :: extra)) = some (R35ACA_5142, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_5142 125 R35ACA_5142 R35Ahclosed_5142

def R35ACS_5143 : List Nat := [123]
def R35ACA_5143 : (Unit) := (())
theorem R35Ahclosed_5143 : ((sExpectLitM [123] (999999)) (R35ACS_5143 ++ [34])) = some (R35ACA_5143, [34]) := by rfl
theorem hlift_R35A_5143 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5143 ++ 34 :: extra)) = some (R35ACA_5143, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5143 34 R35ACA_5143 R35Ahclosed_5143

def R35ACS_5144 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_5144 : (Unit) := (())
theorem R35Ahclosed_5144 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5144 ++ [58])) = some (R35ACA_5144, [58]) := by rfl
theorem hlift_R35A_5144 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5144 ++ 58 :: extra)) = some (R35ACA_5144, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_5144 58 R35ACA_5144 R35Ahclosed_5144

def R35ACS_5145 : List Nat := [58]
def R35ACA_5145 : (Unit) := (())
theorem R35Ahclosed_5145 : ((sExpectLitM [58] (999999)) (R35ACS_5145 ++ [123])) = some (R35ACA_5145, [123]) := by rfl
theorem hlift_R35A_5145 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5145 ++ 123 :: extra)) = some (R35ACA_5145, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5145 123 R35ACA_5145 R35Ahclosed_5145

def R35ACS_5146 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 57, 44, 34, 99, 111, 108, 34, 58, 53, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 57, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_5146 : (Unit) := (())
theorem R35Ahclosed_5146 : (cSkipVal 999999 (R35ACS_5146 ++ [44])) = some (R35ACA_5146, [44]) := by rfl
theorem hlift_R35A_5146 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5146 ++ 44 :: extra)) = some (R35ACA_5146, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5146 44 R35ACA_5146 R35Ahclosed_5146

def R35ACS_5147 : List Nat := [44]
def R35ACA_5147 : (Unit) := (())
theorem R35Ahclosed_5147 : ((sExpectLitM [44] (999999)) (R35ACS_5147 ++ [34])) = some (R35ACA_5147, [34]) := by rfl
theorem hlift_R35A_5147 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5147 ++ 34 :: extra)) = some (R35ACA_5147, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5147 34 R35ACA_5147 R35Ahclosed_5147

def R35ACS_5148 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_5148 : (Unit) := (())
theorem R35Ahclosed_5148 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5148 ++ [58])) = some (R35ACA_5148, [58]) := by rfl
theorem hlift_R35A_5148 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5148 ++ 58 :: extra)) = some (R35ACA_5148, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_5148 58 R35ACA_5148 R35Ahclosed_5148

def R35ACS_5149 : List Nat := [58]
def R35ACA_5149 : (Unit) := (())
theorem R35Ahclosed_5149 : ((sExpectLitM [58] (999999)) (R35ACS_5149 ++ [49])) = some (R35ACA_5149, [49]) := by rfl
theorem hlift_R35A_5149 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5149 ++ 49 :: extra)) = some (R35ACA_5149, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5149 49 R35ACA_5149 R35Ahclosed_5149

def R35ACS_5150 : List Nat := [49, 53]
def R35ACA_5150 : (Unit) := (())
theorem R35Ahclosed_5150 : (cSkipVal 999999 (R35ACS_5150 ++ [44])) = some (R35ACA_5150, [44]) := by rfl
theorem hlift_R35A_5150 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5150 ++ 44 :: extra)) = some (R35ACA_5150, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5150 44 R35ACA_5150 R35Ahclosed_5150

def R35ACS_5151 : List Nat := [44]
def R35ACA_5151 : (Unit) := (())
theorem R35Ahclosed_5151 : ((sExpectLitM [44] (999999)) (R35ACS_5151 ++ [34])) = some (R35ACA_5151, [34]) := by rfl
theorem hlift_R35A_5151 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5151 ++ 34 :: extra)) = some (R35ACA_5151, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5151 34 R35ACA_5151 R35Ahclosed_5151

end MirAlloc
