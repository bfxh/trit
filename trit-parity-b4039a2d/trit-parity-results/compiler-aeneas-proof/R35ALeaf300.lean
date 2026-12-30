import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4800 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_4800 : (Unit) := (())
theorem R35Ahclosed_4800 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4800 ++ [58])) = some (R35ACA_4800, [58]) := by rfl
theorem hlift_R35A_4800 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4800 ++ 58 :: extra)) = some (R35ACA_4800, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_4800 58 R35ACA_4800 R35Ahclosed_4800

def R35ACS_4801 : List Nat := [58]
def R35ACA_4801 : (Unit) := (())
theorem R35Ahclosed_4801 : ((sExpectLitM [58] (999999)) (R35ACS_4801 ++ [123])) = some (R35ACA_4801, [123]) := by rfl
theorem hlift_R35A_4801 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4801 ++ 123 :: extra)) = some (R35ACA_4801, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4801 123 R35ACA_4801 R35Ahclosed_4801

def R35ACS_4802 : List Nat := [123]
def R35ACA_4802 : (Unit) := (())
theorem R35Ahclosed_4802 : ((sExpectLitM [123] (999999)) (R35ACS_4802 ++ [34])) = some (R35ACA_4802, [34]) := by rfl
theorem hlift_R35A_4802 : ∀ extra : List Nat, ((sExpectLitM [123] (999999)) (R35ACS_4802 ++ 34 :: extra)) = some (R35ACA_4802, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999999)) R35ACS_4802 34 R35ACA_4802 R35Ahclosed_4802

def R35ACS_4803 : List Nat := [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34]
def R35ACA_4803 : (Unit) := (())
theorem R35Ahclosed_4803 : ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_4803 ++ [58])) = some (R35ACA_4803, [58]) := by rfl
theorem hlift_R35A_4803 : ∀ extra : List Nat, ((sExpectLitM [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) (R35ACS_4803 ++ 58 :: extra)) = some (R35ACA_4803, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 97, 114, 103, 95, 99, 111, 117, 110, 116, 34] (999999)) R35ACS_4803 58 R35ACA_4803 R35Ahclosed_4803

def R35ACS_4804 : List Nat := [58]
def R35ACA_4804 : (Unit) := (())
theorem R35Ahclosed_4804 : ((sExpectLitM [58] (999999)) (R35ACS_4804 ++ [51])) = some (R35ACA_4804, [51]) := by rfl
theorem hlift_R35A_4804 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4804 ++ 51 :: extra)) = some (R35ACA_4804, 51 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4804 51 R35ACA_4804 R35Ahclosed_4804

def R35ACS_4805 : List Nat := [51]
def R35ACA_4805 : (Nat) := (3)
theorem R35Ahclosed_4805 : (cNat 999999 (R35ACS_4805 ++ [44])) = some (R35ACA_4805, [44]) := by rfl
theorem hlift_R35A_4805 : ∀ extra : List Nat, (cNat 999999 (R35ACS_4805 ++ 44 :: extra)) = some (R35ACA_4805, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999999) R35ACS_4805 44 R35ACA_4805 R35Ahclosed_4805

def R35ACS_4806 : List Nat := [44]
def R35ACA_4806 : (Unit) := (())
theorem R35Ahclosed_4806 : ((sExpectLitM [44] (999999)) (R35ACS_4806 ++ [34])) = some (R35ACA_4806, [34]) := by rfl
theorem hlift_R35A_4806 : ∀ extra : List Nat, ((sExpectLitM [44] (999999)) (R35ACS_4806 ++ 34 :: extra)) = some (R35ACA_4806, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999999)) R35ACS_4806 34 R35ACA_4806 R35Ahclosed_4806

def R35ACS_4807 : List Nat := [34, 108, 111, 99, 97, 108, 115, 34]
def R35ACA_4807 : (Unit) := (())
theorem R35Ahclosed_4807 : ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4807 ++ [58])) = some (R35ACA_4807, [58]) := by rfl
theorem hlift_R35A_4807 : ∀ extra : List Nat, ((sExpectLitM [34, 108, 111, 99, 97, 108, 115, 34] (999999)) (R35ACS_4807 ++ 58 :: extra)) = some (R35ACA_4807, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 108, 111, 99, 97, 108, 115, 34] (999999)) R35ACS_4807 58 R35ACA_4807 R35Ahclosed_4807

def R35ACS_4808 : List Nat := [58]
def R35ACA_4808 : (Unit) := (())
theorem R35Ahclosed_4808 : ((sExpectLitM [58] (999999)) (R35ACS_4808 ++ [91])) = some (R35ACA_4808, [91]) := by rfl
theorem hlift_R35A_4808 : ∀ extra : List Nat, ((sExpectLitM [58] (999999)) (R35ACS_4808 ++ 91 :: extra)) = some (R35ACA_4808, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999999)) R35ACS_4808 91 R35ACA_4808 R35Ahclosed_4808

def R35ACS_4809 : List Nat := []
def R35ACA_4809 : (Unit) := (())
theorem R35Ahclosed_4809 : ((sSkipWsM (999998)) (R35ACS_4809 ++ [91])) = some (R35ACA_4809, [91]) := by rfl
theorem hlift_R35A_4809 : ∀ extra : List Nat, ((sSkipWsM (999998)) (R35ACS_4809 ++ 91 :: extra)) = some (R35ACA_4809, 91 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999998)) R35ACS_4809 91 R35ACA_4809 R35Ahclosed_4809

