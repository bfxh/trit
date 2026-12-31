import MirCharonAstC7
import MirCharonAstC8_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1440 : CStmt := (CStmt.mk 1440 (CStKind.ckStorageLive 91))

def CAS_1441 : CStmt := (CStmt.mk 1441 (CStKind.ckStorageLive 92))

def CAS_1442 : CStmt := (CStmt.mk 1442 (CStKind.ckStorageLive 93))

def CAS_1443 : CStmt := (CStmt.mk 1443 (CStKind.ckStorageLive 94))

def CAS_1444 : CStmt := (CStmt.mk 1444 (CStKind.ckAssign (CPlace.mk 94 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 80 [])))))

def CAS_1445 : CStmt := (CStmt.mk 1445 (CStKind.ckStorageLive 95))

def CAS_1446 : CStmt := (CStmt.mk 1446 (CStKind.ckAssign (CPlace.mk 95 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 85 [])))))

def CAS_1447 : CStmt := (CStmt.mk 1447 (CStKind.ckAssign (CPlace.mk 93 []) (CRValue.crBinary CBOp.cbBitOr (COperand.coMove (CPlace.mk 94 [])) (COperand.coMove (CPlace.mk 95 [])))))

def CAS_1448 : CStmt := (CStmt.mk 1448 (CStKind.ckStorageDead 95))

def CAS_1449 : CStmt := (CStmt.mk 1449 (CStKind.ckStorageDead 94))

def CAS_1450 : CStmt := (CStmt.mk 1450 (CStKind.ckAssign (CPlace.mk 92 []) (CRValue.crNot (COperand.coMove (CPlace.mk 93 [])))))

def CAS_1451 : CStmt := (CStmt.mk 1451 (CStKind.ckStorageDead 93))

def CAS_1452 : CStmt := (CStmt.mk 1452 (CStKind.ckStorageLive 96))

def CAS_1453 : CStmt := (CStmt.mk 1453 (CStKind.ckAssign (CPlace.mk 96 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 49 [])))))

def CAS_1454 : CStmt := (CStmt.mk 1454 (CStKind.ckAssign (CPlace.mk 91 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 92 [])) (COperand.coMove (CPlace.mk 96 [])))))

def CAS_1455 : CStmt := (CStmt.mk 1455 (CStKind.ckStorageDead 96))

def CAS_1456 : CStmt := (CStmt.mk 1456 (CStKind.ckStorageDead 92))

def CAS_1457 : CStmt := (CStmt.mk 1457 (CStKind.ckAssign (CPlace.mk 55 []) (CRValue.crAggregate 0 true (none : Option Nat) [(COperand.coMove (CPlace.mk 90 [])), (COperand.coMove (CPlace.mk 91 []))])))

def CAS_1458 : CStmt := (CStmt.mk 1458 (CStKind.ckStorageDead 91))

def CAS_1459 : CStmt := (CStmt.mk 1459 (CStKind.ckStorageDead 90))

def CAS_1460 : CStmt := (CStmt.mk 1460 (CStKind.ckStorageDead 85))

def CAS_1461 : CStmt := (CStmt.mk 1461 (CStKind.ckStorageDead 80))

def CAS_1462 : CStmt := (CStmt.mk 1462 (CStKind.ckStorageDead 75))

def CAS_1463 : CStmt := (CStmt.mk 1463 (CStKind.ckStorageDead 70))

def CAB_100 : CBlock := (CBlock.mk 248 [CAS_1378, CAS_1379, CAS_1380, CAS_1381, CAS_1382, CAS_1383, CAS_1384, CAS_1385, CAS_1386, CAS_1387, CAS_1388, CAS_1389, CAS_1390, CAS_1391, CAS_1392, CAS_1393, CAS_1394, CAS_1395, CAS_1396, CAS_1397, CAS_1398, CAS_1399, CAS_1400, CAS_1401, CAS_1402, CAS_1403, CAS_1404, CAS_1405, CAS_1406, CAS_1407, CAS_1408, CAS_1409, CAS_1410, CAS_1411, CAS_1412, CAS_1413, CAS_1414, CAS_1415, CAS_1416, CAS_1417, CAS_1418, CAS_1419, CAS_1420, CAS_1421, CAS_1422, CAS_1423, CAS_1424, CAS_1425, CAS_1426, CAS_1427, CAS_1428, CAS_1429, CAS_1430, CAS_1431, CAS_1432, CAS_1433, CAS_1434, CAS_1435, CAS_1436, CAS_1437, CAS_1438, CAS_1439, CAS_1440, CAS_1441, CAS_1442, CAS_1443, CAS_1444, CAS_1445, CAS_1446, CAS_1447, CAS_1448, CAS_1449, CAS_1450, CAS_1451, CAS_1452, CAS_1453, CAS_1454, CAS_1455, CAS_1456, CAS_1457, CAS_1458, CAS_1459, CAS_1460, CAS_1461, CAS_1462, CAS_1463])

