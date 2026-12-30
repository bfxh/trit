import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4640 : List Nat := [44]
def R35ACA_4640 : (Unit) := (())
theorem R35Ahclosed_4640 : ((sExpectLitM [44] (999978)) (R35ACS_4640 ++ [34])) = some (R35ACA_4640, [34]) := by rfl
theorem hlift_R35A_4640 : ∀ extra : List Nat, ((sExpectLitM [44] (999978)) (R35ACS_4640 ++ 34 :: extra)) = some (R35ACA_4640, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999978)) R35ACS_4640 34 R35ACA_4640 R35Ahclosed_4640

def R35ACS_4641 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_4641 : (Unit) := (())
theorem R35Ahclosed_4641 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999978)) (R35ACS_4641 ++ [58])) = some (R35ACA_4641, [58]) := by rfl
theorem hlift_R35A_4641 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999978)) (R35ACS_4641 ++ 58 :: extra)) = some (R35ACA_4641, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999978)) R35ACS_4641 58 R35ACA_4641 R35Ahclosed_4641

def R35ACS_4642 : List Nat := [58]
def R35ACA_4642 : (Unit) := (())
theorem R35Ahclosed_4642 : ((sExpectLitM [58] (999978)) (R35ACS_4642 ++ [91])) = some (R35ACA_4642, [91]) := by rfl
theorem hlift_R35A_4642 : ∀ extra : List Nat, ((sExpectLitM [58] (999978)) (R35ACS_4642 ++ 91 :: extra)) = some (R35ACA_4642, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999978)) R35ACS_4642 91 R35ACA_4642 R35Ahclosed_4642

def R35ACS_4643 : List Nat := [91]
def R35ACA_4643 : (Unit) := (())
theorem R35Ahclosed_4643 : ((sExpectLitM [91] (999978)) (R35ACS_4643 ++ [91])) = some (R35ACA_4643, [91]) := by rfl
theorem hlift_R35A_4643 : ∀ extra : List Nat, ((sExpectLitM [91] (999978)) (R35ACS_4643 ++ 91 :: extra)) = some (R35ACA_4643, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999978)) R35ACS_4643 91 R35ACA_4643 R35Ahclosed_4643

def R35ACS_4644 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 111, 108, 34, 58, 102, 97, 108, 115, 101, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 44, 49, 93, 93]
def R35ACA_4644 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpBool false) 1)])
theorem R35Ahclosed_4644 : (cPatBrListLoop 999978 (true) (([] : List (CPat × Nat))) (R35ACS_4644 ++ [44])) = some (R35ACA_4644, [44]) := by rfl
theorem hlift_R35A_4644 : ∀ extra : List Nat, (cPatBrListLoop 999978 (true) (([] : List (CPat × Nat))) (R35ACS_4644 ++ 44 :: extra)) = some (R35ACA_4644, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999978 (true) (([] : List (CPat × Nat)))) R35ACS_4644 44 R35ACA_4644 R35Ahclosed_4644

def R35ACS_4645 : List Nat := [44]
def R35ACA_4645 : (Unit) := (())
theorem R35Ahclosed_4645 : ((sExpectLitM [44] (999978)) (R35ACS_4645 ++ [34])) = some (R35ACA_4645, [34]) := by rfl
theorem hlift_R35A_4645 : ∀ extra : List Nat, ((sExpectLitM [44] (999978)) (R35ACS_4645 ++ 34 :: extra)) = some (R35ACA_4645, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999978)) R35ACS_4645 34 R35ACA_4645 R35Ahclosed_4645

def R35ACS_4646 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_4646 : (Unit) := (())
theorem R35Ahclosed_4646 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999978)) (R35ACS_4646 ++ [58])) = some (R35ACA_4646, [58]) := by rfl
theorem hlift_R35A_4646 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999978)) (R35ACS_4646 ++ 58 :: extra)) = some (R35ACA_4646, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999978)) R35ACS_4646 58 R35ACA_4646 R35Ahclosed_4646

def R35ACS_4647 : List Nat := [58]
def R35ACA_4647 : (Unit) := (())
theorem R35Ahclosed_4647 : ((sExpectLitM [58] (999978)) (R35ACS_4647 ++ [48])) = some (R35ACA_4647, [48]) := by rfl
theorem hlift_R35A_4647 : ∀ extra : List Nat, ((sExpectLitM [58] (999978)) (R35ACS_4647 ++ 48 :: extra)) = some (R35ACA_4647, 48 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999978)) R35ACS_4647 48 R35ACA_4647 R35Ahclosed_4647

