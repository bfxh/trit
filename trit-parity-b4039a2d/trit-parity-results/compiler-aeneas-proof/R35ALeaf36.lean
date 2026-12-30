import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_576 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_576 : (Unit) := (())
theorem R35Ahclosed_576 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999967)) (R35ACS_576 ++ [58])) = some (R35ACA_576, [58]) := by rfl
theorem hlift_R35A_576 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999967)) (R35ACS_576 ++ 58 :: extra)) = some (R35ACA_576, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999967)) R35ACS_576 58 R35ACA_576 R35Ahclosed_576

def R35ACS_577 : List Nat := [58]
def R35ACA_577 : (Unit) := (())
theorem R35Ahclosed_577 : ((sExpectLitM [58] (999967)) (R35ACS_577 ++ [123])) = some (R35ACA_577, [123]) := by rfl
theorem hlift_R35A_577 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_577 ++ 123 :: extra)) = some (R35ACA_577, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_577 123 R35ACA_577 R35Ahclosed_577

def R35ACS_578 : List Nat := [123, 34, 86, 97, 108, 117, 101, 34, 58, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 52, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 125]
def R35ACA_578 : (CScrutinee) := ((CScrutinee.csVal (COperand.coMove (CPlace.mk 14 []))))
theorem R35Ahclosed_578 : (cScr 999967 (R35ACS_578 ++ [44])) = some (R35ACA_578, [44]) := by rfl
theorem hlift_R35A_578 : ∀ extra : List Nat, (cScr 999967 (R35ACS_578 ++ 44 :: extra)) = some (R35ACA_578, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999967) R35ACS_578 44 R35ACA_578 R35Ahclosed_578

def R35ACS_579 : List Nat := [44]
def R35ACA_579 : (Unit) := (())
theorem R35Ahclosed_579 : ((sExpectLitM [44] (999967)) (R35ACS_579 ++ [34])) = some (R35ACA_579, [34]) := by rfl
theorem hlift_R35A_579 : ∀ extra : List Nat, ((sExpectLitM [44] (999967)) (R35ACS_579 ++ 34 :: extra)) = some (R35ACA_579, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999967)) R35ACS_579 34 R35ACA_579 R35Ahclosed_579

def R35ACS_580 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_580 : (Unit) := (())
theorem R35Ahclosed_580 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) (R35ACS_580 ++ [58])) = some (R35ACA_580, [58]) := by rfl
theorem hlift_R35A_580 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) (R35ACS_580 ++ 58 :: extra)) = some (R35ACA_580, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) R35ACS_580 58 R35ACA_580 R35Ahclosed_580

def R35ACS_581 : List Nat := [58]
def R35ACA_581 : (Unit) := (())
theorem R35Ahclosed_581 : ((sExpectLitM [58] (999967)) (R35ACS_581 ++ [91])) = some (R35ACA_581, [91]) := by rfl
theorem hlift_R35A_581 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_581 ++ 91 :: extra)) = some (R35ACA_581, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_581 91 R35ACA_581 R35Ahclosed_581

def R35ACS_582 : List Nat := [91]
def R35ACA_582 : (Unit) := (())
theorem R35Ahclosed_582 : ((sExpectLitM [91] (999967)) (R35ACS_582 ++ [91])) = some (R35ACA_582, [91]) := by rfl
theorem hlift_R35A_582 : ∀ extra : List Nat, ((sExpectLitM [91] (999967)) (R35ACS_582 ++ 91 :: extra)) = some (R35ACA_582, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999967)) R35ACS_582 91 R35ACA_582 R35Ahclosed_582

def R35ACS_583 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 111, 108, 34, 58, 102, 97, 108, 115, 101, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 44, 49, 93, 93]
def R35ACA_583 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpBool false) 1)])
theorem R35Ahclosed_583 : (cPatBrListLoop 999967 (true) (([] : List (CPat × Nat))) (R35ACS_583 ++ [44])) = some (R35ACA_583, [44]) := by rfl
theorem hlift_R35A_583 : ∀ extra : List Nat, (cPatBrListLoop 999967 (true) (([] : List (CPat × Nat))) (R35ACS_583 ++ 44 :: extra)) = some (R35ACA_583, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999967 (true) (([] : List (CPat × Nat)))) R35ACS_583 44 R35ACA_583 R35Ahclosed_583

