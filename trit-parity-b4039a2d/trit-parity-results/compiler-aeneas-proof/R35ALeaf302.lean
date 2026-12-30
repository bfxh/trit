import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4832 : List Nat := [58]
def R35ACA_4832 : (Unit) := (())
theorem R35Ahclosed_4832 : ((sExpectLitM [58] (999999)) (R35ACS_4832 ++ [123])) = some (R35ACA_4832, [123]) := by rfl
theorem hlift_R35A_4832 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4832 ++ 123 :: extra)) = some (R35ACA_4832, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4832 123 R35ACA_4832 R35Ahclosed_4832

def R35ACS_4833 : List Nat := [123]
def R35ACA_4833 : (Unit) := (())
theorem R35Ahclosed_4833 : ((sExpectLitM [123] (999998)) (R35ACS_4833 ++ [34])) = some (R35ACA_4833, [34]) := by rfl
theorem hlift_R35A_4833 : ∀ extra : List Nat, ((sExpectLitM [123] (999998)) (R35ACS_4833 ++ 34 :: extra)) = some (R35ACA_4833, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999998)) R35ACS_4833 34 R35ACA_4833 R35Ahclosed_4833

def R35ACS_4834 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4834 : (Unit) := (())
theorem R35Ahclosed_4834 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999998)) (R35ACS_4834 ++ [58])) = some (R35ACA_4834, [58]) := by rfl
theorem hlift_R35A_4834 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999998)) (R35ACS_4834 ++ 58 :: extra)) = some (R35ACA_4834, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999998)) R35ACS_4834 58 R35ACA_4834 R35Ahclosed_4834

def R35ACS_4835 : List Nat := [58]
def R35ACA_4835 : (Unit) := (())
theorem R35Ahclosed_4835 : ((sExpectLitM [58] (999998)) (R35ACS_4835 ++ [123])) = some (R35ACA_4835, [123]) := by rfl
theorem hlift_R35A_4835 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_4835 ++ 123 :: extra)) = some (R35ACA_4835, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_4835 123 R35ACA_4835 R35Ahclosed_4835

def R35ACS_4836 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 53, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4836 : (Unit) := (())
theorem R35Ahclosed_4836 : (cSkipVal 999998 (R35ACS_4836 ++ [44])) = some (R35ACA_4836, [44]) := by rfl
theorem hlift_R35A_4836 : ∀ extra : List Nat, (cSkipVal 999998 (R35ACS_4836 ++ 44 :: extra)) = some (R35ACA_4836, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999998) R35ACS_4836 44 R35ACA_4836 R35Ahclosed_4836

def R35ACS_4837 : List Nat := [44]
def R35ACA_4837 : (Unit) := (())
theorem R35Ahclosed_4837 : ((sExpectLitM [44] (999998)) (R35ACS_4837 ++ [34])) = some (R35ACA_4837, [34]) := by rfl
theorem hlift_R35A_4837 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_4837 ++ 34 :: extra)) = some (R35ACA_4837, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_4837 34 R35ACA_4837 R35Ahclosed_4837

def R35ACS_4838 : List Nat := [34, 105, 100, 34]
def R35ACA_4838 : (Unit) := (())
theorem R35Ahclosed_4838 : ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_4838 ++ [58])) = some (R35ACA_4838, [58]) := by rfl
theorem hlift_R35A_4838 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_4838 ++ 58 :: extra)) = some (R35ACA_4838, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999998)) R35ACS_4838 58 R35ACA_4838 R35Ahclosed_4838

