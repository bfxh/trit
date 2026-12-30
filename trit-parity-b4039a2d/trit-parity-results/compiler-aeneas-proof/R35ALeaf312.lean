import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4992 : List Nat := []
def R35ACA_4992 : (Unit) := (())
theorem R35Ahclosed_4992 : (sSkipWsM 999964 (R35ACS_4992 ++ [123])) = some (R35ACA_4992, [123]) := by rfl
theorem hlift_R35A_4992 : ∀ extra : List Nat, (sSkipWsM 999964 (R35ACS_4992 ++ 123 :: extra)) = some (R35ACA_4992, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999964) R35ACS_4992 123 R35ACA_4992 R35Ahclosed_4992

def R35ACS_4993 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 49, 55, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4993 : (CStmt) := ((CStmt.mk 2017 CStKind.ckReturn))
theorem R35Ahclosed_4993 : (cStmt 999964 (R35ACS_4993 ++ [93])) = some (R35ACA_4993, [93]) := by rfl
theorem hlift_R35A_4993 : ∀ extra : List Nat, (cStmt 999964 (R35ACS_4993 ++ 93 :: extra)) = some (R35ACA_4993, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999964) R35ACS_4993 93 R35ACA_4993 R35Ahclosed_4993

def R35ACS_4994 : List Nat := []
def R35ACA_4994 : (Unit) := (())
theorem R35Ahclosed_4994 : (sSkipWsM 999964 (R35ACS_4994 ++ [93])) = some (R35ACA_4994, [93]) := by rfl
theorem hlift_R35A_4994 : ∀ extra : List Nat, (sSkipWsM 999964 (R35ACS_4994 ++ 93 :: extra)) = some (R35ACA_4994, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999964) R35ACS_4994 93 R35ACA_4994 R35Ahclosed_4994

def R35ACS_4995 : List Nat := [125]
def R35ACA_4995 : (Unit) := (())
theorem R35Ahclosed_4995 : ((sExpectLitM [125] (999974)) (R35ACS_4995 ++ [93])) = some (R35ACA_4995, [93]) := by rfl
theorem hlift_R35A_4995 : ∀ extra : List Nat, ((sExpectLitM [125] (999974)) (R35ACS_4995 ++ 93 :: extra)) = some (R35ACA_4995, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999974)) R35ACS_4995 93 R35ACA_4995 R35Ahclosed_4995

def R35ACS_4996 : List Nat := []
def R35ACA_4996 : (Unit) := (())
theorem R35Ahclosed_4996 : (sSkipWsM 999975 (R35ACS_4996 ++ [93])) = some (R35ACA_4996, [93]) := by rfl
theorem hlift_R35A_4996 : ∀ extra : List Nat, (sSkipWsM 999975 (R35ACS_4996 ++ 93 :: extra)) = some (R35ACA_4996, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999975) R35ACS_4996 93 R35ACA_4996 R35Ahclosed_4996

def R35ACS_4997 : List Nat := [125]
def R35ACA_4997 : (Unit) := (())
theorem R35Ahclosed_4997 : ((sExpectLitM [125] (999977)) (R35ACS_4997 ++ [125])) = some (R35ACA_4997, [125]) := by rfl
theorem hlift_R35A_4997 : ∀ extra : List Nat, ((sExpectLitM [125] (999977)) (R35ACS_4997 ++ 125 :: extra)) = some (R35ACA_4997, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999977)) R35ACS_4997 125 R35ACA_4997 R35Ahclosed_4997

def R35ACS_4998 : List Nat := [125]
def R35ACA_4998 : (Unit) := (())
theorem R35Ahclosed_4998 : ((sExpectLitM [125] (999977)) (R35ACS_4998 ++ [44])) = some (R35ACA_4998, [44]) := by rfl
theorem hlift_R35A_4998 : ∀ extra : List Nat, ((sExpectLitM [125] (999977)) (R35ACS_4998 ++ 44 :: extra)) = some (R35ACA_4998, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999977)) R35ACS_4998 44 R35ACA_4998 R35Ahclosed_4998

def R35ACS_4999 : List Nat := [44]
def R35ACA_4999 : (Unit) := (())
theorem R35Ahclosed_4999 : ((sExpectLitM [44] (999978)) (R35ACS_4999 ++ [34])) = some (R35ACA_4999, [34]) := by rfl
theorem hlift_R35A_4999 : ∀ extra : List Nat, ((sExpectLitM [44] (999978)) (R35ACS_4999 ++ 34 :: extra)) = some (R35ACA_4999, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999978)) R35ACS_4999 34 R35ACA_4999 R35Ahclosed_4999

