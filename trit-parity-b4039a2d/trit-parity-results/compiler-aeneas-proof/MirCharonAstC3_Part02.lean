import MirCharonAstC2
import MirCharonAstC3_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_584 : CStmt := (CStmt.mk 584 (CStKind.ckAssign (CPlace.mk 56 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 57 [])) (COperand.coMove (CPlace.mk 60 [])))))

def CAS_585 : CStmt := (CStmt.mk 585 (CStKind.ckStorageDead 60))

def CAS_586 : CStmt := (CStmt.mk 586 (CStKind.ckStorageDead 57))

def CAS_587 : CStmt := (CStmt.mk 587 CStKind.ckBorrowck)

def CAS_588 : CStmt := (CStmt.mk 588 (CStKind.ckStorageLive 61))

def CAS_589 : CStmt := (CStmt.mk 589 (CStKind.ckStorageLive 62))

def CAS_590 : CStmt := (CStmt.mk 590 (CStKind.ckStorageLive 63))

def CAS_591 : CStmt := (CStmt.mk 591 (CStKind.ckStorageLive 64))

def CAS_592 : CStmt := (CStmt.mk 592 (CStKind.ckAssign (CPlace.mk 64 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 31 [])))))

def CAS_593 : CStmt := (CStmt.mk 593 (CStKind.ckStorageLive 65))

def CAS_594 : CStmt := (CStmt.mk 594 (CStKind.ckAssign (CPlace.mk 65 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 35 [])))))

def CAS_595 : CStmt := (CStmt.mk 595 (CStKind.ckAssign (CPlace.mk 63 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 64 [])) (COperand.coMove (CPlace.mk 65 [])))))

def CAS_596 : CStmt := (CStmt.mk 596 (CStKind.ckStorageDead 65))

def CAS_597 : CStmt := (CStmt.mk 597 (CStKind.ckStorageDead 64))

def CAS_598 : CStmt := (CStmt.mk 598 (CStKind.ckStorageLive 66))

def CAS_599 : CStmt := (CStmt.mk 599 (CStKind.ckStorageLive 67))

def CAS_600 : CStmt := (CStmt.mk 600 (CStKind.ckAssign (CPlace.mk 67 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 56 [])))))

def CAS_601 : CStmt := (CStmt.mk 601 (CStKind.ckAssign (CPlace.mk 66 []) (CRValue.crNot (COperand.coMove (CPlace.mk 67 [])))))

def CAS_602 : CStmt := (CStmt.mk 602 (CStKind.ckStorageDead 67))

def CAS_603 : CStmt := (CStmt.mk 603 (CStKind.ckAssign (CPlace.mk 62 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 63 [])) (COperand.coMove (CPlace.mk 66 [])))))

def CAS_604 : CStmt := (CStmt.mk 604 (CStKind.ckStorageDead 66))

def CAS_605 : CStmt := (CStmt.mk 605 (CStKind.ckStorageDead 63))

def CAS_606 : CStmt := (CStmt.mk 606 (CStKind.ckStorageLive 68))

def CAS_607 : CStmt := (CStmt.mk 607 (CStKind.ckAssign (CPlace.mk 68 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 49 [])))))

def CAS_608 : CStmt := (CStmt.mk 608 (CStKind.ckAssign (CPlace.mk 61 []) (CRValue.crBinary CBOp.cbBitAnd (COperand.coMove (CPlace.mk 62 [])) (COperand.coMove (CPlace.mk 68 [])))))

def CAS_609 : CStmt := (CStmt.mk 609 (CStKind.ckStorageDead 68))

def CAS_610 : CStmt := (CStmt.mk 610 (CStKind.ckStorageDead 62))

def CAS_611 : CStmt := (CStmt.mk 611 (CStKind.ckStorageLive 69))

def CAS_612 : CStmt := (CStmt.mk 612 (CStKind.ckAssign (CPlace.mk 69 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 56 [])))))

def CAS_613 : CStmt := (CStmt.mk 613 (CStKind.ckAssign (CPlace.mk 55 []) (CRValue.crAggregate 0 true (none : Option Nat) [(COperand.coMove (CPlace.mk 61 [])), (COperand.coMove (CPlace.mk 69 []))])))

def CAS_614 : CStmt := (CStmt.mk 614 (CStKind.ckStorageDead 69))

