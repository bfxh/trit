import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_672 : List Nat := [44]
def R35ACA_672 : (Unit) := (())
theorem R35Ahclosed_672 : ((sExpectLitM [44] (999962)) (R35ACS_672 ++ [34])) = some (R35ACA_672, [34]) := by rfl
theorem hlift_R35A_672 : ∀ extra : List Nat, ((sExpectLitM [44] (999962)) (R35ACS_672 ++ 34 :: extra)) = some (R35ACA_672, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999962)) R35ACS_672 34 R35ACA_672 R35Ahclosed_672

def R35ACS_673 : List Nat := [34, 105, 100, 34]
def R35ACA_673 : (Unit) := (())
theorem R35Ahclosed_673 : ((sExpectLitM [34, 105, 100, 34] (999962)) (R35ACS_673 ++ [58])) = some (R35ACA_673, [58]) := by rfl
theorem hlift_R35A_673 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999962)) (R35ACS_673 ++ 58 :: extra)) = some (R35ACA_673, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999962)) R35ACS_673 58 R35ACA_673 R35Ahclosed_673

def R35ACS_674 : List Nat := [58]
def R35ACA_674 : (Unit) := (())
theorem R35Ahclosed_674 : ((sExpectLitM [58] (999962)) (R35ACS_674 ++ [49])) = some (R35ACA_674, [49]) := by rfl
theorem hlift_R35A_674 : ∀ extra : List Nat, ((sExpectLitM [58] (999962)) (R35ACS_674 ++ 49 :: extra)) = some (R35ACA_674, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999962)) R35ACS_674 49 R35ACA_674 R35Ahclosed_674

def R35ACS_675 : List Nat := [49, 55, 55]
def R35ACA_675 : (Nat) := (177)
theorem R35Ahclosed_675 : (cNat 999962 (R35ACS_675 ++ [44])) = some (R35ACA_675, [44]) := by rfl
theorem hlift_R35A_675 : ∀ extra : List Nat, (cNat 999962 (R35ACS_675 ++ 44 :: extra)) = some (R35ACA_675, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999962) R35ACS_675 44 R35ACA_675 R35Ahclosed_675

def R35ACS_676 : List Nat := [44]
def R35ACA_676 : (Unit) := (())
theorem R35Ahclosed_676 : ((sExpectLitM [44] (999962)) (R35ACS_676 ++ [34])) = some (R35ACA_676, [34]) := by rfl
theorem hlift_R35A_676 : ∀ extra : List Nat, ((sExpectLitM [44] (999962)) (R35ACS_676 ++ 34 :: extra)) = some (R35ACA_676, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999962)) R35ACS_676 34 R35ACA_676 R35Ahclosed_676

def R35ACS_677 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_677 : (Unit) := (())
theorem R35Ahclosed_677 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999962)) (R35ACS_677 ++ [58])) = some (R35ACA_677, [58]) := by rfl
theorem hlift_R35A_677 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999962)) (R35ACS_677 ++ 58 :: extra)) = some (R35ACA_677, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999962)) R35ACS_677 58 R35ACA_677 R35Ahclosed_677

def R35ACS_678 : List Nat := [58]
def R35ACA_678 : (Unit) := (())
theorem R35Ahclosed_678 : ((sExpectLitM [58] (999962)) (R35ACS_678 ++ [123])) = some (R35ACA_678, [123]) := by rfl
theorem hlift_R35A_678 : ∀ extra : List Nat, ((sExpectLitM [58] (999962)) (R35ACS_678 ++ 123 :: extra)) = some (R35ACA_678, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999962)) R35ACS_678 123 R35ACA_678 R35Ahclosed_678

def R35ACS_679 : List Nat := []
def R35ACA_679 : (Unit) := (())
theorem R35Ahclosed_679 : ((sSkipWsM (999961)) (R35ACS_679 ++ [123])) = some (R35ACA_679, [123]) := by rfl
theorem hlift_R35A_679 : ∀ extra : List Nat, ((sSkipWsM (999961)) (R35ACS_679 ++ 123 :: extra)) = some (R35ACA_679, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999961)) R35ACS_679 123 R35ACA_679 R35Ahclosed_679

