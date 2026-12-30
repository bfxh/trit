import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5248 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 53, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_5248 : (Unit) := (())
theorem R35Ahclosed_5248 : (cSkipVal 999999 (R35ACS_5248 ++ [44])) = some (R35ACA_5248, [44]) := by rfl
theorem hlift_R35A_5248 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5248 ++ 44 :: extra)) = some (R35ACA_5248, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5248 44 R35ACA_5248 R35Ahclosed_5248

def R35ACS_5249 : List Nat := [44]
def R35ACA_5249 : (Unit) := (())
theorem R35Ahclosed_5249 : ((sExpectLitM [44] (999999)) (R35ACS_5249 ++ [34])) = some (R35ACA_5249, [34]) := by rfl
theorem hlift_R35A_5249 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5249 ++ 34 :: extra)) = some (R35ACA_5249, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5249 34 R35ACA_5249 R35Ahclosed_5249

def R35ACS_5250 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_5250 : (Unit) := (())
theorem R35Ahclosed_5250 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5250 ++ [58])) = some (R35ACA_5250, [58]) := by rfl
theorem hlift_R35A_5250 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_5250 ++ 58 :: extra)) = some (R35ACA_5250, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_5250 58 R35ACA_5250 R35Ahclosed_5250

def R35ACS_5251 : List Nat := [58]
def R35ACA_5251 : (Unit) := (())
theorem R35Ahclosed_5251 : ((sExpectLitM [58] (999999)) (R35ACS_5251 ++ [49])) = some (R35ACA_5251, [49]) := by rfl
theorem hlift_R35A_5251 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5251 ++ 49 :: extra)) = some (R35ACA_5251, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5251 49 R35ACA_5251 R35Ahclosed_5251

def R35ACS_5252 : List Nat := [49, 53]
def R35ACA_5252 : (Unit) := (())
theorem R35Ahclosed_5252 : (cSkipVal 999999 (R35ACS_5252 ++ [44])) = some (R35ACA_5252, [44]) := by rfl
theorem hlift_R35A_5252 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5252 ++ 44 :: extra)) = some (R35ACA_5252, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5252 44 R35ACA_5252 R35Ahclosed_5252

def R35ACS_5253 : List Nat := [44]
def R35ACA_5253 : (Unit) := (())
theorem R35Ahclosed_5253 : ((sExpectLitM [44] (999999)) (R35ACS_5253 ++ [34])) = some (R35ACA_5253, [34]) := by rfl
theorem hlift_R35A_5253 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5253 ++ 34 :: extra)) = some (R35ACA_5253, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5253 34 R35ACA_5253 R35Ahclosed_5253

def R35ACS_5254 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_5254 : (Unit) := (())
theorem R35Ahclosed_5254 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5254 ++ [58])) = some (R35ACA_5254, [58]) := by rfl
theorem hlift_R35A_5254 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5254 ++ 58 :: extra)) = some (R35ACA_5254, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_5254 58 R35ACA_5254 R35Ahclosed_5254

def R35ACS_5255 : List Nat := [58]
def R35ACA_5255 : (Unit) := (())
theorem R35Ahclosed_5255 : ((sExpectLitM [58] (999999)) (R35ACS_5255 ++ [123])) = some (R35ACA_5255, [123]) := by rfl
theorem hlift_R35A_5255 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5255 ++ 123 :: extra)) = some (R35ACA_5255, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5255 123 R35ACA_5255 R35Ahclosed_5255

def R35ACS_5256 : List Nat := [123]
def R35ACA_5256 : (Unit) := (())
theorem R35Ahclosed_5256 : ((sExpectLitM [123] (999999)) (R35ACS_5256 ++ [34])) = some (R35ACA_5256, [34]) := by rfl
theorem hlift_R35A_5256 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5256 ++ 34 :: extra)) = some (R35ACA_5256, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5256 34 R35ACA_5256 R35Ahclosed_5256

def R35ACS_5257 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_5257 : (Unit) := (())
theorem R35Ahclosed_5257 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5257 ++ [58])) = some (R35ACA_5257, [58]) := by rfl
theorem hlift_R35A_5257 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_5257 ++ 58 :: extra)) = some (R35ACA_5257, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_5257 58 R35ACA_5257 R35Ahclosed_5257

def R35ACS_5258 : List Nat := [58]
def R35ACA_5258 : (Unit) := (())
theorem R35Ahclosed_5258 : ((sExpectLitM [58] (999999)) (R35ACS_5258 ++ [50])) = some (R35ACA_5258, [50]) := by rfl
theorem hlift_R35A_5258 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5258 ++ 50 :: extra)) = some (R35ACA_5258, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5258 50 R35ACA_5258 R35Ahclosed_5258

def R35ACS_5259 : List Nat := [50]
def R35ACA_5259 : (Nat) := (2)
theorem R35Ahclosed_5259 : (cNat 999999 (R35ACS_5259 ++ [44])) = some (R35ACA_5259, [44]) := by rfl
theorem hlift_R35A_5259 : ∀ extra : List Nat, (cNat 999999 (R35ACS_5259 ++ 44 :: extra)) = some (R35ACA_5259, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999999) R35ACS_5259 44 R35ACA_5259 R35Ahclosed_5259

def R35ACS_5260 : List Nat := [44]
def R35ACA_5260 : (Unit) := (())
theorem R35Ahclosed_5260 : ((sExpectLitM [44] (999999)) (R35ACS_5260 ++ [34])) = some (R35ACA_5260, [34]) := by rfl
theorem hlift_R35A_5260 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5260 ++ 34 :: extra)) = some (R35ACA_5260, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5260 34 R35ACA_5260 R35Ahclosed_5260

def R35ACS_5261 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_5261 : (Unit) := (())
theorem R35Ahclosed_5261 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5261 ++ [58])) = some (R35ACA_5261, [58]) := by rfl
theorem hlift_R35A_5261 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_5261 ++ 58 :: extra)) = some (R35ACA_5261, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_5261 58 R35ACA_5261 R35Ahclosed_5261

def R35ACS_5262 : List Nat := [58]
def R35ACA_5262 : (Unit) := (())
theorem R35Ahclosed_5262 : ((sExpectLitM [58] (999999)) (R35ACS_5262 ++ [91])) = some (R35ACA_5262, [91]) := by rfl
theorem hlift_R35A_5262 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5262 ++ 91 :: extra)) = some (R35ACA_5262, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5262 91 R35ACA_5262 R35Ahclosed_5262

def R35ACS_5263 : List Nat := []
def R35ACA_5263 : (Unit) := (())
theorem R35Ahclosed_5263 : ((sSkipWsM (999998)) (R35ACS_5263 ++ [91])) = some (R35ACA_5263, [91]) := by rfl
theorem hlift_R35A_5263 : ∀ extra : List Nat, ((sSkipWsM (999998)) (R35ACS_5263 ++ 91 :: extra)) = some (R35ACA_5263, 91 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999998)) R35ACS_5263 91 R35ACA_5263 R35Ahclosed_5263

end MirAlloc
