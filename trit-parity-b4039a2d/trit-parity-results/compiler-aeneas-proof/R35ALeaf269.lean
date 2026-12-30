import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4304 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_4304 : (Unit) := (())
theorem R35Ahclosed_4304 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_4304 ++ [58])) = some (R35ACA_4304, [58]) := by rfl
theorem hlift_R35A_4304 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_4304 ++ 58 :: extra)) = some (R35ACA_4304, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_4304 58 R35ACA_4304 R35Ahclosed_4304

def R35ACS_4305 : List Nat := [58]
def R35ACA_4305 : (Unit) := (())
theorem R35Ahclosed_4305 : ((sExpectLitM [58] (999999)) (R35ACS_4305 ++ [49])) = some (R35ACA_4305, [49]) := by rfl
theorem hlift_R35A_4305 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4305 ++ 49 :: extra)) = some (R35ACA_4305, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4305 49 R35ACA_4305 R35Ahclosed_4305

def R35ACS_4306 : List Nat := [49]
def R35ACA_4306 : (Nat) := (1)
theorem R35Ahclosed_4306 : (cNat 999999 (R35ACS_4306 ++ [44])) = some (R35ACA_4306, [44]) := by rfl
theorem hlift_R35A_4306 : ∀ extra : List Nat, (cNat 999999 (R35ACS_4306 ++ 44 :: extra)) = some (R35ACA_4306, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999999) R35ACS_4306 44 R35ACA_4306 R35Ahclosed_4306

def R35ACS_4307 : List Nat := [44]
def R35ACA_4307 : (Unit) := (())
theorem R35Ahclosed_4307 : ((sExpectLitM [44] (999999)) (R35ACS_4307 ++ [34])) = some (R35ACA_4307, [34]) := by rfl
theorem hlift_R35A_4307 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4307 ++ 34 :: extra)) = some (R35ACA_4307, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4307 34 R35ACA_4307 R35Ahclosed_4307

def R35ACS_4308 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_4308 : (Unit) := (())
theorem R35Ahclosed_4308 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4308 ++ [58])) = some (R35ACA_4308, [58]) := by rfl
theorem hlift_R35A_4308 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4308 ++ 58 :: extra)) = some (R35ACA_4308, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_4308 58 R35ACA_4308 R35Ahclosed_4308

def R35ACS_4309 : List Nat := [58]
def R35ACA_4309 : (Unit) := (())
theorem R35Ahclosed_4309 : ((sExpectLitM [58] (999999)) (R35ACS_4309 ++ [91])) = some (R35ACA_4309, [91]) := by rfl
theorem hlift_R35A_4309 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4309 ++ 91 :: extra)) = some (R35ACA_4309, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4309 91 R35ACA_4309 R35Ahclosed_4309

def R35ACS_4310 : List Nat := []
def R35ACA_4310 : (Unit) := (())
theorem R35Ahclosed_4310 : ((sSkipWsM (999998)) (R35ACS_4310 ++ [91])) = some (R35ACA_4310, [91]) := by rfl
theorem hlift_R35A_4310 : ∀ extra : List Nat, ((sSkipWsM (999998)) (R35ACS_4310 ++ 91 :: extra)) = some (R35ACA_4310, 91 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999998)) R35ACS_4310 91 R35ACA_4310 R35Ahclosed_4310

def R35ACS_4311 : List Nat := []
def R35ACA_4311 : (Unit) := (())
theorem R35Ahclosed_4311 : ((sSkipWsM (999997)) (R35ACS_4311 ++ [123])) = some (R35ACA_4311, [123]) := by rfl
theorem hlift_R35A_4311 : ∀ extra : List Nat, ((sSkipWsM (999997)) (R35ACS_4311 ++ 123 :: extra)) = some (R35ACA_4311, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999997)) R35ACS_4311 123 R35ACA_4311 R35Ahclosed_4311

def R35ACS_4312 : List Nat := [123, 34, 105, 110, 100, 101, 120, 34, 58, 48, 44, 34, 110, 97, 109, 101, 34, 58, 110, 117, 108, 108, 44, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 55, 44, 34, 99, 111, 108, 34, 58, 50, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 55, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 44, 34, 109, 117, 116, 97, 98, 108, 101, 34, 58, 116, 114, 117, 101, 44, 34, 98, 111, 114, 114, 111, 119, 99, 107, 95, 99, 111, 110, 115, 116, 114, 97, 105, 110, 116, 115, 34, 58, 91, 93, 44, 34, 100, 114, 111, 112, 95, 102, 108, 97, 103, 95, 102, 111, 114, 34, 58, 110, 117, 108, 108, 125]
def R35ACA_4312 : (Unit) := (())
theorem R35Ahclosed_4312 : (cSkipVal 999997 (R35ACS_4312 ++ [44])) = some (R35ACA_4312, [44]) := by rfl
theorem hlift_R35A_4312 : ∀ extra : List Nat, (cSkipVal 999997 (R35ACS_4312 ++ 44 :: extra)) = some (R35ACA_4312, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999997) R35ACS_4312 44 R35ACA_4312 R35Ahclosed_4312

