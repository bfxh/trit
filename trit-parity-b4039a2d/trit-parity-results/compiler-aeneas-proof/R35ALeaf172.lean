import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2752 : List Nat := []
def R35ACA_2752 : (Unit) := (())
theorem R35Ahclosed_2752 : (sSkipWsM 999959 (R35ACS_2752 ++ [123])) = some (R35ACA_2752, [123]) := by rfl
theorem hlift_R35A_2752 : ∀ extra : List Nat, (sSkipWsM 999959 (R35ACS_2752 ++ 123 :: extra)) = some (R35ACA_2752, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999959) R35ACS_2752 123 R35ACA_2752 R35Ahclosed_2752

def R35ACS_2753 : List Nat := [123]
def R35ACA_2753 : (Unit) := (())
theorem R35Ahclosed_2753 : ((sExpectLitM [123] (999958)) (R35ACS_2753 ++ [34])) = some (R35ACA_2753, [34]) := by rfl
theorem hlift_R35A_2753 : ∀ extra : List Nat, ((sExpectLitM [123] (999958)) (R35ACS_2753 ++ 34 :: extra)) = some (R35ACA_2753, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999958)) R35ACS_2753 34 R35ACA_2753 R35Ahclosed_2753

def R35ACS_2754 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_2754 : (Unit) := (())
theorem R35Ahclosed_2754 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999958)) (R35ACS_2754 ++ [58])) = some (R35ACA_2754, [58]) := by rfl
theorem hlift_R35A_2754 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999958)) (R35ACS_2754 ++ 58 :: extra)) = some (R35ACA_2754, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999958)) R35ACS_2754 58 R35ACA_2754 R35Ahclosed_2754

def R35ACS_2755 : List Nat := [58]
def R35ACA_2755 : (Unit) := (())
theorem R35Ahclosed_2755 : ((sExpectLitM [58] (999958)) (R35ACS_2755 ++ [123])) = some (R35ACA_2755, [123]) := by rfl
theorem hlift_R35A_2755 : ∀ extra : List Nat, ((sExpectLitM [58] (999958)) (R35ACS_2755 ++ 123 :: extra)) = some (R35ACA_2755, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999958)) R35ACS_2755 123 R35ACA_2755 R35Ahclosed_2755

def R35ACS_2756 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 49, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 53, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2756 : (Unit) := (())
theorem R35Ahclosed_2756 : (cSkipVal 999958 (R35ACS_2756 ++ [44])) = some (R35ACA_2756, [44]) := by rfl
theorem hlift_R35A_2756 : ∀ extra : List Nat, (cSkipVal 999958 (R35ACS_2756 ++ 44 :: extra)) = some (R35ACA_2756, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999958) R35ACS_2756 44 R35ACA_2756 R35Ahclosed_2756

def R35ACS_2757 : List Nat := [44]
def R35ACA_2757 : (Unit) := (())
theorem R35Ahclosed_2757 : ((sExpectLitM [44] (999958)) (R35ACS_2757 ++ [34])) = some (R35ACA_2757, [34]) := by rfl
theorem hlift_R35A_2757 : ∀ extra : List Nat, ((sExpectLitM [44] (999958)) (R35ACS_2757 ++ 34 :: extra)) = some (R35ACA_2757, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999958)) R35ACS_2757 34 R35ACA_2757 R35Ahclosed_2757

def R35ACS_2758 : List Nat := [34, 105, 100, 34]
def R35ACA_2758 : (Unit) := (())
theorem R35Ahclosed_2758 : ((sExpectLitM [34, 105, 100, 34] (999958)) (R35ACS_2758 ++ [58])) = some (R35ACA_2758, [58]) := by rfl
theorem hlift_R35A_2758 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999958)) (R35ACS_2758 ++ 58 :: extra)) = some (R35ACA_2758, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999958)) R35ACS_2758 58 R35ACA_2758 R35Ahclosed_2758

def R35ACS_2759 : List Nat := [58]
def R35ACA_2759 : (Unit) := (())
theorem R35Ahclosed_2759 : ((sExpectLitM [58] (999958)) (R35ACS_2759 ++ [50])) = some (R35ACA_2759, [50]) := by rfl
theorem hlift_R35A_2759 : ∀ extra : List Nat, ((sExpectLitM [58] (999958)) (R35ACS_2759 ++ 50 :: extra)) = some (R35ACA_2759, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999958)) R35ACS_2759 50 R35ACA_2759 R35Ahclosed_2759

