import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1472 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 51, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 53, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_1472 : (Unit) := (())
theorem R35Ahclosed_1472 : (cSkipVal 999861 (R35ACS_1472 ++ [44])) = some (R35ACA_1472, [44]) := by rfl
theorem hlift_R35A_1472 : ∀ extra : List Nat, (cSkipVal 999861 (R35ACS_1472 ++ 44 :: extra)) = some (R35ACA_1472, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999861) R35ACS_1472 44 R35ACA_1472 R35Ahclosed_1472

def R35ACS_1473 : List Nat := [44]
def R35ACA_1473 : (Unit) := (())
theorem R35Ahclosed_1473 : ((sExpectLitM [44] (999861)) (R35ACS_1473 ++ [34])) = some (R35ACA_1473, [34]) := by rfl
theorem hlift_R35A_1473 : ∀ extra : List Nat, ((sExpectLitM [44] (999861)) (R35ACS_1473 ++ 34 :: extra)) = some (R35ACA_1473, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999861)) R35ACS_1473 34 R35ACA_1473 R35Ahclosed_1473

def R35ACS_1474 : List Nat := [34, 105, 100, 34]
def R35ACA_1474 : (Unit) := (())
theorem R35Ahclosed_1474 : ((sExpectLitM [34, 105, 100, 34] (999861)) (R35ACS_1474 ++ [58])) = some (R35ACA_1474, [58]) := by rfl
theorem hlift_R35A_1474 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999861)) (R35ACS_1474 ++ 58 :: extra)) = some (R35ACA_1474, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999861)) R35ACS_1474 58 R35ACA_1474 R35Ahclosed_1474

def R35ACS_1475 : List Nat := [58]
def R35ACA_1475 : (Unit) := (())
theorem R35Ahclosed_1475 : ((sExpectLitM [58] (999861)) (R35ACS_1475 ++ [56])) = some (R35ACA_1475, [56]) := by rfl
theorem hlift_R35A_1475 : ∀ extra : List Nat, ((sExpectLitM [58] (999861)) (R35ACS_1475 ++ 56 :: extra)) = some (R35ACA_1475, 56 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999861)) R35ACS_1475 56 R35ACA_1475 R35Ahclosed_1475

def R35ACS_1476 : List Nat := [56, 55]
def R35ACA_1476 : (Nat) := (87)
theorem R35Ahclosed_1476 : (cNat 999861 (R35ACS_1476 ++ [44])) = some (R35ACA_1476, [44]) := by rfl
theorem hlift_R35A_1476 : ∀ extra : List Nat, (cNat 999861 (R35ACS_1476 ++ 44 :: extra)) = some (R35ACA_1476, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999861) R35ACS_1476 44 R35ACA_1476 R35Ahclosed_1476

def R35ACS_1477 : List Nat := [44]
def R35ACA_1477 : (Unit) := (())
theorem R35Ahclosed_1477 : ((sExpectLitM [44] (999861)) (R35ACS_1477 ++ [34])) = some (R35ACA_1477, [34]) := by rfl
theorem hlift_R35A_1477 : ∀ extra : List Nat, ((sExpectLitM [44] (999861)) (R35ACS_1477 ++ 34 :: extra)) = some (R35ACA_1477, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999861)) R35ACS_1477 34 R35ACA_1477 R35Ahclosed_1477

def R35ACS_1478 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_1478 : (Unit) := (())
theorem R35Ahclosed_1478 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999861)) (R35ACS_1478 ++ [58])) = some (R35ACA_1478, [58]) := by rfl
theorem hlift_R35A_1478 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999861)) (R35ACS_1478 ++ 58 :: extra)) = some (R35ACA_1478, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999861)) R35ACS_1478 58 R35ACA_1478 R35Ahclosed_1478

def R35ACS_1479 : List Nat := [58]
def R35ACA_1479 : (Unit) := (())
theorem R35Ahclosed_1479 : ((sExpectLitM [58] (999861)) (R35ACS_1479 ++ [91])) = some (R35ACA_1479, [91]) := by rfl
theorem hlift_R35A_1479 : ∀ extra : List Nat, ((sExpectLitM [58] (999861)) (R35ACS_1479 ++ 91 :: extra)) = some (R35ACA_1479, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999861)) R35ACS_1479 91 R35ACA_1479 R35Ahclosed_1479

