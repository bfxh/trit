import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1456 : List Nat := []
def R35ACA_1456 : (Unit) := (())
theorem R35Ahclosed_1456 : (sSkipWsM 999779 (R35ACS_1456 ++ [44])) = some (R35ACA_1456, [44]) := by rfl
theorem hlift_R35A_1456 : ∀ extra : List Nat, (sSkipWsM 999779 (R35ACS_1456 ++ 44 :: extra)) = some (R35ACA_1456, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999779) R35ACS_1456 44 R35ACA_1456 R35Ahclosed_1456

def R35ACS_1457 : List Nat := []
def R35ACA_1457 : (Unit) := (())
theorem R35Ahclosed_1457 : (sSkipWsM 999778 (R35ACS_1457 ++ [123])) = some (R35ACA_1457, [123]) := by rfl
theorem hlift_R35A_1457 : ∀ extra : List Nat, (sSkipWsM 999778 (R35ACS_1457 ++ 123 :: extra)) = some (R35ACA_1457, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999778) R35ACS_1457 123 R35ACA_1457 R35Ahclosed_1457

def R35ACS_1458 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 50, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 50, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 53, 54, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 56, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1458 : (CStmt) := ((CStmt.mk 569 (CStKind.ckStorageDead 80)))
theorem R35Ahclosed_1458 : (cStmt 999778 (R35ACS_1458 ++ [44])) = some (R35ACA_1458, [44]) := by rfl
theorem hlift_R35A_1458 : ∀ extra : List Nat, (cStmt 999778 (R35ACS_1458 ++ 44 :: extra)) = some (R35ACA_1458, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999778) R35ACS_1458 44 R35ACA_1458 R35Ahclosed_1458

def R35ACS_1459 : List Nat := []
def R35ACA_1459 : (Unit) := (())
theorem R35Ahclosed_1459 : (sSkipWsM 999778 (R35ACS_1459 ++ [44])) = some (R35ACA_1459, [44]) := by rfl
theorem hlift_R35A_1459 : ∀ extra : List Nat, (sSkipWsM 999778 (R35ACS_1459 ++ 44 :: extra)) = some (R35ACA_1459, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999778) R35ACS_1459 44 R35ACA_1459 R35Ahclosed_1459

def R35ACS_1460 : List Nat := []
def R35ACA_1460 : (Unit) := (())
theorem R35Ahclosed_1460 : (sSkipWsM 999777 (R35ACS_1460 ++ [123])) = some (R35ACA_1460, [123]) := by rfl
theorem hlift_R35A_1460 : ∀ extra : List Nat, (sSkipWsM 999777 (R35ACS_1460 ++ 123 :: extra)) = some (R35ACA_1460, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999777) R35ACS_1460 123 R35ACA_1460 R35Ahclosed_1460

def R35ACS_1461 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 50, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 50, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 53, 55, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 55, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1461 : (CStmt) := ((CStmt.mk 570 (CStKind.ckStorageDead 75)))
theorem R35Ahclosed_1461 : (cStmt 999777 (R35ACS_1461 ++ [44])) = some (R35ACA_1461, [44]) := by rfl
theorem hlift_R35A_1461 : ∀ extra : List Nat, (cStmt 999777 (R35ACS_1461 ++ 44 :: extra)) = some (R35ACA_1461, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999777) R35ACS_1461 44 R35ACA_1461 R35Ahclosed_1461

def R35ACS_1462 : List Nat := []
def R35ACA_1462 : (Unit) := (())
theorem R35Ahclosed_1462 : (sSkipWsM 999777 (R35ACS_1462 ++ [44])) = some (R35ACA_1462, [44]) := by rfl
theorem hlift_R35A_1462 : ∀ extra : List Nat, (sSkipWsM 999777 (R35ACS_1462 ++ 44 :: extra)) = some (R35ACA_1462, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999777) R35ACS_1462 44 R35ACA_1462 R35Ahclosed_1462

def R35ACS_1463 : List Nat := []
def R35ACA_1463 : (Unit) := (())
theorem R35Ahclosed_1463 : (sSkipWsM 999776 (R35ACS_1463 ++ [123])) = some (R35ACA_1463, [123]) := by rfl
theorem hlift_R35A_1463 : ∀ extra : List Nat, (sSkipWsM 999776 (R35ACS_1463 ++ 123 :: extra)) = some (R35ACA_1463, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999776) R35ACS_1463 123 R35ACA_1463 R35Ahclosed_1463

