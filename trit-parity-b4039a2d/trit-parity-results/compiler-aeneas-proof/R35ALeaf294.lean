import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4704 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_4704 : (Unit) := (())
theorem R35Ahclosed_4704 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999975)) (R35ACS_4704 ++ [58])) = some (R35ACA_4704, [58]) := by rfl
theorem hlift_R35A_4704 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999975)) (R35ACS_4704 ++ 58 :: extra)) = some (R35ACA_4704, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999975)) R35ACS_4704 58 R35ACA_4704 R35Ahclosed_4704

def R35ACS_4705 : List Nat := [58]
def R35ACA_4705 : (Unit) := (())
theorem R35Ahclosed_4705 : ((sExpectLitM [58] (999975)) (R35ACS_4705 ++ [123])) = some (R35ACA_4705, [123]) := by rfl
theorem hlift_R35A_4705 : ∀ extra : List Nat, ((sExpectLitM [58] (999975)) (R35ACS_4705 ++ 123 :: extra)) = some (R35ACA_4705, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999975)) R35ACS_4705 123 R35ACA_4705 R35Ahclosed_4705

def R35ACS_4706 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 49, 50, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_4706 : (Unit) := (())
theorem R35Ahclosed_4706 : (cSkipVal 999975 (R35ACS_4706 ++ [44])) = some (R35ACA_4706, [44]) := by rfl
theorem hlift_R35A_4706 : ∀ extra : List Nat, (cSkipVal 999975 (R35ACS_4706 ++ 44 :: extra)) = some (R35ACA_4706, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999975) R35ACS_4706 44 R35ACA_4706 R35Ahclosed_4706

def R35ACS_4707 : List Nat := [44]
def R35ACA_4707 : (Unit) := (())
theorem R35Ahclosed_4707 : ((sExpectLitM [44] (999975)) (R35ACS_4707 ++ [34])) = some (R35ACA_4707, [34]) := by rfl
theorem hlift_R35A_4707 : ∀ extra : List Nat, ((sExpectLitM [44] (999975)) (R35ACS_4707 ++ 34 :: extra)) = some (R35ACA_4707, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999975)) R35ACS_4707 34 R35ACA_4707 R35Ahclosed_4707

def R35ACS_4708 : List Nat := [34, 105, 100, 34]
def R35ACA_4708 : (Unit) := (())
theorem R35Ahclosed_4708 : ((sExpectLitM [34, 105, 100, 34] (999975)) (R35ACS_4708 ++ [58])) = some (R35ACA_4708, [58]) := by rfl
theorem hlift_R35A_4708 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999975)) (R35ACS_4708 ++ 58 :: extra)) = some (R35ACA_4708, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999975)) R35ACS_4708 58 R35ACA_4708 R35Ahclosed_4708

def R35ACS_4709 : List Nat := [58]
def R35ACA_4709 : (Unit) := (())
theorem R35Ahclosed_4709 : ((sExpectLitM [58] (999975)) (R35ACS_4709 ++ [51])) = some (R35ACA_4709, [51]) := by rfl
theorem hlift_R35A_4709 : ∀ extra : List Nat, ((sExpectLitM [58] (999975)) (R35ACS_4709 ++ 51 :: extra)) = some (R35ACA_4709, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999975)) R35ACS_4709 51 R35ACA_4709 R35Ahclosed_4709

def R35ACS_4710 : List Nat := [51, 57, 50]
def R35ACA_4710 : (Nat) := (392)
theorem R35Ahclosed_4710 : (cNat 999975 (R35ACS_4710 ++ [44])) = some (R35ACA_4710, [44]) := by rfl
theorem hlift_R35A_4710 : ∀ extra : List Nat, (cNat 999975 (R35ACS_4710 ++ 44 :: extra)) = some (R35ACA_4710, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999975) R35ACS_4710 44 R35ACA_4710 R35Ahclosed_4710

def R35ACS_4711 : List Nat := [44]
def R35ACA_4711 : (Unit) := (())
theorem R35Ahclosed_4711 : ((sExpectLitM [44] (999975)) (R35ACS_4711 ++ [34])) = some (R35ACA_4711, [34]) := by rfl
theorem hlift_R35A_4711 : ∀ extra : List Nat, ((sExpectLitM [44] (999975)) (R35ACS_4711 ++ 34 :: extra)) = some (R35ACA_4711, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999975)) R35ACS_4711 34 R35ACA_4711 R35Ahclosed_4711

