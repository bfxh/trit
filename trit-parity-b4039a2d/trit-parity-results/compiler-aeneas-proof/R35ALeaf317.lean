import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_5072 : List Nat := [34, 98, 111, 100, 121, 34]
def R35ACA_5072 : (Unit) := (())
theorem R35Ahclosed_5072 : ((sExpectLitM [34, 98, 111, 100, 121, 34] (999999)) (R35ACS_5072 ++ [58])) = some (R35ACA_5072, [58]) := by rfl
theorem hlift_R35A_5072 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 111, 100, 121, 34] (999999)) (R35ACS_5072 ++ 58 :: extra)) = some (R35ACA_5072, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 111, 100, 121, 34] (999999)) R35ACS_5072 58 R35ACA_5072 R35Ahclosed_5072

def R35ACS_5073 : List Nat := [58]
def R35ACA_5073 : (Unit) := (())
theorem R35Ahclosed_5073 : ((sExpectLitM [58] (999999)) (R35ACS_5073 ++ [123])) = some (R35ACA_5073, [123]) := by rfl
theorem hlift_R35A_5073 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_5073 ++ 123 :: extra)) = some (R35ACA_5073, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_5073 123 R35ACA_5073 R35Ahclosed_5073

def R35ACS_5074 : List Nat := [123]
def R35ACA_5074 : (Unit) := (())
theorem R35Ahclosed_5074 : ((sExpectLitM [123] (999998)) (R35ACS_5074 ++ [34])) = some (R35ACA_5074, [34]) := by rfl
theorem hlift_R35A_5074 : ∀ extra : List Nat, ((sExpectLitM [123] (999998)) (R35ACS_5074 ++ 34 :: extra)) = some (R35ACA_5074, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999998)) R35ACS_5074 34 R35ACA_5074 R35Ahclosed_5074

def R35ACS_5075 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_5075 : (Unit) := (())
theorem R35Ahclosed_5075 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999998)) (R35ACS_5075 ++ [58])) = some (R35ACA_5075, [58]) := by rfl
theorem hlift_R35A_5075 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999998)) (R35ACS_5075 ++ 58 :: extra)) = some (R35ACA_5075, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999998)) R35ACS_5075 58 R35ACA_5075 R35Ahclosed_5075

def R35ACS_5076 : List Nat := [58]
def R35ACA_5076 : (Unit) := (())
theorem R35Ahclosed_5076 : ((sExpectLitM [58] (999998)) (R35ACS_5076 ++ [123])) = some (R35ACA_5076, [123]) := by rfl
theorem hlift_R35A_5076 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_5076 ++ 123 :: extra)) = some (R35ACA_5076, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_5076 123 R35ACA_5076 R35Ahclosed_5076

def R35ACS_5077 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 53, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_5077 : (Unit) := (())
theorem R35Ahclosed_5077 : (cSkipVal 999998 (R35ACS_5077 ++ [44])) = some (R35ACA_5077, [44]) := by rfl
theorem hlift_R35A_5077 : ∀ extra : List Nat, (cSkipVal 999998 (R35ACS_5077 ++ 44 :: extra)) = some (R35ACA_5077, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999998) R35ACS_5077 44 R35ACA_5077 R35Ahclosed_5077

def R35ACS_5078 : List Nat := [44]
def R35ACA_5078 : (Unit) := (())
theorem R35Ahclosed_5078 : ((sExpectLitM [44] (999998)) (R35ACS_5078 ++ [34])) = some (R35ACA_5078, [34]) := by rfl
theorem hlift_R35A_5078 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_5078 ++ 34 :: extra)) = some (R35ACA_5078, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_5078 34 R35ACA_5078 R35Ahclosed_5078

def R35ACS_5079 : List Nat := [34, 105, 100, 34]
def R35ACA_5079 : (Unit) := (())
theorem R35Ahclosed_5079 : ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_5079 ++ [58])) = some (R35ACA_5079, [58]) := by rfl
theorem hlift_R35A_5079 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999998)) (R35ACS_5079 ++ 58 :: extra)) = some (R35ACA_5079, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999998)) R35ACS_5079 58 R35ACA_5079 R35Ahclosed_5079

