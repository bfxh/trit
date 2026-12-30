import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1824 : List Nat := []
def R35ACA_1824 : (Unit) := (())
theorem R35Ahclosed_1824 : (sSkipWsM 999836 (R35ACS_1824 ++ [123])) = some (R35ACA_1824, [123]) := by rfl
theorem hlift_R35A_1824 : ∀ extra : List Nat, (sSkipWsM 999836 (R35ACS_1824 ++ 123 :: extra)) = some (R35ACA_1824, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999836) R35ACS_1824 123 R35ACA_1824 R35Ahclosed_1824

def R35ACS_1825 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 55, 48, 57, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 57, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1825 : (CStmt) := ((CStmt.mk 709 (CStKind.ckStorageDead 29)))
theorem R35Ahclosed_1825 : (cStmt 999836 (R35ACS_1825 ++ [44])) = some (R35ACA_1825, [44]) := by rfl
theorem hlift_R35A_1825 : ∀ extra : List Nat, (cStmt 999836 (R35ACS_1825 ++ 44 :: extra)) = some (R35ACA_1825, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999836) R35ACS_1825 44 R35ACA_1825 R35Ahclosed_1825

def R35ACS_1826 : List Nat := []
def R35ACA_1826 : (Unit) := (())
theorem R35Ahclosed_1826 : (sSkipWsM 999836 (R35ACS_1826 ++ [44])) = some (R35ACA_1826, [44]) := by rfl
theorem hlift_R35A_1826 : ∀ extra : List Nat, (sSkipWsM 999836 (R35ACS_1826 ++ 44 :: extra)) = some (R35ACA_1826, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999836) R35ACS_1826 44 R35ACA_1826 R35Ahclosed_1826

def R35ACS_1827 : List Nat := []
def R35ACA_1827 : (Unit) := (())
theorem R35Ahclosed_1827 : (sSkipWsM 999835 (R35ACS_1827 ++ [123])) = some (R35ACA_1827, [123]) := by rfl
theorem hlift_R35A_1827 : ∀ extra : List Nat, (sSkipWsM 999835 (R35ACS_1827 ++ 123 :: extra)) = some (R35ACA_1827, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999835) R35ACS_1827 123 R35ACA_1827 R35Ahclosed_1827

def R35ACS_1828 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 55, 49, 48, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 50, 55, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1828 : (CStmt) := ((CStmt.mk 710 (CStKind.ckStorageDead 27)))
theorem R35Ahclosed_1828 : (cStmt 999835 (R35ACS_1828 ++ [44])) = some (R35ACA_1828, [44]) := by rfl
theorem hlift_R35A_1828 : ∀ extra : List Nat, (cStmt 999835 (R35ACS_1828 ++ 44 :: extra)) = some (R35ACA_1828, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999835) R35ACS_1828 44 R35ACA_1828 R35Ahclosed_1828

def R35ACS_1829 : List Nat := []
def R35ACA_1829 : (Unit) := (())
theorem R35Ahclosed_1829 : (sSkipWsM 999835 (R35ACS_1829 ++ [44])) = some (R35ACA_1829, [44]) := by rfl
theorem hlift_R35A_1829 : ∀ extra : List Nat, (sSkipWsM 999835 (R35ACS_1829 ++ 44 :: extra)) = some (R35ACA_1829, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999835) R35ACS_1829 44 R35ACA_1829 R35Ahclosed_1829

def R35ACS_1830 : List Nat := []
def R35ACA_1830 : (Unit) := (())
theorem R35Ahclosed_1830 : (sSkipWsM 999834 (R35ACS_1830 ++ [123])) = some (R35ACA_1830, [123]) := by rfl
theorem hlift_R35A_1830 : ∀ extra : List Nat, (sSkipWsM 999834 (R35ACS_1830 ++ 123 :: extra)) = some (R35ACA_1830, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999834) R35ACS_1830 123 R35ACA_1830 R35Ahclosed_1830

def R35ACS_1831 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 51, 53, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 56, 44, 34, 99, 111, 108, 34, 58, 57, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 55, 49, 51, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 67, 111, 110, 116, 105, 110, 117, 101, 34, 58, 48, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1831 : (CStmt) := ((CStmt.mk 713 (CStKind.ckContinue 0)))
theorem R35Ahclosed_1831 : (cStmt 999834 (R35ACS_1831 ++ [93])) = some (R35ACA_1831, [93]) := by rfl
theorem hlift_R35A_1831 : ∀ extra : List Nat, (cStmt 999834 (R35ACS_1831 ++ 93 :: extra)) = some (R35ACA_1831, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999834) R35ACS_1831 93 R35ACA_1831 R35Ahclosed_1831

