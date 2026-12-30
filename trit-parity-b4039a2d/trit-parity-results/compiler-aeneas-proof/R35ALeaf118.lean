import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1888 : List Nat := [125]
def R35ACA_1888 : (Unit) := (())
theorem R35Ahclosed_1888 : ((sExpectLitM [125] (999939)) (R35ACS_1888 ++ [44])) = some (R35ACA_1888, [44]) := by rfl
theorem hlift_R35A_1888 : ∀ extra : List Nat, ((sExpectLitM [125] (999939)) (R35ACS_1888 ++ 44 :: extra)) = some (R35ACA_1888, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999939)) R35ACS_1888 44 R35ACA_1888 R35Ahclosed_1888

def R35ACS_1889 : List Nat := [44]
def R35ACA_1889 : (Unit) := (())
theorem R35Ahclosed_1889 : ((sExpectLitM [44] (999939)) (R35ACS_1889 ++ [34])) = some (R35ACA_1889, [34]) := by rfl
theorem hlift_R35A_1889 : ∀ extra : List Nat, ((sExpectLitM [44] (999939)) (R35ACS_1889 ++ 34 :: extra)) = some (R35ACA_1889, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999939)) R35ACS_1889 34 R35ACA_1889 R35Ahclosed_1889

def R35ACS_1890 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_1890 : (Unit) := (())
theorem R35Ahclosed_1890 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999939)) (R35ACS_1890 ++ [58])) = some (R35ACA_1890, [58]) := by rfl
theorem hlift_R35A_1890 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999939)) (R35ACS_1890 ++ 58 :: extra)) = some (R35ACA_1890, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999939)) R35ACS_1890 58 R35ACA_1890 R35Ahclosed_1890

def R35ACS_1891 : List Nat := [58]
def R35ACA_1891 : (Unit) := (())
theorem R35Ahclosed_1891 : ((sExpectLitM [58] (999939)) (R35ACS_1891 ++ [91])) = some (R35ACA_1891, [91]) := by rfl
theorem hlift_R35A_1891 : ∀ extra : List Nat, ((sExpectLitM [58] (999939)) (R35ACS_1891 ++ 91 :: extra)) = some (R35ACA_1891, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999939)) R35ACS_1891 91 R35ACA_1891 R35Ahclosed_1891

def R35ACS_1892 : List Nat := [91]
def R35ACA_1892 : (Unit) := (())
theorem R35Ahclosed_1892 : ((sExpectLitM [91] (999939)) (R35ACS_1892 ++ [123])) = some (R35ACA_1892, [123]) := by rfl
theorem hlift_R35A_1892 : ∀ extra : List Nat, ((sExpectLitM [91] (999939)) (R35ACS_1892 ++ 123 :: extra)) = some (R35ACA_1892, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999939)) R35ACS_1892 123 R35ACA_1892 R35Ahclosed_1892

def R35ACS_1893 : List Nat := []
def R35ACA_1893 : (Unit) := (())
theorem R35Ahclosed_1893 : (sSkipWsM 999938 (R35ACS_1893 ++ [123])) = some (R35ACA_1893, [123]) := by rfl
theorem hlift_R35A_1893 : ∀ extra : List Nat, (sSkipWsM 999938 (R35ACS_1893 ++ 123 :: extra)) = some (R35ACA_1893, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999938) R35ACS_1893 123 R35ACA_1893 R35Ahclosed_1893

def R35ACS_1894 : List Nat := [123]
def R35ACA_1894 : (Unit) := (())
theorem R35Ahclosed_1894 : ((sExpectLitM [123] (999937)) (R35ACS_1894 ++ [34])) = some (R35ACA_1894, [34]) := by rfl
theorem hlift_R35A_1894 : ∀ extra : List Nat, ((sExpectLitM [123] (999937)) (R35ACS_1894 ++ 34 :: extra)) = some (R35ACA_1894, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999937)) R35ACS_1894 34 R35ACA_1894 R35Ahclosed_1894

def R35ACS_1895 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_1895 : (Unit) := (())
theorem R35Ahclosed_1895 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999937)) (R35ACS_1895 ++ [58])) = some (R35ACA_1895, [58]) := by rfl
theorem hlift_R35A_1895 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999937)) (R35ACS_1895 ++ 58 :: extra)) = some (R35ACA_1895, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999937)) R35ACS_1895 58 R35ACA_1895 R35Ahclosed_1895

