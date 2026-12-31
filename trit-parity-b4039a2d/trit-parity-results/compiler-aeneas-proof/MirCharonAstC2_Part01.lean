import MirCharonAstC1

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_363 : CStmt := (CStmt.mk 363 (CStKind.ckStorageDead 41))

def CAS_364 : CStmt := (CStmt.mk 364 (CStKind.ckStorageLive 42))

def CAS_365 : CStmt := (CStmt.mk 365 (CStKind.ckStorageLive 43))

def CAS_366 : CStmt := (CStmt.mk 366 (CStKind.ckAssign (CPlace.mk 43 []) (CRValue.crRef (CPlace.mk 30 []) CRefKind.crShared)))

def CAS_367 : CStmt := (CStmt.mk 367 (CStKind.ckAssign (CPlace.mk 42 []) (CRValue.crAggregate 13 false (none : Option Nat) [(COperand.coMove (CPlace.mk 43 []))])))

def CAS_368 : CStmt := (CStmt.mk 368 (CStKind.ckStorageDead 43))

def CAS_375 : CStmt := (CStmt.mk 375 (CStKind.ckStorageDead 3))

def CAS_376 : CStmt := (CStmt.mk 376 (CStKind.ckStorageDead 2))

def CAS_377 : CStmt := (CStmt.mk 377 (CStKind.ckStorageDead 1))

def CAS_378 : CStmt := (CStmt.mk 378 CStKind.ckUnwindTerminate)

def CAB_32 : CBlock := (CBlock.mk 69 [CAS_375, CAS_376, CAS_377, CAS_378])

def CAS_379 : CStmt := (CStmt.mk 379 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_32))

def CAS_386 : CStmt := (CStmt.mk 386 (CStKind.ckStorageDead 3))

def CAS_387 : CStmt := (CStmt.mk 387 (CStKind.ckStorageDead 2))

def CAS_388 : CStmt := (CStmt.mk 388 (CStKind.ckStorageDead 1))

def CAS_389 : CStmt := (CStmt.mk 389 CStKind.ckUnwindResume)

def CAB_31 : CBlock := (CBlock.mk 71 [CAS_379, CAS_386, CAS_387, CAS_388, CAS_389])

def CAS_390 : CStmt := (CStmt.mk 390 (CStKind.ckCall 35 [(COperand.coMove (CPlace.mk 40 [])), (COperand.coConst (CConstVal.cIntC 0)), (COperand.coMove (CPlace.mk 42 []))] (CPlace.mk 39 []) CAB_31))

def CAS_391 : CStmt := (CStmt.mk 391 (CStKind.ckStorageDead 42))

def CAS_392 : CStmt := (CStmt.mk 392 (CStKind.ckStorageDead 40))

def CAS_393 : CStmt := (CStmt.mk 393 CStKind.ckBorrowck)

def CAS_394 : CStmt := (CStmt.mk 394 (CStKind.ckStorageLive 44))

def CAS_395 : CStmt := (CStmt.mk 395 (CStKind.ckStorageLive 45))

def CAS_396 : CStmt := (CStmt.mk 396 (CStKind.ckStorageLive 46))

def CAS_397 : CStmt := (CStmt.mk 397 (CStKind.ckAssign (CPlace.mk 46 []) (CRValue.crRef (CPlace.mk 2 [CPStep.cDeref, (CPStep.cField (none) 2)]) CRefKind.crShared)))

def CAS_404 : CStmt := (CStmt.mk 404 (CStKind.ckStorageDead 3))

def CAS_405 : CStmt := (CStmt.mk 405 (CStKind.ckStorageDead 2))

def CAS_406 : CStmt := (CStmt.mk 406 (CStKind.ckStorageDead 1))

def CAS_407 : CStmt := (CStmt.mk 407 CStKind.ckUnwindTerminate)

def CAB_34 : CBlock := (CBlock.mk 73 [CAS_404, CAS_405, CAS_406, CAS_407])

def CAS_408 : CStmt := (CStmt.mk 408 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_34))

def CAS_415 : CStmt := (CStmt.mk 415 (CStKind.ckStorageDead 3))

def CAS_416 : CStmt := (CStmt.mk 416 (CStKind.ckStorageDead 2))

def CAS_417 : CStmt := (CStmt.mk 417 (CStKind.ckStorageDead 1))

def CAS_418 : CStmt := (CStmt.mk 418 CStKind.ckUnwindResume)

def CAB_33 : CBlock := (CBlock.mk 75 [CAS_408, CAS_415, CAS_416, CAS_417, CAS_418])

def CAS_419 : CStmt := (CStmt.mk 419 (CStKind.ckCall 33 [(COperand.coMove (CPlace.mk 46 []))] (CPlace.mk 45 []) CAB_33))

def CAS_420 : CStmt := (CStmt.mk 420 (CStKind.ckStorageDead 46))

def CAS_421 : CStmt := (CStmt.mk 421 (CStKind.ckStorageLive 47))

def CAS_422 : CStmt := (CStmt.mk 422 (CStKind.ckStorageLive 48))

def CAS_423 : CStmt := (CStmt.mk 423 (CStKind.ckAssign (CPlace.mk 48 []) (CRValue.crRef (CPlace.mk 30 []) CRefKind.crShared)))

def CAS_424 : CStmt := (CStmt.mk 424 (CStKind.ckAssign (CPlace.mk 47 []) (CRValue.crAggregate 14 false (none : Option Nat) [(COperand.coMove (CPlace.mk 48 []))])))

def CAS_425 : CStmt := (CStmt.mk 425 (CStKind.ckStorageDead 48))

def CAS_432 : CStmt := (CStmt.mk 432 (CStKind.ckStorageDead 3))

def CAS_433 : CStmt := (CStmt.mk 433 (CStKind.ckStorageDead 2))

def CAS_434 : CStmt := (CStmt.mk 434 (CStKind.ckStorageDead 1))

def CAS_435 : CStmt := (CStmt.mk 435 CStKind.ckUnwindTerminate)

def CAB_36 : CBlock := (CBlock.mk 77 [CAS_432, CAS_433, CAS_434, CAS_435])

def CAS_436 : CStmt := (CStmt.mk 436 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_36))

def CAS_443 : CStmt := (CStmt.mk 443 (CStKind.ckStorageDead 3))

def CAS_444 : CStmt := (CStmt.mk 444 (CStKind.ckStorageDead 2))

def CAS_445 : CStmt := (CStmt.mk 445 (CStKind.ckStorageDead 1))

def CAS_446 : CStmt := (CStmt.mk 446 CStKind.ckUnwindResume)

def CAB_35 : CBlock := (CBlock.mk 79 [CAS_436, CAS_443, CAS_444, CAS_445, CAS_446])

def CAS_447 : CStmt := (CStmt.mk 447 (CStKind.ckCall 35 [(COperand.coMove (CPlace.mk 45 [])), (COperand.coConst (CConstVal.cIntC 0)), (COperand.coMove (CPlace.mk 47 []))] (CPlace.mk 44 []) CAB_35))

def CAS_448 : CStmt := (CStmt.mk 448 (CStKind.ckStorageDead 47))

def CAS_449 : CStmt := (CStmt.mk 449 (CStKind.ckStorageDead 45))

def CAS_450 : CStmt := (CStmt.mk 450 CStKind.ckBorrowck)

def CAS_451 : CStmt := (CStmt.mk 451 (CStKind.ckStorageLive 49))

def CAS_452 : CStmt := (CStmt.mk 452 (CStKind.ckStorageLive 50))

end MirAlloc
