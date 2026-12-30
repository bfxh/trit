import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2608 : List Nat := [123, 34, 86, 97, 108, 117, 101, 34, 58, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 52, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 125]
def R35ACA_2608 : (CScrutinee) := ((CScrutinee.csVal (COperand.coMove (CPlace.mk 14 []))))
theorem R35Ahclosed_2608 : (cScr 999967 (R35ACS_2608 ++ [44])) = some (R35ACA_2608, [44]) := by rfl
theorem hlift_R35A_2608 : ∀ extra : List Nat, (cScr 999967 (R35ACS_2608 ++ 44 :: extra)) = some (R35ACA_2608, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999967) R35ACS_2608 44 R35ACA_2608 R35Ahclosed_2608

def R35ACS_2609 : List Nat := [44]
def R35ACA_2609 : (Unit) := (())
theorem R35Ahclosed_2609 : ((sExpectLitM [44] (999967)) (R35ACS_2609 ++ [34])) = some (R35ACA_2609, [34]) := by rfl
theorem hlift_R35A_2609 : ∀ extra : List Nat, ((sExpectLitM [44] (999967)) (R35ACS_2609 ++ 34 :: extra)) = some (R35ACA_2609, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999967)) R35ACS_2609 34 R35ACA_2609 R35Ahclosed_2609

def R35ACS_2610 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_2610 : (Unit) := (())
theorem R35Ahclosed_2610 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) (R35ACS_2610 ++ [58])) = some (R35ACA_2610, [58]) := by rfl
theorem hlift_R35A_2610 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) (R35ACS_2610 ++ 58 :: extra)) = some (R35ACA_2610, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) R35ACS_2610 58 R35ACA_2610 R35Ahclosed_2610

def R35ACS_2611 : List Nat := [58]
def R35ACA_2611 : (Unit) := (())
theorem R35Ahclosed_2611 : ((sExpectLitM [58] (999967)) (R35ACS_2611 ++ [91])) = some (R35ACA_2611, [91]) := by rfl
theorem hlift_R35A_2611 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_2611 ++ 91 :: extra)) = some (R35ACA_2611, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_2611 91 R35ACA_2611 R35Ahclosed_2611

def R35ACS_2612 : List Nat := [91]
def R35ACA_2612 : (Unit) := (())
theorem R35Ahclosed_2612 : ((sExpectLitM [91] (999967)) (R35ACS_2612 ++ [91])) = some (R35ACA_2612, [91]) := by rfl
theorem hlift_R35A_2612 : ∀ extra : List Nat, ((sExpectLitM [91] (999967)) (R35ACS_2612 ++ 91 :: extra)) = some (R35ACA_2612, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999967)) R35ACS_2612 91 R35ACA_2612 R35Ahclosed_2612

def R35ACS_2613 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 111, 108, 34, 58, 102, 97, 108, 115, 101, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 44, 49, 93, 93]
def R35ACA_2613 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpBool false) 1)])
theorem R35Ahclosed_2613 : (cPatBrListLoop 999967 (true) (([] : List (CPat × Nat))) (R35ACS_2613 ++ [44])) = some (R35ACA_2613, [44]) := by rfl
theorem hlift_R35A_2613 : ∀ extra : List Nat, (cPatBrListLoop 999967 (true) (([] : List (CPat × Nat))) (R35ACS_2613 ++ 44 :: extra)) = some (R35ACA_2613, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999967 (true) (([] : List (CPat × Nat)))) R35ACS_2613 44 R35ACA_2613 R35Ahclosed_2613

def R35ACS_2614 : List Nat := [44]
def R35ACA_2614 : (Unit) := (())
theorem R35Ahclosed_2614 : ((sExpectLitM [44] (999967)) (R35ACS_2614 ++ [34])) = some (R35ACA_2614, [34]) := by rfl
theorem hlift_R35A_2614 : ∀ extra : List Nat, ((sExpectLitM [44] (999967)) (R35ACS_2614 ++ 34 :: extra)) = some (R35ACA_2614, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999967)) R35ACS_2614 34 R35ACA_2614 R35Ahclosed_2614

def R35ACS_2615 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_2615 : (Unit) := (())
theorem R35Ahclosed_2615 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999967)) (R35ACS_2615 ++ [58])) = some (R35ACA_2615, [58]) := by rfl
theorem hlift_R35A_2615 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999967)) (R35ACS_2615 ++ 58 :: extra)) = some (R35ACA_2615, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999967)) R35ACS_2615 58 R35ACA_2615 R35Ahclosed_2615

