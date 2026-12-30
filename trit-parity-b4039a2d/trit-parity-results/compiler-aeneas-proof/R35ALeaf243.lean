import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3888 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_3888 : (Unit) := (())
theorem R35Ahclosed_3888 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999940)) (R35ACS_3888 ++ [58])) = some (R35ACA_3888, [58]) := by rfl
theorem hlift_R35A_3888 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999940)) (R35ACS_3888 ++ 58 :: extra)) = some (R35ACA_3888, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999940)) R35ACS_3888 58 R35ACA_3888 R35Ahclosed_3888

def R35ACS_3889 : List Nat := [58]
def R35ACA_3889 : (Unit) := (())
theorem R35Ahclosed_3889 : ((sExpectLitM [58] (999940)) (R35ACS_3889 ++ [123])) = some (R35ACA_3889, [123]) := by rfl
theorem hlift_R35A_3889 : ∀ extra : List Nat, ((sExpectLitM [58] (999940)) (R35ACS_3889 ++ 123 :: extra)) = some (R35ACA_3889, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999940)) R35ACS_3889 123 R35ACA_3889 R35Ahclosed_3889

def R35ACS_3890 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 48, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 50, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_3890 : (Unit) := (())
theorem R35Ahclosed_3890 : (cSkipVal 999940 (R35ACS_3890 ++ [44])) = some (R35ACA_3890, [44]) := by rfl
theorem hlift_R35A_3890 : ∀ extra : List Nat, (cSkipVal 999940 (R35ACS_3890 ++ 44 :: extra)) = some (R35ACA_3890, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999940) R35ACS_3890 44 R35ACA_3890 R35Ahclosed_3890

def R35ACS_3891 : List Nat := [44]
def R35ACA_3891 : (Unit) := (())
theorem R35Ahclosed_3891 : ((sExpectLitM [44] (999940)) (R35ACS_3891 ++ [34])) = some (R35ACA_3891, [34]) := by rfl
theorem hlift_R35A_3891 : ∀ extra : List Nat, ((sExpectLitM [44] (999940)) (R35ACS_3891 ++ 34 :: extra)) = some (R35ACA_3891, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999940)) R35ACS_3891 34 R35ACA_3891 R35Ahclosed_3891

def R35ACS_3892 : List Nat := [34, 105, 100, 34]
def R35ACA_3892 : (Unit) := (())
theorem R35Ahclosed_3892 : ((sExpectLitM [34, 105, 100, 34] (999940)) (R35ACS_3892 ++ [58])) = some (R35ACA_3892, [58]) := by rfl
theorem hlift_R35A_3892 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999940)) (R35ACS_3892 ++ 58 :: extra)) = some (R35ACA_3892, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999940)) R35ACS_3892 58 R35ACA_3892 R35Ahclosed_3892

def R35ACS_3893 : List Nat := [58]
def R35ACA_3893 : (Unit) := (())
theorem R35Ahclosed_3893 : ((sExpectLitM [58] (999940)) (R35ACS_3893 ++ [49])) = some (R35ACA_3893, [49]) := by rfl
theorem hlift_R35A_3893 : ∀ extra : List Nat, ((sExpectLitM [58] (999940)) (R35ACS_3893 ++ 49 :: extra)) = some (R35ACA_3893, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999940)) R35ACS_3893 49 R35ACA_3893 R35Ahclosed_3893

def R35ACS_3894 : List Nat := [49, 55, 53, 52]
def R35ACA_3894 : (Nat) := (1754)
theorem R35Ahclosed_3894 : (cNat 999940 (R35ACS_3894 ++ [44])) = some (R35ACA_3894, [44]) := by rfl
theorem hlift_R35A_3894 : ∀ extra : List Nat, (cNat 999940 (R35ACS_3894 ++ 44 :: extra)) = some (R35ACA_3894, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999940) R35ACS_3894 44 R35ACA_3894 R35Ahclosed_3894

def R35ACS_3895 : List Nat := [44]
def R35ACA_3895 : (Unit) := (())
theorem R35Ahclosed_3895 : ((sExpectLitM [44] (999940)) (R35ACS_3895 ++ [34])) = some (R35ACA_3895, [34]) := by rfl
theorem hlift_R35A_3895 : ∀ extra : List Nat, ((sExpectLitM [44] (999940)) (R35ACS_3895 ++ 34 :: extra)) = some (R35ACA_3895, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999940)) R35ACS_3895 34 R35ACA_3895 R35Ahclosed_3895

