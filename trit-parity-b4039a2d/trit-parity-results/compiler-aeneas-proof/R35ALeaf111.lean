import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1776 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_1776 : (Unit) := (())
theorem R35Ahclosed_1776 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999840)) (R35ACS_1776 ++ [58])) = some (R35ACA_1776, [58]) := by rfl
theorem hlift_R35A_1776 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999840)) (R35ACS_1776 ++ 58 :: extra)) = some (R35ACA_1776, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999840)) R35ACS_1776 58 R35ACA_1776 R35Ahclosed_1776

def R35ACS_1777 : List Nat := [58]
def R35ACA_1777 : (Unit) := (())
theorem R35Ahclosed_1777 : ((sExpectLitM [58] (999840)) (R35ACS_1777 ++ [123])) = some (R35ACA_1777, [123]) := by rfl
theorem hlift_R35A_1777 : ∀ extra : List Nat, ((sExpectLitM [58] (999840)) (R35ACS_1777 ++ 123 :: extra)) = some (R35ACA_1777, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999840)) R35ACS_1777 123 R35ACA_1777 R35Ahclosed_1777

def R35ACS_1778 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 53, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 55, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_1778 : (Unit) := (())
theorem R35Ahclosed_1778 : (cSkipVal 999840 (R35ACS_1778 ++ [44])) = some (R35ACA_1778, [44]) := by rfl
theorem hlift_R35A_1778 : ∀ extra : List Nat, (cSkipVal 999840 (R35ACS_1778 ++ 44 :: extra)) = some (R35ACA_1778, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999840) R35ACS_1778 44 R35ACA_1778 R35Ahclosed_1778

def R35ACS_1779 : List Nat := [44]
def R35ACA_1779 : (Unit) := (())
theorem R35Ahclosed_1779 : ((sExpectLitM [44] (999840)) (R35ACS_1779 ++ [34])) = some (R35ACA_1779, [34]) := by rfl
theorem hlift_R35A_1779 : ∀ extra : List Nat, ((sExpectLitM [44] (999840)) (R35ACS_1779 ++ 34 :: extra)) = some (R35ACA_1779, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999840)) R35ACS_1779 34 R35ACA_1779 R35Ahclosed_1779

def R35ACS_1780 : List Nat := [34, 105, 100, 34]
def R35ACA_1780 : (Unit) := (())
theorem R35Ahclosed_1780 : ((sExpectLitM [34, 105, 100, 34] (999840)) (R35ACS_1780 ++ [58])) = some (R35ACA_1780, [58]) := by rfl
theorem hlift_R35A_1780 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999840)) (R35ACS_1780 ++ 58 :: extra)) = some (R35ACA_1780, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999840)) R35ACS_1780 58 R35ACA_1780 R35Ahclosed_1780

def R35ACS_1781 : List Nat := [58]
def R35ACA_1781 : (Unit) := (())
theorem R35Ahclosed_1781 : ((sExpectLitM [58] (999840)) (R35ACS_1781 ++ [49])) = some (R35ACA_1781, [49]) := by rfl
theorem hlift_R35A_1781 : ∀ extra : List Nat, ((sExpectLitM [58] (999840)) (R35ACS_1781 ++ 49 :: extra)) = some (R35ACA_1781, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999840)) R35ACS_1781 49 R35ACA_1781 R35Ahclosed_1781

def R35ACS_1782 : List Nat := [49, 48, 50]
def R35ACA_1782 : (Nat) := (102)
theorem R35Ahclosed_1782 : (cNat 999840 (R35ACS_1782 ++ [44])) = some (R35ACA_1782, [44]) := by rfl
theorem hlift_R35A_1782 : ∀ extra : List Nat, (cNat 999840 (R35ACS_1782 ++ 44 :: extra)) = some (R35ACA_1782, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999840) R35ACS_1782 44 R35ACA_1782 R35Ahclosed_1782

def R35ACS_1783 : List Nat := [44]
def R35ACA_1783 : (Unit) := (())
theorem R35Ahclosed_1783 : ((sExpectLitM [44] (999840)) (R35ACS_1783 ++ [34])) = some (R35ACA_1783, [34]) := by rfl
theorem hlift_R35A_1783 : ∀ extra : List Nat, ((sExpectLitM [44] (999840)) (R35ACS_1783 ++ 34 :: extra)) = some (R35ACA_1783, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999840)) R35ACS_1783 34 R35ACA_1783 R35Ahclosed_1783

