import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4448 : List Nat := []
def R35ACA_4448 : (Unit) := (())
theorem R35Ahclosed_4448 : (sSkipWsM 999976 (R35ACS_4448 ++ [123])) = some (R35ACA_4448, [123]) := by rfl
theorem hlift_R35A_4448 : ∀ extra : List Nat, (sSkipWsM 999976 (R35ACS_4448 ++ 123 :: extra)) = some (R35ACA_4448, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999976) R35ACS_4448 123 R35ACA_4448 R35Ahclosed_4448

def R35ACS_4449 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 48, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 48, 44, 34, 99, 111, 108, 34, 58, 50, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 52, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 48, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 125, 44, 123, 34, 85, 115, 101, 34, 58, 91, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 55, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 125, 125, 44, 34, 89, 101, 115, 34, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4449 : (CStmt) := ((CStmt.mk 1842 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crUse (COperand.coMove (CPlace.mk 7 []))))))
theorem R35Ahclosed_4449 : (cStmt 999976 (R35ACS_4449 ++ [44])) = some (R35ACA_4449, [44]) := by rfl
theorem hlift_R35A_4449 : ∀ extra : List Nat, (cStmt 999976 (R35ACS_4449 ++ 44 :: extra)) = some (R35ACA_4449, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999976) R35ACS_4449 44 R35ACA_4449 R35Ahclosed_4449

def R35ACS_4450 : List Nat := []
def R35ACA_4450 : (Unit) := (())
theorem R35Ahclosed_4450 : (sSkipWsM 999976 (R35ACS_4450 ++ [44])) = some (R35ACA_4450, [44]) := by rfl
theorem hlift_R35A_4450 : ∀ extra : List Nat, (sSkipWsM 999976 (R35ACS_4450 ++ 44 :: extra)) = some (R35ACA_4450, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999976) R35ACS_4450 44 R35ACA_4450 R35Ahclosed_4450

def R35ACS_4451 : List Nat := []
def R35ACA_4451 : (Unit) := (())
theorem R35Ahclosed_4451 : (sSkipWsM 999975 (R35ACS_4451 ++ [123])) = some (R35ACA_4451, [123]) := by rfl
theorem hlift_R35A_4451 : ∀ extra : List Nat, (sSkipWsM 999975 (R35ACS_4451 ++ 123 :: extra)) = some (R35ACA_4451, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999975) R35ACS_4451 123 R35ACA_4451 R35Ahclosed_4451

def R35ACS_4452 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 48, 44, 34, 99, 111, 108, 34, 58, 50, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 48, 44, 34, 99, 111, 108, 34, 58, 50, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 52, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4452 : (CStmt) := ((CStmt.mk 1843 (CStKind.ckStorageDead 5)))
theorem R35Ahclosed_4452 : (cStmt 999975 (R35ACS_4452 ++ [44])) = some (R35ACA_4452, [44]) := by rfl
theorem hlift_R35A_4452 : ∀ extra : List Nat, (cStmt 999975 (R35ACS_4452 ++ 44 :: extra)) = some (R35ACA_4452, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999975) R35ACS_4452 44 R35ACA_4452 R35Ahclosed_4452

def R35ACS_4453 : List Nat := []
def R35ACA_4453 : (Unit) := (())
theorem R35Ahclosed_4453 : (sSkipWsM 999975 (R35ACS_4453 ++ [44])) = some (R35ACA_4453, [44]) := by rfl
theorem hlift_R35A_4453 : ∀ extra : List Nat, (sSkipWsM 999975 (R35ACS_4453 ++ 44 :: extra)) = some (R35ACA_4453, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999975) R35ACS_4453 44 R35ACA_4453 R35Ahclosed_4453

def R35ACS_4454 : List Nat := []
def R35ACA_4454 : (Unit) := (())
theorem R35Ahclosed_4454 : (sSkipWsM 999974 (R35ACS_4454 ++ [123])) = some (R35ACA_4454, [123]) := by rfl
theorem hlift_R35A_4454 : ∀ extra : List Nat, (sSkipWsM 999974 (R35ACS_4454 ++ 123 :: extra)) = some (R35ACA_4454, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999974) R35ACS_4454 123 R35ACA_4454 R35Ahclosed_4454

def R35ACS_4455 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 48, 44, 34, 99, 111, 108, 34, 58, 50, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 48, 44, 34, 99, 111, 108, 34, 58, 50, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 52, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4455 : (CStmt) := ((CStmt.mk 1844 (CStKind.ckStorageDead 4)))
theorem R35Ahclosed_4455 : (cStmt 999974 (R35ACS_4455 ++ [44])) = some (R35ACA_4455, [44]) := by rfl
theorem hlift_R35A_4455 : ∀ extra : List Nat, (cStmt 999974 (R35ACS_4455 ++ 44 :: extra)) = some (R35ACA_4455, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999974) R35ACS_4455 44 R35ACA_4455 R35Ahclosed_4455

