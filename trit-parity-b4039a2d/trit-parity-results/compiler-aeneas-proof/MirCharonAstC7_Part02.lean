import MirCharonAstC6
import MirCharonAstC7_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1289 : CStmt := (CStmt.mk 1289 (CStKind.ckAssign (CPlace.mk 46 []) (CRValue.crRef (CPlace.mk 2 [CPStep.cDeref, (CPStep.cField (none) 2)]) CRefKind.crShared)))

def CAS_1296 : CStmt := (CStmt.mk 1296 (CStKind.ckStorageDead 3))

def CAS_1297 : CStmt := (CStmt.mk 1297 (CStKind.ckStorageDead 2))

def CAS_1298 : CStmt := (CStmt.mk 1298 (CStKind.ckStorageDead 1))

def CAS_1299 : CStmt := (CStmt.mk 1299 CStKind.ckUnwindTerminate)

def CAB_95 : CBlock := (CBlock.mk 236 [CAS_1296, CAS_1297, CAS_1298, CAS_1299])

def CAS_1300 : CStmt := (CStmt.mk 1300 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_95))

def CAS_1307 : CStmt := (CStmt.mk 1307 (CStKind.ckStorageDead 3))

def CAS_1308 : CStmt := (CStmt.mk 1308 (CStKind.ckStorageDead 2))

def CAS_1309 : CStmt := (CStmt.mk 1309 (CStKind.ckStorageDead 1))

def CAS_1310 : CStmt := (CStmt.mk 1310 CStKind.ckUnwindResume)

def CAB_94 : CBlock := (CBlock.mk 238 [CAS_1300, CAS_1307, CAS_1308, CAS_1309, CAS_1310])

def CAS_1311 : CStmt := (CStmt.mk 1311 (CStKind.ckCall 33 [(COperand.coMove (CPlace.mk 46 []))] (CPlace.mk 45 []) CAB_94))

def CAS_1312 : CStmt := (CStmt.mk 1312 (CStKind.ckStorageDead 46))

def CAS_1313 : CStmt := (CStmt.mk 1313 (CStKind.ckStorageLive 47))

def CAS_1314 : CStmt := (CStmt.mk 1314 (CStKind.ckStorageLive 48))

def CAS_1315 : CStmt := (CStmt.mk 1315 (CStKind.ckAssign (CPlace.mk 48 []) (CRValue.crRef (CPlace.mk 30 []) CRefKind.crShared)))

def CAS_1316 : CStmt := (CStmt.mk 1316 (CStKind.ckAssign (CPlace.mk 47 []) (CRValue.crAggregate 16 false (none : Option Nat) [(COperand.coMove (CPlace.mk 48 []))])))

def CAS_1317 : CStmt := (CStmt.mk 1317 (CStKind.ckStorageDead 48))

def CAS_1324 : CStmt := (CStmt.mk 1324 (CStKind.ckStorageDead 3))

def CAS_1325 : CStmt := (CStmt.mk 1325 (CStKind.ckStorageDead 2))

def CAS_1326 : CStmt := (CStmt.mk 1326 (CStKind.ckStorageDead 1))

def CAS_1327 : CStmt := (CStmt.mk 1327 CStKind.ckUnwindTerminate)

def CAB_97 : CBlock := (CBlock.mk 240 [CAS_1324, CAS_1325, CAS_1326, CAS_1327])

def CAS_1328 : CStmt := (CStmt.mk 1328 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_97))

def CAS_1335 : CStmt := (CStmt.mk 1335 (CStKind.ckStorageDead 3))

def CAS_1336 : CStmt := (CStmt.mk 1336 (CStKind.ckStorageDead 2))

def CAS_1337 : CStmt := (CStmt.mk 1337 (CStKind.ckStorageDead 1))

def CAS_1338 : CStmt := (CStmt.mk 1338 CStKind.ckUnwindResume)