def R35ACS_1784 : List Nat := [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34]
def R35ACA_1784 : (Unit) := (())
theorem R35Ahclosed_1784 : ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999840)) (R35ACS_1784 ++ [58])) = some (R35ACA_1784, [58]) := by rfl
theorem hlift_R35A_1784 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999840)) (R35ACS_1784 ++ 58 :: extra)) = some (R35ACA_1784, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 116, 97, 116, 101, 109, 101, 110, 116, 115, 34] (999840)) R35ACS_1784 58 R35ACA_1784 R35Ahclosed_1784

def R35ACS_1785 : List Nat := [58]
def R35ACA_1785 : (Unit) := (())
theorem R35Ahclosed_1785 : ((sExpectLitM [58] (999840)) (R35ACS_1785 ++ [91])) = some (R35ACA_1785, [91]) := by rfl
theorem hlift_R35A_1785 : ∀ extra : List Nat, ((sExpectLitM [58] (999840)) (R35ACS_1785 ++ 91 :: extra)) = some (R35ACA_1785, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999840)) R35ACS_1785 91 R35ACA_1785 R35Ahclosed_1785

def R35ACS_1786 : List Nat := [91]
def R35ACA_1786 : (Unit) := (())
theorem R35Ahclosed_1786 : ((sExpectLitM [91] (999840)) (R35ACS_1786 ++ [123])) = some (R35ACA_1786, [123]) := by rfl
theorem hlift_R35A_1786 : ∀ extra : List Nat, ((sExpectLitM [91] (999840)) (R35ACS_1786 ++ 123 :: extra)) = some (R35ACA_1786, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999840)) R35ACS_1786 123 R35ACA_1786 R35Ahclosed_1786

def R35ACS_1787 : List Nat := []
def R35ACA_1787 : (Unit) := (())
theorem R35Ahclosed_1787 : (sSkipWsM 999839 (R35ACS_1787 ++ [123])) = some (R35ACA_1787, [123]) := by rfl
theorem hlift_R35A_1787 : ∀ extra : List Nat, (sSkipWsM 999839 (R35ACS_1787 ++ 123 :: extra)) = some (R35ACA_1787, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999839) R35ACS_1787 123 R35ACA_1787 R35Ahclosed_1787

def R35ACS_1788 : List Nat := [123, 34, 115, 112, 97, 110, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 55, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 55, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125, 44, 34, 105, 100, 34, 58, 54, 57, 55, 44, 34, 107, 105, 110, 100, 34, 58, 123, 34, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 34, 58, 49, 48, 49, 125, 44, 34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34, 58, 91, 93, 125]
def R35ACA_1788 : (CStmt) := ((CStmt.mk 697 (CStKind.ckStorageDead 101)))
theorem R35Ahclosed_1788 : (cStmt 999839 (R35ACS_1788 ++ [93])) = some (R35ACA_1788, [93]) := by rfl
theorem hlift_R35A_1788 : ∀ extra : List Nat, (cStmt 999839 (R35ACS_1788 ++ 93 :: extra)) = some (R35ACA_1788, 93 :: extra) :=
  SMMono_lift_cons (cStmt_SM 999839) R35ACS_1788 93 R35ACA_1788 R35Ahclosed_1788

def R35ACS_1789 : List Nat := []
def R35ACA_1789 : (Unit) := (())
theorem R35Ahclosed_1789 : (sSkipWsM 999839 (R35ACS_1789 ++ [93])) = some (R35ACA_1789, [93]) := by rfl
theorem hlift_R35A_1789 : ∀ extra : List Nat, (sSkipWsM 999839 (R35ACS_1789 ++ 93 :: extra)) = some (R35ACA_1789, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999839) R35ACS_1789 93 R35ACA_1789 R35Ahclosed_1789

def R35ACS_1790 : List Nat := [125]
def R35ACA_1790 : (Unit) := (())
theorem R35Ahclosed_1790 : ((sExpectLitM [125] (999840)) (R35ACS_1790 ++ [93])) = some (R35ACA_1790, [93]) := by rfl
theorem hlift_R35A_1790 : ∀ extra : List Nat, ((sExpectLitM [125] (999840)) (R35ACS_1790 ++ 93 :: extra)) = some (R35ACA_1790, 93 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999840)) R35ACS_1790 93 R35ACA_1790 R35Ahclosed_1790

def R35ACS_1791 : List Nat := []
def R35ACA_1791 : (Unit) := (())
theorem R35Ahclosed_1791 : (sSkipWsM 999841 (R35ACS_1791 ++ [93])) = some (R35ACA_1791, [93]) := by rfl
theorem hlift_R35A_1791 : ∀ extra : List Nat, (sSkipWsM 999841 (R35ACS_1791 ++ 93 :: extra)) = some (R35ACA_1791, 93 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999841) R35ACS_1791 93 R35ACA_1791 R35Ahclosed_1791

end MirAlloc
