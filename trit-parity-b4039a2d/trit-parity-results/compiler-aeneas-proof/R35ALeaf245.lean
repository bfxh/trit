import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3920 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_3920 : (Unit) := (())
theorem R35Ahclosed_3920 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999939)) (R35ACS_3920 ++ [58])) = some (R35ACA_3920, [58]) := by rfl
theorem hlift_R35A_3920 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999939)) (R35ACS_3920 ++ 58 :: extra)) = some (R35ACA_3920, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999939)) R35ACS_3920 58 R35ACA_3920 R35Ahclosed_3920

def R35ACS_3921 : List Nat := [58]
def R35ACA_3921 : (Unit) := (())
theorem R35Ahclosed_3921 : ((sExpectLitM [58] (999939)) (R35ACS_3921 ++ [91])) = some (R35ACA_3921, [91]) := by rfl
theorem hlift_R35A_3921 : ∀ extra : List Nat, ((sExpectLitM [58] (999939)) (R35ACS_3921 ++ 91 :: extra)) = some (R35ACA_3921, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999939)) R35ACS_3921 91 R35ACA_3921 R35Ahclosed_3921

def R35ACS_3922 : List Nat := [91]
def R35ACA_3922 : (Unit) := (())
theorem R35Ahclosed_3922 : ((sExpectLitM [91] (999939)) (R35ACS_3922 ++ [123])) = some (R35ACA_3922, [123]) := by rfl
theorem hlift_R35A_3922 : ∀ extra : List Nat, ((sExpectLitM [91] (999939)) (R35ACS_3922 ++ 123 :: extra)) = some (R35ACA_3922, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999939)) R35ACS_3922 123 R35ACA_3922 R35Ahclosed_3922

def R35ACS_3923 : List Nat := []
def R35ACA_3923 : (Unit) := (())
theorem R35Ahclosed_3923 : (sSkipWsM 999938 (R35ACS_3923 ++ [123])) = some (R35ACA_3923, [123]) := by rfl
theorem hlift_R35A_3923 : ∀ extra : List Nat, (sSkipWsM 999938 (R35ACS_3923 ++ 123 :: extra)) = some (R35ACA_3923, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999938) R35ACS_3923 123 R35ACA_3923 R35Ahclosed_3923

def R35ACS_3924 : List Nat := [123]
def R35ACA_3924 : (Unit) := (())
theorem R35Ahclosed_3924 : ((sExpectLitM [123] (999937)) (R35ACS_3924 ++ [34])) = some (R35ACA_3924, [34]) := by rfl
theorem hlift_R35A_3924 : ∀ extra : List Nat, ((sExpectLitM [123] (999937)) (R35ACS_3924 ++ 34 :: extra)) = some (R35ACA_3924, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999937)) R35ACS_3924 34 R35ACA_3924 R35Ahclosed_3924

def R35ACS_3925 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_3925 : (Unit) := (())
theorem R35Ahclosed_3925 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999937)) (R35ACS_3925 ++ [58])) = some (R35ACA_3925, [58]) := by rfl
theorem hlift_R35A_3925 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999937)) (R35ACS_3925 ++ 58 :: extra)) = some (R35ACA_3925, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999937)) R35ACS_3925 58 R35ACA_3925 R35Ahclosed_3925

def R35ACS_3926 : List Nat := [58]
def R35ACA_3926 : (Unit) := (())
theorem R35Ahclosed_3926 : ((sExpectLitM [58] (999937)) (R35ACS_3926 ++ [123])) = some (R35ACA_3926, [123]) := by rfl
theorem hlift_R35A_3926 : ∀ extra : List Nat, ((sExpectLitM [58] (999937)) (R35ACS_3926 ++ 123 :: extra)) = some (R35ACA_3926, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999937)) R35ACS_3926 123 R35ACA_3926 R35Ahclosed_3926

def R35ACS_3927 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 50, 44, 34, 99, 111, 108, 34, 58, 50, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 50, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_3927 : (Unit) := (())
theorem R35Ahclosed_3927 : (cSkipVal 999937 (R35ACS_3927 ++ [44])) = some (R35ACA_3927, [44]) := by rfl
theorem hlift_R35A_3927 : ∀ extra : List Nat, (cSkipVal 999937 (R35ACS_3927 ++ 44 :: extra)) = some (R35ACA_3927, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999937) R35ACS_3927 44 R35ACA_3927 R35Ahclosed_3927

