import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2928 : List Nat := [91]
def R35ACA_2928 : (Unit) := (())
theorem R35Ahclosed_2928 : ((sExpectLitM [91] (999934)) (R35ACS_2928 ++ [91])) = some (R35ACA_2928, [91]) := by rfl
theorem hlift_R35A_2928 : ∀ extra : List Nat, ((sExpectLitM [91] (999934)) (R35ACS_2928 ++ 91 :: extra)) = some (R35ACA_2928, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999934)) R35ACS_2928 91 R35ACA_2928 R35Ahclosed_2928

def R35ACS_2929 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 91, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 44, 48, 93, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 83, 105, 103, 110, 101, 100, 34, 58, 34, 73, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 48, 93, 44, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 91, 123, 34, 105, 100, 34, 58, 53, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 44, 49, 93, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 83, 105, 103, 110, 101, 100, 34, 58, 34, 73, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 49, 93, 93]
def R35ACA_2929 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpDisc 5 0) 0), (Prod.mk (CPat.cpDisc 5 1) 1)])
theorem R35Ahclosed_2929 : (cPatBrListLoop 999934 (true) (([] : List (CPat × Nat))) (R35ACS_2929 ++ [44])) = some (R35ACA_2929, [44]) := by rfl
theorem hlift_R35A_2929 : ∀ extra : List Nat, (cPatBrListLoop 999934 (true) (([] : List (CPat × Nat))) (R35ACS_2929 ++ 44 :: extra)) = some (R35ACA_2929, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999934 (true) (([] : List (CPat × Nat)))) R35ACS_2929 44 R35ACA_2929 R35Ahclosed_2929

def R35ACS_2930 : List Nat := [44]
def R35ACA_2930 : (Unit) := (())
theorem R35Ahclosed_2930 : ((sExpectLitM [44] (999934)) (R35ACS_2930 ++ [34])) = some (R35ACA_2930, [34]) := by rfl
theorem hlift_R35A_2930 : ∀ extra : List Nat, ((sExpectLitM [44] (999934)) (R35ACS_2930 ++ 34 :: extra)) = some (R35ACA_2930, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999934)) R35ACS_2930 34 R35ACA_2930 R35Ahclosed_2930

def R35ACS_2931 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_2931 : (Unit) := (())
theorem R35Ahclosed_2931 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999934)) (R35ACS_2931 ++ [58])) = some (R35ACA_2931, [58]) := by rfl
theorem hlift_R35A_2931 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999934)) (R35ACS_2931 ++ 58 :: extra)) = some (R35ACA_2931, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999934)) R35ACS_2931 58 R35ACA_2931 R35Ahclosed_2931

def R35ACS_2932 : List Nat := [58]
def R35ACA_2932 : (Unit) := (())
theorem R35Ahclosed_2932 : ((sExpectLitM [58] (999934)) (R35ACS_2932 ++ [110])) = some (R35ACA_2932, [110]) := by rfl
theorem hlift_R35A_2932 : ∀ extra : List Nat, ((sExpectLitM [58] (999934)) (R35ACS_2932 ++ 110 :: extra)) = some (R35ACA_2932, 110 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999934)) R35ACS_2932 110 R35ACA_2932 R35Ahclosed_2932

def R35ACS_2933 : List Nat := [110, 117, 108, 108]
def R35ACA_2933 : (Unit) := (())
theorem R35Ahclosed_2933 : ((sExpectLitM [110, 117, 108, 108] (999934)) (R35ACS_2933 ++ [125])) = some (R35ACA_2933, [125]) := by rfl
theorem hlift_R35A_2933 : ∀ extra : List Nat, ((sExpectLitM [110, 117, 108, 108] (999934)) (R35ACS_2933 ++ 125 :: extra)) = some (R35ACA_2933, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [110, 117, 108, 108] (999934)) R35ACS_2933 125 R35ACA_2933 R35Ahclosed_2933

def R35ACS_2934 : List Nat := [125]
def R35ACA_2934 : (Unit) := (())
theorem R35Ahclosed_2934 : ((sExpectLitM [125] (999934)) (R35ACS_2934 ++ [44])) = some (R35ACA_2934, [44]) := by rfl
theorem hlift_R35A_2934 : ∀ extra : List Nat, ((sExpectLitM [125] (999934)) (R35ACS_2934 ++ 44 :: extra)) = some (R35ACA_2934, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999934)) R35ACS_2934 44 R35ACA_2934 R35Ahclosed_2934

