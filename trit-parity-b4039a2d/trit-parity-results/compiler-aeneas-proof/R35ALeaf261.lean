import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4176 : List Nat := [58]
def R35ACA_4176 : (Unit) := (())
theorem R35Ahclosed_4176 : ((sExpectLitM [58] (999986)) (R35ACS_4176 ++ [51])) = some (R35ACA_4176, [51]) := by rfl
theorem hlift_R35A_4176 : ∀ extra : List Nat, ((sExpectLitM [58] (999986)) (R35ACS_4176 ++ 51 :: extra)) = some (R35ACA_4176, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999986)) R35ACS_4176 51 R35ACA_4176 R35Ahclosed_4176

def R35ACS_4177 : List Nat := [51, 50, 54]
def R35ACA_4177 : (Nat) := (326)
theorem R35Ahclosed_4177 : (cNat 999986 (R35ACS_4177 ++ [44])) = some (R35ACA_4177, [44]) := by rfl
theorem hlift_R35A_4177 : ∀ extra : List Nat, (cNat 999986 (R35ACS_4177 ++ 44 :: extra)) = some (R35ACA_4177, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999986) R35ACS_4177 44 R35ACA_4177 R35Ahclosed_4177

def R35ACS_4178 : List Nat := [44]
def R35ACA_4178 : (Unit) := (())
theorem R35Ahclosed_4178 : ((sExpectLitM [44] (999986)) (R35ACS_4178 ++ [34])) = some (R35ACA_4178, [34]) := by rfl
theorem hlift_R35A_4178 : ∀ extra : List Nat, ((sExpectLitM [44] (999986)) (R35ACS_4178 ++ 34 :: extra)) = some (R35ACA_4178, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999986)) R35ACS_4178 34 R35ACA_4178 R35Ahclosed_4178

def R35ACS_4179 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_4179 : (Unit) := (())
theorem R35Ahclosed_4179 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999986)) (R35ACS_4179 ++ [58])) = some (R35ACA_4179, [58]) := by rfl
theorem hlift_R35A_4179 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999986)) (R35ACS_4179 ++ 58 :: extra)) = some (R35ACA_4179, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999986)) R35ACS_4179 58 R35ACA_4179 R35Ahclosed_4179

def R35ACS_4180 : List Nat := [58]
def R35ACA_4180 : (Unit) := (())
theorem R35Ahclosed_4180 : ((sExpectLitM [58] (999986)) (R35ACS_4180 ++ [91])) = some (R35ACA_4180, [91]) := by rfl
theorem hlift_R35A_4180 : ∀ extra : List Nat, ((sExpectLitM [58] (999986)) (R35ACS_4180 ++ 91 :: extra)) = some (R35ACA_4180, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999986)) R35ACS_4180 91 R35ACA_4180 R35Ahclosed_4180

def R35ACS_4181 : List Nat := [91]
def R35ACA_4181 : (Unit) := (())
theorem R35Ahclosed_4181 : ((sExpectLitM [91] (999986)) (R35ACS_4181 ++ [93])) = some (R35ACA_4181, [93]) := by rfl
theorem hlift_R35A_4181 : ∀ extra : List Nat, ((sExpectLitM [91] (999986)) (R35ACS_4181 ++ 93 :: extra)) = some (R35ACA_4181, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999986)) R35ACS_4181 93 R35ACA_4181 R35Ahclosed_4181

def R35ACS_4182 : List Nat := []
def R35ACA_4182 : (Unit) := (())
theorem R35Ahclosed_4182 : (sSkipWsM 999985 (R35ACS_4182 ++ [93])) = some (R35ACA_4182, [93]) := by rfl
theorem hlift_R35A_4182 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_4182 ++ 93 :: extra)) = some (R35ACA_4182, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_4182 93 R35ACA_4182 R35Ahclosed_4182

def R35ACS_4183 : List Nat := [125]
def R35ACA_4183 : (Unit) := (())
theorem R35Ahclosed_4183 : ((sExpectLitM [125] (999986)) (R35ACS_4183 ++ [44])) = some (R35ACA_4183, [44]) := by rfl
theorem hlift_R35A_4183 : ∀ extra : List Nat, ((sExpectLitM [125] (999986)) (R35ACS_4183 ++ 44 :: extra)) = some (R35ACA_4183, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999986)) R35ACS_4183 44 R35ACA_4183 R35Ahclosed_4183

