import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_832 : List Nat := [44]
def R35ACA_832 : (Unit) := (())
theorem R35Ahclosed_832 : ((sExpectLitM [44] (999946)) (R35ACS_832 ++ [34])) = some (R35ACA_832, [34]) := by rfl
theorem hlift_R35A_832 : ∀ extra : List Nat, ((sExpectLitM [44] (999946)) (R35ACS_832 ++ 34 :: extra)) = some (R35ACA_832, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999946)) R35ACS_832 34 R35ACA_832 R35Ahclosed_832

def R35ACS_833 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_833 : (Unit) := (())
theorem R35Ahclosed_833 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999946)) (R35ACS_833 ++ [58])) = some (R35ACA_833, [58]) := by rfl
theorem hlift_R35A_833 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999946)) (R35ACS_833 ++ 58 :: extra)) = some (R35ACA_833, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999946)) R35ACS_833 58 R35ACA_833 R35Ahclosed_833

def R35ACS_834 : List Nat := [58]
def R35ACA_834 : (Unit) := (())
theorem R35Ahclosed_834 : ((sExpectLitM [58] (999946)) (R35ACS_834 ++ [123])) = some (R35ACA_834, [123]) := by rfl
theorem hlift_R35A_834 : ∀ extra : List Nat, ((sExpectLitM [58] (999946)) (R35ACS_834 ++ 123 :: extra)) = some (R35ACA_834, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999946)) R35ACS_834 123 R35ACA_834 R35Ahclosed_834

def R35ACS_835 : List Nat := []
def R35ACA_835 : (Unit) := (())
theorem R35Ahclosed_835 : ((sSkipWsM (999945)) (R35ACS_835 ++ [123])) = some (R35ACA_835, [123]) := by rfl
theorem hlift_R35A_835 : ∀ extra : List Nat, ((sSkipWsM (999945)) (R35ACS_835 ++ 123 :: extra)) = some (R35ACA_835, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999945)) R35ACS_835 123 R35ACA_835 R35Ahclosed_835

def R35ACS_836 : List Nat := [123]
def R35ACA_836 : (Unit) := (())
theorem R35Ahclosed_836 : ((sExpectLitM [123] (999945)) (R35ACS_836 ++ [34])) = some (R35ACA_836, [34]) := by rfl
theorem hlift_R35A_836 : ∀ extra : List Nat, ((sExpectLitM [123] (999945)) (R35ACS_836 ++ 34 :: extra)) = some (R35ACA_836, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999945)) R35ACS_836 34 R35ACA_836 R35Ahclosed_836

def R35ACS_837 : List Nat := [34, 76, 111, 111, 112, 34]
def R35ACA_837 : (List Nat) := ([76, 111, 111, 112])
theorem R35Ahclosed_837 : (cStrBytes 999945 (R35ACS_837 ++ [58])) = some (R35ACA_837, [58]) := by rfl
theorem hlift_R35A_837 : ∀ extra : List Nat, (cStrBytes 999945 (R35ACS_837 ++ 58 :: extra)) = some (R35ACA_837, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999945) R35ACS_837 58 R35ACA_837 R35Ahclosed_837

def R35ACS_838 : List Nat := [58]
def R35ACA_838 : (Unit) := (())
theorem R35Ahclosed_838 : ((sExpectLitM [58] (999945)) (R35ACS_838 ++ [123])) = some (R35ACA_838, [123]) := by rfl
theorem hlift_R35A_838 : ∀ extra : List Nat, ((sExpectLitM [58] (999945)) (R35ACS_838 ++ 123 :: extra)) = some (R35ACA_838, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999945)) R35ACS_838 123 R35ACA_838 R35Ahclosed_838

def R35ACS_839 : List Nat := [123]
def R35ACA_839 : (Unit) := (())
theorem R35Ahclosed_839 : ((sExpectLitM [123] (999944)) (R35ACS_839 ++ [34])) = some (R35ACA_839, [34]) := by rfl
theorem hlift_R35A_839 : ∀ extra : List Nat, ((sExpectLitM [123] (999944)) (R35ACS_839 ++ 34 :: extra)) = some (R35ACA_839, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999944)) R35ACS_839 34 R35ACA_839 R35Ahclosed_839

