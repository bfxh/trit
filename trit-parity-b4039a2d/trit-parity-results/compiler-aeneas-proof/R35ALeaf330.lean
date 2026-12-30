import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5280 : List Nat := [58]
def R35ACA_5280 : (Unit) := (())
theorem R35Ahclosed_5280 : ((sExpectLitM [58] (999998)) (R35ACS_5280 ++ [123])) = some (R35ACA_5280, [123]) := by rfl
theorem hlift_R35A_5280 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_5280 ++ 123 :: extra)) = some (R35ACA_5280, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_5280 123 R35ACA_5280 R35Ahclosed_5280

def R35ACS_5281 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 53, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_5281 : (Unit) := (())
theorem R35Ahclosed_5281 : (cSkipVal 999998 (R35ACS_5281 ++ [44])) = some (R35ACA_5281, [44]) := by rfl
theorem hlift_R35A_5281 : ∀ extra : List Nat, (cSkipVal 999998 (R35ACS_5281 ++ 44 :: extra)) = some (R35ACA_5281, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999998) R35ACS_5281 44 R35ACA_5281 R35Ahclosed_5281

def R35ACS_5282 : List Nat := [44]
def R35ACA_5282 : (Unit) := (())
theorem R35Ahclosed_5282 : ((sExpectLitM [44] (999998)) (R35ACS_5282 ++ [34])) = some (R35ACA_5282, [34]) := by rfl
theorem hlift_R35A_5282 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_5282 ++ 34 :: extra)) = some (R35ACA_5282, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_5282 34 R35ACA_5282 R35Ahclosed_5282

def R35ACS_5283 : List Nat := [34, 105, 100, 34]
def R35ACA_5283 : (Unit) := (())
theorem R35Ahclosed_5283 : ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_5283 ++ [58])) = some (R35ACA_5283, [58]) := by rfl
theorem hlift_R35A_5283 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_5283 ++ 58 :: extra)) = some (R35ACA_5283, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999998)) R35ACS_5283 58 R35ACA_5283 R35Ahclosed_5283

def R35ACS_5284 : List Nat := [58]
def R35ACA_5284 : (Unit) := (())
theorem R35Ahclosed_5284 : ((sExpectLitM [58] (999998)) (R35ACS_5284 ++ [52])) = some (R35ACA_5284, [52]) := by rfl
theorem hlift_R35A_5284 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_5284 ++ 52 :: extra)) = some (R35ACA_5284, 52 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_5284 52 R35ACA_5284 R35Ahclosed_5284

def R35ACS_5285 : List Nat := [52, 50, 56]
def R35ACA_5285 : (Nat) := (428)
theorem R35Ahclosed_5285 : (cNat 999998 (R35ACS_5285 ++ [44])) = some (R35ACA_5285, [44]) := by rfl
theorem hlift_R35A_5285 : ∀ extra : List Nat, (cNat 999998 (R35ACS_5285 ++ 44 :: extra)) = some (R35ACA_5285, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999998) R35ACS_5285 44 R35ACA_5285 R35Ahclosed_5285

def R35ACS_5286 : List Nat := [44]
def R35ACA_5286 : (Unit) := (())
theorem R35Ahclosed_5286 : ((sExpectLitM [44] (999998)) (R35ACS_5286 ++ [34])) = some (R35ACA_5286, [34]) := by rfl
theorem hlift_R35A_5286 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_5286 ++ 34 :: extra)) = some (R35ACA_5286, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_5286 34 R35ACA_5286 R35Ahclosed_5286

def R35ACS_5287 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_5287 : (Unit) := (())
theorem R35Ahclosed_5287 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_5287 ++ [58])) = some (R35ACA_5287, [58]) := by rfl
theorem hlift_R35A_5287 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_5287 ++ 58 :: extra)) = some (R35ACA_5287, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) R35ACS_5287 58 R35ACA_5287 R35Ahclosed_5287

