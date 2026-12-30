import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_880 : List Nat := [50, 54, 56]
def R35ACA_880 : (Nat) := (268)
theorem R35Ahclosed_880 : (cNat 999935 (R35ACS_880 ++ [44])) = some (R35ACA_880, [44]) := by rfl
theorem hlift_R35A_880 : ∀ extra : List Nat, (cNat 999935 (R35ACS_880 ++ 44 :: extra)) = some (R35ACA_880, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999935) R35ACS_880 44 R35ACA_880 R35Ahclosed_880

def R35ACS_881 : List Nat := [44]
def R35ACA_881 : (Unit) := (())
theorem R35Ahclosed_881 : ((sExpectLitM [44] (999935)) (R35ACS_881 ++ [34])) = some (R35ACA_881, [34]) := by rfl
theorem hlift_R35A_881 : ∀ extra : List Nat, ((sExpectLitM [44] (999935)) (R35ACS_881 ++ 34 :: extra)) = some (R35ACA_881, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999935)) R35ACS_881 34 R35ACA_881 R35Ahclosed_881

def R35ACS_882 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_882 : (Unit) := (())
theorem R35Ahclosed_882 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999935)) (R35ACS_882 ++ [58])) = some (R35ACA_882, [58]) := by rfl
theorem hlift_R35A_882 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999935)) (R35ACS_882 ++ 58 :: extra)) = some (R35ACA_882, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999935)) R35ACS_882 58 R35ACA_882 R35Ahclosed_882

def R35ACS_883 : List Nat := [58]
def R35ACA_883 : (Unit) := (())
theorem R35Ahclosed_883 : ((sExpectLitM [58] (999935)) (R35ACS_883 ++ [123])) = some (R35ACA_883, [123]) := by rfl
theorem hlift_R35A_883 : ∀ extra : List Nat, ((sExpectLitM [58] (999935)) (R35ACS_883 ++ 123 :: extra)) = some (R35ACA_883, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999935)) R35ACS_883 123 R35ACA_883 R35Ahclosed_883

def R35ACS_884 : List Nat := []
def R35ACA_884 : (Unit) := (())
theorem R35Ahclosed_884 : ((sSkipWsM (999934)) (R35ACS_884 ++ [123])) = some (R35ACA_884, [123]) := by rfl
theorem hlift_R35A_884 : ∀ extra : List Nat, ((sSkipWsM (999934)) (R35ACS_884 ++ 123 :: extra)) = some (R35ACA_884, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999934)) R35ACS_884 123 R35ACA_884 R35Ahclosed_884

def R35ACS_885 : List Nat := [123]
def R35ACA_885 : (Unit) := (())
theorem R35Ahclosed_885 : ((sExpectLitM [123] (999934)) (R35ACS_885 ++ [34])) = some (R35ACA_885, [34]) := by rfl
theorem hlift_R35A_885 : ∀ extra : List Nat, ((sExpectLitM [123] (999934)) (R35ACS_885 ++ 34 :: extra)) = some (R35ACA_885, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999934)) R35ACS_885 34 R35ACA_885 R35Ahclosed_885

def R35ACS_886 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_886 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_886 : (cStrBytes 999934 (R35ACS_886 ++ [58])) = some (R35ACA_886, [58]) := by rfl
theorem hlift_R35A_886 : ∀ extra : List Nat, (cStrBytes 999934 (R35ACS_886 ++ 58 :: extra)) = some (R35ACA_886, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999934) R35ACS_886 58 R35ACA_886 R35Ahclosed_886

def R35ACS_887 : List Nat := [58]
def R35ACA_887 : (Unit) := (())
theorem R35Ahclosed_887 : ((sExpectLitM [58] (999934)) (R35ACS_887 ++ [123])) = some (R35ACA_887, [123]) := by rfl
theorem hlift_R35A_887 : ∀ extra : List Nat, ((sExpectLitM [58] (999934)) (R35ACS_887 ++ 123 :: extra)) = some (R35ACA_887, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999934)) R35ACS_887 123 R35ACA_887 R35Ahclosed_887

