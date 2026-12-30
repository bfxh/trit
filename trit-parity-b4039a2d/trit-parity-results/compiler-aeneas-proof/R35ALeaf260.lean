import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4160 : List Nat := [44]
def R35ACA_4160 : (Unit) := (())
theorem R35Ahclosed_4160 : ((sExpectLitM [44] (999988)) (R35ACS_4160 ++ [34])) = some (R35ACA_4160, [34]) := by rfl
theorem hlift_R35A_4160 : ∀ extra : List Nat, ((sExpectLitM [44] (999988)) (R35ACS_4160 ++ 34 :: extra)) = some (R35ACA_4160, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999988)) R35ACS_4160 34 R35ACA_4160 R35Ahclosed_4160

def R35ACS_4161 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_4161 : (Unit) := (())
theorem R35Ahclosed_4161 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999988)) (R35ACS_4161 ++ [58])) = some (R35ACA_4161, [58]) := by rfl
theorem hlift_R35A_4161 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999988)) (R35ACS_4161 ++ 58 :: extra)) = some (R35ACA_4161, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999988)) R35ACS_4161 58 R35ACA_4161 R35Ahclosed_4161

def R35ACS_4162 : List Nat := [58]
def R35ACA_4162 : (Unit) := (())
theorem R35Ahclosed_4162 : ((sExpectLitM [58] (999988)) (R35ACS_4162 ++ [48])) = some (R35ACA_4162, [48]) := by rfl
theorem hlift_R35A_4162 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4162 ++ 48 :: extra)) = some (R35ACA_4162, 48 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4162 48 R35ACA_4162 R35Ahclosed_4162

def R35ACS_4163 : List Nat := [48]
def R35ACA_4163 : (Nat) := (0)
theorem R35Ahclosed_4163 : (cNat 999988 (R35ACS_4163 ++ [125])) = some (R35ACA_4163, [125]) := by rfl
theorem hlift_R35A_4163 : ∀ extra : List Nat, (cNat 999988 (R35ACS_4163 ++ 125 :: extra)) = some (R35ACA_4163, 125 :: extra) :=
  SMMono_lift_cons (cNat_SM 999988) R35ACS_4163 125 R35ACA_4163 R35Ahclosed_4163

def R35ACS_4164 : List Nat := [125]
def R35ACA_4164 : (Unit) := (())
theorem R35Ahclosed_4164 : ((sExpectLitM [125] (999988)) (R35ACS_4164 ++ [44])) = some (R35ACA_4164, [44]) := by rfl
theorem hlift_R35A_4164 : ∀ extra : List Nat, ((sExpectLitM [125] (999988)) (R35ACS_4164 ++ 44 :: extra)) = some (R35ACA_4164, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999988)) R35ACS_4164 44 R35ACA_4164 R35Ahclosed_4164

def R35ACS_4165 : List Nat := [44]
def R35ACA_4165 : (Unit) := (())
theorem R35Ahclosed_4165 : ((sExpectLitM [44] (999988)) (R35ACS_4165 ++ [34])) = some (R35ACA_4165, [34]) := by rfl
theorem hlift_R35A_4165 : ∀ extra : List Nat, ((sExpectLitM [44] (999988)) (R35ACS_4165 ++ 34 :: extra)) = some (R35ACA_4165, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999988)) R35ACS_4165 34 R35ACA_4165 R35Ahclosed_4165

def R35ACS_4166 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_4166 : (Unit) := (())
theorem R35Ahclosed_4166 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) (R35ACS_4166 ++ [58])) = some (R35ACA_4166, [58]) := by rfl
theorem hlift_R35A_4166 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) (R35ACS_4166 ++ 58 :: extra)) = some (R35ACA_4166, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) R35ACS_4166 58 R35ACA_4166 R35Ahclosed_4166