def R35ACS_3928 : List Nat := [44]
def R35ACA_3928 : (Unit) := (())
theorem R35Ahclosed_3928 : ((sExpectLitM [44] (999937)) (R35ACS_3928 ++ [34])) = some (R35ACA_3928, [34]) := by rfl
theorem hlift_R35A_3928 : ∀ extra : List Nat, ((sExpectLitM [44] (999937)) (R35ACS_3928 ++ 34 :: extra)) = some (R35ACA_3928, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999937)) R35ACS_3928 34 R35ACA_3928 R35Ahclosed_3928

def R35ACS_3929 : List Nat := [34, 105, 100, 34]
def R35ACA_3929 : (Unit) := (())
theorem R35Ahclosed_3929 : ((sExpectLitM [34, 105, 100, 34] (999937)) (R35ACS_3929 ++ [58])) = some (R35ACA_3929, [58]) := by rfl
theorem hlift_R35A_3929 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999937)) (R35ACS_3929 ++ 58 :: extra)) = some (R35ACA_3929, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999937)) R35ACS_3929 58 R35ACA_3929 R35Ahclosed_3929

def R35ACS_3930 : List Nat := [58]
def R35ACA_3930 : (Unit) := (())
theorem R35Ahclosed_3930 : ((sExpectLitM [58] (999937)) (R35ACS_3930 ++ [50])) = some (R35ACA_3930, [50]) := by rfl
theorem hlift_R35A_3930 : ∀ extra : List Nat, ((sExpectLitM [58] (999937)) (R35ACS_3930 ++ 50 :: extra)) = some (R35ACA_3930, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999937)) R35ACS_3930 50 R35ACA_3930 R35Ahclosed_3930

def R35ACS_3931 : List Nat := [50, 57, 52]
def R35ACA_3931 : (Nat) := (294)
theorem R35Ahclosed_3931 : (cNat 999937 (R35ACS_3931 ++ [44])) = some (R35ACA_3931, [44]) := by rfl
theorem hlift_R35A_3931 : ∀ extra : List Nat, (cNat 999937 (R35ACS_3931 ++ 44 :: extra)) = some (R35ACA_3931, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999937) R35ACS_3931 44 R35ACA_3931 R35Ahclosed_3931

def R35ACS_3932 : List Nat := [44]
def R35ACA_3932 : (Unit) := (())
theorem R35Ahclosed_3932 : ((sExpectLitM [44] (999937)) (R35ACS_3932 ++ [34])) = some (R35ACA_3932, [34]) := by rfl
theorem hlift_R35A_3932 : ∀ extra : List Nat, ((sExpectLitM [44] (999937)) (R35ACS_3932 ++ 34 :: extra)) = some (R35ACA_3932, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999937)) R35ACS_3932 34 R35ACA_3932 R35Ahclosed_3932

def R35ACS_3933 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_3933 : (Unit) := (())
theorem R35Ahclosed_3933 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999937)) (R35ACS_3933 ++ [58])) = some (R35ACA_3933, [58]) := by rfl
theorem hlift_R35A_3933 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999937)) (R35ACS_3933 ++ 58 :: extra)) = some (R35ACA_3933, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999937)) R35ACS_3933 58 R35ACA_3933 R35Ahclosed_3933

def R35ACS_3934 : List Nat := [58]
def R35ACA_3934 : (Unit) := (())
theorem R35Ahclosed_3934 : ((sExpectLitM [58] (999937)) (R35ACS_3934 ++ [91])) = some (R35ACA_3934, [91]) := by rfl
theorem hlift_R35A_3934 : ∀ extra : List Nat, ((sExpectLitM [58] (999937)) (R35ACS_3934 ++ 91 :: extra)) = some (R35ACA_3934, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999937)) R35ACS_3934 91 R35ACA_3934 R35Ahclosed_3934

def R35ACS_3935 : List Nat := [91]
def R35ACA_3935 : (Unit) := (())
theorem R35Ahclosed_3935 : ((sExpectLitM [91] (999937)) (R35ACS_3935 ++ [123])) = some (R35ACA_3935, [123]) := by rfl
theorem hlift_R35A_3935 : ∀ extra : List Nat, ((sExpectLitM [91] (999937)) (R35ACS_3935 ++ 123 :: extra)) = some (R35ACA_3935, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999937)) R35ACS_3935 123 R35ACA_3935 R35Ahclosed_3935

end MirAlloc
