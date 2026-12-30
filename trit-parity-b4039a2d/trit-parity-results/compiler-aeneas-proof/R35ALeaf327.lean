import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5232 : List Nat := []
def R35ACA_5232 : (Unit) := (())
theorem R35Ahclosed_5232 : (sSkipWsM 999983 (R35ACS_5232 ++ [44])) = some (R35ACA_5232, [44]) := by rfl
theorem hlift_R35A_5232 : ∀ extra : List Nat, (sSkipWsM 999983 (R35ACS_5232 ++ 44 :: extra)) = some (R35ACA_5232, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999983) R35ACS_5232 44 R35ACA_5232 R35Ahclosed_5232

def R35ACS_5233 : List Nat := []
def R35ACA_5233 : (Unit) := (())
theorem R35Ahclosed_5233 : (sSkipWsM 999982 (R35ACS_5233 ++ [123])) = some (R35ACA_5233, [123]) := by rfl
theorem hlift_R35A_5233 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_5233 ++ 123 :: extra)) = some (R35ACA_5233, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_5233 123 R35ACA_5233 R35Ahclosed_5233

def R35ACS_5234 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 57, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 57, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 54, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5234 : (CStmt) := ((CStmt.mk 2069 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_5234 : (cStmt 999982 (R35ACS_5234 ++ [44])) = some (R35ACA_5234, [44]) := by rfl
theorem hlift_R35A_5234 : ∀ extra : List Nat, (cStmt 999982 (R35ACS_5234 ++ 44 :: extra)) = some (R35ACA_5234, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999982) R35ACS_5234 44 R35ACA_5234 R35Ahclosed_5234

def R35ACS_5235 : List Nat := []
def R35ACA_5235 : (Unit) := (())
theorem R35Ahclosed_5235 : (sSkipWsM 999982 (R35ACS_5235 ++ [44])) = some (R35ACA_5235, [44]) := by rfl
theorem hlift_R35A_5235 : ∀ extra : List Nat, (sSkipWsM 999982 (R35ACS_5235 ++ 44 :: extra)) = some (R35ACA_5235, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999982) R35ACS_5235 44 R35ACA_5235 R35Ahclosed_5235

def R35ACS_5236 : List Nat := []
def R35ACA_5236 : (Unit) := (())
theorem R35Ahclosed_5236 : (sSkipWsM 999981 (R35ACS_5236 ++ [123])) = some (R35ACA_5236, [123]) := by rfl
theorem hlift_R35A_5236 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_5236 ++ 123 :: extra)) = some (R35ACA_5236, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_5236 123 R35ACA_5236 R35Ahclosed_5236

def R35ACS_5237 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 57, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 57, 44, 34, 99, 111, 108, 34, 58, 54, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 55, 48, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5237 : (CStmt) := ((CStmt.mk 2070 CStKind.ckReturn))
theorem R35Ahclosed_5237 : (cStmt 999981 (R35ACS_5237 ++ [93])) = some (R35ACA_5237, [93]) := by rfl
theorem hlift_R35A_5237 : ∀ extra : List Nat, (cStmt 999981 (R35ACS_5237 ++ 93 :: extra)) = some (R35ACA_5237, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999981) R35ACS_5237 93 R35ACA_5237 R35Ahclosed_5237

def R35ACS_5238 : List Nat := []
def R35ACA_5238 : (Unit) := (())
theorem R35Ahclosed_5238 : (sSkipWsM 999981 (R35ACS_5238 ++ [93])) = some (R35ACA_5238, [93]) := by rfl
theorem hlift_R35A_5238 : ∀ extra : List Nat, (sSkipWsM 999981 (R35ACS_5238 ++ 93 :: extra)) = some (R35ACA_5238, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999981) R35ACS_5238 93 R35ACA_5238 R35Ahclosed_5238

def R35ACS_5239 : List Nat := [125]
def R35ACA_5239 : (Unit) := (())
theorem R35Ahclosed_5239 : ((sExpectLitM [125] (999998)) (R35ACS_5239 ++ [44])) = some (R35ACA_5239, [44]) := by rfl
theorem hlift_R35A_5239 : ∀ extra : List Nat, ((sExpectLitM [125] (999998)) (R35ACS_5239 ++ 44 :: extra)) = some (R35ACA_5239, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999998)) R35ACS_5239 44 R35ACA_5239 R35Ahclosed_5239

def R35ACS_5240 : List Nat := [44]
def R35ACA_5240 : (Unit) := (())
theorem R35Ahclosed_5240 : ((sExpectLitM [44] (999999)) (R35ACS_5240 ++ [34])) = some (R35ACA_5240, [34]) := by rfl
theorem hlift_R35A_5240 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_5240 ++ 34 :: extra)) = some (R35ACA_5240, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_5240 34 R35ACA_5240 R35Ahclosed_5240

def R35ACS_5241 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_5241 : (Unit) := (())
theorem R35Ahclosed_5241 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5241 ++ [58])) = some (R35ACA_5241, [58]) := by rfl
theorem hlift_R35A_5241 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5241 ++ 58 :: extra)) = some (R35ACA_5241, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_5241 58 R35ACA_5241 R35Ahclosed_5241

def R35ACS_5242 : List Nat := [58]
def R35ACA_5242 : (Unit) := (())
theorem R35Ahclosed_5242 : ((sExpectLitM [58] (999999)) (R35ACS_5242 ++ [91])) = some (R35ACA_5242, [91]) := by rfl
theorem hlift_R35A_5242 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5242 ++ 91 :: extra)) = some (R35ACA_5242, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5242 91 R35ACA_5242 R35Ahclosed_5242

def R35ACS_5243 : List Nat := [91, 93]
def R35ACA_5243 : (Unit) := (())
theorem R35Ahclosed_5243 : (cSkipVal 999999 (R35ACS_5243 ++ [125])) = some (R35ACA_5243, [125]) := by rfl
theorem hlift_R35A_5243 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5243 ++ 125 :: extra)) = some (R35ACA_5243, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5243 125 R35ACA_5243 R35Ahclosed_5243

def R35ACS_5244 : List Nat := [125]
def R35ACA_5244 : (Unit) := (())
theorem R35Ahclosed_5244 : ((sExpectLitM [125] (999999)) (R35ACS_5244 ++ [125])) = some (R35ACA_5244, [125]) := by rfl
theorem hlift_R35A_5244 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_5244 ++ 125 :: extra)) = some (R35ACA_5244, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_5244 125 R35ACA_5244 R35Ahclosed_5244

def R35ACS_5245 : List Nat := [123]
def R35ACA_5245 : (Unit) := (())
theorem R35Ahclosed_5245 : ((sExpectLitM [123] (999999)) (R35ACS_5245 ++ [34])) = some (R35ACA_5245, [34]) := by rfl
theorem hlift_R35A_5245 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_5245 ++ 34 :: extra)) = some (R35ACA_5245, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_5245 34 R35ACA_5245 R35Ahclosed_5245

def R35ACS_5246 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_5246 : (Unit) := (())
theorem R35Ahclosed_5246 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5246 ++ [58])) = some (R35ACA_5246, [58]) := by rfl
theorem hlift_R35A_5246 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_5246 ++ 58 :: extra)) = some (R35ACA_5246, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_5246 58 R35ACA_5246 R35Ahclosed_5246

def R35ACS_5247 : List Nat := [58]
def R35ACA_5247 : (Unit) := (())
theorem R35Ahclosed_5247 : ((sExpectLitM [58] (999999)) (R35ACS_5247 ++ [123])) = some (R35ACA_5247, [123]) := by rfl
theorem hlift_R35A_5247 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5247 ++ 123 :: extra)) = some (R35ACA_5247, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5247 123 R35ACA_5247 R35Ahclosed_5247

end MirAlloc
