import MirCharonAstC9

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1674 : CStmt := (CStmt.mk 1674 CStKind.ckUnwindResume)

def CAB_112 : CBlock := (CBlock.mk 290 [CAS_1664, CAS_1671, CAS_1672, CAS_1673, CAS_1674])

def CAS_1675 : CStmt := (CStmt.mk 1675 (CStKind.ckDrop (CPlace.mk 110 []) 49 CAB_112))

def CAS_1676 : CStmt := (CStmt.mk 1676 (CStKind.ckStorageDead 110))

def CAB_108 : CBlock := (CBlock.mk 294 [CAS_1616, CAS_1617, CAS_1651, CAS_1652, CAS_1653, CAS_1675, CAS_1676])

def CAS_1678 : CStmt := (CStmt.mk 1678 (CStKind.ckStorageLive 107))

def CAS_1679 : CStmt := (CStmt.mk 1679 (CStKind.ckAssign (CPlace.mk 107 []) (CRValue.crUse (COperand.coMove (CPlace.mk 17 [(CPStep.cField (some 1) 0)])))))

def CAS_1680 : CStmt := (CStmt.mk 1680 (CStKind.ckStorageLive 108))

def CAS_1681 : CStmt := (CStmt.mk 1681 (CStKind.ckAssign (CPlace.mk 108 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref]) CRefKind.crTwoPhaseMut)))

def CAS_1682 : CStmt := (CStmt.mk 1682 (CStKind.ckStorageLive 109))

def CAS_1683 : CStmt := (CStmt.mk 1683 (CStKind.ckAssign (CPlace.mk 109 []) (CRValue.crUse (COperand.coMove (CPlace.mk 107 [])))))

def CAS_1690 : CStmt := (CStmt.mk 1690 (CStKind.ckStorageDead 3))

def CAS_1691 : CStmt := (CStmt.mk 1691 (CStKind.ckStorageDead 2))

def CAS_1692 : CStmt := (CStmt.mk 1692 (CStKind.ckStorageDead 1))

def CAS_1693 : CStmt := (CStmt.mk 1693 CStKind.ckUnwindTerminate)

def CAB_116 : CBlock := (CBlock.mk 296 [CAS_1690, CAS_1691, CAS_1692, CAS_1693])

def CAS_1694 : CStmt := (CStmt.mk 1694 (CStKind.ckDrop (CPlace.mk 109 []) 148 CAB_116))

def CAS_1701 : CStmt := (CStmt.mk 1701 (CStKind.ckStorageDead 3))

def CAS_1702 : CStmt := (CStmt.mk 1702 (CStKind.ckStorageDead 2))

def CAS_1703 : CStmt := (CStmt.mk 1703 (CStKind.ckStorageDead 1))

def CAS_1704 : CStmt := (CStmt.mk 1704 CStKind.ckUnwindTerminate)

def CAB_117 : CBlock := (CBlock.mk 298 [CAS_1701, CAS_1702, CAS_1703, CAS_1704])

def CAS_1705 : CStmt := (CStmt.mk 1705 (CStKind.ckDrop (CPlace.mk 107 []) 148 CAB_117))

def CAS_1712 : CStmt := (CStmt.mk 1712 (CStKind.ckStorageDead 3))

def CAS_1713 : CStmt := (CStmt.mk 1713 (CStKind.ckStorageDead 2))

def CAS_1714 : CStmt := (CStmt.mk 1714 (CStKind.ckStorageDead 1))

def CAS_1715 : CStmt := (CStmt.mk 1715 CStKind.ckUnwindTerminate)

def CAB_118 : CBlock := (CBlock.mk 300 [CAS_1712, CAS_1713, CAS_1714, CAS_1715])

def CAS_1716 : CStmt := (CStmt.mk 1716 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_118))

def CAS_1723 : CStmt := (CStmt.mk 1723 (CStKind.ckStorageDead 3))

def CAS_1724 : CStmt := (CStmt.mk 1724 (CStKind.ckStorageDead 2))