def R35ACS_1896 : List Nat := [58]
def R35ACA_1896 : (Unit) := (())
theorem R35Ahclosed_1896 : ((sExpectLitM [58] (999937)) (R35ACS_1896 ++ [123])) = some (R35ACA_1896, [123]) := by rfl
theorem hlift_R35A_1896 : ∀ extra : List Nat, ((sExpectLitM [58] (999937)) (R35ACS_1896 ++ 123 :: extra)) = some (R35ACA_1896, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999937)) R35ACS_1896 123 R35ACA_1896 R35Ahclosed_1896

def R35ACS_1897 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 49, 44, 34, 99, 111, 108, 34, 58, 50, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 49, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_1897 : (Unit) := (())
theorem R35Ahclosed_1897 : (cSkipVal 999937 (R35ACS_1897 ++ [44])) = some (R35ACA_1897, [44]) := by rfl
theorem hlift_R35A_1897 : ∀ extra : List Nat, (cSkipVal 999937 (R35ACS_1897 ++ 44 :: extra)) = some (R35ACA_1897, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999937) R35ACS_1897 44 R35ACA_1897 R35Ahclosed_1897

def R35ACS_1898 : List Nat := [44]
def R35ACA_1898 : (Unit) := (())
theorem R35Ahclosed_1898 : ((sExpectLitM [44] (999937)) (R35ACS_1898 ++ [34])) = some (R35ACA_1898, [34]) := by rfl
theorem hlift_R35A_1898 : ∀ extra : List Nat, ((sExpectLitM [44] (999937)) (R35ACS_1898 ++ 34 :: extra)) = some (R35ACA_1898, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999937)) R35ACS_1898 34 R35ACA_1898 R35Ahclosed_1898

def R35ACS_1899 : List Nat := [34, 105, 100, 34]
def R35ACA_1899 : (Unit) := (())
theorem R35Ahclosed_1899 : ((sExpectLitM [34, 105, 100, 34] (999937)) (R35ACS_1899 ++ [58])) = some (R35ACA_1899, [58]) := by rfl
theorem hlift_R35A_1899 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999937)) (R35ACS_1899 ++ 58 :: extra)) = some (R35ACA_1899, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999937)) R35ACS_1899 58 R35ACA_1899 R35Ahclosed_1899

def R35ACS_1900 : List Nat := [58]
def R35ACA_1900 : (Unit) := (())
theorem R35Ahclosed_1900 : ((sExpectLitM [58] (999937)) (R35ACS_1900 ++ [49])) = some (R35ACA_1900, [49]) := by rfl
theorem hlift_R35A_1900 : ∀ extra : List Nat, ((sExpectLitM [58] (999937)) (R35ACS_1900 ++ 49 :: extra)) = some (R35ACA_1900, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999937)) R35ACS_1900 49 R35ACA_1900 R35Ahclosed_1900

def R35ACS_1901 : List Nat := [49, 51, 49]
def R35ACA_1901 : (Nat) := (131)
theorem R35Ahclosed_1901 : (cNat 999937 (R35ACS_1901 ++ [44])) = some (R35ACA_1901, [44]) := by rfl
theorem hlift_R35A_1901 : ∀ extra : List Nat, (cNat 999937 (R35ACS_1901 ++ 44 :: extra)) = some (R35ACA_1901, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999937) R35ACS_1901 44 R35ACA_1901 R35Ahclosed_1901

def R35ACS_1902 : List Nat := [44]
def R35ACA_1902 : (Unit) := (())
theorem R35Ahclosed_1902 : ((sExpectLitM [44] (999937)) (R35ACS_1902 ++ [34])) = some (R35ACA_1902, [34]) := by rfl
theorem hlift_R35A_1902 : ∀ extra : List Nat, ((sExpectLitM [44] (999937)) (R35ACS_1902 ++ 34 :: extra)) = some (R35ACA_1902, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999937)) R35ACS_1902 34 R35ACA_1902 R35Ahclosed_1902

def R35ACS_1903 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_1903 : (Unit) := (())
theorem R35Ahclosed_1903 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999937)) (R35ACS_1903 ++ [58])) = some (R35ACA_1903, [58]) := by rfl
theorem hlift_R35A_1903 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999937)) (R35ACS_1903 ++ 58 :: extra)) = some (R35ACA_1903, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999937)) R35ACS_1903 58 R35ACA_1903 R35Ahclosed_1903

end MirAlloc
