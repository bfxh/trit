import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2864 : List Nat := [58]
def R35ACA_2864 : (Unit) := (())
theorem R35Ahclosed_2864 : ((sExpectLitM [58] (999946)) (R35ACS_2864 ++ [123])) = some (R35ACA_2864, [123]) := by rfl
theorem hlift_R35A_2864 : ∀ extra : List Nat, ((sExpectLitM [58] (999946)) (R35ACS_2864 ++ 123 :: extra)) = some (R35ACA_2864, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999946)) R35ACS_2864 123 R35ACA_2864 R35Ahclosed_2864

def R35ACS_2865 : List Nat := []
def R35ACA_2865 : (Unit) := (())
theorem R35Ahclosed_2865 : ((sSkipWsM (999945)) (R35ACS_2865 ++ [123])) = some (R35ACA_2865, [123]) := by rfl
theorem hlift_R35A_2865 : ∀ extra : List Nat, ((sSkipWsM (999945)) (R35ACS_2865 ++ 123 :: extra)) = some (R35ACA_2865, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999945)) R35ACS_2865 123 R35ACA_2865 R35Ahclosed_2865

def R35ACS_2866 : List Nat := [123]
def R35ACA_2866 : (Unit) := (())
theorem R35Ahclosed_2866 : ((sExpectLitM [123] (999945)) (R35ACS_2866 ++ [34])) = some (R35ACA_2866, [34]) := by rfl
theorem hlift_R35A_2866 : ∀ extra : List Nat, ((sExpectLitM [123] (999945)) (R35ACS_2866 ++ 34 :: extra)) = some (R35ACA_2866, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999945)) R35ACS_2866 34 R35ACA_2866 R35Ahclosed_2866

def R35ACS_2867 : List Nat := [34, 76, 111, 111, 112, 34]
def R35ACA_2867 : (List Nat) := ([76, 111, 111, 112])
theorem R35Ahclosed_2867 : (cStrBytes 999945 (R35ACS_2867 ++ [58])) = some (R35ACA_2867, [58]) := by rfl
theorem hlift_R35A_2867 : ∀ extra : List Nat, (cStrBytes 999945 (R35ACS_2867 ++ 58 :: extra)) = some (R35ACA_2867, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999945) R35ACS_2867 58 R35ACA_2867 R35Ahclosed_2867

def R35ACS_2868 : List Nat := [58]
def R35ACA_2868 : (Unit) := (())
theorem R35Ahclosed_2868 : ((sExpectLitM [58] (999945)) (R35ACS_2868 ++ [123])) = some (R35ACA_2868, [123]) := by rfl
theorem hlift_R35A_2868 : ∀ extra : List Nat, ((sExpectLitM [58] (999945)) (R35ACS_2868 ++ 123 :: extra)) = some (R35ACA_2868, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999945)) R35ACS_2868 123 R35ACA_2868 R35Ahclosed_2868

def R35ACS_2869 : List Nat := [123]
def R35ACA_2869 : (Unit) := (())
theorem R35Ahclosed_2869 : ((sExpectLitM [123] (999944)) (R35ACS_2869 ++ [34])) = some (R35ACA_2869, [34]) := by rfl
theorem hlift_R35A_2869 : ∀ extra : List Nat, ((sExpectLitM [123] (999944)) (R35ACS_2869 ++ 34 :: extra)) = some (R35ACA_2869, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999944)) R35ACS_2869 34 R35ACA_2869 R35Ahclosed_2869

def R35ACS_2870 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_2870 : (Unit) := (())
theorem R35Ahclosed_2870 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999944)) (R35ACS_2870 ++ [58])) = some (R35ACA_2870, [58]) := by rfl
theorem hlift_R35A_2870 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999944)) (R35ACS_2870 ++ 58 :: extra)) = some (R35ACA_2870, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999944)) R35ACS_2870 58 R35ACA_2870 R35Ahclosed_2870

def R35ACS_2871 : List Nat := [58]
def R35ACA_2871 : (Unit) := (())
theorem R35Ahclosed_2871 : ((sExpectLitM [58] (999944)) (R35ACS_2871 ++ [123])) = some (R35ACA_2871, [123]) := by rfl
theorem hlift_R35A_2871 : ∀ extra : List Nat, ((sExpectLitM [58] (999944)) (R35ACS_2871 ++ 123 :: extra)) = some (R35ACA_2871, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999944)) R35ACS_2871 123 R35ACA_2871 R35Ahclosed_2871

