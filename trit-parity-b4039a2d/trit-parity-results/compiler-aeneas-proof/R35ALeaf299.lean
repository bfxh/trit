import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4784 : List Nat := []
def R35ACA_4784 : (Unit) := (())
theorem R35Ahclosed_4784 : (sSkipWsM 999975 (R35ACS_4784 ++ [93])) = some (R35ACA_4784, [93]) := by rfl
theorem hlift_R35A_4784 : ∀ extra : List Nat, (sSkipWsM 999975 (R35ACS_4784 ++ 93 :: extra)) = some (R35ACA_4784, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999975) R35ACS_4784 93 R35ACA_4784 R35Ahclosed_4784

def R35ACS_4785 : List Nat := [125]
def R35ACA_4785 : (Unit) := (())
theorem R35Ahclosed_4785 : ((sExpectLitM [125] (999998)) (R35ACS_4785 ++ [44])) = some (R35ACA_4785, [44]) := by rfl
theorem hlift_R35A_4785 : ∀ extra : List Nat, ((sExpectLitM [125] (999998)) (R35ACS_4785 ++ 44 :: extra)) = some (R35ACA_4785, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999998)) R35ACS_4785 44 R35ACA_4785 R35Ahclosed_4785

def R35ACS_4786 : List Nat := [44]
def R35ACA_4786 : (Unit) := (())
theorem R35Ahclosed_4786 : ((sExpectLitM [44] (999999)) (R35ACS_4786 ++ [34])) = some (R35ACA_4786, [34]) := by rfl
theorem hlift_R35A_4786 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4786 ++ 34 :: extra)) = some (R35ACA_4786, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4786 34 R35ACA_4786 R35Ahclosed_4786

def R35ACS_4787 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_4787 : (Unit) := (())
theorem R35Ahclosed_4787 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_4787 ++ [58])) = some (R35ACA_4787, [58]) := by rfl
theorem hlift_R35A_4787 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_4787 ++ 58 :: extra)) = some (R35ACA_4787, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_4787 58 R35ACA_4787 R35Ahclosed_4787

def R35ACS_4788 : List Nat := [58]
def R35ACA_4788 : (Unit) := (())
theorem R35Ahclosed_4788 : ((sExpectLitM [58] (999999)) (R35ACS_4788 ++ [91])) = some (R35ACA_4788, [91]) := by rfl
theorem hlift_R35A_4788 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4788 ++ 91 :: extra)) = some (R35ACA_4788, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4788 91 R35ACA_4788 R35Ahclosed_4788

def R35ACS_4789 : List Nat := [91, 93]
def R35ACA_4789 : (Unit) := (())
theorem R35Ahclosed_4789 : (cSkipVal 999999 (R35ACS_4789 ++ [125])) = some (R35ACA_4789, [125]) := by rfl
theorem hlift_R35A_4789 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4789 ++ 125 :: extra)) = some (R35ACA_4789, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4789 125 R35ACA_4789 R35Ahclosed_4789

def R35ACS_4790 : List Nat := [125]
def R35ACA_4790 : (Unit) := (())
theorem R35Ahclosed_4790 : ((sExpectLitM [125] (999999)) (R35ACS_4790 ++ [125])) = some (R35ACA_4790, [125]) := by rfl
theorem hlift_R35A_4790 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_4790 ++ 125 :: extra)) = some (R35ACA_4790, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_4790 125 R35ACA_4790 R35Ahclosed_4790

def R35ACS_4791 : List Nat := [123]
def R35ACA_4791 : (Unit) := (())
theorem R35Ahclosed_4791 : ((sExpectLitM [123] (999999)) (R35ACS_4791 ++ [34])) = some (R35ACA_4791, [34]) := by rfl
theorem hlift_R35A_4791 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_4791 ++ 34 :: extra)) = some (R35ACA_4791, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_4791 34 R35ACA_4791 R35Ahclosed_4791

def R35ACS_4792 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4792 : (Unit) := (())
theorem R35Ahclosed_4792 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_4792 ++ [58])) = some (R35ACA_4792, [58]) := by rfl
theorem hlift_R35A_4792 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_4792 ++ 58 :: extra)) = some (R35ACA_4792, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_4792 58 R35ACA_4792 R35Ahclosed_4792

def R35ACS_4793 : List Nat := [58]
def R35ACA_4793 : (Unit) := (())
theorem R35Ahclosed_4793 : ((sExpectLitM [58] (999999)) (R35ACS_4793 ++ [123])) = some (R35ACA_4793, [123]) := by rfl
theorem hlift_R35A_4793 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4793 ++ 123 :: extra)) = some (R35ACA_4793, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4793 123 R35ACA_4793 R35Ahclosed_4793

def R35ACS_4794 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 52, 44, 34, 99, 111, 108, 34, 58, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4794 : (Unit) := (())
theorem R35Ahclosed_4794 : (cSkipVal 999999 (R35ACS_4794 ++ [44])) = some (R35ACA_4794, [44]) := by rfl
theorem hlift_R35A_4794 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4794 ++ 44 :: extra)) = some (R35ACA_4794, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4794 44 R35ACA_4794 R35Ahclosed_4794

def R35ACS_4795 : List Nat := [44]
def R35ACA_4795 : (Unit) := (())
theorem R35Ahclosed_4795 : ((sExpectLitM [44] (999999)) (R35ACS_4795 ++ [34])) = some (R35ACA_4795, [34]) := by rfl
theorem hlift_R35A_4795 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4795 ++ 34 :: extra)) = some (R35ACA_4795, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4795 34 R35ACA_4795 R35Ahclosed_4795

def R35ACS_4796 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_4796 : (Unit) := (())
theorem R35Ahclosed_4796 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_4796 ++ [58])) = some (R35ACA_4796, [58]) := by rfl
theorem hlift_R35A_4796 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_4796 ++ 58 :: extra)) = some (R35ACA_4796, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_4796 58 R35ACA_4796 R35Ahclosed_4796

def R35ACS_4797 : List Nat := [58]
def R35ACA_4797 : (Unit) := (())
theorem R35Ahclosed_4797 : ((sExpectLitM [58] (999999)) (R35ACS_4797 ++ [48])) = some (R35ACA_4797, [48]) := by rfl
theorem hlift_R35A_4797 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4797 ++ 48 :: extra)) = some (R35ACA_4797, 48 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4797 48 R35ACA_4797 R35Ahclosed_4797

def R35ACS_4798 : List Nat := [48]
def R35ACA_4798 : (Unit) := (())
theorem R35Ahclosed_4798 : (cSkipVal 999999 (R35ACS_4798 ++ [44])) = some (R35ACA_4798, [44]) := by rfl
theorem hlift_R35A_4798 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_4798 ++ 44 :: extra)) = some (R35ACA_4798, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_4798 44 R35ACA_4798 R35Ahclosed_4798

def R35ACS_4799 : List Nat := [44]
def R35ACA_4799 : (Unit) := (())
theorem R35Ahclosed_4799 : ((sExpectLitM [44] (999999)) (R35ACS_4799 ++ [34])) = some (R35ACA_4799, [34]) := by rfl
theorem hlift_R35A_4799 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4799 ++ 34 :: extra)) = some (R35ACA_4799, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4799 34 R35ACA_4799 R35Ahclosed_4799

end MirAlloc