def R35ACS_2760 : List Nat := [50, 48, 48]
def R35ACA_2760 : (Nat) := (200)
theorem R35Ahclosed_2760 : (cNat 999958 (R35ACS_2760 ++ [44])) = some (R35ACA_2760, [44]) := by rfl
theorem hlift_R35A_2760 : ∀ extra : List Nat, (cNat 999958 (R35ACS_2760 ++ 44 :: extra)) = some (R35ACA_2760, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999958) R35ACS_2760 44 R35ACA_2760 R35Ahclosed_2760

def R35ACS_2761 : List Nat := [44]
def R35ACA_2761 : (Unit) := (())
theorem R35Ahclosed_2761 : ((sExpectLitM [44] (999958)) (R35ACS_2761 ++ [34])) = some (R35ACA_2761, [34]) := by rfl
theorem hlift_R35A_2761 : ∀ extra : List Nat, ((sExpectLitM [44] (999958)) (R35ACS_2761 ++ 34 :: extra)) = some (R35ACA_2761, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999958)) R35ACS_2761 34 R35ACA_2761 R35Ahclosed_2761

def R35ACS_2762 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_2762 : (Unit) := (())
theorem R35Ahclosed_2762 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999958)) (R35ACS_2762 ++ [58])) = some (R35ACA_2762, [58]) := by rfl
theorem hlift_R35A_2762 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999958)) (R35ACS_2762 ++ 58 :: extra)) = some (R35ACA_2762, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999958)) R35ACS_2762 58 R35ACA_2762 R35Ahclosed_2762

def R35ACS_2763 : List Nat := [58]
def R35ACA_2763 : (Unit) := (())
theorem R35Ahclosed_2763 : ((sExpectLitM [58] (999958)) (R35ACS_2763 ++ [91])) = some (R35ACA_2763, [91]) := by rfl
theorem hlift_R35A_2763 : ∀ extra : List Nat, ((sExpectLitM [58] (999958)) (R35ACS_2763 ++ 91 :: extra)) = some (R35ACA_2763, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999958)) R35ACS_2763 91 R35ACA_2763 R35Ahclosed_2763

def R35ACS_2764 : List Nat := [91]
def R35ACA_2764 : (Unit) := (())
theorem R35Ahclosed_2764 : ((sExpectLitM [91] (999958)) (R35ACS_2764 ++ [123])) = some (R35ACA_2764, [123]) := by rfl
theorem hlift_R35A_2764 : ∀ extra : List Nat, ((sExpectLitM [91] (999958)) (R35ACS_2764 ++ 123 :: extra)) = some (R35ACA_2764, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999958)) R35ACS_2764 123 R35ACA_2764 R35Ahclosed_2764

def R35ACS_2765 : List Nat := []
def R35ACA_2765 : (Unit) := (())
theorem R35Ahclosed_2765 : (sSkipWsM 999957 (R35ACS_2765 ++ [123])) = some (R35ACA_2765, [123]) := by rfl
theorem hlift_R35A_2765 : ∀ extra : List Nat, (sSkipWsM 999957 (R35ACS_2765 ++ 123 :: extra)) = some (R35ACA_2765, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999957) R35ACS_2765 123 R35ACA_2765 R35Ahclosed_2765

def R35ACS_2766 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 52, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 52, 44, 34, 99, 111, 108, 34, 58, 53, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 48, 50, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 49, 57, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2766 : (CStmt) := ((CStmt.mk 1027 (CStKind.ckStorageLive 19)))
theorem R35Ahclosed_2766 : (cStmt 999957 (R35ACS_2766 ++ [44])) = some (R35ACA_2766, [44]) := by rfl
theorem hlift_R35A_2766 : ∀ extra : List Nat, (cStmt 999957 (R35ACS_2766 ++ 44 :: extra)) = some (R35ACA_2766, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999957) R35ACS_2766 44 R35ACA_2766 R35Ahclosed_2766

def R35ACS_2767 : List Nat := []
def R35ACA_2767 : (Unit) := (())
theorem R35Ahclosed_2767 : (sSkipWsM 999957 (R35ACS_2767 ++ [44])) = some (R35ACA_2767, [44]) := by rfl
theorem hlift_R35A_2767 : ∀ extra : List Nat, (sSkipWsM 999957 (R35ACS_2767 ++ 44 :: extra)) = some (R35ACA_2767, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999957) R35ACS_2767 44 R35ACA_2767 R35Ahclosed_2767

end MirAlloc
