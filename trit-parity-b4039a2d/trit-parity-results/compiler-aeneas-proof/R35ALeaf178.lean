import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2848 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 49, 50, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 50, 54, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2848 : (CStmt) := ((CStmt.mk 1126 (CStKind.ckStorageLive 26)))
theorem R35Ahclosed_2848 : (cStmt 999949 (R35ACS_2848 ++ [44])) = some (R35ACA_2848, [44]) := by rfl
theorem hlift_R35A_2848 : ∀ extra : List Nat, (cStmt 999949 (R35ACS_2848 ++ 44 :: extra)) = some (R35ACA_2848, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999949) R35ACS_2848 44 R35ACA_2848 R35Ahclosed_2848

def R35ACS_2849 : List Nat := []
def R35ACA_2849 : (Unit) := (())
theorem R35Ahclosed_2849 : (sSkipWsM 999949 (R35ACS_2849 ++ [44])) = some (R35ACA_2849, [44]) := by rfl
theorem hlift_R35A_2849 : ∀ extra : List Nat, (sSkipWsM 999949 (R35ACS_2849 ++ 44 :: extra)) = some (R35ACA_2849, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999949) R35ACS_2849 44 R35ACA_2849 R35Ahclosed_2849

def R35ACS_2850 : List Nat := []
def R35ACA_2850 : (Unit) := (())
theorem R35Ahclosed_2850 : (sSkipWsM 999948 (R35ACS_2850 ++ [123])) = some (R35ACA_2850, [123]) := by rfl
theorem hlift_R35A_2850 : ∀ extra : List Nat, (sSkipWsM 999948 (R35ACS_2850 ++ 123 :: extra)) = some (R35ACA_2850, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999948) R35ACS_2850 123 R35ACA_2850 R35Ahclosed_2850

def R35ACS_2851 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 49, 50, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 50, 54, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 49, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 44, 123, 34, 85, 115, 101, 34, 58, 91, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 50, 50, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 49, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 125, 44, 34, 89, 101, 115, 34, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2851 : (CStmt) := ((CStmt.mk 1127 (CStKind.ckAssign (CPlace.mk 26 []) (CRValue.crUse (COperand.coMove (CPlace.mk 22 []))))))
theorem R35Ahclosed_2851 : (cStmt 999948 (R35ACS_2851 ++ [44])) = some (R35ACA_2851, [44]) := by rfl
theorem hlift_R35A_2851 : ∀ extra : List Nat, (cStmt 999948 (R35ACS_2851 ++ 44 :: extra)) = some (R35ACA_2851, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999948) R35ACS_2851 44 R35ACA_2851 R35Ahclosed_2851

def R35ACS_2852 : List Nat := []
def R35ACA_2852 : (Unit) := (())
theorem R35Ahclosed_2852 : (sSkipWsM 999948 (R35ACS_2852 ++ [44])) = some (R35ACA_2852, [44]) := by rfl
theorem hlift_R35A_2852 : ∀ extra : List Nat, (sSkipWsM 999948 (R35ACS_2852 ++ 44 :: extra)) = some (R35ACA_2852, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999948) R35ACS_2852 44 R35ACA_2852 R35Ahclosed_2852

def R35ACS_2853 : List Nat := []
def R35ACA_2853 : (Unit) := (())
theorem R35Ahclosed_2853 : (sSkipWsM 999947 (R35ACS_2853 ++ [123])) = some (R35ACA_2853, [123]) := by rfl
theorem hlift_R35A_2853 : ∀ extra : List Nat, (sSkipWsM 999947 (R35ACS_2853 ++ 123 :: extra)) = some (R35ACA_2853, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999947) R35ACS_2853 123 R35ACA_2853 R35Ahclosed_2853

def R35ACS_2854 : List Nat := [123]
def R35ACA_2854 : (Unit) := (())
theorem R35Ahclosed_2854 : ((sExpectLitM [123] (999946)) (R35ACS_2854 ++ [34])) = some (R35ACA_2854, [34]) := by rfl
theorem hlift_R35A_2854 : ∀ extra : List Nat, ((sExpectLitM [123] (999946)) (R35ACS_2854 ++ 34 :: extra)) = some (R35ACA_2854, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999946)) R35ACS_2854 34 R35ACA_2854 R35Ahclosed_2854

def R35ACS_2855 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_2855 : (Unit) := (())
theorem R35Ahclosed_2855 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999946)) (R35ACS_2855 ++ [58])) = some (R35ACA_2855, [58]) := by rfl
theorem hlift_R35A_2855 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999946)) (R35ACS_2855 ++ 58 :: extra)) = some (R35ACA_2855, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999946)) R35ACS_2855 58 R35ACA_2855 R35Ahclosed_2855

