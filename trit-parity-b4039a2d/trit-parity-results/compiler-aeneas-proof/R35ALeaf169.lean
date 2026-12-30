import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2704 : List Nat := [58]
def R35ACA_2704 : (Unit) := (())
theorem R35Ahclosed_2704 : ((sExpectLitM [58] (999962)) (R35ACS_2704 ++ [49])) = some (R35ACA_2704, [49]) := by rfl
theorem hlift_R35A_2704 : ∀ extra : List Nat, ((sExpectLitM [58] (999962)) (R35ACS_2704 ++ 49 :: extra)) = some (R35ACA_2704, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999962)) R35ACS_2704 49 R35ACA_2704 R35Ahclosed_2704

def R35ACS_2705 : List Nat := [49, 48, 54, 57]
def R35ACA_2705 : (Nat) := (1069)
theorem R35Ahclosed_2705 : (cNat 999962 (R35ACS_2705 ++ [44])) = some (R35ACA_2705, [44]) := by rfl
theorem hlift_R35A_2705 : ∀ extra : List Nat, (cNat 999962 (R35ACS_2705 ++ 44 :: extra)) = some (R35ACA_2705, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999962) R35ACS_2705 44 R35ACA_2705 R35Ahclosed_2705

def R35ACS_2706 : List Nat := [44]
def R35ACA_2706 : (Unit) := (())
theorem R35Ahclosed_2706 : ((sExpectLitM [44] (999962)) (R35ACS_2706 ++ [34])) = some (R35ACA_2706, [34]) := by rfl
theorem hlift_R35A_2706 : ∀ extra : List Nat, ((sExpectLitM [44] (999962)) (R35ACS_2706 ++ 34 :: extra)) = some (R35ACA_2706, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999962)) R35ACS_2706 34 R35ACA_2706 R35Ahclosed_2706

def R35ACS_2707 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_2707 : (Unit) := (())
theorem R35Ahclosed_2707 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999962)) (R35ACS_2707 ++ [58])) = some (R35ACA_2707, [58]) := by rfl
theorem hlift_R35A_2707 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999962)) (R35ACS_2707 ++ 58 :: extra)) = some (R35ACA_2707, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999962)) R35ACS_2707 58 R35ACA_2707 R35Ahclosed_2707

def R35ACS_2708 : List Nat := [58]
def R35ACA_2708 : (Unit) := (())
theorem R35Ahclosed_2708 : ((sExpectLitM [58] (999962)) (R35ACS_2708 ++ [123])) = some (R35ACA_2708, [123]) := by rfl
theorem hlift_R35A_2708 : ∀ extra : List Nat, ((sExpectLitM [58] (999962)) (R35ACS_2708 ++ 123 :: extra)) = some (R35ACA_2708, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999962)) R35ACS_2708 123 R35ACA_2708 R35Ahclosed_2708

def R35ACS_2709 : List Nat := []
def R35ACA_2709 : (Unit) := (())
theorem R35Ahclosed_2709 : ((sSkipWsM (999961)) (R35ACS_2709 ++ [123])) = some (R35ACA_2709, [123]) := by rfl
theorem hlift_R35A_2709 : ∀ extra : List Nat, ((sSkipWsM (999961)) (R35ACS_2709 ++ 123 :: extra)) = some (R35ACA_2709, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999961)) R35ACS_2709 123 R35ACA_2709 R35Ahclosed_2709

def R35ACS_2710 : List Nat := [123]
def R35ACA_2710 : (Unit) := (())
theorem R35Ahclosed_2710 : ((sExpectLitM [123] (999961)) (R35ACS_2710 ++ [34])) = some (R35ACA_2710, [34]) := by rfl
theorem hlift_R35A_2710 : ∀ extra : List Nat, ((sExpectLitM [123] (999961)) (R35ACS_2710 ++ 34 :: extra)) = some (R35ACA_2710, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999961)) R35ACS_2710 34 R35ACA_2710 R35Ahclosed_2710

def R35ACS_2711 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_2711 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_2711 : (cStrBytes 999961 (R35ACS_2711 ++ [58])) = some (R35ACA_2711, [58]) := by rfl
theorem hlift_R35A_2711 : ∀ extra : List Nat, (cStrBytes 999961 (R35ACS_2711 ++ 58 :: extra)) = some (R35ACA_2711, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999961) R35ACS_2711 58 R35ACA_2711 R35Ahclosed_2711