def R35ACS_4712 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_4712 : (Unit) := (())
theorem R35Ahclosed_4712 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999975)) (R35ACS_4712 ++ [58])) = some (R35ACA_4712, [58]) := by rfl
theorem hlift_R35A_4712 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999975)) (R35ACS_4712 ++ 58 :: extra)) = some (R35ACA_4712, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999975)) R35ACS_4712 58 R35ACA_4712 R35Ahclosed_4712

def R35ACS_4713 : List Nat := [58]
def R35ACA_4713 : (Unit) := (())
theorem R35Ahclosed_4713 : ((sExpectLitM [58] (999975)) (R35ACS_4713 ++ [91])) = some (R35ACA_4713, [91]) := by rfl
theorem hlift_R35A_4713 : ∀ extra : List Nat, ((sExpectLitM [58] (999975)) (R35ACS_4713 ++ 91 :: extra)) = some (R35ACA_4713, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999975)) R35ACS_4713 91 R35ACA_4713 R35Ahclosed_4713

def R35ACS_4714 : List Nat := [91]
def R35ACA_4714 : (Unit) := (())
theorem R35Ahclosed_4714 : ((sExpectLitM [91] (999975)) (R35ACS_4714 ++ [123])) = some (R35ACA_4714, [123]) := by rfl
theorem hlift_R35A_4714 : ∀ extra : List Nat, ((sExpectLitM [91] (999975)) (R35ACS_4714 ++ 123 :: extra)) = some (R35ACA_4714, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999975)) R35ACS_4714 123 R35ACA_4714 R35Ahclosed_4714

def R35ACS_4715 : List Nat := []
def R35ACA_4715 : (Unit) := (())
theorem R35Ahclosed_4715 : (sSkipWsM 999974 (R35ACS_4715 ++ [123])) = some (R35ACA_4715, [123]) := by rfl
theorem hlift_R35A_4715 : ∀ extra : List Nat, (sSkipWsM 999974 (R35ACS_4715 ++ 123 :: extra)) = some (R35ACA_4715, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999974) R35ACS_4715 123 R35ACA_4715 R35Ahclosed_4715

def R35ACS_4716 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 57, 50, 56, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 57, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4716 : (CStmt) := ((CStmt.mk 1928 (CStKind.ckStorageDead 9)))
theorem R35Ahclosed_4716 : (cStmt 999974 (R35ACS_4716 ++ [44])) = some (R35ACA_4716, [44]) := by rfl
theorem hlift_R35A_4716 : ∀ extra : List Nat, (cStmt 999974 (R35ACS_4716 ++ 44 :: extra)) = some (R35ACA_4716, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999974) R35ACS_4716 44 R35ACA_4716 R35Ahclosed_4716

def R35ACS_4717 : List Nat := []
def R35ACA_4717 : (Unit) := (())
theorem R35Ahclosed_4717 : (sSkipWsM 999974 (R35ACS_4717 ++ [44])) = some (R35ACA_4717, [44]) := by rfl
theorem hlift_R35A_4717 : ∀ extra : List Nat, (sSkipWsM 999974 (R35ACS_4717 ++ 44 :: extra)) = some (R35ACA_4717, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999974) R35ACS_4717 44 R35ACA_4717 R35Ahclosed_4717

def R35ACS_4718 : List Nat := []
def R35ACA_4718 : (Unit) := (())
theorem R35Ahclosed_4718 : (sSkipWsM 999973 (R35ACS_4718 ++ [123])) = some (R35ACA_4718, [123]) := by rfl
theorem hlift_R35A_4718 : ∀ extra : List Nat, (sSkipWsM 999973 (R35ACS_4718 ++ 123 :: extra)) = some (R35ACA_4718, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999973) R35ACS_4718 123 R35ACA_4718 R35Ahclosed_4718

def R35ACS_4719 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 56, 44, 34, 99, 111, 108, 34, 58, 52, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 49, 57, 50, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_4719 : (CStmt) := ((CStmt.mk 1929 (CStKind.ckStorageDead 7)))
theorem R35Ahclosed_4719 : (cStmt 999973 (R35ACS_4719 ++ [44])) = some (R35ACA_4719, [44]) := by rfl
theorem hlift_R35A_4719 : ∀ extra : List Nat, (cStmt 999973 (R35ACS_4719 ++ 44 :: extra)) = some (R35ACA_4719, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999973) R35ACS_4719 44 R35ACA_4719 R35Ahclosed_4719

end MirAlloc
