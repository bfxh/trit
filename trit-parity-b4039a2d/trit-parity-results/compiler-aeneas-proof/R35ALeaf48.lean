import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_768 : List Nat := [125]
def R35ACA_768 : (Unit) := (())
theorem R35Ahclosed_768 : ((sExpectLitM [125] (999958)) (R35ACS_768 ++ [93])) = some (R35ACA_768, [93]) := by rfl
theorem hlift_R35A_768 : ∀ extra : List Nat, ((sExpectLitM [125] (999958)) (R35ACS_768 ++ 93 :: extra)) = some (R35ACA_768, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999958)) R35ACS_768 93 R35ACA_768 R35Ahclosed_768

def R35ACS_769 : List Nat := []
def R35ACA_769 : (Unit) := (())
theorem R35Ahclosed_769 : (sSkipWsM 999959 (R35ACS_769 ++ [93])) = some (R35ACA_769, [93]) := by rfl
theorem hlift_R35A_769 : ∀ extra : List Nat, (sSkipWsM 999959 (R35ACS_769 ++ 93 :: extra)) = some (R35ACA_769, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999959) R35ACS_769 93 R35ACA_769 R35Ahclosed_769

def R35ACS_770 : List Nat := [125]
def R35ACA_770 : (Unit) := (())
theorem R35Ahclosed_770 : ((sExpectLitM [125] (999961)) (R35ACS_770 ++ [125])) = some (R35ACA_770, [125]) := by rfl
theorem hlift_R35A_770 : ∀ extra : List Nat, ((sExpectLitM [125] (999961)) (R35ACS_770 ++ 125 :: extra)) = some (R35ACA_770, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999961)) R35ACS_770 125 R35ACA_770 R35Ahclosed_770

def R35ACS_771 : List Nat := [125]
def R35ACA_771 : (Unit) := (())
theorem R35Ahclosed_771 : ((sExpectLitM [125] (999961)) (R35ACS_771 ++ [44])) = some (R35ACA_771, [44]) := by rfl
theorem hlift_R35A_771 : ∀ extra : List Nat, ((sExpectLitM [125] (999961)) (R35ACS_771 ++ 44 :: extra)) = some (R35ACA_771, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999961)) R35ACS_771 44 R35ACA_771 R35Ahclosed_771

def R35ACS_772 : List Nat := [44]
def R35ACA_772 : (Unit) := (())
theorem R35Ahclosed_772 : ((sExpectLitM [44] (999962)) (R35ACS_772 ++ [34])) = some (R35ACA_772, [34]) := by rfl
theorem hlift_R35A_772 : ∀ extra : List Nat, ((sExpectLitM [44] (999962)) (R35ACS_772 ++ 34 :: extra)) = some (R35ACA_772, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999962)) R35ACS_772 34 R35ACA_772 R35Ahclosed_772

def R35ACS_773 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_773 : (Unit) := (())
theorem R35Ahclosed_773 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999962)) (R35ACS_773 ++ [58])) = some (R35ACA_773, [58]) := by rfl
theorem hlift_R35A_773 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999962)) (R35ACS_773 ++ 58 :: extra)) = some (R35ACA_773, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999962)) R35ACS_773 58 R35ACA_773 R35Ahclosed_773

def R35ACS_774 : List Nat := [58]
def R35ACA_774 : (Unit) := (())
theorem R35Ahclosed_774 : ((sExpectLitM [58] (999962)) (R35ACS_774 ++ [91])) = some (R35ACA_774, [91]) := by rfl
theorem hlift_R35A_774 : ∀ extra : List Nat, ((sExpectLitM [58] (999962)) (R35ACS_774 ++ 91 :: extra)) = some (R35ACA_774, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999962)) R35ACS_774 91 R35ACA_774 R35Ahclosed_774

def R35ACS_775 : List Nat := [91, 93]
def R35ACA_775 : (Unit) := (())
theorem R35Ahclosed_775 : (cSkipVal 999962 (R35ACS_775 ++ [125])) = some (R35ACA_775, [125]) := by rfl
theorem hlift_R35A_775 : ∀ extra : List Nat, (cSkipVal 999962 (R35ACS_775 ++ 125 :: extra)) = some (R35ACA_775, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999962) R35ACS_775 125 R35ACA_775 R35Ahclosed_775

