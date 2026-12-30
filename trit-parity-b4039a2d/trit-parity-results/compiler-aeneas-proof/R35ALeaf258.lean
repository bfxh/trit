import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4128 : List Nat := []
def R35ACA_4128 : (Unit) := (())
theorem R35Ahclosed_4128 : (sSkipWsM 999992 (R35ACS_4128 ++ [44])) = some (R35ACA_4128, [44]) := by rfl
theorem hlift_R35A_4128 : ∀ extra : List Nat, (sSkipWsM 999992 (R35ACS_4128 ++ 44 :: extra)) = some (R35ACA_4128, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999992) R35ACS_4128 44 R35ACA_4128 R35Ahclosed_4128

def R35ACS_4129 : List Nat := []
def R35ACA_4129 : (Unit) := (())
theorem R35Ahclosed_4129 : (sSkipWsM 999991 (R35ACS_4129 ++ [123])) = some (R35ACA_4129, [123]) := by rfl
theorem hlift_R35A_4129 : ∀ extra : List Nat, (sSkipWsM 999991 (R35ACS_4129 ++ 123 :: extra)) = some (R35ACA_4129, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999991) R35ACS_4129 123 R35ACA_4129 R35Ahclosed_4129

def R35ACS_4130 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 49, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 51, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 57, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 51, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 44, 123, 34, 66, 105, 110, 97, 114, 121, 79, 112, 34, 58, 91, 34, 69, 113, 34, 44, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 52, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 53, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4130 : (CStmt) := ((CStmt.mk 1790 (CStKind.ckAssign (CPlace.mk 3 []) (CRValue.crBinary CBOp.cbEq (COperand.coMove (CPlace.mk 4 [])) (COperand.coMove (CPlace.mk 5 []))))))
theorem R35Ahclosed_4130 : (cStmt 999991 (R35ACS_4130 ++ [44])) = some (R35ACA_4130, [44]) := by rfl
theorem hlift_R35A_4130 : ∀ extra : List Nat, (cStmt 999991 (R35ACS_4130 ++ 44 :: extra)) = some (R35ACA_4130, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999991) R35ACS_4130 44 R35ACA_4130 R35Ahclosed_4130

def R35ACS_4131 : List Nat := []
def R35ACA_4131 : (Unit) := (())
theorem R35Ahclosed_4131 : (sSkipWsM 999991 (R35ACS_4131 ++ [44])) = some (R35ACA_4131, [44]) := by rfl
theorem hlift_R35A_4131 : ∀ extra : List Nat, (sSkipWsM 999991 (R35ACS_4131 ++ 44 :: extra)) = some (R35ACA_4131, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999991) R35ACS_4131 44 R35ACA_4131 R35Ahclosed_4131

def R35ACS_4132 : List Nat := []
def R35ACA_4132 : (Unit) := (())
theorem R35Ahclosed_4132 : (sSkipWsM 999990 (R35ACS_4132 ++ [123])) = some (R35ACA_4132, [123]) := by rfl
theorem hlift_R35A_4132 : ∀ extra : List Nat, (sSkipWsM 999990 (R35ACS_4132 ++ 123 :: extra)) = some (R35ACA_4132, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999990) R35ACS_4132 123 R35ACA_4132 R35Ahclosed_4132

def R35ACS_4133 : List Nat := [123]
def R35ACA_4133 : (Unit) := (())
theorem R35Ahclosed_4133 : ((sExpectLitM [123] (999989)) (R35ACS_4133 ++ [34])) = some (R35ACA_4133, [34]) := by rfl
theorem hlift_R35A_4133 : ∀ extra : List Nat, ((sExpectLitM [123] (999989)) (R35ACS_4133 ++ 34 :: extra)) = some (R35ACA_4133, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999989)) R35ACS_4133 34 R35ACA_4133 R35Ahclosed_4133

def R35ACS_4134 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4134 : (Unit) := (())
theorem R35Ahclosed_4134 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999989)) (R35ACS_4134 ++ [58])) = some (R35ACA_4134, [58]) := by rfl
theorem hlift_R35A_4134 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999989)) (R35ACS_4134 ++ 58 :: extra)) = some (R35ACA_4134, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999989)) R35ACS_4134 58 R35ACA_4134 R35Ahclosed_4134

def R35ACS_4135 : List Nat := [58]
def R35ACA_4135 : (Unit) := (())
theorem R35Ahclosed_4135 : ((sExpectLitM [58] (999989)) (R35ACS_4135 ++ [123])) = some (R35ACA_4135, [123]) := by rfl
theorem hlift_R35A_4135 : ∀ extra : List Nat, ((sExpectLitM [58] (999989)) (R35ACS_4135 ++ 123 :: extra)) = some (R35ACA_4135, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999989)) R35ACS_4135 123 R35ACA_4135 R35Ahclosed_4135