def R35ACS_2935 : List Nat := [44]
def R35ACA_2935 : (Unit) := (())
theorem R35Ahclosed_2935 : ((sExpectLitM [44] (999934)) (R35ACS_2935 ++ [34])) = some (R35ACA_2935, [34]) := by rfl
theorem hlift_R35A_2935 : ∀ extra : List Nat, ((sExpectLitM [44] (999934)) (R35ACS_2935 ++ 34 :: extra)) = some (R35ACA_2935, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999934)) R35ACS_2935 34 R35ACA_2935 R35Ahclosed_2935

def R35ACS_2936 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_2936 : (Unit) := (())
theorem R35Ahclosed_2936 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934)) (R35ACS_2936 ++ [58])) = some (R35ACA_2936, [58]) := by rfl
theorem hlift_R35A_2936 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934)) (R35ACS_2936 ++ 58 :: extra)) = some (R35ACA_2936, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934)) R35ACS_2936 58 R35ACA_2936 R35Ahclosed_2936

def R35ACS_2937 : List Nat := [58]
def R35ACA_2937 : (Unit) := (())
theorem R35Ahclosed_2937 : ((sExpectLitM [58] (999934)) (R35ACS_2937 ++ [91])) = some (R35ACA_2937, [91]) := by rfl
theorem hlift_R35A_2937 : ∀ extra : List Nat, ((sExpectLitM [58] (999934)) (R35ACS_2937 ++ 91 :: extra)) = some (R35ACA_2937, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999934)) R35ACS_2937 91 R35ACA_2937 R35Ahclosed_2937

def R35ACS_2938 : List Nat := [91]
def R35ACA_2938 : (Unit) := (())
theorem R35Ahclosed_2938 : ((sExpectLitM [91] (999934)) (R35ACS_2938 ++ [123])) = some (R35ACA_2938, [123]) := by rfl
theorem hlift_R35A_2938 : ∀ extra : List Nat, ((sExpectLitM [91] (999934)) (R35ACS_2938 ++ 123 :: extra)) = some (R35ACA_2938, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999934)) R35ACS_2938 123 R35ACA_2938 R35Ahclosed_2938

def R35ACS_2939 : List Nat := []
def R35ACA_2939 : (Unit) := (())
theorem R35Ahclosed_2939 : (sSkipWsM 999933 (R35ACS_2939 ++ [123])) = some (R35ACA_2939, [123]) := by rfl
theorem hlift_R35A_2939 : ∀ extra : List Nat, (sSkipWsM 999933 (R35ACS_2939 ++ 123 :: extra)) = some (R35ACA_2939, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999933) R35ACS_2939 123 R35ACA_2939 R35Ahclosed_2939

def R35ACS_2940 : List Nat := [123]
def R35ACA_2940 : (Unit) := (())
theorem R35Ahclosed_2940 : ((sExpectLitM [123] (999932)) (R35ACS_2940 ++ [34])) = some (R35ACA_2940, [34]) := by rfl
theorem hlift_R35A_2940 : ∀ extra : List Nat, ((sExpectLitM [123] (999932)) (R35ACS_2940 ++ 34 :: extra)) = some (R35ACA_2940, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999932)) R35ACS_2940 34 R35ACA_2940 R35Ahclosed_2940

def R35ACS_2941 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_2941 : (Unit) := (())
theorem R35Ahclosed_2941 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999932)) (R35ACS_2941 ++ [58])) = some (R35ACA_2941, [58]) := by rfl
theorem hlift_R35A_2941 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999932)) (R35ACS_2941 ++ 58 :: extra)) = some (R35ACA_2941, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999932)) R35ACS_2941 58 R35ACA_2941 R35Ahclosed_2941

def R35ACS_2942 : List Nat := [58]
def R35ACA_2942 : (Unit) := (())
theorem R35Ahclosed_2942 : ((sExpectLitM [58] (999932)) (R35ACS_2942 ++ [123])) = some (R35ACA_2942, [123]) := by rfl
theorem hlift_R35A_2942 : ∀ extra : List Nat, ((sExpectLitM [58] (999932)) (R35ACS_2942 ++ 123 :: extra)) = some (R35ACA_2942, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999932)) R35ACS_2942 123 R35ACA_2942 R35Ahclosed_2942

def R35ACS_2943 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 55, 54, 44, 34, 99, 111, 108, 34, 58, 51, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2943 : (Unit) := (())
theorem R35Ahclosed_2943 : (cSkipVal 999932 (R35ACS_2943 ++ [44])) = some (R35ACA_2943, [44]) := by rfl
theorem hlift_R35A_2943 : ∀ extra : List Nat, (cSkipVal 999932 (R35ACS_2943 ++ 44 :: extra)) = some (R35ACA_2943, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999932) R35ACS_2943 44 R35ACA_2943 R35Ahclosed_2943

end MirAlloc
