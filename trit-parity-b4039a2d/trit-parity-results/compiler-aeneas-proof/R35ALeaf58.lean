import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_928 : List Nat := [123]
def R35ACA_928 : (Unit) := (())
theorem R35Ahclosed_928 : ((sExpectLitM [123] (999931)) (R35ACS_928 ++ [34])) = some (R35ACA_928, [34]) := by rfl
theorem hlift_R35A_928 : ∀ extra : List Nat, ((sExpectLitM [123] (999931)) (R35ACS_928 ++ 34 :: extra)) = some (R35ACA_928, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999931)) R35ACS_928 34 R35ACA_928 R35Ahclosed_928

def R35ACS_929 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_929 : (Unit) := (())
theorem R35Ahclosed_929 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999931)) (R35ACS_929 ++ [58])) = some (R35ACA_929, [58]) := by rfl
theorem hlift_R35A_929 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999931)) (R35ACS_929 ++ 58 :: extra)) = some (R35ACA_929, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999931)) R35ACS_929 58 R35ACA_929 R35Ahclosed_929

def R35ACS_930 : List Nat := [58]
def R35ACA_930 : (Unit) := (())
theorem R35Ahclosed_930 : ((sExpectLitM [58] (999931)) (R35ACS_930 ++ [123])) = some (R35ACA_930, [123]) := by rfl
theorem hlift_R35A_930 : ∀ extra : List Nat, ((sExpectLitM [58] (999931)) (R35ACS_930 ++ 123 :: extra)) = some (R35ACA_930, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999931)) R35ACS_930 123 R35ACA_930 R35Ahclosed_930

def R35ACS_931 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_931 : (Unit) := (())
theorem R35Ahclosed_931 : (cSkipVal 999931 (R35ACS_931 ++ [44])) = some (R35ACA_931, [44]) := by rfl
theorem hlift_R35A_931 : ∀ extra : List Nat, (cSkipVal 999931 (R35ACS_931 ++ 44 :: extra)) = some (R35ACA_931, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999931) R35ACS_931 44 R35ACA_931 R35Ahclosed_931

def R35ACS_932 : List Nat := [44]
def R35ACA_932 : (Unit) := (())
theorem R35Ahclosed_932 : ((sExpectLitM [44] (999931)) (R35ACS_932 ++ [34])) = some (R35ACA_932, [34]) := by rfl
theorem hlift_R35A_932 : ∀ extra : List Nat, ((sExpectLitM [44] (999931)) (R35ACS_932 ++ 34 :: extra)) = some (R35ACA_932, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999931)) R35ACS_932 34 R35ACA_932 R35Ahclosed_932

def R35ACS_933 : List Nat := [34, 105, 100, 34]
def R35ACA_933 : (Unit) := (())
theorem R35Ahclosed_933 : ((sExpectLitM [34, 105, 100, 34] (999931)) (R35ACS_933 ++ [58])) = some (R35ACA_933, [58]) := by rfl
theorem hlift_R35A_933 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999931)) (R35ACS_933 ++ 58 :: extra)) = some (R35ACA_933, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999931)) R35ACS_933 58 R35ACA_933 R35Ahclosed_933

def R35ACS_934 : List Nat := [58]
def R35ACA_934 : (Unit) := (())
theorem R35Ahclosed_934 : ((sExpectLitM [58] (999931)) (R35ACS_934 ++ [53])) = some (R35ACA_934, [53]) := by rfl
theorem hlift_R35A_934 : ∀ extra : List Nat, ((sExpectLitM [58] (999931)) (R35ACS_934 ++ 53 :: extra)) = some (R35ACA_934, 53 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999931)) R35ACS_934 53 R35ACA_934 R35Ahclosed_934

def R35ACS_935 : List Nat := [53, 51]
def R35ACA_935 : (Nat) := (53)
theorem R35Ahclosed_935 : (cNat 999931 (R35ACS_935 ++ [44])) = some (R35ACA_935, [44]) := by rfl
theorem hlift_R35A_935 : ∀ extra : List Nat, (cNat 999931 (R35ACS_935 ++ 44 :: extra)) = some (R35ACA_935, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999931) R35ACS_935 44 R35ACA_935 R35Ahclosed_935

