import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4352 : List Nat := []
def R35ACA_4352 : (Unit) := (())
theorem R35Ahclosed_4352 : (sSkipWsM 999992 (R35ACS_4352 ++ [123])) = some (R35ACA_4352, [123]) := by rfl
theorem hlift_R35A_4352 : ∀ extra : List Nat, (sSkipWsM 999992 (R35ACS_4352 ++ 123 :: extra)) = some (R35ACA_4352, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999992) R35ACS_4352 123 R35ACA_4352 R35Ahclosed_4352

def R35ACS_4353 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 56, 44, 34, 99, 111, 108, 34, 58, 49, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 56, 44, 34, 99, 111, 108, 34, 58, 49, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 50, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 50, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 44, 123, 34, 66, 105, 110, 97, 114, 121, 79, 112, 34, 58, 91, 123, 34, 82, 101, 109, 34, 58, 34, 80, 97, 110, 105, 99, 34, 125, 44, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 51, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 123, 34, 67, 111, 110, 115, 116, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 91, 34, 85, 115, 105, 122, 101, 34, 44, 34, 54, 52, 34, 93, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 125, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4353 : (CStmt) := ((CStmt.mk 1828 (CStKind.ckAssign (CPlace.mk 2 []) (CRValue.crBinary CBOp.cbRem (COperand.coMove (CPlace.mk 3 [])) (COperand.coConst (CConstVal.cIntC 64))))))
theorem R35Ahclosed_4353 : (cStmt 999992 (R35ACS_4353 ++ [44])) = some (R35ACA_4353, [44]) := by rfl
theorem hlift_R35A_4353 : ∀ extra : List Nat, (cStmt 999992 (R35ACS_4353 ++ 44 :: extra)) = some (R35ACA_4353, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999992) R35ACS_4353 44 R35ACA_4353 R35Ahclosed_4353

def R35ACS_4354 : List Nat := []
def R35ACA_4354 : (Unit) := (())
theorem R35Ahclosed_4354 : (sSkipWsM 999992 (R35ACS_4354 ++ [44])) = some (R35ACA_4354, [44]) := by rfl
theorem hlift_R35A_4354 : ∀ extra : List Nat, (sSkipWsM 999992 (R35ACS_4354 ++ 44 :: extra)) = some (R35ACA_4354, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999992) R35ACS_4354 44 R35ACA_4354 R35Ahclosed_4354

def R35ACS_4355 : List Nat := []
def R35ACA_4355 : (Unit) := (())
theorem R35Ahclosed_4355 : (sSkipWsM 999991 (R35ACS_4355 ++ [123])) = some (R35ACA_4355, [123]) := by rfl
theorem hlift_R35A_4355 : ∀ extra : List Nat, (sSkipWsM 999991 (R35ACS_4355 ++ 123 :: extra)) = some (R35ACA_4355, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999991) R35ACS_4355 123 R35ACA_4355 R35Ahclosed_4355

def R35ACS_4356 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 56, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 56, 44, 34, 99, 111, 108, 34, 58, 49, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 50, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4356 : (CStmt) := ((CStmt.mk 1829 (CStKind.ckStorageDead 3)))
theorem R35Ahclosed_4356 : (cStmt 999991 (R35ACS_4356 ++ [44])) = some (R35ACA_4356, [44]) := by rfl
theorem hlift_R35A_4356 : ∀ extra : List Nat, (cStmt 999991 (R35ACS_4356 ++ 44 :: extra)) = some (R35ACA_4356, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999991) R35ACS_4356 44 R35ACA_4356 R35Ahclosed_4356

def R35ACS_4357 : List Nat := []
def R35ACA_4357 : (Unit) := (())
theorem R35Ahclosed_4357 : (sSkipWsM 999991 (R35ACS_4357 ++ [44])) = some (R35ACA_4357, [44]) := by rfl
theorem hlift_R35A_4357 : ∀ extra : List Nat, (sSkipWsM 999991 (R35ACS_4357 ++ 44 :: extra)) = some (R35ACA_4357, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999991) R35ACS_4357 44 R35ACA_4357 R35Ahclosed_4357

def R35ACS_4358 : List Nat := []
def R35ACA_4358 : (Unit) := (())
theorem R35Ahclosed_4358 : (sSkipWsM 999990 (R35ACS_4358 ++ [123])) = some (R35ACA_4358, [123]) := by rfl
theorem hlift_R35A_4358 : ∀ extra : List Nat, (sSkipWsM 999990 (R35ACS_4358 ++ 123 :: extra)) = some (R35ACA_4358, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999990) R35ACS_4358 123 R35ACA_4358 R35Ahclosed_4358

