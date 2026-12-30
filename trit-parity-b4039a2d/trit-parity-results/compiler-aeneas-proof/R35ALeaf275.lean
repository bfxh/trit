import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4400 : List Nat := [44]
def R35ACA_4400 : (Unit) := (())
theorem R35Ahclosed_4400 : ((sExpectLitM [44] (999986)) (R35ACS_4400 ++ [34])) = some (R35ACA_4400, [34]) := by rfl
theorem hlift_R35A_4400 : ∀ extra : List Nat, ((sExpectLitM [44] (999986)) (R35ACS_4400 ++ 34 :: extra)) = some (R35ACA_4400, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999986)) R35ACS_4400 34 R35ACA_4400 R35Ahclosed_4400

def R35ACS_4401 : List Nat := [34, 105, 100, 34]
def R35ACA_4401 : (Unit) := (())
theorem R35Ahclosed_4401 : ((sExpectLitM [34, 105, 100, 34] (999986)) (R35ACS_4401 ++ [58])) = some (R35ACA_4401, [58]) := by rfl
theorem hlift_R35A_4401 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999986)) (R35ACS_4401 ++ 58 :: extra)) = some (R35ACA_4401, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999986)) R35ACS_4401 58 R35ACA_4401 R35Ahclosed_4401

def R35ACS_4402 : List Nat := [58]
def R35ACA_4402 : (Unit) := (())
theorem R35Ahclosed_4402 : ((sExpectLitM [58] (999986)) (R35ACS_4402 ++ [51])) = some (R35ACA_4402, [51]) := by rfl
theorem hlift_R35A_4402 : ∀ extra : List Nat, ((sExpectLitM [58] (999986)) (R35ACS_4402 ++ 51 :: extra)) = some (R35ACA_4402, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999986)) R35ACS_4402 51 R35ACA_4402 R35Ahclosed_4402

def R35ACS_4403 : List Nat := [51, 51, 53]
def R35ACA_4403 : (Nat) := (335)
theorem R35Ahclosed_4403 : (cNat 999986 (R35ACS_4403 ++ [44])) = some (R35ACA_4403, [44]) := by rfl
theorem hlift_R35A_4403 : ∀ extra : List Nat, (cNat 999986 (R35ACS_4403 ++ 44 :: extra)) = some (R35ACA_4403, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999986) R35ACS_4403 44 R35ACA_4403 R35Ahclosed_4403

def R35ACS_4404 : List Nat := [44]
def R35ACA_4404 : (Unit) := (())
theorem R35Ahclosed_4404 : ((sExpectLitM [44] (999986)) (R35ACS_4404 ++ [34])) = some (R35ACA_4404, [34]) := by rfl
theorem hlift_R35A_4404 : ∀ extra : List Nat, ((sExpectLitM [44] (999986)) (R35ACS_4404 ++ 34 :: extra)) = some (R35ACA_4404, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999986)) R35ACS_4404 34 R35ACA_4404 R35Ahclosed_4404

def R35ACS_4405 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_4405 : (Unit) := (())
theorem R35Ahclosed_4405 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999986)) (R35ACS_4405 ++ [58])) = some (R35ACA_4405, [58]) := by rfl
theorem hlift_R35A_4405 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999986)) (R35ACS_4405 ++ 58 :: extra)) = some (R35ACA_4405, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999986)) R35ACS_4405 58 R35ACA_4405 R35Ahclosed_4405

def R35ACS_4406 : List Nat := [58]
def R35ACA_4406 : (Unit) := (())
theorem R35Ahclosed_4406 : ((sExpectLitM [58] (999986)) (R35ACS_4406 ++ [91])) = some (R35ACA_4406, [91]) := by rfl
theorem hlift_R35A_4406 : ∀ extra : List Nat, ((sExpectLitM [58] (999986)) (R35ACS_4406 ++ 91 :: extra)) = some (R35ACA_4406, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999986)) R35ACS_4406 91 R35ACA_4406 R35Ahclosed_4406

def R35ACS_4407 : List Nat := [91]
def R35ACA_4407 : (Unit) := (())
theorem R35Ahclosed_4407 : ((sExpectLitM [91] (999986)) (R35ACS_4407 ++ [93])) = some (R35ACA_4407, [93]) := by rfl
theorem hlift_R35A_4407 : ∀ extra : List Nat, ((sExpectLitM [91] (999986)) (R35ACS_4407 ++ 93 :: extra)) = some (R35ACA_4407, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999986)) R35ACS_4407 93 R35ACA_4407 R35Ahclosed_4407

