import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3184 : List Nat := []
def R35ACA_3184 : (Unit) := (())
theorem R35Ahclosed_3184 : (sSkipWsM 999868 (R35ACS_3184 ++ [44])) = some (R35ACA_3184, [44]) := by rfl
theorem hlift_R35A_3184 : ∀ extra : List Nat, (sSkipWsM 999868 (R35ACS_3184 ++ 44 :: extra)) = some (R35ACA_3184, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999868) R35ACS_3184 44 R35ACA_3184 R35Ahclosed_3184

def R35ACS_3185 : List Nat := []
def R35ACA_3185 : (Unit) := (())
theorem R35Ahclosed_3185 : (sSkipWsM 999867 (R35ACS_3185 ++ [123])) = some (R35ACA_3185, [123]) := by rfl
theorem hlift_R35A_3185 : ∀ extra : List Nat, (sSkipWsM 999867 (R35ACS_3185 ++ 123 :: extra)) = some (R35ACA_3185, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999867) R35ACS_3185 123 R35ACA_3185 R35Ahclosed_3185

def R35ACS_3186 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 50, 44, 34, 99, 111, 108, 34, 58, 50, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 52, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 51, 55, 54, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 53, 53, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_3186 : (CStmt) := ((CStmt.mk 1376 (CStKind.ckStorageLive 55)))
theorem R35Ahclosed_3186 : (cStmt 999867 (R35ACS_3186 ++ [44])) = some (R35ACA_3186, [44]) := by rfl
theorem hlift_R35A_3186 : ∀ extra : List Nat, (cStmt 999867 (R35ACS_3186 ++ 44 :: extra)) = some (R35ACA_3186, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999867) R35ACS_3186 44 R35ACA_3186 R35Ahclosed_3186

def R35ACS_3187 : List Nat := []
def R35ACA_3187 : (Unit) := (())
theorem R35Ahclosed_3187 : (sSkipWsM 999867 (R35ACS_3187 ++ [44])) = some (R35ACA_3187, [44]) := by rfl
theorem hlift_R35A_3187 : ∀ extra : List Nat, (sSkipWsM 999867 (R35ACS_3187 ++ 44 :: extra)) = some (R35ACA_3187, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999867) R35ACS_3187 44 R35ACA_3187 R35Ahclosed_3187

def R35ACS_3188 : List Nat := []
def R35ACA_3188 : (Unit) := (())
theorem R35Ahclosed_3188 : (sSkipWsM 999866 (R35ACS_3188 ++ [123])) = some (R35ACA_3188, [123]) := by rfl
theorem hlift_R35A_3188 : ∀ extra : List Nat, (sSkipWsM 999866 (R35ACS_3188 ++ 123 :: extra)) = some (R35ACA_3188, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999866) R35ACS_3188 123 R35ACA_3188 R35Ahclosed_3188

def R35ACS_3189 : List Nat := [123]
def R35ACA_3189 : (Unit) := (())
theorem R35Ahclosed_3189 : ((sExpectLitM [123] (999865)) (R35ACS_3189 ++ [34])) = some (R35ACA_3189, [34]) := by rfl
theorem hlift_R35A_3189 : ∀ extra : List Nat, ((sExpectLitM [123] (999865)) (R35ACS_3189 ++ 34 :: extra)) = some (R35ACA_3189, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999865)) R35ACS_3189 34 R35ACA_3189 R35Ahclosed_3189

def R35ACS_3190 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_3190 : (Unit) := (())
theorem R35Ahclosed_3190 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999865)) (R35ACS_3190 ++ [58])) = some (R35ACA_3190, [58]) := by rfl
theorem hlift_R35A_3190 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999865)) (R35ACS_3190 ++ 58 :: extra)) = some (R35ACA_3190, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999865)) R35ACS_3190 58 R35ACA_3190 R35Ahclosed_3190

def R35ACS_3191 : List Nat := [58]
def R35ACA_3191 : (Unit) := (())
theorem R35Ahclosed_3191 : ((sExpectLitM [58] (999865)) (R35ACS_3191 ++ [123])) = some (R35ACA_3191, [123]) := by rfl
theorem hlift_R35A_3191 : ∀ extra : List Nat, ((sExpectLitM [58] (999865)) (R35ACS_3191 ++ 123 :: extra)) = some (R35ACA_3191, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999865)) R35ACS_3191 123 R35ACA_3191 R35Ahclosed_3191

