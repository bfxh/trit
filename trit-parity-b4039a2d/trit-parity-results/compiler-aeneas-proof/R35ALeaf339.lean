import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5424 : List Nat := []
def R35ACA_5424 : (Unit) := (())
theorem R35Ahclosed_5424 : (sSkipWsM 999987 (R35ACS_5424 ++ [44])) = some (R35ACA_5424, [44]) := by rfl
theorem hlift_R35A_5424 : ∀ extra : List Nat, (sSkipWsM 999987 (R35ACS_5424 ++ 44 :: extra)) = some (R35ACA_5424, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999987) R35ACS_5424 44 R35ACA_5424 R35Ahclosed_5424

def R35ACS_5425 : List Nat := []
def R35ACA_5425 : (Unit) := (())
theorem R35Ahclosed_5425 : (sSkipWsM 999986 (R35ACS_5425 ++ [123])) = some (R35ACA_5425, [123]) := by rfl
theorem hlift_R35A_5425 : ∀ extra : List Nat, (sSkipWsM 999986 (R35ACS_5425 ++ 123 :: extra)) = some (R35ACA_5425, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999986) R35ACS_5425 123 R35ACA_5425 R35Ahclosed_5425

def R35ACS_5426 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 49, 48, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5426 : (CStmt) := ((CStmt.mk 2107 (CStKind.ckStorageDead 5)))
theorem R35Ahclosed_5426 : (cStmt 999986 (R35ACS_5426 ++ [44])) = some (R35ACA_5426, [44]) := by rfl
theorem hlift_R35A_5426 : ∀ extra : List Nat, (cStmt 999986 (R35ACS_5426 ++ 44 :: extra)) = some (R35ACA_5426, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999986) R35ACS_5426 44 R35ACA_5426 R35Ahclosed_5426

def R35ACS_5427 : List Nat := []
def R35ACA_5427 : (Unit) := (())
theorem R35Ahclosed_5427 : (sSkipWsM 999986 (R35ACS_5427 ++ [44])) = some (R35ACA_5427, [44]) := by rfl
theorem hlift_R35A_5427 : ∀ extra : List Nat, (sSkipWsM 999986 (R35ACS_5427 ++ 44 :: extra)) = some (R35ACA_5427, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999986) R35ACS_5427 44 R35ACA_5427 R35Ahclosed_5427

