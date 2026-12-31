import MirCharonAstC8
import MirCharonAstC9_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1581 : CStmt := (CStmt.mk 1581 (CStKind.ckCall 38 [(COperand.coMove (CPlace.mk 104 [])), (COperand.coMove (CPlace.mk 105 []))] (CPlace.mk 103 []) CAB_105))

def CAS_1582 : CStmt := (CStmt.mk 1582 (CStKind.ckStorageDead 105))

def CAS_1583 : CStmt := (CStmt.mk 1583 (CStKind.ckStorageDead 104))

def CAS_1584 : CStmt := (CStmt.mk 1584 (CStKind.ckStorageDead 103))

def CAS_1586 : CStmt := (CStmt.mk 1586 (CStKind.ckStorageDead 102))

def CAS_1587 : CStmt := (CStmt.mk 1587 (CStKind.ckStorageDead 101))

def CAB_104 : CBlock := (CBlock.mk 263 [CAS_1553, CAS_1554, CAS_1555, CAS_1556, CAS_1557, CAS_1558, CAS_1559, CAS_1581, CAS_1582, CAS_1583, CAS_1584, CAS_1586, CAS_1587])

def CAS_1589 : CStmt := (CStmt.mk 1589 (CStKind.ckStorageDead 101))

def CAB_107 : CBlock := (CBlock.mk 265 [CAS_1589])

def CAS_1592 : CStmt := (CStmt.mk 1592 (CStKind.ckSwitch (CScrutinee.csDisc (CPlace.mk 101 [CPStep.cDeref])) [(Prod.mk (CPat.cpDisc 5 1) 0)] ((some 1) : Option Nat) [CAB_104, CAB_107]))

def CAS_1593 : CStmt := (CStmt.mk 1593 (CStKind.ckStorageDead 54))

def CAS_1594 : CStmt := (CStmt.mk 1594 (CStKind.ckStorageDead 53))

def CAS_1595 : CStmt := (CStmt.mk 1595 (CStKind.ckStorageDead 49))

def CAS_1596 : CStmt := (CStmt.mk 1596 (CStKind.ckStorageDead 44))

def CAS_1597 : CStmt := (CStmt.mk 1597 (CStKind.ckStorageDead 39))

def CAS_1598 : CStmt := (CStmt.mk 1598 (CStKind.ckStorageDead 35))

def CAS_1599 : CStmt := (CStmt.mk 1599 (CStKind.ckStorageDead 31))

def CAS_1600 : CStmt := (CStmt.mk 1600 (CStKind.ckStorageDead 30))

def CAS_1601 : CStmt := (CStmt.mk 1601 (CStKind.ckStorageDead 29))

def CAS_1602 : CStmt := (CStmt.mk 1602 (CStKind.ckStorageDead 27))

def CAS_1605 : CStmt := (CStmt.mk 1605 (CStKind.ckContinue 0))

def CAB_81 : CBlock := (CBlock.mk 278 [CAS_1129, CAS_1130, CAS_1131, CAS_1132, CAS_1133, CAS_1155, CAS_1156, CAS_1160, CAS_1161, CAS_1162, CAS_1163, CAS_1164, CAS_1165, CAS_1166, CAS_1167, CAS_1168, CAS_1190, CAS_1191, CAS_1192, CAS_1193, CAS_1194, CAS_1195, CAS_1196, CAS_1197, CAS_1198, CAS_1199, CAS_1200, CAS_1201, CAS_1223, CAS_1224, CAS_1225, CAS_1226, CAS_1227, CAS_1228, CAS_1229, CAS_1230, CAS_1231, CAS_1232, CAS_1254, CAS_1255, CAS_1256, CAS_1257, CAS_1258, CAS_1259, CAS_1260, CAS_1282, CAS_1283, CAS_1284, CAS_1285, CAS_1286, CAS_1287, CAS_1288, CAS_1289, CAS_1311, CAS_1312, CAS_1313, CAS_1314, CAS_1315, CAS_1316, CAS_1317, CAS_1339, CAS_1340, CAS_1341, CAS_1342, CAS_1343, CAS_1344, CAS_1345, CAS_1346, CAS_1347, CAS_1348, CAS_1349, CAS_1371, CAS_1372, CAS_1373, CAS_1374, CAS_1375, CAS_1376, CAS_1510, CAS_1511, CAS_1512, CAS_1513, CAS_1514, CAS_1515, CAS_1516, CAS_1517, CAS_1518, CAS_1519, CAS_1520, CAS_1521, CAS_1522, CAS_1544, CAS_1545, CAS_1546, CAS_1547, CAS_1548, CAS_1549, CAS_1550, CAS_1551, CAS_1592, CAS_1593, CAS_1594, CAS_1595, CAS_1596, CAS_1597, CAS_1598, CAS_1599, CAS_1600, CAS_1601, CAS_1602, CAS_1605])

