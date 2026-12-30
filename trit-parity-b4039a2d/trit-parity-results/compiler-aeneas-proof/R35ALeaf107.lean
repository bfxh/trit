import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_1712 : List Nat := [34, 102, 97, 108, 108, 98, 97, 99, 107, 34]
def R35ACA_1712 : (Unit) := (())
theorem R35Ahclosed_1712 : ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999843)) (R35ACS_1712 ++ [58])) = some (R35ACA_1712, [58]) := by rfl
theorem hlift_R35A_1712 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999843)) (R35ACS_1712 ++ 58 :: extra)) = some (R35ACA_1712, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999843)) R35ACS_1712 58 R35ACA_1712 R35Ahclosed_1712

def R35ACS_1713 : List Nat := [58]
def R35ACA_1713 : (Unit) := (())
theorem R35Ahclosed_1713 : ((sExpectLitM [58] (999843)) (R35ACS_1713 ++ [49])) = some (R35ACA_1713, [49]) := by rfl
theorem hlift_R35A_1713 : ∀ extra : List Nat, ((sExpectLitM [58] (999843)) (R35ACS_1713 ++ 49 :: extra)) = some (R35ACA_1713, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999843)) R35ACS_1713 49 R35ACA_1713 R35Ahclosed_1713

def R35ACS_1714 : List Nat := [49]
def R35ACA_1714 : (Nat) := (1)
theorem R35Ahclosed_1714 : (cNat 999843 (R35ACS_1714 ++ [125])) = some (R35ACA_1714, [125]) := by rfl
theorem hlift_R35A_1714 : ∀ extra : List Nat, (cNat 999843 (R35ACS_1714 ++ 125 :: extra)) = some (R35ACA_1714, 125 :: extra) :=
  SMMono_lift_cons (cNat_SM 999843) R35ACS_1714 125 R35ACA_1714 R35Ahclosed_1714

def R35ACS_1715 : List Nat := [125]
def R35ACA_1715 : (Unit) := (())
theorem R35Ahclosed_1715 : ((sExpectLitM [125] (999843)) (R35ACS_1715 ++ [44])) = some (R35ACA_1715, [44]) := by rfl
theorem hlift_R35A_1715 : ∀ extra : List Nat, ((sExpectLitM [125] (999843)) (R35ACS_1715 ++ 44 :: extra)) = some (R35ACA_1715, 44 :: extra) :=
  SMMono_lift_cons (sLit_Mp [125] (999843)) R35ACS_1715 44 R35ACA_1715 R35Ahclosed_1715

def R35ACS_1716 : List Nat := [44]
def R35ACA_1716 : (Unit) := (())
theorem R35Ahclosed_1716 : ((sExpectLitM [44] (999843)) (R35ACS_1716 ++ [34])) = some (R35ACA_1716, [34]) := by rfl
theorem hlift_R35A_1716 : ∀ extra : List Nat, ((sExpectLitM [44] (999843)) (R35ACS_1716 ++ 34 :: extra)) = some (R35ACA_1716, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999843)) R35ACS_1716 34 R35ACA_1716 R35Ahclosed_1716

def R35ACS_1717 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_1717 : (Unit) := (())
theorem R35Ahclosed_1717 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999843)) (R35ACS_1717 ++ [58])) = some (R35ACA_1717, [58]) := by rfl
theorem hlift_R35A_1717 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999843)) (R35ACS_1717 ++ 58 :: extra)) = some (R35ACA_1717, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999843)) R35ACS_1717 58 R35ACA_1717 R35Ahclosed_1717

def R35ACS_1718 : List Nat := [58]
def R35ACA_1718 : (Unit) := (())
theorem R35Ahclosed_1718 : ((sExpectLitM [58] (999843)) (R35ACS_1718 ++ [91])) = some (R35ACA_1718, [91]) := by rfl
theorem hlift_R35A_1718 : ∀ extra : List Nat, ((sExpectLitM [58] (999843)) (R35ACS_1718 ++ 91 :: extra)) = some (R35ACA_1718, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999843)) R35ACS_1718 91 R35ACA_1718 R35Ahclosed_1718

def R35ACS_1719 : List Nat := [91]
def R35ACA_1719 : (Unit) := (())
theorem R35Ahclosed_1719 : ((sExpectLitM [91] (999843)) (R35ACS_1719 ++ [123])) = some (R35ACA_1719, [123]) := by rfl
theorem hlift_R35A_1719 : ∀ extra : List Nat, ((sExpectLitM [91] (999843)) (R35ACS_1719 ++ 123 :: extra)) = some (R35ACA_1719, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999843)) R35ACS_1719 123 R35ACA_1719 R35Ahclosed_1719

