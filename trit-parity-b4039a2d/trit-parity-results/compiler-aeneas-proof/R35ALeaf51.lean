import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_816 : List Nat := []
def R35ACA_816 : (Unit) := (())
theorem R35Ahclosed_816 : (sSkipWsM 999950 (R35ACS_816 ++ [44])) = some (R35ACA_816, [44]) := by rfl
theorem hlift_R35A_816 : ∀ extra : List Nat, (sSkipWsM 999950 (R35ACS_816 ++ 44 :: extra)) = some (R35ACA_816, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999950) R35ACS_816 44 R35ACA_816 R35Ahclosed_816

def R35ACS_817 : List Nat := []
def R35ACA_817 : (Unit) := (())
theorem R35Ahclosed_817 : (sSkipWsM 999949 (R35ACS_817 ++ [123])) = some (R35ACA_817, [123]) := by rfl
theorem hlift_R35A_817 : ∀ extra : List Nat, (sSkipWsM 999949 (R35ACS_817 ++ 123 :: extra)) = some (R35ACA_817, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999949) R35ACS_817 123 R35ACA_817 R35Ahclosed_817

def R35ACS_818 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 51, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 50, 54, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_818 : (CStmt) := ((CStmt.mk 234 (CStKind.ckStorageLive 26)))
theorem R35Ahclosed_818 : (cStmt 999949 (R35ACS_818 ++ [44])) = some (R35ACA_818, [44]) := by rfl
theorem hlift_R35A_818 : ∀ extra : List Nat, (cStmt 999949 (R35ACS_818 ++ 44 :: extra)) = some (R35ACA_818, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999949) R35ACS_818 44 R35ACA_818 R35Ahclosed_818

def R35ACS_819 : List Nat := []
def R35ACA_819 : (Unit) := (())
theorem R35Ahclosed_819 : (sSkipWsM 999949 (R35ACS_819 ++ [44])) = some (R35ACA_819, [44]) := by rfl
theorem hlift_R35A_819 : ∀ extra : List Nat, (sSkipWsM 999949 (R35ACS_819 ++ 44 :: extra)) = some (R35ACA_819, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999949) R35ACS_819 44 R35ACA_819 R35Ahclosed_819

def R35ACS_820 : List Nat := []
def R35ACA_820 : (Unit) := (())
theorem R35Ahclosed_820 : (sSkipWsM 999948 (R35ACS_820 ++ [123])) = some (R35ACA_820, [123]) := by rfl
theorem hlift_R35A_820 : ∀ extra : List Nat, (sSkipWsM 999948 (R35ACS_820 ++ 123 :: extra)) = some (R35ACA_820, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999948) R35ACS_820 123 R35ACA_820 R35Ahclosed_820

def R35ACS_821 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 51, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 50, 54, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 49, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 44, 123, 34, 85, 115, 101, 34, 58, 91, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 50, 50, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 49, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 125, 44, 34, 89, 101, 115, 34, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_821 : (CStmt) := ((CStmt.mk 235 (CStKind.ckAssign (CPlace.mk 26 []) (CRValue.crUse (COperand.coMove (CPlace.mk 22 []))))))
theorem R35Ahclosed_821 : (cStmt 999948 (R35ACS_821 ++ [44])) = some (R35ACA_821, [44]) := by rfl
theorem hlift_R35A_821 : ∀ extra : List Nat, (cStmt 999948 (R35ACS_821 ++ 44 :: extra)) = some (R35ACA_821, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999948) R35ACS_821 44 R35ACA_821 R35Ahclosed_821

def R35ACS_822 : List Nat := []
def R35ACA_822 : (Unit) := (())
theorem R35Ahclosed_822 : (sSkipWsM 999948 (R35ACS_822 ++ [44])) = some (R35ACA_822, [44]) := by rfl
theorem hlift_R35A_822 : ∀ extra : List Nat, (sSkipWsM 999948 (R35ACS_822 ++ 44 :: extra)) = some (R35ACA_822, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999948) R35ACS_822 44 R35ACA_822 R35Ahclosed_822

def R35ACS_823 : List Nat := []
def R35ACA_823 : (Unit) := (())
theorem R35Ahclosed_823 : (sSkipWsM 999947 (R35ACS_823 ++ [123])) = some (R35ACA_823, [123]) := by rfl
theorem hlift_R35A_823 : ∀ extra : List Nat, (sSkipWsM 999947 (R35ACS_823 ++ 123 :: extra)) = some (R35ACA_823, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999947) R35ACS_823 123 R35ACA_823 R35Ahclosed_823