def R35ACS_5080 : List Nat := [58]
def R35ACA_5080 : (Unit) := (())
theorem R35Ahclosed_5080 : ((sExpectLitM [58] (999998)) (R35ACS_5080 ++ [52])) = some (R35ACA_5080, [52]) := by rfl
theorem hlift_R35A_5080 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_5080 ++ 52 :: extra)) = some (R35ACA_5080, 52 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_5080 52 R35ACA_5080 R35Ahclosed_5080

def R35ACS_5081 : List Nat := [52, 49, 56]
def R35ACA_5081 : (Nat) := (418)
theorem R35Ahclosed_5081 : (cNat 999998 (R35ACS_5081 ++ [44])) = some (R35ACA_5081, [44]) := by rfl
theorem hlift_R35A_5081 : ∀ extra : List Nat, (cNat 999998 (R35ACS_5081 ++ 44 :: extra)) = some (R35ACA_5081, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999998) R35ACS_5081 44 R35ACA_5081 R35Ahclosed_5081

def R35ACS_5082 : List Nat := [44]
def R35ACA_5082 : (Unit) := (())
theorem R35Ahclosed_5082 : ((sExpectLitM [44] (999998)) (R35ACS_5082 ++ [34])) = some (R35ACA_5082, [34]) := by rfl
theorem hlift_R35A_5082 : ∀ extra : List Nat, ((sExpectLitM [44] (999998)) (R35ACS_5082 ++ 34 :: extra)) = some (R35ACA_5082, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999998)) R35ACS_5082 34 R35ACA_5082 R35Ahclosed_5082

def R35ACS_5083 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_5083 : (Unit) := (())
theorem R35Ahclosed_5083 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_5083 ++ [58])) = some (R35ACA_5083, [58]) := by rfl
theorem hlift_R35A_5083 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) (R35ACS_5083 ++ 58 :: extra)) = some (R35ACA_5083, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999998)) R35ACS_5083 58 R35ACA_5083 R35Ahclosed_5083

def R35ACS_5084 : List Nat := [58]
def R35ACA_5084 : (Unit) := (())
theorem R35Ahclosed_5084 : ((sExpectLitM [58] (999998)) (R35ACS_5084 ++ [91])) = some (R35ACA_5084, [91]) := by rfl
theorem hlift_R35A_5084 : ∀ extra : List Nat, ((sExpectLitM [58] (999998)) (R35ACS_5084 ++ 91 :: extra)) = some (R35ACA_5084, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999998)) R35ACS_5084 91 R35ACA_5084 R35Ahclosed_5084

def R35ACS_5085 : List Nat := [91]
def R35ACA_5085 : (Unit) := (())
theorem R35Ahclosed_5085 : ((sExpectLitM [91] (999998)) (R35ACS_5085 ++ [123])) = some (R35ACA_5085, [123]) := by rfl
theorem hlift_R35A_5085 : ∀ extra : List Nat, ((sExpectLitM [91] (999998)) (R35ACS_5085 ++ 123 :: extra)) = some (R35ACA_5085, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999998)) R35ACS_5085 123 R35ACA_5085 R35Ahclosed_5085

def R35ACS_5086 : List Nat := []
def R35ACA_5086 : (Unit) := (())
theorem R35Ahclosed_5086 : (sSkipWsM 999997 (R35ACS_5086 ++ [123])) = some (R35ACA_5086, [123]) := by rfl
theorem hlift_R35A_5086 : ∀ extra : List Nat, (sSkipWsM 999997 (R35ACS_5086 ++ 123 :: extra)) = some (R35ACA_5086, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999997) R35ACS_5086 123 R35ACA_5086 R35Ahclosed_5086

def R35ACS_5087 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 53, 52, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 56, 44, 34, 99, 111, 108, 34, 58, 54, 50, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 50, 48, 50, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 34, 58, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_5087 : (CStmt) := ((CStmt.mk 2029 (CStKind.ckStorageLive 0)))
theorem R35Ahclosed_5087 : (cStmt 999997 (R35ACS_5087 ++ [44])) = some (R35ACA_5087, [44]) := by rfl
theorem hlift_R35A_5087 : ∀ extra : List Nat, (cStmt 999997 (R35ACS_5087 ++ 44 :: extra)) = some (R35ACA_5087, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999997) R35ACS_5087 44 R35ACA_5087 R35Ahclosed_5087

end MirAlloc