def R35ACS_5288 : List Nat := [58]
def R35ACA_5288 : (Unit) := (())
theorem R35Ahclosed_5288 : ((sExpectLitM [58] (999998)) (R35ACS_5288 ++ [91])) = some (R35ACA_5288, [91]) := by rfl
theorem hlift_R35A_5288 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_5288 ++ 91 :: extra)) = some (R35ACA_5288, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_5288 91 R35ACA_5288 R35Ahclosed_5288

def R35ACS_5289 : List Nat := [91]
def R35ACA_5289 : (Unit) := (())
theorem R35Ahclosed_5289 : ((sExpectLitM [91] (999998)) (R35ACS_5289 ++ [123])) = some (R35ACA_5289, [123]) := by rfl
theorem hlift_R35A_5289 : ∀ extra : List Nat, ((sExpectLitM [91] (999998)) (R35ACS_5289 ++ 123 :: extra)) = some (R35ACA_5289, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999998)) R35ACS_5289 123 R35ACA_5289 R35Ahclosed_5289

def R35ACS_5290 : List Nat := []
def R35ACA_5290 : (Unit) := (())
theorem R35Ahclosed_5290 : (sSkipWsM 999997 (R35ACS_5290 ++ [123])) = some (R35ACA_5290, [123]) := by rfl
theorem hlift_R35A_5290 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_5290 ++ 123 :: extra)) = some (R35ACA_5290, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_5290 123 R35ACA_5290 R35Ahclosed_5290

def R35ACS_5291 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 53, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 55, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5291 : (CStmt) := ((CStmt.mk 2071 (CStKind.ckStorageLive 0)))
theorem R35Ahclosed_5291 : (cStmt 999997 (R35ACS_5291 ++ [44])) = some (R35ACA_5291, [44]) := by rfl
theorem hlift_R35A_5291 : ∀ extra : List Nat, (cStmt 999997 (R35ACS_5291 ++ 44 :: extra)) = some (R35ACA_5291, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999997) R35ACS_5291 44 R35ACA_5291 R35Ahclosed_5291

def R35ACS_5292 : List Nat := []
def R35ACA_5292 : (Unit) := (())
theorem R35Ahclosed_5292 : (sSkipWsM 999997 (R35ACS_5292 ++ [44])) = some (R35ACA_5292, [44]) := by rfl
theorem hlift_R35A_5292 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_5292 ++ 44 :: extra)) = some (R35ACA_5292, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_5292 44 R35ACA_5292 R35Ahclosed_5292

def R35ACS_5293 : List Nat := []
def R35ACA_5293 : (Unit) := (())
theorem R35Ahclosed_5293 : (sSkipWsM 999996 (R35ACS_5293 ++ [123])) = some (R35ACA_5293, [123]) := by rfl
theorem hlift_R35A_5293 : ∀ extra : List Nat, (sSkipWsM 999996 (R35ACS_5293 ++ 123 :: extra)) = some (R35ACA_5293, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999996) R35ACS_5293 123 R35ACA_5293 R35Ahclosed_5293

def R35ACS_5294 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 53, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 57, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 55, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5294 : (CStmt) := ((CStmt.mk 2072 (CStKind.ckStorageLive 3)))
theorem R35Ahclosed_5294 : (cStmt 999996 (R35ACS_5294 ++ [44])) = some (R35ACA_5294, [44]) := by rfl
theorem hlift_R35A_5294 : ∀ extra : List Nat, (cStmt 999996 (R35ACS_5294 ++ 44 :: extra)) = some (R35ACA_5294, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999996) R35ACS_5294 44 R35ACA_5294 R35Ahclosed_5294

def R35ACS_5295 : List Nat := []
def R35ACA_5295 : (Unit) := (())
theorem R35Ahclosed_5295 : (sSkipWsM 999996 (R35ACS_5295 ++ [44])) = some (R35ACA_5295, [44]) := by rfl
theorem hlift_R35A_5295 : ∀ extra : List Nat, (sSkipWsM 999996 (R35ACS_5295 ++ 44 :: extra)) = some (R35ACA_5295, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999996) R35ACS_5295 44 R35ACA_5295 R35Ahclosed_5295

end MirAlloc
