import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1760 : List Nat := []
def R35ACA_1760 : (Unit) := (())
theorem R35Ahclosed_1760 : (sSkipWsM 999831 (R35ACS_1760 ++ [123])) = some (R35ACA_1760, [123]) := by rfl
theorem hlift_R35A_1760 : ∀ extra : List Nat, (sSkipWsM 999831 (R35ACS_1760 ++ 123 :: extra)) = some (R35ACA_1760, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999831) R35ACS_1760 123 R35ACA_1760 R35Ahclosed_1760

def R35ACS_1761 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 54, 44, 34, 99, 111, 108, 34, 58, 50, 57, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 54, 44, 34, 99, 111, 108, 34, 58, 51, 48, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 54, 57, 49, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 52, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1761 : (CStmt) := ((CStmt.mk 691 (CStKind.ckStorageDead 104)))
theorem R35Ahclosed_1761 : (cStmt 999831 (R35ACS_1761 ++ [44])) = some (R35ACA_1761, [44]) := by rfl
theorem hlift_R35A_1761 : ∀ extra : List Nat, (cStmt 999831 (R35ACS_1761 ++ 44 :: extra)) = some (R35ACA_1761, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999831) R35ACS_1761 44 R35ACA_1761 R35Ahclosed_1761

def R35ACS_1762 : List Nat := []
def R35ACA_1762 : (Unit) := (())
theorem R35Ahclosed_1762 : (sSkipWsM 999831 (R35ACS_1762 ++ [44])) = some (R35ACA_1762, [44]) := by rfl
theorem hlift_R35A_1762 : ∀ extra : List Nat, (sSkipWsM 999831 (R35ACS_1762 ++ 44 :: extra)) = some (R35ACA_1762, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999831) R35ACS_1762 44 R35ACA_1762 R35Ahclosed_1762

def R35ACS_1763 : List Nat := []
def R35ACA_1763 : (Unit) := (())
theorem R35Ahclosed_1763 : (sSkipWsM 999830 (R35ACS_1763 ++ [123])) = some (R35ACA_1763, [123]) := by rfl
theorem hlift_R35A_1763 : ∀ extra : List Nat, (sSkipWsM 999830 (R35ACS_1763 ++ 123 :: extra)) = some (R35ACA_1763, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999830) R35ACS_1763 123 R35ACA_1763 R35Ahclosed_1763

def R35ACS_1764 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 54, 44, 34, 99, 111, 108, 34, 58, 51, 48, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 54, 44, 34, 99, 111, 108, 34, 58, 51, 49, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 54, 57, 50, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 51, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1764 : (CStmt) := ((CStmt.mk 692 (CStKind.ckStorageDead 103)))
theorem R35Ahclosed_1764 : (cStmt 999830 (R35ACS_1764 ++ [44])) = some (R35ACA_1764, [44]) := by rfl
theorem hlift_R35A_1764 : ∀ extra : List Nat, (cStmt 999830 (R35ACS_1764 ++ 44 :: extra)) = some (R35ACA_1764, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999830) R35ACS_1764 44 R35ACA_1764 R35Ahclosed_1764

def R35ACS_1765 : List Nat := []
def R35ACA_1765 : (Unit) := (())
theorem R35Ahclosed_1765 : (sSkipWsM 999830 (R35ACS_1765 ++ [44])) = some (R35ACA_1765, [44]) := by rfl
theorem hlift_R35A_1765 : ∀ extra : List Nat, (sSkipWsM 999830 (R35ACS_1765 ++ 44 :: extra)) = some (R35ACA_1765, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999830) R35ACS_1765 44 R35ACA_1765 R35Ahclosed_1765

def R35ACS_1766 : List Nat := []
def R35ACA_1766 : (Unit) := (())
theorem R35Ahclosed_1766 : (sSkipWsM 999829 (R35ACS_1766 ++ [123])) = some (R35ACA_1766, [123]) := by rfl
theorem hlift_R35A_1766 : ∀ extra : List Nat, (sSkipWsM 999829 (R35ACS_1766 ++ 123 :: extra)) = some (R35ACA_1766, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999829) R35ACS_1766 123 R35ACA_1766 R35Ahclosed_1766

def R35ACS_1767 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 55, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 55, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 54, 57, 52, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 50, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1767 : (CStmt) := ((CStmt.mk 694 (CStKind.ckStorageDead 102)))
theorem R35Ahclosed_1767 : (cStmt 999829 (R35ACS_1767 ++ [44])) = some (R35ACA_1767, [44]) := by rfl
theorem hlift_R35A_1767 : ∀ extra : List Nat, (cStmt 999829 (R35ACS_1767 ++ 44 :: extra)) = some (R35ACA_1767, 44 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999829) R35ACS_1767 44 R35ACA_1767 R35Ahclosed_1767

