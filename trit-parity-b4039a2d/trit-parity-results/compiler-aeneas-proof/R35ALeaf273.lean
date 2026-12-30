import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4368 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_4368 : (Unit) := (())
theorem R35Ahclosed_4368 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999989)) (R35ACS_4368 ++ [58])) = some (R35ACA_4368, [58]) := by rfl
theorem hlift_R35A_4368 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999989)) (R35ACS_4368 ++ 58 :: extra)) = some (R35ACA_4368, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999989)) R35ACS_4368 58 R35ACA_4368 R35Ahclosed_4368

def R35ACS_4369 : List Nat := [58]
def R35ACA_4369 : (Unit) := (())
theorem R35Ahclosed_4369 : ((sExpectLitM [58] (999989)) (R35ACS_4369 ++ [123])) = some (R35ACA_4369, [123]) := by rfl
theorem hlift_R35A_4369 : ∀ extra : List Nat, ((sExpectLitM [58] (999989)) (R35ACS_4369 ++ 123 :: extra)) = some (R35ACA_4369, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999989)) R35ACS_4369 123 R35ACA_4369 R35Ahclosed_4369

def R35ACS_4370 : List Nat := []
def R35ACA_4370 : (Unit) := (())
theorem R35Ahclosed_4370 : ((sSkipWsM (999988)) (R35ACS_4370 ++ [123])) = some (R35ACA_4370, [123]) := by rfl
theorem hlift_R35A_4370 : ∀ extra : List Nat, ((sSkipWsM (999988)) (R35ACS_4370 ++ 123 :: extra)) = some (R35ACA_4370, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999988)) R35ACS_4370 123 R35ACA_4370 R35Ahclosed_4370

def R35ACS_4371 : List Nat := [123]
def R35ACA_4371 : (Unit) := (())
theorem R35Ahclosed_4371 : ((sExpectLitM [123] (999988)) (R35ACS_4371 ++ [34])) = some (R35ACA_4371, [34]) := by rfl
theorem hlift_R35A_4371 : ∀ extra : List Nat, ((sExpectLitM [123] (999988)) (R35ACS_4371 ++ 34 :: extra)) = some (R35ACA_4371, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999988)) R35ACS_4371 34 R35ACA_4371 R35Ahclosed_4371

def R35ACS_4372 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_4372 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_4372 : (cStrBytes 999988 (R35ACS_4372 ++ [58])) = some (R35ACA_4372, [58]) := by rfl
theorem hlift_R35A_4372 : ∀ extra : List Nat, (cStrBytes 999988 (R35ACS_4372 ++ 58 :: extra)) = some (R35ACA_4372, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999988) R35ACS_4372 58 R35ACA_4372 R35Ahclosed_4372

def R35ACS_4373 : List Nat := [58]
def R35ACA_4373 : (Unit) := (())
theorem R35Ahclosed_4373 : ((sExpectLitM [58] (999988)) (R35ACS_4373 ++ [123])) = some (R35ACA_4373, [123]) := by rfl
theorem hlift_R35A_4373 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4373 ++ 123 :: extra)) = some (R35ACA_4373, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4373 123 R35ACA_4373 R35Ahclosed_4373

def R35ACS_4374 : List Nat := [123]
def R35ACA_4374 : (Unit) := (())
theorem R35Ahclosed_4374 : ((sExpectLitM [123] (999988)) (R35ACS_4374 ++ [34])) = some (R35ACA_4374, [34]) := by rfl
theorem hlift_R35A_4374 : ∀ extra : List Nat, ((sExpectLitM [123] (999988)) (R35ACS_4374 ++ 34 :: extra)) = some (R35ACA_4374, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999988)) R35ACS_4374 34 R35ACA_4374 R35Ahclosed_4374

def R35ACS_4375 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_4375 : (Unit) := (())
theorem R35Ahclosed_4375 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999988)) (R35ACS_4375 ++ [58])) = some (R35ACA_4375, [58]) := by rfl
theorem hlift_R35A_4375 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999988)) (R35ACS_4375 ++ 58 :: extra)) = some (R35ACA_4375, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999988)) R35ACS_4375 58 R35ACA_4375 R35Ahclosed_4375

