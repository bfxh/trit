import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4976 : List Nat := []
def R35ACA_4976 : (Unit) := (())
theorem R35Ahclosed_4976 : (sSkipWsM 999970 (R35ACS_4976 ++ [44])) = some (R35ACA_4976, [44]) := by rfl
theorem hlift_R35A_4976 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_4976 ++ 44 :: extra)) = some (R35ACA_4976, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_4976 44 R35ACA_4976 R35Ahclosed_4976

def R35ACS_4977 : List Nat := []
def R35ACA_4977 : (Unit) := (())
theorem R35Ahclosed_4977 : (sSkipWsM 999969 (R35ACS_4977 ++ [123])) = some (R35ACA_4977, [123]) := by rfl
theorem hlift_R35A_4977 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_4977 ++ 123 :: extra)) = some (R35ACA_4977, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_4977 123 R35ACA_4977 R35Ahclosed_4977

def R35ACS_4978 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 49, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4978 : (CStmt) := ((CStmt.mk 2012 (CStKind.ckStorageDead 4)))
theorem R35Ahclosed_4978 : (cStmt 999969 (R35ACS_4978 ++ [44])) = some (R35ACA_4978, [44]) := by rfl
theorem hlift_R35A_4978 : ∀ extra : List Nat, (cStmt 999969 (R35ACS_4978 ++ 44 :: extra)) = some (R35ACA_4978, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999969) R35ACS_4978 44 R35ACA_4978 R35Ahclosed_4978

def R35ACS_4979 : List Nat := []
def R35ACA_4979 : (Unit) := (())
theorem R35Ahclosed_4979 : (sSkipWsM 999969 (R35ACS_4979 ++ [44])) = some (R35ACA_4979, [44]) := by rfl
theorem hlift_R35A_4979 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_4979 ++ 44 :: extra)) = some (R35ACA_4979, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_4979 44 R35ACA_4979 R35Ahclosed_4979

def R35ACS_4980 : List Nat := []
def R35ACA_4980 : (Unit) := (())
theorem R35Ahclosed_4980 : (sSkipWsM 999968 (R35ACS_4980 ++ [123])) = some (R35ACA_4980, [123]) := by rfl
theorem hlift_R35A_4980 : ∀ extra : List Nat, (sSkipWsM 999968 (R35ACS_4980 ++ 123 :: extra)) = some (R35ACA_4980, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999968) R35ACS_4980 123 R35ACA_4980 R35Ahclosed_4980

def R35ACS_4981 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 49, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 57, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4981 : (CStmt) := ((CStmt.mk 2013 (CStKind.ckStorageDead 9)))
theorem R35Ahclosed_4981 : (cStmt 999968 (R35ACS_4981 ++ [44])) = some (R35ACA_4981, [44]) := by rfl
theorem hlift_R35A_4981 : ∀ extra : List Nat, (cStmt 999968 (R35ACS_4981 ++ 44 :: extra)) = some (R35ACA_4981, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999968) R35ACS_4981 44 R35ACA_4981 R35Ahclosed_4981

def R35ACS_4982 : List Nat := []
def R35ACA_4982 : (Unit) := (())
theorem R35Ahclosed_4982 : (sSkipWsM 999968 (R35ACS_4982 ++ [44])) = some (R35ACA_4982, [44]) := by rfl
theorem hlift_R35A_4982 : ∀ extra : List Nat, (sSkipWsM 999968 (R35ACS_4982 ++ 44 :: extra)) = some (R35ACA_4982, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999968) R35ACS_4982 44 R35ACA_4982 R35Ahclosed_4982

def R35ACS_4983 : List Nat := []
def R35ACA_4983 : (Unit) := (())
theorem R35Ahclosed_4983 : (sSkipWsM 999967 (R35ACS_4983 ++ [123])) = some (R35ACA_4983, [123]) := by rfl
theorem hlift_R35A_4983 : ∀ extra : List Nat, (sSkipWsM 999967 (R35ACS_4983 ++ 123 :: extra)) = some (R35ACA_4983, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999967) R35ACS_4983 123 R35ACA_4983 R35Ahclosed_4983

def R35ACS_4984 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 49, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4984 : (CStmt) := ((CStmt.mk 2014 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_4984 : (cStmt 999967 (R35ACS_4984 ++ [44])) = some (R35ACA_4984, [44]) := by rfl
theorem hlift_R35A_4984 : ∀ extra : List Nat, (cStmt 999967 (R35ACS_4984 ++ 44 :: extra)) = some (R35ACA_4984, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999967) R35ACS_4984 44 R35ACA_4984 R35Ahclosed_4984

def R35ACS_4985 : List Nat := []
def R35ACA_4985 : (Unit) := (())
theorem R35Ahclosed_4985 : (sSkipWsM 999967 (R35ACS_4985 ++ [44])) = some (R35ACA_4985, [44]) := by rfl
theorem hlift_R35A_4985 : ∀ extra : List Nat, (sSkipWsM 999967 (R35ACS_4985 ++ 44 :: extra)) = some (R35ACA_4985, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999967) R35ACS_4985 44 R35ACA_4985 R35Ahclosed_4985

def R35ACS_4986 : List Nat := []
def R35ACA_4986 : (Unit) := (())
theorem R35Ahclosed_4986 : (sSkipWsM 999966 (R35ACS_4986 ++ [123])) = some (R35ACA_4986, [123]) := by rfl
theorem hlift_R35A_4986 : ∀ extra : List Nat, (sSkipWsM 999966 (R35ACS_4986 ++ 123 :: extra)) = some (R35ACA_4986, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999966) R35ACS_4986 123 R35ACA_4986 R35Ahclosed_4986

def R35ACS_4987 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 49, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4987 : (CStmt) := ((CStmt.mk 2015 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_4987 : (cStmt 999966 (R35ACS_4987 ++ [44])) = some (R35ACA_4987, [44]) := by rfl
theorem hlift_R35A_4987 : ∀ extra : List Nat, (cStmt 999966 (R35ACS_4987 ++ 44 :: extra)) = some (R35ACA_4987, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999966) R35ACS_4987 44 R35ACA_4987 R35Ahclosed_4987

def R35ACS_4988 : List Nat := []
def R35ACA_4988 : (Unit) := (())
theorem R35Ahclosed_4988 : (sSkipWsM 999966 (R35ACS_4988 ++ [44])) = some (R35ACA_4988, [44]) := by rfl
theorem hlift_R35A_4988 : ∀ extra : List Nat, (sSkipWsM 999966 (R35ACS_4988 ++ 44 :: extra)) = some (R35ACA_4988, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999966) R35ACS_4988 44 R35ACA_4988 R35Ahclosed_4988

def R35ACS_4989 : List Nat := []
def R35ACA_4989 : (Unit) := (())
theorem R35Ahclosed_4989 : (sSkipWsM 999965 (R35ACS_4989 ++ [123])) = some (R35ACA_4989, [123]) := by rfl
theorem hlift_R35A_4989 : ∀ extra : List Nat, (sSkipWsM 999965 (R35ACS_4989 ++ 123 :: extra)) = some (R35ACA_4989, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999965) R35ACS_4989 123 R35ACA_4989 R35Ahclosed_4989

def R35ACS_4990 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 49, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4990 : (CStmt) := ((CStmt.mk 2016 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_4990 : (cStmt 999965 (R35ACS_4990 ++ [44])) = some (R35ACA_4990, [44]) := by rfl
theorem hlift_R35A_4990 : ∀ extra : List Nat, (cStmt 999965 (R35ACS_4990 ++ 44 :: extra)) = some (R35ACA_4990, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999965) R35ACS_4990 44 R35ACA_4990 R35Ahclosed_4990

def R35ACS_4991 : List Nat := []
def R35ACA_4991 : (Unit) := (())
theorem R35Ahclosed_4991 : (sSkipWsM 999965 (R35ACS_4991 ++ [44])) = some (R35ACA_4991, [44]) := by rfl
theorem hlift_R35A_4991 : ∀ extra : List Nat, (sSkipWsM 999965 (R35ACS_4991 ++ 44 :: extra)) = some (R35ACA_4991, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999965) R35ACS_4991 44 R35ACA_4991 R35Ahclosed_4991

end MirAlloc
