import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_704 : List Nat := []
def R35ACA_704 : (Unit) := (())
theorem R35Ahclosed_704 : (sSkipWsM 999960 (R35ACS_704 ++ [123])) = some (R35ACA_704, [123]) := by rfl
theorem hlift_R35A_704 : ∀ extra : List Nat, (sSkipWsM 999960 (R35ACS_704 ++ 123 :: extra)) = some (R35ACA_704, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999960) R35ACS_704 123 R35ACA_704 R35Ahclosed_704

def R35ACS_705 : List Nat := [123]
def R35ACA_705 : (Unit) := (())
theorem R35Ahclosed_705 : ((sExpectLitM [123] (999959)) (R35ACS_705 ++ [34])) = some (R35ACA_705, [34]) := by rfl
theorem hlift_R35A_705 : ∀ extra : List Nat, ((sExpectLitM [123] (999959)) (R35ACS_705 ++ 34 :: extra)) = some (R35ACA_705, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999959)) R35ACS_705 34 R35ACA_705 R35Ahclosed_705

def R35ACS_706 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_706 : (Unit) := (())
theorem R35Ahclosed_706 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999959)) (R35ACS_706 ++ [58])) = some (R35ACA_706, [58]) := by rfl
theorem hlift_R35A_706 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999959)) (R35ACS_706 ++ 58 :: extra)) = some (R35ACA_706, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999959)) R35ACS_706 58 R35ACA_706 R35Ahclosed_706

def R35ACS_707 : List Nat := [58]
def R35ACA_707 : (Unit) := (())
theorem R35Ahclosed_707 : ((sExpectLitM [58] (999959)) (R35ACS_707 ++ [123])) = some (R35ACA_707, [123]) := by rfl
theorem hlift_R35A_707 : ∀ extra : List Nat, ((sExpectLitM [58] (999959)) (R35ACS_707 ++ 123 :: extra)) = some (R35ACA_707, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999959)) R35ACS_707 123 R35ACA_707 R35Ahclosed_707

def R35ACS_708 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 48, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 52, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_708 : (Unit) := (())
theorem R35Ahclosed_708 : (cSkipVal 999959 (R35ACS_708 ++ [44])) = some (R35ACA_708, [44]) := by rfl
theorem hlift_R35A_708 : ∀ extra : List Nat, (cSkipVal 999959 (R35ACS_708 ++ 44 :: extra)) = some (R35ACA_708, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999959) R35ACS_708 44 R35ACA_708 R35Ahclosed_708

def R35ACS_709 : List Nat := [44]
def R35ACA_709 : (Unit) := (())
theorem R35Ahclosed_709 : ((sExpectLitM [44] (999959)) (R35ACS_709 ++ [34])) = some (R35ACA_709, [34]) := by rfl
theorem hlift_R35A_709 : ∀ extra : List Nat, ((sExpectLitM [44] (999959)) (R35ACS_709 ++ 34 :: extra)) = some (R35ACA_709, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999959)) R35ACS_709 34 R35ACA_709 R35Ahclosed_709

def R35ACS_710 : List Nat := [34, 105, 100, 34]
def R35ACA_710 : (Unit) := (())
theorem R35Ahclosed_710 : ((sExpectLitM [34, 105, 100, 34] (999959)) (R35ACS_710 ++ [58])) = some (R35ACA_710, [58]) := by rfl
theorem hlift_R35A_710 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999959)) (R35ACS_710 ++ 58 :: extra)) = some (R35ACA_710, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999959)) R35ACS_710 58 R35ACA_710 R35Ahclosed_710

def R35ACS_711 : List Nat := [58]
def R35ACA_711 : (Unit) := (())
theorem R35Ahclosed_711 : ((sExpectLitM [58] (999959)) (R35ACS_711 ++ [50])) = some (R35ACA_711, [50]) := by rfl
theorem hlift_R35A_711 : ∀ extra : List Nat, ((sExpectLitM [58] (999959)) (R35ACS_711 ++ 50 :: extra)) = some (R35ACA_711, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999959)) R35ACS_711 50 R35ACA_711 R35Ahclosed_711

def R35ACS_712 : List Nat := [50, 54]
def R35ACA_712 : (Nat) := (26)
theorem R35Ahclosed_712 : (cNat 999959 (R35ACS_712 ++ [44])) = some (R35ACA_712, [44]) := by rfl
theorem hlift_R35A_712 : ∀ extra : List Nat, (cNat 999959 (R35ACS_712 ++ 44 :: extra)) = some (R35ACA_712, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999959) R35ACS_712 44 R35ACA_712 R35Ahclosed_712

