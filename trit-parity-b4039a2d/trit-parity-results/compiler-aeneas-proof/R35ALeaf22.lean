import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_352 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_352 : (Unit) := (())
theorem R35Ahclosed_352 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999998)) (R35ACS_352 ++ [58])) = some (R35ACA_352, [58]) := by rfl
theorem hlift_R35A_352 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999998)) (R35ACS_352 ++ 58 :: extra)) = some (R35ACA_352, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999998)) R35ACS_352 58 R35ACA_352 R35Ahclosed_352

def R35ACS_353 : List Nat := [58]
def R35ACA_353 : (Unit) := (())
theorem R35Ahclosed_353 : ((sExpectLitM [58] (999998)) (R35ACS_353 ++ [123])) = some (R35ACA_353, [123]) := by rfl
theorem hlift_R35A_353 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_353 ++ 123 :: extra)) = some (R35ACA_353, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_353 123 R35ACA_353 R35Ahclosed_353

def R35ACS_354 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_354 : (Unit) := (())
theorem R35Ahclosed_354 : (cSkipVal 999998 (R35ACS_354 ++ [44])) = some (R35ACA_354, [44]) := by rfl
theorem hlift_R35A_354 : ∀ extra : List Nat, (cSkipVal 999998 (R35ACS_354 ++ 44 :: extra)) = some (R35ACA_354, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999998) R35ACS_354 44 R35ACA_354 R35Ahclosed_354

def R35ACS_355 : List Nat := [44]
def R35ACA_355 : (Unit) := (())
theorem R35Ahclosed_355 : ((sExpectLitM [44] (999998)) (R35ACS_355 ++ [34])) = some (R35ACA_355, [34]) := by rfl
theorem hlift_R35A_355 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_355 ++ 34 :: extra)) = some (R35ACA_355, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_355 34 R35ACA_355 R35Ahclosed_355

def R35ACS_356 : List Nat := [34, 105, 100, 34]
def R35ACA_356 : (Unit) := (())
theorem R35Ahclosed_356 : ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_356 ++ [58])) = some (R35ACA_356, [58]) := by rfl
theorem hlift_R35A_356 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_356 ++ 58 :: extra)) = some (R35ACA_356, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999998)) R35ACS_356 58 R35ACA_356 R35Ahclosed_356

def R35ACS_357 : List Nat := [58]
def R35ACA_357 : (Unit) := (())
theorem R35Ahclosed_357 : ((sExpectLitM [58] (999998)) (R35ACS_357 ++ [49])) = some (R35ACA_357, [49]) := by rfl
theorem hlift_R35A_357 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_357 ++ 49 :: extra)) = some (R35ACA_357, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_357 49 R35ACA_357 R35Ahclosed_357

def R35ACS_358 : List Nat := [49, 54, 50]
def R35ACA_358 : (Nat) := (162)
theorem R35Ahclosed_358 : (cNat 999998 (R35ACS_358 ++ [44])) = some (R35ACA_358, [44]) := by rfl
theorem hlift_R35A_358 : ∀ extra : List Nat, (cNat 999998 (R35ACS_358 ++ 44 :: extra)) = some (R35ACA_358, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999998) R35ACS_358 44 R35ACA_358 R35Ahclosed_358

def R35ACS_359 : List Nat := [44]
def R35ACA_359 : (Unit) := (())
theorem R35Ahclosed_359 : ((sExpectLitM [44] (999998)) (R35ACS_359 ++ [34])) = some (R35ACA_359, [34]) := by rfl
theorem hlift_R35A_359 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_359 ++ 34 :: extra)) = some (R35ACA_359, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_359 34 R35ACA_359 R35Ahclosed_359

def R35ACS_360 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_360 : (Unit) := (())
theorem R35Ahclosed_360 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_360 ++ [58])) = some (R35ACA_360, [58]) := by rfl
theorem hlift_R35A_360 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_360 ++ 58 :: extra)) = some (R35ACA_360, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) R35ACS_360 58 R35ACA_360 R35Ahclosed_360

def R35ACS_361 : List Nat := [58]
def R35ACA_361 : (Unit) := (())
theorem R35Ahclosed_361 : ((sExpectLitM [58] (999998)) (R35ACS_361 ++ [91])) = some (R35ACA_361, [91]) := by rfl
theorem hlift_R35A_361 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_361 ++ 91 :: extra)) = some (R35ACA_361, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_361 91 R35ACA_361 R35Ahclosed_361

def R35ACS_362 : List Nat := [91]
def R35ACA_362 : (Unit) := (())
theorem R35Ahclosed_362 : ((sExpectLitM [91] (999998)) (R35ACS_362 ++ [123])) = some (R35ACA_362, [123]) := by rfl
theorem hlift_R35A_362 : ∀ extra : List Nat, ((sExpectLitM [91] (999998)) (R35ACS_362 ++ 123 :: extra)) = some (R35ACA_362, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999998)) R35ACS_362 123 R35ACA_362 R35Ahclosed_362

def R35ACS_363 : List Nat := []
def R35ACA_363 : (Unit) := (())
theorem R35Ahclosed_363 : (sSkipWsM 999997 (R35ACS_363 ++ [123])) = some (R35ACA_363, [123]) := by rfl
theorem hlift_R35A_363 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_363 ++ 123 :: extra)) = some (R35ACA_363, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_363 123 R35ACA_363 R35Ahclosed_363

def R35ACS_364 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_364 : (CStmt) := ((CStmt.mk 0 (CStKind.ckStorageLive 0)))
theorem R35Ahclosed_364 : (cStmt 999997 (R35ACS_364 ++ [44])) = some (R35ACA_364, [44]) := by rfl
theorem hlift_R35A_364 : ∀ extra : List Nat, (cStmt 999997 (R35ACS_364 ++ 44 :: extra)) = some (R35ACA_364, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999997) R35ACS_364 44 R35ACA_364 R35Ahclosed_364

def R35ACS_365 : List Nat := []
def R35ACA_365 : (Unit) := (())
theorem R35Ahclosed_365 : (sSkipWsM 999997 (R35ACS_365 ++ [44])) = some (R35ACA_365, [44]) := by rfl
theorem hlift_R35A_365 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_365 ++ 44 :: extra)) = some (R35ACA_365, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_365 44 R35ACA_365 R35Ahclosed_365

def R35ACS_366 : List Nat := []
def R35ACA_366 : (Unit) := (())
theorem R35Ahclosed_366 : (sSkipWsM 999996 (R35ACS_366 ++ [123])) = some (R35ACA_366, [123]) := by rfl
theorem hlift_R35A_366 : ∀ extra : List Nat, (sSkipWsM 999996 (R35ACS_366 ++ 123 :: extra)) = some (R35ACA_366, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999996) R35ACS_366 123 R35ACA_366 R35Ahclosed_366

def R35ACS_367 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_367 : (CStmt) := ((CStmt.mk 8 (CStKind.ckStorageLive 4)))
theorem R35Ahclosed_367 : (cStmt 999996 (R35ACS_367 ++ [44])) = some (R35ACA_367, [44]) := by rfl
theorem hlift_R35A_367 : ∀ extra : List Nat, (cStmt 999996 (R35ACS_367 ++ 44 :: extra)) = some (R35ACA_367, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999996) R35ACS_367 44 R35ACA_367 R35Ahclosed_367

end MirAlloc
