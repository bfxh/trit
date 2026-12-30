import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_688 : List Nat := [58]
def R35ACA_688 : (Unit) := (())
theorem R35Ahclosed_688 : ((sExpectLitM [58] (999961)) (R35ACS_688 ++ [123])) = some (R35ACA_688, [123]) := by rfl
theorem hlift_R35A_688 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_688 ++ 123 :: extra)) = some (R35ACA_688, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_688 123 R35ACA_688 R35Ahclosed_688

def R35ACS_689 : List Nat := [123, 34, 86, 97, 108, 117, 101, 34, 58, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 56, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 125]
def R35ACA_689 : (CScrutinee) := ((CScrutinee.csVal (COperand.coMove (CPlace.mk 18 []))))
theorem R35Ahclosed_689 : (cScr 999961 (R35ACS_689 ++ [44])) = some (R35ACA_689, [44]) := by rfl
theorem hlift_R35A_689 : ∀ extra : List Nat, (cScr 999961 (R35ACS_689 ++ 44 :: extra)) = some (R35ACA_689, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999961) R35ACS_689 44 R35ACA_689 R35Ahclosed_689

def R35ACS_690 : List Nat := [44]
def R35ACA_690 : (Unit) := (())
theorem R35Ahclosed_690 : ((sExpectLitM [44] (999961)) (R35ACS_690 ++ [34])) = some (R35ACA_690, [34]) := by rfl
theorem hlift_R35A_690 : ∀ extra : List Nat, ((sExpectLitM [44] (999961)) (R35ACS_690 ++ 34 :: extra)) = some (R35ACA_690, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999961)) R35ACS_690 34 R35ACA_690 R35Ahclosed_690

def R35ACS_691 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_691 : (Unit) := (())
theorem R35Ahclosed_691 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) (R35ACS_691 ++ [58])) = some (R35ACA_691, [58]) := by rfl
theorem hlift_R35A_691 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) (R35ACS_691 ++ 58 :: extra)) = some (R35ACA_691, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) R35ACS_691 58 R35ACA_691 R35Ahclosed_691

def R35ACS_692 : List Nat := [58]
def R35ACA_692 : (Unit) := (())
theorem R35Ahclosed_692 : ((sExpectLitM [58] (999961)) (R35ACS_692 ++ [91])) = some (R35ACA_692, [91]) := by rfl
theorem hlift_R35A_692 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_692 ++ 91 :: extra)) = some (R35ACA_692, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_692 91 R35ACA_692 R35Ahclosed_692

def R35ACS_693 : List Nat := [91]
def R35ACA_693 : (Unit) := (())
theorem R35Ahclosed_693 : ((sExpectLitM [91] (999961)) (R35ACS_693 ++ [91])) = some (R35ACA_693, [91]) := by rfl
theorem hlift_R35A_693 : ∀ extra : List Nat, ((sExpectLitM [91] (999961)) (R35ACS_693 ++ 91 :: extra)) = some (R35ACA_693, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999961)) R35ACS_693 91 R35ACA_693 R35Ahclosed_693

def R35ACS_694 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 111, 108, 34, 58, 102, 97, 108, 115, 101, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 44, 49, 93, 93]
def R35ACA_694 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpBool false) 1)])
theorem R35Ahclosed_694 : (cPatBrListLoop 999961 (true) (([] : List (CPat × Nat))) (R35ACS_694 ++ [44])) = some (R35ACA_694, [44]) := by rfl
theorem hlift_R35A_694 : ∀ extra : List Nat, (cPatBrListLoop 999961 (true) (([] : List (CPat × Nat))) (R35ACS_694 ++ 44 :: extra)) = some (R35ACA_694, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999961 (true) (([] : List (CPat × Nat)))) R35ACS_694 44 R35ACA_694 R35Ahclosed_694

def R35ACS_695 : List Nat := [44]
def R35ACA_695 : (Unit) := (())
theorem R35Ahclosed_695 : ((sExpectLitM [44] (999961)) (R35ACS_695 ++ [34])) = some (R35ACA_695, [34]) := by rfl
theorem hlift_R35A_695 : ∀ extra : List Nat, ((sExpectLitM [44] (999961)) (R35ACS_695 ++ 34 :: extra)) = some (R35ACA_695, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999961)) R35ACS_695 34 R35ACA_695 R35Ahclosed_695