def CAS_1465 : CStmt := (CStmt.mk 1465 (CStKind.ckStorageLive 56))

def CAS_1466 : CStmt := (CStmt.mk 1466 (CStKind.ckStorageLive 57))

def CAS_1467 : CStmt := (CStmt.mk 1467 (CStKind.ckStorageLive 58))

def CAS_1468 : CStmt := (CStmt.mk 1468 (CStKind.ckAssign (CPlace.mk 58 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 39 [])))))

def CAS_1469 : CStmt := (CStmt.mk 1469 (CStKind.ckStorageLive 59))

def CAS_1470 : CStmt := (CStmt.mk 1470 (CStKind.ckAssign (CPlace.mk 59 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 44 [])))))

def CAS_1471 : CStmt := (CStmt.mk 1471 (CStKind.ckAssign (CPlace.mk 57 []) (CRValue.crBinary CBOp.cbBitOr (COperand.coMove (CPlace.mk 58 [])) (COperand.coMove (CPlace.mk 59 [])))))

def CAS_1472 : CStmt := (CStmt.mk 1472 (CStKind.ckStorageDead 59))

def CAS_1473 : CStmt := (CStmt.mk 1473 (CStKind.ckStorageDead 58))

def CAS_1474 : CStmt := (CStmt.mk 1474 (CStKind.ckStorageLive 60))

def CAS_1475 : CStmt := (CStmt.mk 1475 (CStKind.ckAssign (CPlace.mk 60 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 49 [])))))

def CAS_1476 : CStmt := (CStmt.mk 1476 (CStKind.ckAssign (CPlace.mk 56 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 57 [])) (COperand.coMove (CPlace.mk 60 [])))))

def CAS_1477 : CStmt := (CStmt.mk 1477 (CStKind.ckStorageDead 60))

def CAS_1478 : CStmt := (CStmt.mk 1478 (CStKind.ckStorageDead 57))

def CAS_1479 : CStmt := (CStmt.mk 1479 CStKind.ckBorrowck)

def CAS_1480 : CStmt := (CStmt.mk 1480 (CStKind.ckStorageLive 61))

def CAS_1481 : CStmt := (CStmt.mk 1481 (CStKind.ckStorageLive 62))

def CAS_1482 : CStmt := (CStmt.mk 1482 (CStKind.ckStorageLive 63))

def CAS_1483 : CStmt := (CStmt.mk 1483 (CStKind.ckStorageLive 64))

def CAS_1484 : CStmt := (CStmt.mk 1484 (CStKind.ckAssign (CPlace.mk 64 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 31 [])))))

def CAS_1485 : CStmt := (CStmt.mk 1485 (CStKind.ckStorageLive 65))

def CAS_1486 : CStmt := (CStmt.mk 1486 (CStKind.ckAssign (CPlace.mk 65 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 35 [])))))

def CAS_1487 : CStmt := (CStmt.mk 1487 (CStKind.ckAssign (CPlace.mk 63 []) (CRValue.crBinary CBOp.cbBitOr (COperand.coMove (CPlace.mk 64 [])) (COperand.coMove (CPlace.mk 65 [])))))

def CAS_1488 : CStmt := (CStmt.mk 1488 (CStKind.ckStorageDead 65))

def CAS_1489 : CStmt := (CStmt.mk 1489 (CStKind.ckStorageDead 64))

def CAS_1490 : CStmt := (CStmt.mk 1490 (CStKind.ckStorageLive 66))

def CAS_1491 : CStmt := (CStmt.mk 1491 (CStKind.ckStorageLive 67))

def CAS_1492 : CStmt := (CStmt.mk 1492 (CStKind.ckAssign (CPlace.mk 67 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 56 [])))))

def CAS_1493 : CStmt := (CStmt.mk 1493 (CStKind.ckAssign (CPlace.mk 66 []) (CRValue.crNot (COperand.coMove (CPlace.mk 67 [])))))

def CAS_1494 : CStmt := (CStmt.mk 1494 (CStKind.ckStorageDead 67))

def CAS_1495 : CStmt := (CStmt.mk 1495 (CStKind.ckAssign (CPlace.mk 62 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 63 [])) (COperand.coMove (CPlace.mk 66 [])))))

def CAS_1496 : CStmt := (CStmt.mk 1496 (CStKind.ckStorageDead 66))

def CAS_1497 : CStmt := (CStmt.mk 1497 (CStKind.ckStorageDead 63))

def CAS_1498 : CStmt := (CStmt.mk 1498 (CStKind.ckStorageLive 68))

def CAS_1499 : CStmt := (CStmt.mk 1499 (CStKind.ckAssign (CPlace.mk 68 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 49 [])))))

end MirAlloc
