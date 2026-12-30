import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4624 : List Nat := [58]
def R35ACA_4624 : (Unit) := (())
theorem R35Ahclosed_4624 : ((sExpectLitM [58] (999979)) (R35ACS_4624 ++ [49])) = some (R35ACA_4624, [49]) := by rfl
theorem hlift_R35A_4624 : ∀ extra : List Nat, ((sExpectLitM [58] (999979)) (R35ACS_4624 ++ 49 :: extra)) = some (R35ACA_4624, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999979)) R35ACS_4624 49 R35ACA_4624 R35Ahclosed_4624

def R35ACS_4625 : List Nat := [49, 57, 55, 52]
def R35ACA_4625 : (Nat) := (1974)
theorem R35Ahclosed_4625 : (cNat 999979 (R35ACS_4625 ++ [44])) = some (R35ACA_4625, [44]) := by rfl
theorem hlift_R35A_4625 : ∀ extra : List Nat, (cNat 999979 (R35ACS_4625 ++ 44 :: extra)) = some (R35ACA_4625, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999979) R35ACS_4625 44 R35ACA_4625 R35Ahclosed_4625

def R35ACS_4626 : List Nat := [44]
def R35ACA_4626 : (Unit) := (())
theorem R35Ahclosed_4626 : ((sExpectLitM [44] (999979)) (R35ACS_4626 ++ [34])) = some (R35ACA_4626, [34]) := by rfl
theorem hlift_R35A_4626 : ∀ extra : List Nat, ((sExpectLitM [44] (999979)) (R35ACS_4626 ++ 34 :: extra)) = some (R35ACA_4626, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999979)) R35ACS_4626 34 R35ACA_4626 R35Ahclosed_4626

def R35ACS_4627 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_4627 : (Unit) := (())
theorem R35Ahclosed_4627 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999979)) (R35ACS_4627 ++ [58])) = some (R35ACA_4627, [58]) := by rfl
theorem hlift_R35A_4627 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999979)) (R35ACS_4627 ++ 58 :: extra)) = some (R35ACA_4627, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999979)) R35ACS_4627 58 R35ACA_4627 R35Ahclosed_4627

def R35ACS_4628 : List Nat := [58]
def R35ACA_4628 : (Unit) := (())
theorem R35Ahclosed_4628 : ((sExpectLitM [58] (999979)) (R35ACS_4628 ++ [123])) = some (R35ACA_4628, [123]) := by rfl
theorem hlift_R35A_4628 : ∀ extra : List Nat, ((sExpectLitM [58] (999979)) (R35ACS_4628 ++ 123 :: extra)) = some (R35ACA_4628, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999979)) R35ACS_4628 123 R35ACA_4628 R35Ahclosed_4628

def R35ACS_4629 : List Nat := []
def R35ACA_4629 : (Unit) := (())
theorem R35Ahclosed_4629 : ((sSkipWsM (999978)) (R35ACS_4629 ++ [123])) = some (R35ACA_4629, [123]) := by rfl
theorem hlift_R35A_4629 : ∀ extra : List Nat, ((sSkipWsM (999978)) (R35ACS_4629 ++ 123 :: extra)) = some (R35ACA_4629, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999978)) R35ACS_4629 123 R35ACA_4629 R35Ahclosed_4629

def R35ACS_4630 : List Nat := [123]
def R35ACA_4630 : (Unit) := (())
theorem R35Ahclosed_4630 : ((sExpectLitM [123] (999978)) (R35ACS_4630 ++ [34])) = some (R35ACA_4630, [34]) := by rfl
theorem hlift_R35A_4630 : ∀ extra : List Nat, ((sExpectLitM [123] (999978)) (R35ACS_4630 ++ 34 :: extra)) = some (R35ACA_4630, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999978)) R35ACS_4630 34 R35ACA_4630 R35Ahclosed_4630

def R35ACS_4631 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_4631 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_4631 : (cStrBytes 999978 (R35ACS_4631 ++ [58])) = some (R35ACA_4631, [58]) := by rfl
theorem hlift_R35A_4631 : ∀ extra : List Nat, (cStrBytes 999978 (R35ACS_4631 ++ 58 :: extra)) = some (R35ACA_4631, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999978) R35ACS_4631 58 R35ACA_4631 R35Ahclosed_4631

