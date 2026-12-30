import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_400 : List Nat := [123]
def R35ACA_400 : (Unit) := (())
theorem R35Ahclosed_400 : ((sExpectLitM [123] (999984)) (R35ACS_400 ++ [34])) = some (R35ACA_400, [34]) := by rfl
theorem hlift_R35A_400 : ∀ extra : List Nat, ((sExpectLitM [123] (999984)) (R35ACS_400 ++ 34 :: extra)) = some (R35ACA_400, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999984)) R35ACS_400 34 R35ACA_400 R35Ahclosed_400

def R35ACS_401 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_401 : (Unit) := (())
theorem R35Ahclosed_401 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999984)) (R35ACS_401 ++ [58])) = some (R35ACA_401, [58]) := by rfl
theorem hlift_R35A_401 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999984)) (R35ACS_401 ++ 58 :: extra)) = some (R35ACA_401, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999984)) R35ACS_401 58 R35ACA_401 R35Ahclosed_401

def R35ACS_402 : List Nat := [58]
def R35ACA_402 : (Unit) := (())
theorem R35Ahclosed_402 : ((sExpectLitM [58] (999984)) (R35ACS_402 ++ [123])) = some (R35ACA_402, [123]) := by rfl
theorem hlift_R35A_402 : ∀ extra : List Nat, ((sExpectLitM [58] (999984)) (R35ACS_402 ++ 123 :: extra)) = some (R35ACA_402, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999984)) R35ACS_402 123 R35ACA_402 R35Ahclosed_402

def R35ACS_403 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 55, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_403 : (Unit) := (())
theorem R35Ahclosed_403 : (cSkipVal 999984 (R35ACS_403 ++ [44])) = some (R35ACA_403, [44]) := by rfl
theorem hlift_R35A_403 : ∀ extra : List Nat, (cSkipVal 999984 (R35ACS_403 ++ 44 :: extra)) = some (R35ACA_403, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999984) R35ACS_403 44 R35ACA_403 R35Ahclosed_403

def R35ACS_404 : List Nat := [44]
def R35ACA_404 : (Unit) := (())
theorem R35Ahclosed_404 : ((sExpectLitM [44] (999984)) (R35ACS_404 ++ [34])) = some (R35ACA_404, [34]) := by rfl
theorem hlift_R35A_404 : ∀ extra : List Nat, ((sExpectLitM [44] (999984)) (R35ACS_404 ++ 34 :: extra)) = some (R35ACA_404, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999984)) R35ACS_404 34 R35ACA_404 R35Ahclosed_404

def R35ACS_405 : List Nat := [34, 105, 100, 34]
def R35ACA_405 : (Unit) := (())
theorem R35Ahclosed_405 : ((sExpectLitM [34, 105, 100, 34] (999984)) (R35ACS_405 ++ [58])) = some (R35ACA_405, [58]) := by rfl
theorem hlift_R35A_405 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999984)) (R35ACS_405 ++ 58 :: extra)) = some (R35ACA_405, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999984)) R35ACS_405 58 R35ACA_405 R35Ahclosed_405

def R35ACS_406 : List Nat := [58]
def R35ACA_406 : (Unit) := (())
theorem R35Ahclosed_406 : ((sExpectLitM [58] (999984)) (R35ACS_406 ++ [55])) = some (R35ACA_406, [55]) := by rfl
theorem hlift_R35A_406 : ∀ extra : List Nat, ((sExpectLitM [58] (999984)) (R35ACS_406 ++ 55 :: extra)) = some (R35ACA_406, 55 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999984)) R35ACS_406 55 R35ACA_406 R35Ahclosed_406

def R35ACS_407 : List Nat := [55, 48]
def R35ACA_407 : (Nat) := (70)
theorem R35Ahclosed_407 : (cNat 999984 (R35ACS_407 ++ [44])) = some (R35ACA_407, [44]) := by rfl
theorem hlift_R35A_407 : ∀ extra : List Nat, (cNat 999984 (R35ACS_407 ++ 44 :: extra)) = some (R35ACA_407, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999984) R35ACS_407 44 R35ACA_407 R35Ahclosed_407

