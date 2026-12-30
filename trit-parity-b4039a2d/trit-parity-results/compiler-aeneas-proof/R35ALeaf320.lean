import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5120 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 52, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5120 : (CStmt) := ((CStmt.mk 2044 (CStKind.ckStorageDead 5)))
theorem R35Ahclosed_5120 : (cStmt 999986 (R35ACS_5120 ++ [44])) = some (R35ACA_5120, [44]) := by rfl
theorem hlift_R35A_5120 : ∀ extra : List Nat, (cStmt 999986 (R35ACS_5120 ++ 44 :: extra)) = some (R35ACA_5120, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999986) R35ACS_5120 44 R35ACA_5120 R35Ahclosed_5120

def R35ACS_5121 : List Nat := []
def R35ACA_5121 : (Unit) := (())
theorem R35Ahclosed_5121 : (sSkipWsM 999986 (R35ACS_5121 ++ [44])) = some (R35ACA_5121, [44]) := by rfl
theorem hlift_R35A_5121 : ∀ extra : List Nat, (sSkipWsM 999986 (R35ACS_5121 ++ 44 :: extra)) = some (R35ACA_5121, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999986) R35ACS_5121 44 R35ACA_5121 R35Ahclosed_5121

def R35ACS_5122 : List Nat := []
def R35ACA_5122 : (Unit) := (())
theorem R35Ahclosed_5122 : (sSkipWsM 999985 (R35ACS_5122 ++ [123])) = some (R35ACA_5122, [123]) := by rfl
theorem hlift_R35A_5122 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_5122 ++ 123 :: extra)) = some (R35ACA_5122, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_5122 123 R35ACA_5122 R35Ahclosed_5122

def R35ACS_5123 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 52, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5123 : (CStmt) := ((CStmt.mk 2045 (CStKind.ckStorageDead 4)))
theorem R35Ahclosed_5123 : (cStmt 999985 (R35ACS_5123 ++ [44])) = some (R35ACA_5123, [44]) := by rfl
theorem hlift_R35A_5123 : ∀ extra : List Nat, (cStmt 999985 (R35ACS_5123 ++ 44 :: extra)) = some (R35ACA_5123, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999985) R35ACS_5123 44 R35ACA_5123 R35Ahclosed_5123

def R35ACS_5124 : List Nat := []
def R35ACA_5124 : (Unit) := (())
theorem R35Ahclosed_5124 : (sSkipWsM 999985 (R35ACS_5124 ++ [44])) = some (R35ACA_5124, [44]) := by rfl
theorem hlift_R35A_5124 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_5124 ++ 44 :: extra)) = some (R35ACA_5124, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_5124 44 R35ACA_5124 R35Ahclosed_5124

def R35ACS_5125 : List Nat := []
def R35ACA_5125 : (Unit) := (())
theorem R35Ahclosed_5125 : (sSkipWsM 999984 (R35ACS_5125 ++ [123])) = some (R35ACA_5125, [123]) := by rfl
theorem hlift_R35A_5125 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_5125 ++ 123 :: extra)) = some (R35ACA_5125, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_5125 123 R35ACA_5125 R35Ahclosed_5125

def R35ACS_5126 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 52, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5126 : (CStmt) := ((CStmt.mk 2046 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_5126 : (cStmt 999984 (R35ACS_5126 ++ [44])) = some (R35ACA_5126, [44]) := by rfl
theorem hlift_R35A_5126 : ∀ extra : List Nat, (cStmt 999984 (R35ACS_5126 ++ 44 :: extra)) = some (R35ACA_5126, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999984) R35ACS_5126 44 R35ACA_5126 R35Ahclosed_5126

def R35ACS_5127 : List Nat := []
def R35ACA_5127 : (Unit) := (())
theorem R35Ahclosed_5127 : (sSkipWsM 999984 (R35ACS_5127 ++ [44])) = some (R35ACA_5127, [44]) := by rfl
theorem hlift_R35A_5127 : ∀ extra : List Nat, (sSkipWsM 999984 (R35ACS_5127 ++ 44 :: extra)) = some (R35ACA_5127, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999984) R35ACS_5127 44 R35ACA_5127 R35Ahclosed_5127

def R35ACS_5128 : List Nat := []
def R35ACA_5128 : (Unit) := (())
theorem R35Ahclosed_5128 : (sSkipWsM 999983 (R35ACS_5128 ++ [123])) = some (R35ACA_5128, [123]) := by rfl
theorem hlift_R35A_5128 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_5128 ++ 123 :: extra)) = some (R35ACA_5128, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_5128 123 R35ACA_5128 R35Ahclosed_5128

def R35ACS_5129 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 52, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5129 : (CStmt) := ((CStmt.mk 2047 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_5129 : (cStmt 999983 (R35ACS_5129 ++ [44])) = some (R35ACA_5129, [44]) := by rfl
theorem hlift_R35A_5129 : ∀ extra : List Nat, (cStmt 999983 (R35ACS_5129 ++ 44 :: extra)) = some (R35ACA_5129, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999983) R35ACS_5129 44 R35ACA_5129 R35Ahclosed_5129

def R35ACS_5130 : List Nat := []
def R35ACA_5130 : (Unit) := (())
theorem R35Ahclosed_5130 : (sSkipWsM 999983 (R35ACS_5130 ++ [44])) = some (R35ACA_5130, [44]) := by rfl
theorem hlift_R35A_5130 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_5130 ++ 44 :: extra)) = some (R35ACA_5130, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_5130 44 R35ACA_5130 R35Ahclosed_5130

def R35ACS_5131 : List Nat := []
def R35ACA_5131 : (Unit) := (())
theorem R35Ahclosed_5131 : (sSkipWsM 999982 (R35ACS_5131 ++ [123])) = some (R35ACA_5131, [123]) := by rfl
theorem hlift_R35A_5131 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_5131 ++ 123 :: extra)) = some (R35ACA_5131, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_5131 123 R35ACA_5131 R35Ahclosed_5131

def R35ACS_5132 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 52, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5132 : (CStmt) := ((CStmt.mk 2048 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_5132 : (cStmt 999982 (R35ACS_5132 ++ [44])) = some (R35ACA_5132, [44]) := by rfl
theorem hlift_R35A_5132 : ∀ extra : List Nat, (cStmt 999982 (R35ACS_5132 ++ 44 :: extra)) = some (R35ACA_5132, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999982) R35ACS_5132 44 R35ACA_5132 R35Ahclosed_5132

def R35ACS_5133 : List Nat := []
def R35ACA_5133 : (Unit) := (())
theorem R35Ahclosed_5133 : (sSkipWsM 999982 (R35ACS_5133 ++ [44])) = some (R35ACA_5133, [44]) := by rfl
theorem hlift_R35A_5133 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_5133 ++ 44 :: extra)) = some (R35ACA_5133, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_5133 44 R35ACA_5133 R35Ahclosed_5133

def R35ACS_5134 : List Nat := []
def R35ACA_5134 : (Unit) := (())
theorem R35Ahclosed_5134 : (sSkipWsM 999981 (R35ACS_5134 ++ [123])) = some (R35ACA_5134, [123]) := by rfl
theorem hlift_R35A_5134 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_5134 ++ 123 :: extra)) = some (R35ACA_5134, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_5134 123 R35ACA_5134 R35Ahclosed_5134

def R35ACS_5135 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 52, 57, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5135 : (CStmt) := ((CStmt.mk 2049 CStKind.ckReturn))
theorem R35Ahclosed_5135 : (cStmt 999981 (R35ACS_5135 ++ [93])) = some (R35ACA_5135, [93]) := by rfl
theorem hlift_R35A_5135 : ∀ extra : List Nat, (cStmt 999981 (R35ACS_5135 ++ 93 :: extra)) = some (R35ACA_5135, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999981) R35ACS_5135 93 R35ACA_5135 R35Ahclosed_5135

end MirAlloc
