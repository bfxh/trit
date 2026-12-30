import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1200 : List Nat := [44]
def R35ACA_1200 : (Unit) := (())
theorem R35Ahclosed_1200 : ((sExpectLitM [44] (999862)) (R35ACS_1200 ++ [34])) = some (R35ACA_1200, [34]) := by rfl
theorem hlift_R35A_1200 : ∀ extra : List Nat, ((sExpectLitM [44] (999862)) (R35ACS_1200 ++ 34 :: extra)) = some (R35ACA_1200, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999862)) R35ACS_1200 34 R35ACA_1200 R35Ahclosed_1200

def R35ACS_1201 : List Nat := [34, 105, 100, 34]
def R35ACA_1201 : (Unit) := (())
theorem R35Ahclosed_1201 : ((sExpectLitM [34, 105, 100, 34] (999862)) (R35ACS_1201 ++ [58])) = some (R35ACA_1201, [58]) := by rfl
theorem hlift_R35A_1201 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999862)) (R35ACS_1201 ++ 58 :: extra)) = some (R35ACA_1201, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999862)) R35ACS_1201 58 R35ACA_1201 R35Ahclosed_1201

def R35ACS_1202 : List Nat := [58]
def R35ACA_1202 : (Unit) := (())
theorem R35Ahclosed_1202 : ((sExpectLitM [58] (999862)) (R35ACS_1202 ++ [56])) = some (R35ACA_1202, [56]) := by rfl
theorem hlift_R35A_1202 : ∀ extra : List Nat, ((sExpectLitM [58] (999862)) (R35ACS_1202 ++ 56 :: extra)) = some (R35ACA_1202, 56 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999862)) R35ACS_1202 56 R35ACA_1202 R35Ahclosed_1202

def R35ACS_1203 : List Nat := [56, 53]
def R35ACA_1203 : (Nat) := (85)
theorem R35Ahclosed_1203 : (cNat 999862 (R35ACS_1203 ++ [44])) = some (R35ACA_1203, [44]) := by rfl
theorem hlift_R35A_1203 : ∀ extra : List Nat, (cNat 999862 (R35ACS_1203 ++ 44 :: extra)) = some (R35ACA_1203, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999862) R35ACS_1203 44 R35ACA_1203 R35Ahclosed_1203

def R35ACS_1204 : List Nat := [44]
def R35ACA_1204 : (Unit) := (())
theorem R35Ahclosed_1204 : ((sExpectLitM [44] (999862)) (R35ACS_1204 ++ [34])) = some (R35ACA_1204, [34]) := by rfl
theorem hlift_R35A_1204 : ∀ extra : List Nat, ((sExpectLitM [44] (999862)) (R35ACS_1204 ++ 34 :: extra)) = some (R35ACA_1204, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999862)) R35ACS_1204 34 R35ACA_1204 R35Ahclosed_1204

def R35ACS_1205 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_1205 : (Unit) := (())
theorem R35Ahclosed_1205 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999862)) (R35ACS_1205 ++ [58])) = some (R35ACA_1205, [58]) := by rfl
theorem hlift_R35A_1205 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999862)) (R35ACS_1205 ++ 58 :: extra)) = some (R35ACA_1205, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999862)) R35ACS_1205 58 R35ACA_1205 R35Ahclosed_1205

def R35ACS_1206 : List Nat := [58]
def R35ACA_1206 : (Unit) := (())
theorem R35Ahclosed_1206 : ((sExpectLitM [58] (999862)) (R35ACS_1206 ++ [91])) = some (R35ACA_1206, [91]) := by rfl
theorem hlift_R35A_1206 : ∀ extra : List Nat, ((sExpectLitM [58] (999862)) (R35ACS_1206 ++ 91 :: extra)) = some (R35ACA_1206, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999862)) R35ACS_1206 91 R35ACA_1206 R35Ahclosed_1206

def R35ACS_1207 : List Nat := [91]
def R35ACA_1207 : (Unit) := (())
theorem R35Ahclosed_1207 : ((sExpectLitM [91] (999862)) (R35ACS_1207 ++ [123])) = some (R35ACA_1207, [123]) := by rfl
theorem hlift_R35A_1207 : ∀ extra : List Nat, ((sExpectLitM [91] (999862)) (R35ACS_1207 ++ 123 :: extra)) = some (R35ACA_1207, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999862)) R35ACS_1207 123 R35ACA_1207 R35Ahclosed_1207

