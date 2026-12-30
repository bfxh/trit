import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_3200 : List Nat := []
def R35ACA_3200 : (Unit) := (())
theorem R35Ahclosed_3200 : ((sSkipWsM (999864)) (R35ACS_3200 ++ [123])) = some (R35ACA_3200, [123]) := by rfl
theorem hlift_R35A_3200 : ∀ extra : List Nat, ((sSkipWsM (999864)) (R35ACS_3200 ++ 123 :: extra)) = some (R35ACA_3200, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999864)) R35ACS_3200 123 R35ACA_3200 R35Ahclosed_3200

def R35ACS_3201 : List Nat := [123]
def R35ACA_3201 : (Unit) := (())
theorem R35Ahclosed_3201 : ((sExpectLitM [123] (999864)) (R35ACS_3201 ++ [34])) = some (R35ACA_3201, [34]) := by rfl
theorem hlift_R35A_3201 : ∀ extra : List Nat, ((sExpectLitM [123] (999864)) (R35ACS_3201 ++ 34 :: extra)) = some (R35ACA_3201, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999864)) R35ACS_3201 34 R35ACA_3201 R35Ahclosed_3201

def R35ACS_3202 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_3202 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_3202 : (cStrBytes 999864 (R35ACS_3202 ++ [58])) = some (R35ACA_3202, [58]) := by rfl
theorem hlift_R35A_3202 : ∀ extra : List Nat, (cStrBytes 999864 (R35ACS_3202 ++ 58 :: extra)) = some (R35ACA_3202, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999864) R35ACS_3202 58 R35ACA_3202 R35Ahclosed_3202

def R35ACS_3203 : List Nat := [58]
def R35ACA_3203 : (Unit) := (())
theorem R35Ahclosed_3203 : ((sExpectLitM [58] (999864)) (R35ACS_3203 ++ [123])) = some (R35ACA_3203, [123]) := by rfl
theorem hlift_R35A_3203 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_3203 ++ 123 :: extra)) = some (R35ACA_3203, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_3203 123 R35ACA_3203 R35Ahclosed_3203

def R35ACS_3204 : List Nat := [123]
def R35ACA_3204 : (Unit) := (())
theorem R35Ahclosed_3204 : ((sExpectLitM [123] (999864)) (R35ACS_3204 ++ [34])) = some (R35ACA_3204, [34]) := by rfl
theorem hlift_R35A_3204 : ∀ extra : List Nat, ((sExpectLitM [123] (999864)) (R35ACS_3204 ++ 34 :: extra)) = some (R35ACA_3204, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999864)) R35ACS_3204 34 R35ACA_3204 R35Ahclosed_3204

def R35ACS_3205 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_3205 : (Unit) := (())
theorem R35Ahclosed_3205 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999864)) (R35ACS_3205 ++ [58])) = some (R35ACA_3205, [58]) := by rfl
theorem hlift_R35A_3205 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999864)) (R35ACS_3205 ++ 58 :: extra)) = some (R35ACA_3205, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999864)) R35ACS_3205 58 R35ACA_3205 R35Ahclosed_3205

def R35ACS_3206 : List Nat := [58]
def R35ACA_3206 : (Unit) := (())
theorem R35Ahclosed_3206 : ((sExpectLitM [58] (999864)) (R35ACS_3206 ++ [123])) = some (R35ACA_3206, [123]) := by rfl
theorem hlift_R35A_3206 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_3206 ++ 123 :: extra)) = some (R35ACA_3206, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_3206 123 R35ACA_3206 R35Ahclosed_3206

def R35ACS_3207 : List Nat := [123]
def R35ACA_3207 : (Unit) := (())
theorem R35Ahclosed_3207 : ((sExpectLitM [123] (999864)) (R35ACS_3207 ++ [34])) = some (R35ACA_3207, [34]) := by rfl
theorem hlift_R35A_3207 : ∀ extra : List Nat, ((sExpectLitM [123] (999864)) (R35ACS_3207 ++ 34 :: extra)) = some (R35ACA_3207, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999864)) R35ACS_3207 34 R35ACA_3207 R35Ahclosed_3207

def R35ACS_3208 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_3208 : (Unit) := (())
theorem R35Ahclosed_3208 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999864)) (R35ACS_3208 ++ [58])) = some (R35ACA_3208, [58]) := by rfl
theorem hlift_R35A_3208 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999864)) (R35ACS_3208 ++ 58 :: extra)) = some (R35ACA_3208, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999864)) R35ACS_3208 58 R35ACA_3208 R35Ahclosed_3208

