import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4928 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_4928 : (Unit) := (())
theorem R35Ahclosed_4928 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999977)) (R35ACS_4928 ++ [58])) = some (R35ACA_4928, [58]) := by rfl
theorem hlift_R35A_4928 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999977)) (R35ACS_4928 ++ 58 :: extra)) = some (R35ACA_4928, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999977)) R35ACS_4928 58 R35ACA_4928 R35Ahclosed_4928

def R35ACS_4929 : List Nat := [58]
def R35ACA_4929 : (Unit) := (())
theorem R35Ahclosed_4929 : ((sExpectLitM [58] (999977)) (R35ACS_4929 ++ [48])) = some (R35ACA_4929, [48]) := by rfl
theorem hlift_R35A_4929 : ∀ extra : List Nat, ((sExpectLitM [58] (999977)) (R35ACS_4929 ++ 48 :: extra)) = some (R35ACA_4929, 48 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999977)) R35ACS_4929 48 R35ACA_4929 R35Ahclosed_4929

def R35ACS_4930 : List Nat := [48]
def R35ACA_4930 : (Nat) := (0)
theorem R35Ahclosed_4930 : (cNat 999977 (R35ACS_4930 ++ [125])) = some (R35ACA_4930, [125]) := by rfl
theorem hlift_R35A_4930 : ∀ extra : List Nat, (cNat 999977 (R35ACS_4930 ++ 125 :: extra)) = some (R35ACA_4930, 125 :: extra) :=
  SMMono_lift_cons (cNat_SM 999977) R35ACS_4930 125 R35ACA_4930 R35Ahclosed_4930

def R35ACS_4931 : List Nat := [125]
def R35ACA_4931 : (Unit) := (())
theorem R35Ahclosed_4931 : ((sExpectLitM [125] (999977)) (R35ACS_4931 ++ [44])) = some (R35ACA_4931, [44]) := by rfl
theorem hlift_R35A_4931 : ∀ extra : List Nat, ((sExpectLitM [125] (999977)) (R35ACS_4931 ++ 44 :: extra)) = some (R35ACA_4931, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999977)) R35ACS_4931 44 R35ACA_4931 R35Ahclosed_4931

def R35ACS_4932 : List Nat := [44]
def R35ACA_4932 : (Unit) := (())
theorem R35Ahclosed_4932 : ((sExpectLitM [44] (999977)) (R35ACS_4932 ++ [34])) = some (R35ACA_4932, [34]) := by rfl
theorem hlift_R35A_4932 : ∀ extra : List Nat, ((sExpectLitM [44] (999977)) (R35ACS_4932 ++ 34 :: extra)) = some (R35ACA_4932, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999977)) R35ACS_4932 34 R35ACA_4932 R35Ahclosed_4932

def R35ACS_4933 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_4933 : (Unit) := (())
theorem R35Ahclosed_4933 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999977)) (R35ACS_4933 ++ [58])) = some (R35ACA_4933, [58]) := by rfl
theorem hlift_R35A_4933 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999977)) (R35ACS_4933 ++ 58 :: extra)) = some (R35ACA_4933, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999977)) R35ACS_4933 58 R35ACA_4933 R35Ahclosed_4933

def R35ACS_4934 : List Nat := [58]
def R35ACA_4934 : (Unit) := (())
theorem R35Ahclosed_4934 : ((sExpectLitM [58] (999977)) (R35ACS_4934 ++ [91])) = some (R35ACA_4934, [91]) := by rfl
theorem hlift_R35A_4934 : ∀ extra : List Nat, ((sExpectLitM [58] (999977)) (R35ACS_4934 ++ 91 :: extra)) = some (R35ACA_4934, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999977)) R35ACS_4934 91 R35ACA_4934 R35Ahclosed_4934

def R35ACS_4935 : List Nat := [91]
def R35ACA_4935 : (Unit) := (())
theorem R35Ahclosed_4935 : ((sExpectLitM [91] (999977)) (R35ACS_4935 ++ [123])) = some (R35ACA_4935, [123]) := by rfl
theorem hlift_R35A_4935 : ∀ extra : List Nat, ((sExpectLitM [91] (999977)) (R35ACS_4935 ++ 123 :: extra)) = some (R35ACA_4935, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999977)) R35ACS_4935 123 R35ACA_4935 R35Ahclosed_4935