def R35ACS_4810 : List Nat := []
def R35ACA_4810 : (Unit) := (())
theorem R35Ahclosed_4810 : ((sSkipWsM (999997)) (R35ACS_4810 ++ [123])) = some (R35ACA_4810, [123]) := by rfl
theorem hlift_R35A_4810 : ∀ extra : List Nat, ((sSkipWsM (999997)) (R35ACS_4810 ++ 123 :: extra)) = some (R35ACA_4810, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999997)) R35ACS_4810 123 R35ACA_4810 R35Ahclosed_4810

def R35ACS_4811 : List Nat := [123, 34, 105, 110, 100, 101, 120, 34, 58, 48, 44, 34, 110, 97, 109, 101, 34, 58, 110, 117, 108, 108, 44, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 52, 44, 34, 99, 111, 108, 34, 58, 53, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 52, 44, 34, 99, 111, 108, 34, 58, 53, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 54, 52, 34, 125, 125, 125, 125, 44, 34, 109, 117, 116, 97, 98, 108, 101, 34, 58, 116, 114, 117, 101, 44, 34, 98, 111, 114, 114, 111, 119, 99, 107, 95, 99, 111, 110, 115, 116, 114, 97, 105, 110, 116, 115, 34, 58, 91, 93, 44, 34, 100, 114, 111, 112, 95, 102, 108, 97, 103, 95, 102, 111, 114, 34, 58, 110, 117, 108, 108, 125]
def R35ACA_4811 : (Unit) := (())
theorem R35Ahclosed_4811 : (cSkipVal 999997 (R35ACS_4811 ++ [44])) = some (R35ACA_4811, [44]) := by rfl
theorem hlift_R35A_4811 : ∀ extra : List Nat, (cSkipVal 999997 (R35ACS_4811 ++ 44 :: extra)) = some (R35ACA_4811, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999997) R35ACS_4811 44 R35ACA_4811 R35Ahclosed_4811

def R35ACS_4812 : List Nat := []
def R35ACA_4812 : (Unit) := (())
theorem R35Ahclosed_4812 : ((sSkipWsM (999997)) (R35ACS_4812 ++ [44])) = some (R35ACA_4812, [44]) := by rfl
theorem hlift_R35A_4812 : ∀ extra : List Nat, ((sSkipWsM (999997)) (R35ACS_4812 ++ 44 :: extra)) = some (R35ACA_4812, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999997)) R35ACS_4812 44 R35ACA_4812 R35Ahclosed_4812

def R35ACS_4813 : List Nat := []
def R35ACA_4813 : (Unit) := (())
theorem R35Ahclosed_4813 : ((sSkipWsM (999996)) (R35ACS_4813 ++ [123])) = some (R35ACA_4813, [123]) := by rfl
theorem hlift_R35A_4813 : ∀ extra : List Nat, ((sSkipWsM (999996)) (R35ACS_4813 ++ 123 :: extra)) = some (R35ACA_4813, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999996)) R35ACS_4813 123 R35ACA_4813 R35Ahclosed_4813

def R35ACS_4814 : List Nat := [123, 34, 105, 110, 100, 101, 120, 34, 58, 49, 44, 34, 110, 97, 109, 101, 34, 58, 34, 119, 111, 114, 100, 34, 44, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 52, 44, 34, 99, 111, 108, 34, 58, 49, 49, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 51, 52, 44, 34, 99, 111, 108, 34, 58, 49, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 123, 34, 73, 110, 116, 101, 103, 101, 114, 34, 58, 123, 34, 85, 110, 115, 105, 103, 110, 101, 100, 34, 58, 34, 85, 115, 105, 122, 101, 34, 125, 125, 125, 125, 44, 34, 109, 117, 116, 97, 98, 108, 101, 34, 58, 102, 97, 108, 115, 101, 44, 34, 98, 111, 114, 114, 111, 119, 99, 107, 95, 99, 111, 110, 115, 116, 114, 97, 105, 110, 116, 115, 34, 58, 91, 93, 44, 34, 100, 114, 111, 112, 95, 102, 108, 97, 103, 95, 102, 111, 114, 34, 58, 110, 117, 108, 108, 125]
def R35ACA_4814 : (Unit) := (())
theorem R35Ahclosed_4814 : (cSkipVal 999996 (R35ACS_4814 ++ [44])) = some (R35ACA_4814, [44]) := by rfl
theorem hlift_R35A_4814 : ∀ extra : List Nat, (cSkipVal 999996 (R35ACS_4814 ++ 44 :: extra)) = some (R35ACA_4814, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999996) R35ACS_4814 44 R35ACA_4814 R35Ahclosed_4814

def R35ACS_4815 : List Nat := []
def R35ACA_4815 : (Unit) := (())
theorem R35Ahclosed_4815 : ((sSkipWsM (999996)) (R35ACS_4815 ++ [44])) = some (R35ACA_4815, [44]) := by rfl
theorem hlift_R35A_4815 : ∀ extra : List Nat, ((sSkipWsM (999996)) (R35ACS_4815 ++ 44 :: extra)) = some (R35ACA_4815, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999996)) R35ACS_4815 44 R35ACA_4815 R35Ahclosed_4815

end MirAlloc
