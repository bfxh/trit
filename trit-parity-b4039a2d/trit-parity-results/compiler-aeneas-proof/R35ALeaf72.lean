import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1152 : List Nat := []
def R35ACA_1152 : (Unit) := (())
theorem R35Ahclosed_1152 : (sSkipWsM 999868 (R35ACS_1152 ++ [123])) = some (R35ACA_1152, [123]) := by rfl
theorem hlift_R35A_1152 : ∀ extra : List Nat, (sSkipWsM 999868 (R35ACS_1152 ++ 123 :: extra)) = some (R35ACA_1152, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999868) R35ACS_1152 123 R35ACA_1152 R35Ahclosed_1152

def R35ACS_1153 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 48, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 48, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 52, 56, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 114, 114, 111, 119, 99, 107, 34, 58, 123, 34, 70, 97, 107, 101, 82, 101, 97, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 52, 57, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 125, 125, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1153 : (CStmt) := ((CStmt.mk 483 CStKind.ckBorrowck))
theorem R35Ahclosed_1153 : (cStmt 999868 (R35ACS_1153 ++ [44])) = some (R35ACA_1153, [44]) := by rfl
theorem hlift_R35A_1153 : ∀ extra : List Nat, (cStmt 999868 (R35ACS_1153 ++ 44 :: extra)) = some (R35ACA_1153, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999868) R35ACS_1153 44 R35ACA_1153 R35Ahclosed_1153

def R35ACS_1154 : List Nat := []
def R35ACA_1154 : (Unit) := (())
theorem R35Ahclosed_1154 : (sSkipWsM 999868 (R35ACS_1154 ++ [44])) = some (R35ACA_1154, [44]) := by rfl
theorem hlift_R35A_1154 : ∀ extra : List Nat, (sSkipWsM 999868 (R35ACS_1154 ++ 44 :: extra)) = some (R35ACA_1154, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999868) R35ACS_1154 44 R35ACA_1154 R35Ahclosed_1154

def R35ACS_1155 : List Nat := []
def R35ACA_1155 : (Unit) := (())
theorem R35Ahclosed_1155 : (sSkipWsM 999867 (R35ACS_1155 ++ [123])) = some (R35ACA_1155, [123]) := by rfl
theorem hlift_R35A_1155 : ∀ extra : List Nat, (sSkipWsM 999867 (R35ACS_1155 ++ 123 :: extra)) = some (R35ACA_1155, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999867) R35ACS_1155 123 R35ACA_1155 R35Ahclosed_1155

def R35ACS_1156 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 49, 44, 34, 99, 111, 108, 34, 58, 50, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 51, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 52, 56, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 53, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1156 : (CStmt) := ((CStmt.mk 484 (CStKind.ckStorageLive 55)))
theorem R35Ahclosed_1156 : (cStmt 999867 (R35ACS_1156 ++ [44])) = some (R35ACA_1156, [44]) := by rfl
theorem hlift_R35A_1156 : ∀ extra : List Nat, (cStmt 999867 (R35ACS_1156 ++ 44 :: extra)) = some (R35ACA_1156, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999867) R35ACS_1156 44 R35ACA_1156 R35Ahclosed_1156

def R35ACS_1157 : List Nat := []
def R35ACA_1157 : (Unit) := (())
theorem R35Ahclosed_1157 : (sSkipWsM 999867 (R35ACS_1157 ++ [44])) = some (R35ACA_1157, [44]) := by rfl
theorem hlift_R35A_1157 : ∀ extra : List Nat, (sSkipWsM 999867 (R35ACS_1157 ++ 44 :: extra)) = some (R35ACA_1157, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999867) R35ACS_1157 44 R35ACA_1157 R35Ahclosed_1157

def R35ACS_1158 : List Nat := []
def R35ACA_1158 : (Unit) := (())
theorem R35Ahclosed_1158 : (sSkipWsM 999866 (R35ACS_1158 ++ [123])) = some (R35ACA_1158, [123]) := by rfl
theorem hlift_R35A_1158 : ∀ extra : List Nat, (sSkipWsM 999866 (R35ACS_1158 ++ 123 :: extra)) = some (R35ACA_1158, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999866) R35ACS_1158 123 R35ACA_1158 R35Ahclosed_1158

def R35ACS_1159 : List Nat := [123]
def R35ACA_1159 : (Unit) := (())
theorem R35Ahclosed_1159 : ((sExpectLitM [123] (999865)) (R35ACS_1159 ++ [34])) = some (R35ACA_1159, [34]) := by rfl
theorem hlift_R35A_1159 : ∀ extra : List Nat, ((sExpectLitM [123] (999865)) (R35ACS_1159 ++ 34 :: extra)) = some (R35ACA_1159, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999865)) R35ACS_1159 34 R35ACA_1159 R35Ahclosed_1159

