import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4032 : List Nat := []
def R35ACA_4032 : (Unit) := (())
theorem R35Ahclosed_4032 : (sSkipWsM 999935 (R35ACS_4032 ++ [44])) = some (R35ACA_4032, [44]) := by rfl
theorem hlift_R35A_4032 : ∀ extra : List Nat, (sSkipWsM 999935 (R35ACS_4032 ++ 44 :: extra)) = some (R35ACA_4032, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999935) R35ACS_4032 44 R35ACA_4032 R35Ahclosed_4032

def R35ACS_4033 : List Nat := []
def R35ACA_4033 : (Unit) := (())
theorem R35Ahclosed_4033 : (sSkipWsM 999934 (R35ACS_4033 ++ [123])) = some (R35ACA_4033, [123]) := by rfl
theorem hlift_R35A_4033 : ∀ extra : List Nat, (sSkipWsM 999934 (R35ACS_4033 ++ 123 :: extra)) = some (R35ACA_4033, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999934) R35ACS_4033 123 R35ACA_4033 R35Ahclosed_4033

def R35ACS_4034 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 55, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4034 : (CStmt) := ((CStmt.mk 1771 (CStKind.ckStorageDead 17)))
theorem R35Ahclosed_4034 : (cStmt 999934 (R35ACS_4034 ++ [44])) = some (R35ACA_4034, [44]) := by rfl
theorem hlift_R35A_4034 : ∀ extra : List Nat, (cStmt 999934 (R35ACS_4034 ++ 44 :: extra)) = some (R35ACA_4034, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999934) R35ACS_4034 44 R35ACA_4034 R35Ahclosed_4034

def R35ACS_4035 : List Nat := []
def R35ACA_4035 : (Unit) := (())
theorem R35Ahclosed_4035 : (sSkipWsM 999934 (R35ACS_4035 ++ [44])) = some (R35ACA_4035, [44]) := by rfl
theorem hlift_R35A_4035 : ∀ extra : List Nat, (sSkipWsM 999934 (R35ACS_4035 ++ 44 :: extra)) = some (R35ACA_4035, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999934) R35ACS_4035 44 R35ACA_4035 R35Ahclosed_4035

def R35ACS_4036 : List Nat := []
def R35ACA_4036 : (Unit) := (())
theorem R35Ahclosed_4036 : (sSkipWsM 999933 (R35ACS_4036 ++ [123])) = some (R35ACA_4036, [123]) := by rfl
theorem hlift_R35A_4036 : ∀ extra : List Nat, (sSkipWsM 999933 (R35ACS_4036 ++ 123 :: extra)) = some (R35ACA_4036, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999933) R35ACS_4036 123 R35ACA_4036 R35Ahclosed_4036

def R35ACS_4037 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 55, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4037 : (CStmt) := ((CStmt.mk 1772 (CStKind.ckStorageDead 13)))
theorem R35Ahclosed_4037 : (cStmt 999933 (R35ACS_4037 ++ [44])) = some (R35ACA_4037, [44]) := by rfl
theorem hlift_R35A_4037 : ∀ extra : List Nat, (cStmt 999933 (R35ACS_4037 ++ 44 :: extra)) = some (R35ACA_4037, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999933) R35ACS_4037 44 R35ACA_4037 R35Ahclosed_4037

def R35ACS_4038 : List Nat := []
def R35ACA_4038 : (Unit) := (())
theorem R35Ahclosed_4038 : (sSkipWsM 999933 (R35ACS_4038 ++ [44])) = some (R35ACA_4038, [44]) := by rfl
theorem hlift_R35A_4038 : ∀ extra : List Nat, (sSkipWsM 999933 (R35ACS_4038 ++ 44 :: extra)) = some (R35ACA_4038, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999933) R35ACS_4038 44 R35ACA_4038 R35Ahclosed_4038

def R35ACS_4039 : List Nat := []
def R35ACA_4039 : (Unit) := (())
theorem R35Ahclosed_4039 : (sSkipWsM 999932 (R35ACS_4039 ++ [123])) = some (R35ACA_4039, [123]) := by rfl
theorem hlift_R35A_4039 : ∀ extra : List Nat, (sSkipWsM 999932 (R35ACS_4039 ++ 123 :: extra)) = some (R35ACA_4039, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999932) R35ACS_4039 123 R35ACA_4039 R35Ahclosed_4039