def R35ACS_2872 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2872 : (Unit) := (())
theorem R35Ahclosed_2872 : (cSkipVal 999944 (R35ACS_2872 ++ [44])) = some (R35ACA_2872, [44]) := by rfl
theorem hlift_R35A_2872 : ∀ extra : List Nat, (cSkipVal 999944 (R35ACS_2872 ++ 44 :: extra)) = some (R35ACA_2872, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999944) R35ACS_2872 44 R35ACA_2872 R35Ahclosed_2872

def R35ACS_2873 : List Nat := [44]
def R35ACA_2873 : (Unit) := (())
theorem R35Ahclosed_2873 : ((sExpectLitM [44] (999944)) (R35ACS_2873 ++ [34])) = some (R35ACA_2873, [34]) := by rfl
theorem hlift_R35A_2873 : ∀ extra : List Nat, ((sExpectLitM [44] (999944)) (R35ACS_2873 ++ 34 :: extra)) = some (R35ACA_2873, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999944)) R35ACS_2873 34 R35ACA_2873 R35Ahclosed_2873

def R35ACS_2874 : List Nat := [34, 105, 100, 34]
def R35ACA_2874 : (Unit) := (())
theorem R35Ahclosed_2874 : ((sExpectLitM [34, 105, 100, 34] (999944)) (R35ACS_2874 ++ [58])) = some (R35ACA_2874, [58]) := by rfl
theorem hlift_R35A_2874 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999944)) (R35ACS_2874 ++ 58 :: extra)) = some (R35ACA_2874, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999944)) R35ACS_2874 58 R35ACA_2874 R35Ahclosed_2874

def R35ACS_2875 : List Nat := [58]
def R35ACA_2875 : (Unit) := (())
theorem R35Ahclosed_2875 : ((sExpectLitM [58] (999944)) (R35ACS_2875 ++ [50])) = some (R35ACA_2875, [50]) := by rfl
theorem hlift_R35A_2875 : ∀ extra : List Nat, ((sExpectLitM [58] (999944)) (R35ACS_2875 ++ 50 :: extra)) = some (R35ACA_2875, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999944)) R35ACS_2875 50 R35ACA_2875 R35Ahclosed_2875

def R35ACS_2876 : List Nat := [50, 55, 56]
def R35ACA_2876 : (Nat) := (278)
theorem R35Ahclosed_2876 : (cNat 999944 (R35ACS_2876 ++ [44])) = some (R35ACA_2876, [44]) := by rfl
theorem hlift_R35A_2876 : ∀ extra : List Nat, (cNat 999944 (R35ACS_2876 ++ 44 :: extra)) = some (R35ACA_2876, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999944) R35ACS_2876 44 R35ACA_2876 R35Ahclosed_2876

def R35ACS_2877 : List Nat := [44]
def R35ACA_2877 : (Unit) := (())
theorem R35Ahclosed_2877 : ((sExpectLitM [44] (999944)) (R35ACS_2877 ++ [34])) = some (R35ACA_2877, [34]) := by rfl
theorem hlift_R35A_2877 : ∀ extra : List Nat, ((sExpectLitM [44] (999944)) (R35ACS_2877 ++ 34 :: extra)) = some (R35ACA_2877, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999944)) R35ACS_2877 34 R35ACA_2877 R35Ahclosed_2877

def R35ACS_2878 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_2878 : (Unit) := (())
theorem R35Ahclosed_2878 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999944)) (R35ACS_2878 ++ [58])) = some (R35ACA_2878, [58]) := by rfl
theorem hlift_R35A_2878 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999944)) (R35ACS_2878 ++ 58 :: extra)) = some (R35ACA_2878, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999944)) R35ACS_2878 58 R35ACA_2878 R35Ahclosed_2878

def R35ACS_2879 : List Nat := [58]
def R35ACA_2879 : (Unit) := (())
theorem R35Ahclosed_2879 : ((sExpectLitM [58] (999944)) (R35ACS_2879 ++ [91])) = some (R35ACA_2879, [91]) := by rfl
theorem hlift_R35A_2879 : ∀ extra : List Nat, ((sExpectLitM [58] (999944)) (R35ACS_2879 ++ 91 :: extra)) = some (R35ACA_2879, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999944)) R35ACS_2879 91 R35ACA_2879 R35Ahclosed_2879

end MirAlloc