def R35ACS_4936 : List Nat := []
def R35ACA_4936 : (Unit) := (())
theorem R35Ahclosed_4936 : (sSkipWsM 999976 (R35ACS_4936 ++ [123])) = some (R35ACA_4936, [123]) := by rfl
theorem hlift_R35A_4936 : ∀ extra : List Nat, (sSkipWsM 999976 (R35ACS_4936 ++ 123 :: extra)) = some (R35ACA_4936, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999976) R35ACS_4936 123 R35ACA_4936 R35Ahclosed_4936

def R35ACS_4937 : List Nat := [123]
def R35ACA_4937 : (Unit) := (())
theorem R35Ahclosed_4937 : ((sExpectLitM [123] (999975)) (R35ACS_4937 ++ [34])) = some (R35ACA_4937, [34]) := by rfl
theorem hlift_R35A_4937 : ∀ extra : List Nat, ((sExpectLitM [123] (999975)) (R35ACS_4937 ++ 34 :: extra)) = some (R35ACA_4937, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999975)) R35ACS_4937 34 R35ACA_4937 R35Ahclosed_4937

def R35ACS_4938 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4938 : (Unit) := (())
theorem R35Ahclosed_4938 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999975)) (R35ACS_4938 ++ [58])) = some (R35ACA_4938, [58]) := by rfl
theorem hlift_R35A_4938 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999975)) (R35ACS_4938 ++ 58 :: extra)) = some (R35ACA_4938, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999975)) R35ACS_4938 58 R35ACA_4938 R35Ahclosed_4938

def R35ACS_4939 : List Nat := [58]
def R35ACA_4939 : (Unit) := (())
theorem R35Ahclosed_4939 : ((sExpectLitM [58] (999975)) (R35ACS_4939 ++ [123])) = some (R35ACA_4939, [123]) := by rfl
theorem hlift_R35A_4939 : ∀ extra : List Nat, ((sExpectLitM [58] (999975)) (R35ACS_4939 ++ 123 :: extra)) = some (R35ACA_4939, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999975)) R35ACS_4939 123 R35ACA_4939 R35Ahclosed_4939

def R35ACS_4940 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 54, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4940 : (Unit) := (())
theorem R35Ahclosed_4940 : (cSkipVal 999975 (R35ACS_4940 ++ [44])) = some (R35ACA_4940, [44]) := by rfl
theorem hlift_R35A_4940 : ∀ extra : List Nat, (cSkipVal 999975 (R35ACS_4940 ++ 44 :: extra)) = some (R35ACA_4940, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999975) R35ACS_4940 44 R35ACA_4940 R35Ahclosed_4940

def R35ACS_4941 : List Nat := [44]
def R35ACA_4941 : (Unit) := (())
theorem R35Ahclosed_4941 : ((sExpectLitM [44] (999975)) (R35ACS_4941 ++ [34])) = some (R35ACA_4941, [34]) := by rfl
theorem hlift_R35A_4941 : ∀ extra : List Nat, ((sExpectLitM [44] (999975)) (R35ACS_4941 ++ 34 :: extra)) = some (R35ACA_4941, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999975)) R35ACS_4941 34 R35ACA_4941 R35Ahclosed_4941

def R35ACS_4942 : List Nat := [34, 105, 100, 34]
def R35ACA_4942 : (Unit) := (())
theorem R35Ahclosed_4942 : ((sExpectLitM [34, 105, 100, 34] (999975)) (R35ACS_4942 ++ [58])) = some (R35ACA_4942, [58]) := by rfl
theorem hlift_R35A_4942 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999975)) (R35ACS_4942 ++ 58 :: extra)) = some (R35ACA_4942, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999975)) R35ACS_4942 58 R35ACA_4942 R35Ahclosed_4942

def R35ACS_4943 : List Nat := [58]
def R35ACA_4943 : (Unit) := (())
theorem R35Ahclosed_4943 : ((sExpectLitM [58] (999975)) (R35ACS_4943 ++ [52])) = some (R35ACA_4943, [52]) := by rfl
theorem hlift_R35A_4943 : ∀ extra : List Nat, ((sExpectLitM [58] (999975)) (R35ACS_4943 ++ 52 :: extra)) = some (R35ACA_4943, 52 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999975)) R35ACS_4943 52 R35ACA_4943 R35Ahclosed_4943

end MirAlloc
