import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3856 : List Nat := []
def R35ACA_3856 : (Unit) := (())
theorem R35Ahclosed_3856 : (sSkipWsM 999836 (R35ACS_3856 ++ [44])) = some (R35ACA_3856, [44]) := by rfl
theorem hlift_R35A_3856 : ∀ extra : List Nat, (sSkipWsM 999836 (R35ACS_3856 ++ 44 :: extra)) = some (R35ACA_3856, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999836) R35ACS_3856 44 R35ACA_3856 R35Ahclosed_3856

def R35ACS_3857 : List Nat := []
def R35ACA_3857 : (Unit) := (())
theorem R35Ahclosed_3857 : (sSkipWsM 999835 (R35ACS_3857 ++ [123])) = some (R35ACA_3857, [123]) := by rfl
theorem hlift_R35A_3857 : ∀ extra : List Nat, (sSkipWsM 999835 (R35ACS_3857 ++ 123 :: extra)) = some (R35ACA_3857, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999835) R35ACS_3857 123 R35ACA_3857 R35Ahclosed_3857

def R35ACS_3858 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 54, 48, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3858 : (CStmt) := ((CStmt.mk 1602 (CStKind.ckStorageDead 27)))
theorem R35Ahclosed_3858 : (cStmt 999835 (R35ACS_3858 ++ [44])) = some (R35ACA_3858, [44]) := by rfl
theorem hlift_R35A_3858 : ∀ extra : List Nat, (cStmt 999835 (R35ACS_3858 ++ 44 :: extra)) = some (R35ACA_3858, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999835) R35ACS_3858 44 R35ACA_3858 R35Ahclosed_3858

def R35ACS_3859 : List Nat := []
def R35ACA_3859 : (Unit) := (())
theorem R35Ahclosed_3859 : (sSkipWsM 999835 (R35ACS_3859 ++ [44])) = some (R35ACA_3859, [44]) := by rfl
theorem hlift_R35A_3859 : ∀ extra : List Nat, (sSkipWsM 999835 (R35ACS_3859 ++ 44 :: extra)) = some (R35ACA_3859, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999835) R35ACS_3859 44 R35ACA_3859 R35Ahclosed_3859

def R35ACS_3860 : List Nat := []
def R35ACA_3860 : (Unit) := (())
theorem R35Ahclosed_3860 : (sSkipWsM 999834 (R35ACS_3860 ++ [123])) = some (R35ACA_3860, [123]) := by rfl
theorem hlift_R35A_3860 : ∀ extra : List Nat, (sSkipWsM 999834 (R35ACS_3860 ++ 123 :: extra)) = some (R35ACA_3860, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999834) R35ACS_3860 123 R35ACA_3860 R35Ahclosed_3860

def R35ACS_3861 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 54, 48, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 67, 111, 110, 116, 105, 110, 117, 101, 34, 58, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3861 : (CStmt) := ((CStmt.mk 1605 (CStKind.ckContinue 0)))
theorem R35Ahclosed_3861 : (cStmt 999834 (R35ACS_3861 ++ [93])) = some (R35ACA_3861, [93]) := by rfl
theorem hlift_R35A_3861 : ∀ extra : List Nat, (cStmt 999834 (R35ACS_3861 ++ 93 :: extra)) = some (R35ACA_3861, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999834) R35ACS_3861 93 R35ACA_3861 R35Ahclosed_3861

def R35ACS_3862 : List Nat := []
def R35ACA_3862 : (Unit) := (())
theorem R35Ahclosed_3862 : (sSkipWsM 999834 (R35ACS_3862 ++ [93])) = some (R35ACA_3862, [93]) := by rfl
theorem hlift_R35A_3862 : ∀ extra : List Nat, (sSkipWsM 999834 (R35ACS_3862 ++ 93 :: extra)) = some (R35ACA_3862, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999834) R35ACS_3862 93 R35ACA_3862 R35Ahclosed_3862

def R35ACS_3863 : List Nat := [125]
def R35ACA_3863 : (Unit) := (())
theorem R35Ahclosed_3863 : ((sExpectLitM [125] (999944)) (R35ACS_3863 ++ [125])) = some (R35ACA_3863, [125]) := by rfl
theorem hlift_R35A_3863 : ∀ extra : List Nat, ((sExpectLitM [125] (999944)) (R35ACS_3863 ++ 125 :: extra)) = some (R35ACA_3863, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999944)) R35ACS_3863 125 R35ACA_3863 R35Ahclosed_3863

