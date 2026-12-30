import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3488 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 51, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 51, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 52, 54, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 56, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3488 : (CStmt) := ((CStmt.mk 1461 (CStKind.ckStorageDead 80)))
theorem R35Ahclosed_3488 : (cStmt 999778 (R35ACS_3488 ++ [44])) = some (R35ACA_3488, [44]) := by rfl
theorem hlift_R35A_3488 : ∀ extra : List Nat, (cStmt 999778 (R35ACS_3488 ++ 44 :: extra)) = some (R35ACA_3488, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999778) R35ACS_3488 44 R35ACA_3488 R35Ahclosed_3488

def R35ACS_3489 : List Nat := []
def R35ACA_3489 : (Unit) := (())
theorem R35Ahclosed_3489 : (sSkipWsM 999778 (R35ACS_3489 ++ [44])) = some (R35ACA_3489, [44]) := by rfl
theorem hlift_R35A_3489 : ∀ extra : List Nat, (sSkipWsM 999778 (R35ACS_3489 ++ 44 :: extra)) = some (R35ACA_3489, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999778) R35ACS_3489 44 R35ACA_3489 R35Ahclosed_3489

def R35ACS_3490 : List Nat := []
def R35ACA_3490 : (Unit) := (())
theorem R35Ahclosed_3490 : (sSkipWsM 999777 (R35ACS_3490 ++ [123])) = some (R35ACA_3490, [123]) := by rfl
theorem hlift_R35A_3490 : ∀ extra : List Nat, (sSkipWsM 999777 (R35ACS_3490 ++ 123 :: extra)) = some (R35ACA_3490, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999777) R35ACS_3490 123 R35ACA_3490 R35Ahclosed_3490

def R35ACS_3491 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 51, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 51, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 52, 54, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 55, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3491 : (CStmt) := ((CStmt.mk 1462 (CStKind.ckStorageDead 75)))
theorem R35Ahclosed_3491 : (cStmt 999777 (R35ACS_3491 ++ [44])) = some (R35ACA_3491, [44]) := by rfl
theorem hlift_R35A_3491 : ∀ extra : List Nat, (cStmt 999777 (R35ACS_3491 ++ 44 :: extra)) = some (R35ACA_3491, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999777) R35ACS_3491 44 R35ACA_3491 R35Ahclosed_3491

def R35ACS_3492 : List Nat := []
def R35ACA_3492 : (Unit) := (())
theorem R35Ahclosed_3492 : (sSkipWsM 999777 (R35ACS_3492 ++ [44])) = some (R35ACA_3492, [44]) := by rfl
theorem hlift_R35A_3492 : ∀ extra : List Nat, (sSkipWsM 999777 (R35ACS_3492 ++ 44 :: extra)) = some (R35ACA_3492, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999777) R35ACS_3492 44 R35ACA_3492 R35Ahclosed_3492

def R35ACS_3493 : List Nat := []
def R35ACA_3493 : (Unit) := (())
theorem R35Ahclosed_3493 : (sSkipWsM 999776 (R35ACS_3493 ++ [123])) = some (R35ACA_3493, [123]) := by rfl
theorem hlift_R35A_3493 : ∀ extra : List Nat, (sSkipWsM 999776 (R35ACS_3493 ++ 123 :: extra)) = some (R35ACA_3493, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999776) R35ACS_3493 123 R35ACA_3493 R35Ahclosed_3493

def R35ACS_3494 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 51, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 51, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 52, 54, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 55, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3494 : (CStmt) := ((CStmt.mk 1463 (CStKind.ckStorageDead 70)))
theorem R35Ahclosed_3494 : (cStmt 999776 (R35ACS_3494 ++ [93])) = some (R35ACA_3494, [93]) := by rfl
theorem hlift_R35A_3494 : ∀ extra : List Nat, (cStmt 999776 (R35ACS_3494 ++ 93 :: extra)) = some (R35ACA_3494, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999776) R35ACS_3494 93 R35ACA_3494 R35Ahclosed_3494

def R35ACS_3495 : List Nat := []
def R35ACA_3495 : (Unit) := (())
theorem R35Ahclosed_3495 : (sSkipWsM 999776 (R35ACS_3495 ++ [93])) = some (R35ACA_3495, [93]) := by rfl
theorem hlift_R35A_3495 : ∀ extra : List Nat, (sSkipWsM 999776 (R35ACS_3495 ++ 93 :: extra)) = some (R35ACA_3495, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999776) R35ACS_3495 93 R35ACA_3495 R35Ahclosed_3495