def R35ACS_840 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_840 : (Unit) := (())
theorem R35Ahclosed_840 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999944)) (R35ACS_840 ++ [58])) = some (R35ACA_840, [58]) := by rfl
theorem hlift_R35A_840 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999944)) (R35ACS_840 ++ 58 :: extra)) = some (R35ACA_840, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999944)) R35ACS_840 58 R35ACA_840 R35Ahclosed_840

def R35ACS_841 : List Nat := [58]
def R35ACA_841 : (Unit) := (())
theorem R35Ahclosed_841 : ((sExpectLitM [58] (999944)) (R35ACS_841 ++ [123])) = some (R35ACA_841, [123]) := by rfl
theorem hlift_R35A_841 : ∀ extra : List Nat, ((sExpectLitM [58] (999944)) (R35ACS_841 ++ 123 :: extra)) = some (R35ACA_841, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999944)) R35ACS_841 123 R35ACA_841 R35Ahclosed_841

def R35ACS_842 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_842 : (Unit) := (())
theorem R35Ahclosed_842 : (cSkipVal 999944 (R35ACS_842 ++ [44])) = some (R35ACA_842, [44]) := by rfl
theorem hlift_R35A_842 : ∀ extra : List Nat, (cSkipVal 999944 (R35ACS_842 ++ 44 :: extra)) = some (R35ACA_842, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999944) R35ACS_842 44 R35ACA_842 R35Ahclosed_842

def R35ACS_843 : List Nat := [44]
def R35ACA_843 : (Unit) := (())
theorem R35Ahclosed_843 : ((sExpectLitM [44] (999944)) (R35ACS_843 ++ [34])) = some (R35ACA_843, [34]) := by rfl
theorem hlift_R35A_843 : ∀ extra : List Nat, ((sExpectLitM [44] (999944)) (R35ACS_843 ++ 34 :: extra)) = some (R35ACA_843, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999944)) R35ACS_843 34 R35ACA_843 R35Ahclosed_843

def R35ACS_844 : List Nat := [34, 105, 100, 34]
def R35ACA_844 : (Unit) := (())
theorem R35Ahclosed_844 : ((sExpectLitM [34, 105, 100, 34] (999944)) (R35ACS_844 ++ [58])) = some (R35ACA_844, [58]) := by rfl
theorem hlift_R35A_844 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999944)) (R35ACS_844 ++ 58 :: extra)) = some (R35ACA_844, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999944)) R35ACS_844 58 R35ACA_844 R35Ahclosed_844

def R35ACS_845 : List Nat := [58]
def R35ACA_845 : (Unit) := (())
theorem R35Ahclosed_845 : ((sExpectLitM [58] (999944)) (R35ACS_845 ++ [49])) = some (R35ACA_845, [49]) := by rfl
theorem hlift_R35A_845 : ∀ extra : List Nat, ((sExpectLitM [58] (999944)) (R35ACS_845 ++ 49 :: extra)) = some (R35ACA_845, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999944)) R35ACS_845 49 R35ACA_845 R35Ahclosed_845

def R35ACS_846 : List Nat := [49, 49, 53]
def R35ACA_846 : (Nat) := (115)
theorem R35Ahclosed_846 : (cNat 999944 (R35ACS_846 ++ [44])) = some (R35ACA_846, [44]) := by rfl
theorem hlift_R35A_846 : ∀ extra : List Nat, (cNat 999944 (R35ACS_846 ++ 44 :: extra)) = some (R35ACA_846, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999944) R35ACS_846 44 R35ACA_846 R35Ahclosed_846

def R35ACS_847 : List Nat := [44]
def R35ACA_847 : (Unit) := (())
theorem R35Ahclosed_847 : ((sExpectLitM [44] (999944)) (R35ACS_847 ++ [34])) = some (R35ACA_847, [34]) := by rfl
theorem hlift_R35A_847 : ∀ extra : List Nat, ((sExpectLitM [44] (999944)) (R35ACS_847 ++ 34 :: extra)) = some (R35ACA_847, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999944)) R35ACS_847 34 R35ACA_847 R35Ahclosed_847

end MirAlloc