def R35ACS_4839 : List Nat := [58]
def R35ACA_4839 : (Unit) := (())
theorem R35Ahclosed_4839 : ((sExpectLitM [58] (999998)) (R35ACS_4839 ++ [52])) = some (R35ACA_4839, [52]) := by rfl
theorem hlift_R35A_4839 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_4839 ++ 52 :: extra)) = some (R35ACA_4839, 52 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_4839 52 R35ACA_4839 R35Ahclosed_4839

def R35ACS_4840 : List Nat := [52, 49, 51]
def R35ACA_4840 : (Nat) := (413)
theorem R35Ahclosed_4840 : (cNat 999998 (R35ACS_4840 ++ [44])) = some (R35ACA_4840, [44]) := by rfl
theorem hlift_R35A_4840 : ∀ extra : List Nat, (cNat 999998 (R35ACS_4840 ++ 44 :: extra)) = some (R35ACA_4840, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999998) R35ACS_4840 44 R35ACA_4840 R35Ahclosed_4840

def R35ACS_4841 : List Nat := [44]
def R35ACA_4841 : (Unit) := (())
theorem R35Ahclosed_4841 : ((sExpectLitM [44] (999998)) (R35ACS_4841 ++ [34])) = some (R35ACA_4841, [34]) := by rfl
theorem hlift_R35A_4841 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_4841 ++ 34 :: extra)) = some (R35ACA_4841, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_4841 34 R35ACA_4841 R35Ahclosed_4841

def R35ACS_4842 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_4842 : (Unit) := (())
theorem R35Ahclosed_4842 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_4842 ++ [58])) = some (R35ACA_4842, [58]) := by rfl
theorem hlift_R35A_4842 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_4842 ++ 58 :: extra)) = some (R35ACA_4842, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) R35ACS_4842 58 R35ACA_4842 R35Ahclosed_4842

def R35ACS_4843 : List Nat := [58]
def R35ACA_4843 : (Unit) := (())
theorem R35Ahclosed_4843 : ((sExpectLitM [58] (999998)) (R35ACS_4843 ++ [91])) = some (R35ACA_4843, [91]) := by rfl
theorem hlift_R35A_4843 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_4843 ++ 91 :: extra)) = some (R35ACA_4843, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_4843 91 R35ACA_4843 R35Ahclosed_4843

def R35ACS_4844 : List Nat := [91]
def R35ACA_4844 : (Unit) := (())
theorem R35Ahclosed_4844 : ((sExpectLitM [91] (999998)) (R35ACS_4844 ++ [123])) = some (R35ACA_4844, [123]) := by rfl
theorem hlift_R35A_4844 : ∀ extra : List Nat, ((sExpectLitM [91] (999998)) (R35ACS_4844 ++ 123 :: extra)) = some (R35ACA_4844, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999998)) R35ACS_4844 123 R35ACA_4844 R35Ahclosed_4844

def R35ACS_4845 : List Nat := []
def R35ACA_4845 : (Unit) := (())
theorem R35Ahclosed_4845 : (sSkipWsM 999997 (R35ACS_4845 ++ [123])) = some (R35ACA_4845, [123]) := by rfl
theorem hlift_R35A_4845 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_4845 ++ 123 :: extra)) = some (R35ACA_4845, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_4845 123 R35ACA_4845 R35Ahclosed_4845

def R35ACS_4846 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 53, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 53, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 57, 56, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4846 : (CStmt) := ((CStmt.mk 1983 (CStKind.ckStorageLive 0)))
theorem R35Ahclosed_4846 : (cStmt 999997 (R35ACS_4846 ++ [44])) = some (R35ACA_4846, [44]) := by rfl
theorem hlift_R35A_4846 : ∀ extra : List Nat, (cStmt 999997 (R35ACS_4846 ++ 44 :: extra)) = some (R35ACA_4846, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999997) R35ACS_4846 44 R35ACA_4846 R35Ahclosed_4846

def R35ACS_4847 : List Nat := []
def R35ACA_4847 : (Unit) := (())
theorem R35Ahclosed_4847 : (sSkipWsM 999997 (R35ACS_4847 ++ [44])) = some (R35ACA_4847, [44]) := by rfl
theorem hlift_R35A_4847 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_4847 ++ 44 :: extra)) = some (R35ACA_4847, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_4847 44 R35ACA_4847 R35Ahclosed_4847

end MirAlloc
