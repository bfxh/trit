import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3232 : List Nat := [58]
def R35ACA_3232 : (Unit) := (())
theorem R35Ahclosed_3232 : ((sExpectLitM [58] (999862)) (R35ACS_3232 ++ [50])) = some (R35ACA_3232, [50]) := by rfl
theorem hlift_R35A_3232 : ∀ extra : List Nat, ((sExpectLitM [58] (999862)) (R35ACS_3232 ++ 50 :: extra)) = some (R35ACA_3232, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999862)) R35ACS_3232 50 R35ACA_3232 R35Ahclosed_3232

def R35ACS_3233 : List Nat := [50, 52, 56]
def R35ACA_3233 : (Nat) := (248)
theorem R35Ahclosed_3233 : (cNat 999862 (R35ACS_3233 ++ [44])) = some (R35ACA_3233, [44]) := by rfl
theorem hlift_R35A_3233 : ∀ extra : List Nat, (cNat 999862 (R35ACS_3233 ++ 44 :: extra)) = some (R35ACA_3233, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999862) R35ACS_3233 44 R35ACA_3233 R35Ahclosed_3233

def R35ACS_3234 : List Nat := [44]
def R35ACA_3234 : (Unit) := (())
theorem R35Ahclosed_3234 : ((sExpectLitM [44] (999862)) (R35ACS_3234 ++ [34])) = some (R35ACA_3234, [34]) := by rfl
theorem hlift_R35A_3234 : ∀ extra : List Nat, ((sExpectLitM [44] (999862)) (R35ACS_3234 ++ 34 :: extra)) = some (R35ACA_3234, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999862)) R35ACS_3234 34 R35ACA_3234 R35Ahclosed_3234

def R35ACS_3235 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_3235 : (Unit) := (())
theorem R35Ahclosed_3235 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999862)) (R35ACS_3235 ++ [58])) = some (R35ACA_3235, [58]) := by rfl
theorem hlift_R35A_3235 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999862)) (R35ACS_3235 ++ 58 :: extra)) = some (R35ACA_3235, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999862)) R35ACS_3235 58 R35ACA_3235 R35Ahclosed_3235

def R35ACS_3236 : List Nat := [58]
def R35ACA_3236 : (Unit) := (())
theorem R35Ahclosed_3236 : ((sExpectLitM [58] (999862)) (R35ACS_3236 ++ [91])) = some (R35ACA_3236, [91]) := by rfl
theorem hlift_R35A_3236 : ∀ extra : List Nat, ((sExpectLitM [58] (999862)) (R35ACS_3236 ++ 91 :: extra)) = some (R35ACA_3236, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999862)) R35ACS_3236 91 R35ACA_3236 R35Ahclosed_3236

def R35ACS_3237 : List Nat := [91]
def R35ACA_3237 : (Unit) := (())
theorem R35Ahclosed_3237 : ((sExpectLitM [91] (999862)) (R35ACS_3237 ++ [123])) = some (R35ACA_3237, [123]) := by rfl
theorem hlift_R35A_3237 : ∀ extra : List Nat, ((sExpectLitM [91] (999862)) (R35ACS_3237 ++ 123 :: extra)) = some (R35ACA_3237, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999862)) R35ACS_3237 123 R35ACA_3237 R35Ahclosed_3237

def R35ACS_3238 : List Nat := []
def R35ACA_3238 : (Unit) := (())
theorem R35Ahclosed_3238 : (sSkipWsM 999861 (R35ACS_3238 ++ [123])) = some (R35ACA_3238, [123]) := by rfl
theorem hlift_R35A_3238 : ∀ extra : List Nat, (sSkipWsM 999861 (R35ACS_3238 ++ 123 :: extra)) = some (R35ACA_3238, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999861) R35ACS_3238 123 R35ACA_3238 R35Ahclosed_3238

def R35ACS_3239 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 56, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 56, 44, 34, 99, 111, 108, 34, 58, 50, 54, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 51, 55, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 55, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3239 : (CStmt) := ((CStmt.mk 1378 (CStKind.ckStorageLive 70)))
theorem R35Ahclosed_3239 : (cStmt 999861 (R35ACS_3239 ++ [44])) = some (R35ACA_3239, [44]) := by rfl
theorem hlift_R35A_3239 : ∀ extra : List Nat, (cStmt 999861 (R35ACS_3239 ++ 44 :: extra)) = some (R35ACA_3239, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999861) R35ACS_3239 44 R35ACA_3239 R35Ahclosed_3239

