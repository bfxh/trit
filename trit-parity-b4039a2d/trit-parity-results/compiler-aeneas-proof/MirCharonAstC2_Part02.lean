import MirCharonAstC1
import MirCharonAstC2_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_453 : CStmt := (CStmt.mk 453 (CStKind.ckAssign (CPlace.mk 50 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 30 [])))))

def CAS_454 : CStmt := (CStmt.mk 454 (CStKind.ckStorageLive 51))

def CAS_455 : CStmt := (CStmt.mk 455 (CStKind.ckAssign (CPlace.mk 51 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 0)])))))

def CAS_456 : CStmt := (CStmt.mk 456 (CStKind.ckStorageLive 52))

def CAS_457 : CStmt := (CStmt.mk 457 (CStKind.ckAssign (CPlace.mk 52 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 11 [])))))

def CAS_464 : CStmt := (CStmt.mk 464 (CStKind.ckStorageDead 3))

def CAS_465 : CStmt := (CStmt.mk 465 (CStKind.ckStorageDead 2))

def CAS_466 : CStmt := (CStmt.mk 466 (CStKind.ckStorageDead 1))

def CAS_467 : CStmt := (CStmt.mk 467 CStKind.ckUnwindTerminate)

def CAB_38 : CBlock := (CBlock.mk 81 [CAS_464, CAS_465, CAS_466, CAS_467])

def CAS_468 : CStmt := (CStmt.mk 468 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_38))

def CAS_475 : CStmt := (CStmt.mk 475 (CStKind.ckStorageDead 3))

def CAS_476 : CStmt := (CStmt.mk 476 (CStKind.ckStorageDead 2))

def CAS_477 : CStmt := (CStmt.mk 477 (CStKind.ckStorageDead 1))

def CAS_478 : CStmt := (CStmt.mk 478 CStKind.ckUnwindResume)

def CAB_37 : CBlock := (CBlock.mk 83 [CAS_468, CAS_475, CAS_476, CAS_477, CAS_478])

def CAS_479 : CStmt := (CStmt.mk 479 (CStKind.ckCall 36 [(COperand.coMove (CPlace.mk 50 [])), (COperand.coMove (CPlace.mk 51 [])), (COperand.coMove (CPlace.mk 52 []))] (CPlace.mk 49 []) CAB_37))

def CAS_480 : CStmt := (CStmt.mk 480 (CStKind.ckStorageDead 52))

def CAS_481 : CStmt := (CStmt.mk 481 (CStKind.ckStorageDead 51))

def CAS_482 : CStmt := (CStmt.mk 482 (CStKind.ckStorageDead 50))

def CAS_483 : CStmt := (CStmt.mk 483 CStKind.ckBorrowck)

def CAS_484 : CStmt := (CStmt.mk 484 (CStKind.ckStorageLive 55))

def CAS_486 : CStmt := (CStmt.mk 486 (CStKind.ckStorageLive 70))

def CAS_487 : CStmt := (CStmt.mk 487 (CStKind.ckStorageLive 71))

def CAS_488 : CStmt := (CStmt.mk 488 (CStKind.ckStorageLive 72))

def CAS_489 : CStmt := (CStmt.mk 489 (CStKind.ckAssign (CPlace.mk 72 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 31 [])))))

def CAS_490 : CStmt := (CStmt.mk 490 (CStKind.ckAssign (CPlace.mk 71 []) (CRValue.crNot (COperand.coMove (CPlace.mk 72 [])))))

def CAS_491 : CStmt := (CStmt.mk 491 (CStKind.ckStorageDead 72))

def CAS_492 : CStmt := (CStmt.mk 492 (CStKind.ckStorageLive 73))

def CAS_493 : CStmt := (CStmt.mk 493 (CStKind.ckStorageLive 74))

def CAS_494 : CStmt := (CStmt.mk 494 (CStKind.ckAssign (CPlace.mk 74 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 39 [])))))

def CAS_495 : CStmt := (CStmt.mk 495 (CStKind.ckAssign (CPlace.mk 73 []) (CRValue.crNot (COperand.coMove (CPlace.mk 74 [])))))

def CAS_496 : CStmt := (CStmt.mk 496 (CStKind.ckStorageDead 74))

def CAS_497 : CStmt := (CStmt.mk 497 (CStKind.ckAssign (CPlace.mk 70 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 71 [])) (COperand.coMove (CPlace.mk 73 [])))))

def CAS_498 : CStmt := (CStmt.mk 498 (CStKind.ckStorageDead 73))

def CAS_499 : CStmt := (CStmt.mk 499 (CStKind.ckStorageDead 71))

def CAS_500 : CStmt := (CStmt.mk 500 CStKind.ckBorrowck)

def CAS_501 : CStmt := (CStmt.mk 501 (CStKind.ckStorageLive 75))

def CAS_502 : CStmt := (CStmt.mk 502 (CStKind.ckStorageLive 76))

def CAS_503 : CStmt := (CStmt.mk 503 (CStKind.ckStorageLive 77))

def CAS_504 : CStmt := (CStmt.mk 504 (CStKind.ckAssign (CPlace.mk 77 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 35 [])))))

def CAS_505 : CStmt := (CStmt.mk 505 (CStKind.ckAssign (CPlace.mk 76 []) (CRValue.crNot (COperand.coMove (CPlace.mk 77 [])))))

def CAS_506 : CStmt := (CStmt.mk 506 (CStKind.ckStorageDead 77))

def CAS_507 : CStmt := (CStmt.mk 507 (CStKind.ckStorageLive 78))

def CAS_508 : CStmt := (CStmt.mk 508 (CStKind.ckStorageLive 79))

def CAS_509 : CStmt := (CStmt.mk 509 (CStKind.ckAssign (CPlace.mk 79 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 44 [])))))

def CAS_510 : CStmt := (CStmt.mk 510 (CStKind.ckAssign (CPlace.mk 78 []) (CRValue.crNot (COperand.coMove (CPlace.mk 79 [])))))

def CAS_511 : CStmt := (CStmt.mk 511 (CStKind.ckStorageDead 79))

def CAS_512 : CStmt := (CStmt.mk 512 (CStKind.ckAssign (CPlace.mk 75 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 76 [])) (COperand.coMove (CPlace.mk 78 [])))))

def CAS_513 : CStmt := (CStmt.mk 513 (CStKind.ckStorageDead 78))

def CAS_514 : CStmt := (CStmt.mk 514 (CStKind.ckStorageDead 76))

def CAS_515 : CStmt := (CStmt.mk 515 CStKind.ckBorrowck)

def CAS_516 : CStmt := (CStmt.mk 516 (CStKind.ckStorageLive 80))

def CAS_517 : CStmt := (CStmt.mk 517 (CStKind.ckStorageLive 81))

def CAS_518 : CStmt := (CStmt.mk 518 (CStKind.ckStorageLive 82))

def CAS_519 : CStmt := (CStmt.mk 519 (CStKind.ckAssign (CPlace.mk 82 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 31 [])))))

def CAS_520 : CStmt := (CStmt.mk 520 (CStKind.ckStorageLive 83))

def CAS_521 : CStmt := (CStmt.mk 521 (CStKind.ckAssign (CPlace.mk 83 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 35 [])))))

def CAS_522 : CStmt := (CStmt.mk 522 (CStKind.ckAssign (CPlace.mk 81 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 82 [])) (COperand.coMove (CPlace.mk 83 [])))))

def CAS_523 : CStmt := (CStmt.mk 523 (CStKind.ckStorageDead 83))

end MirAlloc
