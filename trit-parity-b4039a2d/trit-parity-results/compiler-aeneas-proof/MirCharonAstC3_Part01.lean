import MirCharonAstC2

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_524 : CStmt := (CStmt.mk 524 (CStKind.ckStorageDead 82))

def CAS_525 : CStmt := (CStmt.mk 525 (CStKind.ckStorageLive 84))

def CAS_526 : CStmt := (CStmt.mk 526 (CStKind.ckAssign (CPlace.mk 84 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 49 [])))))

def CAS_527 : CStmt := (CStmt.mk 527 (CStKind.ckAssign (CPlace.mk 80 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 81 [])) (COperand.coMove (CPlace.mk 84 [])))))

def CAS_528 : CStmt := (CStmt.mk 528 (CStKind.ckStorageDead 84))

def CAS_529 : CStmt := (CStmt.mk 529 (CStKind.ckStorageDead 81))

def CAS_530 : CStmt := (CStmt.mk 530 CStKind.ckBorrowck)

def CAS_531 : CStmt := (CStmt.mk 531 (CStKind.ckStorageLive 85))

def CAS_532 : CStmt := (CStmt.mk 532 (CStKind.ckStorageLive 86))

def CAS_533 : CStmt := (CStmt.mk 533 (CStKind.ckStorageLive 87))

def CAS_534 : CStmt := (CStmt.mk 534 (CStKind.ckAssign (CPlace.mk 87 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 70 [])))))

def CAS_535 : CStmt := (CStmt.mk 535 (CStKind.ckStorageLive 88))

def CAS_536 : CStmt := (CStmt.mk 536 (CStKind.ckAssign (CPlace.mk 88 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 75 [])))))

def CAS_537 : CStmt := (CStmt.mk 537 (CStKind.ckAssign (CPlace.mk 86 []) (CRValue.crBinary CBOp.cbBitOr (COperand.coMove (CPlace.mk 87 [])) (COperand.coMove (CPlace.mk 88 [])))))

def CAS_538 : CStmt := (CStmt.mk 538 (CStKind.ckStorageDead 88))

def CAS_539 : CStmt := (CStmt.mk 539 (CStKind.ckStorageDead 87))

def CAS_540 : CStmt := (CStmt.mk 540 (CStKind.ckStorageLive 89))

def CAS_541 : CStmt := (CStmt.mk 541 (CStKind.ckAssign (CPlace.mk 89 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 49 [])))))

def CAS_542 : CStmt := (CStmt.mk 542 (CStKind.ckAssign (CPlace.mk 85 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 86 [])) (COperand.coMove (CPlace.mk 89 [])))))

def CAS_543 : CStmt := (CStmt.mk 543 (CStKind.ckStorageDead 89))

def CAS_544 : CStmt := (CStmt.mk 544 (CStKind.ckStorageDead 86))

def CAS_545 : CStmt := (CStmt.mk 545 CStKind.ckBorrowck)

def CAS_546 : CStmt := (CStmt.mk 546 (CStKind.ckStorageLive 90))

def CAS_547 : CStmt := (CStmt.mk 547 (CStKind.ckAssign (CPlace.mk 90 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 80 [])))))

def CAS_548 : CStmt := (CStmt.mk 548 (CStKind.ckStorageLive 91))

def CAS_549 : CStmt := (CStmt.mk 549 (CStKind.ckStorageLive 92))

def CAS_550 : CStmt := (CStmt.mk 550 (CStKind.ckStorageLive 93))

def CAS_551 : CStmt := (CStmt.mk 551 (CStKind.ckStorageLive 94))

def CAS_552 : CStmt := (CStmt.mk 552 (CStKind.ckAssign (CPlace.mk 94 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 80 [])))))

def CAS_553 : CStmt := (CStmt.mk 553 (CStKind.ckStorageLive 95))

def CAS_554 : CStmt := (CStmt.mk 554 (CStKind.ckAssign (CPlace.mk 95 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 85 [])))))

def CAS_555 : CStmt := (CStmt.mk 555 (CStKind.ckAssign (CPlace.mk 93 []) (CRValue.crBinary CBOp.cbBitOr (COperand.coMove (CPlace.mk 94 [])) (COperand.coMove (CPlace.mk 95 [])))))

def CAS_556 : CStmt := (CStmt.mk 556 (CStKind.ckStorageDead 95))

def CAS_557 : CStmt := (CStmt.mk 557 (CStKind.ckStorageDead 94))

def CAS_558 : CStmt := (CStmt.mk 558 (CStKind.ckAssign (CPlace.mk 92 []) (CRValue.crNot (COperand.coMove (CPlace.mk 93 [])))))