def R35ACS_4632 : List Nat := [58]
def R35ACA_4632 : (Unit) := (())
theorem R35Ahclosed_4632 : ((sExpectLitM [58] (999978)) (R35ACS_4632 ++ [123])) = some (R35ACA_4632, [123]) := by rfl
theorem hlift_R35A_4632 : ∀ extra : List Nat, ((sExpectLitM [58] (999978)) (R35ACS_4632 ++ 123 :: extra)) = some (R35ACA_4632, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999978)) R35ACS_4632 123 R35ACA_4632 R35Ahclosed_4632

def R35ACS_4633 : List Nat := [123]
def R35ACA_4633 : (Unit) := (())
theorem R35Ahclosed_4633 : ((sExpectLitM [123] (999978)) (R35ACS_4633 ++ [34])) = some (R35ACA_4633, [34]) := by rfl
theorem hlift_R35A_4633 : ∀ extra : List Nat, ((sExpectLitM [123] (999978)) (R35ACS_4633 ++ 34 :: extra)) = some (R35ACA_4633, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999978)) R35ACS_4633 34 R35ACA_4633 R35Ahclosed_4633

def R35ACS_4634 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_4634 : (Unit) := (())
theorem R35Ahclosed_4634 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999978)) (R35ACS_4634 ++ [58])) = some (R35ACA_4634, [58]) := by rfl
theorem hlift_R35A_4634 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999978)) (R35ACS_4634 ++ 58 :: extra)) = some (R35ACA_4634, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999978)) R35ACS_4634 58 R35ACA_4634 R35Ahclosed_4634

def R35ACS_4635 : List Nat := [58]
def R35ACA_4635 : (Unit) := (())
theorem R35Ahclosed_4635 : ((sExpectLitM [58] (999978)) (R35ACS_4635 ++ [123])) = some (R35ACA_4635, [123]) := by rfl
theorem hlift_R35A_4635 : ∀ extra : List Nat, ((sExpectLitM [58] (999978)) (R35ACS_4635 ++ 123 :: extra)) = some (R35ACA_4635, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999978)) R35ACS_4635 123 R35ACA_4635 R35Ahclosed_4635

def R35ACS_4636 : List Nat := [123]
def R35ACA_4636 : (Unit) := (())
theorem R35Ahclosed_4636 : ((sExpectLitM [123] (999978)) (R35ACS_4636 ++ [34])) = some (R35ACA_4636, [34]) := by rfl
theorem hlift_R35A_4636 : ∀ extra : List Nat, ((sExpectLitM [123] (999978)) (R35ACS_4636 ++ 34 :: extra)) = some (R35ACA_4636, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999978)) R35ACS_4636 34 R35ACA_4636 R35Ahclosed_4636

def R35ACS_4637 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_4637 : (Unit) := (())
theorem R35Ahclosed_4637 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999978)) (R35ACS_4637 ++ [58])) = some (R35ACA_4637, [58]) := by rfl
theorem hlift_R35A_4637 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999978)) (R35ACS_4637 ++ 58 :: extra)) = some (R35ACA_4637, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999978)) R35ACS_4637 58 R35ACA_4637 R35Ahclosed_4637

def R35ACS_4638 : List Nat := [58]
def R35ACA_4638 : (Unit) := (())
theorem R35Ahclosed_4638 : ((sExpectLitM [58] (999978)) (R35ACS_4638 ++ [123])) = some (R35ACA_4638, [123]) := by rfl
theorem hlift_R35A_4638 : ∀ extra : List Nat, ((sExpectLitM [58] (999978)) (R35ACS_4638 ++ 123 :: extra)) = some (R35ACA_4638, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999978)) R35ACS_4638 123 R35ACA_4638 R35Ahclosed_4638

def R35ACS_4639 : List Nat := [123, 34, 86, 97, 108, 117, 101, 34, 58, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 51, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 125]
def R35ACA_4639 : (CScrutinee) := ((CScrutinee.csVal (COperand.coMove (CPlace.mk 3 []))))
theorem R35Ahclosed_4639 : (cScr 999978 (R35ACS_4639 ++ [44])) = some (R35ACA_4639, [44]) := by rfl
theorem hlift_R35A_4639 : ∀ extra : List Nat, (cScr 999978 (R35ACS_4639 ++ 44 :: extra)) = some (R35ACA_4639, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999978) R35ACS_4639 44 R35ACA_4639 R35Ahclosed_4639

end MirAlloc