def R35ACS_696 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_696 : (Unit) := (())
theorem R35Ahclosed_696 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999961)) (R35ACS_696 ++ [58])) = some (R35ACA_696, [58]) := by rfl
theorem hlift_R35A_696 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999961)) (R35ACS_696 ++ 58 :: extra)) = some (R35ACA_696, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999961)) R35ACS_696 58 R35ACA_696 R35Ahclosed_696

def R35ACS_697 : List Nat := [58]
def R35ACA_697 : (Unit) := (())
theorem R35Ahclosed_697 : ((sExpectLitM [58] (999961)) (R35ACS_697 ++ [48])) = some (R35ACA_697, [48]) := by rfl
theorem hlift_R35A_697 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_697 ++ 48 :: extra)) = some (R35ACA_697, 48 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_697 48 R35ACA_697 R35Ahclosed_697

def R35ACS_698 : List Nat := [48]
def R35ACA_698 : (Nat) := (0)
theorem R35Ahclosed_698 : (cNat 999961 (R35ACS_698 ++ [125])) = some (R35ACA_698, [125]) := by rfl
theorem hlift_R35A_698 : ∀ extra : List Nat, (cNat 999961 (R35ACS_698 ++ 125 :: extra)) = some (R35ACA_698, 125 :: extra) :=
  SMMono_lift_cons (cNat_SM 999961) R35ACS_698 125 R35ACA_698 R35Ahclosed_698

def R35ACS_699 : List Nat := [125]
def R35ACA_699 : (Unit) := (())
theorem R35Ahclosed_699 : ((sExpectLitM [125] (999961)) (R35ACS_699 ++ [44])) = some (R35ACA_699, [44]) := by rfl
theorem hlift_R35A_699 : ∀ extra : List Nat, ((sExpectLitM [125] (999961)) (R35ACS_699 ++ 44 :: extra)) = some (R35ACA_699, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999961)) R35ACS_699 44 R35ACA_699 R35Ahclosed_699

def R35ACS_700 : List Nat := [44]
def R35ACA_700 : (Unit) := (())
theorem R35Ahclosed_700 : ((sExpectLitM [44] (999961)) (R35ACS_700 ++ [34])) = some (R35ACA_700, [34]) := by rfl
theorem hlift_R35A_700 : ∀ extra : List Nat, ((sExpectLitM [44] (999961)) (R35ACS_700 ++ 34 :: extra)) = some (R35ACA_700, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999961)) R35ACS_700 34 R35ACA_700 R35Ahclosed_700

def R35ACS_701 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_701 : (Unit) := (())
theorem R35Ahclosed_701 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) (R35ACS_701 ++ [58])) = some (R35ACA_701, [58]) := by rfl
theorem hlift_R35A_701 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) (R35ACS_701 ++ 58 :: extra)) = some (R35ACA_701, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999961)) R35ACS_701 58 R35ACA_701 R35Ahclosed_701

def R35ACS_702 : List Nat := [58]
def R35ACA_702 : (Unit) := (())
theorem R35Ahclosed_702 : ((sExpectLitM [58] (999961)) (R35ACS_702 ++ [91])) = some (R35ACA_702, [91]) := by rfl
theorem hlift_R35A_702 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_702 ++ 91 :: extra)) = some (R35ACA_702, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_702 91 R35ACA_702 R35Ahclosed_702

def R35ACS_703 : List Nat := [91]
def R35ACA_703 : (Unit) := (())
theorem R35Ahclosed_703 : ((sExpectLitM [91] (999961)) (R35ACS_703 ++ [123])) = some (R35ACA_703, [123]) := by rfl
theorem hlift_R35A_703 : ∀ extra : List Nat, ((sExpectLitM [91] (999961)) (R35ACS_703 ++ 123 :: extra)) = some (R35ACA_703, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999961)) R35ACS_703 123 R35ACA_703 R35Ahclosed_703

end MirAlloc
