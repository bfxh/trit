import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1856 : List Nat := []
def R35ACA_1856 : (Unit) := (())
theorem R35Ahclosed_1856 : (sSkipWsM 999941 (R35ACS_1856 ++ [123])) = some (R35ACA_1856, [123]) := by rfl
theorem hlift_R35A_1856 : ∀ extra : List Nat, (sSkipWsM 999941 (R35ACS_1856 ++ 123 :: extra)) = some (R35ACA_1856, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999941) R35ACS_1856 123 R35ACA_1856 R35Ahclosed_1856

def R35ACS_1857 : List Nat := [123]
def R35ACA_1857 : (Unit) := (())
theorem R35Ahclosed_1857 : ((sExpectLitM [123] (999940)) (R35ACS_1857 ++ [34])) = some (R35ACA_1857, [34]) := by rfl
theorem hlift_R35A_1857 : ∀ extra : List Nat, ((sExpectLitM [123] (999940)) (R35ACS_1857 ++ 34 :: extra)) = some (R35ACA_1857, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999940)) R35ACS_1857 34 R35ACA_1857 R35Ahclosed_1857

def R35ACS_1858 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_1858 : (Unit) := (())
theorem R35Ahclosed_1858 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999940)) (R35ACS_1858 ++ [58])) = some (R35ACA_1858, [58]) := by rfl
theorem hlift_R35A_1858 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999940)) (R35ACS_1858 ++ 58 :: extra)) = some (R35ACA_1858, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999940)) R35ACS_1858 58 R35ACA_1858 R35Ahclosed_1858

def R35ACS_1859 : List Nat := [58]
def R35ACA_1859 : (Unit) := (())
theorem R35Ahclosed_1859 : ((sExpectLitM [58] (999940)) (R35ACS_1859 ++ [123])) = some (R35ACA_1859, [123]) := by rfl
theorem hlift_R35A_1859 : ∀ extra : List Nat, ((sExpectLitM [58] (999940)) (R35ACS_1859 ++ 123 :: extra)) = some (R35ACA_1859, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999940)) R35ACS_1859 123 R35ACA_1859 R35Ahclosed_1859

def R35ACS_1860 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 57, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 49, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_1860 : (Unit) := (())
theorem R35Ahclosed_1860 : (cSkipVal 999940 (R35ACS_1860 ++ [44])) = some (R35ACA_1860, [44]) := by rfl
theorem hlift_R35A_1860 : ∀ extra : List Nat, (cSkipVal 999940 (R35ACS_1860 ++ 44 :: extra)) = some (R35ACA_1860, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999940) R35ACS_1860 44 R35ACA_1860 R35Ahclosed_1860

def R35ACS_1861 : List Nat := [44]
def R35ACA_1861 : (Unit) := (())
theorem R35Ahclosed_1861 : ((sExpectLitM [44] (999940)) (R35ACS_1861 ++ [34])) = some (R35ACA_1861, [34]) := by rfl
theorem hlift_R35A_1861 : ∀ extra : List Nat, ((sExpectLitM [44] (999940)) (R35ACS_1861 ++ 34 :: extra)) = some (R35ACA_1861, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999940)) R35ACS_1861 34 R35ACA_1861 R35Ahclosed_1861

def R35ACS_1862 : List Nat := [34, 105, 100, 34]
def R35ACA_1862 : (Unit) := (())
theorem R35Ahclosed_1862 : ((sExpectLitM [34, 105, 100, 34] (999940)) (R35ACS_1862 ++ [58])) = some (R35ACA_1862, [58]) := by rfl
theorem hlift_R35A_1862 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999940)) (R35ACS_1862 ++ 58 :: extra)) = some (R35ACA_1862, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999940)) R35ACS_1862 58 R35ACA_1862 R35Ahclosed_1862

def R35ACS_1863 : List Nat := [58]
def R35ACA_1863 : (Unit) := (())
theorem R35Ahclosed_1863 : ((sExpectLitM [58] (999940)) (R35ACS_1863 ++ [56])) = some (R35ACA_1863, [56]) := by rfl
theorem hlift_R35A_1863 : ∀ extra : List Nat, ((sExpectLitM [58] (999940)) (R35ACS_1863 ++ 56 :: extra)) = some (R35ACA_1863, 56 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999940)) R35ACS_1863 56 R35ACA_1863 R35Ahclosed_1863

