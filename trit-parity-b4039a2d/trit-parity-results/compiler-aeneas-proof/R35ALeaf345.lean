import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5520 : List Nat := []
def R35ACA_5520 : (Unit) := (())
theorem R35Ahclosed_5520 : (sSkipWsM 999988 (R35ACS_5520 ++ [44])) = some (R35ACA_5520, [44]) := by rfl
theorem hlift_R35A_5520 : ∀ extra : List Nat, (sSkipWsM 999988 (R35ACS_5520 ++ 44 :: extra)) = some (R35ACA_5520, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999988) R35ACS_5520 44 R35ACA_5520 R35Ahclosed_5520

def R35ACS_5521 : List Nat := []
def R35ACA_5521 : (Unit) := (())
theorem R35Ahclosed_5521 : (sSkipWsM 999987 (R35ACS_5521 ++ [123])) = some (R35ACA_5521, [123]) := by rfl
theorem hlift_R35A_5521 : ∀ extra : List Nat, (sSkipWsM 999987 (R35ACS_5521 ++ 123 :: extra)) = some (R35ACA_5521, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999987) R35ACS_5521 123 R35ACA_5521 R35Ahclosed_5521

def R35ACS_5522 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 49, 50, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5522 : (CStmt) := ((CStmt.mk 2123 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_5522 : (cStmt 999987 (R35ACS_5522 ++ [44])) = some (R35ACA_5522, [44]) := by rfl
theorem hlift_R35A_5522 : ∀ extra : List Nat, (cStmt 999987 (R35ACS_5522 ++ 44 :: extra)) = some (R35ACA_5522, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999987) R35ACS_5522 44 R35ACA_5522 R35Ahclosed_5522

def R35ACS_5523 : List Nat := []
def R35ACA_5523 : (Unit) := (())
theorem R35Ahclosed_5523 : (sSkipWsM 999987 (R35ACS_5523 ++ [44])) = some (R35ACA_5523, [44]) := by rfl
theorem hlift_R35A_5523 : ∀ extra : List Nat, (sSkipWsM 999987 (R35ACS_5523 ++ 44 :: extra)) = some (R35ACA_5523, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999987) R35ACS_5523 44 R35ACA_5523 R35Ahclosed_5523

def R35ACS_5524 : List Nat := []
def R35ACA_5524 : (Unit) := (())
theorem R35Ahclosed_5524 : (sSkipWsM 999986 (R35ACS_5524 ++ [123])) = some (R35ACA_5524, [123]) := by rfl
theorem hlift_R35A_5524 : ∀ extra : List Nat, (sSkipWsM 999986 (R35ACS_5524 ++ 123 :: extra)) = some (R35ACA_5524, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999986) R35ACS_5524 123 R35ACA_5524 R35Ahclosed_5524

def R35ACS_5525 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 49, 50, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5525 : (CStmt) := ((CStmt.mk 2124 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_5525 : (cStmt 999986 (R35ACS_5525 ++ [44])) = some (R35ACA_5525, [44]) := by rfl
theorem hlift_R35A_5525 : ∀ extra : List Nat, (cStmt 999986 (R35ACS_5525 ++ 44 :: extra)) = some (R35ACA_5525, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999986) R35ACS_5525 44 R35ACA_5525 R35Ahclosed_5525

def R35ACS_5526 : List Nat := []
def R35ACA_5526 : (Unit) := (())
theorem R35Ahclosed_5526 : (sSkipWsM 999986 (R35ACS_5526 ++ [44])) = some (R35ACA_5526, [44]) := by rfl
theorem hlift_R35A_5526 : ∀ extra : List Nat, (sSkipWsM 999986 (R35ACS_5526 ++ 44 :: extra)) = some (R35ACA_5526, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999986) R35ACS_5526 44 R35ACA_5526 R35Ahclosed_5526

def R35ACS_5527 : List Nat := []
def R35ACA_5527 : (Unit) := (())
theorem R35Ahclosed_5527 : (sSkipWsM 999985 (R35ACS_5527 ++ [123])) = some (R35ACA_5527, [123]) := by rfl
theorem hlift_R35A_5527 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_5527 ++ 123 :: extra)) = some (R35ACA_5527, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_5527 123 R35ACA_5527 R35Ahclosed_5527

def R35ACS_5528 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 49, 50, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5528 : (CStmt) := ((CStmt.mk 2125 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_5528 : (cStmt 999985 (R35ACS_5528 ++ [44])) = some (R35ACA_5528, [44]) := by rfl
theorem hlift_R35A_5528 : ∀ extra : List Nat, (cStmt 999985 (R35ACS_5528 ++ 44 :: extra)) = some (R35ACA_5528, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999985) R35ACS_5528 44 R35ACA_5528 R35Ahclosed_5528

def R35ACS_5529 : List Nat := []
def R35ACA_5529 : (Unit) := (())
theorem R35Ahclosed_5529 : (sSkipWsM 999985 (R35ACS_5529 ++ [44])) = some (R35ACA_5529, [44]) := by rfl
theorem hlift_R35A_5529 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_5529 ++ 44 :: extra)) = some (R35ACA_5529, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_5529 44 R35ACA_5529 R35Ahclosed_5529

def R35ACS_5530 : List Nat := []
def R35ACA_5530 : (Unit) := (())
theorem R35Ahclosed_5530 : (sSkipWsM 999984 (R35ACS_5530 ++ [123])) = some (R35ACA_5530, [123]) := by rfl
theorem hlift_R35A_5530 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_5530 ++ 123 :: extra)) = some (R35ACA_5530, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_5530 123 R35ACA_5530 R35Ahclosed_5530

def R35ACS_5531 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 49, 50, 54, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5531 : (CStmt) := ((CStmt.mk 2126 CStKind.ckReturn))
theorem R35Ahclosed_5531 : (cStmt 999984 (R35ACS_5531 ++ [93])) = some (R35ACA_5531, [93]) := by rfl
theorem hlift_R35A_5531 : ∀ extra : List Nat, (cStmt 999984 (R35ACS_5531 ++ 93 :: extra)) = some (R35ACA_5531, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999984) R35ACS_5531 93 R35ACA_5531 R35Ahclosed_5531

def R35ACS_5532 : List Nat := []
def R35ACA_5532 : (Unit) := (())
theorem R35Ahclosed_5532 : (sSkipWsM 999984 (R35ACS_5532 ++ [93])) = some (R35ACA_5532, [93]) := by rfl
theorem hlift_R35A_5532 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_5532 ++ 93 :: extra)) = some (R35ACA_5532, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_5532 93 R35ACA_5532 R35Ahclosed_5532

def R35ACS_5533 : List Nat := [125]
def R35ACA_5533 : (Unit) := (())
theorem R35Ahclosed_5533 : ((sExpectLitM [125] (999998)) (R35ACS_5533 ++ [44])) = some (R35ACA_5533, [44]) := by rfl
theorem hlift_R35A_5533 : ∀ extra : List Nat, ((sExpectLitM [125] (999998)) (R35ACS_5533 ++ 44 :: extra)) = some (R35ACA_5533, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999998)) R35ACS_5533 44 R35ACA_5533 R35Ahclosed_5533

def R35ACS_5534 : List Nat := [44]
def R35ACA_5534 : (Unit) := (())
theorem R35Ahclosed_5534 : ((sExpectLitM [44] (999999)) (R35ACS_5534 ++ [34])) = some (R35ACA_5534, [34]) := by rfl
theorem hlift_R35A_5534 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5534 ++ 34 :: extra)) = some (R35ACA_5534, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5534 34 R35ACA_5534 R35Ahclosed_5534

def R35ACS_5535 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_5535 : (Unit) := (())
theorem R35Ahclosed_5535 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5535 ++ [58])) = some (R35ACA_5535, [58]) := by rfl
theorem hlift_R35A_5535 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5535 ++ 58 :: extra)) = some (R35ACA_5535, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_5535 58 R35ACA_5535 R35Ahclosed_5535

end MirAlloc
