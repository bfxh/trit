import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_480 : List Nat := []
def R35ACA_480 : (Unit) := (())
theorem R35Ahclosed_480 : (sSkipWsM 999974 (R35ACS_480 ++ [123])) = some (R35ACA_480, [123]) := by rfl
theorem hlift_R35A_480 : ∀ extra : List Nat, (sSkipWsM 999974 (R35ACS_480 ++ 123 :: extra)) = some (R35ACA_480, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999974) R35ACS_480 123 R35ACA_480 R35Ahclosed_480

def R35ACS_481 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 53, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 57, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_481 : (CStmt) := ((CStmt.mk 56 (CStKind.ckStorageDead 9)))
theorem R35Ahclosed_481 : (cStmt 999974 (R35ACS_481 ++ [44])) = some (R35ACA_481, [44]) := by rfl
theorem hlift_R35A_481 : ∀ extra : List Nat, (cStmt 999974 (R35ACS_481 ++ 44 :: extra)) = some (R35ACA_481, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999974) R35ACS_481 44 R35ACA_481 R35Ahclosed_481

def R35ACS_482 : List Nat := []
def R35ACA_482 : (Unit) := (())
theorem R35Ahclosed_482 : (sSkipWsM 999974 (R35ACS_482 ++ [44])) = some (R35ACA_482, [44]) := by rfl
theorem hlift_R35A_482 : ∀ extra : List Nat, (sSkipWsM 999974 (R35ACS_482 ++ 44 :: extra)) = some (R35ACA_482, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999974) R35ACS_482 44 R35ACA_482 R35Ahclosed_482

def R35ACS_483 : List Nat := []
def R35ACA_483 : (Unit) := (())
theorem R35Ahclosed_483 : (sSkipWsM 999973 (R35ACS_483 ++ [123])) = some (R35ACA_483, [123]) := by rfl
theorem hlift_R35A_483 : ∀ extra : List Nat, (sSkipWsM 999973 (R35ACS_483 ++ 123 :: extra)) = some (R35ACA_483, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999973) R35ACS_483 123 R35ACA_483 R35Ahclosed_483

def R35ACS_484 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 53, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 56, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_484 : (CStmt) := ((CStmt.mk 57 (CStKind.ckStorageDead 8)))
theorem R35Ahclosed_484 : (cStmt 999973 (R35ACS_484 ++ [44])) = some (R35ACA_484, [44]) := by rfl
theorem hlift_R35A_484 : ∀ extra : List Nat, (cStmt 999973 (R35ACS_484 ++ 44 :: extra)) = some (R35ACA_484, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999973) R35ACS_484 44 R35ACA_484 R35Ahclosed_484

def R35ACS_485 : List Nat := []
def R35ACA_485 : (Unit) := (())
theorem R35Ahclosed_485 : (sSkipWsM 999973 (R35ACS_485 ++ [44])) = some (R35ACA_485, [44]) := by rfl
theorem hlift_R35A_485 : ∀ extra : List Nat, (sSkipWsM 999973 (R35ACS_485 ++ 44 :: extra)) = some (R35ACA_485, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999973) R35ACS_485 44 R35ACA_485 R35Ahclosed_485

def R35ACS_486 : List Nat := []
def R35ACA_486 : (Unit) := (())
theorem R35Ahclosed_486 : (sSkipWsM 999972 (R35ACS_486 ++ [123])) = some (R35ACA_486, [123]) := by rfl
theorem hlift_R35A_486 : ∀ extra : List Nat, (sSkipWsM 999972 (R35ACS_486 ++ 123 :: extra)) = some (R35ACA_486, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999972) R35ACS_486 123 R35ACA_486 R35Ahclosed_486

def R35ACS_487 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 53, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_487 : (CStmt) := ((CStmt.mk 58 (CStKind.ckStorageDead 4)))
theorem R35Ahclosed_487 : (cStmt 999972 (R35ACS_487 ++ [44])) = some (R35ACA_487, [44]) := by rfl
theorem hlift_R35A_487 : ∀ extra : List Nat, (cStmt 999972 (R35ACS_487 ++ 44 :: extra)) = some (R35ACA_487, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999972) R35ACS_487 44 R35ACA_487 R35Ahclosed_487

