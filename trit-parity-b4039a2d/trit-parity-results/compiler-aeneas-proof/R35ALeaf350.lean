import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5600 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_5600 : (Unit) := (())
theorem R35Ahclosed_5600 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5600 ++ [58])) = some (R35ACA_5600, [58]) := by rfl
theorem hlift_R35A_5600 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_5600 ++ 58 :: extra)) = some (R35ACA_5600, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_5600 58 R35ACA_5600 R35Ahclosed_5600

def R35ACS_5601 : List Nat := [58]
def R35ACA_5601 : (Unit) := (())
theorem R35Ahclosed_5601 : ((sExpectLitM [58] (999999)) (R35ACS_5601 ++ [91])) = some (R35ACA_5601, [91]) := by rfl
theorem hlift_R35A_5601 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5601 ++ 91 :: extra)) = some (R35ACA_5601, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5601 91 R35ACA_5601 R35Ahclosed_5601

def R35ACS_5602 : List Nat := [91, 93]
def R35ACA_5602 : (Unit) := (())
theorem R35Ahclosed_5602 : (cSkipVal 999999 (R35ACS_5602 ++ [125])) = some (R35ACA_5602, [125]) := by rfl
theorem hlift_R35A_5602 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_5602 ++ 125 :: extra)) = some (R35ACA_5602, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_5602 125 R35ACA_5602 R35Ahclosed_5602

def R35ACS_5603 : List Nat := [125]
def R35ACA_5603 : (Unit) := (())
theorem R35Ahclosed_5603 : ((sExpectLitM [125] (999999)) (R35ACS_5603 ++ [125])) = some (R35ACA_5603, [125]) := by rfl
theorem hlift_R35A_5603 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_5603 ++ 125 :: extra)) = some (R35ACA_5603, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_5603 125 R35ACA_5603 R35Ahclosed_5603

end MirAlloc