def CAB_96 : CBlock := (CBlock.mk 242 [CAS_1328, CAS_1335, CAS_1336, CAS_1337, CAS_1338])

def CAS_1339 : CStmt := (CStmt.mk 1339 (CStKind.ckCall 35 [(COperand.coMove (CPlace.mk 45 [])), (COperand.coConst (CConstVal.cIntC 0)), (COperand.coMove (CPlace.mk 47 []))] (CPlace.mk 44 []) CAB_96))

def CAS_1340 : CStmt := (CStmt.mk 1340 (CStKind.ckStorageDead 47))

def CAS_1341 : CStmt := (CStmt.mk 1341 (CStKind.ckStorageDead 45))

def CAS_1342 : CStmt := (CStmt.mk 1342 CStKind.ckBorrowck)

def CAS_1343 : CStmt := (CStmt.mk 1343 (CStKind.ckStorageLive 49))

def CAS_1344 : CStmt := (CStmt.mk 1344 (CStKind.ckStorageLive 50))

def CAS_1345 : CStmt := (CStmt.mk 1345 (CStKind.ckAssign (CPlace.mk 50 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 30 [])))))

def CAS_1346 : CStmt := (CStmt.mk 1346 (CStKind.ckStorageLive 51))

def CAS_1347 : CStmt := (CStmt.mk 1347 (CStKind.ckAssign (CPlace.mk 51 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 0)])))))

def CAS_1348 : CStmt := (CStmt.mk 1348 (CStKind.ckStorageLive 52))

def CAS_1349 : CStmt := (CStmt.mk 1349 (CStKind.ckAssign (CPlace.mk 52 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 11 [])))))

def CAS_1356 : CStmt := (CStmt.mk 1356 (CStKind.ckStorageDead 3))

def CAS_1357 : CStmt := (CStmt.mk 1357 (CStKind.ckStorageDead 2))

def CAS_1358 : CStmt := (CStmt.mk 1358 (CStKind.ckStorageDead 1))

def CAS_1359 : CStmt := (CStmt.mk 1359 CStKind.ckUnwindTerminate)

def CAB_99 : CBlock := (CBlock.mk 244 [CAS_1356, CAS_1357, CAS_1358, CAS_1359])

def CAS_1360 : CStmt := (CStmt.mk 1360 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_99))

def CAS_1367 : CStmt := (CStmt.mk 1367 (CStKind.ckStorageDead 3))

def CAS_1368 : CStmt := (CStmt.mk 1368 (CStKind.ckStorageDead 2))

def CAS_1369 : CStmt := (CStmt.mk 1369 (CStKind.ckStorageDead 1))

def CAS_1370 : CStmt := (CStmt.mk 1370 CStKind.ckUnwindResume)

def CAB_98 : CBlock := (CBlock.mk 246 [CAS_1360, CAS_1367, CAS_1368, CAS_1369, CAS_1370])

def CAS_1371 : CStmt := (CStmt.mk 1371 (CStKind.ckCall 36 [(COperand.coMove (CPlace.mk 50 [])), (COperand.coMove (CPlace.mk 51 [])), (COperand.coMove (CPlace.mk 52 []))] (CPlace.mk 49 []) CAB_98))

def CAS_1372 : CStmt := (CStmt.mk 1372 (CStKind.ckStorageDead 52))

def CAS_1373 : CStmt := (CStmt.mk 1373 (CStKind.ckStorageDead 51))

def CAS_1374 : CStmt := (CStmt.mk 1374 (CStKind.ckStorageDead 50))

def CAS_1375 : CStmt := (CStmt.mk 1375 CStKind.ckBorrowck)

def CAS_1376 : CStmt := (CStmt.mk 1376 (CStKind.ckStorageLive 55))

def CAS_1378 : CStmt := (CStmt.mk 1378 (CStKind.ckStorageLive 70))

def CAS_1379 : CStmt := (CStmt.mk 1379 (CStKind.ckStorageLive 71))

end MirAlloc
