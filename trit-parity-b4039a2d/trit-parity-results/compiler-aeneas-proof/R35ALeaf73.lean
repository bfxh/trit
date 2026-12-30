import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1168 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_1168 : (Unit) := (())
theorem R35Ahclosed_1168 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999865)) (R35ACS_1168 ++ [58])) = some (R35ACA_1168, [58]) := by rfl
theorem hlift_R35A_1168 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999865)) (R35ACS_1168 ++ 58 :: extra)) = some (R35ACA_1168, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999865)) R35ACS_1168 58 R35ACA_1168 R35Ahclosed_1168

def R35ACS_1169 : List Nat := [58]
def R35ACA_1169 : (Unit) := (())
theorem R35Ahclosed_1169 : ((sExpectLitM [58] (999865)) (R35ACS_1169 ++ [123])) = some (R35ACA_1169, [123]) := by rfl
theorem hlift_R35A_1169 : ∀ extra : List Nat, ((sExpectLitM [58] (999865)) (R35ACS_1169 ++ 123 :: extra)) = some (R35ACA_1169, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999865)) R35ACS_1169 123 R35ACA_1169 R35Ahclosed_1169

def R35ACS_1170 : List Nat := []
def R35ACA_1170 : (Unit) := (())
theorem R35Ahclosed_1170 : ((sSkipWsM (999864)) (R35ACS_1170 ++ [123])) = some (R35ACA_1170, [123]) := by rfl
theorem hlift_R35A_1170 : ∀ extra : List Nat, ((sSkipWsM (999864)) (R35ACS_1170 ++ 123 :: extra)) = some (R35ACA_1170, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999864)) R35ACS_1170 123 R35ACA_1170 R35Ahclosed_1170

def R35ACS_1171 : List Nat := [123]
def R35ACA_1171 : (Unit) := (())
theorem R35Ahclosed_1171 : ((sExpectLitM [123] (999864)) (R35ACS_1171 ++ [34])) = some (R35ACA_1171, [34]) := by rfl
theorem hlift_R35A_1171 : ∀ extra : List Nat, ((sExpectLitM [123] (999864)) (R35ACS_1171 ++ 34 :: extra)) = some (R35ACA_1171, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999864)) R35ACS_1171 34 R35ACA_1171 R35Ahclosed_1171

def R35ACS_1172 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_1172 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_1172 : (cStrBytes 999864 (R35ACS_1172 ++ [58])) = some (R35ACA_1172, [58]) := by rfl
theorem hlift_R35A_1172 : ∀ extra : List Nat, (cStrBytes 999864 (R35ACS_1172 ++ 58 :: extra)) = some (R35ACA_1172, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999864) R35ACS_1172 58 R35ACA_1172 R35Ahclosed_1172

def R35ACS_1173 : List Nat := [58]
def R35ACA_1173 : (Unit) := (())
theorem R35Ahclosed_1173 : ((sExpectLitM [58] (999864)) (R35ACS_1173 ++ [123])) = some (R35ACA_1173, [123]) := by rfl
theorem hlift_R35A_1173 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_1173 ++ 123 :: extra)) = some (R35ACA_1173, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_1173 123 R35ACA_1173 R35Ahclosed_1173

def R35ACS_1174 : List Nat := [123]
def R35ACA_1174 : (Unit) := (())
theorem R35Ahclosed_1174 : ((sExpectLitM [123] (999864)) (R35ACS_1174 ++ [34])) = some (R35ACA_1174, [34]) := by rfl
theorem hlift_R35A_1174 : ∀ extra : List Nat, ((sExpectLitM [123] (999864)) (R35ACS_1174 ++ 34 :: extra)) = some (R35ACA_1174, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999864)) R35ACS_1174 34 R35ACA_1174 R35Ahclosed_1174

def R35ACS_1175 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_1175 : (Unit) := (())
theorem R35Ahclosed_1175 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999864)) (R35ACS_1175 ++ [58])) = some (R35ACA_1175, [58]) := by rfl
theorem hlift_R35A_1175 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999864)) (R35ACS_1175 ++ 58 :: extra)) = some (R35ACA_1175, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999864)) R35ACS_1175 58 R35ACA_1175 R35Ahclosed_1175

