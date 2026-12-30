import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2384 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2384 : (Unit) := (())
theorem R35Ahclosed_2384 : (cSkipVal 999998 (R35ACS_2384 ++ [44])) = some (R35ACA_2384, [44]) := by rfl
theorem hlift_R35A_2384 : ∀ extra : List Nat, (cSkipVal 999998 (R35ACS_2384 ++ 44 :: extra)) = some (R35ACA_2384, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999998) R35ACS_2384 44 R35ACA_2384 R35Ahclosed_2384

def R35ACS_2385 : List Nat := [44]
def R35ACA_2385 : (Unit) := (())
theorem R35Ahclosed_2385 : ((sExpectLitM [44] (999998)) (R35ACS_2385 ++ [34])) = some (R35ACA_2385, [34]) := by rfl
theorem hlift_R35A_2385 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_2385 ++ 34 :: extra)) = some (R35ACA_2385, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_2385 34 R35ACA_2385 R35Ahclosed_2385

def R35ACS_2386 : List Nat := [34, 105, 100, 34]
def R35ACA_2386 : (Unit) := (())
theorem R35Ahclosed_2386 : ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_2386 ++ [58])) = some (R35ACA_2386, [58]) := by rfl
theorem hlift_R35A_2386 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_2386 ++ 58 :: extra)) = some (R35ACA_2386, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999998)) R35ACS_2386 58 R35ACA_2386 R35Ahclosed_2386

def R35ACS_2387 : List Nat := [58]
def R35ACA_2387 : (Unit) := (())
theorem R35Ahclosed_2387 : ((sExpectLitM [58] (999998)) (R35ACS_2387 ++ [51])) = some (R35ACA_2387, [51]) := by rfl
theorem hlift_R35A_2387 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_2387 ++ 51 :: extra)) = some (R35ACA_2387, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_2387 51 R35ACA_2387 R35Ahclosed_2387

def R35ACS_2388 : List Nat := [51, 50, 53]
def R35ACA_2388 : (Nat) := (325)
theorem R35Ahclosed_2388 : (cNat 999998 (R35ACS_2388 ++ [44])) = some (R35ACA_2388, [44]) := by rfl
theorem hlift_R35A_2388 : ∀ extra : List Nat, (cNat 999998 (R35ACS_2388 ++ 44 :: extra)) = some (R35ACA_2388, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999998) R35ACS_2388 44 R35ACA_2388 R35Ahclosed_2388

def R35ACS_2389 : List Nat := [44]
def R35ACA_2389 : (Unit) := (())
theorem R35Ahclosed_2389 : ((sExpectLitM [44] (999998)) (R35ACS_2389 ++ [34])) = some (R35ACA_2389, [34]) := by rfl
theorem hlift_R35A_2389 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_2389 ++ 34 :: extra)) = some (R35ACA_2389, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_2389 34 R35ACA_2389 R35Ahclosed_2389

def R35ACS_2390 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_2390 : (Unit) := (())
theorem R35Ahclosed_2390 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_2390 ++ [58])) = some (R35ACA_2390, [58]) := by rfl
theorem hlift_R35A_2390 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_2390 ++ 58 :: extra)) = some (R35ACA_2390, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) R35ACS_2390 58 R35ACA_2390 R35Ahclosed_2390

def R35ACS_2391 : List Nat := [58]
def R35ACA_2391 : (Unit) := (())
theorem R35Ahclosed_2391 : ((sExpectLitM [58] (999998)) (R35ACS_2391 ++ [91])) = some (R35ACA_2391, [91]) := by rfl
theorem hlift_R35A_2391 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_2391 ++ 91 :: extra)) = some (R35ACA_2391, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_2391 91 R35ACA_2391 R35Ahclosed_2391

def R35ACS_2392 : List Nat := [91]
def R35ACA_2392 : (Unit) := (())
theorem R35Ahclosed_2392 : ((sExpectLitM [91] (999998)) (R35ACS_2392 ++ [123])) = some (R35ACA_2392, [123]) := by rfl
theorem hlift_R35A_2392 : ∀ extra : List Nat, ((sExpectLitM [91] (999998)) (R35ACS_2392 ++ 123 :: extra)) = some (R35ACA_2392, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999998)) R35ACS_2392 123 R35ACA_2392 R35Ahclosed_2392

