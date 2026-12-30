import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1792 : List Nat := [125]
def R35ACA_1792 : (Unit) := (())
theorem R35Ahclosed_1792 : ((sExpectLitM [125] (999843)) (R35ACS_1792 ++ [125])) = some (R35ACA_1792, [125]) := by rfl
theorem hlift_R35A_1792 : ∀ extra : List Nat, ((sExpectLitM [125] (999843)) (R35ACS_1792 ++ 125 :: extra)) = some (R35ACA_1792, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999843)) R35ACS_1792 125 R35ACA_1792 R35Ahclosed_1792

def R35ACS_1793 : List Nat := [125]
def R35ACA_1793 : (Unit) := (())
theorem R35Ahclosed_1793 : ((sExpectLitM [125] (999843)) (R35ACS_1793 ++ [44])) = some (R35ACA_1793, [44]) := by rfl
theorem hlift_R35A_1793 : ∀ extra : List Nat, ((sExpectLitM [125] (999843)) (R35ACS_1793 ++ 44 :: extra)) = some (R35ACA_1793, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999843)) R35ACS_1793 44 R35ACA_1793 R35Ahclosed_1793

def R35ACS_1794 : List Nat := [44]
def R35ACA_1794 : (Unit) := (())
theorem R35Ahclosed_1794 : ((sExpectLitM [44] (999844)) (R35ACS_1794 ++ [34])) = some (R35ACA_1794, [34]) := by rfl
theorem hlift_R35A_1794 : ∀ extra : List Nat, ((sExpectLitM [44] (999844)) (R35ACS_1794 ++ 34 :: extra)) = some (R35ACA_1794, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999844)) R35ACS_1794 34 R35ACA_1794 R35Ahclosed_1794

def R35ACS_1795 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_1795 : (Unit) := (())
theorem R35Ahclosed_1795 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999844)) (R35ACS_1795 ++ [58])) = some (R35ACA_1795, [58]) := by rfl
theorem hlift_R35A_1795 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999844)) (R35ACS_1795 ++ 58 :: extra)) = some (R35ACA_1795, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999844)) R35ACS_1795 58 R35ACA_1795 R35Ahclosed_1795

def R35ACS_1796 : List Nat := [58]
def R35ACA_1796 : (Unit) := (())
theorem R35Ahclosed_1796 : ((sExpectLitM [58] (999844)) (R35ACS_1796 ++ [91])) = some (R35ACA_1796, [91]) := by rfl
theorem hlift_R35A_1796 : ∀ extra : List Nat, ((sExpectLitM [58] (999844)) (R35ACS_1796 ++ 91 :: extra)) = some (R35ACA_1796, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999844)) R35ACS_1796 91 R35ACA_1796 R35Ahclosed_1796

def R35ACS_1797 : List Nat := [91, 93]
def R35ACA_1797 : (Unit) := (())
theorem R35Ahclosed_1797 : (cSkipVal 999844 (R35ACS_1797 ++ [125])) = some (R35ACA_1797, [125]) := by rfl
theorem hlift_R35A_1797 : ∀ extra : List Nat, (cSkipVal 999844 (R35ACS_1797 ++ 125 :: extra)) = some (R35ACA_1797, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999844) R35ACS_1797 125 R35ACA_1797 R35Ahclosed_1797

def R35ACS_1798 : List Nat := [125]
def R35ACA_1798 : (Unit) := (())
theorem R35Ahclosed_1798 : ((sExpectLitM [125] (999844)) (R35ACS_1798 ++ [44])) = some (R35ACA_1798, [44]) := by rfl
theorem hlift_R35A_1798 : ∀ extra : List Nat, ((sExpectLitM [125] (999844)) (R35ACS_1798 ++ 44 :: extra)) = some (R35ACA_1798, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999844)) R35ACS_1798 44 R35ACA_1798 R35Ahclosed_1798

def R35ACS_1799 : List Nat := []
def R35ACA_1799 : (Unit) := (())
theorem R35Ahclosed_1799 : (sSkipWsM 999845 (R35ACS_1799 ++ [44])) = some (R35ACA_1799, [44]) := by rfl
theorem hlift_R35A_1799 : ∀ extra : List Nat, (sSkipWsM 999845 (R35ACS_1799 ++ 44 :: extra)) = some (R35ACA_1799, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999845) R35ACS_1799 44 R35ACA_1799 R35Ahclosed_1799

