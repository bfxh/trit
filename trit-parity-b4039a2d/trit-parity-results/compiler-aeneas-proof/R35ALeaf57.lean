import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_912 : List Nat := [58]
def R35ACA_912 : (Unit) := (())
theorem R35Ahclosed_912 : ((sExpectLitM [58] (999932)) (R35ACS_912 ++ [123])) = some (R35ACA_912, [123]) := by rfl
theorem hlift_R35A_912 : ∀ extra : List Nat, ((sExpectLitM [58] (999932)) (R35ACS_912 ++ 123 :: extra)) = some (R35ACA_912, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999932)) R35ACS_912 123 R35ACA_912 R35Ahclosed_912

def R35ACS_913 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_913 : (Unit) := (())
theorem R35Ahclosed_913 : (cSkipVal 999932 (R35ACS_913 ++ [44])) = some (R35ACA_913, [44]) := by rfl
theorem hlift_R35A_913 : ∀ extra : List Nat, (cSkipVal 999932 (R35ACS_913 ++ 44 :: extra)) = some (R35ACA_913, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999932) R35ACS_913 44 R35ACA_913 R35Ahclosed_913

def R35ACS_914 : List Nat := [44]
def R35ACA_914 : (Unit) := (())
theorem R35Ahclosed_914 : ((sExpectLitM [44] (999932)) (R35ACS_914 ++ [34])) = some (R35ACA_914, [34]) := by rfl
theorem hlift_R35A_914 : ∀ extra : List Nat, ((sExpectLitM [44] (999932)) (R35ACS_914 ++ 34 :: extra)) = some (R35ACA_914, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999932)) R35ACS_914 34 R35ACA_914 R35Ahclosed_914

def R35ACS_915 : List Nat := [34, 105, 100, 34]
def R35ACA_915 : (Unit) := (())
theorem R35Ahclosed_915 : ((sExpectLitM [34, 105, 100, 34] (999932)) (R35ACS_915 ++ [58])) = some (R35ACA_915, [58]) := by rfl
theorem hlift_R35A_915 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999932)) (R35ACS_915 ++ 58 :: extra)) = some (R35ACA_915, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999932)) R35ACS_915 58 R35ACA_915 R35Ahclosed_915

def R35ACS_916 : List Nat := [58]
def R35ACA_916 : (Unit) := (())
theorem R35Ahclosed_916 : ((sExpectLitM [58] (999932)) (R35ACS_916 ++ [53])) = some (R35ACA_916, [53]) := by rfl
theorem hlift_R35A_916 : ∀ extra : List Nat, ((sExpectLitM [58] (999932)) (R35ACS_916 ++ 53 :: extra)) = some (R35ACA_916, 53 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999932)) R35ACS_916 53 R35ACA_916 R35Ahclosed_916

def R35ACS_917 : List Nat := [53, 50]
def R35ACA_917 : (Nat) := (52)
theorem R35Ahclosed_917 : (cNat 999932 (R35ACS_917 ++ [44])) = some (R35ACA_917, [44]) := by rfl
theorem hlift_R35A_917 : ∀ extra : List Nat, (cNat 999932 (R35ACS_917 ++ 44 :: extra)) = some (R35ACA_917, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999932) R35ACS_917 44 R35ACA_917 R35Ahclosed_917

def R35ACS_918 : List Nat := [44]
def R35ACA_918 : (Unit) := (())
theorem R35Ahclosed_918 : ((sExpectLitM [44] (999932)) (R35ACS_918 ++ [34])) = some (R35ACA_918, [34]) := by rfl
theorem hlift_R35A_918 : ∀ extra : List Nat, ((sExpectLitM [44] (999932)) (R35ACS_918 ++ 34 :: extra)) = some (R35ACA_918, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999932)) R35ACS_918 34 R35ACA_918 R35Ahclosed_918

def R35ACS_919 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_919 : (Unit) := (())
theorem R35Ahclosed_919 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999932)) (R35ACS_919 ++ [58])) = some (R35ACA_919, [58]) := by rfl
theorem hlift_R35A_919 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999932)) (R35ACS_919 ++ 58 :: extra)) = some (R35ACA_919, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999932)) R35ACS_919 58 R35ACA_919 R35Ahclosed_919

