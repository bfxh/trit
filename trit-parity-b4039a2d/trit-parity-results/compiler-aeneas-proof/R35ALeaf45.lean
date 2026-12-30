import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_720 : List Nat := [125]
def R35ACA_720 : (Unit) := (())
theorem R35Ahclosed_720 : ((sExpectLitM [125] (999959)) (R35ACS_720 ++ [44])) = some (R35ACA_720, [44]) := by rfl
theorem hlift_R35A_720 : ∀ extra : List Nat, ((sExpectLitM [125] (999959)) (R35ACS_720 ++ 44 :: extra)) = some (R35ACA_720, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999959)) R35ACS_720 44 R35ACA_720 R35Ahclosed_720

def R35ACS_721 : List Nat := []
def R35ACA_721 : (Unit) := (())
theorem R35Ahclosed_721 : (sSkipWsM 999960 (R35ACS_721 ++ [44])) = some (R35ACA_721, [44]) := by rfl
theorem hlift_R35A_721 : ∀ extra : List Nat, (sSkipWsM 999960 (R35ACS_721 ++ 44 :: extra)) = some (R35ACA_721, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999960) R35ACS_721 44 R35ACA_721 R35Ahclosed_721

def R35ACS_722 : List Nat := []
def R35ACA_722 : (Unit) := (())
theorem R35Ahclosed_722 : (sSkipWsM 999959 (R35ACS_722 ++ [123])) = some (R35ACA_722, [123]) := by rfl
theorem hlift_R35A_722 : ∀ extra : List Nat, (sSkipWsM 999959 (R35ACS_722 ++ 123 :: extra)) = some (R35ACA_722, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999959) R35ACS_722 123 R35ACA_722 R35Ahclosed_722

def R35ACS_723 : List Nat := [123]
def R35ACA_723 : (Unit) := (())
theorem R35Ahclosed_723 : ((sExpectLitM [123] (999958)) (R35ACS_723 ++ [34])) = some (R35ACA_723, [34]) := by rfl
theorem hlift_R35A_723 : ∀ extra : List Nat, ((sExpectLitM [123] (999958)) (R35ACS_723 ++ 34 :: extra)) = some (R35ACA_723, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999958)) R35ACS_723 34 R35ACA_723 R35Ahclosed_723

def R35ACS_724 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_724 : (Unit) := (())
theorem R35Ahclosed_724 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999958)) (R35ACS_724 ++ [58])) = some (R35ACA_724, [58]) := by rfl
theorem hlift_R35A_724 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999958)) (R35ACS_724 ++ 58 :: extra)) = some (R35ACA_724, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999958)) R35ACS_724 58 R35ACA_724 R35Ahclosed_724

def R35ACS_725 : List Nat := [58]
def R35ACA_725 : (Unit) := (())
theorem R35Ahclosed_725 : ((sExpectLitM [58] (999958)) (R35ACS_725 ++ [123])) = some (R35ACA_725, [123]) := by rfl
theorem hlift_R35A_725 : ∀ extra : List Nat, ((sExpectLitM [58] (999958)) (R35ACS_725 ++ 123 :: extra)) = some (R35ACA_725, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999958)) R35ACS_725 123 R35ACA_725 R35Ahclosed_725

def R35ACS_726 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 48, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 52, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_726 : (Unit) := (())
theorem R35Ahclosed_726 : (cSkipVal 999958 (R35ACS_726 ++ [44])) = some (R35ACA_726, [44]) := by rfl
theorem hlift_R35A_726 : ∀ extra : List Nat, (cSkipVal 999958 (R35ACS_726 ++ 44 :: extra)) = some (R35ACA_726, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999958) R35ACS_726 44 R35ACA_726 R35Ahclosed_726

def R35ACS_727 : List Nat := [44]
def R35ACA_727 : (Unit) := (())
theorem R35Ahclosed_727 : ((sExpectLitM [44] (999958)) (R35ACS_727 ++ [34])) = some (R35ACA_727, [34]) := by rfl
theorem hlift_R35A_727 : ∀ extra : List Nat, ((sExpectLitM [44] (999958)) (R35ACS_727 ++ 34 :: extra)) = some (R35ACA_727, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999958)) R35ACS_727 34 R35ACA_727 R35Ahclosed_727