def R35ACS_2616 : List Nat := [58]
def R35ACA_2616 : (Unit) := (())
theorem R35Ahclosed_2616 : ((sExpectLitM [58] (999967)) (R35ACS_2616 ++ [48])) = some (R35ACA_2616, [48]) := by rfl
theorem hlift_R35A_2616 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_2616 ++ 48 :: extra)) = some (R35ACA_2616, 48 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_2616 48 R35ACA_2616 R35Ahclosed_2616

def R35ACS_2617 : List Nat := [48]
def R35ACA_2617 : (Nat) := (0)
theorem R35Ahclosed_2617 : (cNat 999967 (R35ACS_2617 ++ [125])) = some (R35ACA_2617, [125]) := by rfl
theorem hlift_R35A_2617 : ∀ extra : List Nat, (cNat 999967 (R35ACS_2617 ++ 125 :: extra)) = some (R35ACA_2617, 125 :: extra) :=
  SMMono_lift_cons (cNat_SM 999967) R35ACS_2617 125 R35ACA_2617 R35Ahclosed_2617

def R35ACS_2618 : List Nat := [125]
def R35ACA_2618 : (Unit) := (())
theorem R35Ahclosed_2618 : ((sExpectLitM [125] (999967)) (R35ACS_2618 ++ [44])) = some (R35ACA_2618, [44]) := by rfl
theorem hlift_R35A_2618 : ∀ extra : List Nat, ((sExpectLitM [125] (999967)) (R35ACS_2618 ++ 44 :: extra)) = some (R35ACA_2618, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999967)) R35ACS_2618 44 R35ACA_2618 R35Ahclosed_2618

def R35ACS_2619 : List Nat := [44]
def R35ACA_2619 : (Unit) := (())
theorem R35Ahclosed_2619 : ((sExpectLitM [44] (999967)) (R35ACS_2619 ++ [34])) = some (R35ACA_2619, [34]) := by rfl
theorem hlift_R35A_2619 : ∀ extra : List Nat, ((sExpectLitM [44] (999967)) (R35ACS_2619 ++ 34 :: extra)) = some (R35ACA_2619, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999967)) R35ACS_2619 34 R35ACA_2619 R35Ahclosed_2619

def R35ACS_2620 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_2620 : (Unit) := (())
theorem R35Ahclosed_2620 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) (R35ACS_2620 ++ [58])) = some (R35ACA_2620, [58]) := by rfl
theorem hlift_R35A_2620 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) (R35ACS_2620 ++ 58 :: extra)) = some (R35ACA_2620, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) R35ACS_2620 58 R35ACA_2620 R35Ahclosed_2620

def R35ACS_2621 : List Nat := [58]
def R35ACA_2621 : (Unit) := (())
theorem R35Ahclosed_2621 : ((sExpectLitM [58] (999967)) (R35ACS_2621 ++ [91])) = some (R35ACA_2621, [91]) := by rfl
theorem hlift_R35A_2621 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_2621 ++ 91 :: extra)) = some (R35ACA_2621, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_2621 91 R35ACA_2621 R35Ahclosed_2621

def R35ACS_2622 : List Nat := [91]
def R35ACA_2622 : (Unit) := (())
theorem R35Ahclosed_2622 : ((sExpectLitM [91] (999967)) (R35ACS_2622 ++ [123])) = some (R35ACA_2622, [123]) := by rfl
theorem hlift_R35A_2622 : ∀ extra : List Nat, ((sExpectLitM [91] (999967)) (R35ACS_2622 ++ 123 :: extra)) = some (R35ACA_2622, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999967)) R35ACS_2622 123 R35ACA_2622 R35Ahclosed_2622

def R35ACS_2623 : List Nat := []
def R35ACA_2623 : (Unit) := (())
theorem R35Ahclosed_2623 : (sSkipWsM 999966 (R35ACS_2623 ++ [123])) = some (R35ACA_2623, [123]) := by rfl
theorem hlift_R35A_2623 : ∀ extra : List Nat, (sSkipWsM 999966 (R35ACS_2623 ++ 123 :: extra)) = some (R35ACA_2623, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999966) R35ACS_2623 123 R35ACA_2623 R35Ahclosed_2623

end MirAlloc
