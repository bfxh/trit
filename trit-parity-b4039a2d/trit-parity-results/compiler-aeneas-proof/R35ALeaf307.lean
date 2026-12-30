import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4912 : List Nat := [123]
def R35ACA_4912 : (Unit) := (())
theorem R35Ahclosed_4912 : ((sExpectLitM [123] (999977)) (R35ACS_4912 ++ [34])) = some (R35ACA_4912, [34]) := by rfl
theorem hlift_R35A_4912 : ∀ extra : List Nat, ((sExpectLitM [123] (999977)) (R35ACS_4912 ++ 34 :: extra)) = some (R35ACA_4912, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999977)) R35ACS_4912 34 R35ACA_4912 R35Ahclosed_4912

def R35ACS_4913 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_4913 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_4913 : (cStrBytes 999977 (R35ACS_4913 ++ [58])) = some (R35ACA_4913, [58]) := by rfl
theorem hlift_R35A_4913 : ∀ extra : List Nat, (cStrBytes 999977 (R35ACS_4913 ++ 58 :: extra)) = some (R35ACA_4913, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999977) R35ACS_4913 58 R35ACA_4913 R35Ahclosed_4913

def R35ACS_4914 : List Nat := [58]
def R35ACA_4914 : (Unit) := (())
theorem R35Ahclosed_4914 : ((sExpectLitM [58] (999977)) (R35ACS_4914 ++ [123])) = some (R35ACA_4914, [123]) := by rfl
theorem hlift_R35A_4914 : ∀ extra : List Nat, ((sExpectLitM [58] (999977)) (R35ACS_4914 ++ 123 :: extra)) = some (R35ACA_4914, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999977)) R35ACS_4914 123 R35ACA_4914 R35Ahclosed_4914

def R35ACS_4915 : List Nat := [123]
def R35ACA_4915 : (Unit) := (())
theorem R35Ahclosed_4915 : ((sExpectLitM [123] (999977)) (R35ACS_4915 ++ [34])) = some (R35ACA_4915, [34]) := by rfl
theorem hlift_R35A_4915 : ∀ extra : List Nat, ((sExpectLitM [123] (999977)) (R35ACS_4915 ++ 34 :: extra)) = some (R35ACA_4915, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999977)) R35ACS_4915 34 R35ACA_4915 R35Ahclosed_4915

def R35ACS_4916 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_4916 : (Unit) := (())
theorem R35Ahclosed_4916 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999977)) (R35ACS_4916 ++ [58])) = some (R35ACA_4916, [58]) := by rfl
theorem hlift_R35A_4916 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999977)) (R35ACS_4916 ++ 58 :: extra)) = some (R35ACA_4916, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999977)) R35ACS_4916 58 R35ACA_4916 R35Ahclosed_4916

def R35ACS_4917 : List Nat := [58]
def R35ACA_4917 : (Unit) := (())
theorem R35Ahclosed_4917 : ((sExpectLitM [58] (999977)) (R35ACS_4917 ++ [123])) = some (R35ACA_4917, [123]) := by rfl
theorem hlift_R35A_4917 : ∀ extra : List Nat, ((sExpectLitM [58] (999977)) (R35ACS_4917 ++ 123 :: extra)) = some (R35ACA_4917, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999977)) R35ACS_4917 123 R35ACA_4917 R35Ahclosed_4917

def R35ACS_4918 : List Nat := [123]
def R35ACA_4918 : (Unit) := (())
theorem R35Ahclosed_4918 : ((sExpectLitM [123] (999977)) (R35ACS_4918 ++ [34])) = some (R35ACA_4918, [34]) := by rfl
theorem hlift_R35A_4918 : ∀ extra : List Nat, ((sExpectLitM [123] (999977)) (R35ACS_4918 ++ 34 :: extra)) = some (R35ACA_4918, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999977)) R35ACS_4918 34 R35ACA_4918 R35Ahclosed_4918

def R35ACS_4919 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_4919 : (Unit) := (())
theorem R35Ahclosed_4919 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999977)) (R35ACS_4919 ++ [58])) = some (R35ACA_4919, [58]) := by rfl
theorem hlift_R35A_4919 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999977)) (R35ACS_4919 ++ 58 :: extra)) = some (R35ACA_4919, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999977)) R35ACS_4919 58 R35ACA_4919 R35Ahclosed_4919