def R35ACS_1864 : List Nat := [56, 54, 50]
def R35ACA_1864 : (Nat) := (862)
theorem R35Ahclosed_1864 : (cNat 999940 (R35ACS_1864 ++ [44])) = some (R35ACA_1864, [44]) := by rfl
theorem hlift_R35A_1864 : ∀ extra : List Nat, (cNat 999940 (R35ACS_1864 ++ 44 :: extra)) = some (R35ACA_1864, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999940) R35ACS_1864 44 R35ACA_1864 R35Ahclosed_1864

def R35ACS_1865 : List Nat := [44]
def R35ACA_1865 : (Unit) := (())
theorem R35Ahclosed_1865 : ((sExpectLitM [44] (999940)) (R35ACS_1865 ++ [34])) = some (R35ACA_1865, [34]) := by rfl
theorem hlift_R35A_1865 : ∀ extra : List Nat, ((sExpectLitM [44] (999940)) (R35ACS_1865 ++ 34 :: extra)) = some (R35ACA_1865, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999940)) R35ACS_1865 34 R35ACA_1865 R35Ahclosed_1865

def R35ACS_1866 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_1866 : (Unit) := (())
theorem R35Ahclosed_1866 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999940)) (R35ACS_1866 ++ [58])) = some (R35ACA_1866, [58]) := by rfl
theorem hlift_R35A_1866 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999940)) (R35ACS_1866 ++ 58 :: extra)) = some (R35ACA_1866, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999940)) R35ACS_1866 58 R35ACA_1866 R35Ahclosed_1866

def R35ACS_1867 : List Nat := [58]
def R35ACA_1867 : (Unit) := (())
theorem R35Ahclosed_1867 : ((sExpectLitM [58] (999940)) (R35ACS_1867 ++ [123])) = some (R35ACA_1867, [123]) := by rfl
theorem hlift_R35A_1867 : ∀ extra : List Nat, ((sExpectLitM [58] (999940)) (R35ACS_1867 ++ 123 :: extra)) = some (R35ACA_1867, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999940)) R35ACS_1867 123 R35ACA_1867 R35Ahclosed_1867

def R35ACS_1868 : List Nat := []
def R35ACA_1868 : (Unit) := (())
theorem R35Ahclosed_1868 : ((sSkipWsM (999939)) (R35ACS_1868 ++ [123])) = some (R35ACA_1868, [123]) := by rfl
theorem hlift_R35A_1868 : ∀ extra : List Nat, ((sSkipWsM (999939)) (R35ACS_1868 ++ 123 :: extra)) = some (R35ACA_1868, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999939)) R35ACS_1868 123 R35ACA_1868 R35Ahclosed_1868

def R35ACS_1869 : List Nat := [123]
def R35ACA_1869 : (Unit) := (())
theorem R35Ahclosed_1869 : ((sExpectLitM [123] (999939)) (R35ACS_1869 ++ [34])) = some (R35ACA_1869, [34]) := by rfl
theorem hlift_R35A_1869 : ∀ extra : List Nat, ((sExpectLitM [123] (999939)) (R35ACS_1869 ++ 34 :: extra)) = some (R35ACA_1869, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999939)) R35ACS_1869 34 R35ACA_1869 R35Ahclosed_1869

def R35ACS_1870 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_1870 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_1870 : (cStrBytes 999939 (R35ACS_1870 ++ [58])) = some (R35ACA_1870, [58]) := by rfl
theorem hlift_R35A_1870 : ∀ extra : List Nat, (cStrBytes 999939 (R35ACS_1870 ++ 58 :: extra)) = some (R35ACA_1870, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999939) R35ACS_1870 58 R35ACA_1870 R35Ahclosed_1870

def R35ACS_1871 : List Nat := [58]
def R35ACA_1871 : (Unit) := (())
theorem R35Ahclosed_1871 : ((sExpectLitM [58] (999939)) (R35ACS_1871 ++ [123])) = some (R35ACA_1871, [123]) := by rfl
theorem hlift_R35A_1871 : ∀ extra : List Nat, ((sExpectLitM [58] (999939)) (R35ACS_1871 ++ 123 :: extra)) = some (R35ACA_1871, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999939)) R35ACS_1871 123 R35ACA_1871 R35Ahclosed_1871

end MirAlloc