def R35ACS_4376 : List Nat := [58]
def R35ACA_4376 : (Unit) := (())
theorem R35Ahclosed_4376 : ((sExpectLitM [58] (999988)) (R35ACS_4376 ++ [123])) = some (R35ACA_4376, [123]) := by rfl
theorem hlift_R35A_4376 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4376 ++ 123 :: extra)) = some (R35ACA_4376, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4376 123 R35ACA_4376 R35Ahclosed_4376

def R35ACS_4377 : List Nat := [123]
def R35ACA_4377 : (Unit) := (())
theorem R35Ahclosed_4377 : ((sExpectLitM [123] (999988)) (R35ACS_4377 ++ [34])) = some (R35ACA_4377, [34]) := by rfl
theorem hlift_R35A_4377 : ∀ extra : List Nat, ((sExpectLitM [123] (999988)) (R35ACS_4377 ++ 34 :: extra)) = some (R35ACA_4377, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999988)) R35ACS_4377 34 R35ACA_4377 R35Ahclosed_4377

def R35ACS_4378 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_4378 : (Unit) := (())
theorem R35Ahclosed_4378 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999988)) (R35ACS_4378 ++ [58])) = some (R35ACA_4378, [58]) := by rfl
theorem hlift_R35A_4378 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999988)) (R35ACS_4378 ++ 58 :: extra)) = some (R35ACA_4378, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999988)) R35ACS_4378 58 R35ACA_4378 R35Ahclosed_4378

def R35ACS_4379 : List Nat := [58]
def R35ACA_4379 : (Unit) := (())
theorem R35Ahclosed_4379 : ((sExpectLitM [58] (999988)) (R35ACS_4379 ++ [123])) = some (R35ACA_4379, [123]) := by rfl
theorem hlift_R35A_4379 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4379 ++ 123 :: extra)) = some (R35ACA_4379, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4379 123 R35ACA_4379 R35Ahclosed_4379

def R35ACS_4380 : List Nat := [123, 34, 86, 97, 108, 117, 101, 34, 58, 123, 34, 67, 111, 112, 121, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 50, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 44, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 84, 114, 97, 105, 116, 73, 109, 112, 108, 34, 58, 123, 34, 105, 100, 34, 58, 56, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 125, 125, 44, 34, 116, 114, 97, 105, 116, 95, 100, 101, 99, 108, 95, 114, 101, 102, 34, 58, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 125, 125, 125, 93, 125, 125]
def R35ACA_4380 : (CScrutinee) := ((CScrutinee.csVal (COperand.coCopy (CPlace.mk 2 []))))
theorem R35Ahclosed_4380 : (cScr 999988 (R35ACS_4380 ++ [44])) = some (R35ACA_4380, [44]) := by rfl
theorem hlift_R35A_4380 : ∀ extra : List Nat, (cScr 999988 (R35ACS_4380 ++ 44 :: extra)) = some (R35ACA_4380, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999988) R35ACS_4380 44 R35ACA_4380 R35Ahclosed_4380

def R35ACS_4381 : List Nat := [44]
def R35ACA_4381 : (Unit) := (())
theorem R35Ahclosed_4381 : ((sExpectLitM [44] (999988)) (R35ACS_4381 ++ [34])) = some (R35ACA_4381, [34]) := by rfl
theorem hlift_R35A_4381 : ∀ extra : List Nat, ((sExpectLitM [44] (999988)) (R35ACS_4381 ++ 34 :: extra)) = some (R35ACA_4381, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999988)) R35ACS_4381 34 R35ACA_4381 R35Ahclosed_4381

def R35ACS_4382 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_4382 : (Unit) := (())
theorem R35Ahclosed_4382 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) (R35ACS_4382 ++ [58])) = some (R35ACA_4382, [58]) := by rfl
theorem hlift_R35A_4382 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) (R35ACS_4382 ++ 58 :: extra)) = some (R35ACA_4382, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) R35ACS_4382 58 R35ACA_4382 R35Ahclosed_4382

def R35ACS_4383 : List Nat := [58]
def R35ACA_4383 : (Unit) := (())
theorem R35Ahclosed_4383 : ((sExpectLitM [58] (999988)) (R35ACS_4383 ++ [91])) = some (R35ACA_4383, [91]) := by rfl
theorem hlift_R35A_4383 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4383 ++ 91 :: extra)) = some (R35ACA_4383, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4383 91 R35ACA_4383 R35Ahclosed_4383

end MirAlloc
