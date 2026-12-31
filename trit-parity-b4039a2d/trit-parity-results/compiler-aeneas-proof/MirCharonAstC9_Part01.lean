import MirCharonAstC8

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1500 : CStmt := (CStmt.mk 1500 (CStKind.ckAssign (CPlace.mk 61 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 62 [])) (COperand.coMove (CPlace.mk 68 [])))))

def CAS_1501 : CStmt := (CStmt.mk 1501 (CStKind.ckStorageDead 68))

def CAS_1502 : CStmt := (CStmt.mk 1502 (CStKind.ckStorageDead 62))

def CAS_1503 : CStmt := (CStmt.mk 1503 (CStKind.ckStorageLive 69))

def CAS_1504 : CStmt := (CStmt.mk 1504 (CStKind.ckAssign (CPlace.mk 69 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 56 [])))))

def CAS_1505 : CStmt := (CStmt.mk 1505 (CStKind.ckAssign (CPlace.mk 55 []) (CRValue.crAggregate 0 true (none : Option Nat) [(COperand.coMove (CPlace.mk 61 [])), (COperand.coMove (CPlace.mk 69 []))])))

def CAS_1506 : CStmt := (CStmt.mk 1506 (CStKind.ckStorageDead 69))

def CAS_1507 : CStmt := (CStmt.mk 1507 (CStKind.ckStorageDead 61))

def CAS_1508 : CStmt := (CStmt.mk 1508 (CStKind.ckStorageDead 56))

def CAB_101 : CBlock := (CBlock.mk 250 [CAS_1465, CAS_1466, CAS_1467, CAS_1468, CAS_1469, CAS_1470, CAS_1471, CAS_1472, CAS_1473, CAS_1474, CAS_1475, CAS_1476, CAS_1477, CAS_1478, CAS_1479, CAS_1480, CAS_1481, CAS_1482, CAS_1483, CAS_1484, CAS_1485, CAS_1486, CAS_1487, CAS_1488, CAS_1489, CAS_1490, CAS_1491, CAS_1492, CAS_1493, CAS_1494, CAS_1495, CAS_1496, CAS_1497, CAS_1498, CAS_1499, CAS_1500, CAS_1501, CAS_1502, CAS_1503, CAS_1504, CAS_1505, CAS_1506, CAS_1507, CAS_1508])

def CAS_1510 : CStmt := (CStmt.mk 1510 (CStKind.ckSwitch (CScrutinee.csDisc (CPlace.mk 3 [])) [(Prod.mk (CPat.cpDisc 9 0) 0), (Prod.mk (CPat.cpDisc 9 1) 0), (Prod.mk (CPat.cpDisc 9 2) 1)] (none : Option Nat) [CAB_100, CAB_101]))

def CAS_1511 : CStmt := (CStmt.mk 1511 (CStKind.ckStorageLive 53))

def CAS_1512 : CStmt := (CStmt.mk 1512 (CStKind.ckAssign (CPlace.mk 53 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 55 [(CPStep.cField (none) 0)])))))

def CAS_1513 : CStmt := (CStmt.mk 1513 (CStKind.ckStorageLive 54))

def CAS_1514 : CStmt := (CStmt.mk 1514 (CStKind.ckAssign (CPlace.mk 54 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 55 [(CPStep.cField (none) 1)])))))

def CAS_1515 : CStmt := (CStmt.mk 1515 (CStKind.ckStorageDead 55))

def CAS_1516 : CStmt := (CStmt.mk 1516 (CStKind.ckStorageLive 97))

def CAS_1517 : CStmt := (CStmt.mk 1517 (CStKind.ckAssign (CPlace.mk 97 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 53 [])))))

def CAS_1518 : CStmt := (CStmt.mk 1518 (CStKind.ckStorageLive 98))

def CAS_1519 : CStmt := (CStmt.mk 1519 (CStKind.ckStorageLive 99))

def CAS_1520 : CStmt := (CStmt.mk 1520 (CStKind.ckAssign (CPlace.mk 99 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 1)]) CRefKind.crMut)))

def CAS_1521 : CStmt := (CStmt.mk 1521 (CStKind.ckStorageLive 100))

def CAS_1522 : CStmt := (CStmt.mk 1522 (CStKind.ckAssign (CPlace.mk 100 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 30 [])))))

def CAS_1529 : CStmt := (CStmt.mk 1529 (CStKind.ckStorageDead 3))

def CAS_1530 : CStmt := (CStmt.mk 1530 (CStKind.ckStorageDead 2))

