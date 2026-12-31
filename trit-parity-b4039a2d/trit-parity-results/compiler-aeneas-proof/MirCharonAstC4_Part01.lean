import MirCharonAstC3

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_654 : CStmt := (CStmt.mk 654 (CStKind.ckStorageDead 99))

def CAS_655 : CStmt := (CStmt.mk 655 (CStKind.ckAssign (CPlace.mk 98 [CPStep.cDeref]) (CRValue.crUse (COperand.coMove (CPlace.mk 97 [])))))

def CAS_656 : CStmt := (CStmt.mk 656 (CStKind.ckStorageDead 97))

def CAS_657 : CStmt := (CStmt.mk 657 (CStKind.ckStorageDead 98))

def CAS_658 : CStmt := (CStmt.mk 658 (CStKind.ckStorageLive 101))

def CAS_659 : CStmt := (CStmt.mk 659 (CStKind.ckAssign (CPlace.mk 101 []) (CRValue.crRef (CPlace.mk 17 []) CRefKind.crMut)))

def CAS_661 : CStmt := (CStmt.mk 661 (CStKind.ckStorageLive 102))

def CAS_662 : CStmt := (CStmt.mk 662 (CStKind.ckAssign (CPlace.mk 102 []) (CRValue.crRef (CPlace.mk 101 [CPStep.cDeref, (CPStep.cField (some 1) 0)]) CRefKind.crMut)))

def CAS_663 : CStmt := (CStmt.mk 663 (CStKind.ckStorageLive 103))

def CAS_664 : CStmt := (CStmt.mk 664 (CStKind.ckStorageLive 104))

def CAS_665 : CStmt := (CStmt.mk 665 (CStKind.ckAssign (CPlace.mk 104 []) (CRValue.crRef (CPlace.mk 102 [CPStep.cDeref]) CRefKind.crTwoPhaseMut)))

def CAS_666 : CStmt := (CStmt.mk 666 (CStKind.ckStorageLive 105))

def CAS_667 : CStmt := (CStmt.mk 667 (CStKind.ckAssign (CPlace.mk 105 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 54 [])))))

def CAS_674 : CStmt := (CStmt.mk 674 (CStKind.ckStorageDead 3))

def CAS_675 : CStmt := (CStmt.mk 675 (CStKind.ckStorageDead 2))

def CAS_676 : CStmt := (CStmt.mk 676 (CStKind.ckStorageDead 1))

def CAS_677 : CStmt := (CStmt.mk 677 CStKind.ckUnwindTerminate)

def CAB_45 : CBlock := (CBlock.mk 95 [CAS_674, CAS_675, CAS_676, CAS_677])

def CAS_678 : CStmt := (CStmt.mk 678 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_45))

def CAS_685 : CStmt := (CStmt.mk 685 (CStKind.ckStorageDead 3))

def CAS_686 : CStmt := (CStmt.mk 686 (CStKind.ckStorageDead 2))

def CAS_687 : CStmt := (CStmt.mk 687 (CStKind.ckStorageDead 1))

def CAS_688 : CStmt := (CStmt.mk 688 CStKind.ckUnwindResume)

def CAB_44 : CBlock := (CBlock.mk 97 [CAS_678, CAS_685, CAS_686, CAS_687, CAS_688])

def CAS_689 : CStmt := (CStmt.mk 689 (CStKind.ckCall 38 [(COperand.coMove (CPlace.mk 104 [])), (COperand.coMove (CPlace.mk 105 []))] (CPlace.mk 103 []) CAB_44))

def CAS_690 : CStmt := (CStmt.mk 690 (CStKind.ckStorageDead 105))

def CAS_691 : CStmt := (CStmt.mk 691 (CStKind.ckStorageDead 104))

def CAS_692 : CStmt := (CStmt.mk 692 (CStKind.ckStorageDead 103))

def CAS_694 : CStmt := (CStmt.mk 694 (CStKind.ckStorageDead 102))

def CAS_695 : CStmt := (CStmt.mk 695 (CStKind.ckStorageDead 101))

def CAB_43 : CBlock := (CBlock.mk 100 [CAS_661, CAS_662, CAS_663, CAS_664, CAS_665, CAS_666, CAS_667, CAS_689, CAS_690, CAS_691, CAS_692, CAS_694, CAS_695])

def CAS_697 : CStmt := (CStmt.mk 697 (CStKind.ckStorageDead 101))

def CAB_46 : CBlock := (CBlock.mk 102 [CAS_697])

def CAS_700 : CStmt := (CStmt.mk 700 (CStKind.ckSwitch (CScrutinee.csDisc (CPlace.mk 101 [CPStep.cDeref])) [(Prod.mk (CPat.cpDisc 5 1) 0)] ((some 1) : Option Nat) [CAB_43, CAB_46]))

