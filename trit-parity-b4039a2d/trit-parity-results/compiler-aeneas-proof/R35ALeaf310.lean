import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4960 : List Nat := [52, 48, 55]
def R35ACA_4960 : (Nat) := (407)
theorem R35Ahclosed_4960 : (cNat 999974 (R35ACS_4960 ++ [44])) = some (R35ACA_4960, [44]) := by rfl
theorem hlift_R35A_4960 : ∀ extra : List Nat, (cNat 999974 (R35ACS_4960 ++ 44 :: extra)) = some (R35ACA_4960, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999974) R35ACS_4960 44 R35ACA_4960 R35Ahclosed_4960

def R35ACS_4961 : List Nat := [44]
def R35ACA_4961 : (Unit) := (())
theorem R35Ahclosed_4961 : ((sExpectLitM [44] (999974)) (R35ACS_4961 ++ [34])) = some (R35ACA_4961, [34]) := by rfl
theorem hlift_R35A_4961 : ∀ extra : List Nat, ((sExpectLitM [44] (999974)) (R35ACS_4961 ++ 34 :: extra)) = some (R35ACA_4961, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999974)) R35ACS_4961 34 R35ACA_4961 R35Ahclosed_4961

def R35ACS_4962 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_4962 : (Unit) := (())
theorem R35Ahclosed_4962 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999974)) (R35ACS_4962 ++ [58])) = some (R35ACA_4962, [58]) := by rfl
theorem hlift_R35A_4962 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999974)) (R35ACS_4962 ++ 58 :: extra)) = some (R35ACA_4962, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999974)) R35ACS_4962 58 R35ACA_4962 R35Ahclosed_4962

def R35ACS_4963 : List Nat := [58]
def R35ACA_4963 : (Unit) := (())
theorem R35Ahclosed_4963 : ((sExpectLitM [58] (999974)) (R35ACS_4963 ++ [91])) = some (R35ACA_4963, [91]) := by rfl
theorem hlift_R35A_4963 : ∀ extra : List Nat, ((sExpectLitM [58] (999974)) (R35ACS_4963 ++ 91 :: extra)) = some (R35ACA_4963, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999974)) R35ACS_4963 91 R35ACA_4963 R35Ahclosed_4963

def R35ACS_4964 : List Nat := [91]
def R35ACA_4964 : (Unit) := (())
theorem R35Ahclosed_4964 : ((sExpectLitM [91] (999974)) (R35ACS_4964 ++ [123])) = some (R35ACA_4964, [123]) := by rfl
theorem hlift_R35A_4964 : ∀ extra : List Nat, ((sExpectLitM [91] (999974)) (R35ACS_4964 ++ 123 :: extra)) = some (R35ACA_4964, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999974)) R35ACS_4964 123 R35ACA_4964 R35Ahclosed_4964

def R35ACS_4965 : List Nat := []
def R35ACA_4965 : (Unit) := (())
theorem R35Ahclosed_4965 : (sSkipWsM 999973 (R35ACS_4965 ++ [123])) = some (R35ACA_4965, [123]) := by rfl
theorem hlift_R35A_4965 : ∀ extra : List Nat, (sSkipWsM 999973 (R35ACS_4965 ++ 123 :: extra)) = some (R35ACA_4965, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999973) R35ACS_4965 123 R35ACA_4965 R35Ahclosed_4965

def R35ACS_4966 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 50, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 48, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4966 : (CStmt) := ((CStmt.mk 2008 (CStKind.ckStorageDead 10)))
theorem R35Ahclosed_4966 : (cStmt 999973 (R35ACS_4966 ++ [44])) = some (R35ACA_4966, [44]) := by rfl
theorem hlift_R35A_4966 : ∀ extra : List Nat, (cStmt 999973 (R35ACS_4966 ++ 44 :: extra)) = some (R35ACA_4966, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999973) R35ACS_4966 44 R35ACA_4966 R35Ahclosed_4966

def R35ACS_4967 : List Nat := []
def R35ACA_4967 : (Unit) := (())
theorem R35Ahclosed_4967 : (sSkipWsM 999973 (R35ACS_4967 ++ [44])) = some (R35ACA_4967, [44]) := by rfl
theorem hlift_R35A_4967 : ∀ extra : List Nat, (sSkipWsM 999973 (R35ACS_4967 ++ 44 :: extra)) = some (R35ACA_4967, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999973) R35ACS_4967 44 R35ACA_4967 R35Ahclosed_4967

