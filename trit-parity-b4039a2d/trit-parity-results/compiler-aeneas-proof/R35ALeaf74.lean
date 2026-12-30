import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1184 : List Nat := [91]
def R35ACA_1184 : (Unit) := (())
theorem R35Ahclosed_1184 : ((sExpectLitM [91] (999864)) (R35ACS_1184 ++ [91])) = some (R35ACA_1184, [91]) := by rfl
theorem hlift_R35A_1184 : ∀ extra : List Nat, ((sExpectLitM [91] (999864)) (R35ACS_1184 ++ 91 :: extra)) = some (R35ACA_1184, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999864)) R35ACS_1184 91 R35ACA_1184 R35Ahclosed_1184

def R35ACS_1185 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 91, 123, 34, 105, 100, 34, 58, 57, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 44, 48, 93, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 83, 105, 103, 110, 101, 100, 34, 58, 34, 73, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 48, 93, 44, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 91, 123, 34, 105, 100, 34, 58, 57, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 44, 49, 93, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 83, 105, 103, 110, 101, 100, 34, 58, 34, 73, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 48, 93, 44, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 91, 123, 34, 105, 100, 34, 58, 57, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 44, 50, 93, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 83, 105, 103, 110, 101, 100, 34, 58, 34, 73, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 49, 93, 93]
def R35ACA_1185 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpDisc 9 0) 0), (Prod.mk (CPat.cpDisc 9 1) 0), (Prod.mk (CPat.cpDisc 9 2) 1)])
theorem R35Ahclosed_1185 : (cPatBrListLoop 999864 (true) (([] : List (CPat × Nat))) (R35ACS_1185 ++ [44])) = some (R35ACA_1185, [44]) := by rfl
theorem hlift_R35A_1185 : ∀ extra : List Nat, (cPatBrListLoop 999864 (true) (([] : List (CPat × Nat))) (R35ACS_1185 ++ 44 :: extra)) = some (R35ACA_1185, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999864 (true) (([] : List (CPat × Nat)))) R35ACS_1185 44 R35ACA_1185 R35Ahclosed_1185

def R35ACS_1186 : List Nat := [44]
def R35ACA_1186 : (Unit) := (())
theorem R35Ahclosed_1186 : ((sExpectLitM [44] (999864)) (R35ACS_1186 ++ [34])) = some (R35ACA_1186, [34]) := by rfl
theorem hlift_R35A_1186 : ∀ extra : List Nat, ((sExpectLitM [44] (999864)) (R35ACS_1186 ++ 34 :: extra)) = some (R35ACA_1186, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999864)) R35ACS_1186 34 R35ACA_1186 R35Ahclosed_1186

def R35ACS_1187 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_1187 : (Unit) := (())
theorem R35Ahclosed_1187 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999864)) (R35ACS_1187 ++ [58])) = some (R35ACA_1187, [58]) := by rfl
theorem hlift_R35A_1187 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999864)) (R35ACS_1187 ++ 58 :: extra)) = some (R35ACA_1187, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999864)) R35ACS_1187 58 R35ACA_1187 R35Ahclosed_1187

def R35ACS_1188 : List Nat := [58]
def R35ACA_1188 : (Unit) := (())
theorem R35Ahclosed_1188 : ((sExpectLitM [58] (999864)) (R35ACS_1188 ++ [110])) = some (R35ACA_1188, [110]) := by rfl
theorem hlift_R35A_1188 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_1188 ++ 110 :: extra)) = some (R35ACA_1188, 110 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_1188 110 R35ACA_1188 R35Ahclosed_1188

def R35ACS_1189 : List Nat := [110, 117, 108, 108]
def R35ACA_1189 : (Unit) := (())
theorem R35Ahclosed_1189 : ((sExpectLitM [110, 117, 108, 108] (999864)) (R35ACS_1189 ++ [125])) = some (R35ACA_1189, [125]) := by rfl
theorem hlift_R35A_1189 : ∀ extra : List Nat, ((sExpectLitM [110, 117, 108, 108] (999864)) (R35ACS_1189 ++ 125 :: extra)) = some (R35ACA_1189, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [110, 117, 108, 108] (999864)) R35ACS_1189 125 R35ACA_1189 R35Ahclosed_1189

def R35ACS_1190 : List Nat := [125]
def R35ACA_1190 : (Unit) := (())
theorem R35Ahclosed_1190 : ((sExpectLitM [125] (999864)) (R35ACS_1190 ++ [44])) = some (R35ACA_1190, [44]) := by rfl
theorem hlift_R35A_1190 : ∀ extra : List Nat, ((sExpectLitM [125] (999864)) (R35ACS_1190 ++ 44 :: extra)) = some (R35ACA_1190, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999864)) R35ACS_1190 44 R35ACA_1190 R35Ahclosed_1190

