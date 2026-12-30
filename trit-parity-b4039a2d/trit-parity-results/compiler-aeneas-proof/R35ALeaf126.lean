import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2016 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 56, 56, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2016 : (CStmt) := ((CStmt.mk 889 (CStKind.ckStorageDead 2)))
theorem R35Ahclosed_2016 : (cStmt 999930 (R35ACS_2016 ++ [44])) = some (R35ACA_2016, [44]) := by rfl
theorem hlift_R35A_2016 : ∀ extra : List Nat, (cStmt 999930 (R35ACS_2016 ++ 44 :: extra)) = some (R35ACA_2016, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999930) R35ACS_2016 44 R35ACA_2016 R35Ahclosed_2016

def R35ACS_2017 : List Nat := []
def R35ACA_2017 : (Unit) := (())
theorem R35Ahclosed_2017 : (sSkipWsM 999930 (R35ACS_2017 ++ [44])) = some (R35ACA_2017, [44]) := by rfl
theorem hlift_R35A_2017 : ∀ extra : List Nat, (sSkipWsM 999930 (R35ACS_2017 ++ 44 :: extra)) = some (R35ACA_2017, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999930) R35ACS_2017 44 R35ACA_2017 R35Ahclosed_2017

def R35ACS_2018 : List Nat := []
def R35ACA_2018 : (Unit) := (())
theorem R35Ahclosed_2018 : (sSkipWsM 999929 (R35ACS_2018 ++ [123])) = some (R35ACA_2018, [123]) := by rfl
theorem hlift_R35A_2018 : ∀ extra : List Nat, (sSkipWsM 999929 (R35ACS_2018 ++ 123 :: extra)) = some (R35ACA_2018, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999929) R35ACS_2018 123 R35ACA_2018 R35Ahclosed_2018

def R35ACS_2019 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 56, 57, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2019 : (CStmt) := ((CStmt.mk 890 (CStKind.ckStorageDead 1)))
theorem R35Ahclosed_2019 : (cStmt 999929 (R35ACS_2019 ++ [44])) = some (R35ACA_2019, [44]) := by rfl
theorem hlift_R35A_2019 : ∀ extra : List Nat, (cStmt 999929 (R35ACS_2019 ++ 44 :: extra)) = some (R35ACA_2019, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999929) R35ACS_2019 44 R35ACA_2019 R35Ahclosed_2019

def R35ACS_2020 : List Nat := []
def R35ACA_2020 : (Unit) := (())
theorem R35Ahclosed_2020 : (sSkipWsM 999929 (R35ACS_2020 ++ [44])) = some (R35ACA_2020, [44]) := by rfl
theorem hlift_R35A_2020 : ∀ extra : List Nat, (sSkipWsM 999929 (R35ACS_2020 ++ 44 :: extra)) = some (R35ACA_2020, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999929) R35ACS_2020 44 R35ACA_2020 R35Ahclosed_2020

def R35ACS_2021 : List Nat := []
def R35ACA_2021 : (Unit) := (())
theorem R35Ahclosed_2021 : (sSkipWsM 999928 (R35ACS_2021 ++ [123])) = some (R35ACA_2021, [123]) := by rfl
theorem hlift_R35A_2021 : ∀ extra : List Nat, (sSkipWsM 999928 (R35ACS_2021 ++ 123 :: extra)) = some (R35ACA_2021, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999928) R35ACS_2021 123 R35ACA_2021 R35Ahclosed_2021

def R35ACS_2022 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 52, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 56, 57, 49, 44, 34, 107, 105, 110, 100, 34, 58, 34, 82, 101, 116, 117, 114, 110, 34, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_2022 : (CStmt) := ((CStmt.mk 891 CStKind.ckReturn))
theorem R35Ahclosed_2022 : (cStmt 999928 (R35ACS_2022 ++ [93])) = some (R35ACA_2022, [93]) := by rfl
theorem hlift_R35A_2022 : ∀ extra : List Nat, (cStmt 999928 (R35ACS_2022 ++ 93 :: extra)) = some (R35ACA_2022, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999928) R35ACS_2022 93 R35ACA_2022 R35Ahclosed_2022