def R35ACS_4184 : List Nat := []
def R35ACA_4184 : (Unit) := (())
theorem R35Ahclosed_4184 : (sSkipWsM 999987 (R35ACS_4184 ++ [44])) = some (R35ACA_4184, [44]) := by rfl
theorem hlift_R35A_4184 : ∀ extra : List Nat, (sSkipWsM 999987 (R35ACS_4184 ++ 44 :: extra)) = some (R35ACA_4184, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999987) R35ACS_4184 44 R35ACA_4184 R35Ahclosed_4184

def R35ACS_4185 : List Nat := []
def R35ACA_4185 : (Unit) := (())
theorem R35Ahclosed_4185 : (sSkipWsM 999986 (R35ACS_4185 ++ [123])) = some (R35ACA_4185, [123]) := by rfl
theorem hlift_R35A_4185 : ∀ extra : List Nat, (sSkipWsM 999986 (R35ACS_4185 ++ 123 :: extra)) = some (R35ACA_4185, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999986) R35ACS_4185 123 R35ACA_4185 R35Ahclosed_4185

def R35ACS_4186 : List Nat := [123]
def R35ACA_4186 : (Unit) := (())
theorem R35Ahclosed_4186 : ((sExpectLitM [123] (999985)) (R35ACS_4186 ++ [34])) = some (R35ACA_4186, [34]) := by rfl
theorem hlift_R35A_4186 : ∀ extra : List Nat, ((sExpectLitM [123] (999985)) (R35ACS_4186 ++ 34 :: extra)) = some (R35ACA_4186, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999985)) R35ACS_4186 34 R35ACA_4186 R35Ahclosed_4186

def R35ACS_4187 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4187 : (Unit) := (())
theorem R35Ahclosed_4187 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999985)) (R35ACS_4187 ++ [58])) = some (R35ACA_4187, [58]) := by rfl
theorem hlift_R35A_4187 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999985)) (R35ACS_4187 ++ 58 :: extra)) = some (R35ACA_4187, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999985)) R35ACS_4187 58 R35ACA_4187 R35Ahclosed_4187

def R35ACS_4188 : List Nat := [58]
def R35ACA_4188 : (Unit) := (())
theorem R35Ahclosed_4188 : ((sExpectLitM [58] (999985)) (R35ACS_4188 ++ [123])) = some (R35ACA_4188, [123]) := by rfl
theorem hlift_R35A_4188 : ∀ extra : List Nat, ((sExpectLitM [58] (999985)) (R35ACS_4188 ++ 123 :: extra)) = some (R35ACA_4188, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999985)) R35ACS_4188 123 R35ACA_4188 R35Ahclosed_4188

def R35ACS_4189 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4189 : (Unit) := (())
theorem R35Ahclosed_4189 : (cSkipVal 999985 (R35ACS_4189 ++ [44])) = some (R35ACA_4189, [44]) := by rfl
theorem hlift_R35A_4189 : ∀ extra : List Nat, (cSkipVal 999985 (R35ACS_4189 ++ 44 :: extra)) = some (R35ACA_4189, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999985) R35ACS_4189 44 R35ACA_4189 R35Ahclosed_4189

def R35ACS_4190 : List Nat := [44]
def R35ACA_4190 : (Unit) := (())
theorem R35Ahclosed_4190 : ((sExpectLitM [44] (999985)) (R35ACS_4190 ++ [34])) = some (R35ACA_4190, [34]) := by rfl
theorem hlift_R35A_4190 : ∀ extra : List Nat, ((sExpectLitM [44] (999985)) (R35ACS_4190 ++ 34 :: extra)) = some (R35ACA_4190, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999985)) R35ACS_4190 34 R35ACA_4190 R35Ahclosed_4190

def R35ACS_4191 : List Nat := [34, 105, 100, 34]
def R35ACA_4191 : (Unit) := (())
theorem R35Ahclosed_4191 : ((sExpectLitM [34, 105, 100, 34] (999985)) (R35ACS_4191 ++ [58])) = some (R35ACA_4191, [58]) := by rfl
theorem hlift_R35A_4191 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999985)) (R35ACS_4191 ++ 58 :: extra)) = some (R35ACA_4191, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999985)) R35ACS_4191 58 R35ACA_4191 R35Ahclosed_4191

end MirAlloc