def R35ACS_4313 : List Nat := []
def R35ACA_4313 : (Unit) := (())
theorem R35Ahclosed_4313 : ((sSkipWsM (999997)) (R35ACS_4313 ++ [44])) = some (R35ACA_4313, [44]) := by rfl
theorem hlift_R35A_4313 : ∀ extra : List Nat, ((sSkipWsM (999997)) (R35ACS_4313 ++ 44 :: extra)) = some (R35ACA_4313, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999997)) R35ACS_4313 44 R35ACA_4313 R35Ahclosed_4313

def R35ACS_4314 : List Nat := []
def R35ACA_4314 : (Unit) := (())
theorem R35Ahclosed_4314 : ((sSkipWsM (999996)) (R35ACS_4314 ++ [123])) = some (R35ACA_4314, [123]) := by rfl
theorem hlift_R35A_4314 : ∀ extra : List Nat, ((sSkipWsM (999996)) (R35ACS_4314 ++ 123 :: extra)) = some (R35ACA_4314, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999996)) R35ACS_4314 123 R35ACA_4314 R35Ahclosed_4314

def R35ACS_4315 : List Nat := [123, 34, 105, 110, 100, 101, 120, 34, 58, 49, 44, 34, 110, 97, 109, 101, 34, 58, 34, 108, 101, 110, 34, 44, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 55, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 55, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 44, 34, 109, 117, 116, 97, 98, 108, 101, 34, 58, 102, 97, 108, 115, 101, 44, 34, 98, 111, 114, 114, 111, 119, 99, 107, 95, 99, 111, 110, 115, 116, 114, 97, 105, 110, 116, 115, 34, 58, 91, 93, 44, 34, 100, 114, 111, 112, 95, 102, 108, 97, 103, 95, 102, 111, 114, 34, 58, 110, 117, 108, 108, 125]
def R35ACA_4315 : (Unit) := (())
theorem R35Ahclosed_4315 : (cSkipVal 999996 (R35ACS_4315 ++ [44])) = some (R35ACA_4315, [44]) := by rfl
theorem hlift_R35A_4315 : ∀ extra : List Nat, (cSkipVal 999996 (R35ACS_4315 ++ 44 :: extra)) = some (R35ACA_4315, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999996) R35ACS_4315 44 R35ACA_4315 R35Ahclosed_4315

def R35ACS_4316 : List Nat := []
def R35ACA_4316 : (Unit) := (())
theorem R35Ahclosed_4316 : ((sSkipWsM (999996)) (R35ACS_4316 ++ [44])) = some (R35ACA_4316, [44]) := by rfl
theorem hlift_R35A_4316 : ∀ extra : List Nat, ((sSkipWsM (999996)) (R35ACS_4316 ++ 44 :: extra)) = some (R35ACA_4316, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999996)) R35ACS_4316 44 R35ACA_4316 R35Ahclosed_4316

def R35ACS_4317 : List Nat := []
def R35ACA_4317 : (Unit) := (())
theorem R35Ahclosed_4317 : ((sSkipWsM (999995)) (R35ACS_4317 ++ [123])) = some (R35ACA_4317, [123]) := by rfl
theorem hlift_R35A_4317 : ∀ extra : List Nat, ((sSkipWsM (999995)) (R35ACS_4317 ++ 123 :: extra)) = some (R35ACA_4317, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999995)) R35ACS_4317 123 R35ACA_4317 R35Ahclosed_4317

def R35ACS_4318 : List Nat := [123, 34, 105, 110, 100, 101, 120, 34, 58, 50, 44, 34, 110, 97, 109, 101, 34, 58, 110, 117, 108, 108, 44, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 56, 44, 34, 99, 111, 108, 34, 58, 49, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 56, 44, 34, 99, 111, 108, 34, 58, 49, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 44, 34, 109, 117, 116, 97, 98, 108, 101, 34, 58, 116, 114, 117, 101, 44, 34, 98, 111, 114, 114, 111, 119, 99, 107, 95, 99, 111, 110, 115, 116, 114, 97, 105, 110, 116, 115, 34, 58, 91, 93, 44, 34, 100, 114, 111, 112, 95, 102, 108, 97, 103, 95, 102, 111, 114, 34, 58, 110, 117, 108, 108, 125]
def R35ACA_4318 : (Unit) := (())
theorem R35Ahclosed_4318 : (cSkipVal 999995 (R35ACS_4318 ++ [44])) = some (R35ACA_4318, [44]) := by rfl
theorem hlift_R35A_4318 : ∀ extra : List Nat, (cSkipVal 999995 (R35ACS_4318 ++ 44 :: extra)) = some (R35ACA_4318, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999995) R35ACS_4318 44 R35ACA_4318 R35Ahclosed_4318

def R35ACS_4319 : List Nat := []
def R35ACA_4319 : (Unit) := (())
theorem R35Ahclosed_4319 : ((sSkipWsM (999995)) (R35ACS_4319 ++ [44])) = some (R35ACA_4319, [44]) := by rfl
theorem hlift_R35A_4319 : ∀ extra : List Nat, ((sSkipWsM (999995)) (R35ACS_4319 ++ 44 :: extra)) = some (R35ACA_4319, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999995)) R35ACS_4319 44 R35ACA_4319 R35Ahclosed_4319

end MirAlloc
