import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4192 : List Nat := [58]
def R35ACA_4192 : (Unit) := (())
theorem R35Ahclosed_4192 : ((sExpectLitM [58] (999985)) (R35ACS_4192 ++ [51])) = some (R35ACA_4192, [51]) := by rfl
theorem hlift_R35A_4192 : ∀ extra : List Nat, ((sExpectLitM [58] (999985)) (R35ACS_4192 ++ 51 :: extra)) = some (R35ACA_4192, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999985)) R35ACS_4192 51 R35ACA_4192 R35Ahclosed_4192

def R35ACS_4193 : List Nat := [51, 50, 57]
def R35ACA_4193 : (Nat) := (329)
theorem R35Ahclosed_4193 : (cNat 999985 (R35ACS_4193 ++ [44])) = some (R35ACA_4193, [44]) := by rfl
theorem hlift_R35A_4193 : ∀ extra : List Nat, (cNat 999985 (R35ACS_4193 ++ 44 :: extra)) = some (R35ACA_4193, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999985) R35ACS_4193 44 R35ACA_4193 R35Ahclosed_4193

def R35ACS_4194 : List Nat := [44]
def R35ACA_4194 : (Unit) := (())
theorem R35Ahclosed_4194 : ((sExpectLitM [44] (999985)) (R35ACS_4194 ++ [34])) = some (R35ACA_4194, [34]) := by rfl
theorem hlift_R35A_4194 : ∀ extra : List Nat, ((sExpectLitM [44] (999985)) (R35ACS_4194 ++ 34 :: extra)) = some (R35ACA_4194, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999985)) R35ACS_4194 34 R35ACA_4194 R35Ahclosed_4194

def R35ACS_4195 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_4195 : (Unit) := (())
theorem R35Ahclosed_4195 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999985)) (R35ACS_4195 ++ [58])) = some (R35ACA_4195, [58]) := by rfl
theorem hlift_R35A_4195 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999985)) (R35ACS_4195 ++ 58 :: extra)) = some (R35ACA_4195, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999985)) R35ACS_4195 58 R35ACA_4195 R35Ahclosed_4195

def R35ACS_4196 : List Nat := [58]
def R35ACA_4196 : (Unit) := (())
theorem R35Ahclosed_4196 : ((sExpectLitM [58] (999985)) (R35ACS_4196 ++ [91])) = some (R35ACA_4196, [91]) := by rfl
theorem hlift_R35A_4196 : ∀ extra : List Nat, ((sExpectLitM [58] (999985)) (R35ACS_4196 ++ 91 :: extra)) = some (R35ACA_4196, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999985)) R35ACS_4196 91 R35ACA_4196 R35Ahclosed_4196

def R35ACS_4197 : List Nat := [91]
def R35ACA_4197 : (Unit) := (())
theorem R35Ahclosed_4197 : ((sExpectLitM [91] (999985)) (R35ACS_4197 ++ [123])) = some (R35ACA_4197, [123]) := by rfl
theorem hlift_R35A_4197 : ∀ extra : List Nat, ((sExpectLitM [91] (999985)) (R35ACS_4197 ++ 123 :: extra)) = some (R35ACA_4197, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999985)) R35ACS_4197 123 R35ACA_4197 R35Ahclosed_4197