def R35ACS_1480 : List Nat := [91]
def R35ACA_1480 : (Unit) := (())
theorem R35Ahclosed_1480 : ((sExpectLitM [91] (999861)) (R35ACS_1480 ++ [123])) = some (R35ACA_1480, [123]) := by rfl
theorem hlift_R35A_1480 : ∀ extra : List Nat, ((sExpectLitM [91] (999861)) (R35ACS_1480 ++ 123 :: extra)) = some (R35ACA_1480, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999861)) R35ACS_1480 123 R35ACA_1480 R35Ahclosed_1480

def R35ACS_1481 : List Nat := []
def R35ACA_1481 : (Unit) := (())
theorem R35Ahclosed_1481 : (sSkipWsM 999860 (R35ACS_1481 ++ [123])) = some (R35ACA_1481, [123]) := by rfl
theorem hlift_R35A_1481 : ∀ extra : List Nat, (sSkipWsM 999860 (R35ACS_1481 ++ 123 :: extra)) = some (R35ACA_1481, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999860) R35ACS_1481 123 R35ACA_1481 R35Ahclosed_1481

def R35ACS_1482 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 51, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 51, 44, 34, 99, 111, 108, 34, 58, 50, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 53, 55, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 53, 54, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1482 : (CStmt) := ((CStmt.mk 573 (CStKind.ckStorageLive 56)))
theorem R35Ahclosed_1482 : (cStmt 999860 (R35ACS_1482 ++ [44])) = some (R35ACA_1482, [44]) := by rfl
theorem hlift_R35A_1482 : ∀ extra : List Nat, (cStmt 999860 (R35ACS_1482 ++ 44 :: extra)) = some (R35ACA_1482, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999860) R35ACS_1482 44 R35ACA_1482 R35Ahclosed_1482

def R35ACS_1483 : List Nat := []
def R35ACA_1483 : (Unit) := (())
theorem R35Ahclosed_1483 : (sSkipWsM 999860 (R35ACS_1483 ++ [44])) = some (R35ACA_1483, [44]) := by rfl
theorem hlift_R35A_1483 : ∀ extra : List Nat, (sSkipWsM 999860 (R35ACS_1483 ++ 44 :: extra)) = some (R35ACA_1483, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999860) R35ACS_1483 44 R35ACA_1483 R35Ahclosed_1483

def R35ACS_1484 : List Nat := []
def R35ACA_1484 : (Unit) := (())
theorem R35Ahclosed_1484 : (sSkipWsM 999859 (R35ACS_1484 ++ [123])) = some (R35ACA_1484, [123]) := by rfl
theorem hlift_R35A_1484 : ∀ extra : List Nat, (sSkipWsM 999859 (R35ACS_1484 ++ 123 :: extra)) = some (R35ACA_1484, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999859) R35ACS_1484 123 R35ACA_1484 R35Ahclosed_1484

def R35ACS_1485 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 51, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 51, 44, 34, 99, 111, 108, 34, 58, 52, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 53, 55, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 53, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1485 : (CStmt) := ((CStmt.mk 574 (CStKind.ckStorageLive 57)))
theorem R35Ahclosed_1485 : (cStmt 999859 (R35ACS_1485 ++ [44])) = some (R35ACA_1485, [44]) := by rfl
theorem hlift_R35A_1485 : ∀ extra : List Nat, (cStmt 999859 (R35ACS_1485 ++ 44 :: extra)) = some (R35ACA_1485, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999859) R35ACS_1485 44 R35ACA_1485 R35Ahclosed_1485

def R35ACS_1486 : List Nat := []
def R35ACA_1486 : (Unit) := (())
theorem R35Ahclosed_1486 : (sSkipWsM 999859 (R35ACS_1486 ++ [44])) = some (R35ACA_1486, [44]) := by rfl
theorem hlift_R35A_1486 : ∀ extra : List Nat, (sSkipWsM 999859 (R35ACS_1486 ++ 44 :: extra)) = some (R35ACA_1486, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999859) R35ACS_1486 44 R35ACA_1486 R35Ahclosed_1486

def R35ACS_1487 : List Nat := []
def R35ACA_1487 : (Unit) := (())
theorem R35Ahclosed_1487 : (sSkipWsM 999858 (R35ACS_1487 ++ [123])) = some (R35ACA_1487, [123]) := by rfl
theorem hlift_R35A_1487 : ∀ extra : List Nat, (sSkipWsM 999858 (R35ACS_1487 ++ 123 :: extra)) = some (R35ACA_1487, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999858) R35ACS_1487 123 R35ACA_1487 R35Ahclosed_1487

end MirAlloc