def R35ACS_1176 : List Nat := [58]
def R35ACA_1176 : (Unit) := (())
theorem R35Ahclosed_1176 : ((sExpectLitM [58] (999864)) (R35ACS_1176 ++ [123])) = some (R35ACA_1176, [123]) := by rfl
theorem hlift_R35A_1176 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_1176 ++ 123 :: extra)) = some (R35ACA_1176, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_1176 123 R35ACA_1176 R35Ahclosed_1176

def R35ACS_1177 : List Nat := [123]
def R35ACA_1177 : (Unit) := (())
theorem R35Ahclosed_1177 : ((sExpectLitM [123] (999864)) (R35ACS_1177 ++ [34])) = some (R35ACA_1177, [34]) := by rfl
theorem hlift_R35A_1177 : ∀ extra : List Nat, ((sExpectLitM [123] (999864)) (R35ACS_1177 ++ 34 :: extra)) = some (R35ACA_1177, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999864)) R35ACS_1177 34 R35ACA_1177 R35Ahclosed_1177

def R35ACS_1178 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_1178 : (Unit) := (())
theorem R35Ahclosed_1178 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999864)) (R35ACS_1178 ++ [58])) = some (R35ACA_1178, [58]) := by rfl
theorem hlift_R35A_1178 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999864)) (R35ACS_1178 ++ 58 :: extra)) = some (R35ACA_1178, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999864)) R35ACS_1178 58 R35ACA_1178 R35Ahclosed_1178

def R35ACS_1179 : List Nat := [58]
def R35ACA_1179 : (Unit) := (())
theorem R35Ahclosed_1179 : ((sExpectLitM [58] (999864)) (R35ACS_1179 ++ [123])) = some (R35ACA_1179, [123]) := by rfl
theorem hlift_R35A_1179 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_1179 ++ 123 :: extra)) = some (R35ACA_1179, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_1179 123 R35ACA_1179 R35Ahclosed_1179

def R35ACS_1180 : List Nat := [123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 51, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 57, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 125]
def R35ACA_1180 : (CScrutinee) := ((CScrutinee.csDisc (CPlace.mk 3 [])))
theorem R35Ahclosed_1180 : (cScr 999864 (R35ACS_1180 ++ [44])) = some (R35ACA_1180, [44]) := by rfl
theorem hlift_R35A_1180 : ∀ extra : List Nat, (cScr 999864 (R35ACS_1180 ++ 44 :: extra)) = some (R35ACA_1180, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999864) R35ACS_1180 44 R35ACA_1180 R35Ahclosed_1180

def R35ACS_1181 : List Nat := [44]
def R35ACA_1181 : (Unit) := (())
theorem R35Ahclosed_1181 : ((sExpectLitM [44] (999864)) (R35ACS_1181 ++ [34])) = some (R35ACA_1181, [34]) := by rfl
theorem hlift_R35A_1181 : ∀ extra : List Nat, ((sExpectLitM [44] (999864)) (R35ACS_1181 ++ 34 :: extra)) = some (R35ACA_1181, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999864)) R35ACS_1181 34 R35ACA_1181 R35Ahclosed_1181

def R35ACS_1182 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_1182 : (Unit) := (())
theorem R35Ahclosed_1182 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) (R35ACS_1182 ++ [58])) = some (R35ACA_1182, [58]) := by rfl
theorem hlift_R35A_1182 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) (R35ACS_1182 ++ 58 :: extra)) = some (R35ACA_1182, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) R35ACS_1182 58 R35ACA_1182 R35Ahclosed_1182

def R35ACS_1183 : List Nat := [58]
def R35ACA_1183 : (Unit) := (())
theorem R35Ahclosed_1183 : ((sExpectLitM [58] (999864)) (R35ACS_1183 ++ [91])) = some (R35ACA_1183, [91]) := by rfl
theorem hlift_R35A_1183 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_1183 ++ 91 :: extra)) = some (R35ACA_1183, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_1183 91 R35ACA_1183 R35Ahclosed_1183

end MirAlloc