def CAS_1531 : CStmt := (CStmt.mk 1531 (CStKind.ckStorageDead 1))

def CAS_1532 : CStmt := (CStmt.mk 1532 CStKind.ckUnwindTerminate)

def CAB_103 : CBlock := (CBlock.mk 254 [CAS_1529, CAS_1530, CAS_1531, CAS_1532])

def CAS_1533 : CStmt := (CStmt.mk 1533 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_103))

def CAS_1540 : CStmt := (CStmt.mk 1540 (CStKind.ckStorageDead 3))

def CAS_1541 : CStmt := (CStmt.mk 1541 (CStKind.ckStorageDead 2))

def CAS_1542 : CStmt := (CStmt.mk 1542 (CStKind.ckStorageDead 1))

def CAS_1543 : CStmt := (CStmt.mk 1543 CStKind.ckUnwindResume)

def CAB_102 : CBlock := (CBlock.mk 256 [CAS_1533, CAS_1540, CAS_1541, CAS_1542, CAS_1543])

def CAS_1544 : CStmt := (CStmt.mk 1544 (CStKind.ckCall 37 [(COperand.coMove (CPlace.mk 99 [])), (COperand.coMove (CPlace.mk 100 []))] (CPlace.mk 98 []) CAB_102))

def CAS_1545 : CStmt := (CStmt.mk 1545 (CStKind.ckStorageDead 100))

def CAS_1546 : CStmt := (CStmt.mk 1546 (CStKind.ckStorageDead 99))

def CAS_1547 : CStmt := (CStmt.mk 1547 (CStKind.ckAssign (CPlace.mk 98 [CPStep.cDeref]) (CRValue.crUse (COperand.coMove (CPlace.mk 97 [])))))

def CAS_1548 : CStmt := (CStmt.mk 1548 (CStKind.ckStorageDead 97))

def CAS_1549 : CStmt := (CStmt.mk 1549 (CStKind.ckStorageDead 98))

def CAS_1550 : CStmt := (CStmt.mk 1550 (CStKind.ckStorageLive 101))

def CAS_1551 : CStmt := (CStmt.mk 1551 (CStKind.ckAssign (CPlace.mk 101 []) (CRValue.crRef (CPlace.mk 17 []) CRefKind.crMut)))

def CAS_1553 : CStmt := (CStmt.mk 1553 (CStKind.ckStorageLive 102))

def CAS_1554 : CStmt := (CStmt.mk 1554 (CStKind.ckAssign (CPlace.mk 102 []) (CRValue.crRef (CPlace.mk 101 [CPStep.cDeref, (CPStep.cField (some 1) 0)]) CRefKind.crMut)))

def CAS_1555 : CStmt := (CStmt.mk 1555 (CStKind.ckStorageLive 103))

def CAS_1556 : CStmt := (CStmt.mk 1556 (CStKind.ckStorageLive 104))

def CAS_1557 : CStmt := (CStmt.mk 1557 (CStKind.ckAssign (CPlace.mk 104 []) (CRValue.crRef (CPlace.mk 102 [CPStep.cDeref]) CRefKind.crTwoPhaseMut)))

def CAS_1558 : CStmt := (CStmt.mk 1558 (CStKind.ckStorageLive 105))

def CAS_1559 : CStmt := (CStmt.mk 1559 (CStKind.ckAssign (CPlace.mk 105 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 54 [])))))

def CAS_1566 : CStmt := (CStmt.mk 1566 (CStKind.ckStorageDead 3))

def CAS_1567 : CStmt := (CStmt.mk 1567 (CStKind.ckStorageDead 2))

def CAS_1568 : CStmt := (CStmt.mk 1568 (CStKind.ckStorageDead 1))

def CAS_1569 : CStmt := (CStmt.mk 1569 CStKind.ckUnwindTerminate)

def CAB_106 : CBlock := (CBlock.mk 258 [CAS_1566, CAS_1567, CAS_1568, CAS_1569])

def CAS_1570 : CStmt := (CStmt.mk 1570 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_106))

def CAS_1577 : CStmt := (CStmt.mk 1577 (CStKind.ckStorageDead 3))

def CAS_1578 : CStmt := (CStmt.mk 1578 (CStKind.ckStorageDead 2))

def CAS_1579 : CStmt := (CStmt.mk 1579 (CStKind.ckStorageDead 1))

def CAS_1580 : CStmt := (CStmt.mk 1580 CStKind.ckUnwindResume)

def CAB_105 : CBlock := (CBlock.mk 260 [CAS_1570, CAS_1577, CAS_1578, CAS_1579, CAS_1580])

end MirAlloc