def CAS_615 : CStmt := (CStmt.mk 615 (CStKind.ckStorageDead 61))

def CAS_616 : CStmt := (CStmt.mk 616 (CStKind.ckStorageDead 56))

def CAB_40 : CBlock := (CBlock.mk 87 [CAS_573, CAS_574, CAS_575, CAS_576, CAS_577, CAS_578, CAS_579, CAS_580, CAS_581, CAS_582, CAS_583, CAS_584, CAS_585, CAS_586, CAS_587, CAS_588, CAS_589, CAS_590, CAS_591, CAS_592, CAS_593, CAS_594, CAS_595, CAS_596, CAS_597, CAS_598, CAS_599, CAS_600, CAS_601, CAS_602, CAS_603, CAS_604, CAS_605, CAS_606, CAS_607, CAS_608, CAS_609, CAS_610, CAS_611, CAS_612, CAS_613, CAS_614, CAS_615, CAS_616])

def CAS_618 : CStmt := (CStmt.mk 618 (CStKind.ckSwitch (CScrutinee.csDisc (CPlace.mk 3 [])) [(Prod.mk (CPat.cpDisc 9 0) 0), (Prod.mk (CPat.cpDisc 9 1) 0), (Prod.mk (CPat.cpDisc 9 2) 1)] (none : Option Nat) [CAB_39, CAB_40]))

def CAS_619 : CStmt := (CStmt.mk 619 (CStKind.ckStorageLive 53))

def CAS_620 : CStmt := (CStmt.mk 620 (CStKind.ckAssign (CPlace.mk 53 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 55 [(CPStep.cField (none) 0)])))))

def CAS_621 : CStmt := (CStmt.mk 621 (CStKind.ckStorageLive 54))

def CAS_622 : CStmt := (CStmt.mk 622 (CStKind.ckAssign (CPlace.mk 54 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 55 [(CPStep.cField (none) 1)])))))

def CAS_623 : CStmt := (CStmt.mk 623 (CStKind.ckStorageDead 55))

def CAS_624 : CStmt := (CStmt.mk 624 (CStKind.ckStorageLive 97))

def CAS_625 : CStmt := (CStmt.mk 625 (CStKind.ckAssign (CPlace.mk 97 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 53 [])))))

def CAS_626 : CStmt := (CStmt.mk 626 (CStKind.ckStorageLive 98))

def CAS_627 : CStmt := (CStmt.mk 627 (CStKind.ckStorageLive 99))

def CAS_628 : CStmt := (CStmt.mk 628 (CStKind.ckAssign (CPlace.mk 99 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 1)]) CRefKind.crMut)))

def CAS_629 : CStmt := (CStmt.mk 629 (CStKind.ckStorageLive 100))

def CAS_630 : CStmt := (CStmt.mk 630 (CStKind.ckAssign (CPlace.mk 100 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 30 [])))))

def CAS_637 : CStmt := (CStmt.mk 637 (CStKind.ckStorageDead 3))

def CAS_638 : CStmt := (CStmt.mk 638 (CStKind.ckStorageDead 2))

def CAS_639 : CStmt := (CStmt.mk 639 (CStKind.ckStorageDead 1))

def CAS_640 : CStmt := (CStmt.mk 640 CStKind.ckUnwindTerminate)

def CAB_42 : CBlock := (CBlock.mk 91 [CAS_637, CAS_638, CAS_639, CAS_640])

def CAS_641 : CStmt := (CStmt.mk 641 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_42))

def CAS_648 : CStmt := (CStmt.mk 648 (CStKind.ckStorageDead 3))

def CAS_649 : CStmt := (CStmt.mk 649 (CStKind.ckStorageDead 2))

def CAS_650 : CStmt := (CStmt.mk 650 (CStKind.ckStorageDead 1))

def CAS_651 : CStmt := (CStmt.mk 651 CStKind.ckUnwindResume)

def CAB_41 : CBlock := (CBlock.mk 93 [CAS_641, CAS_648, CAS_649, CAS_650, CAS_651])

def CAS_652 : CStmt := (CStmt.mk 652 (CStKind.ckCall 37 [(COperand.coMove (CPlace.mk 99 [])), (COperand.coMove (CPlace.mk 100 []))] (CPlace.mk 98 []) CAB_41))

def CAS_653 : CStmt := (CStmt.mk 653 (CStKind.ckStorageDead 100))

end MirAlloc