def R35ACS_3209 : List Nat := [58]
def R35ACA_3209 : (Unit) := (())
theorem R35Ahclosed_3209 : ((sExpectLitM [58] (999864)) (R35ACS_3209 ++ [123])) = some (R35ACA_3209, [123]) := by rfl
theorem hlift_R35A_3209 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_3209 ++ 123 :: extra)) = some (R35ACA_3209, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_3209 123 R35ACA_3209 R35Ahclosed_3209

def R35ACS_3210 : List Nat := [123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 51, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 65, 100, 116, 34, 58, 123, 34, 105, 100, 34, 58, 57, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 125, 125, 125, 125]
def R35ACA_3210 : (CScrutinee) := ((CScrutinee.csDisc (CPlace.mk 3 [])))
theorem R35Ahclosed_3210 : (cScr 999864 (R35ACS_3210 ++ [44])) = some (R35ACA_3210, [44]) := by rfl
theorem hlift_R35A_3210 : ∀ extra : List Nat, (cScr 999864 (R35ACS_3210 ++ 44 :: extra)) = some (R35ACA_3210, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999864) R35ACS_3210 44 R35ACA_3210 R35Ahclosed_3210

def R35ACS_3211 : List Nat := [44]
def R35ACA_3211 : (Unit) := (())
theorem R35Ahclosed_3211 : ((sExpectLitM [44] (999864)) (R35ACS_3211 ++ [34])) = some (R35ACA_3211, [34]) := by rfl
theorem hlift_R35A_3211 : ∀ extra : List Nat, ((sExpectLitM [44] (999864)) (R35ACS_3211 ++ 34 :: extra)) = some (R35ACA_3211, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999864)) R35ACS_3211 34 R35ACA_3211 R35Ahclosed_3211

def R35ACS_3212 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_3212 : (Unit) := (())
theorem R35Ahclosed_3212 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) (R35ACS_3212 ++ [58])) = some (R35ACA_3212, [58]) := by rfl
theorem hlift_R35A_3212 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) (R35ACS_3212 ++ 58 :: extra)) = some (R35ACA_3212, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999864)) R35ACS_3212 58 R35ACA_3212 R35Ahclosed_3212

def R35ACS_3213 : List Nat := [58]
def R35ACA_3213 : (Unit) := (())
theorem R35Ahclosed_3213 : ((sExpectLitM [58] (999864)) (R35ACS_3213 ++ [91])) = some (R35ACA_3213, [91]) := by rfl
theorem hlift_R35A_3213 : ∀ extra : List Nat, ((sExpectLitM [58] (999864)) (R35ACS_3213 ++ 91 :: extra)) = some (R35ACA_3213, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999864)) R35ACS_3213 91 R35ACA_3213 R35Ahclosed_3213

def R35ACS_3214 : List Nat := [91]
def R35ACA_3214 : (Unit) := (())
theorem R35Ahclosed_3214 : ((sExpectLitM [91] (999864)) (R35ACS_3214 ++ [91])) = some (R35ACA_3214, [91]) := by rfl
theorem hlift_R35A_3214 : ∀ extra : List Nat, ((sExpectLitM [91] (999864)) (R35ACS_3214 ++ 91 :: extra)) = some (R35ACA_3214, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999864)) R35ACS_3214 91 R35ACA_3214 R35Ahclosed_3214

def R35ACS_3215 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 91, 123, 34, 105, 100, 34, 58, 57, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 44, 48, 93, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 83, 105, 103, 110, 101, 100, 34, 58, 34, 73, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 48, 93, 44, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 91, 123, 34, 105, 100, 34, 58, 57, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 44, 49, 93, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 83, 105, 103, 110, 101, 100, 34, 58, 34, 73, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 48, 93, 44, 91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 68, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 34, 58, 91, 123, 34, 105, 100, 34, 58, 57, 44, 34, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 123, 34, 114, 101, 103, 105, 111, 110, 115, 34, 58, 91, 93, 44, 34, 116, 121, 112, 101, 115, 34, 58, 91, 93, 44, 34, 99, 111, 110, 115, 116, 95, 103, 101, 110, 101, 114, 105, 99, 115, 34, 58, 91, 93, 44, 34, 116, 114, 97, 105, 116, 95, 114, 101, 102, 115, 34, 58, 91, 93, 125, 44, 34, 98, 117, 105, 108, 116, 105, 110, 34, 58, 110, 117, 108, 108, 125, 44, 50, 93, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 83, 105, 103, 110, 101, 100, 34, 58, 34, 73, 115, 105, 122, 101, 34, 125, 125, 125, 125, 125, 125, 44, 49, 93, 93]
def R35ACA_3215 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpDisc 9 0) 0), (Prod.mk (CPat.cpDisc 9 1) 0), (Prod.mk (CPat.cpDisc 9 2) 1)])
theorem R35Ahclosed_3215 : (cPatBrListLoop 999864 (true) (([] : List (CPat × Nat))) (R35ACS_3215 ++ [44])) = some (R35ACA_3215, [44]) := by rfl
theorem hlift_R35A_3215 : ∀ extra : List Nat, (cPatBrListLoop 999864 (true) (([] : List (CPat × Nat))) (R35ACS_3215 ++ 44 :: extra)) = some (R35ACA_3215, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999864 (true) (([] : List (CPat × Nat)))) R35ACS_3215 44 R35ACA_3215 R35Ahclosed_3215

end MirAlloc
