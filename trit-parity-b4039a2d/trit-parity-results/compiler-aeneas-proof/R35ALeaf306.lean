import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4896 : List Nat := []
def R35ACA_4896 : (Unit) := (())
theorem R35Ahclosed_4896 : (sSkipWsM 999980 (R35ACS_4896 ++ [123])) = some (R35ACA_4896, [123]) := by rfl
theorem hlift_R35A_4896 : ∀ extra : List Nat, (sSkipWsM 999980 (R35ACS_4896 ++ 123 :: extra)) = some (R35ACA_4896, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999980) R35ACS_4896 123 R35ACA_4896 R35Ahclosed_4896

def R35ACS_4897 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 48, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 65, 115, 115, 105, 103, 110, 34, 58, 91, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 54, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 44, 123, 34, 66, 105, 110, 97, 114, 121, 79, 112, 34, 58, 91, 34, 69, 113, 34, 44, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 55, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 49, 48, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 93, 125, 93, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4897 : (CStmt) := ((CStmt.mk 2006 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crBinary CBOp.cbEq (COperand.coMove (CPlace.mk 7 [])) (COperand.coMove (CPlace.mk 10 []))))))
theorem R35Ahclosed_4897 : (cStmt 999980 (R35ACS_4897 ++ [44])) = some (R35ACA_4897, [44]) := by rfl
theorem hlift_R35A_4897 : ∀ extra : List Nat, (cStmt 999980 (R35ACS_4897 ++ 44 :: extra)) = some (R35ACA_4897, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999980) R35ACS_4897 44 R35ACA_4897 R35Ahclosed_4897

def R35ACS_4898 : List Nat := []
def R35ACA_4898 : (Unit) := (())
theorem R35Ahclosed_4898 : (sSkipWsM 999980 (R35ACS_4898 ++ [44])) = some (R35ACA_4898, [44]) := by rfl
theorem hlift_R35A_4898 : ∀ extra : List Nat, (sSkipWsM 999980 (R35ACS_4898 ++ 44 :: extra)) = some (R35ACA_4898, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999980) R35ACS_4898 44 R35ACA_4898 R35Ahclosed_4898

def R35ACS_4899 : List Nat := []
def R35ACA_4899 : (Unit) := (())
theorem R35Ahclosed_4899 : (sSkipWsM 999979 (R35ACS_4899 ++ [123])) = some (R35ACA_4899, [123]) := by rfl
theorem hlift_R35A_4899 : ∀ extra : List Nat, (sSkipWsM 999979 (R35ACS_4899 ++ 123 :: extra)) = some (R35ACA_4899, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999979) R35ACS_4899 123 R35ACA_4899 R35Ahclosed_4899

def R35ACS_4900 : List Nat := [123]
def R35ACA_4900 : (Unit) := (())
theorem R35Ahclosed_4900 : ((sExpectLitM [123] (999978)) (R35ACS_4900 ++ [34])) = some (R35ACA_4900, [34]) := by rfl
theorem hlift_R35A_4900 : ∀ extra : List Nat, ((sExpectLitM [123] (999978)) (R35ACS_4900 ++ 34 :: extra)) = some (R35ACA_4900, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999978)) R35ACS_4900 34 R35ACA_4900 R35Ahclosed_4900

def R35ACS_4901 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4901 : (Unit) := (())
theorem R35Ahclosed_4901 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999978)) (R35ACS_4901 ++ [58])) = some (R35ACA_4901, [58]) := by rfl
theorem hlift_R35A_4901 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999978)) (R35ACS_4901 ++ 58 :: extra)) = some (R35ACA_4901, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999978)) R35ACS_4901 58 R35ACA_4901 R35Ahclosed_4901

def R35ACS_4902 : List Nat := [58]
def R35ACA_4902 : (Unit) := (())
theorem R35Ahclosed_4902 : ((sExpectLitM [58] (999978)) (R35ACS_4902 ++ [123])) = some (R35ACA_4902, [123]) := by rfl
theorem hlift_R35A_4902 : ∀ extra : List Nat, ((sExpectLitM [58] (999978)) (R35ACS_4902 ++ 123 :: extra)) = some (R35ACA_4902, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999978)) R35ACS_4902 123 R35ACA_4902 R35Ahclosed_4902

def R35ACS_4903 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4903 : (Unit) := (())
theorem R35Ahclosed_4903 : (cSkipVal 999978 (R35ACS_4903 ++ [44])) = some (R35ACA_4903, [44]) := by rfl
theorem hlift_R35A_4903 : ∀ extra : List Nat, (cSkipVal 999978 (R35ACS_4903 ++ 44 :: extra)) = some (R35ACA_4903, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999978) R35ACS_4903 44 R35ACA_4903 R35Ahclosed_4903