def R35ACS_1160 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_1160 : (Unit) := (())
theorem R35Ahclosed_1160 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999865)) (R35ACS_1160 ++ [58])) = some (R35ACA_1160, [58]) := by rfl
theorem hlift_R35A_1160 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999865)) (R35ACS_1160 ++ 58 :: extra)) = some (R35ACA_1160, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999865)) R35ACS_1160 58 R35ACA_1160 R35Ahclosed_1160

def R35ACS_1161 : List Nat := [58]
def R35ACA_1161 : (Unit) := (())
theorem R35Ahclosed_1161 : ((sExpectLitM [58] (999865)) (R35ACS_1161 ++ [123])) = some (R35ACA_1161, [123]) := by rfl
theorem hlift_R35A_1161 : ∀ extra : List Nat, ((sExpectLitM [58] (999865)) (R35ACS_1161 ++ 123 :: extra)) = some (R35ACA_1161, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999865)) R35ACS_1161 123 R35ACA_1161 R35Ahclosed_1161

def R35ACS_1162 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 49, 44, 34, 99, 111, 108, 34, 58, 50, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 50, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_1162 : (Unit) := (())
theorem R35Ahclosed_1162 : (cSkipVal 999865 (R35ACS_1162 ++ [44])) = some (R35ACA_1162, [44]) := by rfl
theorem hlift_R35A_1162 : ∀ extra : List Nat, (cSkipVal 999865 (R35ACS_1162 ++ 44 :: extra)) = some (R35ACA_1162, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999865) R35ACS_1162 44 R35ACA_1162 R35Ahclosed_1162

def R35ACS_1163 : List Nat := [44]
def R35ACA_1163 : (Unit) := (())
theorem R35Ahclosed_1163 : ((sExpectLitM [44] (999865)) (R35ACS_1163 ++ [34])) = some (R35ACA_1163, [34]) := by rfl
theorem hlift_R35A_1163 : ∀ extra : List Nat, ((sExpectLitM [44] (999865)) (R35ACS_1163 ++ 34 :: extra)) = some (R35ACA_1163, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999865)) R35ACS_1163 34 R35ACA_1163 R35Ahclosed_1163

def R35ACS_1164 : List Nat := [34, 105, 100, 34]
def R35ACA_1164 : (Unit) := (())
theorem R35Ahclosed_1164 : ((sExpectLitM [34, 105, 100, 34] (999865)) (R35ACS_1164 ++ [58])) = some (R35ACA_1164, [58]) := by rfl
theorem hlift_R35A_1164 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999865)) (R35ACS_1164 ++ 58 :: extra)) = some (R35ACA_1164, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999865)) R35ACS_1164 58 R35ACA_1164 R35Ahclosed_1164

def R35ACS_1165 : List Nat := [58]
def R35ACA_1165 : (Unit) := (())
theorem R35Ahclosed_1165 : ((sExpectLitM [58] (999865)) (R35ACS_1165 ++ [54])) = some (R35ACA_1165, [54]) := by rfl
theorem hlift_R35A_1165 : ∀ extra : List Nat, ((sExpectLitM [58] (999865)) (R35ACS_1165 ++ 54 :: extra)) = some (R35ACA_1165, 54 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999865)) R35ACS_1165 54 R35ACA_1165 R35Ahclosed_1165

def R35ACS_1166 : List Nat := [54, 49, 56]
def R35ACA_1166 : (Nat) := (618)
theorem R35Ahclosed_1166 : (cNat 999865 (R35ACS_1166 ++ [44])) = some (R35ACA_1166, [44]) := by rfl
theorem hlift_R35A_1166 : ∀ extra : List Nat, (cNat 999865 (R35ACS_1166 ++ 44 :: extra)) = some (R35ACA_1166, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999865) R35ACS_1166 44 R35ACA_1166 R35Ahclosed_1166

def R35ACS_1167 : List Nat := [44]
def R35ACA_1167 : (Unit) := (())
theorem R35Ahclosed_1167 : ((sExpectLitM [44] (999865)) (R35ACS_1167 ++ [34])) = some (R35ACA_1167, [34]) := by rfl
theorem hlift_R35A_1167 : ∀ extra : List Nat, ((sExpectLitM [44] (999865)) (R35ACS_1167 ++ 34 :: extra)) = some (R35ACA_1167, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999865)) R35ACS_1167 34 R35ACA_1167 R35Ahclosed_1167

end MirAlloc