def R35ACS_4040 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 55, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4040 : (CStmt) := ((CStmt.mk 1773 (CStKind.ckStorageDead 11)))
theorem R35Ahclosed_4040 : (cStmt 999932 (R35ACS_4040 ++ [44])) = some (R35ACA_4040, [44]) := by rfl
theorem hlift_R35A_4040 : ∀ extra : List Nat, (cStmt 999932 (R35ACS_4040 ++ 44 :: extra)) = some (R35ACA_4040, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999932) R35ACS_4040 44 R35ACA_4040 R35Ahclosed_4040

def R35ACS_4041 : List Nat := []
def R35ACA_4041 : (Unit) := (())
theorem R35Ahclosed_4041 : (sSkipWsM 999932 (R35ACS_4041 ++ [44])) = some (R35ACA_4041, [44]) := by rfl
theorem hlift_R35A_4041 : ∀ extra : List Nat, (sSkipWsM 999932 (R35ACS_4041 ++ 44 :: extra)) = some (R35ACA_4041, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999932) R35ACS_4041 44 R35ACA_4041 R35Ahclosed_4041

def R35ACS_4042 : List Nat := []
def R35ACA_4042 : (Unit) := (())
theorem R35Ahclosed_4042 : (sSkipWsM 999931 (R35ACS_4042 ++ [123])) = some (R35ACA_4042, [123]) := by rfl
theorem hlift_R35A_4042 : ∀ extra : List Nat, (sSkipWsM 999931 (R35ACS_4042 ++ 123 :: extra)) = some (R35ACA_4042, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999931) R35ACS_4042 123 R35ACA_4042 R35Ahclosed_4042

def R35ACS_4043 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 56, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4043 : (CStmt) := ((CStmt.mk 1780 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_4043 : (cStmt 999931 (R35ACS_4043 ++ [44])) = some (R35ACA_4043, [44]) := by rfl
theorem hlift_R35A_4043 : ∀ extra : List Nat, (cStmt 999931 (R35ACS_4043 ++ 44 :: extra)) = some (R35ACA_4043, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999931) R35ACS_4043 44 R35ACA_4043 R35Ahclosed_4043

def R35ACS_4044 : List Nat := []
def R35ACA_4044 : (Unit) := (())
theorem R35Ahclosed_4044 : (sSkipWsM 999931 (R35ACS_4044 ++ [44])) = some (R35ACA_4044, [44]) := by rfl
theorem hlift_R35A_4044 : ∀ extra : List Nat, (sSkipWsM 999931 (R35ACS_4044 ++ 44 :: extra)) = some (R35ACA_4044, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999931) R35ACS_4044 44 R35ACA_4044 R35Ahclosed_4044

def R35ACS_4045 : List Nat := []
def R35ACA_4045 : (Unit) := (())
theorem R35Ahclosed_4045 : (sSkipWsM 999930 (R35ACS_4045 ++ [123])) = some (R35ACA_4045, [123]) := by rfl
theorem hlift_R35A_4045 : ∀ extra : List Nat, (sSkipWsM 999930 (R35ACS_4045 ++ 123 :: extra)) = some (R35ACA_4045, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999930) R35ACS_4045 123 R35ACA_4045 R35Ahclosed_4045

def R35ACS_4046 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 56, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4046 : (CStmt) := ((CStmt.mk 1781 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_4046 : (cStmt 999930 (R35ACS_4046 ++ [44])) = some (R35ACA_4046, [44]) := by rfl
theorem hlift_R35A_4046 : ∀ extra : List Nat, (cStmt 999930 (R35ACS_4046 ++ 44 :: extra)) = some (R35ACA_4046, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999930) R35ACS_4046 44 R35ACA_4046 R35Ahclosed_4046

def R35ACS_4047 : List Nat := []
def R35ACA_4047 : (Unit) := (())
theorem R35Ahclosed_4047 : (sSkipWsM 999930 (R35ACS_4047 ++ [44])) = some (R35ACA_4047, [44]) := by rfl
theorem hlift_R35A_4047 : ∀ extra : List Nat, (sSkipWsM 999930 (R35ACS_4047 ++ 44 :: extra)) = some (R35ACA_4047, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999930) R35ACS_4047 44 R35ACA_4047 R35Ahclosed_4047

end MirAlloc