def R35ACS_4167 : List Nat := [58]
def R35ACA_4167 : (Unit) := (())
theorem R35Ahclosed_4167 : ((sExpectLitM [58] (999988)) (R35ACS_4167 ++ [91])) = some (R35ACA_4167, [91]) := by rfl
theorem hlift_R35A_4167 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4167 ++ 91 :: extra)) = some (R35ACA_4167, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4167 91 R35ACA_4167 R35Ahclosed_4167

def R35ACS_4168 : List Nat := [91]
def R35ACA_4168 : (Unit) := (())
theorem R35Ahclosed_4168 : ((sExpectLitM [91] (999988)) (R35ACS_4168 ++ [123])) = some (R35ACA_4168, [123]) := by rfl
theorem hlift_R35A_4168 : ∀ extra : List Nat, ((sExpectLitM [91] (999988)) (R35ACS_4168 ++ 123 :: extra)) = some (R35ACA_4168, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999988)) R35ACS_4168 123 R35ACA_4168 R35Ahclosed_4168

def R35ACS_4169 : List Nat := []
def R35ACA_4169 : (Unit) := (())
theorem R35Ahclosed_4169 : (sSkipWsM 999987 (R35ACS_4169 ++ [123])) = some (R35ACA_4169, [123]) := by rfl
theorem hlift_R35A_4169 : ∀ extra : List Nat, (sSkipWsM 999987 (R35ACS_4169 ++ 123 :: extra)) = some (R35ACA_4169, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999987) R35ACS_4169 123 R35ACA_4169 R35Ahclosed_4169

def R35ACS_4170 : List Nat := [123]
def R35ACA_4170 : (Unit) := (())
theorem R35Ahclosed_4170 : ((sExpectLitM [123] (999986)) (R35ACS_4170 ++ [34])) = some (R35ACA_4170, [34]) := by rfl
theorem hlift_R35A_4170 : ∀ extra : List Nat, ((sExpectLitM [123] (999986)) (R35ACS_4170 ++ 34 :: extra)) = some (R35ACA_4170, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999986)) R35ACS_4170 34 R35ACA_4170 R35Ahclosed_4170

def R35ACS_4171 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4171 : (Unit) := (())
theorem R35Ahclosed_4171 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999986)) (R35ACS_4171 ++ [58])) = some (R35ACA_4171, [58]) := by rfl
theorem hlift_R35A_4171 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999986)) (R35ACS_4171 ++ 58 :: extra)) = some (R35ACA_4171, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999986)) R35ACS_4171 58 R35ACA_4171 R35Ahclosed_4171

def R35ACS_4172 : List Nat := [58]
def R35ACA_4172 : (Unit) := (())
theorem R35Ahclosed_4172 : ((sExpectLitM [58] (999986)) (R35ACS_4172 ++ [123])) = some (R35ACA_4172, [123]) := by rfl
theorem hlift_R35A_4172 : ∀ extra : List Nat, ((sExpectLitM [58] (999986)) (R35ACS_4172 ++ 123 :: extra)) = some (R35ACA_4172, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999986)) R35ACS_4172 123 R35ACA_4172 R35Ahclosed_4172

def R35ACS_4173 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 49, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4173 : (Unit) := (())
theorem R35Ahclosed_4173 : (cSkipVal 999986 (R35ACS_4173 ++ [44])) = some (R35ACA_4173, [44]) := by rfl
theorem hlift_R35A_4173 : ∀ extra : List Nat, (cSkipVal 999986 (R35ACS_4173 ++ 44 :: extra)) = some (R35ACA_4173, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999986) R35ACS_4173 44 R35ACA_4173 R35Ahclosed_4173

def R35ACS_4174 : List Nat := [44]
def R35ACA_4174 : (Unit) := (())
theorem R35Ahclosed_4174 : ((sExpectLitM [44] (999986)) (R35ACS_4174 ++ [34])) = some (R35ACA_4174, [34]) := by rfl
theorem hlift_R35A_4174 : ∀ extra : List Nat, ((sExpectLitM [44] (999986)) (R35ACS_4174 ++ 34 :: extra)) = some (R35ACA_4174, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999986)) R35ACS_4174 34 R35ACA_4174 R35Ahclosed_4174

def R35ACS_4175 : List Nat := [34, 105, 100, 34]
def R35ACA_4175 : (Unit) := (())
theorem R35Ahclosed_4175 : ((sExpectLitM [34, 105, 100, 34] (999986)) (R35ACS_4175 ++ [58])) = some (R35ACA_4175, [58]) := by rfl
theorem hlift_R35A_4175 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999986)) (R35ACS_4175 ++ 58 :: extra)) = some (R35ACA_4175, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999986)) R35ACS_4175 58 R35ACA_4175 R35Ahclosed_4175

end MirAlloc
