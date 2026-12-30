import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_624 : List Nat := [123]
def R35ACA_624 : (Unit) := (())
theorem R35Ahclosed_624 : ((sExpectLitM [123] (999964)) (R35ACS_624 ++ [34])) = some (R35ACA_624, [34]) := by rfl
theorem hlift_R35A_624 : ∀ extra : List Nat, ((sExpectLitM [123] (999964)) (R35ACS_624 ++ 34 :: extra)) = some (R35ACA_624, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999964)) R35ACS_624 34 R35ACA_624 R35Ahclosed_624

def R35ACS_625 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_625 : (Unit) := (())
theorem R35Ahclosed_625 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999964)) (R35ACS_625 ++ [58])) = some (R35ACA_625, [58]) := by rfl
theorem hlift_R35A_625 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999964)) (R35ACS_625 ++ 58 :: extra)) = some (R35ACA_625, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999964)) R35ACS_625 58 R35ACA_625 R35Ahclosed_625

def R35ACS_626 : List Nat := [58]
def R35ACA_626 : (Unit) := (())
theorem R35Ahclosed_626 : ((sExpectLitM [58] (999964)) (R35ACS_626 ++ [123])) = some (R35ACA_626, [123]) := by rfl
theorem hlift_R35A_626 : ∀ extra : List Nat, ((sExpectLitM [58] (999964)) (R35ACS_626 ++ 123 :: extra)) = some (R35ACA_626, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999964)) R35ACS_626 123 R35ACA_626 R35Ahclosed_626

def R35ACS_627 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 50, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 55, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_627 : (Unit) := (())
theorem R35Ahclosed_627 : (cSkipVal 999964 (R35ACS_627 ++ [44])) = some (R35ACA_627, [44]) := by rfl
theorem hlift_R35A_627 : ∀ extra : List Nat, (cSkipVal 999964 (R35ACS_627 ++ 44 :: extra)) = some (R35ACA_627, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999964) R35ACS_627 44 R35ACA_627 R35Ahclosed_627

def R35ACS_628 : List Nat := [44]
def R35ACA_628 : (Unit) := (())
theorem R35Ahclosed_628 : ((sExpectLitM [44] (999964)) (R35ACS_628 ++ [34])) = some (R35ACA_628, [34]) := by rfl
theorem hlift_R35A_628 : ∀ extra : List Nat, ((sExpectLitM [44] (999964)) (R35ACS_628 ++ 34 :: extra)) = some (R35ACA_628, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999964)) R35ACS_628 34 R35ACA_628 R35Ahclosed_628

def R35ACS_629 : List Nat := [34, 105, 100, 34]
def R35ACA_629 : (Unit) := (())
theorem R35Ahclosed_629 : ((sExpectLitM [34, 105, 100, 34] (999964)) (R35ACS_629 ++ [58])) = some (R35ACA_629, [58]) := by rfl
theorem hlift_R35A_629 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999964)) (R35ACS_629 ++ 58 :: extra)) = some (R35ACA_629, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999964)) R35ACS_629 58 R35ACA_629 R35Ahclosed_629

def R35ACS_630 : List Nat := [58]
def R35ACA_630 : (Unit) := (())
theorem R35Ahclosed_630 : ((sExpectLitM [58] (999964)) (R35ACS_630 ++ [50])) = some (R35ACA_630, [50]) := by rfl
theorem hlift_R35A_630 : ∀ extra : List Nat, ((sExpectLitM [58] (999964)) (R35ACS_630 ++ 50 :: extra)) = some (R35ACA_630, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999964)) R35ACS_630 50 R35ACA_630 R35Ahclosed_630

def R35ACS_631 : List Nat := [50, 51]
def R35ACA_631 : (Nat) := (23)
theorem R35Ahclosed_631 : (cNat 999964 (R35ACS_631 ++ [44])) = some (R35ACA_631, [44]) := by rfl
theorem hlift_R35A_631 : ∀ extra : List Nat, (cNat 999964 (R35ACS_631 ++ 44 :: extra)) = some (R35ACA_631, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999964) R35ACS_631 44 R35ACA_631 R35Ahclosed_631