def R35ACS_888 : List Nat := [123]
def R35ACA_888 : (Unit) := (())
theorem R35Ahclosed_888 : ((sExpectLitM [123] (999934)) (R35ACS_888 ++ [34])) = some (R35ACA_888, [34]) := by rfl
theorem hlift_R35A_888 : ∀ extra : List Nat, ((sExpectLitM [123] (999934)) (R35ACS_888 ++ 34 :: extra)) = some (R35ACA_888, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999934)) R35ACS_888 34 R35ACA_888 R35Ahclosed_888

def R35ACS_889 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_889 : (Unit) := (())
theorem R35Ahclosed_889 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999934)) (R35ACS_889 ++ [58])) = some (R35ACA_889, [58]) := by rfl
theorem hlift_R35A_889 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999934)) (R35ACS_889 ++ 58 :: extra)) = some (R35ACA_889, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999934)) R35ACS_889 58 R35ACA_889 R35Ahclosed_889

def R35ACS_890 : List Nat := [58]
def R35ACA_890 : (Unit) := (())
theorem R35Ahclosed_890 : ((sExpectLitM [58] (999934)) (R35ACS_890 ++ [123])) = some (R35ACA_890, [123]) := by rfl
theorem hlift_R35A_890 : ∀ extra : List Nat, ((sExpectLitM [58] (999934)) (R35ACS_890 ++ 123 :: extra)) = some (R35ACA_890, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999934)) R35ACS_890 123 R35ACA_890 R35Ahclosed_890

def R35ACS_891 : List Nat := [123]
def R35ACA_891 : (Unit) := (())
theorem R35Ahclosed_891 : ((sExpectLitM [123] (999934)) (R35ACS_891 ++ [34])) = some (R35ACA_891, [34]) := by rfl
theorem hlift_R35A_891 : ∀ extra : List Nat, ((sExpectLitM [123] (999934)) (R35ACS_891 ++ 34 :: extra)) = some (R35ACA_891, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999934)) R35ACS_891 34 R35ACA_891 R35Ahclosed_891

def R35ACS_892 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_892 : (Unit) := (())
theorem R35Ahclosed_892 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999934)) (R35ACS_892 ++ [58])) = some (R35ACA_892, [58]) := by rfl
theorem hlift_R35A_892 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999934)) (R35ACS_892 ++ 58 :: extra)) = some (R35ACA_892, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999934)) R35ACS_892 58 R35ACA_892 R35Ahclosed_892

def R35ACS_893 : List Nat := [58]
def R35ACA_893 : (Unit) := (())
theorem R35Ahclosed_893 : ((sExpectLitM [58] (999934)) (R35ACS_893 ++ [123])) = some (R35ACA_893, [123]) := by rfl
theorem hlift_R35A_893 : ∀ extra : List Nat, ((sExpectLitM [58] (999934)) (R35ACS_893 ++ 123 :: extra)) = some (R35ACA_893, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999934)) R35ACS_893 123 R35ACA_893 R35Ahclosed_893

def R35ACS_894 : List Nat := [123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 50, 55, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 125]
def R35ACA_894 : (CScrutinee) := ((CScrutinee.csDisc (CPlace.mk 27 [])))
theorem R35Ahclosed_894 : (cScr 999934 (R35ACS_894 ++ [44])) = some (R35ACA_894, [44]) := by rfl
theorem hlift_R35A_894 : ∀ extra : List Nat, (cScr 999934 (R35ACS_894 ++ 44 :: extra)) = some (R35ACA_894, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999934) R35ACS_894 44 R35ACA_894 R35Ahclosed_894

def R35ACS_895 : List Nat := [44]
def R35ACA_895 : (Unit) := (())
theorem R35Ahclosed_895 : ((sExpectLitM [44] (999934)) (R35ACS_895 ++ [34])) = some (R35ACA_895, [34]) := by rfl
theorem hlift_R35A_895 : ∀ extra : List Nat, ((sExpectLitM [44] (999934)) (R35ACS_895 ++ 34 :: extra)) = some (R35ACA_895, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999934)) R35ACS_895 34 R35ACA_895 R35Ahclosed_895

end MirAlloc