def CAS_559 : CStmt := (CStmt.mk 559 (CStKind.ckStorageDead 93))

def CAS_560 : CStmt := (CStmt.mk 560 (CStKind.ckStorageLive 96))

def CAS_561 : CStmt := (CStmt.mk 561 (CStKind.ckAssign (CPlace.mk 96 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 49 [])))))

def CAS_562 : CStmt := (CStmt.mk 562 (CStKind.ckAssign (CPlace.mk 91 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 92 [])) (COperand.coMove (CPlace.mk 96 [])))))

def CAS_563 : CStmt := (CStmt.mk 563 (CStKind.ckStorageDead 96))

def CAS_564 : CStmt := (CStmt.mk 564 (CStKind.ckStorageDead 92))

def CAS_565 : CStmt := (CStmt.mk 565 (CStKind.ckAssign (CPlace.mk 55 []) (CRValue.crAggregate 0 true (none : Option Nat) [(COperand.coMove (CPlace.mk 90 [])), (COperand.coMove (CPlace.mk 91 []))])))

def CAS_566 : CStmt := (CStmt.mk 566 (CStKind.ckStorageDead 91))

def CAS_567 : CStmt := (CStmt.mk 567 (CStKind.ckStorageDead 90))

def CAS_568 : CStmt := (CStmt.mk 568 (CStKind.ckStorageDead 85))

def CAS_569 : CStmt := (CStmt.mk 569 (CStKind.ckStorageDead 80))

def CAS_570 : CStmt := (CStmt.mk 570 (CStKind.ckStorageDead 75))

def CAS_571 : CStmt := (CStmt.mk 571 (CStKind.ckStorageDead 70))

def CAB_39 : CBlock := (CBlock.mk 85 [CAS_486, CAS_487, CAS_488, CAS_489, CAS_490, CAS_491, CAS_492, CAS_493, CAS_494, CAS_495, CAS_496, CAS_497, CAS_498, CAS_499, CAS_500, CAS_501, CAS_502, CAS_503, CAS_504, CAS_505, CAS_506, CAS_507, CAS_508, CAS_509, CAS_510, CAS_511, CAS_512, CAS_513, CAS_514, CAS_515, CAS_516, CAS_517, CAS_518, CAS_519, CAS_520, CAS_521, CAS_522, CAS_523, CAS_524, CAS_525, CAS_526, CAS_527, CAS_528, CAS_529, CAS_530, CAS_531, CAS_532, CAS_533, CAS_534, CAS_535, CAS_536, CAS_537, CAS_538, CAS_539, CAS_540, CAS_541, CAS_542, CAS_543, CAS_544, CAS_545, CAS_546, CAS_547, CAS_548, CAS_549, CAS_550, CAS_551, CAS_552, CAS_553, CAS_554, CAS_555, CAS_556, CAS_557, CAS_558, CAS_559, CAS_560, CAS_561, CAS_562, CAS_563, CAS_564, CAS_565, CAS_566, CAS_567, CAS_568, CAS_569, CAS_570, CAS_571])

def CAS_573 : CStmt := (CStmt.mk 573 (CStKind.ckStorageLive 56))

def CAS_574 : CStmt := (CStmt.mk 574 (CStKind.ckStorageLive 57))

def CAS_575 : CStmt := (CStmt.mk 575 (CStKind.ckStorageLive 58))

def CAS_576 : CStmt := (CStmt.mk 576 (CStKind.ckAssign (CPlace.mk 58 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 39 [])))))

def CAS_577 : CStmt := (CStmt.mk 577 (CStKind.ckStorageLive 59))

def CAS_578 : CStmt := (CStmt.mk 578 (CStKind.ckAssign (CPlace.mk 59 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 44 [])))))

def CAS_579 : CStmt := (CStmt.mk 579 (CStKind.ckAssign (CPlace.mk 57 []) (CRValue.crBinary CBOp.cbBitOr (COperand.coMove (CPlace.mk 58 [])) (COperand.coMove (CPlace.mk 59 [])))))

def CAS_580 : CStmt := (CStmt.mk 580 (CStKind.ckStorageDead 59))

def CAS_581 : CStmt := (CStmt.mk 581 (CStKind.ckStorageDead 58))

def CAS_582 : CStmt := (CStmt.mk 582 (CStKind.ckStorageLive 60))

def CAS_583 : CStmt := (CStmt.mk 583 (CStKind.ckAssign (CPlace.mk 60 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 49 [])))))

end MirAlloc