def R35ACS_488 : List Nat := []
def R35ACA_488 : (Unit) := (())
theorem R35Ahclosed_488 : (sSkipWsM 999972 (R35ACS_488 ++ [44])) = some (R35ACA_488, [44]) := by rfl
theorem hlift_R35A_488 : ∀ extra : List Nat, (sSkipWsM 999972 (R35ACS_488 ++ 44 :: extra)) = some (R35ACA_488, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999972) R35ACS_488 44 R35ACA_488 R35Ahclosed_488

def R35ACS_489 : List Nat := []
def R35ACA_489 : (Unit) := (())
theorem R35Ahclosed_489 : (sSkipWsM 999971 (R35ACS_489 ++ [123])) = some (R35ACA_489, [123]) := by rfl
theorem hlift_R35A_489 : ∀ extra : List Nat, (sSkipWsM 999971 (R35ACS_489 ++ 123 :: extra)) = some (R35ACA_489, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999971) R35ACS_489 123 R35ACA_489 R35Ahclosed_489

def R35ACS_490 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 54, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_490 : (CStmt) := ((CStmt.mk 66 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_490 : (cStmt 999971 (R35ACS_490 ++ [44])) = some (R35ACA_490, [44]) := by rfl
theorem hlift_R35A_490 : ∀ extra : List Nat, (cStmt 999971 (R35ACS_490 ++ 44 :: extra)) = some (R35ACA_490, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999971) R35ACS_490 44 R35ACA_490 R35Ahclosed_490

def R35ACS_491 : List Nat := []
def R35ACA_491 : (Unit) := (())
theorem R35Ahclosed_491 : (sSkipWsM 999971 (R35ACS_491 ++ [44])) = some (R35ACA_491, [44]) := by rfl
theorem hlift_R35A_491 : ∀ extra : List Nat, (sSkipWsM 999971 (R35ACS_491 ++ 44 :: extra)) = some (R35ACA_491, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999971) R35ACS_491 44 R35ACA_491 R35Ahclosed_491

def R35ACS_492 : List Nat := []
def R35ACA_492 : (Unit) := (())
theorem R35Ahclosed_492 : (sSkipWsM 999970 (R35ACS_492 ++ [123])) = some (R35ACA_492, [123]) := by rfl
theorem hlift_R35A_492 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_492 ++ 123 :: extra)) = some (R35ACA_492, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_492 123 R35ACA_492 R35Ahclosed_492

def R35ACS_493 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 54, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_493 : (CStmt) := ((CStmt.mk 67 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_493 : (cStmt 999970 (R35ACS_493 ++ [44])) = some (R35ACA_493, [44]) := by rfl
theorem hlift_R35A_493 : ∀ extra : List Nat, (cStmt 999970 (R35ACS_493 ++ 44 :: extra)) = some (R35ACA_493, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999970) R35ACS_493 44 R35ACA_493 R35Ahclosed_493

def R35ACS_494 : List Nat := []
def R35ACA_494 : (Unit) := (())
theorem R35Ahclosed_494 : (sSkipWsM 999970 (R35ACS_494 ++ [44])) = some (R35ACA_494, [44]) := by rfl
theorem hlift_R35A_494 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_494 ++ 44 :: extra)) = some (R35ACA_494, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_494 44 R35ACA_494 R35Ahclosed_494

def R35ACS_495 : List Nat := []
def R35ACA_495 : (Unit) := (())
theorem R35Ahclosed_495 : (sSkipWsM 999969 (R35ACS_495 ++ [123])) = some (R35ACA_495, [123]) := by rfl
theorem hlift_R35A_495 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_495 ++ 123 :: extra)) = some (R35ACA_495, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_495 123 R35ACA_495 R35Ahclosed_495

end MirAlloc