def R35ACS_2023 : List Nat := []
def R35ACA_2023 : (Unit) := (())
theorem R35Ahclosed_2023 : (sSkipWsM 999928 (R35ACS_2023 ++ [93])) = some (R35ACA_2023, [93]) := by rfl
theorem hlift_R35A_2023 : ∀ extra : List Nat, (sSkipWsM 999928 (R35ACS_2023 ++ 93 :: extra)) = some (R35ACA_2023, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999928) R35ACS_2023 93 R35ACA_2023 R35Ahclosed_2023

def R35ACS_2024 : List Nat := [125]
def R35ACA_2024 : (Unit) := (())
theorem R35Ahclosed_2024 : ((sExpectLitM [125] (999998)) (R35ACS_2024 ++ [44])) = some (R35ACA_2024, [44]) := by rfl
theorem hlift_R35A_2024 : ∀ extra : List Nat, ((sExpectLitM [125] (999998)) (R35ACS_2024 ++ 44 :: extra)) = some (R35ACA_2024, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999998)) R35ACS_2024 44 R35ACA_2024 R35Ahclosed_2024

def R35ACS_2025 : List Nat := [44]
def R35ACA_2025 : (Unit) := (())
theorem R35Ahclosed_2025 : ((sExpectLitM [44] (999999)) (R35ACS_2025 ++ [34])) = some (R35ACA_2025, [34]) := by rfl
theorem hlift_R35A_2025 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_2025 ++ 34 :: extra)) = some (R35ACA_2025, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_2025 34 R35ACA_2025 R35Ahclosed_2025

def R35ACS_2026 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 34]
def R35ACA_2026 : (Unit) := (())
theorem R35Ahclosed_2026 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_2026 ++ [58])) = some (R35ACA_2026, [58]) := by rfl
theorem hlift_R35A_2026 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) (R35ACS_2026 ++ 58 :: extra)) = some (R35ACA_2026, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 34] (999999)) R35ACS_2026 58 R35ACA_2026 R35Ahclosed_2026

def R35ACS_2027 : List Nat := [58]
def R35ACA_2027 : (Unit) := (())
theorem R35Ahclosed_2027 : ((sExpectLitM [58] (999999)) (R35ACS_2027 ++ [91])) = some (R35ACA_2027, [91]) := by rfl
theorem hlift_R35A_2027 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_2027 ++ 91 :: extra)) = some (R35ACA_2027, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_2027 91 R35ACA_2027 R35Ahclosed_2027

def R35ACS_2028 : List Nat := [91, 93]
def R35ACA_2028 : (Unit) := (())
theorem R35Ahclosed_2028 : (cSkipVal 999999 (R35ACS_2028 ++ [125])) = some (R35ACA_2028, [125]) := by rfl
theorem hlift_R35A_2028 : ∀ extra : List Nat, (cSkipVal 999999 (R35ACS_2028 ++ 125 :: extra)) = some (R35ACA_2028, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999999) R35ACS_2028 125 R35ACA_2028 R35Ahclosed_2028

def R35ACS_2029 : List Nat := [125]
def R35ACA_2029 : (Unit) := (())
theorem R35Ahclosed_2029 : ((sExpectLitM [125] (999999)) (R35ACS_2029 ++ [125])) = some (R35ACA_2029, [125]) := by rfl
theorem hlift_R35A_2029 : ∀ extra : List Nat, ((sExpectLitM [125] (999999)) (R35ACS_2029 ++ 125 :: extra)) = some (R35ACA_2029, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999999)) R35ACS_2029 125 R35ACA_2029 R35Ahclosed_2029

def R35ACS_2030 : List Nat := [123]
def R35ACA_2030 : (Unit) := (())
theorem R35Ahclosed_2030 : ((sExpectLitM [123] (999999)) (R35ACS_2030 ++ [34])) = some (R35ACA_2030, [34]) := by rfl
theorem hlift_R35A_2030 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_2030 ++ 34 :: extra)) = some (R35ACA_2030, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_2030 34 R35ACA_2030 R35Ahclosed_2030

def R35ACS_2031 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_2031 : (Unit) := (())
theorem R35Ahclosed_2031 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_2031 ++ [58])) = some (R35ACA_2031, [58]) := by rfl
theorem hlift_R35A_2031 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999999)) (R35ACS_2031 ++ 58 :: extra)) = some (R35ACA_2031, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999999)) R35ACS_2031 58 R35ACA_2031 R35Ahclosed_2031

end MirAlloc