def CAS_1725 : CStmt := (CStmt.mk 1725 (CStKind.ckStorageDead 1))

def CAS_1726 : CStmt := (CStmt.mk 1726 CStKind.ckUnwindResume)

def CAB_115 : CBlock := (CBlock.mk 302 [CAS_1694, CAS_1705, CAS_1716, CAS_1723, CAS_1724, CAS_1725, CAS_1726])

def CAS_1727 : CStmt := (CStmt.mk 1727 (CStKind.ckCall 34 [(COperand.coMove (CPlace.mk 108 [])), (COperand.coMove (CPlace.mk 109 []))] (CPlace.mk 106 []) CAB_115))

def CAS_1728 : CStmt := (CStmt.mk 1728 (CStKind.ckStorageDead 109))

def CAS_1729 : CStmt := (CStmt.mk 1729 (CStKind.ckStorageDead 108))

def CAS_1736 : CStmt := (CStmt.mk 1736 (CStKind.ckStorageDead 3))

def CAS_1737 : CStmt := (CStmt.mk 1737 (CStKind.ckStorageDead 2))

def CAS_1738 : CStmt := (CStmt.mk 1738 (CStKind.ckStorageDead 1))

def CAS_1739 : CStmt := (CStmt.mk 1739 CStKind.ckUnwindTerminate)

def CAB_120 : CBlock := (CBlock.mk 304 [CAS_1736, CAS_1737, CAS_1738, CAS_1739])

def CAS_1740 : CStmt := (CStmt.mk 1740 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_120))

def CAS_1747 : CStmt := (CStmt.mk 1747 (CStKind.ckStorageDead 3))

def CAS_1748 : CStmt := (CStmt.mk 1748 (CStKind.ckStorageDead 2))

def CAS_1749 : CStmt := (CStmt.mk 1749 (CStKind.ckStorageDead 1))

def CAS_1750 : CStmt := (CStmt.mk 1750 CStKind.ckUnwindResume)

def CAB_119 : CBlock := (CBlock.mk 306 [CAS_1740, CAS_1747, CAS_1748, CAS_1749, CAS_1750])

def CAS_1751 : CStmt := (CStmt.mk 1751 (CStKind.ckDrop (CPlace.mk 107 []) 148 CAB_119))

def CAS_1752 : CStmt := (CStmt.mk 1752 (CStKind.ckStorageDead 107))

def CAB_114 : CBlock := (CBlock.mk 310 [CAS_1678, CAS_1679, CAS_1680, CAS_1681, CAS_1682, CAS_1683, CAS_1727, CAS_1728, CAS_1729, CAS_1751, CAS_1752])

def CAS_1754 : CStmt := (CStmt.mk 1754 (CStKind.ckSwitch (CScrutinee.csDisc (CPlace.mk 17 [])) [(Prod.mk (CPat.cpDisc 5 0) 0), (Prod.mk (CPat.cpDisc 5 1) 1)] (none : Option Nat) [CAB_108, CAB_114]))

def CAS_1755 : CStmt := (CStmt.mk 1755 (CStKind.ckStorageDead 106))

def CAS_1756 : CStmt := (CStmt.mk 1756 (CStKind.ckStorageLive 111))

def CAS_1757 : CStmt := (CStmt.mk 1757 (CStKind.ckAssign (CPlace.mk 111 []) (CRValue.crAggregate 0 true (none : Option Nat) [])))

def CAS_1758 : CStmt := (CStmt.mk 1758 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crAggregate 10 false (some 0 : Option Nat) [(COperand.coMove (CPlace.mk 111 []))])))

def CAS_1759 : CStmt := (CStmt.mk 1759 (CStKind.ckStorageDead 111))

def CAS_1766 : CStmt := (CStmt.mk 1766 (CStKind.ckStorageDead 3))

def CAS_1767 : CStmt := (CStmt.mk 1767 (CStKind.ckStorageDead 2))

def CAS_1768 : CStmt := (CStmt.mk 1768 (CStKind.ckStorageDead 1))

end MirAlloc
