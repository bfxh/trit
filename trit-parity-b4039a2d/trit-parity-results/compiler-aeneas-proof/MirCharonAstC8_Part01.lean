import MirCharonAstC7

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1380 : CStmt := (CStmt.mk 1380 (CStKind.ckStorageLive 72))

def CAS_1381 : CStmt := (CStmt.mk 1381 (CStKind.ckAssign (CPlace.mk 72 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 31 [])))))

def CAS_1382 : CStmt := (CStmt.mk 1382 (CStKind.ckAssign (CPlace.mk 71 []) (CRValue.crNot (COperand.coMove (CPlace.mk 72 [])))))

def CAS_1383 : CStmt := (CStmt.mk 1383 (CStKind.ckStorageDead 72))

def CAS_1384 : CStmt := (CStmt.mk 1384 (CStKind.ckStorageLive 73))

def CAS_1385 : CStmt := (CStmt.mk 1385 (CStKind.ckStorageLive 74))

def CAS_1386 : CStmt := (CStmt.mk 1386 (CStKind.ckAssign (CPlace.mk 74 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 39 [])))))

def CAS_1387 : CStmt := (CStmt.mk 1387 (CStKind.ckAssign (CPlace.mk 73 []) (CRValue.crNot (COperand.coMove (CPlace.mk 74 [])))))

def CAS_1388 : CStmt := (CStmt.mk 1388 (CStKind.ckStorageDead 74))

def CAS_1389 : CStmt := (CStmt.mk 1389 (CStKind.ckAssign (CPlace.mk 70 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 71 [])) (COperand.coMove (CPlace.mk 73 [])))))

def CAS_1390 : CStmt := (CStmt.mk 1390 (CStKind.ckStorageDead 73))

def CAS_1391 : CStmt := (CStmt.mk 1391 (CStKind.ckStorageDead 71))

def CAS_1392 : CStmt := (CStmt.mk 1392 CStKind.ckBorrowck)

def CAS_1393 : CStmt := (CStmt.mk 1393 (CStKind.ckStorageLive 75))

def CAS_1394 : CStmt := (CStmt.mk 1394 (CStKind.ckStorageLive 76))

def CAS_1395 : CStmt := (CStmt.mk 1395 (CStKind.ckStorageLive 77))

def CAS_1396 : CStmt := (CStmt.mk 1396 (CStKind.ckAssign (CPlace.mk 77 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 35 [])))))

def CAS_1397 : CStmt := (CStmt.mk 1397 (CStKind.ckAssign (CPlace.mk 76 []) (CRValue.crNot (COperand.coMove (CPlace.mk 77 [])))))

def CAS_1398 : CStmt := (CStmt.mk 1398 (CStKind.ckStorageDead 77))

def CAS_1399 : CStmt := (CStmt.mk 1399 (CStKind.ckStorageLive 78))

def CAS_1400 : CStmt := (CStmt.mk 1400 (CStKind.ckStorageLive 79))

def CAS_1401 : CStmt := (CStmt.mk 1401 (CStKind.ckAssign (CPlace.mk 79 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 44 [])))))

def CAS_1402 : CStmt := (CStmt.mk 1402 (CStKind.ckAssign (CPlace.mk 78 []) (CRValue.crNot (COperand.coMove (CPlace.mk 79 [])))))

def CAS_1403 : CStmt := (CStmt.mk 1403 (CStKind.ckStorageDead 79))

def CAS_1404 : CStmt := (CStmt.mk 1404 (CStKind.ckAssign (CPlace.mk 75 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 76 [])) (COperand.coMove (CPlace.mk 78 [])))))

def CAS_1405 : CStmt := (CStmt.mk 1405 (CStKind.ckStorageDead 78))

def CAS_1406 : CStmt := (CStmt.mk 1406 (CStKind.ckStorageDead 76))

def CAS_1407 : CStmt := (CStmt.mk 1407 CStKind.ckBorrowck)

def CAS_1408 : CStmt := (CStmt.mk 1408 (CStKind.ckStorageLive 80))