def R35ACS_1832 : List Nat := []
def R35ACA_1832 : (Unit) := (())
theorem R35Ahclosed_1832 : (sSkipWsM 999834 (R35ACS_1832 ++ [93])) = some (R35ACA_1832, [93]) := by rfl
theorem hlift_R35A_1832 : ∀ extra : List Nat, (sSkipWsM 999834 (R35ACS_1832 ++ 93 :: extra)) = some (R35ACA_1832, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999834) R35ACS_1832 93 R35ACA_1832 R35Ahclosed_1832

def R35ACS_1833 : List Nat := [125]
def R35ACA_1833 : (Unit) := (())
theorem R35Ahclosed_1833 : ((sExpectLitM [125] (999944)) (R35ACS_1833 ++ [125])) = some (R35ACA_1833, [125]) := by rfl
theorem hlift_R35A_1833 : ∀ extra : List Nat, ((sExpectLitM [125] (999944)) (R35ACS_1833 ++ 125 :: extra)) = some (R35ACA_1833, 125 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999944)) R35ACS_1833 125 R35ACA_1833 R35Ahclosed_1833

def R35ACS_1834 : List Nat := [125]
def R35ACA_1834 : (Unit) := (())
theorem R35Ahclosed_1834 : ((sExpectLitM [125] (999945)) (R35ACS_1834 ++ [44])) = some (R35ACA_1834, [44]) := by rfl
theorem hlift_R35A_1834 : ∀ extra : List Nat, ((sExpectLitM [125] (999945)) (R35ACS_1834 ++ 44 :: extra)) = some (R35ACA_1834, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999945)) R35ACS_1834 44 R35ACA_1834 R35Ahclosed_1834

def R35ACS_1835 : List Nat := [44]
def R35ACA_1835 : (Unit) := (())
theorem R35Ahclosed_1835 : ((sExpectLitM [44] (999946)) (R35ACS_1835 ++ [34])) = some (R35ACA_1835, [34]) := by rfl
theorem hlift_R35A_1835 : ∀ extra : List Nat, ((sExpectLitM [44] (999946)) (R35ACS_1835 ++ 34 :: extra)) = some (R35ACA_1835, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999946)) R35ACS_1835 34 R35ACA_1835 R35Ahclosed_1835

def R35ACS_1836 : List Nat := [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34]
def R35ACA_1836 : (Unit) := (())
theorem R35Ahclosed_1836 : ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999946)) (R35ACS_1836 ++ [58])) = some (R35ACA_1836, [58]) := by rfl
theorem hlift_R35A_1836 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999946)) (R35ACS_1836 ++ 58 :: extra)) = some (R35ACA_1836, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999946)) R35ACS_1836 58 R35ACA_1836 R35Ahclosed_1836

def R35ACS_1837 : List Nat := [58]
def R35ACA_1837 : (Unit) := (())
theorem R35Ahclosed_1837 : ((sExpectLitM [58] (999946)) (R35ACS_1837 ++ [91])) = some (R35ACA_1837, [91]) := by rfl
theorem hlift_R35A_1837 : ∀ extra : List Nat, ((sExpectLitM [58] (999946)) (R35ACS_1837 ++ 91 :: extra)) = some (R35ACA_1837, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999946)) R35ACS_1837 91 R35ACA_1837 R35Ahclosed_1837

def R35ACS_1838 : List Nat := [91, 93]
def R35ACA_1838 : (Unit) := (())
theorem R35Ahclosed_1838 : (cSkipVal 999946 (R35ACS_1838 ++ [125])) = some (R35ACA_1838, [125]) := by rfl
theorem hlift_R35A_1838 : ∀ extra : List Nat, (cSkipVal 999946 (R35ACS_1838 ++ 125 :: extra)) = some (R35ACA_1838, 125 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999946) R35ACS_1838 125 R35ACA_1838 R35Ahclosed_1838

def R35ACS_1839 : List Nat := [125]
def R35ACA_1839 : (Unit) := (())
theorem R35Ahclosed_1839 : ((sExpectLitM [125] (999946)) (R35ACS_1839 ++ [44])) = some (R35ACA_1839, [44]) := by rfl
theorem hlift_R35A_1839 : ∀ extra : List Nat, ((sExpectLitM [125] (999946)) (R35ACS_1839 ++ 44 :: extra)) = some (R35ACA_1839, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999946)) R35ACS_1839 44 R35ACA_1839 R35Ahclosed_1839

end MirAlloc