def R35ACS_1768 : List Nat := []
def R35ACA_1768 : (Unit) := (())
theorem R35Ahclosed_1768 : (sSkipWsM 999829 (R35ACS_1768 ++ [44])) = some (R35ACA_1768, [44]) := by rfl
theorem hlift_R35A_1768 : ∀ extra : List Nat, (sSkipWsM 999829 (R35ACS_1768 ++ 44 :: extra)) = some (R35ACA_1768, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999829) R35ACS_1768 44 R35ACA_1768 R35Ahclosed_1768

def R35ACS_1769 : List Nat := []
def R35ACA_1769 : (Unit) := (())
theorem R35Ahclosed_1769 : (sSkipWsM 999828 (R35ACS_1769 ++ [123])) = some (R35ACA_1769, [123]) := by rfl
theorem hlift_R35A_1769 : ∀ extra : List Nat, (sSkipWsM 999828 (R35ACS_1769 ++ 123 :: extra)) = some (R35ACA_1769, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999828) R35ACS_1769 123 R35ACA_1769 R35Ahclosed_1769

def R35ACS_1770 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 55, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 55, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 54, 57, 53, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1770 : (CStmt) := ((CStmt.mk 695 (CStKind.ckStorageDead 101)))
theorem R35Ahclosed_1770 : (cStmt 999828 (R35ACS_1770 ++ [93])) = some (R35ACA_1770, [93]) := by rfl
theorem hlift_R35A_1770 : ∀ extra : List Nat, (cStmt 999828 (R35ACS_1770 ++ 93 :: extra)) = some (R35ACA_1770, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999828) R35ACS_1770 93 R35ACA_1770 R35Ahclosed_1770

def R35ACS_1771 : List Nat := []
def R35ACA_1771 : (Unit) := (())
theorem R35Ahclosed_1771 : (sSkipWsM 999828 (R35ACS_1771 ++ [93])) = some (R35ACA_1771, [93]) := by rfl
theorem hlift_R35A_1771 : ∀ extra : List Nat, (sSkipWsM 999828 (R35ACS_1771 ++ 93 :: extra)) = some (R35ACA_1771, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999828) R35ACS_1771 93 R35ACA_1771 R35Ahclosed_1771

def R35ACS_1772 : List Nat := [125]
def R35ACA_1772 : (Unit) := (())
theorem R35Ahclosed_1772 : ((sExpectLitM [125] (999841)) (R35ACS_1772 ++ [44])) = some (R35ACA_1772, [44]) := by rfl
theorem hlift_R35A_1772 : ∀ extra : List Nat, ((sExpectLitM [125] (999841)) (R35ACS_1772 ++ 44 :: extra)) = some (R35ACA_1772, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999841)) R35ACS_1772 44 R35ACA_1772 R35Ahclosed_1772

def R35ACS_1773 : List Nat := []
def R35ACA_1773 : (Unit) := (())
theorem R35Ahclosed_1773 : (sSkipWsM 999842 (R35ACS_1773 ++ [44])) = some (R35ACA_1773, [44]) := by rfl
theorem hlift_R35A_1773 : ∀ extra : List Nat, (sSkipWsM 999842 (R35ACS_1773 ++ 44 :: extra)) = some (R35ACA_1773, 44 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999842) R35ACS_1773 44 R35ACA_1773 R35Ahclosed_1773

def R35ACS_1774 : List Nat := []
def R35ACA_1774 : (Unit) := (())
theorem R35Ahclosed_1774 : (sSkipWsM 999841 (R35ACS_1774 ++ [123])) = some (R35ACA_1774, [123]) := by rfl
theorem hlift_R35A_1774 : ∀ extra : List Nat, (sSkipWsM 999841 (R35ACS_1774 ++ 123 :: extra)) = some (R35ACA_1774, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999841) R35ACS_1774 123 R35ACA_1774 R35Ahclosed_1774

def R35ACS_1775 : List Nat := [123]
def R35ACA_1775 : (Unit) := (())
theorem R35Ahclosed_1775 : ((sExpectLitM [123] (999840)) (R35ACS_1775 ++ [34])) = some (R35ACA_1775, [34]) := by rfl
theorem hlift_R35A_1775 : ∀ extra : List Nat, ((sExpectLitM [123] (999840)) (R35ACS_1775 ++ 34 :: extra)) = some (R35ACA_1775, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999840)) R35ACS_1775 34 R35ACA_1775 R35Ahclosed_1775

end MirAlloc