def R35ACS_1208 : List Nat := []
def R35ACA_1208 : (Unit) := (())
theorem R35Ahclosed_1208 : (sSkipWsM 999861 (R35ACS_1208 ++ [123])) = some (R35ACA_1208, [123]) := by rfl
theorem hlift_R35A_1208 : ∀ extra : List Nat, (sSkipWsM 999861 (R35ACS_1208 ++ 123 :: extra)) = some (R35ACA_1208, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999861) R35ACS_1208 123 R35ACA_1208 R35Ahclosed_1208

def R35ACS_1209 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 55, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 55, 44, 34, 99, 111, 108, 34, 58, 50, 54, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 52, 56, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 55, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1209 : (CStmt) := ((CStmt.mk 486 (CStKind.ckStorageLive 70)))
theorem R35Ahclosed_1209 : (cStmt 999861 (R35ACS_1209 ++ [44])) = some (R35ACA_1209, [44]) := by rfl
theorem hlift_R35A_1209 : ∀ extra : List Nat, (cStmt 999861 (R35ACS_1209 ++ 44 :: extra)) = some (R35ACA_1209, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999861) R35ACS_1209 44 R35ACA_1209 R35Ahclosed_1209

def R35ACS_1210 : List Nat := []
def R35ACA_1210 : (Unit) := (())
theorem R35Ahclosed_1210 : (sSkipWsM 999861 (R35ACS_1210 ++ [44])) = some (R35ACA_1210, [44]) := by rfl
theorem hlift_R35A_1210 : ∀ extra : List Nat, (sSkipWsM 999861 (R35ACS_1210 ++ 44 :: extra)) = some (R35ACA_1210, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999861) R35ACS_1210 44 R35ACA_1210 R35Ahclosed_1210

def R35ACS_1211 : List Nat := []
def R35ACA_1211 : (Unit) := (())
theorem R35Ahclosed_1211 : (sSkipWsM 999860 (R35ACS_1211 ++ [123])) = some (R35ACA_1211, [123]) := by rfl
theorem hlift_R35A_1211 : ∀ extra : List Nat, (sSkipWsM 999860 (R35ACS_1211 ++ 123 :: extra)) = some (R35ACA_1211, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999860) R35ACS_1211 123 R35ACA_1211 R35Ahclosed_1211

def R35ACS_1212 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 55, 44, 34, 99, 111, 108, 34, 58, 50, 57, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 55, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 52, 56, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 55, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1212 : (CStmt) := ((CStmt.mk 487 (CStKind.ckStorageLive 71)))
theorem R35Ahclosed_1212 : (cStmt 999860 (R35ACS_1212 ++ [44])) = some (R35ACA_1212, [44]) := by rfl
theorem hlift_R35A_1212 : ∀ extra : List Nat, (cStmt 999860 (R35ACS_1212 ++ 44 :: extra)) = some (R35ACA_1212, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999860) R35ACS_1212 44 R35ACA_1212 R35Ahclosed_1212

def R35ACS_1213 : List Nat := []
def R35ACA_1213 : (Unit) := (())
theorem R35Ahclosed_1213 : (sSkipWsM 999860 (R35ACS_1213 ++ [44])) = some (R35ACA_1213, [44]) := by rfl
theorem hlift_R35A_1213 : ∀ extra : List Nat, (sSkipWsM 999860 (R35ACS_1213 ++ 44 :: extra)) = some (R35ACA_1213, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999860) R35ACS_1213 44 R35ACA_1213 R35Ahclosed_1213

def R35ACS_1214 : List Nat := []
def R35ACA_1214 : (Unit) := (())
theorem R35Ahclosed_1214 : (sSkipWsM 999859 (R35ACS_1214 ++ [123])) = some (R35ACA_1214, [123]) := by rfl
theorem hlift_R35A_1214 : ∀ extra : List Nat, (sSkipWsM 999859 (R35ACS_1214 ++ 123 :: extra)) = some (R35ACA_1214, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999859) R35ACS_1214 123 R35ACA_1214 R35Ahclosed_1214

def R35ACS_1215 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 55, 44, 34, 99, 111, 108, 34, 58, 51, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 55, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 52, 56, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 55, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1215 : (CStmt) := ((CStmt.mk 488 (CStKind.ckStorageLive 72)))
theorem R35Ahclosed_1215 : (cStmt 999859 (R35ACS_1215 ++ [44])) = some (R35ACA_1215, [44]) := by rfl
theorem hlift_R35A_1215 : ∀ extra : List Nat, (cStmt 999859 (R35ACS_1215 ++ 44 :: extra)) = some (R35ACA_1215, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999859) R35ACS_1215 44 R35ACA_1215 R35Ahclosed_1215

end MirAlloc
