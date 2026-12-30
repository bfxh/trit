import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2720 : List Nat := [44]
def R35ACA_2720 : (Unit) := (())
theorem R35Ahclosed_2720 : ((sExpectLitM [44] (999961)) (R35ACS_2720 ++ [34])) = some (R35ACA_2720, [34]) := by rfl
theorem hlift_R35A_2720 : ∀ extra : List Nat, ((sExpectLitM [44] (999961)) (R35ACS_2720 ++ 34 :: extra)) = some (R35ACA_2720, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999961)) R35ACS_2720 34 R35ACA_2720 R35Ahclosed_2720

def R35ACS_2721 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_2721 : (Unit) := (())
theorem R35Ahclosed_2721 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) (R35ACS_2721 ++ [58])) = some (R35ACA_2721, [58]) := by rfl
theorem hlift_R35A_2721 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) (R35ACS_2721 ++ 58 :: extra)) = some (R35ACA_2721, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) R35ACS_2721 58 R35ACA_2721 R35Ahclosed_2721

def R35ACS_2722 : List Nat := [58]
def R35ACA_2722 : (Unit) := (())
theorem R35Ahclosed_2722 : ((sExpectLitM [58] (999961)) (R35ACS_2722 ++ [91])) = some (R35ACA_2722, [91]) := by rfl
theorem hlift_R35A_2722 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_2722 ++ 91 :: extra)) = some (R35ACA_2722, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_2722 91 R35ACA_2722 R35Ahclosed_2722

def R35ACS_2723 : List Nat := [91]
def R35ACA_2723 : (Unit) := (())
theorem R35Ahclosed_2723 : ((sExpectLitM [91] (999961)) (R35ACS_2723 ++ [91])) = some (R35ACA_2723, [91]) := by rfl
theorem hlift_R35A_2723 : ∀ extra : List Nat, ((sExpectLitM [91] (999961)) (R35ACS_2723 ++ 91 :: extra)) = some (R35ACA_2723, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999961)) R35ACS_2723 91 R35ACA_2723 R35Ahclosed_2723

def R35ACS_2724 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 111, 108, 34, 58, 102, 97, 108, 115, 101, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 44, 49, 93, 93]
def R35ACA_2724 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpBool false) 1)])
theorem R35Ahclosed_2724 : (cPatBrListLoop 999961 (true) (([] : List (CPat × Nat))) (R35ACS_2724 ++ [44])) = some (R35ACA_2724, [44]) := by rfl
theorem hlift_R35A_2724 : ∀ extra : List Nat, (cPatBrListLoop 999961 (true) (([] : List (CPat × Nat))) (R35ACS_2724 ++ 44 :: extra)) = some (R35ACA_2724, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999961 (true) (([] : List (CPat × Nat)))) R35ACS_2724 44 R35ACA_2724 R35Ahclosed_2724

def R35ACS_2725 : List Nat := [44]
def R35ACA_2725 : (Unit) := (())
theorem R35Ahclosed_2725 : ((sExpectLitM [44] (999961)) (R35ACS_2725 ++ [34])) = some (R35ACA_2725, [34]) := by rfl
theorem hlift_R35A_2725 : ∀ extra : List Nat, ((sExpectLitM [44] (999961)) (R35ACS_2725 ++ 34 :: extra)) = some (R35ACA_2725, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999961)) R35ACS_2725 34 R35ACA_2725 R35Ahclosed_2725

def R35ACS_2726 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_2726 : (Unit) := (())
theorem R35Ahclosed_2726 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999961)) (R35ACS_2726 ++ [58])) = some (R35ACA_2726, [58]) := by rfl
theorem hlift_R35A_2726 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999961)) (R35ACS_2726 ++ 58 :: extra)) = some (R35ACA_2726, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999961)) R35ACS_2726 58 R35ACA_2726 R35Ahclosed_2726

