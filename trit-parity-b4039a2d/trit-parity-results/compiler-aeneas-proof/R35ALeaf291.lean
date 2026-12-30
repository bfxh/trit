import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4656 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4656 : (Unit) := (())
theorem R35Ahclosed_4656 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999976)) (R35ACS_4656 ++ [58])) = some (R35ACA_4656, [58]) := by rfl
theorem hlift_R35A_4656 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999976)) (R35ACS_4656 ++ 58 :: extra)) = some (R35ACA_4656, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999976)) R35ACS_4656 58 R35ACA_4656 R35Ahclosed_4656

def R35ACS_4657 : List Nat := [58]
def R35ACA_4657 : (Unit) := (())
theorem R35Ahclosed_4657 : ((sExpectLitM [58] (999976)) (R35ACS_4657 ++ [123])) = some (R35ACA_4657, [123]) := by rfl
theorem hlift_R35A_4657 : ∀ extra : List Nat, ((sExpectLitM [58] (999976)) (R35ACS_4657 ++ 123 :: extra)) = some (R35ACA_4657, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999976)) R35ACS_4657 123 R35ACA_4657 R35Ahclosed_4657

def R35ACS_4658 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 50, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4658 : (Unit) := (())
theorem R35Ahclosed_4658 : (cSkipVal 999976 (R35ACS_4658 ++ [44])) = some (R35ACA_4658, [44]) := by rfl
theorem hlift_R35A_4658 : ∀ extra : List Nat, (cSkipVal 999976 (R35ACS_4658 ++ 44 :: extra)) = some (R35ACA_4658, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999976) R35ACS_4658 44 R35ACA_4658 R35Ahclosed_4658

def R35ACS_4659 : List Nat := [44]
def R35ACA_4659 : (Unit) := (())
theorem R35Ahclosed_4659 : ((sExpectLitM [44] (999976)) (R35ACS_4659 ++ [34])) = some (R35ACA_4659, [34]) := by rfl
theorem hlift_R35A_4659 : ∀ extra : List Nat, ((sExpectLitM [44] (999976)) (R35ACS_4659 ++ 34 :: extra)) = some (R35ACA_4659, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999976)) R35ACS_4659 34 R35ACA_4659 R35Ahclosed_4659

def R35ACS_4660 : List Nat := [34, 105, 100, 34]
def R35ACA_4660 : (Unit) := (())
theorem R35Ahclosed_4660 : ((sExpectLitM [34, 105, 100, 34] (999976)) (R35ACS_4660 ++ [58])) = some (R35ACA_4660, [58]) := by rfl
theorem hlift_R35A_4660 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999976)) (R35ACS_4660 ++ 58 :: extra)) = some (R35ACA_4660, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999976)) R35ACS_4660 58 R35ACA_4660 R35Ahclosed_4660

def R35ACS_4661 : List Nat := [58]
def R35ACA_4661 : (Unit) := (())
theorem R35Ahclosed_4661 : ((sExpectLitM [58] (999976)) (R35ACS_4661 ++ [51])) = some (R35ACA_4661, [51]) := by rfl
theorem hlift_R35A_4661 : ∀ extra : List Nat, ((sExpectLitM [58] (999976)) (R35ACS_4661 ++ 51 :: extra)) = some (R35ACA_4661, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999976)) R35ACS_4661 51 R35ACA_4661 R35Ahclosed_4661

def R35ACS_4662 : List Nat := [51, 55, 48]
def R35ACA_4662 : (Nat) := (370)
theorem R35Ahclosed_4662 : (cNat 999976 (R35ACS_4662 ++ [44])) = some (R35ACA_4662, [44]) := by rfl
theorem hlift_R35A_4662 : ∀ extra : List Nat, (cNat 999976 (R35ACS_4662 ++ 44 :: extra)) = some (R35ACA_4662, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999976) R35ACS_4662 44 R35ACA_4662 R35Ahclosed_4662

def R35ACS_4663 : List Nat := [44]
def R35ACA_4663 : (Unit) := (())
theorem R35Ahclosed_4663 : ((sExpectLitM [44] (999976)) (R35ACS_4663 ++ [34])) = some (R35ACA_4663, [34]) := by rfl
theorem hlift_R35A_4663 : ∀ extra : List Nat, ((sExpectLitM [44] (999976)) (R35ACS_4663 ++ 34 :: extra)) = some (R35ACA_4663, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999976)) R35ACS_4663 34 R35ACA_4663 R35Ahclosed_4663