def R35ACS_408 : List Nat := [44]
def R35ACA_408 : (Unit) := (())
theorem R35Ahclosed_408 : ((sExpectLitM [44] (999984)) (R35ACS_408 ++ [34])) = some (R35ACA_408, [34]) := by rfl
theorem hlift_R35A_408 : ∀ extra : List Nat, ((sExpectLitM [44] (999984)) (R35ACS_408 ++ 34 :: extra)) = some (R35ACA_408, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999984)) R35ACS_408 34 R35ACA_408 R35Ahclosed_408

def R35ACS_409 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_409 : (Unit) := (())
theorem R35Ahclosed_409 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999984)) (R35ACS_409 ++ [58])) = some (R35ACA_409, [58]) := by rfl
theorem hlift_R35A_409 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999984)) (R35ACS_409 ++ 58 :: extra)) = some (R35ACA_409, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999984)) R35ACS_409 58 R35ACA_409 R35Ahclosed_409

def R35ACS_410 : List Nat := [58]
def R35ACA_410 : (Unit) := (())
theorem R35Ahclosed_410 : ((sExpectLitM [58] (999984)) (R35ACS_410 ++ [123])) = some (R35ACA_410, [123]) := by rfl
theorem hlift_R35A_410 : ∀ extra : List Nat, ((sExpectLitM [58] (999984)) (R35ACS_410 ++ 123 :: extra)) = some (R35ACA_410, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999984)) R35ACS_410 123 R35ACA_410 R35Ahclosed_410

def R35ACS_411 : List Nat := []
def R35ACA_411 : (Unit) := (())
theorem R35Ahclosed_411 : ((sSkipWsM (999983)) (R35ACS_411 ++ [123])) = some (R35ACA_411, [123]) := by rfl
theorem hlift_R35A_411 : ∀ extra : List Nat, ((sSkipWsM (999983)) (R35ACS_411 ++ 123 :: extra)) = some (R35ACA_411, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999983)) R35ACS_411 123 R35ACA_411 R35Ahclosed_411

def R35ACS_412 : List Nat := [123]
def R35ACA_412 : (Unit) := (())
theorem R35Ahclosed_412 : ((sExpectLitM [123] (999983)) (R35ACS_412 ++ [34])) = some (R35ACA_412, [34]) := by rfl
theorem hlift_R35A_412 : ∀ extra : List Nat, ((sExpectLitM [123] (999983)) (R35ACS_412 ++ 34 :: extra)) = some (R35ACA_412, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999983)) R35ACS_412 34 R35ACA_412 R35Ahclosed_412

def R35ACS_413 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_413 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_413 : (cStrBytes 999983 (R35ACS_413 ++ [58])) = some (R35ACA_413, [58]) := by rfl
theorem hlift_R35A_413 : ∀ extra : List Nat, (cStrBytes 999983 (R35ACS_413 ++ 58 :: extra)) = some (R35ACA_413, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999983) R35ACS_413 58 R35ACA_413 R35Ahclosed_413

def R35ACS_414 : List Nat := [58]
def R35ACA_414 : (Unit) := (())
theorem R35Ahclosed_414 : ((sExpectLitM [58] (999983)) (R35ACS_414 ++ [123])) = some (R35ACA_414, [123]) := by rfl
theorem hlift_R35A_414 : ∀ extra : List Nat, ((sExpectLitM [58] (999983)) (R35ACS_414 ++ 123 :: extra)) = some (R35ACA_414, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999983)) R35ACS_414 123 R35ACA_414 R35Ahclosed_414

def R35ACS_415 : List Nat := [123]
def R35ACA_415 : (Unit) := (())
theorem R35Ahclosed_415 : ((sExpectLitM [123] (999983)) (R35ACS_415 ++ [34])) = some (R35ACA_415, [34]) := by rfl
theorem hlift_R35A_415 : ∀ extra : List Nat, ((sExpectLitM [123] (999983)) (R35ACS_415 ++ 34 :: extra)) = some (R35ACA_415, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999983)) R35ACS_415 34 R35ACA_415 R35Ahclosed_415

end MirAlloc