def R35ACS_920 : List Nat := [58]
def R35ACA_920 : (Unit) := (())
theorem R35Ahclosed_920 : ((sExpectLitM [58] (999932)) (R35ACS_920 ++ [91])) = some (R35ACA_920, [91]) := by rfl
theorem hlift_R35A_920 : ∀ extra : List Nat, ((sExpectLitM [58] (999932)) (R35ACS_920 ++ 91 :: extra)) = some (R35ACA_920, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999932)) R35ACS_920 91 R35ACA_920 R35Ahclosed_920

def R35ACS_921 : List Nat := [91]
def R35ACA_921 : (Unit) := (())
theorem R35Ahclosed_921 : ((sExpectLitM [91] (999932)) (R35ACS_921 ++ [123])) = some (R35ACA_921, [123]) := by rfl
theorem hlift_R35A_921 : ∀ extra : List Nat, ((sExpectLitM [91] (999932)) (R35ACS_921 ++ 123 :: extra)) = some (R35ACA_921, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999932)) R35ACS_921 123 R35ACA_921 R35Ahclosed_921

def R35ACS_922 : List Nat := []
def R35ACA_922 : (Unit) := (())
theorem R35Ahclosed_922 : (sSkipWsM 999931 (R35ACS_922 ++ [123])) = some (R35ACA_922, [123]) := by rfl
theorem hlift_R35A_922 : ∀ extra : List Nat, (sSkipWsM 999931 (R35ACS_922 ++ 123 :: extra)) = some (R35ACA_922, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999931) R35ACS_922 123 R35ACA_922 R35Ahclosed_922

def R35ACS_923 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 54, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 114, 101, 97, 107, 34, 58, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_923 : (CStmt) := ((CStmt.mk 266 (CStKind.ckBreak 0)))
theorem R35Ahclosed_923 : (cStmt 999931 (R35ACS_923 ++ [93])) = some (R35ACA_923, [93]) := by rfl
theorem hlift_R35A_923 : ∀ extra : List Nat, (cStmt 999931 (R35ACS_923 ++ 93 :: extra)) = some (R35ACA_923, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999931) R35ACS_923 93 R35ACA_923 R35Ahclosed_923

def R35ACS_924 : List Nat := []
def R35ACA_924 : (Unit) := (())
theorem R35Ahclosed_924 : (sSkipWsM 999931 (R35ACS_924 ++ [93])) = some (R35ACA_924, [93]) := by rfl
theorem hlift_R35A_924 : ∀ extra : List Nat, (sSkipWsM 999931 (R35ACS_924 ++ 93 :: extra)) = some (R35ACA_924, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999931) R35ACS_924 93 R35ACA_924 R35Ahclosed_924

def R35ACS_925 : List Nat := [125]
def R35ACA_925 : (Unit) := (())
theorem R35Ahclosed_925 : ((sExpectLitM [125] (999932)) (R35ACS_925 ++ [44])) = some (R35ACA_925, [44]) := by rfl
theorem hlift_R35A_925 : ∀ extra : List Nat, ((sExpectLitM [125] (999932)) (R35ACS_925 ++ 44 :: extra)) = some (R35ACA_925, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999932)) R35ACS_925 44 R35ACA_925 R35Ahclosed_925

def R35ACS_926 : List Nat := []
def R35ACA_926 : (Unit) := (())
theorem R35Ahclosed_926 : (sSkipWsM 999933 (R35ACS_926 ++ [44])) = some (R35ACA_926, [44]) := by rfl
theorem hlift_R35A_926 : ∀ extra : List Nat, (sSkipWsM 999933 (R35ACS_926 ++ 44 :: extra)) = some (R35ACA_926, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999933) R35ACS_926 44 R35ACA_926 R35Ahclosed_926

def R35ACS_927 : List Nat := []
def R35ACA_927 : (Unit) := (())
theorem R35Ahclosed_927 : (sSkipWsM 999932 (R35ACS_927 ++ [123])) = some (R35ACA_927, [123]) := by rfl
theorem hlift_R35A_927 : ∀ extra : List Nat, (sSkipWsM 999932 (R35ACS_927 ++ 123 :: extra)) = some (R35ACA_927, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999932) R35ACS_927 123 R35ACA_927 R35Ahclosed_927

end MirAlloc