def CAS_1606 : CStmt := (CStmt.mk 1606 (CStKind.ckLoop CAB_81))

def CAS_1608 : CStmt := (CStmt.mk 1608 (CStKind.ckStorageDead 29))

def CAS_1609 : CStmt := (CStmt.mk 1609 (CStKind.ckStorageDead 27))

def CAS_1611 : CStmt := (CStmt.mk 1611 (CStKind.ckStorageDead 26))

def CAS_1612 : CStmt := (CStmt.mk 1612 (CStKind.ckStorageDead 22))

def CAS_1614 : CStmt := (CStmt.mk 1614 (CStKind.ckStorageLive 106))

def CAS_1616 : CStmt := (CStmt.mk 1616 (CStKind.ckStorageLive 110))

def CAS_1617 : CStmt := (CStmt.mk 1617 (CStKind.ckAssign (CPlace.mk 110 []) (CRValue.crAggregate 5 false (some 0 : Option Nat) [])))

def CAS_1618 : CStmt := (CStmt.mk 1618 (CStKind.ckAssign (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) (CRValue.crUse (COperand.coMove (CPlace.mk 110 [])))))

def CAS_1625 : CStmt := (CStmt.mk 1625 (CStKind.ckStorageDead 3))

def CAS_1626 : CStmt := (CStmt.mk 1626 (CStKind.ckStorageDead 2))

def CAS_1627 : CStmt := (CStmt.mk 1627 (CStKind.ckStorageDead 1))

def CAS_1628 : CStmt := (CStmt.mk 1628 CStKind.ckUnwindTerminate)

def CAB_110 : CBlock := (CBlock.mk 281 [CAS_1625, CAS_1626, CAS_1627, CAS_1628])

def CAS_1629 : CStmt := (CStmt.mk 1629 (CStKind.ckDrop (CPlace.mk 110 []) 49 CAB_110))

def CAS_1636 : CStmt := (CStmt.mk 1636 (CStKind.ckStorageDead 3))

def CAS_1637 : CStmt := (CStmt.mk 1637 (CStKind.ckStorageDead 2))

def CAS_1638 : CStmt := (CStmt.mk 1638 (CStKind.ckStorageDead 1))

def CAS_1639 : CStmt := (CStmt.mk 1639 CStKind.ckUnwindTerminate)

def CAB_111 : CBlock := (CBlock.mk 283 [CAS_1636, CAS_1637, CAS_1638, CAS_1639])

def CAS_1640 : CStmt := (CStmt.mk 1640 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_111))

def CAS_1647 : CStmt := (CStmt.mk 1647 (CStKind.ckStorageDead 3))

def CAS_1648 : CStmt := (CStmt.mk 1648 (CStKind.ckStorageDead 2))

def CAS_1649 : CStmt := (CStmt.mk 1649 (CStKind.ckStorageDead 1))

def CAS_1650 : CStmt := (CStmt.mk 1650 CStKind.ckUnwindResume)

def CAB_109 : CBlock := (CBlock.mk 286 [CAS_1618, CAS_1629, CAS_1640, CAS_1647, CAS_1648, CAS_1649, CAS_1650])

def CAS_1651 : CStmt := (CStmt.mk 1651 (CStKind.ckDrop (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) 49 CAB_109))

def CAS_1652 : CStmt := (CStmt.mk 1652 (CStKind.ckAssign (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) (CRValue.crUse (COperand.coMove (CPlace.mk 110 [])))))

def CAS_1653 : CStmt := (CStmt.mk 1653 (CStKind.ckAssign (CPlace.mk 106 []) (CRValue.crAggregate 0 true (none : Option Nat) [])))

def CAS_1660 : CStmt := (CStmt.mk 1660 (CStKind.ckStorageDead 3))

def CAS_1661 : CStmt := (CStmt.mk 1661 (CStKind.ckStorageDead 2))

def CAS_1662 : CStmt := (CStmt.mk 1662 (CStKind.ckStorageDead 1))

def CAS_1663 : CStmt := (CStmt.mk 1663 CStKind.ckUnwindTerminate)

def CAB_113 : CBlock := (CBlock.mk 288 [CAS_1660, CAS_1661, CAS_1662, CAS_1663])

def CAS_1664 : CStmt := (CStmt.mk 1664 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_113))

def CAS_1671 : CStmt := (CStmt.mk 1671 (CStKind.ckStorageDead 3))

def CAS_1672 : CStmt := (CStmt.mk 1672 (CStKind.ckStorageDead 2))

def CAS_1673 : CStmt := (CStmt.mk 1673 (CStKind.ckStorageDead 1))

end MirAlloc
