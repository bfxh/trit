import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5328 : List Nat := []
def R35ACA_5328 : (Unit) := (())
theorem R35Ahclosed_5328 : (sSkipWsM 999985 (R35ACS_5328 ++ [44])) = some (R35ACA_5328, [44]) := by rfl
theorem hlift_R35A_5328 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_5328 ++ 44 :: extra)) = some (R35ACA_5328, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_5328 44 R35ACA_5328 R35Ahclosed_5328

def R35ACS_5329 : List Nat := []
def R35ACA_5329 : (Unit) := (())
theorem R35Ahclosed_5329 : (sSkipWsM 999984 (R35ACS_5329 ++ [123])) = some (R35ACA_5329, [123]) := by rfl
theorem hlift_R35A_5329 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_5329 ++ 123 :: extra)) = some (R35ACA_5329, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_5329 123 R35ACA_5329 R35Ahclosed_5329

def R35ACS_5330 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 56, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5330 : (CStmt) := ((CStmt.mk 2088 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_5330 : (cStmt 999984 (R35ACS_5330 ++ [44])) = some (R35ACA_5330, [44]) := by rfl
theorem hlift_R35A_5330 : ∀ extra : List Nat, (cStmt 999984 (R35ACS_5330 ++ 44 :: extra)) = some (R35ACA_5330, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999984) R35ACS_5330 44 R35ACA_5330 R35Ahclosed_5330

def R35ACS_5331 : List Nat := []
def R35ACA_5331 : (Unit) := (())
theorem R35Ahclosed_5331 : (sSkipWsM 999984 (R35ACS_5331 ++ [44])) = some (R35ACA_5331, [44]) := by rfl
theorem hlift_R35A_5331 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_5331 ++ 44 :: extra)) = some (R35ACA_5331, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_5331 44 R35ACA_5331 R35Ahclosed_5331

def R35ACS_5332 : List Nat := []
def R35ACA_5332 : (Unit) := (())
theorem R35Ahclosed_5332 : (sSkipWsM 999983 (R35ACS_5332 ++ [123])) = some (R35ACA_5332, [123]) := by rfl
theorem hlift_R35A_5332 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_5332 ++ 123 :: extra)) = some (R35ACA_5332, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_5332 123 R35ACA_5332 R35Ahclosed_5332

def R35ACS_5333 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 56, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5333 : (CStmt) := ((CStmt.mk 2089 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_5333 : (cStmt 999983 (R35ACS_5333 ++ [44])) = some (R35ACA_5333, [44]) := by rfl
theorem hlift_R35A_5333 : ∀ extra : List Nat, (cStmt 999983 (R35ACS_5333 ++ 44 :: extra)) = some (R35ACA_5333, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999983) R35ACS_5333 44 R35ACA_5333 R35Ahclosed_5333

def R35ACS_5334 : List Nat := []
def R35ACA_5334 : (Unit) := (())
theorem R35Ahclosed_5334 : (sSkipWsM 999983 (R35ACS_5334 ++ [44])) = some (R35ACA_5334, [44]) := by rfl
theorem hlift_R35A_5334 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_5334 ++ 44 :: extra)) = some (R35ACA_5334, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_5334 44 R35ACA_5334 R35Ahclosed_5334

def R35ACS_5335 : List Nat := []
def R35ACA_5335 : (Unit) := (())
theorem R35Ahclosed_5335 : (sSkipWsM 999982 (R35ACS_5335 ++ [123])) = some (R35ACA_5335, [123]) := by rfl
theorem hlift_R35A_5335 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_5335 ++ 123 :: extra)) = some (R35ACA_5335, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_5335 123 R35ACA_5335 R35Ahclosed_5335

def R35ACS_5336 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 57, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5336 : (CStmt) := ((CStmt.mk 2090 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_5336 : (cStmt 999982 (R35ACS_5336 ++ [44])) = some (R35ACA_5336, [44]) := by rfl
theorem hlift_R35A_5336 : ∀ extra : List Nat, (cStmt 999982 (R35ACS_5336 ++ 44 :: extra)) = some (R35ACA_5336, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999982) R35ACS_5336 44 R35ACA_5336 R35Ahclosed_5336

def R35ACS_5337 : List Nat := []
def R35ACA_5337 : (Unit) := (())
theorem R35Ahclosed_5337 : (sSkipWsM 999982 (R35ACS_5337 ++ [44])) = some (R35ACA_5337, [44]) := by rfl
theorem hlift_R35A_5337 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_5337 ++ 44 :: extra)) = some (R35ACA_5337, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_5337 44 R35ACA_5337 R35Ahclosed_5337

def R35ACS_5338 : List Nat := []
def R35ACA_5338 : (Unit) := (())
theorem R35Ahclosed_5338 : (sSkipWsM 999981 (R35ACS_5338 ++ [123])) = some (R35ACA_5338, [123]) := by rfl
theorem hlift_R35A_5338 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_5338 ++ 123 :: extra)) = some (R35ACA_5338, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_5338 123 R35ACA_5338 R35Ahclosed_5338

def R35ACS_5339 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 57, 49, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5339 : (CStmt) := ((CStmt.mk 2091 CStKind.ckReturn))
theorem R35Ahclosed_5339 : (cStmt 999981 (R35ACS_5339 ++ [93])) = some (R35ACA_5339, [93]) := by rfl
theorem hlift_R35A_5339 : ∀ extra : List Nat, (cStmt 999981 (R35ACS_5339 ++ 93 :: extra)) = some (R35ACA_5339, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999981) R35ACS_5339 93 R35ACA_5339 R35Ahclosed_5339

def R35ACS_5340 : List Nat := []
def R35ACA_5340 : (Unit) := (())
theorem R35Ahclosed_5340 : (sSkipWsM 999981 (R35ACS_5340 ++ [93])) = some (R35ACA_5340, [93]) := by rfl
theorem hlift_R35A_5340 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_5340 ++ 93 :: extra)) = some (R35ACA_5340, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_5340 93 R35ACA_5340 R35Ahclosed_5340

def R35ACS_5341 : List Nat := [125]
def R35ACA_5341 : (Unit) := (())
theorem R35Ahclosed_5341 : ((sExpectLitM [125] (999998)) (R35ACS_5341 ++ [44])) = some (R35ACA_5341, [44]) := by rfl
theorem hlift_R35A_5341 : ∀ extra : List Nat, ((sExpectLitM [125] (999998)) (R35ACS_5341 ++ 44 :: extra)) = some (R35ACA_5341, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999998)) R35ACS_5341 44 R35ACA_5341 R35Ahclosed_5341

def R35ACS_5342 : List Nat := [44]
def R35ACA_5342 : (Unit) := (())
theorem R35Ahclosed_5342 : ((sExpectLitM [44] (999999)) (R35ACS_5342 ++ [34])) = some (R35ACA_5342, [34]) := by rfl
theorem hlift_R35A_5342 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5342 ++ 34 :: extra)) = some (R35ACA_5342, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5342 34 R35ACA_5342 R35Ahclosed_5342

def R35ACS_5343 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_5343 : (Unit) := (())
theorem R35Ahclosed_5343 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5343 ++ [58])) = some (R35ACA_5343, [58]) := by rfl
theorem hlift_R35A_5343 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5343 ++ 58 :: extra)) = some (R35ACA_5343, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_5343 58 R35ACA_5343 R35Ahclosed_5343

end MirAlloc
