import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4240 : List Nat := []
def R35ACA_4240 : (Unit) := (())
theorem R35Ahclosed_4240 : (sSkipWsM 999970 (R35ACS_4240 ++ [123])) = some (R35ACA_4240, [123]) := by rfl
theorem hlift_R35A_4240 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_4240 ++ 123 :: extra)) = some (R35ACA_4240, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_4240 123 R35ACA_4240 R35Ahclosed_4240

def R35ACS_4241 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 48, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4241 : (CStmt) := ((CStmt.mk 1806 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_4241 : (cStmt 999970 (R35ACS_4241 ++ [44])) = some (R35ACA_4241, [44]) := by rfl
theorem hlift_R35A_4241 : ∀ extra : List Nat, (cStmt 999970 (R35ACS_4241 ++ 44 :: extra)) = some (R35ACA_4241, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999970) R35ACS_4241 44 R35ACA_4241 R35Ahclosed_4241

def R35ACS_4242 : List Nat := []
def R35ACA_4242 : (Unit) := (())
theorem R35Ahclosed_4242 : (sSkipWsM 999970 (R35ACS_4242 ++ [44])) = some (R35ACA_4242, [44]) := by rfl
theorem hlift_R35A_4242 : ∀ extra : List Nat, (sSkipWsM 999970 (R35ACS_4242 ++ 44 :: extra)) = some (R35ACA_4242, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999970) R35ACS_4242 44 R35ACA_4242 R35Ahclosed_4242

def R35ACS_4243 : List Nat := []
def R35ACA_4243 : (Unit) := (())
theorem R35Ahclosed_4243 : (sSkipWsM 999969 (R35ACS_4243 ++ [123])) = some (R35ACA_4243, [123]) := by rfl
theorem hlift_R35A_4243 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_4243 ++ 123 :: extra)) = some (R35ACA_4243, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_4243 123 R35ACA_4243 R35Ahclosed_4243

def R35ACS_4244 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 48, 55, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4244 : (CStmt) := ((CStmt.mk 1807 CStKind.ckReturn))
theorem R35Ahclosed_4244 : (cStmt 999969 (R35ACS_4244 ++ [93])) = some (R35ACA_4244, [93]) := by rfl
theorem hlift_R35A_4244 : ∀ extra : List Nat, (cStmt 999969 (R35ACS_4244 ++ 93 :: extra)) = some (R35ACA_4244, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999969) R35ACS_4244 93 R35ACA_4244 R35Ahclosed_4244

def R35ACS_4245 : List Nat := []
def R35ACA_4245 : (Unit) := (())
theorem R35Ahclosed_4245 : (sSkipWsM 999969 (R35ACS_4245 ++ [93])) = some (R35ACA_4245, [93]) := by rfl
theorem hlift_R35A_4245 : ∀ extra : List Nat, (sSkipWsM 999969 (R35ACS_4245 ++ 93 :: extra)) = some (R35ACA_4245, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999969) R35ACS_4245 93 R35ACA_4245 R35Ahclosed_4245

def R35ACS_4246 : List Nat := [125]
def R35ACA_4246 : (Unit) := (())
theorem R35Ahclosed_4246 : ((sExpectLitM [125] (999985)) (R35ACS_4246 ++ [93])) = some (R35ACA_4246, [93]) := by rfl
theorem hlift_R35A_4246 : ∀ extra : List Nat, ((sExpectLitM [125] (999985)) (R35ACS_4246 ++ 93 :: extra)) = some (R35ACA_4246, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999985)) R35ACS_4246 93 R35ACA_4246 R35Ahclosed_4246

def R35ACS_4247 : List Nat := []
def R35ACA_4247 : (Unit) := (())
theorem R35Ahclosed_4247 : (sSkipWsM 999986 (R35ACS_4247 ++ [93])) = some (R35ACA_4247, [93]) := by rfl
theorem hlift_R35A_4247 : ∀ extra : List Nat, (sSkipWsM 999986 (R35ACS_4247 ++ 93 :: extra)) = some (R35ACA_4247, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999986) R35ACS_4247 93 R35ACA_4247 R35Ahclosed_4247

def R35ACS_4248 : List Nat := [125]
def R35ACA_4248 : (Unit) := (())
theorem R35Ahclosed_4248 : ((sExpectLitM [125] (999988)) (R35ACS_4248 ++ [125])) = some (R35ACA_4248, [125]) := by rfl
theorem hlift_R35A_4248 : ∀ extra : List Nat, ((sExpectLitM [125] (999988)) (R35ACS_4248 ++ 125 :: extra)) = some (R35ACA_4248, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999988)) R35ACS_4248 125 R35ACA_4248 R35Ahclosed_4248