def R35ACS_936 : List Nat := [44]
def R35ACA_936 : (Unit) := (())
theorem R35Ahclosed_936 : ((sExpectLitM [44] (999931)) (R35ACS_936 ++ [34])) = some (R35ACA_936, [34]) := by rfl
theorem hlift_R35A_936 : ∀ extra : List Nat, ((sExpectLitM [44] (999931)) (R35ACS_936 ++ 34 :: extra)) = some (R35ACA_936, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999931)) R35ACS_936 34 R35ACA_936 R35Ahclosed_936

def R35ACS_937 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_937 : (Unit) := (())
theorem R35Ahclosed_937 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999931)) (R35ACS_937 ++ [58])) = some (R35ACA_937, [58]) := by rfl
theorem hlift_R35A_937 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999931)) (R35ACS_937 ++ 58 :: extra)) = some (R35ACA_937, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999931)) R35ACS_937 58 R35ACA_937 R35Ahclosed_937

def R35ACS_938 : List Nat := [58]
def R35ACA_938 : (Unit) := (())
theorem R35Ahclosed_938 : ((sExpectLitM [58] (999931)) (R35ACS_938 ++ [91])) = some (R35ACA_938, [91]) := by rfl
theorem hlift_R35A_938 : ∀ extra : List Nat, ((sExpectLitM [58] (999931)) (R35ACS_938 ++ 91 :: extra)) = some (R35ACA_938, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999931)) R35ACS_938 91 R35ACA_938 R35Ahclosed_938

def R35ACS_939 : List Nat := [91]
def R35ACA_939 : (Unit) := (())
theorem R35Ahclosed_939 : ((sExpectLitM [91] (999931)) (R35ACS_939 ++ [93])) = some (R35ACA_939, [93]) := by rfl
theorem hlift_R35A_939 : ∀ extra : List Nat, ((sExpectLitM [91] (999931)) (R35ACS_939 ++ 93 :: extra)) = some (R35ACA_939, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999931)) R35ACS_939 93 R35ACA_939 R35Ahclosed_939

def R35ACS_940 : List Nat := []
def R35ACA_940 : (Unit) := (())
theorem R35Ahclosed_940 : (sSkipWsM 999930 (R35ACS_940 ++ [93])) = some (R35ACA_940, [93]) := by rfl
theorem hlift_R35A_940 : ∀ extra : List Nat, (sSkipWsM 999930 (R35ACS_940 ++ 93 :: extra)) = some (R35ACA_940, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999930) R35ACS_940 93 R35ACA_940 R35Ahclosed_940

def R35ACS_941 : List Nat := [125]
def R35ACA_941 : (Unit) := (())
theorem R35Ahclosed_941 : ((sExpectLitM [125] (999931)) (R35ACS_941 ++ [93])) = some (R35ACA_941, [93]) := by rfl
theorem hlift_R35A_941 : ∀ extra : List Nat, ((sExpectLitM [125] (999931)) (R35ACS_941 ++ 93 :: extra)) = some (R35ACA_941, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999931)) R35ACS_941 93 R35ACA_941 R35Ahclosed_941

def R35ACS_942 : List Nat := []
def R35ACA_942 : (Unit) := (())
theorem R35Ahclosed_942 : (sSkipWsM 999932 (R35ACS_942 ++ [93])) = some (R35ACA_942, [93]) := by rfl
theorem hlift_R35A_942 : ∀ extra : List Nat, (sSkipWsM 999932 (R35ACS_942 ++ 93 :: extra)) = some (R35ACA_942, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999932) R35ACS_942 93 R35ACA_942 R35Ahclosed_942

def R35ACS_943 : List Nat := [125]
def R35ACA_943 : (Unit) := (())
theorem R35Ahclosed_943 : ((sExpectLitM [125] (999934)) (R35ACS_943 ++ [125])) = some (R35ACA_943, [125]) := by rfl
theorem hlift_R35A_943 : ∀ extra : List Nat, ((sExpectLitM [125] (999934)) (R35ACS_943 ++ 125 :: extra)) = some (R35ACA_943, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999934)) R35ACS_943 125 R35ACA_943 R35Ahclosed_943

end MirAlloc