def R35ACS_4904 : List Nat := [44]
def R35ACA_4904 : (Unit) := (())
theorem R35Ahclosed_4904 : ((sExpectLitM [44] (999978)) (R35ACS_4904 ++ [34])) = some (R35ACA_4904, [34]) := by rfl
theorem hlift_R35A_4904 : ∀ extra : List Nat, ((sExpectLitM [44] (999978)) (R35ACS_4904 ++ 34 :: extra)) = some (R35ACA_4904, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999978)) R35ACS_4904 34 R35ACA_4904 R35Ahclosed_4904

def R35ACS_4905 : List Nat := [34, 105, 100, 34]
def R35ACA_4905 : (Unit) := (())
theorem R35Ahclosed_4905 : ((sExpectLitM [34, 105, 100, 34] (999978)) (R35ACS_4905 ++ [58])) = some (R35ACA_4905, [58]) := by rfl
theorem hlift_R35A_4905 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999978)) (R35ACS_4905 ++ 58 :: extra)) = some (R35ACA_4905, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999978)) R35ACS_4905 58 R35ACA_4905 R35Ahclosed_4905

def R35ACS_4906 : List Nat := [58]
def R35ACA_4906 : (Unit) := (())
theorem R35Ahclosed_4906 : ((sExpectLitM [58] (999978)) (R35ACS_4906 ++ [50])) = some (R35ACA_4906, [50]) := by rfl
theorem hlift_R35A_4906 : ∀ extra : List Nat, ((sExpectLitM [58] (999978)) (R35ACS_4906 ++ 50 :: extra)) = some (R35ACA_4906, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999978)) R35ACS_4906 50 R35ACA_4906 R35Ahclosed_4906

def R35ACS_4907 : List Nat := [50, 48, 49, 56]
def R35ACA_4907 : (Nat) := (2018)
theorem R35Ahclosed_4907 : (cNat 999978 (R35ACS_4907 ++ [44])) = some (R35ACA_4907, [44]) := by rfl
theorem hlift_R35A_4907 : ∀ extra : List Nat, (cNat 999978 (R35ACS_4907 ++ 44 :: extra)) = some (R35ACA_4907, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999978) R35ACS_4907 44 R35ACA_4907 R35Ahclosed_4907

def R35ACS_4908 : List Nat := [44]
def R35ACA_4908 : (Unit) := (())
theorem R35Ahclosed_4908 : ((sExpectLitM [44] (999978)) (R35ACS_4908 ++ [34])) = some (R35ACA_4908, [34]) := by rfl
theorem hlift_R35A_4908 : ∀ extra : List Nat, ((sExpectLitM [44] (999978)) (R35ACS_4908 ++ 34 :: extra)) = some (R35ACA_4908, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999978)) R35ACS_4908 34 R35ACA_4908 R35Ahclosed_4908

def R35ACS_4909 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_4909 : (Unit) := (())
theorem R35Ahclosed_4909 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999978)) (R35ACS_4909 ++ [58])) = some (R35ACA_4909, [58]) := by rfl
theorem hlift_R35A_4909 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999978)) (R35ACS_4909 ++ 58 :: extra)) = some (R35ACA_4909, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999978)) R35ACS_4909 58 R35ACA_4909 R35Ahclosed_4909

def R35ACS_4910 : List Nat := [58]
def R35ACA_4910 : (Unit) := (())
theorem R35Ahclosed_4910 : ((sExpectLitM [58] (999978)) (R35ACS_4910 ++ [123])) = some (R35ACA_4910, [123]) := by rfl
theorem hlift_R35A_4910 : ∀ extra : List Nat, ((sExpectLitM [58] (999978)) (R35ACS_4910 ++ 123 :: extra)) = some (R35ACA_4910, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999978)) R35ACS_4910 123 R35ACA_4910 R35Ahclosed_4910

def R35ACS_4911 : List Nat := []
def R35ACA_4911 : (Unit) := (())
theorem R35Ahclosed_4911 : ((sSkipWsM (999977)) (R35ACS_4911 ++ [123])) = some (R35ACA_4911, [123]) := by rfl
theorem hlift_R35A_4911 : ∀ extra : List Nat, ((sSkipWsM (999977)) (R35ACS_4911 ++ 123 :: extra)) = some (R35ACA_4911, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999977)) R35ACS_4911 123 R35ACA_4911 R35Ahclosed_4911

end MirAlloc