def R35ACS_4136 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 54, 44, 34, 99, 111, 108, 34, 58, 49, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 50, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4136 : (Unit) := (())
theorem R35Ahclosed_4136 : (cSkipVal 999989 (R35ACS_4136 ++ [44])) = some (R35ACA_4136, [44]) := by rfl
theorem hlift_R35A_4136 : ∀ extra : List Nat, (cSkipVal 999989 (R35ACS_4136 ++ 44 :: extra)) = some (R35ACA_4136, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999989) R35ACS_4136 44 R35ACA_4136 R35Ahclosed_4136

def R35ACS_4137 : List Nat := [44]
def R35ACA_4137 : (Unit) := (())
theorem R35Ahclosed_4137 : ((sExpectLitM [44] (999989)) (R35ACS_4137 ++ [34])) = some (R35ACA_4137, [34]) := by rfl
theorem hlift_R35A_4137 : ∀ extra : List Nat, ((sExpectLitM [44] (999989)) (R35ACS_4137 ++ 34 :: extra)) = some (R35ACA_4137, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999989)) R35ACS_4137 34 R35ACA_4137 R35Ahclosed_4137

def R35ACS_4138 : List Nat := [34, 105, 100, 34]
def R35ACA_4138 : (Unit) := (())
theorem R35Ahclosed_4138 : ((sExpectLitM [34, 105, 100, 34] (999989)) (R35ACS_4138 ++ [58])) = some (R35ACA_4138, [58]) := by rfl
theorem hlift_R35A_4138 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999989)) (R35ACS_4138 ++ 58 :: extra)) = some (R35ACA_4138, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999989)) R35ACS_4138 58 R35ACA_4138 R35Ahclosed_4138

def R35ACS_4139 : List Nat := [58]
def R35ACA_4139 : (Unit) := (())
theorem R35Ahclosed_4139 : ((sExpectLitM [58] (999989)) (R35ACS_4139 ++ [49])) = some (R35ACA_4139, [49]) := by rfl
theorem hlift_R35A_4139 : ∀ extra : List Nat, ((sExpectLitM [58] (999989)) (R35ACS_4139 ++ 49 :: extra)) = some (R35ACA_4139, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999989)) R35ACS_4139 49 R35ACA_4139 R35Ahclosed_4139

def R35ACS_4140 : List Nat := [49, 56, 48, 56]
def R35ACA_4140 : (Nat) := (1808)
theorem R35Ahclosed_4140 : (cNat 999989 (R35ACS_4140 ++ [44])) = some (R35ACA_4140, [44]) := by rfl
theorem hlift_R35A_4140 : ∀ extra : List Nat, (cNat 999989 (R35ACS_4140 ++ 44 :: extra)) = some (R35ACA_4140, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999989) R35ACS_4140 44 R35ACA_4140 R35Ahclosed_4140

def R35ACS_4141 : List Nat := [44]
def R35ACA_4141 : (Unit) := (())
theorem R35Ahclosed_4141 : ((sExpectLitM [44] (999989)) (R35ACS_4141 ++ [34])) = some (R35ACA_4141, [34]) := by rfl
theorem hlift_R35A_4141 : ∀ extra : List Nat, ((sExpectLitM [44] (999989)) (R35ACS_4141 ++ 34 :: extra)) = some (R35ACA_4141, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999989)) R35ACS_4141 34 R35ACA_4141 R35Ahclosed_4141

def R35ACS_4142 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_4142 : (Unit) := (())
theorem R35Ahclosed_4142 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999989)) (R35ACS_4142 ++ [58])) = some (R35ACA_4142, [58]) := by rfl
theorem hlift_R35A_4142 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999989)) (R35ACS_4142 ++ 58 :: extra)) = some (R35ACA_4142, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999989)) R35ACS_4142 58 R35ACA_4142 R35Ahclosed_4142

def R35ACS_4143 : List Nat := [58]
def R35ACA_4143 : (Unit) := (())
theorem R35Ahclosed_4143 : ((sExpectLitM [58] (999989)) (R35ACS_4143 ++ [123])) = some (R35ACA_4143, [123]) := by rfl
theorem hlift_R35A_4143 : ∀ extra : List Nat, ((sExpectLitM [58] (999989)) (R35ACS_4143 ++ 123 :: extra)) = some (R35ACA_4143, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999989)) R35ACS_4143 123 R35ACA_4143 R35Ahclosed_4143

end MirAlloc