def R35ACS_3896 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_3896 : (Unit) := (())
theorem R35Ahclosed_3896 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999940)) (R35ACS_3896 ++ [58])) = some (R35ACA_3896, [58]) := by rfl
theorem hlift_R35A_3896 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999940)) (R35ACS_3896 ++ 58 :: extra)) = some (R35ACA_3896, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999940)) R35ACS_3896 58 R35ACA_3896 R35Ahclosed_3896

def R35ACS_3897 : List Nat := [58]
def R35ACA_3897 : (Unit) := (())
theorem R35Ahclosed_3897 : ((sExpectLitM [58] (999940)) (R35ACS_3897 ++ [123])) = some (R35ACA_3897, [123]) := by rfl
theorem hlift_R35A_3897 : ∀ extra : List Nat, ((sExpectLitM [58] (999940)) (R35ACS_3897 ++ 123 :: extra)) = some (R35ACA_3897, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999940)) R35ACS_3897 123 R35ACA_3897 R35Ahclosed_3897

def R35ACS_3898 : List Nat := []
def R35ACA_3898 : (Unit) := (())
theorem R35Ahclosed_3898 : ((sSkipWsM (999939)) (R35ACS_3898 ++ [123])) = some (R35ACA_3898, [123]) := by rfl
theorem hlift_R35A_3898 : ∀ extra : List Nat, ((sSkipWsM (999939)) (R35ACS_3898 ++ 123 :: extra)) = some (R35ACA_3898, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999939)) R35ACS_3898 123 R35ACA_3898 R35Ahclosed_3898

def R35ACS_3899 : List Nat := [123]
def R35ACA_3899 : (Unit) := (())
theorem R35Ahclosed_3899 : ((sExpectLitM [123] (999939)) (R35ACS_3899 ++ [34])) = some (R35ACA_3899, [34]) := by rfl
theorem hlift_R35A_3899 : ∀ extra : List Nat, ((sExpectLitM [123] (999939)) (R35ACS_3899 ++ 34 :: extra)) = some (R35ACA_3899, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999939)) R35ACS_3899 34 R35ACA_3899 R35Ahclosed_3899

def R35ACS_3900 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_3900 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_3900 : (cStrBytes 999939 (R35ACS_3900 ++ [58])) = some (R35ACA_3900, [58]) := by rfl
theorem hlift_R35A_3900 : ∀ extra : List Nat, (cStrBytes 999939 (R35ACS_3900 ++ 58 :: extra)) = some (R35ACA_3900, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999939) R35ACS_3900 58 R35ACA_3900 R35Ahclosed_3900

def R35ACS_3901 : List Nat := [58]
def R35ACA_3901 : (Unit) := (())
theorem R35Ahclosed_3901 : ((sExpectLitM [58] (999939)) (R35ACS_3901 ++ [123])) = some (R35ACA_3901, [123]) := by rfl
theorem hlift_R35A_3901 : ∀ extra : List Nat, ((sExpectLitM [58] (999939)) (R35ACS_3901 ++ 123 :: extra)) = some (R35ACA_3901, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999939)) R35ACS_3901 123 R35ACA_3901 R35Ahclosed_3901

def R35ACS_3902 : List Nat := [123]
def R35ACA_3902 : (Unit) := (())
theorem R35Ahclosed_3902 : ((sExpectLitM [123] (999939)) (R35ACS_3902 ++ [34])) = some (R35ACA_3902, [34]) := by rfl
theorem hlift_R35A_3902 : ∀ extra : List Nat, ((sExpectLitM [123] (999939)) (R35ACS_3902 ++ 34 :: extra)) = some (R35ACA_3902, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999939)) R35ACS_3902 34 R35ACA_3902 R35Ahclosed_3902

def R35ACS_3903 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_3903 : (Unit) := (())
theorem R35Ahclosed_3903 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999939)) (R35ACS_3903 ++ [58])) = some (R35ACA_3903, [58]) := by rfl
theorem hlift_R35A_3903 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999939)) (R35ACS_3903 ++ 58 :: extra)) = some (R35ACA_3903, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999939)) R35ACS_3903 58 R35ACA_3903 R35Ahclosed_3903

end MirAlloc