def R35ACS_5428 : List Nat := []
def R35ACA_5428 : (Unit) := (())
theorem R35Ahclosed_5428 : (sSkipWsM 999985 (R35ACS_5428 ++ [123])) = some (R35ACA_5428, [123]) := by rfl
theorem hlift_R35A_5428 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_5428 ++ 123 :: extra)) = some (R35ACA_5428, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_5428 123 R35ACA_5428 R35Ahclosed_5428

def R35ACS_5429 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 49, 48, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5429 : (CStmt) := ((CStmt.mk 2108 (CStKind.ckStorageDead 4)))
theorem R35Ahclosed_5429 : (cStmt 999985 (R35ACS_5429 ++ [44])) = some (R35ACA_5429, [44]) := by rfl
theorem hlift_R35A_5429 : ∀ extra : List Nat, (cStmt 999985 (R35ACS_5429 ++ 44 :: extra)) = some (R35ACA_5429, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999985) R35ACS_5429 44 R35ACA_5429 R35Ahclosed_5429

def R35ACS_5430 : List Nat := []
def R35ACA_5430 : (Unit) := (())
theorem R35Ahclosed_5430 : (sSkipWsM 999985 (R35ACS_5430 ++ [44])) = some (R35ACA_5430, [44]) := by rfl
theorem hlift_R35A_5430 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_5430 ++ 44 :: extra)) = some (R35ACA_5430, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_5430 44 R35ACA_5430 R35Ahclosed_5430

def R35ACS_5431 : List Nat := []
def R35ACA_5431 : (Unit) := (())
theorem R35Ahclosed_5431 : (sSkipWsM 999984 (R35ACS_5431 ++ [123])) = some (R35ACA_5431, [123]) := by rfl
theorem hlift_R35A_5431 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_5431 ++ 123 :: extra)) = some (R35ACA_5431, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_5431 123 R35ACA_5431 R35Ahclosed_5431

def R35ACS_5432 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 49, 48, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5432 : (CStmt) := ((CStmt.mk 2109 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_5432 : (cStmt 999984 (R35ACS_5432 ++ [44])) = some (R35ACA_5432, [44]) := by rfl
theorem hlift_R35A_5432 : ∀ extra : List Nat, (cStmt 999984 (R35ACS_5432 ++ 44 :: extra)) = some (R35ACA_5432, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999984) R35ACS_5432 44 R35ACA_5432 R35Ahclosed_5432

def R35ACS_5433 : List Nat := []
def R35ACA_5433 : (Unit) := (())
theorem R35Ahclosed_5433 : (sSkipWsM 999984 (R35ACS_5433 ++ [44])) = some (R35ACA_5433, [44]) := by rfl
theorem hlift_R35A_5433 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_5433 ++ 44 :: extra)) = some (R35ACA_5433, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_5433 44 R35ACA_5433 R35Ahclosed_5433

def R35ACS_5434 : List Nat := []
def R35ACA_5434 : (Unit) := (())
theorem R35Ahclosed_5434 : (sSkipWsM 999983 (R35ACS_5434 ++ [123])) = some (R35ACA_5434, [123]) := by rfl
theorem hlift_R35A_5434 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_5434 ++ 123 :: extra)) = some (R35ACA_5434, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_5434 123 R35ACA_5434 R35Ahclosed_5434

def R35ACS_5435 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 49, 49, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5435 : (CStmt) := ((CStmt.mk 2110 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_5435 : (cStmt 999983 (R35ACS_5435 ++ [44])) = some (R35ACA_5435, [44]) := by rfl
theorem hlift_R35A_5435 : ∀ extra : List Nat, (cStmt 999983 (R35ACS_5435 ++ 44 :: extra)) = some (R35ACA_5435, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999983) R35ACS_5435 44 R35ACA_5435 R35Ahclosed_5435

def R35ACS_5436 : List Nat := []
def R35ACA_5436 : (Unit) := (())
theorem R35Ahclosed_5436 : (sSkipWsM 999983 (R35ACS_5436 ++ [44])) = some (R35ACA_5436, [44]) := by rfl
theorem hlift_R35A_5436 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_5436 ++ 44 :: extra)) = some (R35ACA_5436, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_5436 44 R35ACA_5436 R35Ahclosed_5436

def R35ACS_5437 : List Nat := []
def R35ACA_5437 : (Unit) := (())
theorem R35Ahclosed_5437 : (sSkipWsM 999982 (R35ACS_5437 ++ [123])) = some (R35ACA_5437, [123]) := by rfl
theorem hlift_R35A_5437 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_5437 ++ 123 :: extra)) = some (R35ACA_5437, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_5437 123 R35ACA_5437 R35Ahclosed_5437

def R35ACS_5438 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 48, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 49, 49, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5438 : (CStmt) := ((CStmt.mk 2111 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_5438 : (cStmt 999982 (R35ACS_5438 ++ [44])) = some (R35ACA_5438, [44]) := by rfl
theorem hlift_R35A_5438 : ∀ extra : List Nat, (cStmt 999982 (R35ACS_5438 ++ 44 :: extra)) = some (R35ACA_5438, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999982) R35ACS_5438 44 R35ACA_5438 R35Ahclosed_5438

def R35ACS_5439 : List Nat := []
def R35ACA_5439 : (Unit) := (())
theorem R35Ahclosed_5439 : (sSkipWsM 999982 (R35ACS_5439 ++ [44])) = some (R35ACA_5439, [44]) := by rfl
theorem hlift_R35A_5439 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_5439 ++ 44 :: extra)) = some (R35ACA_5439, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_5439 44 R35ACA_5439 R35Ahclosed_5439

end MirAlloc
