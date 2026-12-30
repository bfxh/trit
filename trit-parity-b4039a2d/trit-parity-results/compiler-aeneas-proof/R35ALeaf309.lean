import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4944 : List Nat := [52, 48, 52]
def R35ACA_4944 : (Nat) := (404)
theorem R35Ahclosed_4944 : (cNat 999975 (R35ACS_4944 ++ [44])) = some (R35ACA_4944, [44]) := by rfl
theorem hlift_R35A_4944 : ∀ extra : List Nat, (cNat 999975 (R35ACS_4944 ++ 44 :: extra)) = some (R35ACA_4944, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999975) R35ACS_4944 44 R35ACA_4944 R35Ahclosed_4944

def R35ACS_4945 : List Nat := [44]
def R35ACA_4945 : (Unit) := (())
theorem R35Ahclosed_4945 : ((sExpectLitM [44] (999975)) (R35ACS_4945 ++ [34])) = some (R35ACA_4945, [34]) := by rfl
theorem hlift_R35A_4945 : ∀ extra : List Nat, ((sExpectLitM [44] (999975)) (R35ACS_4945 ++ 34 :: extra)) = some (R35ACA_4945, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999975)) R35ACS_4945 34 R35ACA_4945 R35Ahclosed_4945

def R35ACS_4946 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_4946 : (Unit) := (())
theorem R35Ahclosed_4946 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999975)) (R35ACS_4946 ++ [58])) = some (R35ACA_4946, [58]) := by rfl
theorem hlift_R35A_4946 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999975)) (R35ACS_4946 ++ 58 :: extra)) = some (R35ACA_4946, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999975)) R35ACS_4946 58 R35ACA_4946 R35Ahclosed_4946

def R35ACS_4947 : List Nat := [58]
def R35ACA_4947 : (Unit) := (())
theorem R35Ahclosed_4947 : ((sExpectLitM [58] (999975)) (R35ACS_4947 ++ [91])) = some (R35ACA_4947, [91]) := by rfl
theorem hlift_R35A_4947 : ∀ extra : List Nat, ((sExpectLitM [58] (999975)) (R35ACS_4947 ++ 91 :: extra)) = some (R35ACA_4947, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999975)) R35ACS_4947 91 R35ACA_4947 R35Ahclosed_4947

def R35ACS_4948 : List Nat := [91]
def R35ACA_4948 : (Unit) := (())
theorem R35Ahclosed_4948 : ((sExpectLitM [91] (999975)) (R35ACS_4948 ++ [93])) = some (R35ACA_4948, [93]) := by rfl
theorem hlift_R35A_4948 : ∀ extra : List Nat, ((sExpectLitM [91] (999975)) (R35ACS_4948 ++ 93 :: extra)) = some (R35ACA_4948, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999975)) R35ACS_4948 93 R35ACA_4948 R35Ahclosed_4948

def R35ACS_4949 : List Nat := []
def R35ACA_4949 : (Unit) := (())
theorem R35Ahclosed_4949 : (sSkipWsM 999974 (R35ACS_4949 ++ [93])) = some (R35ACA_4949, [93]) := by rfl
theorem hlift_R35A_4949 : ∀ extra : List Nat, (sSkipWsM 999974 (R35ACS_4949 ++ 93 :: extra)) = some (R35ACA_4949, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999974) R35ACS_4949 93 R35ACA_4949 R35Ahclosed_4949

def R35ACS_4950 : List Nat := [125]
def R35ACA_4950 : (Unit) := (())
theorem R35Ahclosed_4950 : ((sExpectLitM [125] (999975)) (R35ACS_4950 ++ [44])) = some (R35ACA_4950, [44]) := by rfl
theorem hlift_R35A_4950 : ∀ extra : List Nat, ((sExpectLitM [125] (999975)) (R35ACS_4950 ++ 44 :: extra)) = some (R35ACA_4950, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999975)) R35ACS_4950 44 R35ACA_4950 R35Ahclosed_4950

def R35ACS_4951 : List Nat := []
def R35ACA_4951 : (Unit) := (())
theorem R35Ahclosed_4951 : (sSkipWsM 999976 (R35ACS_4951 ++ [44])) = some (R35ACA_4951, [44]) := by rfl
theorem hlift_R35A_4951 : ∀ extra : List Nat, (sSkipWsM 999976 (R35ACS_4951 ++ 44 :: extra)) = some (R35ACA_4951, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999976) R35ACS_4951 44 R35ACA_4951 R35Ahclosed_4951