def R35ACS_584 : List Nat := [44]
def R35ACA_584 : (Unit) := (())
theorem R35Ahclosed_584 : ((sExpectLitM [44] (999967)) (R35ACS_584 ++ [34])) = some (R35ACA_584, [34]) := by rfl
theorem hlift_R35A_584 : ∀ extra : List Nat, ((sExpectLitM [44] (999967)) (R35ACS_584 ++ 34 :: extra)) = some (R35ACA_584, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999967)) R35ACS_584 34 R35ACA_584 R35Ahclosed_584

def R35ACS_585 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_585 : (Unit) := (())
theorem R35Ahclosed_585 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999967)) (R35ACS_585 ++ [58])) = some (R35ACA_585, [58]) := by rfl
theorem hlift_R35A_585 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999967)) (R35ACS_585 ++ 58 :: extra)) = some (R35ACA_585, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999967)) R35ACS_585 58 R35ACA_585 R35Ahclosed_585

def R35ACS_586 : List Nat := [58]
def R35ACA_586 : (Unit) := (())
theorem R35Ahclosed_586 : ((sExpectLitM [58] (999967)) (R35ACS_586 ++ [48])) = some (R35ACA_586, [48]) := by rfl
theorem hlift_R35A_586 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_586 ++ 48 :: extra)) = some (R35ACA_586, 48 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_586 48 R35ACA_586 R35Ahclosed_586

def R35ACS_587 : List Nat := [48]
def R35ACA_587 : (Nat) := (0)
theorem R35Ahclosed_587 : (cNat 999967 (R35ACS_587 ++ [125])) = some (R35ACA_587, [125]) := by rfl
theorem hlift_R35A_587 : ∀ extra : List Nat, (cNat 999967 (R35ACS_587 ++ 125 :: extra)) = some (R35ACA_587, 125 :: extra) :=
  SMMono_lift_cons (cNat_SM 999967) R35ACS_587 125 R35ACA_587 R35Ahclosed_587

def R35ACS_588 : List Nat := [125]
def R35ACA_588 : (Unit) := (())
theorem R35Ahclosed_588 : ((sExpectLitM [125] (999967)) (R35ACS_588 ++ [44])) = some (R35ACA_588, [44]) := by rfl
theorem hlift_R35A_588 : ∀ extra : List Nat, ((sExpectLitM [125] (999967)) (R35ACS_588 ++ 44 :: extra)) = some (R35ACA_588, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999967)) R35ACS_588 44 R35ACA_588 R35Ahclosed_588

def R35ACS_589 : List Nat := [44]
def R35ACA_589 : (Unit) := (())
theorem R35Ahclosed_589 : ((sExpectLitM [44] (999967)) (R35ACS_589 ++ [34])) = some (R35ACA_589, [34]) := by rfl
theorem hlift_R35A_589 : ∀ extra : List Nat, ((sExpectLitM [44] (999967)) (R35ACS_589 ++ 34 :: extra)) = some (R35ACA_589, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999967)) R35ACS_589 34 R35ACA_589 R35Ahclosed_589

def R35ACS_590 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_590 : (Unit) := (())
theorem R35Ahclosed_590 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) (R35ACS_590 ++ [58])) = some (R35ACA_590, [58]) := by rfl
theorem hlift_R35A_590 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) (R35ACS_590 ++ 58 :: extra)) = some (R35ACA_590, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999967)) R35ACS_590 58 R35ACA_590 R35Ahclosed_590

def R35ACS_591 : List Nat := [58]
def R35ACA_591 : (Unit) := (())
theorem R35Ahclosed_591 : ((sExpectLitM [58] (999967)) (R35ACS_591 ++ [91])) = some (R35ACA_591, [91]) := by rfl
theorem hlift_R35A_591 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_591 ++ 91 :: extra)) = some (R35ACA_591, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_591 91 R35ACA_591 R35Ahclosed_591

end MirAlloc
