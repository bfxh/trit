import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3872 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 54, 48, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 57, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3872 : (CStmt) := ((CStmt.mk 1608 (CStKind.ckStorageDead 29)))
theorem R35Ahclosed_3872 : (cStmt 999946 (R35ACS_3872 ++ [44])) = some (R35ACA_3872, [44]) := by rfl
theorem hlift_R35A_3872 : ∀ extra : List Nat, (cStmt 999946 (R35ACS_3872 ++ 44 :: extra)) = some (R35ACA_3872, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999946) R35ACS_3872 44 R35ACA_3872 R35Ahclosed_3872

def R35ACS_3873 : List Nat := []
def R35ACA_3873 : (Unit) := (())
theorem R35Ahclosed_3873 : (sSkipWsM 999946 (R35ACS_3873 ++ [44])) = some (R35ACA_3873, [44]) := by rfl
theorem hlift_R35A_3873 : ∀ extra : List Nat, (sSkipWsM 999946 (R35ACS_3873 ++ 44 :: extra)) = some (R35ACA_3873, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999946) R35ACS_3873 44 R35ACA_3873 R35Ahclosed_3873

def R35ACS_3874 : List Nat := []
def R35ACA_3874 : (Unit) := (())
theorem R35Ahclosed_3874 : (sSkipWsM 999945 (R35ACS_3874 ++ [123])) = some (R35ACA_3874, [123]) := by rfl
theorem hlift_R35A_3874 : ∀ extra : List Nat, (sSkipWsM 999945 (R35ACS_3874 ++ 123 :: extra)) = some (R35ACA_3874, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999945) R35ACS_3874 123 R35ACA_3874 R35Ahclosed_3874

def R35ACS_3875 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 54, 48, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3875 : (CStmt) := ((CStmt.mk 1609 (CStKind.ckStorageDead 27)))
theorem R35Ahclosed_3875 : (cStmt 999945 (R35ACS_3875 ++ [44])) = some (R35ACA_3875, [44]) := by rfl
theorem hlift_R35A_3875 : ∀ extra : List Nat, (cStmt 999945 (R35ACS_3875 ++ 44 :: extra)) = some (R35ACA_3875, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999945) R35ACS_3875 44 R35ACA_3875 R35Ahclosed_3875

def R35ACS_3876 : List Nat := []
def R35ACA_3876 : (Unit) := (())
theorem R35Ahclosed_3876 : (sSkipWsM 999945 (R35ACS_3876 ++ [44])) = some (R35ACA_3876, [44]) := by rfl
theorem hlift_R35A_3876 : ∀ extra : List Nat, (sSkipWsM 999945 (R35ACS_3876 ++ 44 :: extra)) = some (R35ACA_3876, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999945) R35ACS_3876 44 R35ACA_3876 R35Ahclosed_3876

def R35ACS_3877 : List Nat := []
def R35ACA_3877 : (Unit) := (())
theorem R35Ahclosed_3877 : (sSkipWsM 999944 (R35ACS_3877 ++ [123])) = some (R35ACA_3877, [123]) := by rfl
theorem hlift_R35A_3877 : ∀ extra : List Nat, (sSkipWsM 999944 (R35ACS_3877 ++ 123 :: extra)) = some (R35ACA_3877, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999944) R35ACS_3877 123 R35ACA_3877 R35Ahclosed_3877

def R35ACS_3878 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 54, 49, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 54, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3878 : (CStmt) := ((CStmt.mk 1611 (CStKind.ckStorageDead 26)))
theorem R35Ahclosed_3878 : (cStmt 999944 (R35ACS_3878 ++ [44])) = some (R35ACA_3878, [44]) := by rfl
theorem hlift_R35A_3878 : ∀ extra : List Nat, (cStmt 999944 (R35ACS_3878 ++ 44 :: extra)) = some (R35ACA_3878, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999944) R35ACS_3878 44 R35ACA_3878 R35Ahclosed_3878

def R35ACS_3879 : List Nat := []
def R35ACA_3879 : (Unit) := (())
theorem R35Ahclosed_3879 : (sSkipWsM 999944 (R35ACS_3879 ++ [44])) = some (R35ACA_3879, [44]) := by rfl
theorem hlift_R35A_3879 : ∀ extra : List Nat, (sSkipWsM 999944 (R35ACS_3879 ++ 44 :: extra)) = some (R35ACA_3879, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999944) R35ACS_3879 44 R35ACA_3879 R35Ahclosed_3879

