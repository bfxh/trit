import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2944 : List Nat := [44]
def R35ACA_2944 : (Unit) := (())
theorem R35Ahclosed_2944 : ((sExpectLitM [44] (999932)) (R35ACS_2944 ++ [34])) = some (R35ACA_2944, [34]) := by rfl
theorem hlift_R35A_2944 : ∀ extra : List Nat, ((sExpectLitM [44] (999932)) (R35ACS_2944 ++ 34 :: extra)) = some (R35ACA_2944, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999932)) R35ACS_2944 34 R35ACA_2944 R35Ahclosed_2944

def R35ACS_2945 : List Nat := [34, 105, 100, 34]
def R35ACA_2945 : (Unit) := (())
theorem R35Ahclosed_2945 : ((sExpectLitM [34, 105, 100, 34] (999932)) (R35ACS_2945 ++ [58])) = some (R35ACA_2945, [58]) := by rfl
theorem hlift_R35A_2945 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999932)) (R35ACS_2945 ++ 58 :: extra)) = some (R35ACA_2945, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999932)) R35ACS_2945 58 R35ACA_2945 R35Ahclosed_2945

def R35ACS_2946 : List Nat := [58]
def R35ACA_2946 : (Unit) := (())
theorem R35Ahclosed_2946 : ((sExpectLitM [58] (999932)) (R35ACS_2946 ++ [50])) = some (R35ACA_2946, [50]) := by rfl
theorem hlift_R35A_2946 : ∀ extra : List Nat, ((sExpectLitM [58] (999932)) (R35ACS_2946 ++ 50 :: extra)) = some (R35ACA_2946, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999932)) R35ACS_2946 50 R35ACA_2946 R35Ahclosed_2946

def R35ACS_2947 : List Nat := [50, 49, 53]
def R35ACA_2947 : (Nat) := (215)
theorem R35Ahclosed_2947 : (cNat 999932 (R35ACS_2947 ++ [44])) = some (R35ACA_2947, [44]) := by rfl
theorem hlift_R35A_2947 : ∀ extra : List Nat, (cNat 999932 (R35ACS_2947 ++ 44 :: extra)) = some (R35ACA_2947, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999932) R35ACS_2947 44 R35ACA_2947 R35Ahclosed_2947

def R35ACS_2948 : List Nat := [44]
def R35ACA_2948 : (Unit) := (())
theorem R35Ahclosed_2948 : ((sExpectLitM [44] (999932)) (R35ACS_2948 ++ [34])) = some (R35ACA_2948, [34]) := by rfl
theorem hlift_R35A_2948 : ∀ extra : List Nat, ((sExpectLitM [44] (999932)) (R35ACS_2948 ++ 34 :: extra)) = some (R35ACA_2948, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999932)) R35ACS_2948 34 R35ACA_2948 R35Ahclosed_2948

def R35ACS_2949 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_2949 : (Unit) := (())
theorem R35Ahclosed_2949 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999932)) (R35ACS_2949 ++ [58])) = some (R35ACA_2949, [58]) := by rfl
theorem hlift_R35A_2949 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999932)) (R35ACS_2949 ++ 58 :: extra)) = some (R35ACA_2949, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999932)) R35ACS_2949 58 R35ACA_2949 R35Ahclosed_2949

def R35ACS_2950 : List Nat := [58]
def R35ACA_2950 : (Unit) := (())
theorem R35Ahclosed_2950 : ((sExpectLitM [58] (999932)) (R35ACS_2950 ++ [91])) = some (R35ACA_2950, [91]) := by rfl
theorem hlift_R35A_2950 : ∀ extra : List Nat, ((sExpectLitM [58] (999932)) (R35ACS_2950 ++ 91 :: extra)) = some (R35ACA_2950, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999932)) R35ACS_2950 91 R35ACA_2950 R35Ahclosed_2950

def R35ACS_2951 : List Nat := [91]
def R35ACA_2951 : (Unit) := (())
theorem R35Ahclosed_2951 : ((sExpectLitM [91] (999932)) (R35ACS_2951 ++ [123])) = some (R35ACA_2951, [123]) := by rfl
theorem hlift_R35A_2951 : ∀ extra : List Nat, ((sExpectLitM [91] (999932)) (R35ACS_2951 ++ 123 :: extra)) = some (R35ACA_2951, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999932)) R35ACS_2951 123 R35ACA_2951 R35Ahclosed_2951