def R35ACS_728 : List Nat := [34, 105, 100, 34]
def R35ACA_728 : (Unit) := (())
theorem R35Ahclosed_728 : ((sExpectLitM [34, 105, 100, 34] (999958)) (R35ACS_728 ++ [58])) = some (R35ACA_728, [58]) := by rfl
theorem hlift_R35A_728 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999958)) (R35ACS_728 ++ 58 :: extra)) = some (R35ACA_728, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999958)) R35ACS_728 58 R35ACA_728 R35Ahclosed_728

def R35ACS_729 : List Nat := [58]
def R35ACA_729 : (Unit) := (())
theorem R35Ahclosed_729 : ((sExpectLitM [58] (999958)) (R35ACS_729 ++ [51])) = some (R35ACA_729, [51]) := by rfl
theorem hlift_R35A_729 : ∀ extra : List Nat, ((sExpectLitM [58] (999958)) (R35ACS_729 ++ 51 :: extra)) = some (R35ACA_729, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999958)) R35ACS_729 51 R35ACA_729 R35Ahclosed_729

def R35ACS_730 : List Nat := [51, 55]
def R35ACA_730 : (Nat) := (37)
theorem R35Ahclosed_730 : (cNat 999958 (R35ACS_730 ++ [44])) = some (R35ACA_730, [44]) := by rfl
theorem hlift_R35A_730 : ∀ extra : List Nat, (cNat 999958 (R35ACS_730 ++ 44 :: extra)) = some (R35ACA_730, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999958) R35ACS_730 44 R35ACA_730 R35Ahclosed_730

def R35ACS_731 : List Nat := [44]
def R35ACA_731 : (Unit) := (())
theorem R35Ahclosed_731 : ((sExpectLitM [44] (999958)) (R35ACS_731 ++ [34])) = some (R35ACA_731, [34]) := by rfl
theorem hlift_R35A_731 : ∀ extra : List Nat, ((sExpectLitM [44] (999958)) (R35ACS_731 ++ 34 :: extra)) = some (R35ACA_731, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999958)) R35ACS_731 34 R35ACA_731 R35Ahclosed_731

def R35ACS_732 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_732 : (Unit) := (())
theorem R35Ahclosed_732 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999958)) (R35ACS_732 ++ [58])) = some (R35ACA_732, [58]) := by rfl
theorem hlift_R35A_732 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999958)) (R35ACS_732 ++ 58 :: extra)) = some (R35ACA_732, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999958)) R35ACS_732 58 R35ACA_732 R35Ahclosed_732

def R35ACS_733 : List Nat := [58]
def R35ACA_733 : (Unit) := (())
theorem R35Ahclosed_733 : ((sExpectLitM [58] (999958)) (R35ACS_733 ++ [91])) = some (R35ACA_733, [91]) := by rfl
theorem hlift_R35A_733 : ∀ extra : List Nat, ((sExpectLitM [58] (999958)) (R35ACS_733 ++ 91 :: extra)) = some (R35ACA_733, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999958)) R35ACS_733 91 R35ACA_733 R35Ahclosed_733

def R35ACS_734 : List Nat := [91]
def R35ACA_734 : (Unit) := (())
theorem R35Ahclosed_734 : ((sExpectLitM [91] (999958)) (R35ACS_734 ++ [123])) = some (R35ACA_734, [123]) := by rfl
theorem hlift_R35A_734 : ∀ extra : List Nat, ((sExpectLitM [91] (999958)) (R35ACS_734 ++ 123 :: extra)) = some (R35ACA_734, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999958)) R35ACS_734 123 R35ACA_734 R35Ahclosed_734

def R35ACS_735 : List Nat := []
def R35ACA_735 : (Unit) := (())
theorem R35Ahclosed_735 : (sSkipWsM 999957 (R35ACS_735 ++ [123])) = some (R35ACA_735, [123]) := by rfl
theorem hlift_R35A_735 : ∀ extra : List Nat, (sSkipWsM 999957 (R35ACS_735 ++ 123 :: extra)) = some (R35ACA_735, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999957) R35ACS_735 123 R35ACA_735 R35Ahclosed_735

end MirAlloc