def CAS_1409 : CStmt := (CStmt.mk 1409 (CStKind.ckStorageLive 81))

def CAS_1410 : CStmt := (CStmt.mk 1410 (CStKind.ckStorageLive 82))

def CAS_1411 : CStmt := (CStmt.mk 1411 (CStKind.ckAssign (CPlace.mk 82 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 31 [])))))

def CAS_1412 : CStmt := (CStmt.mk 1412 (CStKind.ckStorageLive 83))

def CAS_1413 : CStmt := (CStmt.mk 1413 (CStKind.ckAssign (CPlace.mk 83 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 35 [])))))

def CAS_1414 : CStmt := (CStmt.mk 1414 (CStKind.ckAssign (CPlace.mk 81 []) (CRValue.crBinary CBOp.cbBitOr (COperand.coMove (CPlace.mk 82 [])) (COperand.coMove (CPlace.mk 83 [])))))

def CAS_1415 : CStmt := (CStmt.mk 1415 (CStKind.ckStorageDead 83))

def CAS_1416 : CStmt := (CStmt.mk 1416 (CStKind.ckStorageDead 82))

def CAS_1417 : CStmt := (CStmt.mk 1417 (CStKind.ckStorageLive 84))

def CAS_1418 : CStmt := (CStmt.mk 1418 (CStKind.ckAssign (CPlace.mk 84 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 49 [])))))

def CAS_1419 : CStmt := (CStmt.mk 1419 (CStKind.ckAssign (CPlace.mk 80 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 81 [])) (COperand.coMove (CPlace.mk 84 [])))))

def CAS_1420 : CStmt := (CStmt.mk 1420 (CStKind.ckStorageDead 84))

def CAS_1421 : CStmt := (CStmt.mk 1421 (CStKind.ckStorageDead 81))

def CAS_1422 : CStmt := (CStmt.mk 1422 CStKind.ckBorrowck)

def CAS_1423 : CStmt := (CStmt.mk 1423 (CStKind.ckStorageLive 85))

def CAS_1424 : CStmt := (CStmt.mk 1424 (CStKind.ckStorageLive 86))

def CAS_1425 : CStmt := (CStmt.mk 1425 (CStKind.ckStorageLive 87))

def CAS_1426 : CStmt := (CStmt.mk 1426 (CStKind.ckAssign (CPlace.mk 87 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 70 [])))))

def CAS_1427 : CStmt := (CStmt.mk 1427 (CStKind.ckStorageLive 88))

def CAS_1428 : CStmt := (CStmt.mk 1428 (CStKind.ckAssign (CPlace.mk 88 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 75 [])))))

def CAS_1429 : CStmt := (CStmt.mk 1429 (CStKind.ckAssign (CPlace.mk 86 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 87 [])) (COperand.coMove (CPlace.mk 88 [])))))

def CAS_1430 : CStmt := (CStmt.mk 1430 (CStKind.ckStorageDead 88))

def CAS_1431 : CStmt := (CStmt.mk 1431 (CStKind.ckStorageDead 87))

def CAS_1432 : CStmt := (CStmt.mk 1432 (CStKind.ckStorageLive 89))

def CAS_1433 : CStmt := (CStmt.mk 1433 (CStKind.ckAssign (CPlace.mk 89 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 49 [])))))

def CAS_1434 : CStmt := (CStmt.mk 1434 (CStKind.ckAssign (CPlace.mk 85 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 86 [])) (COperand.coMove (CPlace.mk 89 [])))))

def CAS_1435 : CStmt := (CStmt.mk 1435 (CStKind.ckStorageDead 89))

def CAS_1436 : CStmt := (CStmt.mk 1436 (CStKind.ckStorageDead 86))

def CAS_1437 : CStmt := (CStmt.mk 1437 CStKind.ckBorrowck)

def CAS_1438 : CStmt := (CStmt.mk 1438 (CStKind.ckStorageLive 90))

def CAS_1439 : CStmt := (CStmt.mk 1439 (CStKind.ckAssign (CPlace.mk 90 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 80 [])))))

end MirAlloc