def R35ACS_2712 : List Nat := [58]
def R35ACA_2712 : (Unit) := (())
theorem R35Ahclosed_2712 : ((sExpectLitM [58] (999961)) (R35ACS_2712 ++ [123])) = some (R35ACA_2712, [123]) := by rfl
theorem hlift_R35A_2712 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_2712 ++ 123 :: extra)) = some (R35ACA_2712, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_2712 123 R35ACA_2712 R35Ahclosed_2712

def R35ACS_2713 : List Nat := [123]
def R35ACA_2713 : (Unit) := (())
theorem R35Ahclosed_2713 : ((sExpectLitM [123] (999961)) (R35ACS_2713 ++ [34])) = some (R35ACA_2713, [34]) := by rfl
theorem hlift_R35A_2713 : ∀ extra : List Nat, ((sExpectLitM [123] (999961)) (R35ACS_2713 ++ 34 :: extra)) = some (R35ACA_2713, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999961)) R35ACS_2713 34 R35ACA_2713 R35Ahclosed_2713

def R35ACS_2714 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_2714 : (Unit) := (())
theorem R35Ahclosed_2714 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999961)) (R35ACS_2714 ++ [58])) = some (R35ACA_2714, [58]) := by rfl
theorem hlift_R35A_2714 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999961)) (R35ACS_2714 ++ 58 :: extra)) = some (R35ACA_2714, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999961)) R35ACS_2714 58 R35ACA_2714 R35Ahclosed_2714

def R35ACS_2715 : List Nat := [58]
def R35ACA_2715 : (Unit) := (())
theorem R35Ahclosed_2715 : ((sExpectLitM [58] (999961)) (R35ACS_2715 ++ [123])) = some (R35ACA_2715, [123]) := by rfl
theorem hlift_R35A_2715 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_2715 ++ 123 :: extra)) = some (R35ACA_2715, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_2715 123 R35ACA_2715 R35Ahclosed_2715

def R35ACS_2716 : List Nat := [123]
def R35ACA_2716 : (Unit) := (())
theorem R35Ahclosed_2716 : ((sExpectLitM [123] (999961)) (R35ACS_2716 ++ [34])) = some (R35ACA_2716, [34]) := by rfl
theorem hlift_R35A_2716 : ∀ extra : List Nat, ((sExpectLitM [123] (999961)) (R35ACS_2716 ++ 34 :: extra)) = some (R35ACA_2716, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999961)) R35ACS_2716 34 R35ACA_2716 R35Ahclosed_2716

def R35ACS_2717 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_2717 : (Unit) := (())
theorem R35Ahclosed_2717 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999961)) (R35ACS_2717 ++ [58])) = some (R35ACA_2717, [58]) := by rfl
theorem hlift_R35A_2717 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999961)) (R35ACS_2717 ++ 58 :: extra)) = some (R35ACA_2717, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999961)) R35ACS_2717 58 R35ACA_2717 R35Ahclosed_2717

def R35ACS_2718 : List Nat := [58]
def R35ACA_2718 : (Unit) := (())
theorem R35Ahclosed_2718 : ((sExpectLitM [58] (999961)) (R35ACS_2718 ++ [123])) = some (R35ACA_2718, [123]) := by rfl
theorem hlift_R35A_2718 : ∀ extra : List Nat, ((sExpectLitM [58] (999961)) (R35ACS_2718 ++ 123 :: extra)) = some (R35ACA_2718, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999961)) R35ACS_2718 123 R35ACA_2718 R35Ahclosed_2718

def R35ACS_2719 : List Nat := [123, 34, 86, 97, 108, 117, 101, 34, 58, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 56, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 125]
def R35ACA_2719 : (CScrutinee) := ((CScrutinee.csVal (COperand.coMove (CPlace.mk 18 []))))
theorem R35Ahclosed_2719 : (cScr 999961 (R35ACS_2719 ++ [44])) = some (R35ACA_2719, [44]) := by rfl
theorem hlift_R35A_2719 : ∀ extra : List Nat, (cScr 999961 (R35ACS_2719 ++ 44 :: extra)) = some (R35ACA_2719, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999961) R35ACS_2719 44 R35ACA_2719 R35Ahclosed_2719

end MirAlloc