def R35ACS_4198 : List Nat := []
def R35ACA_4198 : (Unit) := (())
theorem R35Ahclosed_4198 : (sSkipWsM 999984 (R35ACS_4198 ++ [123])) = some (R35ACA_4198, [123]) := by rfl
theorem hlift_R35A_4198 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_4198 ++ 123 :: extra)) = some (R35ACA_4198, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_4198 123 R35ACA_4198 R35Ahclosed_4198

def R35ACS_4199 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 57, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4199 : (CStmt) := ((CStmt.mk 1792 (CStKind.ckStorageDead 5)))
theorem R35Ahclosed_4199 : (cStmt 999984 (R35ACS_4199 ++ [44])) = some (R35ACA_4199, [44]) := by rfl
theorem hlift_R35A_4199 : ∀ extra : List Nat, (cStmt 999984 (R35ACS_4199 ++ 44 :: extra)) = some (R35ACA_4199, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999984) R35ACS_4199 44 R35ACA_4199 R35Ahclosed_4199

def R35ACS_4200 : List Nat := []
def R35ACA_4200 : (Unit) := (())
theorem R35Ahclosed_4200 : (sSkipWsM 999984 (R35ACS_4200 ++ [44])) = some (R35ACA_4200, [44]) := by rfl
theorem hlift_R35A_4200 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_4200 ++ 44 :: extra)) = some (R35ACA_4200, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_4200 44 R35ACA_4200 R35Ahclosed_4200

def R35ACS_4201 : List Nat := []
def R35ACA_4201 : (Unit) := (())
theorem R35Ahclosed_4201 : (sSkipWsM 999983 (R35ACS_4201 ++ [123])) = some (R35ACA_4201, [123]) := by rfl
theorem hlift_R35A_4201 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_4201 ++ 123 :: extra)) = some (R35ACA_4201, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_4201 123 R35ACA_4201 R35Ahclosed_4201

def R35ACS_4202 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 57, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4202 : (CStmt) := ((CStmt.mk 1793 (CStKind.ckStorageDead 4)))
theorem R35Ahclosed_4202 : (cStmt 999983 (R35ACS_4202 ++ [44])) = some (R35ACA_4202, [44]) := by rfl
theorem hlift_R35A_4202 : ∀ extra : List Nat, (cStmt 999983 (R35ACS_4202 ++ 44 :: extra)) = some (R35ACA_4202, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999983) R35ACS_4202 44 R35ACA_4202 R35Ahclosed_4202

def R35ACS_4203 : List Nat := []
def R35ACA_4203 : (Unit) := (())
theorem R35Ahclosed_4203 : (sSkipWsM 999983 (R35ACS_4203 ++ [44])) = some (R35ACA_4203, [44]) := by rfl
theorem hlift_R35A_4203 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_4203 ++ 44 :: extra)) = some (R35ACA_4203, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_4203 44 R35ACA_4203 R35Ahclosed_4203

def R35ACS_4204 : List Nat := []
def R35ACA_4204 : (Unit) := (())
theorem R35Ahclosed_4204 : (sSkipWsM 999982 (R35ACS_4204 ++ [123])) = some (R35ACA_4204, [123]) := by rfl
theorem hlift_R35A_4204 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_4204 ++ 123 :: extra)) = some (R35ACA_4204, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_4204 123 R35ACA_4204 R35Ahclosed_4204

def R35ACS_4205 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 57, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 50, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 57, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4205 : (CStmt) := ((CStmt.mk 1794 (CStKind.ckStorageLive 7)))
theorem R35Ahclosed_4205 : (cStmt 999982 (R35ACS_4205 ++ [44])) = some (R35ACA_4205, [44]) := by rfl
theorem hlift_R35A_4205 : ∀ extra : List Nat, (cStmt 999982 (R35ACS_4205 ++ 44 :: extra)) = some (R35ACA_4205, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999982) R35ACS_4205 44 R35ACA_4205 R35Ahclosed_4205

def R35ACS_4206 : List Nat := []
def R35ACA_4206 : (Unit) := (())
theorem R35Ahclosed_4206 : (sSkipWsM 999982 (R35ACS_4206 ++ [44])) = some (R35ACA_4206, [44]) := by rfl
theorem hlift_R35A_4206 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_4206 ++ 44 :: extra)) = some (R35ACA_4206, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_4206 44 R35ACA_4206 R35Ahclosed_4206

def R35ACS_4207 : List Nat := []
def R35ACA_4207 : (Unit) := (())
theorem R35Ahclosed_4207 : (sSkipWsM 999981 (R35ACS_4207 ++ [123])) = some (R35ACA_4207, [123]) := by rfl
theorem hlift_R35A_4207 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_4207 ++ 123 :: extra)) = some (R35ACA_4207, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_4207 123 R35ACA_4207 R35Ahclosed_4207

end MirAlloc