def R35ACS_2952 : List Nat := []
def R35ACA_2952 : (Unit) := (())
theorem R35Ahclosed_2952 : (sSkipWsM 999931 (R35ACS_2952 ++ [123])) = some (R35ACA_2952, [123]) := by rfl
theorem hlift_R35A_2952 : ∀ extra : List Nat, (sSkipWsM 999931 (R35ACS_2952 ++ 123 :: extra)) = some (R35ACA_2952, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999931) R35ACS_2952 123 R35ACA_2952 R35Ahclosed_2952

def R35ACS_2953 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 49, 53, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 114, 101, 97, 107, 34, 58, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2953 : (CStmt) := ((CStmt.mk 1158 (CStKind.ckBreak 0)))
theorem R35Ahclosed_2953 : (cStmt 999931 (R35ACS_2953 ++ [93])) = some (R35ACA_2953, [93]) := by rfl
theorem hlift_R35A_2953 : ∀ extra : List Nat, (cStmt 999931 (R35ACS_2953 ++ 93 :: extra)) = some (R35ACA_2953, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999931) R35ACS_2953 93 R35ACA_2953 R35Ahclosed_2953

def R35ACS_2954 : List Nat := []
def R35ACA_2954 : (Unit) := (())
theorem R35Ahclosed_2954 : (sSkipWsM 999931 (R35ACS_2954 ++ [93])) = some (R35ACA_2954, [93]) := by rfl
theorem hlift_R35A_2954 : ∀ extra : List Nat, (sSkipWsM 999931 (R35ACS_2954 ++ 93 :: extra)) = some (R35ACA_2954, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999931) R35ACS_2954 93 R35ACA_2954 R35Ahclosed_2954

def R35ACS_2955 : List Nat := [125]
def R35ACA_2955 : (Unit) := (())
theorem R35Ahclosed_2955 : ((sExpectLitM [125] (999932)) (R35ACS_2955 ++ [44])) = some (R35ACA_2955, [44]) := by rfl
theorem hlift_R35A_2955 : ∀ extra : List Nat, ((sExpectLitM [125] (999932)) (R35ACS_2955 ++ 44 :: extra)) = some (R35ACA_2955, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999932)) R35ACS_2955 44 R35ACA_2955 R35Ahclosed_2955

def R35ACS_2956 : List Nat := []
def R35ACA_2956 : (Unit) := (())
theorem R35Ahclosed_2956 : (sSkipWsM 999933 (R35ACS_2956 ++ [44])) = some (R35ACA_2956, [44]) := by rfl
theorem hlift_R35A_2956 : ∀ extra : List Nat, (sSkipWsM 999933 (R35ACS_2956 ++ 44 :: extra)) = some (R35ACA_2956, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999933) R35ACS_2956 44 R35ACA_2956 R35Ahclosed_2956

def R35ACS_2957 : List Nat := []
def R35ACA_2957 : (Unit) := (())
theorem R35Ahclosed_2957 : (sSkipWsM 999932 (R35ACS_2957 ++ [123])) = some (R35ACA_2957, [123]) := by rfl
theorem hlift_R35A_2957 : ∀ extra : List Nat, (sSkipWsM 999932 (R35ACS_2957 ++ 123 :: extra)) = some (R35ACA_2957, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999932) R35ACS_2957 123 R35ACA_2957 R35Ahclosed_2957

def R35ACS_2958 : List Nat := [123]
def R35ACA_2958 : (Unit) := (())
theorem R35Ahclosed_2958 : ((sExpectLitM [123] (999931)) (R35ACS_2958 ++ [34])) = some (R35ACA_2958, [34]) := by rfl
theorem hlift_R35A_2958 : ∀ extra : List Nat, ((sExpectLitM [123] (999931)) (R35ACS_2958 ++ 34 :: extra)) = some (R35ACA_2958, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999931)) R35ACS_2958 34 R35ACA_2958 R35Ahclosed_2958

def R35ACS_2959 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_2959 : (Unit) := (())
theorem R35Ahclosed_2959 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999931)) (R35ACS_2959 ++ [58])) = some (R35ACA_2959, [58]) := by rfl
theorem hlift_R35A_2959 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999931)) (R35ACS_2959 ++ 58 :: extra)) = some (R35ACA_2959, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999931)) R35ACS_2959 58 R35ACA_2959 R35Ahclosed_2959

end MirAlloc