def R35ACS_1720 : List Nat := []
def R35ACA_1720 : (Unit) := (())
theorem R35Ahclosed_1720 : (sSkipWsM 999842 (R35ACS_1720 ++ [123])) = some (R35ACA_1720, [123]) := by rfl
theorem hlift_R35A_1720 : ∀ extra : List Nat, (sSkipWsM 999842 (R35ACS_1720 ++ 123 :: extra)) = some (R35ACA_1720, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp 999842) R35ACS_1720 123 R35ACA_1720 R35Ahclosed_1720

def R35ACS_1721 : List Nat := [123]
def R35ACA_1721 : (Unit) := (())
theorem R35Ahclosed_1721 : ((sExpectLitM [123] (999841)) (R35ACS_1721 ++ [34])) = some (R35ACA_1721, [34]) := by rfl
theorem hlift_R35A_1721 : ∀ extra : List Nat, ((sExpectLitM [123] (999841)) (R35ACS_1721 ++ 34 :: extra)) = some (R35ACA_1721, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999841)) R35ACS_1721 34 R35ACA_1721 R35Ahclosed_1721

def R35ACS_1722 : List Nat := [34, 115, 112, 97, 110, 34]
def R35ACA_1722 : (Unit) := (())
theorem R35Ahclosed_1722 : ((sExpectLitM [34, 115, 112, 97, 110, 34] (999841)) (R35ACS_1722 ++ [58])) = some (R35ACA_1722, [58]) := by rfl
theorem hlift_R35A_1722 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999841)) (R35ACS_1722 ++ 58 :: extra)) = some (R35ACA_1722, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 112, 97, 110, 34] (999841)) R35ACS_1722 58 R35ACA_1722 R35Ahclosed_1722

def R35ACS_1723 : List Nat := [58]
def R35ACA_1723 : (Unit) := (())
theorem R35Ahclosed_1723 : ((sExpectLitM [58] (999841)) (R35ACS_1723 ++ [123])) = some (R35ACA_1723, [123]) := by rfl
theorem hlift_R35A_1723 : ∀ extra : List Nat, ((sExpectLitM [58] (999841)) (R35ACS_1723 ++ 123 :: extra)) = some (R35ACA_1723, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999841)) R35ACS_1723 123 R35ACA_1723 R35Ahclosed_1723

def R35ACS_1724 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 53, 44, 34, 99, 111, 108, 34, 58, 49, 50, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 53, 55, 44, 34, 99, 111, 108, 34, 58, 49, 51, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_1724 : (Unit) := (())
theorem R35Ahclosed_1724 : (cSkipVal 999841 (R35ACS_1724 ++ [44])) = some (R35ACA_1724, [44]) := by rfl
theorem hlift_R35A_1724 : ∀ extra : List Nat, (cSkipVal 999841 (R35ACS_1724 ++ 44 :: extra)) = some (R35ACA_1724, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999841) R35ACS_1724 44 R35ACA_1724 R35Ahclosed_1724

def R35ACS_1725 : List Nat := [44]
def R35ACA_1725 : (Unit) := (())
theorem R35Ahclosed_1725 : ((sExpectLitM [44] (999841)) (R35ACS_1725 ++ [34])) = some (R35ACA_1725, [34]) := by rfl
theorem hlift_R35A_1725 : ∀ extra : List Nat, ((sExpectLitM [44] (999841)) (R35ACS_1725 ++ 34 :: extra)) = some (R35ACA_1725, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999841)) R35ACS_1725 34 R35ACA_1725 R35Ahclosed_1725

def R35ACS_1726 : List Nat := [34, 105, 100, 34]
def R35ACA_1726 : (Unit) := (())
theorem R35Ahclosed_1726 : ((sExpectLitM [34, 105, 100, 34] (999841)) (R35ACS_1726 ++ [58])) = some (R35ACA_1726, [58]) := by rfl
theorem hlift_R35A_1726 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999841)) (R35ACS_1726 ++ 58 :: extra)) = some (R35ACA_1726, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999841)) R35ACS_1726 58 R35ACA_1726 R35Ahclosed_1726

def R35ACS_1727 : List Nat := [58]
def R35ACA_1727 : (Unit) := (())
theorem R35Ahclosed_1727 : ((sExpectLitM [58] (999841)) (R35ACS_1727 ++ [49])) = some (R35ACA_1727, [49]) := by rfl
theorem hlift_R35A_1727 : ∀ extra : List Nat, ((sExpectLitM [58] (999841)) (R35ACS_1727 ++ 49 :: extra)) = some (R35ACA_1727, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999841)) R35ACS_1727 49 R35ACA_1727 R35Ahclosed_1727

end MirAlloc