def R35ACS_4359 : List Nat := [123]
def R35ACA_4359 : (Unit) := (())
theorem R35Ahclosed_4359 : ((sExpectLitM [123] (999989)) (R35ACS_4359 ++ [34])) = some (R35ACA_4359, [34]) := by rfl
theorem hlift_R35A_4359 : ∀ extra : List Nat, ((sExpectLitM [123] (999989)) (R35ACS_4359 ++ 34 :: extra)) = some (R35ACA_4359, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999989)) R35ACS_4359 34 R35ACA_4359 R35Ahclosed_4359

def R35ACS_4360 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4360 : (Unit) := (())
theorem R35Ahclosed_4360 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999989)) (R35ACS_4360 ++ [58])) = some (R35ACA_4360, [58]) := by rfl
theorem hlift_R35A_4360 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999989)) (R35ACS_4360 ++ 58 :: extra)) = some (R35ACA_4360, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999989)) R35ACS_4360 58 R35ACA_4360 R35Ahclosed_4360

def R35ACS_4361 : List Nat := [58]
def R35ACA_4361 : (Unit) := (())
theorem R35Ahclosed_4361 : ((sExpectLitM [58] (999989)) (R35ACS_4361 ++ [123])) = some (R35ACA_4361, [123]) := by rfl
theorem hlift_R35A_4361 : ∀ extra : List Nat, ((sExpectLitM [58] (999989)) (R35ACS_4361 ++ 123 :: extra)) = some (R35ACA_4361, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999989)) R35ACS_4361 123 R35ACA_4361 R35Ahclosed_4361

def R35ACS_4362 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 56, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 50, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4362 : (Unit) := (())
theorem R35Ahclosed_4362 : (cSkipVal 999989 (R35ACS_4362 ++ [44])) = some (R35ACA_4362, [44]) := by rfl
theorem hlift_R35A_4362 : ∀ extra : List Nat, (cSkipVal 999989 (R35ACS_4362 ++ 44 :: extra)) = some (R35ACA_4362, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999989) R35ACS_4362 44 R35ACA_4362 R35Ahclosed_4362

def R35ACS_4363 : List Nat := [44]
def R35ACA_4363 : (Unit) := (())
theorem R35Ahclosed_4363 : ((sExpectLitM [44] (999989)) (R35ACS_4363 ++ [34])) = some (R35ACA_4363, [34]) := by rfl
theorem hlift_R35A_4363 : ∀ extra : List Nat, ((sExpectLitM [44] (999989)) (R35ACS_4363 ++ 34 :: extra)) = some (R35ACA_4363, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999989)) R35ACS_4363 34 R35ACA_4363 R35Ahclosed_4363

def R35ACS_4364 : List Nat := [34, 105, 100, 34]
def R35ACA_4364 : (Unit) := (())
theorem R35Ahclosed_4364 : ((sExpectLitM [34, 105, 100, 34] (999989)) (R35ACS_4364 ++ [58])) = some (R35ACA_4364, [58]) := by rfl
theorem hlift_R35A_4364 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999989)) (R35ACS_4364 ++ 58 :: extra)) = some (R35ACA_4364, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999989)) R35ACS_4364 58 R35ACA_4364 R35Ahclosed_4364

def R35ACS_4365 : List Nat := [58]
def R35ACA_4365 : (Unit) := (())
theorem R35Ahclosed_4365 : ((sExpectLitM [58] (999989)) (R35ACS_4365 ++ [49])) = some (R35ACA_4365, [49]) := by rfl
theorem hlift_R35A_4365 : ∀ extra : List Nat, ((sExpectLitM [58] (999989)) (R35ACS_4365 ++ 49 :: extra)) = some (R35ACA_4365, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999989)) R35ACS_4365 49 R35ACA_4365 R35Ahclosed_4365

def R35ACS_4366 : List Nat := [49, 56, 53, 49]
def R35ACA_4366 : (Nat) := (1851)
theorem R35Ahclosed_4366 : (cNat 999989 (R35ACS_4366 ++ [44])) = some (R35ACA_4366, [44]) := by rfl
theorem hlift_R35A_4366 : ∀ extra : List Nat, (cNat 999989 (R35ACS_4366 ++ 44 :: extra)) = some (R35ACA_4366, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999989) R35ACS_4366 44 R35ACA_4366 R35Ahclosed_4366

def R35ACS_4367 : List Nat := [44]
def R35ACA_4367 : (Unit) := (())
theorem R35Ahclosed_4367 : ((sExpectLitM [44] (999989)) (R35ACS_4367 ++ [34])) = some (R35ACA_4367, [34]) := by rfl
theorem hlift_R35A_4367 : ∀ extra : List Nat, ((sExpectLitM [44] (999989)) (R35ACS_4367 ++ 34 :: extra)) = some (R35ACA_4367, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999989)) R35ACS_4367 34 R35ACA_4367 R35Ahclosed_4367

end MirAlloc