def R35ACS_4968 : List Nat := []
def R35ACA_4968 : (Unit) := (())
theorem R35Ahclosed_4968 : (sSkipWsM 999972 (R35ACS_4968 ++ [123])) = some (R35ACA_4968, [123]) := by rfl
theorem hlift_R35A_4968 : ∀ extra : List Nat, (sSkipWsM 999972 (R35ACS_4968 ++ 123 :: extra)) = some (R35ACA_4968, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999972) R35ACS_4968 123 R35ACA_4968 R35Ahclosed_4968

def R35ACS_4969 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 50, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 48, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4969 : (CStmt) := ((CStmt.mk 2009 (CStKind.ckStorageDead 7)))
theorem R35Ahclosed_4969 : (cStmt 999972 (R35ACS_4969 ++ [44])) = some (R35ACA_4969, [44]) := by rfl
theorem hlift_R35A_4969 : ∀ extra : List Nat, (cStmt 999972 (R35ACS_4969 ++ 44 :: extra)) = some (R35ACA_4969, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999972) R35ACS_4969 44 R35ACA_4969 R35Ahclosed_4969

def R35ACS_4970 : List Nat := []
def R35ACA_4970 : (Unit) := (())
theorem R35Ahclosed_4970 : (sSkipWsM 999972 (R35ACS_4970 ++ [44])) = some (R35ACA_4970, [44]) := by rfl
theorem hlift_R35A_4970 : ∀ extra : List Nat, (sSkipWsM 999972 (R35ACS_4970 ++ 44 :: extra)) = some (R35ACA_4970, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999972) R35ACS_4970 44 R35ACA_4970 R35Ahclosed_4970

def R35ACS_4971 : List Nat := []
def R35ACA_4971 : (Unit) := (())
theorem R35Ahclosed_4971 : (sSkipWsM 999971 (R35ACS_4971 ++ [123])) = some (R35ACA_4971, [123]) := by rfl
theorem hlift_R35A_4971 : ∀ extra : List Nat, (sSkipWsM 999971 (R35ACS_4971 ++ 123 :: extra)) = some (R35ACA_4971, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999971) R35ACS_4971 123 R35ACA_4971 R35Ahclosed_4971

def R35ACS_4972 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 52, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 52, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 49, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 48, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 125, 44, 123, 34, 85, 115, 101, 34, 58, 91, 123, 34, 82, 101, 97, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 71, 108, 111, 98, 97, 108, 34, 58, 123, 34, 105, 100, 34, 58, 54, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 125, 125, 44, 34, 89, 101, 115, 34, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4972 : (CStmt) := ((CStmt.mk 2010 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crUse (COperand.coGlobal 6)))))
theorem R35Ahclosed_4972 : (cStmt 999971 (R35ACS_4972 ++ [44])) = some (R35ACA_4972, [44]) := by rfl
theorem hlift_R35A_4972 : ∀ extra : List Nat, (cStmt 999971 (R35ACS_4972 ++ 44 :: extra)) = some (R35ACA_4972, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999971) R35ACS_4972 44 R35ACA_4972 R35Ahclosed_4972

def R35ACS_4973 : List Nat := []
def R35ACA_4973 : (Unit) := (())
theorem R35Ahclosed_4973 : (sSkipWsM 999971 (R35ACS_4973 ++ [44])) = some (R35ACA_4973, [44]) := by rfl
theorem hlift_R35A_4973 : ∀ extra : List Nat, (sSkipWsM 999971 (R35ACS_4973 ++ 44 :: extra)) = some (R35ACA_4973, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999971) R35ACS_4973 44 R35ACA_4973 R35Ahclosed_4973

def R35ACS_4974 : List Nat := []
def R35ACA_4974 : (Unit) := (())
theorem R35Ahclosed_4974 : (sSkipWsM 999970 (R35ACS_4974 ++ [123])) = some (R35ACA_4974, [123]) := by rfl
theorem hlift_R35A_4974 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_4974 ++ 123 :: extra)) = some (R35ACA_4974, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_4974 123 R35ACA_4974 R35Ahclosed_4974

def R35ACS_4975 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 53, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 53, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 49, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 54, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4975 : (CStmt) := ((CStmt.mk 2011 (CStKind.ckStorageDead 6)))
theorem R35Ahclosed_4975 : (cStmt 999970 (R35ACS_4975 ++ [44])) = some (R35ACA_4975, [44]) := by rfl
theorem hlift_R35A_4975 : ∀ extra : List Nat, (cStmt 999970 (R35ACS_4975 ++ 44 :: extra)) = some (R35ACA_4975, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999970) R35ACS_4975 44 R35ACA_4975 R35Ahclosed_4975

end MirAlloc