def R35ACS_776 : List Nat := [125]
def R35ACA_776 : (Unit) := (())
theorem R35Ahclosed_776 : ((sExpectLitM [125] (999962)) (R35ACS_776 ++ [44])) = some (R35ACA_776, [44]) := by rfl
theorem hlift_R35A_776 : ∀ extra : List Nat, ((sExpectLitM [125] (999962)) (R35ACS_776 ++ 44 :: extra)) = some (R35ACA_776, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999962)) R35ACS_776 44 R35ACA_776 R35Ahclosed_776

def R35ACS_777 : List Nat := []
def R35ACA_777 : (Unit) := (())
theorem R35Ahclosed_777 : (sSkipWsM 999963 (R35ACS_777 ++ [44])) = some (R35ACA_777, [44]) := by rfl
theorem hlift_R35A_777 : ∀ extra : List Nat, (sSkipWsM 999963 (R35ACS_777 ++ 44 :: extra)) = some (R35ACA_777, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999963) R35ACS_777 44 R35ACA_777 R35Ahclosed_777

def R35ACS_778 : List Nat := []
def R35ACA_778 : (Unit) := (())
theorem R35Ahclosed_778 : (sSkipWsM 999962 (R35ACS_778 ++ [123])) = some (R35ACA_778, [123]) := by rfl
theorem hlift_R35A_778 : ∀ extra : List Nat, (sSkipWsM 999962 (R35ACS_778 ++ 123 :: extra)) = some (R35ACA_778, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999962) R35ACS_778 123 R35ACA_778 R35Ahclosed_778

def R35ACS_779 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 52, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 52, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 56, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_779 : (CStmt) := ((CStmt.mk 178 (CStKind.ckStorageDead 18)))
theorem R35Ahclosed_779 : (cStmt 999962 (R35ACS_779 ++ [44])) = some (R35ACA_779, [44]) := by rfl
theorem hlift_R35A_779 : ∀ extra : List Nat, (cStmt 999962 (R35ACS_779 ++ 44 :: extra)) = some (R35ACA_779, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999962) R35ACS_779 44 R35ACA_779 R35Ahclosed_779

def R35ACS_780 : List Nat := []
def R35ACA_780 : (Unit) := (())
theorem R35Ahclosed_780 : (sSkipWsM 999962 (R35ACS_780 ++ [44])) = some (R35ACA_780, [44]) := by rfl
theorem hlift_R35A_780 : ∀ extra : List Nat, (sSkipWsM 999962 (R35ACS_780 ++ 44 :: extra)) = some (R35ACA_780, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999962) R35ACS_780 44 R35ACA_780 R35Ahclosed_780

def R35ACS_781 : List Nat := []
def R35ACA_781 : (Unit) := (())
theorem R35Ahclosed_781 : (sSkipWsM 999961 (R35ACS_781 ++ [123])) = some (R35ACA_781, [123]) := by rfl
theorem hlift_R35A_781 : ∀ extra : List Nat, (sSkipWsM 999961 (R35ACS_781 ++ 123 :: extra)) = some (R35ACA_781, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999961) R35ACS_781 123 R35ACA_781 R35Ahclosed_781

def R35ACS_782 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 48, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 48, 44, 34, 99, 111, 108, 34, 58, 50, 56, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 55, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 114, 114, 111, 119, 99, 107, 34, 58, 123, 34, 70, 97, 107, 101, 82, 101, 97, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 55, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 55, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 125, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_782 : (CStmt) := ((CStmt.mk 179 CStKind.ckBorrowck))
theorem R35Ahclosed_782 : (cStmt 999961 (R35ACS_782 ++ [44])) = some (R35ACA_782, [44]) := by rfl
theorem hlift_R35A_782 : ∀ extra : List Nat, (cStmt 999961 (R35ACS_782 ++ 44 :: extra)) = some (R35ACA_782, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999961) R35ACS_782 44 R35ACA_782 R35Ahclosed_782

def R35ACS_783 : List Nat := []
def R35ACA_783 : (Unit) := (())
theorem R35Ahclosed_783 : (sSkipWsM 999961 (R35ACS_783 ++ [44])) = some (R35ACA_783, [44]) := by rfl
theorem hlift_R35A_783 : ∀ extra : List Nat, (sSkipWsM 999961 (R35ACS_783 ++ 44 :: extra)) = some (R35ACA_783, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999961) R35ACS_783 44 R35ACA_783 R35Ahclosed_783

end MirAlloc