def R35ACS_4648 : List Nat := [48]
def R35ACA_4648 : (Nat) := (0)
theorem R35Ahclosed_4648 : (cNat 999978 (R35ACS_4648 ++ [125])) = some (R35ACA_4648, [125]) := by rfl
theorem hlift_R35A_4648 : ∀ extra : List Nat, (cNat 999978 (R35ACS_4648 ++ 125 :: extra)) = some (R35ACA_4648, 125 :: extra) :=
  SMMono_lift_cons (cNat_SM 999978) R35ACS_4648 125 R35ACA_4648 R35Ahclosed_4648

def R35ACS_4649 : List Nat := [125]
def R35ACA_4649 : (Unit) := (())
theorem R35Ahclosed_4649 : ((sExpectLitM [125] (999978)) (R35ACS_4649 ++ [44])) = some (R35ACA_4649, [44]) := by rfl
theorem hlift_R35A_4649 : ∀ extra : List Nat, ((sExpectLitM [125] (999978)) (R35ACS_4649 ++ 44 :: extra)) = some (R35ACA_4649, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999978)) R35ACS_4649 44 R35ACA_4649 R35Ahclosed_4649

def R35ACS_4650 : List Nat := [44]
def R35ACA_4650 : (Unit) := (())
theorem R35Ahclosed_4650 : ((sExpectLitM [44] (999978)) (R35ACS_4650 ++ [34])) = some (R35ACA_4650, [34]) := by rfl
theorem hlift_R35A_4650 : ∀ extra : List Nat, ((sExpectLitM [44] (999978)) (R35ACS_4650 ++ 34 :: extra)) = some (R35ACA_4650, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999978)) R35ACS_4650 34 R35ACA_4650 R35Ahclosed_4650

def R35ACS_4651 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_4651 : (Unit) := (())
theorem R35Ahclosed_4651 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999978)) (R35ACS_4651 ++ [58])) = some (R35ACA_4651, [58]) := by rfl
theorem hlift_R35A_4651 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999978)) (R35ACS_4651 ++ 58 :: extra)) = some (R35ACA_4651, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999978)) R35ACS_4651 58 R35ACA_4651 R35Ahclosed_4651

def R35ACS_4652 : List Nat := [58]
def R35ACA_4652 : (Unit) := (())
theorem R35Ahclosed_4652 : ((sExpectLitM [58] (999978)) (R35ACS_4652 ++ [91])) = some (R35ACA_4652, [91]) := by rfl
theorem hlift_R35A_4652 : ∀ extra : List Nat, ((sExpectLitM [58] (999978)) (R35ACS_4652 ++ 91 :: extra)) = some (R35ACA_4652, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999978)) R35ACS_4652 91 R35ACA_4652 R35Ahclosed_4652

def R35ACS_4653 : List Nat := [91]
def R35ACA_4653 : (Unit) := (())
theorem R35Ahclosed_4653 : ((sExpectLitM [91] (999978)) (R35ACS_4653 ++ [123])) = some (R35ACA_4653, [123]) := by rfl
theorem hlift_R35A_4653 : ∀ extra : List Nat, ((sExpectLitM [91] (999978)) (R35ACS_4653 ++ 123 :: extra)) = some (R35ACA_4653, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999978)) R35ACS_4653 123 R35ACA_4653 R35Ahclosed_4653

def R35ACS_4654 : List Nat := []
def R35ACA_4654 : (Unit) := (())
theorem R35Ahclosed_4654 : (sSkipWsM 999977 (R35ACS_4654 ++ [123])) = some (R35ACA_4654, [123]) := by rfl
theorem hlift_R35A_4654 : ∀ extra : List Nat, (sSkipWsM 999977 (R35ACS_4654 ++ 123 :: extra)) = some (R35ACA_4654, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999977) R35ACS_4654 123 R35ACA_4654 R35Ahclosed_4654

def R35ACS_4655 : List Nat := [123]
def R35ACA_4655 : (Unit) := (())
theorem R35Ahclosed_4655 : ((sExpectLitM [123] (999976)) (R35ACS_4655 ++ [34])) = some (R35ACA_4655, [34]) := by rfl
theorem hlift_R35A_4655 : ∀ extra : List Nat, ((sExpectLitM [123] (999976)) (R35ACS_4655 ++ 34 :: extra)) = some (R35ACA_4655, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999976)) R35ACS_4655 34 R35ACA_4655 R35Ahclosed_4655

end MirAlloc