def R35ACS_4408 : List Nat := []
def R35ACA_4408 : (Unit) := (())
theorem R35Ahclosed_4408 : (sSkipWsM 999985 (R35ACS_4408 ++ [93])) = some (R35ACA_4408, [93]) := by rfl
theorem hlift_R35A_4408 : ∀ extra : List Nat, (sSkipWsM 999985 (R35ACS_4408 ++ 93 :: extra)) = some (R35ACA_4408, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999985) R35ACS_4408 93 R35ACA_4408 R35Ahclosed_4408

def R35ACS_4409 : List Nat := [125]
def R35ACA_4409 : (Unit) := (())
theorem R35Ahclosed_4409 : ((sExpectLitM [125] (999986)) (R35ACS_4409 ++ [44])) = some (R35ACA_4409, [44]) := by rfl
theorem hlift_R35A_4409 : ∀ extra : List Nat, ((sExpectLitM [125] (999986)) (R35ACS_4409 ++ 44 :: extra)) = some (R35ACA_4409, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999986)) R35ACS_4409 44 R35ACA_4409 R35Ahclosed_4409

def R35ACS_4410 : List Nat := []
def R35ACA_4410 : (Unit) := (())
theorem R35Ahclosed_4410 : (sSkipWsM 999987 (R35ACS_4410 ++ [44])) = some (R35ACA_4410, [44]) := by rfl
theorem hlift_R35A_4410 : ∀ extra : List Nat, (sSkipWsM 999987 (R35ACS_4410 ++ 44 :: extra)) = some (R35ACA_4410, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999987) R35ACS_4410 44 R35ACA_4410 R35Ahclosed_4410

def R35ACS_4411 : List Nat := []
def R35ACA_4411 : (Unit) := (())
theorem R35Ahclosed_4411 : (sSkipWsM 999986 (R35ACS_4411 ++ [123])) = some (R35ACA_4411, [123]) := by rfl
theorem hlift_R35A_4411 : ∀ extra : List Nat, (sSkipWsM 999986 (R35ACS_4411 ++ 123 :: extra)) = some (R35ACA_4411, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999986) R35ACS_4411 123 R35ACA_4411 R35Ahclosed_4411

def R35ACS_4412 : List Nat := [123]
def R35ACA_4412 : (Unit) := (())
theorem R35Ahclosed_4412 : ((sExpectLitM [123] (999985)) (R35ACS_4412 ++ [34])) = some (R35ACA_4412, [34]) := by rfl
theorem hlift_R35A_4412 : ∀ extra : List Nat, ((sExpectLitM [123] (999985)) (R35ACS_4412 ++ 34 :: extra)) = some (R35ACA_4412, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999985)) R35ACS_4412 34 R35ACA_4412 R35Ahclosed_4412

def R35ACS_4413 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4413 : (Unit) := (())
theorem R35Ahclosed_4413 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999985)) (R35ACS_4413 ++ [58])) = some (R35ACA_4413, [58]) := by rfl
theorem hlift_R35A_4413 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999985)) (R35ACS_4413 ++ 58 :: extra)) = some (R35ACA_4413, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999985)) R35ACS_4413 58 R35ACA_4413 R35Ahclosed_4413

def R35ACS_4414 : List Nat := [58]
def R35ACA_4414 : (Unit) := (())
theorem R35Ahclosed_4414 : ((sExpectLitM [58] (999985)) (R35ACS_4414 ++ [123])) = some (R35ACA_4414, [123]) := by rfl
theorem hlift_R35A_4414 : ∀ extra : List Nat, ((sExpectLitM [58] (999985)) (R35ACS_4414 ++ 123 :: extra)) = some (R35ACA_4414, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999985)) R35ACS_4414 123 R35ACA_4414 R35Ahclosed_4414

def R35ACS_4415 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 48, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 50, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4415 : (Unit) := (())
theorem R35Ahclosed_4415 : (cSkipVal 999985 (R35ACS_4415 ++ [44])) = some (R35ACA_4415, [44]) := by rfl
theorem hlift_R35A_4415 : ∀ extra : List Nat, (cSkipVal 999985 (R35ACS_4415 ++ 44 :: extra)) = some (R35ACA_4415, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999985) R35ACS_4415 44 R35ACA_4415 R35Ahclosed_4415

end MirAlloc
