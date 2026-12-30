import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2960 : List Nat := [58]
def R35ACA_2960 : (Unit) := (())
theorem R35Ahclosed_2960 : ((sExpectLitM [58] (999931)) (R35ACS_2960 ++ [123])) = some (R35ACA_2960, [123]) := by rfl
theorem hlift_R35A_2960 : ∀ extra : List Nat, ((sExpectLitM [58] (999931)) (R35ACS_2960 ++ 123 :: extra)) = some (R35ACA_2960, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999931)) R35ACS_2960 123 R35ACA_2960 R35Ahclosed_2960

def R35ACS_2961 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2961 : (Unit) := (())
theorem R35Ahclosed_2961 : (cSkipVal 999931 (R35ACS_2961 ++ [44])) = some (R35ACA_2961, [44]) := by rfl
theorem hlift_R35A_2961 : ∀ extra : List Nat, (cSkipVal 999931 (R35ACS_2961 ++ 44 :: extra)) = some (R35ACA_2961, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999931) R35ACS_2961 44 R35ACA_2961 R35Ahclosed_2961

def R35ACS_2962 : List Nat := [44]
def R35ACA_2962 : (Unit) := (())
theorem R35Ahclosed_2962 : ((sExpectLitM [44] (999931)) (R35ACS_2962 ++ [34])) = some (R35ACA_2962, [34]) := by rfl
theorem hlift_R35A_2962 : ∀ extra : List Nat, ((sExpectLitM [44] (999931)) (R35ACS_2962 ++ 34 :: extra)) = some (R35ACA_2962, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999931)) R35ACS_2962 34 R35ACA_2962 R35Ahclosed_2962

def R35ACS_2963 : List Nat := [34, 105, 100, 34]
def R35ACA_2963 : (Unit) := (())
theorem R35Ahclosed_2963 : ((sExpectLitM [34, 105, 100, 34] (999931)) (R35ACS_2963 ++ [58])) = some (R35ACA_2963, [58]) := by rfl
theorem hlift_R35A_2963 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999931)) (R35ACS_2963 ++ 58 :: extra)) = some (R35ACA_2963, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999931)) R35ACS_2963 58 R35ACA_2963 R35Ahclosed_2963

def R35ACS_2964 : List Nat := [58]
def R35ACA_2964 : (Unit) := (())
theorem R35Ahclosed_2964 : ((sExpectLitM [58] (999931)) (R35ACS_2964 ++ [50])) = some (R35ACA_2964, [50]) := by rfl
theorem hlift_R35A_2964 : ∀ extra : List Nat, ((sExpectLitM [58] (999931)) (R35ACS_2964 ++ 50 :: extra)) = some (R35ACA_2964, 50 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999931)) R35ACS_2964 50 R35ACA_2964 R35Ahclosed_2964

def R35ACS_2965 : List Nat := [50, 49, 54]
def R35ACA_2965 : (Nat) := (216)
theorem R35Ahclosed_2965 : (cNat 999931 (R35ACS_2965 ++ [44])) = some (R35ACA_2965, [44]) := by rfl
theorem hlift_R35A_2965 : ∀ extra : List Nat, (cNat 999931 (R35ACS_2965 ++ 44 :: extra)) = some (R35ACA_2965, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999931) R35ACS_2965 44 R35ACA_2965 R35Ahclosed_2965

def R35ACS_2966 : List Nat := [44]
def R35ACA_2966 : (Unit) := (())
theorem R35Ahclosed_2966 : ((sExpectLitM [44] (999931)) (R35ACS_2966 ++ [34])) = some (R35ACA_2966, [34]) := by rfl
theorem hlift_R35A_2966 : ∀ extra : List Nat, ((sExpectLitM [44] (999931)) (R35ACS_2966 ++ 34 :: extra)) = some (R35ACA_2966, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999931)) R35ACS_2966 34 R35ACA_2966 R35Ahclosed_2966

def R35ACS_2967 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_2967 : (Unit) := (())
theorem R35Ahclosed_2967 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999931)) (R35ACS_2967 ++ [58])) = some (R35ACA_2967, [58]) := by rfl
theorem hlift_R35A_2967 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999931)) (R35ACS_2967 ++ 58 :: extra)) = some (R35ACA_2967, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999931)) R35ACS_2967 58 R35ACA_2967 R35Ahclosed_2967