def R35ACS_3864 : List Nat := [125]
def R35ACA_3864 : (Unit) := (())
theorem R35Ahclosed_3864 : ((sExpectLitM [125] (999945)) (R35ACS_3864 ++ [44])) = some (R35ACA_3864, [44]) := by rfl
theorem hlift_R35A_3864 : ∀ extra : List Nat, ((sExpectLitM [125] (999945)) (R35ACS_3864 ++ 44 :: extra)) = some (R35ACA_3864, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999945)) R35ACS_3864 44 R35ACA_3864 R35Ahclosed_3864

def R35ACS_3865 : List Nat := [44]
def R35ACA_3865 : (Unit) := (())
theorem R35Ahclosed_3865 : ((sExpectLitM [44] (999946)) (R35ACS_3865 ++ [34])) = some (R35ACA_3865, [34]) := by rfl
theorem hlift_R35A_3865 : ∀ extra : List Nat, ((sExpectLitM [44] (999946)) (R35ACS_3865 ++ 34 :: extra)) = some (R35ACA_3865, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999946)) R35ACS_3865 34 R35ACA_3865 R35Ahclosed_3865

def R35ACS_3866 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_3866 : (Unit) := (())
theorem R35Ahclosed_3866 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999946)) (R35ACS_3866 ++ [58])) = some (R35ACA_3866, [58]) := by rfl
theorem hlift_R35A_3866 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999946)) (R35ACS_3866 ++ 58 :: extra)) = some (R35ACA_3866, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999946)) R35ACS_3866 58 R35ACA_3866 R35Ahclosed_3866

def R35ACS_3867 : List Nat := [58]
def R35ACA_3867 : (Unit) := (())
theorem R35Ahclosed_3867 : ((sExpectLitM [58] (999946)) (R35ACS_3867 ++ [91])) = some (R35ACA_3867, [91]) := by rfl
theorem hlift_R35A_3867 : ∀ extra : List Nat, ((sExpectLitM [58] (999946)) (R35ACS_3867 ++ 91 :: extra)) = some (R35ACA_3867, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999946)) R35ACS_3867 91 R35ACA_3867 R35Ahclosed_3867

def R35ACS_3868 : List Nat := [91, 93]
def R35ACA_3868 : (Unit) := (())
theorem R35Ahclosed_3868 : (cSkipVal 999946 (R35ACS_3868 ++ [125])) = some (R35ACA_3868, [125]) := by rfl
theorem hlift_R35A_3868 : ∀ extra : List Nat, (cSkipVal 999946 (R35ACS_3868 ++ 125 :: extra)) = some (R35ACA_3868, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999946) R35ACS_3868 125 R35ACA_3868 R35Ahclosed_3868

def R35ACS_3869 : List Nat := [125]
def R35ACA_3869 : (Unit) := (())
theorem R35Ahclosed_3869 : ((sExpectLitM [125] (999946)) (R35ACS_3869 ++ [44])) = some (R35ACA_3869, [44]) := by rfl
theorem hlift_R35A_3869 : ∀ extra : List Nat, ((sExpectLitM [125] (999946)) (R35ACS_3869 ++ 44 :: extra)) = some (R35ACA_3869, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999946)) R35ACS_3869 44 R35ACA_3869 R35Ahclosed_3869

def R35ACS_3870 : List Nat := []
def R35ACA_3870 : (Unit) := (())
theorem R35Ahclosed_3870 : (sSkipWsM 999947 (R35ACS_3870 ++ [44])) = some (R35ACA_3870, [44]) := by rfl
theorem hlift_R35A_3870 : ∀ extra : List Nat, (sSkipWsM 999947 (R35ACS_3870 ++ 44 :: extra)) = some (R35ACA_3870, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999947) R35ACS_3870 44 R35ACA_3870 R35Ahclosed_3870

def R35ACS_3871 : List Nat := []
def R35ACA_3871 : (Unit) := (())
theorem R35Ahclosed_3871 : (sSkipWsM 999946 (R35ACS_3871 ++ [123])) = some (R35ACA_3871, [123]) := by rfl
theorem hlift_R35A_3871 : ∀ extra : List Nat, (sSkipWsM 999946 (R35ACS_3871 ++ 123 :: extra)) = some (R35ACA_3871, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999946) R35ACS_3871 123 R35ACA_3871 R35Ahclosed_3871

end MirAlloc