def R35ACS_4920 : List Nat := [58]
def R35ACA_4920 : (Unit) := (())
theorem R35Ahclosed_4920 : ((sExpectLitM [58] (999977)) (R35ACS_4920 ++ [123])) = some (R35ACA_4920, [123]) := by rfl
theorem hlift_R35A_4920 : ∀ extra : List Nat, ((sExpectLitM [58] (999977)) (R35ACS_4920 ++ 123 :: extra)) = some (R35ACA_4920, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999977)) R35ACS_4920 123 R35ACA_4920 R35Ahclosed_4920

def R35ACS_4921 : List Nat := [123, 34, 86, 97, 108, 117, 101, 34, 58, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 54, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 125]
def R35ACA_4921 : (CScrutinee) := ((CScrutinee.csVal (COperand.coMove (CPlace.mk 6 []))))
theorem R35Ahclosed_4921 : (cScr 999977 (R35ACS_4921 ++ [44])) = some (R35ACA_4921, [44]) := by rfl
theorem hlift_R35A_4921 : ∀ extra : List Nat, (cScr 999977 (R35ACS_4921 ++ 44 :: extra)) = some (R35ACA_4921, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999977) R35ACS_4921 44 R35ACA_4921 R35Ahclosed_4921

def R35ACS_4922 : List Nat := [44]
def R35ACA_4922 : (Unit) := (())
theorem R35Ahclosed_4922 : ((sExpectLitM [44] (999977)) (R35ACS_4922 ++ [34])) = some (R35ACA_4922, [34]) := by rfl
theorem hlift_R35A_4922 : ∀ extra : List Nat, ((sExpectLitM [44] (999977)) (R35ACS_4922 ++ 34 :: extra)) = some (R35ACA_4922, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999977)) R35ACS_4922 34 R35ACA_4922 R35Ahclosed_4922

def R35ACS_4923 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_4923 : (Unit) := (())
theorem R35Ahclosed_4923 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999977)) (R35ACS_4923 ++ [58])) = some (R35ACA_4923, [58]) := by rfl
theorem hlift_R35A_4923 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999977)) (R35ACS_4923 ++ 58 :: extra)) = some (R35ACA_4923, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999977)) R35ACS_4923 58 R35ACA_4923 R35Ahclosed_4923

def R35ACS_4924 : List Nat := [58]
def R35ACA_4924 : (Unit) := (())
theorem R35Ahclosed_4924 : ((sExpectLitM [58] (999977)) (R35ACS_4924 ++ [91])) = some (R35ACA_4924, [91]) := by rfl
theorem hlift_R35A_4924 : ∀ extra : List Nat, ((sExpectLitM [58] (999977)) (R35ACS_4924 ++ 91 :: extra)) = some (R35ACA_4924, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999977)) R35ACS_4924 91 R35ACA_4924 R35Ahclosed_4924

def R35ACS_4925 : List Nat := [91]
def R35ACA_4925 : (Unit) := (())
theorem R35Ahclosed_4925 : ((sExpectLitM [91] (999977)) (R35ACS_4925 ++ [91])) = some (R35ACA_4925, [91]) := by rfl
theorem hlift_R35A_4925 : ∀ extra : List Nat, ((sExpectLitM [91] (999977)) (R35ACS_4925 ++ 91 :: extra)) = some (R35ACA_4925, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999977)) R35ACS_4925 91 R35ACA_4925 R35Ahclosed_4925

def R35ACS_4926 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 111, 108, 34, 58, 102, 97, 108, 115, 101, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 44, 49, 93, 93]
def R35ACA_4926 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpBool false) 1)])
theorem R35Ahclosed_4926 : (cPatBrListLoop 999977 (true) (([] : List (CPat × Nat))) (R35ACS_4926 ++ [44])) = some (R35ACA_4926, [44]) := by rfl
theorem hlift_R35A_4926 : ∀ extra : List Nat, (cPatBrListLoop 999977 (true) (([] : List (CPat × Nat))) (R35ACS_4926 ++ 44 :: extra)) = some (R35ACA_4926, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999977 (true) (([] : List (CPat × Nat)))) R35ACS_4926 44 R35ACA_4926 R35Ahclosed_4926

def R35ACS_4927 : List Nat := [44]
def R35ACA_4927 : (Unit) := (())
theorem R35Ahclosed_4927 : ((sExpectLitM [44] (999977)) (R35ACS_4927 ++ [34])) = some (R35ACA_4927, [34]) := by rfl
theorem hlift_R35A_4927 : ∀ extra : List Nat, ((sExpectLitM [44] (999977)) (R35ACS_4927 ++ 34 :: extra)) = some (R35ACA_4927, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999977)) R35ACS_4927 34 R35ACA_4927 R35Ahclosed_4927

end MirAlloc
