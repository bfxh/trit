import MirCharonAstC9
import MirCharonAstC10_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1769 : CStmt := (CStmt.mk 1769 CStKind.ckUnwindResume)

def CAB_121 : CBlock := (CBlock.mk 314 [CAS_1766, CAS_1767, CAS_1768, CAS_1769])

def CAS_1770 : CStmt := (CStmt.mk 1770 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_121))

def CAS_1771 : CStmt := (CStmt.mk 1771 (CStKind.ckStorageDead 17))

def CAS_1772 : CStmt := (CStmt.mk 1772 (CStKind.ckStorageDead 13))

def CAS_1773 : CStmt := (CStmt.mk 1773 (CStKind.ckStorageDead 11))

def CAS_1780 : CStmt := (CStmt.mk 1780 (CStKind.ckStorageDead 3))

def CAS_1781 : CStmt := (CStmt.mk 1781 (CStKind.ckStorageDead 2))

def CAS_1782 : CStmt := (CStmt.mk 1782 (CStKind.ckStorageDead 1))

def CAS_1783 : CStmt := (CStmt.mk 1783 CStKind.ckReturn)

def CAB_61 : CBlock := (CBlock.mk 325 [CAS_892, CAS_900, CAS_901, CAS_902, CAS_903, CAS_904, CAS_905, CAS_916, CAS_917, CAS_918, CAS_929, CAS_930, CAS_962, CAS_963, CAS_964, CAS_966, CAS_967, CAS_969, CAS_970, CAS_971, CAS_982, CAS_983, CAS_984, CAS_985, CAS_986, CAS_987, CAS_988, CAS_999, CAS_1019, CAS_1020, CAS_1021, CAS_1022, CAS_1023, CAS_1024, CAS_1069, CAS_1070, CAS_1071, CAS_1073, CAS_1074, CAS_1075, CAS_1076, CAS_1077, CAS_1099, CAS_1100, CAS_1101, CAS_1102, CAS_1124, CAS_1125, CAS_1126, CAS_1127, CAS_1606, CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757, CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783])

def charonAst_did13 : CBody := (CBody.mk 3 CAB_61)

def CAS_1784 : CStmt := (CStmt.mk 1784 (CStKind.ckStorageLive 0))

def CAS_1785 : CStmt := (CStmt.mk 1785 (CStKind.ckStorageLive 3))

def CAS_1786 : CStmt := (CStmt.mk 1786 (CStKind.ckStorageLive 4))

def CAS_1787 : CStmt := (CStmt.mk 1787 (CStKind.ckAssign (CPlace.mk 4 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 0)])))))

def CAS_1788 : CStmt := (CStmt.mk 1788 (CStKind.ckStorageLive 5))

def CAS_1789 : CStmt := (CStmt.mk 1789 (CStKind.ckAssign (CPlace.mk 5 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 2 [CPStep.cDeref, (CPStep.cField (none) 0)])))))

def CAS_1790 : CStmt := (CStmt.mk 1790 (CStKind.ckAssign (CPlace.mk 3 []) (CRValue.crBinary CBOp.cbEq (COperand.coMove (CPlace.mk 4 [])) (COperand.coMove (CPlace.mk 5 [])))))

def CAB_123 : CBlock := (CBlock.mk 326 [])

def CAS_1792 : CStmt := (CStmt.mk 1792 (CStKind.ckStorageDead 5))

def CAS_1793 : CStmt := (CStmt.mk 1793 (CStKind.ckStorageDead 4))

def CAS_1794 : CStmt := (CStmt.mk 1794 (CStKind.ckStorageLive 7))

def CAS_1795 : CStmt := (CStmt.mk 1795 (CStKind.ckStorageLive 8))

def CAS_1796 : CStmt := (CStmt.mk 1796 (CStKind.ckAssign (CPlace.mk 8 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 0)])))))

def CAS_1797 : CStmt := (CStmt.mk 1797 (CStKind.ckStorageLive 9))

def CAS_1798 : CStmt := (CStmt.mk 1798 (CStKind.ckAssign (CPlace.mk 9 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 2 [CPStep.cDeref, (CPStep.cField (none) 0)])))))

def CAS_1799 : CStmt := (CStmt.mk 1799 (CStKind.ckAssign (CPlace.mk 7 []) (CRValue.crAggregate 11 false (none : Option Nat) [(COperand.coMove (CPlace.mk 8 [])), (COperand.coMove (CPlace.mk 9 []))])))