def R35ACS_5000 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_5000 : (Unit) := (())
theorem R35Ahclosed_5000 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999978)) (R35ACS_5000 ++ [58])) = some (R35ACA_5000, [58]) := by rfl
theorem hlift_R35A_5000 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999978)) (R35ACS_5000 ++ 58 :: extra)) = some (R35ACA_5000, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999978)) R35ACS_5000 58 R35ACA_5000 R35Ahclosed_5000

def R35ACS_5001 : List Nat := [58]
def R35ACA_5001 : (Unit) := (())
theorem R35Ahclosed_5001 : ((sExpectLitM [58] (999978)) (R35ACS_5001 ++ [91])) = some (R35ACA_5001, [91]) := by rfl
theorem hlift_R35A_5001 : ∀ extra : List Nat, ((sExpectLitM [58] (999978)) (R35ACS_5001 ++ 91 :: extra)) = some (R35ACA_5001, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999978)) R35ACS_5001 91 R35ACA_5001 R35Ahclosed_5001

def R35ACS_5002 : List Nat := [91, 93]
def R35ACA_5002 : (Unit) := (())
theorem R35Ahclosed_5002 : (cSkipVal 999978 (R35ACS_5002 ++ [125])) = some (R35ACA_5002, [125]) := by rfl
theorem hlift_R35A_5002 : ∀ extra : List Nat, (cSkipVal 999978 (R35ACS_5002 ++ 125 :: extra)) = some (R35ACA_5002, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999978) R35ACS_5002 125 R35ACA_5002 R35Ahclosed_5002

def R35ACS_5003 : List Nat := [125]
def R35ACA_5003 : (Unit) := (())
theorem R35Ahclosed_5003 : ((sExpectLitM [125] (999978)) (R35ACS_5003 ++ [44])) = some (R35ACA_5003, [44]) := by rfl
theorem hlift_R35A_5003 : ∀ extra : List Nat, ((sExpectLitM [125] (999978)) (R35ACS_5003 ++ 44 :: extra)) = some (R35ACA_5003, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999978)) R35ACS_5003 44 R35ACA_5003 R35Ahclosed_5003

def R35ACS_5004 : List Nat := []
def R35ACA_5004 : (Unit) := (())
theorem R35Ahclosed_5004 : (sSkipWsM 999979 (R35ACS_5004 ++ [44])) = some (R35ACA_5004, [44]) := by rfl
theorem hlift_R35A_5004 : ∀ extra : List Nat, (sSkipWsM 999979 (R35ACS_5004 ++ 44 :: extra)) = some (R35ACA_5004, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999979) R35ACS_5004 44 R35ACA_5004 R35Ahclosed_5004

def R35ACS_5005 : List Nat := []
def R35ACA_5005 : (Unit) := (())
theorem R35Ahclosed_5005 : (sSkipWsM 999978 (R35ACS_5005 ++ [123])) = some (R35ACA_5005, [123]) := by rfl
theorem hlift_R35A_5005 : ∀ extra : List Nat, (sSkipWsM 999978 (R35ACS_5005 ++ 123 :: extra)) = some (R35ACA_5005, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999978) R35ACS_5005 123 R35ACA_5005 R35Ahclosed_5005

def R35ACS_5006 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 50, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 49, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5006 : (CStmt) := ((CStmt.mk 2019 (CStKind.ckStorageDead 10)))
theorem R35Ahclosed_5006 : (cStmt 999978 (R35ACS_5006 ++ [44])) = some (R35ACA_5006, [44]) := by rfl
theorem hlift_R35A_5006 : ∀ extra : List Nat, (cStmt 999978 (R35ACS_5006 ++ 44 :: extra)) = some (R35ACA_5006, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999978) R35ACS_5006 44 R35ACA_5006 R35Ahclosed_5006

def R35ACS_5007 : List Nat := []
def R35ACA_5007 : (Unit) := (())
theorem R35Ahclosed_5007 : (sSkipWsM 999978 (R35ACS_5007 ++ [44])) = some (R35ACA_5007, [44]) := by rfl
theorem hlift_R35A_5007 : ∀ extra : List Nat, (sSkipWsM 999978 (R35ACS_5007 ++ 44 :: extra)) = some (R35ACA_5007, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999978) R35ACS_5007 44 R35ACA_5007 R35Ahclosed_5007

end MirAlloc