def R35ACS_632 : List Nat := [44]
def R35ACA_632 : (Unit) := (())
theorem R35Ahclosed_632 : ((sExpectLitM [44] (999964)) (R35ACS_632 ++ [34])) = some (R35ACA_632, [34]) := by rfl
theorem hlift_R35A_632 : ∀ extra : List Nat, ((sExpectLitM [44] (999964)) (R35ACS_632 ++ 34 :: extra)) = some (R35ACA_632, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999964)) R35ACS_632 34 R35ACA_632 R35Ahclosed_632

def R35ACS_633 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_633 : (Unit) := (())
theorem R35Ahclosed_633 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999964)) (R35ACS_633 ++ [58])) = some (R35ACA_633, [58]) := by rfl
theorem hlift_R35A_633 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999964)) (R35ACS_633 ++ 58 :: extra)) = some (R35ACA_633, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999964)) R35ACS_633 58 R35ACA_633 R35Ahclosed_633

def R35ACS_634 : List Nat := [58]
def R35ACA_634 : (Unit) := (())
theorem R35Ahclosed_634 : ((sExpectLitM [58] (999964)) (R35ACS_634 ++ [91])) = some (R35ACA_634, [91]) := by rfl
theorem hlift_R35A_634 : ∀ extra : List Nat, ((sExpectLitM [58] (999964)) (R35ACS_634 ++ 91 :: extra)) = some (R35ACA_634, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999964)) R35ACS_634 91 R35ACA_634 R35Ahclosed_634

def R35ACS_635 : List Nat := [91]
def R35ACA_635 : (Unit) := (())
theorem R35Ahclosed_635 : ((sExpectLitM [91] (999964)) (R35ACS_635 ++ [123])) = some (R35ACA_635, [123]) := by rfl
theorem hlift_R35A_635 : ∀ extra : List Nat, ((sExpectLitM [91] (999964)) (R35ACS_635 ++ 123 :: extra)) = some (R35ACA_635, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999964)) R35ACS_635 123 R35ACA_635 R35Ahclosed_635

def R35ACS_636 : List Nat := []
def R35ACA_636 : (Unit) := (())
theorem R35Ahclosed_636 : (sSkipWsM 999963 (R35ACS_636 ++ [123])) = some (R35ACA_636, [123]) := by rfl
theorem hlift_R35A_636 : ∀ extra : List Nat, (sSkipWsM 999963 (R35ACS_636 ++ 123 :: extra)) = some (R35ACA_636, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999963) R35ACS_636 123 R35ACA_636 R35Ahclosed_636

def R35ACS_637 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 52, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 52, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 50, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_637 : (CStmt) := ((CStmt.mk 124 (CStKind.ckStorageDead 15)))
theorem R35Ahclosed_637 : (cStmt 999963 (R35ACS_637 ++ [44])) = some (R35ACA_637, [44]) := by rfl
theorem hlift_R35A_637 : ∀ extra : List Nat, (cStmt 999963 (R35ACS_637 ++ 44 :: extra)) = some (R35ACA_637, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999963) R35ACS_637 44 R35ACA_637 R35Ahclosed_637

def R35ACS_638 : List Nat := []
def R35ACA_638 : (Unit) := (())
theorem R35Ahclosed_638 : (sSkipWsM 999963 (R35ACS_638 ++ [44])) = some (R35ACA_638, [44]) := by rfl
theorem hlift_R35A_638 : ∀ extra : List Nat, (sSkipWsM 999963 (R35ACS_638 ++ 44 :: extra)) = some (R35ACA_638, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999963) R35ACS_638 44 R35ACA_638 R35Ahclosed_638

def R35ACS_639 : List Nat := []
def R35ACA_639 : (Unit) := (())
theorem R35Ahclosed_639 : (sSkipWsM 999962 (R35ACS_639 ++ [123])) = some (R35ACA_639, [123]) := by rfl
theorem hlift_R35A_639 : ∀ extra : List Nat, (sSkipWsM 999962 (R35ACS_639 ++ 123 :: extra)) = some (R35ACA_639, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999962) R35ACS_639 123 R35ACA_639 R35Ahclosed_639

end MirAlloc