def R35ACS_1464 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 50, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 50, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 53, 55, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 55, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1464 : (CStmt) := ((CStmt.mk 571 (CStKind.ckStorageDead 70)))
theorem R35Ahclosed_1464 : (cStmt 999776 (R35ACS_1464 ++ [93])) = some (R35ACA_1464, [93]) := by rfl
theorem hlift_R35A_1464 : ∀ extra : List Nat, (cStmt 999776 (R35ACS_1464 ++ 93 :: extra)) = some (R35ACA_1464, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999776) R35ACS_1464 93 R35ACA_1464 R35Ahclosed_1464

def R35ACS_1465 : List Nat := []
def R35ACA_1465 : (Unit) := (())
theorem R35Ahclosed_1465 : (sSkipWsM 999776 (R35ACS_1465 ++ [93])) = some (R35ACA_1465, [93]) := by rfl
theorem hlift_R35A_1465 : ∀ extra : List Nat, (sSkipWsM 999776 (R35ACS_1465 ++ 93 :: extra)) = some (R35ACA_1465, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999776) R35ACS_1465 93 R35ACA_1465 R35Ahclosed_1465

def R35ACS_1466 : List Nat := [125]
def R35ACA_1466 : (Unit) := (())
theorem R35Ahclosed_1466 : ((sExpectLitM [125] (999862)) (R35ACS_1466 ++ [44])) = some (R35ACA_1466, [44]) := by rfl
theorem hlift_R35A_1466 : ∀ extra : List Nat, ((sExpectLitM [125] (999862)) (R35ACS_1466 ++ 44 :: extra)) = some (R35ACA_1466, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999862)) R35ACS_1466 44 R35ACA_1466 R35Ahclosed_1466

def R35ACS_1467 : List Nat := []
def R35ACA_1467 : (Unit) := (())
theorem R35Ahclosed_1467 : (sSkipWsM 999863 (R35ACS_1467 ++ [44])) = some (R35ACA_1467, [44]) := by rfl
theorem hlift_R35A_1467 : ∀ extra : List Nat, (sSkipWsM 999863 (R35ACS_1467 ++ 44 :: extra)) = some (R35ACA_1467, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999863) R35ACS_1467 44 R35ACA_1467 R35Ahclosed_1467

def R35ACS_1468 : List Nat := []
def R35ACA_1468 : (Unit) := (())
theorem R35Ahclosed_1468 : (sSkipWsM 999862 (R35ACS_1468 ++ [123])) = some (R35ACA_1468, [123]) := by rfl
theorem hlift_R35A_1468 : ∀ extra : List Nat, (sSkipWsM 999862 (R35ACS_1468 ++ 123 :: extra)) = some (R35ACA_1468, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999862) R35ACS_1468 123 R35ACA_1468 R35Ahclosed_1468

def R35ACS_1469 : List Nat := [123]
def R35ACA_1469 : (Unit) := (())
theorem R35Ahclosed_1469 : ((sExpectLitM [123] (999861)) (R35ACS_1469 ++ [34])) = some (R35ACA_1469, [34]) := by rfl
theorem hlift_R35A_1469 : ∀ extra : List Nat, ((sExpectLitM [123] (999861)) (R35ACS_1469 ++ 34 :: extra)) = some (R35ACA_1469, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999861)) R35ACS_1469 34 R35ACA_1469 R35Ahclosed_1469

def R35ACS_1470 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_1470 : (Unit) := (())
theorem R35Ahclosed_1470 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999861)) (R35ACS_1470 ++ [58])) = some (R35ACA_1470, [58]) := by rfl
theorem hlift_R35A_1470 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999861)) (R35ACS_1470 ++ 58 :: extra)) = some (R35ACA_1470, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999861)) R35ACS_1470 58 R35ACA_1470 R35Ahclosed_1470

def R35ACS_1471 : List Nat := [58]
def R35ACA_1471 : (Unit) := (())
theorem R35Ahclosed_1471 : ((sExpectLitM [58] (999861)) (R35ACS_1471 ++ [123])) = some (R35ACA_1471, [123]) := by rfl
theorem hlift_R35A_1471 : ∀ extra : List Nat, ((sExpectLitM [58] (999861)) (R35ACS_1471 ++ 123 :: extra)) = some (R35ACA_1471, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999861)) R35ACS_1471 123 R35ACA_1471 R35Ahclosed_1471

end MirAlloc