def R35ACS_1800 : List Nat := []
def R35ACA_1800 : (Unit) := (())
theorem R35Ahclosed_1800 : (sSkipWsM 999844 (R35ACS_1800 ++ [123])) = some (R35ACA_1800, [123]) := by rfl
theorem hlift_R35A_1800 : ∀ extra : List Nat, (sSkipWsM 999844 (R35ACS_1800 ++ 123 :: extra)) = some (R35ACA_1800, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999844) R35ACS_1800 123 R35ACA_1800 R35Ahclosed_1800

def R35ACS_1801 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 55, 48, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 53, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1801 : (CStmt) := ((CStmt.mk 701 (CStKind.ckStorageDead 54)))
theorem R35Ahclosed_1801 : (cStmt 999844 (R35ACS_1801 ++ [44])) = some (R35ACA_1801, [44]) := by rfl
theorem hlift_R35A_1801 : ∀ extra : List Nat, (cStmt 999844 (R35ACS_1801 ++ 44 :: extra)) = some (R35ACA_1801, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999844) R35ACS_1801 44 R35ACA_1801 R35Ahclosed_1801

def R35ACS_1802 : List Nat := []
def R35ACA_1802 : (Unit) := (())
theorem R35Ahclosed_1802 : (sSkipWsM 999844 (R35ACS_1802 ++ [44])) = some (R35ACA_1802, [44]) := by rfl
theorem hlift_R35A_1802 : ∀ extra : List Nat, (sSkipWsM 999844 (R35ACS_1802 ++ 44 :: extra)) = some (R35ACA_1802, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999844) R35ACS_1802 44 R35ACA_1802 R35Ahclosed_1802

def R35ACS_1803 : List Nat := []
def R35ACA_1803 : (Unit) := (())
theorem R35Ahclosed_1803 : (sSkipWsM 999843 (R35ACS_1803 ++ [123])) = some (R35ACA_1803, [123]) := by rfl
theorem hlift_R35A_1803 : ∀ extra : List Nat, (sSkipWsM 999843 (R35ACS_1803 ++ 123 :: extra)) = some (R35ACA_1803, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999843) R35ACS_1803 123 R35ACA_1803 R35Ahclosed_1803

def R35ACS_1804 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 55, 48, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 53, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1804 : (CStmt) := ((CStmt.mk 702 (CStKind.ckStorageDead 53)))
theorem R35Ahclosed_1804 : (cStmt 999843 (R35ACS_1804 ++ [44])) = some (R35ACA_1804, [44]) := by rfl
theorem hlift_R35A_1804 : ∀ extra : List Nat, (cStmt 999843 (R35ACS_1804 ++ 44 :: extra)) = some (R35ACA_1804, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999843) R35ACS_1804 44 R35ACA_1804 R35Ahclosed_1804

def R35ACS_1805 : List Nat := []
def R35ACA_1805 : (Unit) := (())
theorem R35Ahclosed_1805 : (sSkipWsM 999843 (R35ACS_1805 ++ [44])) = some (R35ACA_1805, [44]) := by rfl
theorem hlift_R35A_1805 : ∀ extra : List Nat, (sSkipWsM 999843 (R35ACS_1805 ++ 44 :: extra)) = some (R35ACA_1805, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999843) R35ACS_1805 44 R35ACA_1805 R35Ahclosed_1805

def R35ACS_1806 : List Nat := []
def R35ACA_1806 : (Unit) := (())
theorem R35Ahclosed_1806 : (sSkipWsM 999842 (R35ACS_1806 ++ [123])) = some (R35ACA_1806, [123]) := by rfl
theorem hlift_R35A_1806 : ∀ extra : List Nat, (sSkipWsM 999842 (R35ACS_1806 ++ 123 :: extra)) = some (R35ACA_1806, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999842) R35ACS_1806 123 R35ACA_1806 R35Ahclosed_1806

def R35ACS_1807 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 55, 48, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 52, 57, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1807 : (CStmt) := ((CStmt.mk 703 (CStKind.ckStorageDead 49)))
theorem R35Ahclosed_1807 : (cStmt 999842 (R35ACS_1807 ++ [44])) = some (R35ACA_1807, [44]) := by rfl
theorem hlift_R35A_1807 : ∀ extra : List Nat, (cStmt 999842 (R35ACS_1807 ++ 44 :: extra)) = some (R35ACA_1807, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999842) R35ACS_1807 44 R35ACA_1807 R35Ahclosed_1807

end MirAlloc