def R35ACS_4952 : List Nat := []
def R35ACA_4952 : (Unit) := (())
theorem R35Ahclosed_4952 : (sSkipWsM 999975 (R35ACS_4952 ++ [123])) = some (R35ACA_4952, [123]) := by rfl
theorem hlift_R35A_4952 : ∀ extra : List Nat, (sSkipWsM 999975 (R35ACS_4952 ++ 123 :: extra)) = some (R35ACA_4952, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999975) R35ACS_4952 123 R35ACA_4952 R35Ahclosed_4952

def R35ACS_4953 : List Nat := [123]
def R35ACA_4953 : (Unit) := (())
theorem R35Ahclosed_4953 : ((sExpectLitM [123] (999974)) (R35ACS_4953 ++ [34])) = some (R35ACA_4953, [34]) := by rfl
theorem hlift_R35A_4953 : ∀ extra : List Nat, ((sExpectLitM [123] (999974)) (R35ACS_4953 ++ 34 :: extra)) = some (R35ACA_4953, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999974)) R35ACS_4953 34 R35ACA_4953 R35Ahclosed_4953

def R35ACS_4954 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4954 : (Unit) := (())
theorem R35Ahclosed_4954 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999974)) (R35ACS_4954 ++ [58])) = some (R35ACA_4954, [58]) := by rfl
theorem hlift_R35A_4954 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999974)) (R35ACS_4954 ++ 58 :: extra)) = some (R35ACA_4954, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999974)) R35ACS_4954 58 R35ACA_4954 R35Ahclosed_4954

def R35ACS_4955 : List Nat := [58]
def R35ACA_4955 : (Unit) := (())
theorem R35Ahclosed_4955 : ((sExpectLitM [58] (999974)) (R35ACS_4955 ++ [123])) = some (R35ACA_4955, [123]) := by rfl
theorem hlift_R35A_4955 : ∀ extra : List Nat, ((sExpectLitM [58] (999974)) (R35ACS_4955 ++ 123 :: extra)) = some (R35ACA_4955, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999974)) R35ACS_4955 123 R35ACA_4955 R35Ahclosed_4955

def R35ACS_4956 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 50, 51, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 55, 44, 34, 99, 111, 108, 34, 58, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4956 : (Unit) := (())
theorem R35Ahclosed_4956 : (cSkipVal 999974 (R35ACS_4956 ++ [44])) = some (R35ACA_4956, [44]) := by rfl
theorem hlift_R35A_4956 : ∀ extra : List Nat, (cSkipVal 999974 (R35ACS_4956 ++ 44 :: extra)) = some (R35ACA_4956, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999974) R35ACS_4956 44 R35ACA_4956 R35Ahclosed_4956

def R35ACS_4957 : List Nat := [44]
def R35ACA_4957 : (Unit) := (())
theorem R35Ahclosed_4957 : ((sExpectLitM [44] (999974)) (R35ACS_4957 ++ [34])) = some (R35ACA_4957, [34]) := by rfl
theorem hlift_R35A_4957 : ∀ extra : List Nat, ((sExpectLitM [44] (999974)) (R35ACS_4957 ++ 34 :: extra)) = some (R35ACA_4957, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999974)) R35ACS_4957 34 R35ACA_4957 R35Ahclosed_4957

def R35ACS_4958 : List Nat := [34, 105, 100, 34]
def R35ACA_4958 : (Unit) := (())
theorem R35Ahclosed_4958 : ((sExpectLitM [34, 105, 100, 34] (999974)) (R35ACS_4958 ++ [58])) = some (R35ACA_4958, [58]) := by rfl
theorem hlift_R35A_4958 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999974)) (R35ACS_4958 ++ 58 :: extra)) = some (R35ACA_4958, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999974)) R35ACS_4958 58 R35ACA_4958 R35Ahclosed_4958

def R35ACS_4959 : List Nat := [58]
def R35ACA_4959 : (Unit) := (())
theorem R35Ahclosed_4959 : ((sExpectLitM [58] (999974)) (R35ACS_4959 ++ [52])) = some (R35ACA_4959, [52]) := by rfl
theorem hlift_R35A_4959 : ∀ extra : List Nat, ((sExpectLitM [58] (999974)) (R35ACS_4959 ++ 52 :: extra)) = some (R35ACA_4959, 52 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999974)) R35ACS_4959 52 R35ACA_4959 R35Ahclosed_4959

end MirAlloc