def R35ACS_2968 : List Nat := [58]
def R35ACA_2968 : (Unit) := (())
theorem R35Ahclosed_2968 : ((sExpectLitM [58] (999931)) (R35ACS_2968 ++ [91])) = some (R35ACA_2968, [91]) := by rfl
theorem hlift_R35A_2968 : ∀ extra : List Nat, ((sExpectLitM [58] (999931)) (R35ACS_2968 ++ 91 :: extra)) = some (R35ACA_2968, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999931)) R35ACS_2968 91 R35ACA_2968 R35Ahclosed_2968

def R35ACS_2969 : List Nat := [91]
def R35ACA_2969 : (Unit) := (())
theorem R35Ahclosed_2969 : ((sExpectLitM [91] (999931)) (R35ACS_2969 ++ [93])) = some (R35ACA_2969, [93]) := by rfl
theorem hlift_R35A_2969 : ∀ extra : List Nat, ((sExpectLitM [91] (999931)) (R35ACS_2969 ++ 93 :: extra)) = some (R35ACA_2969, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999931)) R35ACS_2969 93 R35ACA_2969 R35Ahclosed_2969

def R35ACS_2970 : List Nat := []
def R35ACA_2970 : (Unit) := (())
theorem R35Ahclosed_2970 : (sSkipWsM 999930 (R35ACS_2970 ++ [93])) = some (R35ACA_2970, [93]) := by rfl
theorem hlift_R35A_2970 : ∀ extra : List Nat, (sSkipWsM 999930 (R35ACS_2970 ++ 93 :: extra)) = some (R35ACA_2970, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999930) R35ACS_2970 93 R35ACA_2970 R35Ahclosed_2970

def R35ACS_2971 : List Nat := [125]
def R35ACA_2971 : (Unit) := (())
theorem R35Ahclosed_2971 : ((sExpectLitM [125] (999931)) (R35ACS_2971 ++ [93])) = some (R35ACA_2971, [93]) := by rfl
theorem hlift_R35A_2971 : ∀ extra : List Nat, ((sExpectLitM [125] (999931)) (R35ACS_2971 ++ 93 :: extra)) = some (R35ACA_2971, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999931)) R35ACS_2971 93 R35ACA_2971 R35Ahclosed_2971

def R35ACS_2972 : List Nat := []
def R35ACA_2972 : (Unit) := (())
theorem R35Ahclosed_2972 : (sSkipWsM 999932 (R35ACS_2972 ++ [93])) = some (R35ACA_2972, [93]) := by rfl
theorem hlift_R35A_2972 : ∀ extra : List Nat, (sSkipWsM 999932 (R35ACS_2972 ++ 93 :: extra)) = some (R35ACA_2972, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999932) R35ACS_2972 93 R35ACA_2972 R35Ahclosed_2972

def R35ACS_2973 : List Nat := [125]
def R35ACA_2973 : (Unit) := (())
theorem R35Ahclosed_2973 : ((sExpectLitM [125] (999934)) (R35ACS_2973 ++ [125])) = some (R35ACA_2973, [125]) := by rfl
theorem hlift_R35A_2973 : ∀ extra : List Nat, ((sExpectLitM [125] (999934)) (R35ACS_2973 ++ 125 :: extra)) = some (R35ACA_2973, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999934)) R35ACS_2973 125 R35ACA_2973 R35Ahclosed_2973

def R35ACS_2974 : List Nat := [125]
def R35ACA_2974 : (Unit) := (())
theorem R35Ahclosed_2974 : ((sExpectLitM [125] (999934)) (R35ACS_2974 ++ [44])) = some (R35ACA_2974, [44]) := by rfl
theorem hlift_R35A_2974 : ∀ extra : List Nat, ((sExpectLitM [125] (999934)) (R35ACS_2974 ++ 44 :: extra)) = some (R35ACA_2974, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999934)) R35ACS_2974 44 R35ACA_2974 R35Ahclosed_2974

def R35ACS_2975 : List Nat := [44]
def R35ACA_2975 : (Unit) := (())
theorem R35Ahclosed_2975 : ((sExpectLitM [44] (999935)) (R35ACS_2975 ++ [34])) = some (R35ACA_2975, [34]) := by rfl
theorem hlift_R35A_2975 : ∀ extra : List Nat, ((sExpectLitM [44] (999935)) (R35ACS_2975 ++ 34 :: extra)) = some (R35ACA_2975, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999935)) R35ACS_2975 34 R35ACA_2975 R35Ahclosed_2975

end MirAlloc