def R35ACS_4456 : List Nat := []
def R35ACA_4456 : (Unit) := (())
theorem R35Ahclosed_4456 : (sSkipWsM 999974 (R35ACS_4456 ++ [44])) = some (R35ACA_4456, [44]) := by rfl
theorem hlift_R35A_4456 : ∀ extra : List Nat, (sSkipWsM 999974 (R35ACS_4456 ++ 44 :: extra)) = some (R35ACA_4456, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999974) R35ACS_4456 44 R35ACA_4456 R35Ahclosed_4456

def R35ACS_4457 : List Nat := []
def R35ACA_4457 : (Unit) := (())
theorem R35Ahclosed_4457 : (sSkipWsM 999973 (R35ACS_4457 ++ [123])) = some (R35ACA_4457, [123]) := by rfl
theorem hlift_R35A_4457 : ∀ extra : List Nat, (sSkipWsM 999973 (R35ACS_4457 ++ 123 :: extra)) = some (R35ACA_4457, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999973) R35ACS_4457 123 R35ACA_4457 R35Ahclosed_4457

def R35ACS_4458 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 49, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 49, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 52, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4458 : (CStmt) := ((CStmt.mk 1845 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_4458 : (cStmt 999973 (R35ACS_4458 ++ [44])) = some (R35ACA_4458, [44]) := by rfl
theorem hlift_R35A_4458 : ∀ extra : List Nat, (cStmt 999973 (R35ACS_4458 ++ 44 :: extra)) = some (R35ACA_4458, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999973) R35ACS_4458 44 R35ACA_4458 R35Ahclosed_4458

def R35ACS_4459 : List Nat := []
def R35ACA_4459 : (Unit) := (())
theorem R35Ahclosed_4459 : (sSkipWsM 999973 (R35ACS_4459 ++ [44])) = some (R35ACA_4459, [44]) := by rfl
theorem hlift_R35A_4459 : ∀ extra : List Nat, (sSkipWsM 999973 (R35ACS_4459 ++ 44 :: extra)) = some (R35ACA_4459, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999973) R35ACS_4459 44 R35ACA_4459 R35Ahclosed_4459

def R35ACS_4460 : List Nat := []
def R35ACA_4460 : (Unit) := (())
theorem R35Ahclosed_4460 : (sSkipWsM 999972 (R35ACS_4460 ++ [123])) = some (R35ACA_4460, [123]) := by rfl
theorem hlift_R35A_4460 : ∀ extra : List Nat, (sSkipWsM 999972 (R35ACS_4460 ++ 123 :: extra)) = some (R35ACA_4460, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999972) R35ACS_4460 123 R35ACA_4460 R35Ahclosed_4460

def R35ACS_4461 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 50, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 50, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 52, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4461 : (CStmt) := ((CStmt.mk 1846 (CStKind.ckStorageDead 7)))
theorem R35Ahclosed_4461 : (cStmt 999972 (R35ACS_4461 ++ [44])) = some (R35ACA_4461, [44]) := by rfl
theorem hlift_R35A_4461 : ∀ extra : List Nat, (cStmt 999972 (R35ACS_4461 ++ 44 :: extra)) = some (R35ACA_4461, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999972) R35ACS_4461 44 R35ACA_4461 R35Ahclosed_4461

def R35ACS_4462 : List Nat := []
def R35ACA_4462 : (Unit) := (())
theorem R35Ahclosed_4462 : (sSkipWsM 999972 (R35ACS_4462 ++ [44])) = some (R35ACA_4462, [44]) := by rfl
theorem hlift_R35A_4462 : ∀ extra : List Nat, (sSkipWsM 999972 (R35ACS_4462 ++ 44 :: extra)) = some (R35ACA_4462, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999972) R35ACS_4462 44 R35ACA_4462 R35Ahclosed_4462

def R35ACS_4463 : List Nat := []
def R35ACA_4463 : (Unit) := (())
theorem R35Ahclosed_4463 : (sSkipWsM 999971 (R35ACS_4463 ++ [123])) = some (R35ACA_4463, [123]) := by rfl
theorem hlift_R35A_4463 : ∀ extra : List Nat, (sSkipWsM 999971 (R35ACS_4463 ++ 123 :: extra)) = some (R35ACA_4463, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999971) R35ACS_4463 123 R35ACA_4463 R35Ahclosed_4463

end MirAlloc
