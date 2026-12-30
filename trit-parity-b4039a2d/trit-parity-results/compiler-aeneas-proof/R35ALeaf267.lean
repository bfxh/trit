import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4272 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 55, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 55, 44, 34, 99, 111, 108, 34, 58, 49, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 49, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 54, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4272 : (CStmt) := ((CStmt.mk 1814 (CStKind.ckStorageDead 6)))
theorem R35Ahclosed_4272 : (cStmt 999984 (R35ACS_4272 ++ [44])) = some (R35ACA_4272, [44]) := by rfl
theorem hlift_R35A_4272 : ∀ extra : List Nat, (cStmt 999984 (R35ACS_4272 ++ 44 :: extra)) = some (R35ACA_4272, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999984) R35ACS_4272 44 R35ACA_4272 R35Ahclosed_4272

def R35ACS_4273 : List Nat := []
def R35ACA_4273 : (Unit) := (())
theorem R35Ahclosed_4273 : (sSkipWsM 999984 (R35ACS_4273 ++ [44])) = some (R35ACA_4273, [44]) := by rfl
theorem hlift_R35A_4273 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_4273 ++ 44 :: extra)) = some (R35ACA_4273, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_4273 44 R35ACA_4273 R35Ahclosed_4273

def R35ACS_4274 : List Nat := []
def R35ACA_4274 : (Unit) := (())
theorem R35Ahclosed_4274 : (sSkipWsM 999983 (R35ACS_4274 ++ [123])) = some (R35ACA_4274, [123]) := by rfl
theorem hlift_R35A_4274 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_4274 ++ 123 :: extra)) = some (R35ACA_4274, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_4274 123 R35ACA_4274 R35Ahclosed_4274

def R35ACS_4275 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 51, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 51, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 49, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4275 : (CStmt) := ((CStmt.mk 1815 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_4275 : (cStmt 999983 (R35ACS_4275 ++ [44])) = some (R35ACA_4275, [44]) := by rfl
theorem hlift_R35A_4275 : ∀ extra : List Nat, (cStmt 999983 (R35ACS_4275 ++ 44 :: extra)) = some (R35ACA_4275, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999983) R35ACS_4275 44 R35ACA_4275 R35Ahclosed_4275

def R35ACS_4276 : List Nat := []
def R35ACA_4276 : (Unit) := (())
theorem R35Ahclosed_4276 : (sSkipWsM 999983 (R35ACS_4276 ++ [44])) = some (R35ACA_4276, [44]) := by rfl
theorem hlift_R35A_4276 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_4276 ++ 44 :: extra)) = some (R35ACA_4276, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_4276 44 R35ACA_4276 R35Ahclosed_4276

def R35ACS_4277 : List Nat := []
def R35ACA_4277 : (Unit) := (())
theorem R35Ahclosed_4277 : (sSkipWsM 999982 (R35ACS_4277 ++ [123])) = some (R35ACA_4277, [123]) := by rfl
theorem hlift_R35A_4277 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_4277 ++ 123 :: extra)) = some (R35ACA_4277, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_4277 123 R35ACA_4277 R35Ahclosed_4277

def R35ACS_4278 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 49, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4278 : (CStmt) := ((CStmt.mk 1816 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_4278 : (cStmt 999982 (R35ACS_4278 ++ [44])) = some (R35ACA_4278, [44]) := by rfl
theorem hlift_R35A_4278 : ∀ extra : List Nat, (cStmt 999982 (R35ACS_4278 ++ 44 :: extra)) = some (R35ACA_4278, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999982) R35ACS_4278 44 R35ACA_4278 R35Ahclosed_4278

def R35ACS_4279 : List Nat := []
def R35ACA_4279 : (Unit) := (())
theorem R35Ahclosed_4279 : (sSkipWsM 999982 (R35ACS_4279 ++ [44])) = some (R35ACA_4279, [44]) := by rfl
theorem hlift_R35A_4279 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_4279 ++ 44 :: extra)) = some (R35ACA_4279, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_4279 44 R35ACA_4279 R35Ahclosed_4279

def R35ACS_4280 : List Nat := []
def R35ACA_4280 : (Unit) := (())
theorem R35Ahclosed_4280 : (sSkipWsM 999981 (R35ACS_4280 ++ [123])) = some (R35ACA_4280, [123]) := by rfl
theorem hlift_R35A_4280 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_4280 ++ 123 :: extra)) = some (R35ACA_4280, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_4280 123 R35ACA_4280 R35Ahclosed_4280

def R35ACS_4281 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 49, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4281 : (CStmt) := ((CStmt.mk 1817 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_4281 : (cStmt 999981 (R35ACS_4281 ++ [44])) = some (R35ACA_4281, [44]) := by rfl
theorem hlift_R35A_4281 : ∀ extra : List Nat, (cStmt 999981 (R35ACS_4281 ++ 44 :: extra)) = some (R35ACA_4281, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999981) R35ACS_4281 44 R35ACA_4281 R35Ahclosed_4281

def R35ACS_4282 : List Nat := []
def R35ACA_4282 : (Unit) := (())
theorem R35Ahclosed_4282 : (sSkipWsM 999981 (R35ACS_4282 ++ [44])) = some (R35ACA_4282, [44]) := by rfl
theorem hlift_R35A_4282 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_4282 ++ 44 :: extra)) = some (R35ACA_4282, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_4282 44 R35ACA_4282 R35Ahclosed_4282

def R35ACS_4283 : List Nat := []
def R35ACA_4283 : (Unit) := (())
theorem R35Ahclosed_4283 : (sSkipWsM 999980 (R35ACS_4283 ++ [123])) = some (R35ACA_4283, [123]) := by rfl
theorem hlift_R35A_4283 : ∀ extra : List Nat, (sSkipWsM 999980 (R35ACS_4283 ++ 123 :: extra)) = some (R35ACA_4283, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999980) R35ACS_4283 123 R35ACA_4283 R35Ahclosed_4283

def R35ACS_4284 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 49, 56, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4284 : (CStmt) := ((CStmt.mk 1818 CStKind.ckReturn))
theorem R35Ahclosed_4284 : (cStmt 999980 (R35ACS_4284 ++ [93])) = some (R35ACA_4284, [93]) := by rfl
theorem hlift_R35A_4284 : ∀ extra : List Nat, (cStmt 999980 (R35ACS_4284 ++ 93 :: extra)) = some (R35ACA_4284, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999980) R35ACS_4284 93 R35ACA_4284 R35Ahclosed_4284

def R35ACS_4285 : List Nat := []
def R35ACA_4285 : (Unit) := (())
theorem R35Ahclosed_4285 : (sSkipWsM 999980 (R35ACS_4285 ++ [93])) = some (R35ACA_4285, [93]) := by rfl
theorem hlift_R35A_4285 : ∀ extra : List Nat, (sSkipWsM 999980 (R35ACS_4285 ++ 93 :: extra)) = some (R35ACA_4285, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999980) R35ACS_4285 93 R35ACA_4285 R35Ahclosed_4285

def R35ACS_4286 : List Nat := [125]
def R35ACA_4286 : (Unit) := (())
theorem R35Ahclosed_4286 : ((sExpectLitM [125] (999998)) (R35ACS_4286 ++ [44])) = some (R35ACA_4286, [44]) := by rfl
theorem hlift_R35A_4286 : ∀ extra : List Nat, ((sExpectLitM [125] (999998)) (R35ACS_4286 ++ 44 :: extra)) = some (R35ACA_4286, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999998)) R35ACS_4286 44 R35ACA_4286 R35Ahclosed_4286

def R35ACS_4287 : List Nat := [44]
def R35ACA_4287 : (Unit) := (())
theorem R35Ahclosed_4287 : ((sExpectLitM [44] (999999)) (R35ACS_4287 ++ [34])) = some (R35ACA_4287, [34]) := by rfl
theorem hlift_R35A_4287 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4287 ++ 34 :: extra)) = some (R35ACA_4287, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4287 34 R35ACA_4287 R35Ahclosed_4287

end MirAlloc
