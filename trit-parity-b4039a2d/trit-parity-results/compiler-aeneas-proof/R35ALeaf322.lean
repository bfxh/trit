import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5152 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_5152 : (Unit) := (())
theorem R35Ahclosed_5152 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5152 ++ [58])) = some (R35ACA_5152, [58]) := by rfl
theorem hlift_R35A_5152 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5152 ++ 58 :: extra)) = some (R35ACA_5152, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_5152 58 R35ACA_5152 R35Ahclosed_5152

def R35ACS_5153 : List Nat := [58]
def R35ACA_5153 : (Unit) := (())
theorem R35Ahclosed_5153 : ((sExpectLitM [58] (999999)) (R35ACS_5153 ++ [123])) = some (R35ACA_5153, [123]) := by rfl
theorem hlift_R35A_5153 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5153 ++ 123 :: extra)) = some (R35ACA_5153, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5153 123 R35ACA_5153 R35Ahclosed_5153

def R35ACS_5154 : List Nat := [123]
def R35ACA_5154 : (Unit) := (())
theorem R35Ahclosed_5154 : ((sExpectLitM [123] (999999)) (R35ACS_5154 ++ [34])) = some (R35ACA_5154, [34]) := by rfl
theorem hlift_R35A_5154 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5154 ++ 34 :: extra)) = some (R35ACA_5154, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5154 34 R35ACA_5154 R35Ahclosed_5154

def R35ACS_5155 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_5155 : (Unit) := (())
theorem R35Ahclosed_5155 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5155 ++ [58])) = some (R35ACA_5155, [58]) := by rfl
theorem hlift_R35A_5155 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5155 ++ 58 :: extra)) = some (R35ACA_5155, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_5155 58 R35ACA_5155 R35Ahclosed_5155

def R35ACS_5156 : List Nat := [58]
def R35ACA_5156 : (Unit) := (())
theorem R35Ahclosed_5156 : ((sExpectLitM [58] (999999)) (R35ACS_5156 ++ [50])) = some (R35ACA_5156, [50]) := by rfl
theorem hlift_R35A_5156 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5156 ++ 50 :: extra)) = some (R35ACA_5156, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5156 50 R35ACA_5156 R35Ahclosed_5156

def R35ACS_5157 : List Nat := [50]
def R35ACA_5157 : (Nat) := (2)
theorem R35Ahclosed_5157 : (cNat 999999 (R35ACS_5157 ++ [44])) = some (R35ACA_5157, [44]) := by rfl
theorem hlift_R35A_5157 : ∀ extra : List Nat, (cNat 999999 (R35ACS_5157 ++ 44 :: extra)) = some (R35ACA_5157, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999999) R35ACS_5157 44 R35ACA_5157 R35Ahclosed_5157

def R35ACS_5158 : List Nat := [44]
def R35ACA_5158 : (Unit) := (())
theorem R35Ahclosed_5158 : ((sExpectLitM [44] (999999)) (R35ACS_5158 ++ [34])) = some (R35ACA_5158, [34]) := by rfl
theorem hlift_R35A_5158 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5158 ++ 34 :: extra)) = some (R35ACA_5158, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5158 34 R35ACA_5158 R35Ahclosed_5158

def R35ACS_5159 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_5159 : (Unit) := (())
theorem R35Ahclosed_5159 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5159 ++ [58])) = some (R35ACA_5159, [58]) := by rfl
theorem hlift_R35A_5159 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5159 ++ 58 :: extra)) = some (R35ACA_5159, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_5159 58 R35ACA_5159 R35Ahclosed_5159

def R35ACS_5160 : List Nat := [58]
def R35ACA_5160 : (Unit) := (())
theorem R35Ahclosed_5160 : ((sExpectLitM [58] (999999)) (R35ACS_5160 ++ [91])) = some (R35ACA_5160, [91]) := by rfl
theorem hlift_R35A_5160 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5160 ++ 91 :: extra)) = some (R35ACA_5160, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5160 91 R35ACA_5160 R35Ahclosed_5160

def R35ACS_5161 : List Nat := []
def R35ACA_5161 : (Unit) := (())
theorem R35Ahclosed_5161 : ((sSkipWsM (999998)) (R35ACS_5161 ++ [91])) = some (R35ACA_5161, [91]) := by rfl
theorem hlift_R35A_5161 : ∀ extra : List Nat, ((sSkipWsM (999998)) (R35ACS_5161 ++ 91 :: extra)) = some (R35ACA_5161, 91 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999998)) R35ACS_5161 91 R35ACA_5161 R35Ahclosed_5161

def R35ACS_5162 : List Nat := []
def R35ACA_5162 : (Unit) := (())
theorem R35Ahclosed_5162 : ((sSkipWsM (999997)) (R35ACS_5162 ++ [123])) = some (R35ACA_5162, [123]) := by rfl
theorem hlift_R35A_5162 : ∀ extra : List Nat, ((sSkipWsM (999997)) (R35ACS_5162 ++ 123 :: extra)) = some (R35ACA_5162, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999997)) R35ACS_5162 123 R35ACA_5162 R35Ahclosed_5162

