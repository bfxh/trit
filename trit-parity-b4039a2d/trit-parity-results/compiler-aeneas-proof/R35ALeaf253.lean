import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4048 : List Nat := []
def R35ACA_4048 : (Unit) := (())
theorem R35Ahclosed_4048 : (sSkipWsM 999929 (R35ACS_4048 ++ [123])) = some (R35ACA_4048, [123]) := by rfl
theorem hlift_R35A_4048 : ∀ extra : List Nat, (sSkipWsM 999929 (R35ACS_4048 ++ 123 :: extra)) = some (R35ACA_4048, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999929) R35ACS_4048 123 R35ACA_4048 R35Ahclosed_4048

def R35ACS_4049 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 56, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4049 : (CStmt) := ((CStmt.mk 1782 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_4049 : (cStmt 999929 (R35ACS_4049 ++ [44])) = some (R35ACA_4049, [44]) := by rfl
theorem hlift_R35A_4049 : ∀ extra : List Nat, (cStmt 999929 (R35ACS_4049 ++ 44 :: extra)) = some (R35ACA_4049, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999929) R35ACS_4049 44 R35ACA_4049 R35Ahclosed_4049

def R35ACS_4050 : List Nat := []
def R35ACA_4050 : (Unit) := (())
theorem R35Ahclosed_4050 : (sSkipWsM 999929 (R35ACS_4050 ++ [44])) = some (R35ACA_4050, [44]) := by rfl
theorem hlift_R35A_4050 : ∀ extra : List Nat, (sSkipWsM 999929 (R35ACS_4050 ++ 44 :: extra)) = some (R35ACA_4050, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999929) R35ACS_4050 44 R35ACA_4050 R35Ahclosed_4050

def R35ACS_4051 : List Nat := []
def R35ACA_4051 : (Unit) := (())
theorem R35Ahclosed_4051 : (sSkipWsM 999928 (R35ACS_4051 ++ [123])) = some (R35ACA_4051, [123]) := by rfl
theorem hlift_R35A_4051 : ∀ extra : List Nat, (sSkipWsM 999928 (R35ACS_4051 ++ 123 :: extra)) = some (R35ACA_4051, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999928) R35ACS_4051 123 R35ACA_4051 R35Ahclosed_4051

def R35ACS_4052 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 56, 51, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4052 : (CStmt) := ((CStmt.mk 1783 CStKind.ckReturn))
theorem R35Ahclosed_4052 : (cStmt 999928 (R35ACS_4052 ++ [93])) = some (R35ACA_4052, [93]) := by rfl
theorem hlift_R35A_4052 : ∀ extra : List Nat, (cStmt 999928 (R35ACS_4052 ++ 93 :: extra)) = some (R35ACA_4052, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999928) R35ACS_4052 93 R35ACA_4052 R35Ahclosed_4052

def R35ACS_4053 : List Nat := []
def R35ACA_4053 : (Unit) := (())
theorem R35Ahclosed_4053 : (sSkipWsM 999928 (R35ACS_4053 ++ [93])) = some (R35ACA_4053, [93]) := by rfl
theorem hlift_R35A_4053 : ∀ extra : List Nat, (sSkipWsM 999928 (R35ACS_4053 ++ 93 :: extra)) = some (R35ACA_4053, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999928) R35ACS_4053 93 R35ACA_4053 R35Ahclosed_4053

def R35ACS_4054 : List Nat := [125]
def R35ACA_4054 : (Unit) := (())
theorem R35Ahclosed_4054 : ((sExpectLitM [125] (999998)) (R35ACS_4054 ++ [44])) = some (R35ACA_4054, [44]) := by rfl
theorem hlift_R35A_4054 : ∀ extra : List Nat, ((sExpectLitM [125] (999998)) (R35ACS_4054 ++ 44 :: extra)) = some (R35ACA_4054, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999998)) R35ACS_4054 44 R35ACA_4054 R35Ahclosed_4054

def R35ACS_4055 : List Nat := [44]
def R35ACA_4055 : (Unit) := (())
theorem R35Ahclosed_4055 : ((sExpectLitM [44] (999999)) (R35ACS_4055 ++ [34])) = some (R35ACA_4055, [34]) := by rfl
theorem hlift_R35A_4055 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4055 ++ 34 :: extra)) = some (R35ACA_4055, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4055 34 R35ACA_4055 R35Ahclosed_4055

def R35ACS_4056 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_4056 : (Unit) := (())
theorem R35Ahclosed_4056 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_4056 ++ [58])) = some (R35ACA_4056, [58]) := by rfl
theorem hlift_R35A_4056 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_4056 ++ 58 :: extra)) = some (R35ACA_4056, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_4056 58 R35ACA_4056 R35Ahclosed_4056

def R35ACS_4057 : List Nat := [58]
def R35ACA_4057 : (Unit) := (())
theorem R35Ahclosed_4057 : ((sExpectLitM [58] (999999)) (R35ACS_4057 ++ [91])) = some (R35ACA_4057, [91]) := by rfl
theorem hlift_R35A_4057 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4057 ++ 91 :: extra)) = some (R35ACA_4057, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4057 91 R35ACA_4057 R35Ahclosed_4057

def R35ACS_4058 : List Nat := [91, 93]
def R35ACA_4058 : (Unit) := (())
theorem R35Ahclosed_4058 : (cSkipVal 999999 (R35ACS_4058 ++ [125])) = some (R35ACA_4058, [125]) := by rfl
theorem hlift_R35A_4058 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4058 ++ 125 :: extra)) = some (R35ACA_4058, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4058 125 R35ACA_4058 R35Ahclosed_4058

def R35ACS_4059 : List Nat := [125]
def R35ACA_4059 : (Unit) := (())
theorem R35Ahclosed_4059 : ((sExpectLitM [125] (999999)) (R35ACS_4059 ++ [125])) = some (R35ACA_4059, [125]) := by rfl
theorem hlift_R35A_4059 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_4059 ++ 125 :: extra)) = some (R35ACA_4059, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_4059 125 R35ACA_4059 R35Ahclosed_4059

def R35ACS_4060 : List Nat := [123]
def R35ACA_4060 : (Unit) := (())
theorem R35Ahclosed_4060 : ((sExpectLitM [123] (999999)) (R35ACS_4060 ++ [34])) = some (R35ACA_4060, [34]) := by rfl
theorem hlift_R35A_4060 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_4060 ++ 34 :: extra)) = some (R35ACA_4060, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_4060 34 R35ACA_4060 R35Ahclosed_4060

def R35ACS_4061 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4061 : (Unit) := (())
theorem R35Ahclosed_4061 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_4061 ++ [58])) = some (R35ACA_4061, [58]) := by rfl
theorem hlift_R35A_4061 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_4061 ++ 58 :: extra)) = some (R35ACA_4061, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_4061 58 R35ACA_4061 R35Ahclosed_4061

def R35ACS_4062 : List Nat := [58]
def R35ACA_4062 : (Unit) := (())
theorem R35Ahclosed_4062 : ((sExpectLitM [58] (999999)) (R35ACS_4062 ++ [123])) = some (R35ACA_4062, [123]) := by rfl
theorem hlift_R35A_4062 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4062 ++ 123 :: extra)) = some (R35ACA_4062, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4062 123 R35ACA_4062 R35Ahclosed_4062

def R35ACS_4063 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 53, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4063 : (Unit) := (())
theorem R35Ahclosed_4063 : (cSkipVal 999999 (R35ACS_4063 ++ [44])) = some (R35ACA_4063, [44]) := by rfl
theorem hlift_R35A_4063 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4063 ++ 44 :: extra)) = some (R35ACA_4063, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4063 44 R35ACA_4063 R35Ahclosed_4063

end MirAlloc