def R35ACS_3880 : List Nat := []
def R35ACA_3880 : (Unit) := (())
theorem R35Ahclosed_3880 : (sSkipWsM 999943 (R35ACS_3880 ++ [123])) = some (R35ACA_3880, [123]) := by rfl
theorem hlift_R35A_3880 : ∀ extra : List Nat, (sSkipWsM 999943 (R35ACS_3880 ++ 123 :: extra)) = some (R35ACA_3880, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999943) R35ACS_3880 123 R35ACA_3880 R35Ahclosed_3880

def R35ACS_3881 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 57, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 54, 49, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3881 : (CStmt) := ((CStmt.mk 1612 (CStKind.ckStorageDead 22)))
theorem R35Ahclosed_3881 : (cStmt 999943 (R35ACS_3881 ++ [44])) = some (R35ACA_3881, [44]) := by rfl
theorem hlift_R35A_3881 : ∀ extra : List Nat, (cStmt 999943 (R35ACS_3881 ++ 44 :: extra)) = some (R35ACA_3881, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999943) R35ACS_3881 44 R35ACA_3881 R35Ahclosed_3881

def R35ACS_3882 : List Nat := []
def R35ACA_3882 : (Unit) := (())
theorem R35Ahclosed_3882 : (sSkipWsM 999943 (R35ACS_3882 ++ [44])) = some (R35ACA_3882, [44]) := by rfl
theorem hlift_R35A_3882 : ∀ extra : List Nat, (sSkipWsM 999943 (R35ACS_3882 ++ 44 :: extra)) = some (R35ACA_3882, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999943) R35ACS_3882 44 R35ACA_3882 R35Ahclosed_3882

def R35ACS_3883 : List Nat := []
def R35ACA_3883 : (Unit) := (())
theorem R35Ahclosed_3883 : (sSkipWsM 999942 (R35ACS_3883 ++ [123])) = some (R35ACA_3883, [123]) := by rfl
theorem hlift_R35A_3883 : ∀ extra : List Nat, (sSkipWsM 999942 (R35ACS_3883 ++ 123 :: extra)) = some (R35ACA_3883, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999942) R35ACS_3883 123 R35ACA_3883 R35Ahclosed_3883

def R35ACS_3884 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 48, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 51, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 54, 49, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 49, 48, 54, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3884 : (CStmt) := ((CStmt.mk 1614 (CStKind.ckStorageLive 106)))
theorem R35Ahclosed_3884 : (cStmt 999942 (R35ACS_3884 ++ [44])) = some (R35ACA_3884, [44]) := by rfl
theorem hlift_R35A_3884 : ∀ extra : List Nat, (cStmt 999942 (R35ACS_3884 ++ 44 :: extra)) = some (R35ACA_3884, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999942) R35ACS_3884 44 R35ACA_3884 R35Ahclosed_3884

def R35ACS_3885 : List Nat := []
def R35ACA_3885 : (Unit) := (())
theorem R35Ahclosed_3885 : (sSkipWsM 999942 (R35ACS_3885 ++ [44])) = some (R35ACA_3885, [44]) := by rfl
theorem hlift_R35A_3885 : ∀ extra : List Nat, (sSkipWsM 999942 (R35ACS_3885 ++ 44 :: extra)) = some (R35ACA_3885, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999942) R35ACS_3885 44 R35ACA_3885 R35Ahclosed_3885

def R35ACS_3886 : List Nat := []
def R35ACA_3886 : (Unit) := (())
theorem R35Ahclosed_3886 : (sSkipWsM 999941 (R35ACS_3886 ++ [123])) = some (R35ACA_3886, [123]) := by rfl
theorem hlift_R35A_3886 : ∀ extra : List Nat, (sSkipWsM 999941 (R35ACS_3886 ++ 123 :: extra)) = some (R35ACA_3886, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999941) R35ACS_3886 123 R35ACA_3886 R35Ahclosed_3886

def R35ACS_3887 : List Nat := [123]
def R35ACA_3887 : (Unit) := (())
theorem R35Ahclosed_3887 : ((sExpectLitM [123] (999940)) (R35ACS_3887 ++ [34])) = some (R35ACA_3887, [34]) := by rfl
theorem hlift_R35A_3887 : ∀ extra : List Nat, ((sExpectLitM [123] (999940)) (R35ACS_3887 ++ 34 :: extra)) = some (R35ACA_3887, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999940)) R35ACS_3887 34 R35ACA_3887 R35Ahclosed_3887

end MirAlloc