def R35ACS_1191 : List Nat := [44]
def R35ACA_1191 : (Unit) := (())
theorem R35Ahclosed_1191 : ((sExpectLitM [44] (999864)) (R35ACS_1191 ++ [34])) = some (R35ACA_1191, [34]) := by rfl
theorem hlift_R35A_1191 : ∀ extra : List Nat, ((sExpectLitM [44] (999864)) (R35ACS_1191 ++ 34 :: extra)) = some (R35ACA_1191, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999864)) R35ACS_1191 34 R35ACA_1191 R35Ahclosed_1191

def R35ACS_1192 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_1192 : (Unit) := (())
theorem R35Ahclosed_1192 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) (R35ACS_1192 ++ [58])) = some (R35ACA_1192, [58]) := by rfl
theorem hlift_R35A_1192 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) (R35ACS_1192 ++ 58 :: extra)) = some (R35ACA_1192, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) R35ACS_1192 58 R35ACA_1192 R35Ahclosed_1192

def R35ACS_1193 : List Nat := [58]
def R35ACA_1193 : (Unit) := (())
theorem R35Ahclosed_1193 : ((sExpectLitM [58] (999864)) (R35ACS_1193 ++ [91])) = some (R35ACA_1193, [91]) := by rfl
theorem hlift_R35A_1193 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_1193 ++ 91 :: extra)) = some (R35ACA_1193, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_1193 91 R35ACA_1193 R35Ahclosed_1193

def R35ACS_1194 : List Nat := [91]
def R35ACA_1194 : (Unit) := (())
theorem R35Ahclosed_1194 : ((sExpectLitM [91] (999864)) (R35ACS_1194 ++ [123])) = some (R35ACA_1194, [123]) := by rfl
theorem hlift_R35A_1194 : ∀ extra : List Nat, ((sExpectLitM [91] (999864)) (R35ACS_1194 ++ 123 :: extra)) = some (R35ACA_1194, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999864)) R35ACS_1194 123 R35ACA_1194 R35Ahclosed_1194

def R35ACS_1195 : List Nat := []
def R35ACA_1195 : (Unit) := (())
theorem R35Ahclosed_1195 : (sSkipWsM 999863 (R35ACS_1195 ++ [123])) = some (R35ACA_1195, [123]) := by rfl
theorem hlift_R35A_1195 : ∀ extra : List Nat, (sSkipWsM 999863 (R35ACS_1195 ++ 123 :: extra)) = some (R35ACA_1195, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999863) R35ACS_1195 123 R35ACA_1195 R35Ahclosed_1195

def R35ACS_1196 : List Nat := [123]
def R35ACA_1196 : (Unit) := (())
theorem R35Ahclosed_1196 : ((sExpectLitM [123] (999862)) (R35ACS_1196 ++ [34])) = some (R35ACA_1196, [34]) := by rfl
theorem hlift_R35A_1196 : ∀ extra : List Nat, ((sExpectLitM [123] (999862)) (R35ACS_1196 ++ 34 :: extra)) = some (R35ACA_1196, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999862)) R35ACS_1196 34 R35ACA_1196 R35Ahclosed_1196

def R35ACS_1197 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_1197 : (Unit) := (())
theorem R35Ahclosed_1197 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999862)) (R35ACS_1197 ++ [58])) = some (R35ACA_1197, [58]) := by rfl
theorem hlift_R35A_1197 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999862)) (R35ACS_1197 ++ 58 :: extra)) = some (R35ACA_1197, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999862)) R35ACS_1197 58 R35ACA_1197 R35Ahclosed_1197

def R35ACS_1198 : List Nat := [58]
def R35ACA_1198 : (Unit) := (())
theorem R35Ahclosed_1198 : ((sExpectLitM [58] (999862)) (R35ACS_1198 ++ [123])) = some (R35ACA_1198, [123]) := by rfl
theorem hlift_R35A_1198 : ∀ extra : List Nat, ((sExpectLitM [58] (999862)) (R35ACS_1198 ++ 123 :: extra)) = some (R35ACA_1198, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999862)) R35ACS_1198 123 R35ACA_1198 R35Ahclosed_1198

def R35ACS_1199 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 52, 55, 44, 34, 99, 111, 108, 34, 58, 50, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 50, 44, 34, 99, 111, 108, 34, 58, 49, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_1199 : (Unit) := (())
theorem R35Ahclosed_1199 : (cSkipVal 999862 (R35ACS_1199 ++ [44])) = some (R35ACA_1199, [44]) := by rfl
theorem hlift_R35A_1199 : ∀ extra : List Nat, (cSkipVal 999862 (R35ACS_1199 ++ 44 :: extra)) = some (R35ACA_1199, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999862) R35ACS_1199 44 R35ACA_1199 R35Ahclosed_1199

end MirAlloc
