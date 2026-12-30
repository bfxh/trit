import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2912 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_2912 : (Unit) := (())
theorem R35Ahclosed_2912 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999935)) (R35ACS_2912 ++ [58])) = some (R35ACA_2912, [58]) := by rfl
theorem hlift_R35A_2912 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999935)) (R35ACS_2912 ++ 58 :: extra)) = some (R35ACA_2912, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999935)) R35ACS_2912 58 R35ACA_2912 R35Ahclosed_2912

def R35ACS_2913 : List Nat := [58]
def R35ACA_2913 : (Unit) := (())
theorem R35Ahclosed_2913 : ((sExpectLitM [58] (999935)) (R35ACS_2913 ++ [123])) = some (R35ACA_2913, [123]) := by rfl
theorem hlift_R35A_2913 : ∀ extra : List Nat, ((sExpectLitM [58] (999935)) (R35ACS_2913 ++ 123 :: extra)) = some (R35ACA_2913, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999935)) R35ACS_2913 123 R35ACA_2913 R35Ahclosed_2913

def R35ACS_2914 : List Nat := []
def R35ACA_2914 : (Unit) := (())
theorem R35Ahclosed_2914 : ((sSkipWsM (999934)) (R35ACS_2914 ++ [123])) = some (R35ACA_2914, [123]) := by rfl
theorem hlift_R35A_2914 : ∀ extra : List Nat, ((sSkipWsM (999934)) (R35ACS_2914 ++ 123 :: extra)) = some (R35ACA_2914, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999934)) R35ACS_2914 123 R35ACA_2914 R35Ahclosed_2914

def R35ACS_2915 : List Nat := [123]
def R35ACA_2915 : (Unit) := (())
theorem R35Ahclosed_2915 : ((sExpectLitM [123] (999934)) (R35ACS_2915 ++ [34])) = some (R35ACA_2915, [34]) := by rfl
theorem hlift_R35A_2915 : ∀ extra : List Nat, ((sExpectLitM [123] (999934)) (R35ACS_2915 ++ 34 :: extra)) = some (R35ACA_2915, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999934)) R35ACS_2915 34 R35ACA_2915 R35Ahclosed_2915

def R35ACS_2916 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_2916 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_2916 : (cStrBytes 999934 (R35ACS_2916 ++ [58])) = some (R35ACA_2916, [58]) := by rfl
theorem hlift_R35A_2916 : ∀ extra : List Nat, (cStrBytes 999934 (R35ACS_2916 ++ 58 :: extra)) = some (R35ACA_2916, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999934) R35ACS_2916 58 R35ACA_2916 R35Ahclosed_2916

def R35ACS_2917 : List Nat := [58]
def R35ACA_2917 : (Unit) := (())
theorem R35Ahclosed_2917 : ((sExpectLitM [58] (999934)) (R35ACS_2917 ++ [123])) = some (R35ACA_2917, [123]) := by rfl
theorem hlift_R35A_2917 : ∀ extra : List Nat, ((sExpectLitM [58] (999934)) (R35ACS_2917 ++ 123 :: extra)) = some (R35ACA_2917, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999934)) R35ACS_2917 123 R35ACA_2917 R35Ahclosed_2917

def R35ACS_2918 : List Nat := [123]
def R35ACA_2918 : (Unit) := (())
theorem R35Ahclosed_2918 : ((sExpectLitM [123] (999934)) (R35ACS_2918 ++ [34])) = some (R35ACA_2918, [34]) := by rfl
theorem hlift_R35A_2918 : ∀ extra : List Nat, ((sExpectLitM [123] (999934)) (R35ACS_2918 ++ 34 :: extra)) = some (R35ACA_2918, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999934)) R35ACS_2918 34 R35ACA_2918 R35Ahclosed_2918

def R35ACS_2919 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_2919 : (Unit) := (())
theorem R35Ahclosed_2919 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999934)) (R35ACS_2919 ++ [58])) = some (R35ACA_2919, [58]) := by rfl
theorem hlift_R35A_2919 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999934)) (R35ACS_2919 ++ 58 :: extra)) = some (R35ACA_2919, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999934)) R35ACS_2919 58 R35ACA_2919 R35Ahclosed_2919