def R35ACS_2856 : List Nat := [58]
def R35ACA_2856 : (Unit) := (())
theorem R35Ahclosed_2856 : ((sExpectLitM [58] (999946)) (R35ACS_2856 ++ [123])) = some (R35ACA_2856, [123]) := by rfl
theorem hlift_R35A_2856 : ∀ extra : List Nat, ((sExpectLitM [58] (999946)) (R35ACS_2856 ++ 123 :: extra)) = some (R35ACA_2856, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999946)) R35ACS_2856 123 R35ACA_2856 R35Ahclosed_2856

def R35ACS_2857 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2857 : (Unit) := (())
theorem R35Ahclosed_2857 : (cSkipVal 999946 (R35ACS_2857 ++ [44])) = some (R35ACA_2857, [44]) := by rfl
theorem hlift_R35A_2857 : ∀ extra : List Nat, (cSkipVal 999946 (R35ACS_2857 ++ 44 :: extra)) = some (R35ACA_2857, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999946) R35ACS_2857 44 R35ACA_2857 R35Ahclosed_2857

def R35ACS_2858 : List Nat := [44]
def R35ACA_2858 : (Unit) := (())
theorem R35Ahclosed_2858 : ((sExpectLitM [44] (999946)) (R35ACS_2858 ++ [34])) = some (R35ACA_2858, [34]) := by rfl
theorem hlift_R35A_2858 : ∀ extra : List Nat, ((sExpectLitM [44] (999946)) (R35ACS_2858 ++ 34 :: extra)) = some (R35ACA_2858, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999946)) R35ACS_2858 34 R35ACA_2858 R35Ahclosed_2858

def R35ACS_2859 : List Nat := [34, 105, 100, 34]
def R35ACA_2859 : (Unit) := (())
theorem R35Ahclosed_2859 : ((sExpectLitM [34, 105, 100, 34] (999946)) (R35ACS_2859 ++ [58])) = some (R35ACA_2859, [58]) := by rfl
theorem hlift_R35A_2859 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999946)) (R35ACS_2859 ++ 58 :: extra)) = some (R35ACA_2859, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999946)) R35ACS_2859 58 R35ACA_2859 R35Ahclosed_2859

def R35ACS_2860 : List Nat := [58]
def R35ACA_2860 : (Unit) := (())
theorem R35Ahclosed_2860 : ((sExpectLitM [58] (999946)) (R35ACS_2860 ++ [49])) = some (R35ACA_2860, [49]) := by rfl
theorem hlift_R35A_2860 : ∀ extra : List Nat, ((sExpectLitM [58] (999946)) (R35ACS_2860 ++ 49 :: extra)) = some (R35ACA_2860, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999946)) R35ACS_2860 49 R35ACA_2860 R35Ahclosed_2860

def R35ACS_2861 : List Nat := [49, 54, 48, 54]
def R35ACA_2861 : (Nat) := (1606)
theorem R35Ahclosed_2861 : (cNat 999946 (R35ACS_2861 ++ [44])) = some (R35ACA_2861, [44]) := by rfl
theorem hlift_R35A_2861 : ∀ extra : List Nat, (cNat 999946 (R35ACS_2861 ++ 44 :: extra)) = some (R35ACA_2861, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999946) R35ACS_2861 44 R35ACA_2861 R35Ahclosed_2861

def R35ACS_2862 : List Nat := [44]
def R35ACA_2862 : (Unit) := (())
theorem R35Ahclosed_2862 : ((sExpectLitM [44] (999946)) (R35ACS_2862 ++ [34])) = some (R35ACA_2862, [34]) := by rfl
theorem hlift_R35A_2862 : ∀ extra : List Nat, ((sExpectLitM [44] (999946)) (R35ACS_2862 ++ 34 :: extra)) = some (R35ACA_2862, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999946)) R35ACS_2862 34 R35ACA_2862 R35Ahclosed_2862

def R35ACS_2863 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_2863 : (Unit) := (())
theorem R35Ahclosed_2863 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999946)) (R35ACS_2863 ++ [58])) = some (R35ACA_2863, [58]) := by rfl
theorem hlift_R35A_2863 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999946)) (R35ACS_2863 ++ 58 :: extra)) = some (R35ACA_2863, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999946)) R35ACS_2863 58 R35ACA_2863 R35Ahclosed_2863

end MirAlloc