def R35ACS_3496 : List Nat := [125]
def R35ACA_3496 : (Unit) := (())
theorem R35Ahclosed_3496 : ((sExpectLitM [125] (999862)) (R35ACS_3496 ++ [44])) = some (R35ACA_3496, [44]) := by rfl
theorem hlift_R35A_3496 : ∀ extra : List Nat, ((sExpectLitM [125] (999862)) (R35ACS_3496 ++ 44 :: extra)) = some (R35ACA_3496, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999862)) R35ACS_3496 44 R35ACA_3496 R35Ahclosed_3496

def R35ACS_3497 : List Nat := []
def R35ACA_3497 : (Unit) := (())
theorem R35Ahclosed_3497 : (sSkipWsM 999863 (R35ACS_3497 ++ [44])) = some (R35ACA_3497, [44]) := by rfl
theorem hlift_R35A_3497 : ∀ extra : List Nat, (sSkipWsM 999863 (R35ACS_3497 ++ 44 :: extra)) = some (R35ACA_3497, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999863) R35ACS_3497 44 R35ACA_3497 R35Ahclosed_3497

def R35ACS_3498 : List Nat := []
def R35ACA_3498 : (Unit) := (())
theorem R35Ahclosed_3498 : (sSkipWsM 999862 (R35ACS_3498 ++ [123])) = some (R35ACA_3498, [123]) := by rfl
theorem hlift_R35A_3498 : ∀ extra : List Nat, (sSkipWsM 999862 (R35ACS_3498 ++ 123 :: extra)) = some (R35ACA_3498, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999862) R35ACS_3498 123 R35ACA_3498 R35Ahclosed_3498

def R35ACS_3499 : List Nat := [123]
def R35ACA_3499 : (Unit) := (())
theorem R35Ahclosed_3499 : ((sExpectLitM [123] (999861)) (R35ACS_3499 ++ [34])) = some (R35ACA_3499, [34]) := by rfl
theorem hlift_R35A_3499 : ∀ extra : List Nat, ((sExpectLitM [123] (999861)) (R35ACS_3499 ++ 34 :: extra)) = some (R35ACA_3499, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999861)) R35ACS_3499 34 R35ACA_3499 R35Ahclosed_3499

def R35ACS_3500 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_3500 : (Unit) := (())
theorem R35Ahclosed_3500 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999861)) (R35ACS_3500 ++ [58])) = some (R35ACA_3500, [58]) := by rfl
theorem hlift_R35A_3500 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999861)) (R35ACS_3500 ++ 58 :: extra)) = some (R35ACA_3500, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999861)) R35ACS_3500 58 R35ACA_3500 R35Ahclosed_3500

def R35ACS_3501 : List Nat := [58]
def R35ACA_3501 : (Unit) := (())
theorem R35Ahclosed_3501 : ((sExpectLitM [58] (999861)) (R35ACS_3501 ++ [123])) = some (R35ACA_3501, [123]) := by rfl
theorem hlift_R35A_3501 : ∀ extra : List Nat, ((sExpectLitM [58] (999861)) (R35ACS_3501 ++ 123 :: extra)) = some (R35ACA_3501, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999861)) R35ACS_3501 123 R35ACA_3501 R35Ahclosed_3501

def R35ACS_3502 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 52, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 54, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_3502 : (Unit) := (())
theorem R35Ahclosed_3502 : (cSkipVal 999861 (R35ACS_3502 ++ [44])) = some (R35ACA_3502, [44]) := by rfl
theorem hlift_R35A_3502 : ∀ extra : List Nat, (cSkipVal 999861 (R35ACS_3502 ++ 44 :: extra)) = some (R35ACA_3502, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999861) R35ACS_3502 44 R35ACA_3502 R35Ahclosed_3502

def R35ACS_3503 : List Nat := [44]
def R35ACA_3503 : (Unit) := (())
theorem R35Ahclosed_3503 : ((sExpectLitM [44] (999861)) (R35ACS_3503 ++ [34])) = some (R35ACA_3503, [34]) := by rfl
theorem hlift_R35A_3503 : ∀ extra : List Nat, ((sExpectLitM [44] (999861)) (R35ACS_3503 ++ 34 :: extra)) = some (R35ACA_3503, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999861)) R35ACS_3503 34 R35ACA_3503 R35Ahclosed_3503

end MirAlloc