def CAS_701 : CStmt := (CStmt.mk 701 (CStKind.ckStorageDead 54))

def CAS_702 : CStmt := (CStmt.mk 702 (CStKind.ckStorageDead 53))

def CAS_703 : CStmt := (CStmt.mk 703 (CStKind.ckStorageDead 49))

def CAS_704 : CStmt := (CStmt.mk 704 (CStKind.ckStorageDead 44))

def CAS_705 : CStmt := (CStmt.mk 705 (CStKind.ckStorageDead 39))

def CAS_706 : CStmt := (CStmt.mk 706 (CStKind.ckStorageDead 35))

def CAS_707 : CStmt := (CStmt.mk 707 (CStKind.ckStorageDead 31))

def CAS_708 : CStmt := (CStmt.mk 708 (CStKind.ckStorageDead 30))

def CAS_709 : CStmt := (CStmt.mk 709 (CStKind.ckStorageDead 29))

def CAS_710 : CStmt := (CStmt.mk 710 (CStKind.ckStorageDead 27))

def CAS_713 : CStmt := (CStmt.mk 713 (CStKind.ckContinue 0))

def CAB_20 : CBlock := (CBlock.mk 115 [CAS_237, CAS_238, CAS_239, CAS_240, CAS_241, CAS_263, CAS_264, CAS_268, CAS_269, CAS_270, CAS_271, CAS_272, CAS_273, CAS_274, CAS_275, CAS_276, CAS_298, CAS_299, CAS_300, CAS_301, CAS_302, CAS_303, CAS_304, CAS_305, CAS_306, CAS_307, CAS_308, CAS_309, CAS_331, CAS_332, CAS_333, CAS_334, CAS_335, CAS_336, CAS_337, CAS_338, CAS_339, CAS_340, CAS_362, CAS_363, CAS_364, CAS_365, CAS_366, CAS_367, CAS_368, CAS_390, CAS_391, CAS_392, CAS_393, CAS_394, CAS_395, CAS_396, CAS_397, CAS_419, CAS_420, CAS_421, CAS_422, CAS_423, CAS_424, CAS_425, CAS_447, CAS_448, CAS_449, CAS_450, CAS_451, CAS_452, CAS_453, CAS_454, CAS_455, CAS_456, CAS_457, CAS_479, CAS_480, CAS_481, CAS_482, CAS_483, CAS_484, CAS_618, CAS_619, CAS_620, CAS_621, CAS_622, CAS_623, CAS_624, CAS_625, CAS_626, CAS_627, CAS_628, CAS_629, CAS_630, CAS_652, CAS_653, CAS_654, CAS_655, CAS_656, CAS_657, CAS_658, CAS_659, CAS_700, CAS_701, CAS_702, CAS_703, CAS_704, CAS_705, CAS_706, CAS_707, CAS_708, CAS_709, CAS_710, CAS_713])

def CAS_714 : CStmt := (CStmt.mk 714 (CStKind.ckLoop CAB_20))

def CAS_716 : CStmt := (CStmt.mk 716 (CStKind.ckStorageDead 29))

def CAS_717 : CStmt := (CStmt.mk 717 (CStKind.ckStorageDead 27))

def CAS_719 : CStmt := (CStmt.mk 719 (CStKind.ckStorageDead 26))

def CAS_720 : CStmt := (CStmt.mk 720 (CStKind.ckStorageDead 22))

def CAS_722 : CStmt := (CStmt.mk 722 (CStKind.ckStorageLive 106))

def CAS_724 : CStmt := (CStmt.mk 724 (CStKind.ckStorageLive 110))

def CAS_725 : CStmt := (CStmt.mk 725 (CStKind.ckAssign (CPlace.mk 110 []) (CRValue.crAggregate 5 false (some 0 : Option Nat) [])))

def CAS_726 : CStmt := (CStmt.mk 726 (CStKind.ckAssign (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) (CRValue.crUse (COperand.coMove (CPlace.mk 110 [])))))

def CAS_733 : CStmt := (CStmt.mk 733 (CStKind.ckStorageDead 3))

def CAS_734 : CStmt := (CStmt.mk 734 (CStKind.ckStorageDead 2))

def CAS_735 : CStmt := (CStmt.mk 735 (CStKind.ckStorageDead 1))

def CAS_736 : CStmt := (CStmt.mk 736 CStKind.ckUnwindTerminate)

def CAB_49 : CBlock := (CBlock.mk 118 [CAS_733, CAS_734, CAS_735, CAS_736])

end MirAlloc