def R35ACS_4249 : List Nat := [125]
def R35ACA_4249 : (Unit) := (())
theorem R35Ahclosed_4249 : ((sExpectLitM [125] (999988)) (R35ACS_4249 ++ [44])) = some (R35ACA_4249, [44]) := by rfl
theorem hlift_R35A_4249 : ∀ extra : List Nat, ((sExpectLitM [125] (999988)) (R35ACS_4249 ++ 44 :: extra)) = some (R35ACA_4249, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999988)) R35ACS_4249 44 R35ACA_4249 R35Ahclosed_4249

def R35ACS_4250 : List Nat := [44]
def R35ACA_4250 : (Unit) := (())
theorem R35Ahclosed_4250 : ((sExpectLitM [44] (999989)) (R35ACS_4250 ++ [34])) = some (R35ACA_4250, [34]) := by rfl
theorem hlift_R35A_4250 : ∀ extra : List Nat, ((sExpectLitM [44] (999989)) (R35ACS_4250 ++ 34 :: extra)) = some (R35ACA_4250, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999989)) R35ACS_4250 34 R35ACA_4250 R35Ahclosed_4250

def R35ACS_4251 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_4251 : (Unit) := (())
theorem R35Ahclosed_4251 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999989)) (R35ACS_4251 ++ [58])) = some (R35ACA_4251, [58]) := by rfl
theorem hlift_R35A_4251 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999989)) (R35ACS_4251 ++ 58 :: extra)) = some (R35ACA_4251, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999989)) R35ACS_4251 58 R35ACA_4251 R35Ahclosed_4251

def R35ACS_4252 : List Nat := [58]
def R35ACA_4252 : (Unit) := (())
theorem R35Ahclosed_4252 : ((sExpectLitM [58] (999989)) (R35ACS_4252 ++ [91])) = some (R35ACA_4252, [91]) := by rfl
theorem hlift_R35A_4252 : ∀ extra : List Nat, ((sExpectLitM [58] (999989)) (R35ACS_4252 ++ 91 :: extra)) = some (R35ACA_4252, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999989)) R35ACS_4252 91 R35ACA_4252 R35Ahclosed_4252

def R35ACS_4253 : List Nat := [91, 93]
def R35ACA_4253 : (Unit) := (())
theorem R35Ahclosed_4253 : (cSkipVal 999989 (R35ACS_4253 ++ [125])) = some (R35ACA_4253, [125]) := by rfl
theorem hlift_R35A_4253 : ∀ extra : List Nat, (cSkipVal 999989 (R35ACS_4253 ++ 125 :: extra)) = some (R35ACA_4253, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999989) R35ACS_4253 125 R35ACA_4253 R35Ahclosed_4253

def R35ACS_4254 : List Nat := [125]
def R35ACA_4254 : (Unit) := (())
theorem R35Ahclosed_4254 : ((sExpectLitM [125] (999989)) (R35ACS_4254 ++ [44])) = some (R35ACA_4254, [44]) := by rfl
theorem hlift_R35A_4254 : ∀ extra : List Nat, ((sExpectLitM [125] (999989)) (R35ACS_4254 ++ 44 :: extra)) = some (R35ACA_4254, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999989)) R35ACS_4254 44 R35ACA_4254 R35Ahclosed_4254

def R35ACS_4255 : List Nat := []
def R35ACA_4255 : (Unit) := (())
theorem R35Ahclosed_4255 : (sSkipWsM 999990 (R35ACS_4255 ++ [44])) = some (R35ACA_4255, [44]) := by rfl
theorem hlift_R35A_4255 : ∀ extra : List Nat, (sSkipWsM 999990 (R35ACS_4255 ++ 44 :: extra)) = some (R35ACA_4255, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999990) R35ACS_4255 44 R35ACA_4255 R35Ahclosed_4255

end MirAlloc