def R35ACS_2727 : List Nat := [58]
def R35ACA_2727 : (Unit) := (())
theorem R35Ahclosed_2727 : ((sExpectLitM [58] (999961)) (R35ACS_2727 ++ [48])) = some (R35ACA_2727, [48]) := by rfl
theorem hlift_R35A_2727 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_2727 ++ 48 :: extra)) = some (R35ACA_2727, 48 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_2727 48 R35ACA_2727 R35Ahclosed_2727

def R35ACS_2728 : List Nat := [48]
def R35ACA_2728 : (Nat) := (0)
theorem R35Ahclosed_2728 : (cNat 999961 (R35ACS_2728 ++ [125])) = some (R35ACA_2728, [125]) := by rfl
theorem hlift_R35A_2728 : ∀ extra : List Nat, (cNat 999961 (R35ACS_2728 ++ 125 :: extra)) = some (R35ACA_2728, 125 :: extra) :=
  SMMono_lift_cons (cNat_SM 999961) R35ACS_2728 125 R35ACA_2728 R35Ahclosed_2728

def R35ACS_2729 : List Nat := [125]
def R35ACA_2729 : (Unit) := (())
theorem R35Ahclosed_2729 : ((sExpectLitM [125] (999961)) (R35ACS_2729 ++ [44])) = some (R35ACA_2729, [44]) := by rfl
theorem hlift_R35A_2729 : ∀ extra : List Nat, ((sExpectLitM [125] (999961)) (R35ACS_2729 ++ 44 :: extra)) = some (R35ACA_2729, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999961)) R35ACS_2729 44 R35ACA_2729 R35Ahclosed_2729

def R35ACS_2730 : List Nat := [44]
def R35ACA_2730 : (Unit) := (())
theorem R35Ahclosed_2730 : ((sExpectLitM [44] (999961)) (R35ACS_2730 ++ [34])) = some (R35ACA_2730, [34]) := by rfl
theorem hlift_R35A_2730 : ∀ extra : List Nat, ((sExpectLitM [44] (999961)) (R35ACS_2730 ++ 34 :: extra)) = some (R35ACA_2730, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999961)) R35ACS_2730 34 R35ACA_2730 R35Ahclosed_2730

def R35ACS_2731 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_2731 : (Unit) := (())
theorem R35Ahclosed_2731 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) (R35ACS_2731 ++ [58])) = some (R35ACA_2731, [58]) := by rfl
theorem hlift_R35A_2731 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) (R35ACS_2731 ++ 58 :: extra)) = some (R35ACA_2731, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) R35ACS_2731 58 R35ACA_2731 R35Ahclosed_2731

def R35ACS_2732 : List Nat := [58]
def R35ACA_2732 : (Unit) := (())
theorem R35Ahclosed_2732 : ((sExpectLitM [58] (999961)) (R35ACS_2732 ++ [91])) = some (R35ACA_2732, [91]) := by rfl
theorem hlift_R35A_2732 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_2732 ++ 91 :: extra)) = some (R35ACA_2732, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_2732 91 R35ACA_2732 R35Ahclosed_2732

def R35ACS_2733 : List Nat := [91]
def R35ACA_2733 : (Unit) := (())
theorem R35Ahclosed_2733 : ((sExpectLitM [91] (999961)) (R35ACS_2733 ++ [123])) = some (R35ACA_2733, [123]) := by rfl
theorem hlift_R35A_2733 : ∀ extra : List Nat, ((sExpectLitM [91] (999961)) (R35ACS_2733 ++ 123 :: extra)) = some (R35ACA_2733, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999961)) R35ACS_2733 123 R35ACA_2733 R35Ahclosed_2733

def R35ACS_2734 : List Nat := []
def R35ACA_2734 : (Unit) := (())
theorem R35Ahclosed_2734 : (sSkipWsM 999960 (R35ACS_2734 ++ [123])) = some (R35ACA_2734, [123]) := by rfl
theorem hlift_R35A_2734 : ∀ extra : List Nat, (sSkipWsM 999960 (R35ACS_2734 ++ 123 :: extra)) = some (R35ACA_2734, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999960) R35ACS_2734 123 R35ACA_2734 R35Ahclosed_2734

def R35ACS_2735 : List Nat := [123]
def R35ACA_2735 : (Unit) := (())
theorem R35Ahclosed_2735 : ((sExpectLitM [123] (999959)) (R35ACS_2735 ++ [34])) = some (R35ACA_2735, [34]) := by rfl
theorem hlift_R35A_2735 : ∀ extra : List Nat, ((sExpectLitM [123] (999959)) (R35ACS_2735 ++ 34 :: extra)) = some (R35ACA_2735, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999959)) R35ACS_2735 34 R35ACA_2735 R35Ahclosed_2735

end MirAlloc