def R35ACS_680 : List Nat := [123]
def R35ACA_680 : (Unit) := (())
theorem R35Ahclosed_680 : ((sExpectLitM [123] (999961)) (R35ACS_680 ++ [34])) = some (R35ACA_680, [34]) := by rfl
theorem hlift_R35A_680 : ∀ extra : List Nat, ((sExpectLitM [123] (999961)) (R35ACS_680 ++ 34 :: extra)) = some (R35ACA_680, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999961)) R35ACS_680 34 R35ACA_680 R35Ahclosed_680

def R35ACS_681 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_681 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_681 : (cStrBytes 999961 (R35ACS_681 ++ [58])) = some (R35ACA_681, [58]) := by rfl
theorem hlift_R35A_681 : ∀ extra : List Nat, (cStrBytes 999961 (R35ACS_681 ++ 58 :: extra)) = some (R35ACA_681, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999961) R35ACS_681 58 R35ACA_681 R35Ahclosed_681

def R35ACS_682 : List Nat := [58]
def R35ACA_682 : (Unit) := (())
theorem R35Ahclosed_682 : ((sExpectLitM [58] (999961)) (R35ACS_682 ++ [123])) = some (R35ACA_682, [123]) := by rfl
theorem hlift_R35A_682 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_682 ++ 123 :: extra)) = some (R35ACA_682, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_682 123 R35ACA_682 R35Ahclosed_682

def R35ACS_683 : List Nat := [123]
def R35ACA_683 : (Unit) := (())
theorem R35Ahclosed_683 : ((sExpectLitM [123] (999961)) (R35ACS_683 ++ [34])) = some (R35ACA_683, [34]) := by rfl
theorem hlift_R35A_683 : ∀ extra : List Nat, ((sExpectLitM [123] (999961)) (R35ACS_683 ++ 34 :: extra)) = some (R35ACA_683, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999961)) R35ACS_683 34 R35ACA_683 R35Ahclosed_683

def R35ACS_684 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_684 : (Unit) := (())
theorem R35Ahclosed_684 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999961)) (R35ACS_684 ++ [58])) = some (R35ACA_684, [58]) := by rfl
theorem hlift_R35A_684 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999961)) (R35ACS_684 ++ 58 :: extra)) = some (R35ACA_684, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999961)) R35ACS_684 58 R35ACA_684 R35Ahclosed_684

def R35ACS_685 : List Nat := [58]
def R35ACA_685 : (Unit) := (())
theorem R35Ahclosed_685 : ((sExpectLitM [58] (999961)) (R35ACS_685 ++ [123])) = some (R35ACA_685, [123]) := by rfl
theorem hlift_R35A_685 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_685 ++ 123 :: extra)) = some (R35ACA_685, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_685 123 R35ACA_685 R35Ahclosed_685

def R35ACS_686 : List Nat := [123]
def R35ACA_686 : (Unit) := (())
theorem R35Ahclosed_686 : ((sExpectLitM [123] (999961)) (R35ACS_686 ++ [34])) = some (R35ACA_686, [34]) := by rfl
theorem hlift_R35A_686 : ∀ extra : List Nat, ((sExpectLitM [123] (999961)) (R35ACS_686 ++ 34 :: extra)) = some (R35ACA_686, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999961)) R35ACS_686 34 R35ACA_686 R35Ahclosed_686

def R35ACS_687 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_687 : (Unit) := (())
theorem R35Ahclosed_687 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999961)) (R35ACS_687 ++ [58])) = some (R35ACA_687, [58]) := by rfl
theorem hlift_R35A_687 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999961)) (R35ACS_687 ++ 58 :: extra)) = some (R35ACA_687, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999961)) R35ACS_687 58 R35ACA_687 R35Ahclosed_687

end MirAlloc