def R35ACS_3240 : List Nat := []
def R35ACA_3240 : (Unit) := (())
theorem R35Ahclosed_3240 : (sSkipWsM 999861 (R35ACS_3240 ++ [44])) = some (R35ACA_3240, [44]) := by rfl
theorem hlift_R35A_3240 : ∀ extra : List Nat, (sSkipWsM 999861 (R35ACS_3240 ++ 44 :: extra)) = some (R35ACA_3240, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999861) R35ACS_3240 44 R35ACA_3240 R35Ahclosed_3240

def R35ACS_3241 : List Nat := []
def R35ACA_3241 : (Unit) := (())
theorem R35Ahclosed_3241 : (sSkipWsM 999860 (R35ACS_3241 ++ [123])) = some (R35ACA_3241, [123]) := by rfl
theorem hlift_R35A_3241 : ∀ extra : List Nat, (sSkipWsM 999860 (R35ACS_3241 ++ 123 :: extra)) = some (R35ACA_3241, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999860) R35ACS_3241 123 R35ACA_3241 R35Ahclosed_3241

def R35ACS_3242 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 56, 44, 34, 99, 111, 108, 34, 58, 50, 57, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 56, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 51, 55, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 55, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3242 : (CStmt) := ((CStmt.mk 1379 (CStKind.ckStorageLive 71)))
theorem R35Ahclosed_3242 : (cStmt 999860 (R35ACS_3242 ++ [44])) = some (R35ACA_3242, [44]) := by rfl
theorem hlift_R35A_3242 : ∀ extra : List Nat, (cStmt 999860 (R35ACS_3242 ++ 44 :: extra)) = some (R35ACA_3242, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999860) R35ACS_3242 44 R35ACA_3242 R35Ahclosed_3242

def R35ACS_3243 : List Nat := []
def R35ACA_3243 : (Unit) := (())
theorem R35Ahclosed_3243 : (sSkipWsM 999860 (R35ACS_3243 ++ [44])) = some (R35ACA_3243, [44]) := by rfl
theorem hlift_R35A_3243 : ∀ extra : List Nat, (sSkipWsM 999860 (R35ACS_3243 ++ 44 :: extra)) = some (R35ACA_3243, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999860) R35ACS_3243 44 R35ACA_3243 R35Ahclosed_3243

def R35ACS_3244 : List Nat := []
def R35ACA_3244 : (Unit) := (())
theorem R35Ahclosed_3244 : (sSkipWsM 999859 (R35ACS_3244 ++ [123])) = some (R35ACA_3244, [123]) := by rfl
theorem hlift_R35A_3244 : ∀ extra : List Nat, (sSkipWsM 999859 (R35ACS_3244 ++ 123 :: extra)) = some (R35ACA_3244, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999859) R35ACS_3244 123 R35ACA_3244 R35Ahclosed_3244

def R35ACS_3245 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 56, 44, 34, 99, 111, 108, 34, 58, 51, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 56, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 51, 56, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 55, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3245 : (CStmt) := ((CStmt.mk 1380 (CStKind.ckStorageLive 72)))
theorem R35Ahclosed_3245 : (cStmt 999859 (R35ACS_3245 ++ [44])) = some (R35ACA_3245, [44]) := by rfl
theorem hlift_R35A_3245 : ∀ extra : List Nat, (cStmt 999859 (R35ACS_3245 ++ 44 :: extra)) = some (R35ACA_3245, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999859) R35ACS_3245 44 R35ACA_3245 R35Ahclosed_3245

def R35ACS_3246 : List Nat := []
def R35ACA_3246 : (Unit) := (())
theorem R35Ahclosed_3246 : (sSkipWsM 999859 (R35ACS_3246 ++ [44])) = some (R35ACA_3246, [44]) := by rfl
theorem hlift_R35A_3246 : ∀ extra : List Nat, (sSkipWsM 999859 (R35ACS_3246 ++ 44 :: extra)) = some (R35ACA_3246, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999859) R35ACS_3246 44 R35ACA_3246 R35Ahclosed_3246

def R35ACS_3247 : List Nat := []
def R35ACA_3247 : (Unit) := (())
theorem R35Ahclosed_3247 : (sSkipWsM 999858 (R35ACS_3247 ++ [123])) = some (R35ACA_3247, [123]) := by rfl
theorem hlift_R35A_3247 : ∀ extra : List Nat, (sSkipWsM 999858 (R35ACS_3247 ++ 123 :: extra)) = some (R35ACA_3247, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999858) R35ACS_3247 123 R35ACA_3247 R35Ahclosed_3247

end MirAlloc