def CAS_1800 : CStmt := (CStmt.mk 1800 (CStKind.ckStorageDead 9))

def CAS_1801 : CStmt := (CStmt.mk 1801 (CStKind.ckStorageDead 8))

def CAS_1802 : CStmt := (CStmt.mk 1802 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crAggregate 10 false (some 1 : Option Nat) [(COperand.coMove (CPlace.mk 7 []))])))

def CAS_1803 : CStmt := (CStmt.mk 1803 (CStKind.ckStorageDead 7))

def CAS_1804 : CStmt := (CStmt.mk 1804 (CStKind.ckStorageDead 3))

def CAS_1805 : CStmt := (CStmt.mk 1805 (CStKind.ckStorageDead 2))

def CAS_1806 : CStmt := (CStmt.mk 1806 (CStKind.ckStorageDead 1))

def CAS_1807 : CStmt := (CStmt.mk 1807 CStKind.ckReturn)

def CAB_124 : CBlock := (CBlock.mk 329 [CAS_1792, CAS_1793, CAS_1794, CAS_1795, CAS_1796, CAS_1797, CAS_1798, CAS_1799, CAS_1800, CAS_1801, CAS_1802, CAS_1803, CAS_1804, CAS_1805, CAS_1806, CAS_1807])

def CAS_1808 : CStmt := (CStmt.mk 1808 (CStKind.ckSwitch (CScrutinee.csVal (COperand.coMove (CPlace.mk 3 []))) [(Prod.mk (CPat.cpBool false) 1)] ((some 0) : Option Nat) [CAB_123, CAB_124]))

def CAS_1809 : CStmt := (CStmt.mk 1809 (CStKind.ckStorageDead 5))

def CAS_1810 : CStmt := (CStmt.mk 1810 (CStKind.ckStorageDead 4))

def CAS_1811 : CStmt := (CStmt.mk 1811 (CStKind.ckStorageLive 6))

def CAS_1812 : CStmt := (CStmt.mk 1812 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crAggregate 0 true (none : Option Nat) [])))

def CAS_1813 : CStmt := (CStmt.mk 1813 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crAggregate 10 false (some 0 : Option Nat) [(COperand.coMove (CPlace.mk 6 []))])))

def CAS_1814 : CStmt := (CStmt.mk 1814 (CStKind.ckStorageDead 6))

def CAS_1815 : CStmt := (CStmt.mk 1815 (CStKind.ckStorageDead 3))

def CAS_1816 : CStmt := (CStmt.mk 1816 (CStKind.ckStorageDead 2))

def CAS_1817 : CStmt := (CStmt.mk 1817 (CStKind.ckStorageDead 1))

def CAS_1818 : CStmt := (CStmt.mk 1818 CStKind.ckReturn)

def CAB_122 : CBlock := (CBlock.mk 331 [CAS_1784, CAS_1785, CAS_1786, CAS_1787, CAS_1788, CAS_1789, CAS_1790, CAS_1808, CAS_1809, CAS_1810, CAS_1811, CAS_1812, CAS_1813, CAS_1814, CAS_1815, CAS_1816, CAS_1817, CAS_1818])

def charonAst_did23 : CBody := (CBody.mk 2 CAB_122)

def CAS_1819 : CStmt := (CStmt.mk 1819 (CStKind.ckStorageLive 0))

def CAS_1822 : CStmt := (CStmt.mk 1822 (CStKind.ckStorageLive 7))

def CAS_1823 : CStmt := (CStmt.mk 1823 (CStKind.ckStorageLive 2))

def CAS_1824 : CStmt := (CStmt.mk 1824 (CStKind.ckStorageLive 3))

def CAS_1825 : CStmt := (CStmt.mk 1825 (CStKind.ckAssign (CPlace.mk 3 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [])))))

def CAS_1828 : CStmt := (CStmt.mk 1828 (CStKind.ckAssign (CPlace.mk 2 []) (CRValue.crBinary CBOp.cbRem (COperand.coMove (CPlace.mk 3 [])) (COperand.coConst (CConstVal.cIntC 64)))))

def CAS_1829 : CStmt := (CStmt.mk 1829 (CStKind.ckStorageDead 3))

def CAB_126 : CBlock := (CBlock.mk 335 [])

def CAS_1831 : CStmt := (CStmt.mk 1831 (CStKind.ckStorageLive 4))

def CAS_1832 : CStmt := (CStmt.mk 1832 (CStKind.ckAssign (CPlace.mk 4 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 2 [])))))

end MirAlloc