def R35ACS_824 : List Nat := [123]
def R35ACA_824 : (Unit) := (())
theorem R35Ahclosed_824 : ((sExpectLitM [123] (999946)) (R35ACS_824 ++ [34])) = some (R35ACA_824, [34]) := by rfl
theorem hlift_R35A_824 : ∀ extra : List Nat, ((sExpectLitM [123] (999946)) (R35ACS_824 ++ 34 :: extra)) = some (R35ACA_824, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999946)) R35ACS_824 34 R35ACA_824 R35Ahclosed_824

def R35ACS_825 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_825 : (Unit) := (())
theorem R35Ahclosed_825 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999946)) (R35ACS_825 ++ [58])) = some (R35ACA_825, [58]) := by rfl
theorem hlift_R35A_825 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999946)) (R35ACS_825 ++ 58 :: extra)) = some (R35ACA_825, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999946)) R35ACS_825 58 R35ACA_825 R35Ahclosed_825

def R35ACS_826 : List Nat := [58]
def R35ACA_826 : (Unit) := (())
theorem R35Ahclosed_826 : ((sExpectLitM [58] (999946)) (R35ACS_826 ++ [123])) = some (R35ACA_826, [123]) := by rfl
theorem hlift_R35A_826 : ∀ extra : List Nat, ((sExpectLitM [58] (999946)) (R35ACS_826 ++ 123 :: extra)) = some (R35ACA_826, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999946)) R35ACS_826 123 R35ACA_826 R35Ahclosed_826

def R35ACS_827 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_827 : (Unit) := (())
theorem R35Ahclosed_827 : (cSkipVal 999946 (R35ACS_827 ++ [44])) = some (R35ACA_827, [44]) := by rfl
theorem hlift_R35A_827 : ∀ extra : List Nat, (cSkipVal 999946 (R35ACS_827 ++ 44 :: extra)) = some (R35ACA_827, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999946) R35ACS_827 44 R35ACA_827 R35Ahclosed_827

def R35ACS_828 : List Nat := [44]
def R35ACA_828 : (Unit) := (())
theorem R35Ahclosed_828 : ((sExpectLitM [44] (999946)) (R35ACS_828 ++ [34])) = some (R35ACA_828, [34]) := by rfl
theorem hlift_R35A_828 : ∀ extra : List Nat, ((sExpectLitM [44] (999946)) (R35ACS_828 ++ 34 :: extra)) = some (R35ACA_828, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999946)) R35ACS_828 34 R35ACA_828 R35Ahclosed_828

def R35ACS_829 : List Nat := [34, 105, 100, 34]
def R35ACA_829 : (Unit) := (())
theorem R35Ahclosed_829 : ((sExpectLitM [34, 105, 100, 34] (999946)) (R35ACS_829 ++ [58])) = some (R35ACA_829, [58]) := by rfl
theorem hlift_R35A_829 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999946)) (R35ACS_829 ++ 58 :: extra)) = some (R35ACA_829, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999946)) R35ACS_829 58 R35ACA_829 R35Ahclosed_829

def R35ACS_830 : List Nat := [58]
def R35ACA_830 : (Unit) := (())
theorem R35Ahclosed_830 : ((sExpectLitM [58] (999946)) (R35ACS_830 ++ [55])) = some (R35ACA_830, [55]) := by rfl
theorem hlift_R35A_830 : ∀ extra : List Nat, ((sExpectLitM [58] (999946)) (R35ACS_830 ++ 55 :: extra)) = some (R35ACA_830, 55 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999946)) R35ACS_830 55 R35ACA_830 R35Ahclosed_830

def R35ACS_831 : List Nat := [55, 49, 52]
def R35ACA_831 : (Nat) := (714)
theorem R35Ahclosed_831 : (cNat 999946 (R35ACS_831 ++ [44])) = some (R35ACA_831, [44]) := by rfl
theorem hlift_R35A_831 : ∀ extra : List Nat, (cNat 999946 (R35ACS_831 ++ 44 :: extra)) = some (R35ACA_831, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999946) R35ACS_831 44 R35ACA_831 R35Ahclosed_831

end MirAlloc