def R35ACS_5163 : List Nat := [123, 34, 105, 110, 100, 101, 120, 34, 58, 48, 44, 34, 110, 97, 109, 101, 34, 58, 110, 117, 108, 108, 44, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 57, 44, 34, 99, 111, 108, 34, 58, 53, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 57, 44, 34, 99, 111, 108, 34, 58, 53, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 44, 34, 109, 117, 116, 97, 98, 108, 101, 34, 58, 116, 114, 117, 101, 44, 34, 98, 111, 114, 114, 111, 119, 99, 107, 95, 99, 111, 110, 115, 116, 114, 97, 105, 110, 116, 115, 34, 58, 91, 93, 44, 34, 100, 114, 111, 112, 95, 102, 108, 97, 103, 95, 102, 111, 114, 34, 58, 110, 117, 108, 108, 125]
def R35ACA_5163 : (Unit) := (())
theorem R35Ahclosed_5163 : (cSkipVal 999997 (R35ACS_5163 ++ [44])) = some (R35ACA_5163, [44]) := by rfl
theorem hlift_R35A_5163 : ∀ extra : List Nat, (cSkipVal 999997 (R35ACS_5163 ++ 44 :: extra)) = some (R35ACA_5163, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999997) R35ACS_5163 44 R35ACA_5163 R35Ahclosed_5163

def R35ACS_5164 : List Nat := []
def R35ACA_5164 : (Unit) := (())
theorem R35Ahclosed_5164 : ((sSkipWsM (999997)) (R35ACS_5164 ++ [44])) = some (R35ACA_5164, [44]) := by rfl
theorem hlift_R35A_5164 : ∀ extra : List Nat, ((sSkipWsM (999997)) (R35ACS_5164 ++ 44 :: extra)) = some (R35ACA_5164, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999997)) R35ACS_5164 44 R35ACA_5164 R35Ahclosed_5164

def R35ACS_5165 : List Nat := []
def R35ACA_5165 : (Unit) := (())
theorem R35Ahclosed_5165 : ((sSkipWsM (999996)) (R35ACS_5165 ++ [123])) = some (R35ACA_5165, [123]) := by rfl
theorem hlift_R35A_5165 : ∀ extra : List Nat, ((sSkipWsM (999996)) (R35ACS_5165 ++ 123 :: extra)) = some (R35ACA_5165, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999996)) R35ACS_5165 123 R35ACA_5165 R35Ahclosed_5165

def R35ACS_5166 : List Nat := [123, 34, 105, 110, 100, 101, 120, 34, 58, 49, 44, 34, 110, 97, 109, 101, 34, 58, 110, 117, 108, 108, 44, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 57, 44, 34, 99, 111, 108, 34, 58, 53, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 57, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 49, 52, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 123, 34, 86, 97, 114, 34, 58, 123, 34, 70, 114, 101, 101, 34, 58, 48, 125, 125, 44, 123, 34, 86, 97, 114, 34, 58, 123, 34, 70, 114, 101, 101, 34, 58, 49, 125, 125, 44, 123, 34, 86, 97, 114, 34, 58, 123, 34, 70, 114, 101, 101, 34, 58, 50, 125, 125, 44, 123, 34, 86, 97, 114, 34, 58, 123, 34, 70, 114, 101, 101, 34, 58, 51, 125, 125, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 44, 34, 109, 117, 116, 97, 98, 108, 101, 34, 58, 116, 114, 117, 101, 44, 34, 98, 111, 114, 114, 111, 119, 99, 107, 95, 99, 111, 110, 115, 116, 114, 97, 105, 110, 116, 115, 34, 58, 91, 93, 44, 34, 100, 114, 111, 112, 95, 102, 108, 97, 103, 95, 102, 111, 114, 34, 58, 110, 117, 108, 108, 125]
def R35ACA_5166 : (Unit) := (())
theorem R35Ahclosed_5166 : (cSkipVal 999996 (R35ACS_5166 ++ [44])) = some (R35ACA_5166, [44]) := by rfl
theorem hlift_R35A_5166 : ∀ extra : List Nat, (cSkipVal 999996 (R35ACS_5166 ++ 44 :: extra)) = some (R35ACA_5166, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999996) R35ACS_5166 44 R35ACA_5166 R35Ahclosed_5166

def R35ACS_5167 : List Nat := []
def R35ACA_5167 : (Unit) := (())
theorem R35Ahclosed_5167 : ((sSkipWsM (999996)) (R35ACS_5167 ++ [44])) = some (R35ACA_5167, [44]) := by rfl
theorem hlift_R35A_5167 : ∀ extra : List Nat, ((sSkipWsM (999996)) (R35ACS_5167 ++ 44 :: extra)) = some (R35ACA_5167, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999996)) R35ACS_5167 44 R35ACA_5167 R35Ahclosed_5167

end MirAlloc