def R35ACS_3192 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 56, 50, 44, 34, 99, 111, 108, 34, 58, 50, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 57, 51, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_3192 : (Unit) := (())
theorem R35Ahclosed_3192 : (cSkipVal 999865 (R35ACS_3192 ++ [44])) = some (R35ACA_3192, [44]) := by rfl
theorem hlift_R35A_3192 : ∀ extra : List Nat, (cSkipVal 999865 (R35ACS_3192 ++ 44 :: extra)) = some (R35ACA_3192, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999865) R35ACS_3192 44 R35ACA_3192 R35Ahclosed_3192

def R35ACS_3193 : List Nat := [44]
def R35ACA_3193 : (Unit) := (())
theorem R35Ahclosed_3193 : ((sExpectLitM [44] (999865)) (R35ACS_3193 ++ [34])) = some (R35ACA_3193, [34]) := by rfl
theorem hlift_R35A_3193 : ∀ extra : List Nat, ((sExpectLitM [44] (999865)) (R35ACS_3193 ++ 34 :: extra)) = some (R35ACA_3193, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999865)) R35ACS_3193 34 R35ACA_3193 R35Ahclosed_3193

def R35ACS_3194 : List Nat := [34, 105, 100, 34]
def R35ACA_3194 : (Unit) := (())
theorem R35Ahclosed_3194 : ((sExpectLitM [34, 105, 100, 34] (999865)) (R35ACS_3194 ++ [58])) = some (R35ACA_3194, [58]) := by rfl
theorem hlift_R35A_3194 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999865)) (R35ACS_3194 ++ 58 :: extra)) = some (R35ACA_3194, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999865)) R35ACS_3194 58 R35ACA_3194 R35Ahclosed_3194

def R35ACS_3195 : List Nat := [58]
def R35ACA_3195 : (Unit) := (())
theorem R35Ahclosed_3195 : ((sExpectLitM [58] (999865)) (R35ACS_3195 ++ [49])) = some (R35ACA_3195, [49]) := by rfl
theorem hlift_R35A_3195 : ∀ extra : List Nat, ((sExpectLitM [58] (999865)) (R35ACS_3195 ++ 49 :: extra)) = some (R35ACA_3195, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999865)) R35ACS_3195 49 R35ACA_3195 R35Ahclosed_3195

def R35ACS_3196 : List Nat := [49, 53, 49, 48]
def R35ACA_3196 : (Nat) := (1510)
theorem R35Ahclosed_3196 : (cNat 999865 (R35ACS_3196 ++ [44])) = some (R35ACA_3196, [44]) := by rfl
theorem hlift_R35A_3196 : ∀ extra : List Nat, (cNat 999865 (R35ACS_3196 ++ 44 :: extra)) = some (R35ACA_3196, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999865) R35ACS_3196 44 R35ACA_3196 R35Ahclosed_3196

def R35ACS_3197 : List Nat := [44]
def R35ACA_3197 : (Unit) := (())
theorem R35Ahclosed_3197 : ((sExpectLitM [44] (999865)) (R35ACS_3197 ++ [34])) = some (R35ACA_3197, [34]) := by rfl
theorem hlift_R35A_3197 : ∀ extra : List Nat, ((sExpectLitM [44] (999865)) (R35ACS_3197 ++ 34 :: extra)) = some (R35ACA_3197, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999865)) R35ACS_3197 34 R35ACA_3197 R35Ahclosed_3197

def R35ACS_3198 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_3198 : (Unit) := (())
theorem R35Ahclosed_3198 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999865)) (R35ACS_3198 ++ [58])) = some (R35ACA_3198, [58]) := by rfl
theorem hlift_R35A_3198 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999865)) (R35ACS_3198 ++ 58 :: extra)) = some (R35ACA_3198, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999865)) R35ACS_3198 58 R35ACA_3198 R35Ahclosed_3198

def R35ACS_3199 : List Nat := [58]
def R35ACA_3199 : (Unit) := (())
theorem R35Ahclosed_3199 : ((sExpectLitM [58] (999865)) (R35ACS_3199 ++ [123])) = some (R35ACA_3199, [123]) := by rfl
theorem hlift_R35A_3199 : ∀ extra : List Nat, ((sExpectLitM [58] (999865)) (R35ACS_3199 ++ 123 :: extra)) = some (R35ACA_3199, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999865)) R35ACS_3199 123 R35ACA_3199 R35Ahclosed_3199

end MirAlloc