def R35ACS_2393 : List Nat := []
def R35ACA_2393 : (Unit) := (())
theorem R35Ahclosed_2393 : (sSkipWsM 999997 (R35ACS_2393 ++ [123])) = some (R35ACA_2393, [123]) := by rfl
theorem hlift_R35A_2393 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_2393 ++ 123 :: extra)) = some (R35ACA_2393, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_2393 123 R35ACA_2393 R35Ahclosed_2393

def R35ACS_2394 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 56, 57, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2394 : (CStmt) := ((CStmt.mk 892 (CStKind.ckStorageLive 0)))
theorem R35Ahclosed_2394 : (cStmt 999997 (R35ACS_2394 ++ [44])) = some (R35ACA_2394, [44]) := by rfl
theorem hlift_R35A_2394 : ∀ extra : List Nat, (cStmt 999997 (R35ACS_2394 ++ 44 :: extra)) = some (R35ACA_2394, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999997) R35ACS_2394 44 R35ACA_2394 R35Ahclosed_2394

def R35ACS_2395 : List Nat := []
def R35ACA_2395 : (Unit) := (())
theorem R35Ahclosed_2395 : (sSkipWsM 999997 (R35ACS_2395 ++ [44])) = some (R35ACA_2395, [44]) := by rfl
theorem hlift_R35A_2395 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_2395 ++ 44 :: extra)) = some (R35ACA_2395, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_2395 44 R35ACA_2395 R35Ahclosed_2395

def R35ACS_2396 : List Nat := []
def R35ACA_2396 : (Unit) := (())
theorem R35Ahclosed_2396 : (sSkipWsM 999996 (R35ACS_2396 ++ [123])) = some (R35ACA_2396, [123]) := by rfl
theorem hlift_R35A_2396 : ∀ extra : List Nat, (sSkipWsM 999996 (R35ACS_2396 ++ 123 :: extra)) = some (R35ACA_2396, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999996) R35ACS_2396 123 R35ACA_2396 R35Ahclosed_2396

def R35ACS_2397 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 57, 48, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2397 : (CStmt) := ((CStmt.mk 900 (CStKind.ckStorageLive 4)))
theorem R35Ahclosed_2397 : (cStmt 999996 (R35ACS_2397 ++ [44])) = some (R35ACA_2397, [44]) := by rfl
theorem hlift_R35A_2397 : ∀ extra : List Nat, (cStmt 999996 (R35ACS_2397 ++ 44 :: extra)) = some (R35ACA_2397, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999996) R35ACS_2397 44 R35ACA_2397 R35Ahclosed_2397

def R35ACS_2398 : List Nat := []
def R35ACA_2398 : (Unit) := (())
theorem R35Ahclosed_2398 : (sSkipWsM 999996 (R35ACS_2398 ++ [44])) = some (R35ACA_2398, [44]) := by rfl
theorem hlift_R35A_2398 : ∀ extra : List Nat, (sSkipWsM 999996 (R35ACS_2398 ++ 44 :: extra)) = some (R35ACA_2398, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999996) R35ACS_2398 44 R35ACA_2398 R35Ahclosed_2398

def R35ACS_2399 : List Nat := []
def R35ACA_2399 : (Unit) := (())
theorem R35Ahclosed_2399 : (sSkipWsM 999995 (R35ACS_2399 ++ [123])) = some (R35ACA_2399, [123]) := by rfl
theorem hlift_R35A_2399 : ∀ extra : List Nat, (sSkipWsM 999995 (R35ACS_2399 ++ 123 :: extra)) = some (R35ACA_2399, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999995) R35ACS_2399 123 R35ACA_2399 R35Ahclosed_2399

end MirAlloc