def R35ACS_713 : List Nat := [44]
def R35ACA_713 : (Unit) := (())
theorem R35Ahclosed_713 : ((sExpectLitM [44] (999959)) (R35ACS_713 ++ [34])) = some (R35ACA_713, [34]) := by rfl
theorem hlift_R35A_713 : ∀ extra : List Nat, ((sExpectLitM [44] (999959)) (R35ACS_713 ++ 34 :: extra)) = some (R35ACA_713, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999959)) R35ACS_713 34 R35ACA_713 R35Ahclosed_713

def R35ACS_714 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_714 : (Unit) := (())
theorem R35Ahclosed_714 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999959)) (R35ACS_714 ++ [58])) = some (R35ACA_714, [58]) := by rfl
theorem hlift_R35A_714 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999959)) (R35ACS_714 ++ 58 :: extra)) = some (R35ACA_714, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999959)) R35ACS_714 58 R35ACA_714 R35Ahclosed_714

def R35ACS_715 : List Nat := [58]
def R35ACA_715 : (Unit) := (())
theorem R35Ahclosed_715 : ((sExpectLitM [58] (999959)) (R35ACS_715 ++ [91])) = some (R35ACA_715, [91]) := by rfl
theorem hlift_R35A_715 : ∀ extra : List Nat, ((sExpectLitM [58] (999959)) (R35ACS_715 ++ 91 :: extra)) = some (R35ACA_715, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999959)) R35ACS_715 91 R35ACA_715 R35Ahclosed_715

def R35ACS_716 : List Nat := [91]
def R35ACA_716 : (Unit) := (())
theorem R35Ahclosed_716 : ((sExpectLitM [91] (999959)) (R35ACS_716 ++ [123])) = some (R35ACA_716, [123]) := by rfl
theorem hlift_R35A_716 : ∀ extra : List Nat, ((sExpectLitM [91] (999959)) (R35ACS_716 ++ 123 :: extra)) = some (R35ACA_716, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999959)) R35ACS_716 123 R35ACA_716 R35Ahclosed_716

def R35ACS_717 : List Nat := []
def R35ACA_717 : (Unit) := (())
theorem R35Ahclosed_717 : (sSkipWsM 999958 (R35ACS_717 ++ [123])) = some (R35ACA_717, [123]) := by rfl
theorem hlift_R35A_717 : ∀ extra : List Nat, (sSkipWsM 999958 (R35ACS_717 ++ 123 :: extra)) = some (R35ACA_717, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999958) R35ACS_717 123 R35ACA_717 R35Ahclosed_717

def R35ACS_718 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 49, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 49, 44, 34, 99, 111, 108, 34, 58, 49, 54, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 51, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 55, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 55, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 44, 123, 34, 65, 103, 103, 114, 101, 103, 97, 116, 101, 34, 58, 91, 123, 34, 65, 100, 116, 34, 58, 91, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 55, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 44, 48, 44, 110, 117, 108, 108, 93, 125, 44, 91, 93, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_718 : (CStmt) := ((CStmt.mk 133 (CStKind.ckAssign (CPlace.mk 17 []) (CRValue.crAggregate 5 false (some 0 : Option Nat) []))))
theorem R35Ahclosed_718 : (cStmt 999958 (R35ACS_718 ++ [93])) = some (R35ACA_718, [93]) := by rfl
theorem hlift_R35A_718 : ∀ extra : List Nat, (cStmt 999958 (R35ACS_718 ++ 93 :: extra)) = some (R35ACA_718, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999958) R35ACS_718 93 R35ACA_718 R35Ahclosed_718

def R35ACS_719 : List Nat := []
def R35ACA_719 : (Unit) := (())
theorem R35Ahclosed_719 : (sSkipWsM 999958 (R35ACS_719 ++ [93])) = some (R35ACA_719, [93]) := by rfl
theorem hlift_R35A_719 : ∀ extra : List Nat, (sSkipWsM 999958 (R35ACS_719 ++ 93 :: extra)) = some (R35ACA_719, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999958) R35ACS_719 93 R35ACA_719 R35Ahclosed_719

end MirAlloc
