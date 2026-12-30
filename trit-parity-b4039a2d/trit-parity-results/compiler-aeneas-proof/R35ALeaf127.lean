import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2032 : List Nat := [58]
def R35ACA_2032 : (Unit) := (())
theorem R35Ahclosed_2032 : ((sExpectLitM [58] (999999)) (R35ACS_2032 ++ [123])) = some (R35ACA_2032, [123]) := by rfl
theorem hlift_R35A_2032 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_2032 ++ 123 :: extra)) = some (R35ACA_2032, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_2032 123 R35ACA_2032 R35Ahclosed_2032

def R35ACS_2033 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 55, 44, 34, 99, 111, 108, 34, 58, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2033 : (Unit) := (())
theorem R35Ahclosed_2033 : (cSkipVal 999999 (R35ACS_2033 ++ [44])) = some (R35ACA_2033, [44]) := by rfl
theorem hlift_R35A_2033 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_2033 ++ 44 :: extra)) = some (R35ACA_2033, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_2033 44 R35ACA_2033 R35Ahclosed_2033

def R35ACS_2034 : List Nat := [44]
def R35ACA_2034 : (Unit) := (())
theorem R35Ahclosed_2034 : ((sExpectLitM [44] (999999)) (R35ACS_2034 ++ [34])) = some (R35ACA_2034, [34]) := by rfl
theorem hlift_R35A_2034 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_2034 ++ 34 :: extra)) = some (R35ACA_2034, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_2034 34 R35ACA_2034 R35Ahclosed_2034

def R35ACS_2035 : List Nat := [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34]
def R35ACA_2035 : (Unit) := (())
theorem R35Ahclosed_2035 : ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_2035 ++ [58])) = some (R35ACA_2035, [58]) := by rfl
theorem hlift_R35A_2035 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) (R35ACS_2035 ++ 58 :: extra)) = some (R35ACA_2035, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 117, 110, 100, 95, 98, 111, 100, 121, 95, 114, 101, 103, 105, 111, 110, 115, 34] (999999)) R35ACS_2035 58 R35ACA_2035 R35Ahclosed_2035

def R35ACS_2036 : List Nat := [58]
def R35ACA_2036 : (Unit) := (())
theorem R35Ahclosed_2036 : ((sExpectLitM [58] (999999)) (R35ACS_2036 ++ [50])) = some (R35ACA_2036, [50]) := by rfl
theorem hlift_R35A_2036 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_2036 ++ 50 :: extra)) = some (R35ACA_2036, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_2036 50 R35ACA_2036 R35Ahclosed_2036

def R35ACS_2037 : List Nat := [50, 55, 48]
def R35ACA_2037 : (Unit) := (())
theorem R35Ahclosed_2037 : (cSkipVal 999999 (R35ACS_2037 ++ [44])) = some (R35ACA_2037, [44]) := by rfl
theorem hlift_R35A_2037 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_2037 ++ 44 :: extra)) = some (R35ACA_2037, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_2037 44 R35ACA_2037 R35Ahclosed_2037

def R35ACS_2038 : List Nat := [44]
def R35ACA_2038 : (Unit) := (())
theorem R35Ahclosed_2038 : ((sExpectLitM [44] (999999)) (R35ACS_2038 ++ [34])) = some (R35ACA_2038, [34]) := by rfl
theorem hlift_R35A_2038 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_2038 ++ 34 :: extra)) = some (R35ACA_2038, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_2038 34 R35ACA_2038 R35Ahclosed_2038

def R35ACS_2039 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_2039 : (Unit) := (())
theorem R35Ahclosed_2039 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_2039 ++ [58])) = some (R35ACA_2039, [58]) := by rfl
theorem hlift_R35A_2039 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_2039 ++ 58 :: extra)) = some (R35ACA_2039, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_2039 58 R35ACA_2039 R35Ahclosed_2039

def R35ACS_2040 : List Nat := [58]
def R35ACA_2040 : (Unit) := (())
theorem R35Ahclosed_2040 : ((sExpectLitM [58] (999999)) (R35ACS_2040 ++ [123])) = some (R35ACA_2040, [123]) := by rfl
theorem hlift_R35A_2040 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_2040 ++ 123 :: extra)) = some (R35ACA_2040, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_2040 123 R35ACA_2040 R35Ahclosed_2040

def R35ACS_2041 : List Nat := [123]
def R35ACA_2041 : (Unit) := (())
theorem R35Ahclosed_2041 : ((sExpectLitM [123] (999999)) (R35ACS_2041 ++ [34])) = some (R35ACA_2041, [34]) := by rfl
theorem hlift_R35A_2041 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_2041 ++ 34 :: extra)) = some (R35ACA_2041, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_2041 34 R35ACA_2041 R35Ahclosed_2041

def R35ACS_2042 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_2042 : (Unit) := (())
theorem R35Ahclosed_2042 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_2042 ++ [58])) = some (R35ACA_2042, [58]) := by rfl
theorem hlift_R35A_2042 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_2042 ++ 58 :: extra)) = some (R35ACA_2042, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_2042 58 R35ACA_2042 R35Ahclosed_2042

def R35ACS_2043 : List Nat := [58]
def R35ACA_2043 : (Unit) := (())
theorem R35Ahclosed_2043 : ((sExpectLitM [58] (999999)) (R35ACS_2043 ++ [51])) = some (R35ACA_2043, [51]) := by rfl
theorem hlift_R35A_2043 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_2043 ++ 51 :: extra)) = some (R35ACA_2043, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_2043 51 R35ACA_2043 R35Ahclosed_2043

def R35ACS_2044 : List Nat := [51]
def R35ACA_2044 : (Nat) := (3)
theorem R35Ahclosed_2044 : (cNat 999999 (R35ACS_2044 ++ [44])) = some (R35ACA_2044, [44]) := by rfl
theorem hlift_R35A_2044 : ∀ extra : List Nat, (cNat 999999 (R35ACS_2044 ++ 44 :: extra)) = some (R35ACA_2044, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999999) R35ACS_2044 44 R35ACA_2044 R35Ahclosed_2044

def R35ACS_2045 : List Nat := [44]
def R35ACA_2045 : (Unit) := (())
theorem R35Ahclosed_2045 : ((sExpectLitM [44] (999999)) (R35ACS_2045 ++ [34])) = some (R35ACA_2045, [34]) := by rfl
theorem hlift_R35A_2045 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_2045 ++ 34 :: extra)) = some (R35ACA_2045, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_2045 34 R35ACA_2045 R35Ahclosed_2045

def R35ACS_2046 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_2046 : (Unit) := (())
theorem R35Ahclosed_2046 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_2046 ++ [58])) = some (R35ACA_2046, [58]) := by rfl
theorem hlift_R35A_2046 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_2046 ++ 58 :: extra)) = some (R35ACA_2046, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_2046 58 R35ACA_2046 R35Ahclosed_2046

def R35ACS_2047 : List Nat := [58]
def R35ACA_2047 : (Unit) := (())
theorem R35Ahclosed_2047 : ((sExpectLitM [58] (999999)) (R35ACS_2047 ++ [91])) = some (R35ACA_2047, [91]) := by rfl
theorem hlift_R35A_2047 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_2047 ++ 91 :: extra)) = some (R35ACA_2047, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_2047 91 R35ACA_2047 R35Ahclosed_2047

end MirAlloc