def R35ACS_2920 : List Nat := [58]
def R35ACA_2920 : (Unit) := (())
theorem R35Ahclosed_2920 : ((sExpectLitM [58] (999934)) (R35ACS_2920 ++ [123])) = some (R35ACA_2920, [123]) := by rfl
theorem hlift_R35A_2920 : ∀ extra : List Nat, ((sExpectLitM [58] (999934)) (R35ACS_2920 ++ 123 :: extra)) = some (R35ACA_2920, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999934)) R35ACS_2920 123 R35ACA_2920 R35Ahclosed_2920

def R35ACS_2921 : List Nat := [123]
def R35ACA_2921 : (Unit) := (())
theorem R35Ahclosed_2921 : ((sExpectLitM [123] (999934)) (R35ACS_2921 ++ [34])) = some (R35ACA_2921, [34]) := by rfl
theorem hlift_R35A_2921 : ∀ extra : List Nat, ((sExpectLitM [123] (999934)) (R35ACS_2921 ++ 34 :: extra)) = some (R35ACA_2921, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999934)) R35ACS_2921 34 R35ACA_2921 R35Ahclosed_2921

def R35ACS_2922 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_2922 : (Unit) := (())
theorem R35Ahclosed_2922 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999934)) (R35ACS_2922 ++ [58])) = some (R35ACA_2922, [58]) := by rfl
theorem hlift_R35A_2922 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999934)) (R35ACS_2922 ++ 58 :: extra)) = some (R35ACA_2922, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999934)) R35ACS_2922 58 R35ACA_2922 R35Ahclosed_2922

def R35ACS_2923 : List Nat := [58]
def R35ACA_2923 : (Unit) := (())
theorem R35Ahclosed_2923 : ((sExpectLitM [58] (999934)) (R35ACS_2923 ++ [123])) = some (R35ACA_2923, [123]) := by rfl
theorem hlift_R35A_2923 : ∀ extra : List Nat, ((sExpectLitM [58] (999934)) (R35ACS_2923 ++ 123 :: extra)) = some (R35ACA_2923, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999934)) R35ACS_2923 123 R35ACA_2923 R35Ahclosed_2923

def R35ACS_2924 : List Nat := [123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 50, 55, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 125]
def R35ACA_2924 : (CScrutinee) := ((CScrutinee.csDisc (CPlace.mk 27 [])))
theorem R35Ahclosed_2924 : (cScr 999934 (R35ACS_2924 ++ [44])) = some (R35ACA_2924, [44]) := by rfl
theorem hlift_R35A_2924 : ∀ extra : List Nat, (cScr 999934 (R35ACS_2924 ++ 44 :: extra)) = some (R35ACA_2924, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999934) R35ACS_2924 44 R35ACA_2924 R35Ahclosed_2924

def R35ACS_2925 : List Nat := [44]
def R35ACA_2925 : (Unit) := (())
theorem R35Ahclosed_2925 : ((sExpectLitM [44] (999934)) (R35ACS_2925 ++ [34])) = some (R35ACA_2925, [34]) := by rfl
theorem hlift_R35A_2925 : ∀ extra : List Nat, ((sExpectLitM [44] (999934)) (R35ACS_2925 ++ 34 :: extra)) = some (R35ACA_2925, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999934)) R35ACS_2925 34 R35ACA_2925 R35Ahclosed_2925

def R35ACS_2926 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_2926 : (Unit) := (())
theorem R35Ahclosed_2926 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934)) (R35ACS_2926 ++ [58])) = some (R35ACA_2926, [58]) := by rfl
theorem hlift_R35A_2926 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934)) (R35ACS_2926 ++ 58 :: extra)) = some (R35ACA_2926, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934)) R35ACS_2926 58 R35ACA_2926 R35Ahclosed_2926

def R35ACS_2927 : List Nat := [58]
def R35ACA_2927 : (Unit) := (())
theorem R35Ahclosed_2927 : ((sExpectLitM [58] (999934)) (R35ACS_2927 ++ [91])) = some (R35ACA_2927, [91]) := by rfl
theorem hlift_R35A_2927 : ∀ extra : List Nat, ((sExpectLitM [58] (999934)) (R35ACS_2927 ++ 91 :: extra)) = some (R35ACA_2927, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999934)) R35ACS_2927 91 R35ACA_2927 R35Ahclosed_2927

end MirAlloc