def R35ACS_4664 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_4664 : (Unit) := (())
theorem R35Ahclosed_4664 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999976)) (R35ACS_4664 ++ [58])) = some (R35ACA_4664, [58]) := by rfl
theorem hlift_R35A_4664 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999976)) (R35ACS_4664 ++ 58 :: extra)) = some (R35ACA_4664, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999976)) R35ACS_4664 58 R35ACA_4664 R35Ahclosed_4664

def R35ACS_4665 : List Nat := [58]
def R35ACA_4665 : (Unit) := (())
theorem R35Ahclosed_4665 : ((sExpectLitM [58] (999976)) (R35ACS_4665 ++ [91])) = some (R35ACA_4665, [91]) := by rfl
theorem hlift_R35A_4665 : ∀ extra : List Nat, ((sExpectLitM [58] (999976)) (R35ACS_4665 ++ 91 :: extra)) = some (R35ACA_4665, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999976)) R35ACS_4665 91 R35ACA_4665 R35Ahclosed_4665

def R35ACS_4666 : List Nat := [91]
def R35ACA_4666 : (Unit) := (())
theorem R35Ahclosed_4666 : ((sExpectLitM [91] (999976)) (R35ACS_4666 ++ [123])) = some (R35ACA_4666, [123]) := by rfl
theorem hlift_R35A_4666 : ∀ extra : List Nat, ((sExpectLitM [91] (999976)) (R35ACS_4666 ++ 123 :: extra)) = some (R35ACA_4666, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999976)) R35ACS_4666 123 R35ACA_4666 R35Ahclosed_4666

def R35ACS_4667 : List Nat := []
def R35ACA_4667 : (Unit) := (())
theorem R35Ahclosed_4667 : (sSkipWsM 999975 (R35ACS_4667 ++ [123])) = some (R35ACA_4667, [123]) := by rfl
theorem hlift_R35A_4667 : ∀ extra : List Nat, (sSkipWsM 999975 (R35ACS_4667 ++ 123 :: extra)) = some (R35ACA_4667, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999975) R35ACS_4667 123 R35ACA_4667 R35Ahclosed_4667

def R35ACS_4668 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 57, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 57, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4668 : (CStmt) := ((CStmt.mk 1897 (CStKind.ckStorageDead 9)))
theorem R35Ahclosed_4668 : (cStmt 999975 (R35ACS_4668 ++ [44])) = some (R35ACA_4668, [44]) := by rfl
theorem hlift_R35A_4668 : ∀ extra : List Nat, (cStmt 999975 (R35ACS_4668 ++ 44 :: extra)) = some (R35ACA_4668, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999975) R35ACS_4668 44 R35ACA_4668 R35Ahclosed_4668

def R35ACS_4669 : List Nat := []
def R35ACA_4669 : (Unit) := (())
theorem R35Ahclosed_4669 : (sSkipWsM 999975 (R35ACS_4669 ++ [44])) = some (R35ACA_4669, [44]) := by rfl
theorem hlift_R35A_4669 : ∀ extra : List Nat, (sSkipWsM 999975 (R35ACS_4669 ++ 44 :: extra)) = some (R35ACA_4669, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999975) R35ACS_4669 44 R35ACA_4669 R35Ahclosed_4669

def R35ACS_4670 : List Nat := []
def R35ACA_4670 : (Unit) := (())
theorem R35Ahclosed_4670 : (sSkipWsM 999974 (R35ACS_4670 ++ [123])) = some (R35ACA_4670, [123]) := by rfl
theorem hlift_R35A_4670 : ∀ extra : List Nat, (sSkipWsM 999974 (R35ACS_4670 ++ 123 :: extra)) = some (R35ACA_4670, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999974) R35ACS_4670 123 R35ACA_4670 R35Ahclosed_4670

def R35ACS_4671 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 56, 57, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4671 : (CStmt) := ((CStmt.mk 1898 (CStKind.ckStorageDead 7)))
theorem R35Ahclosed_4671 : (cStmt 999974 (R35ACS_4671 ++ [44])) = some (R35ACA_4671, [44]) := by rfl
theorem hlift_R35A_4671 : ∀ extra : List Nat, (cStmt 999974 (R35ACS_4671 ++ 44 :: extra)) = some (R35ACA_4671, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999974) R35ACS_4671 44 R35ACA_4671 R35Ahclosed_4671

end MirAlloc
