import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5024 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 50, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5024 : (CStmt) := ((CStmt.mk 2025 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_5024 : (cStmt 999972 (R35ACS_5024 ++ [44])) = some (R35ACA_5024, [44]) := by rfl
theorem hlift_R35A_5024 : ∀ extra : List Nat, (cStmt 999972 (R35ACS_5024 ++ 44 :: extra)) = some (R35ACA_5024, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999972) R35ACS_5024 44 R35ACA_5024 R35Ahclosed_5024

def R35ACS_5025 : List Nat := []
def R35ACA_5025 : (Unit) := (())
theorem R35Ahclosed_5025 : (sSkipWsM 999972 (R35ACS_5025 ++ [44])) = some (R35ACA_5025, [44]) := by rfl
theorem hlift_R35A_5025 : ∀ extra : List Nat, (sSkipWsM 999972 (R35ACS_5025 ++ 44 :: extra)) = some (R35ACA_5025, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999972) R35ACS_5025 44 R35ACA_5025 R35Ahclosed_5025

def R35ACS_5026 : List Nat := []
def R35ACA_5026 : (Unit) := (())
theorem R35Ahclosed_5026 : (sSkipWsM 999971 (R35ACS_5026 ++ [123])) = some (R35ACA_5026, [123]) := by rfl
theorem hlift_R35A_5026 : ∀ extra : List Nat, (sSkipWsM 999971 (R35ACS_5026 ++ 123 :: extra)) = some (R35ACA_5026, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999971) R35ACS_5026 123 R35ACA_5026 R35Ahclosed_5026

def R35ACS_5027 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 50, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5027 : (CStmt) := ((CStmt.mk 2026 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_5027 : (cStmt 999971 (R35ACS_5027 ++ [44])) = some (R35ACA_5027, [44]) := by rfl
theorem hlift_R35A_5027 : ∀ extra : List Nat, (cStmt 999971 (R35ACS_5027 ++ 44 :: extra)) = some (R35ACA_5027, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999971) R35ACS_5027 44 R35ACA_5027 R35Ahclosed_5027

def R35ACS_5028 : List Nat := []
def R35ACA_5028 : (Unit) := (())
theorem R35Ahclosed_5028 : (sSkipWsM 999971 (R35ACS_5028 ++ [44])) = some (R35ACA_5028, [44]) := by rfl
theorem hlift_R35A_5028 : ∀ extra : List Nat, (sSkipWsM 999971 (R35ACS_5028 ++ 44 :: extra)) = some (R35ACA_5028, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999971) R35ACS_5028 44 R35ACA_5028 R35Ahclosed_5028

def R35ACS_5029 : List Nat := []
def R35ACA_5029 : (Unit) := (())
theorem R35Ahclosed_5029 : (sSkipWsM 999970 (R35ACS_5029 ++ [123])) = some (R35ACA_5029, [123]) := by rfl
theorem hlift_R35A_5029 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_5029 ++ 123 :: extra)) = some (R35ACA_5029, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_5029 123 R35ACA_5029 R35Ahclosed_5029

def R35ACS_5030 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 50, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5030 : (CStmt) := ((CStmt.mk 2027 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_5030 : (cStmt 999970 (R35ACS_5030 ++ [44])) = some (R35ACA_5030, [44]) := by rfl
theorem hlift_R35A_5030 : ∀ extra : List Nat, (cStmt 999970 (R35ACS_5030 ++ 44 :: extra)) = some (R35ACA_5030, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999970) R35ACS_5030 44 R35ACA_5030 R35Ahclosed_5030

def R35ACS_5031 : List Nat := []
def R35ACA_5031 : (Unit) := (())
theorem R35Ahclosed_5031 : (sSkipWsM 999970 (R35ACS_5031 ++ [44])) = some (R35ACA_5031, [44]) := by rfl
theorem hlift_R35A_5031 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_5031 ++ 44 :: extra)) = some (R35ACA_5031, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_5031 44 R35ACA_5031 R35Ahclosed_5031

def R35ACS_5032 : List Nat := []
def R35ACA_5032 : (Unit) := (())
theorem R35Ahclosed_5032 : (sSkipWsM 999969 (R35ACS_5032 ++ [123])) = some (R35ACA_5032, [123]) := by rfl
theorem hlift_R35A_5032 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_5032 ++ 123 :: extra)) = some (R35ACA_5032, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_5032 123 R35ACA_5032 R35Ahclosed_5032

def R35ACS_5033 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 50, 56, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5033 : (CStmt) := ((CStmt.mk 2028 CStKind.ckReturn))
theorem R35Ahclosed_5033 : (cStmt 999969 (R35ACS_5033 ++ [93])) = some (R35ACA_5033, [93]) := by rfl
theorem hlift_R35A_5033 : ∀ extra : List Nat, (cStmt 999969 (R35ACS_5033 ++ 93 :: extra)) = some (R35ACA_5033, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999969) R35ACS_5033 93 R35ACA_5033 R35Ahclosed_5033

def R35ACS_5034 : List Nat := []
def R35ACA_5034 : (Unit) := (())
theorem R35Ahclosed_5034 : (sSkipWsM 999969 (R35ACS_5034 ++ [93])) = some (R35ACA_5034, [93]) := by rfl
theorem hlift_R35A_5034 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_5034 ++ 93 :: extra)) = some (R35ACA_5034, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_5034 93 R35ACA_5034 R35Ahclosed_5034

def R35ACS_5035 : List Nat := [125]
def R35ACA_5035 : (Unit) := (())
theorem R35Ahclosed_5035 : ((sExpectLitM [125] (999998)) (R35ACS_5035 ++ [44])) = some (R35ACA_5035, [44]) := by rfl
theorem hlift_R35A_5035 : ∀ extra : List Nat, ((sExpectLitM [125] (999998)) (R35ACS_5035 ++ 44 :: extra)) = some (R35ACA_5035, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999998)) R35ACS_5035 44 R35ACA_5035 R35Ahclosed_5035

def R35ACS_5036 : List Nat := [44]
def R35ACA_5036 : (Unit) := (())
theorem R35Ahclosed_5036 : ((sExpectLitM [44] (999999)) (R35ACS_5036 ++ [34])) = some (R35ACA_5036, [34]) := by rfl
theorem hlift_R35A_5036 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5036 ++ 34 :: extra)) = some (R35ACA_5036, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5036 34 R35ACA_5036 R35Ahclosed_5036

def R35ACS_5037 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_5037 : (Unit) := (())
theorem R35Ahclosed_5037 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5037 ++ [58])) = some (R35ACA_5037, [58]) := by rfl
theorem hlift_R35A_5037 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5037 ++ 58 :: extra)) = some (R35ACA_5037, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_5037 58 R35ACA_5037 R35Ahclosed_5037

def R35ACS_5038 : List Nat := [58]
def R35ACA_5038 : (Unit) := (())
theorem R35Ahclosed_5038 : ((sExpectLitM [58] (999999)) (R35ACS_5038 ++ [91])) = some (R35ACA_5038, [91]) := by rfl
theorem hlift_R35A_5038 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5038 ++ 91 :: extra)) = some (R35ACA_5038, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5038 91 R35ACA_5038 R35Ahclosed_5038

def R35ACS_5039 : List Nat := [91, 93]
def R35ACA_5039 : (Unit) := (())
theorem R35Ahclosed_5039 : (cSkipVal 999999 (R35ACS_5039 ++ [125])) = some (R35ACA_5039, [125]) := by rfl
theorem hlift_R35A_5039 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5039 ++ 125 :: extra)) = some (R35ACA_5039, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5039 125 R35ACA_5039 R35Ahclosed_5039

end MirAlloc
