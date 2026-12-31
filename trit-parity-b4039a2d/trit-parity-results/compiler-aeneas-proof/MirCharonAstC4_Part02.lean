import MirCharonAstC3
import MirCharonAstC4_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_737 : CStmt := (CStmt.mk 737 (CStKind.ckDrop (CPlace.mk 110 []) 49 CAB_49))

def CAS_744 : CStmt := (CStmt.mk 744 (CStKind.ckStorageDead 3))

def CAS_745 : CStmt := (CStmt.mk 745 (CStKind.ckStorageDead 2))

def CAS_746 : CStmt := (CStmt.mk 746 (CStKind.ckStorageDead 1))

def CAS_747 : CStmt := (CStmt.mk 747 CStKind.ckUnwindTerminate)

def CAB_50 : CBlock := (CBlock.mk 120 [CAS_744, CAS_745, CAS_746, CAS_747])

def CAS_748 : CStmt := (CStmt.mk 748 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_50))

def CAS_755 : CStmt := (CStmt.mk 755 (CStKind.ckStorageDead 3))

def CAS_756 : CStmt := (CStmt.mk 756 (CStKind.ckStorageDead 2))

def CAS_757 : CStmt := (CStmt.mk 757 (CStKind.ckStorageDead 1))

def CAS_758 : CStmt := (CStmt.mk 758 CStKind.ckUnwindResume)

def CAB_48 : CBlock := (CBlock.mk 123 [CAS_726, CAS_737, CAS_748, CAS_755, CAS_756, CAS_757, CAS_758])

def CAS_759 : CStmt := (CStmt.mk 759 (CStKind.ckDrop (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) 49 CAB_48))

def CAS_760 : CStmt := (CStmt.mk 760 (CStKind.ckAssign (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) (CRValue.crUse (COperand.coMove (CPlace.mk 110 [])))))

def CAS_761 : CStmt := (CStmt.mk 761 (CStKind.ckAssign (CPlace.mk 106 []) (CRValue.crAggregate 0 true (none : Option Nat) [])))

def CAS_768 : CStmt := (CStmt.mk 768 (CStKind.ckStorageDead 3))

def CAS_769 : CStmt := (CStmt.mk 769 (CStKind.ckStorageDead 2))

def CAS_770 : CStmt := (CStmt.mk 770 (CStKind.ckStorageDead 1))

def CAS_771 : CStmt := (CStmt.mk 771 CStKind.ckUnwindTerminate)

def CAB_52 : CBlock := (CBlock.mk 125 [CAS_768, CAS_769, CAS_770, CAS_771])

def CAS_772 : CStmt := (CStmt.mk 772 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_52))

def CAS_779 : CStmt := (CStmt.mk 779 (CStKind.ckStorageDead 3))

def CAS_780 : CStmt := (CStmt.mk 780 (CStKind.ckStorageDead 2))

def CAS_781 : CStmt := (CStmt.mk 781 (CStKind.ckStorageDead 1))

def CAS_782 : CStmt := (CStmt.mk 782 CStKind.ckUnwindResume)

def CAB_51 : CBlock := (CBlock.mk 127 [CAS_772, CAS_779, CAS_780, CAS_781, CAS_782])

def CAS_783 : CStmt := (CStmt.mk 783 (CStKind.ckDrop (CPlace.mk 110 []) 49 CAB_51))

def CAS_784 : CStmt := (CStmt.mk 784 (CStKind.ckStorageDead 110))

def CAB_47 : CBlock := (CBlock.mk 131 [CAS_724, CAS_725, CAS_759, CAS_760, CAS_761, CAS_783, CAS_784])

def CAS_786 : CStmt := (CStmt.mk 786 (CStKind.ckStorageLive 107))

def CAS_787 : CStmt := (CStmt.mk 787 (CStKind.ckAssign (CPlace.mk 107 []) (CRValue.crUse (COperand.coMove (CPlace.mk 17 [(CPStep.cField (some 1) 0)])))))

def CAS_788 : CStmt := (CStmt.mk 788 (CStKind.ckStorageLive 108))

def CAS_789 : CStmt := (CStmt.mk 789 (CStKind.ckAssign (CPlace.mk 108 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref]) CRefKind.crTwoPhaseMut)))

def CAS_790 : CStmt := (CStmt.mk 790 (CStKind.ckStorageLive 109))

def CAS_791 : CStmt := (CStmt.mk 791 (CStKind.ckAssign (CPlace.mk 109 []) (CRValue.crUse (COperand.coMove (CPlace.mk 107 [])))))

def CAS_798 : CStmt := (CStmt.mk 798 (CStKind.ckStorageDead 3))

def CAS_799 : CStmt := (CStmt.mk 799 (CStKind.ckStorageDead 2))

def CAS_800 : CStmt := (CStmt.mk 800 (CStKind.ckStorageDead 1))

def CAS_801 : CStmt := (CStmt.mk 801 CStKind.ckUnwindTerminate)

def CAB_55 : CBlock := (CBlock.mk 133 [CAS_798, CAS_799, CAS_800, CAS_801])

def CAS_802 : CStmt := (CStmt.mk 802 (CStKind.ckDrop (CPlace.mk 109 []) 148 CAB_55))

def CAS_809 : CStmt := (CStmt.mk 809 (CStKind.ckStorageDead 3))

def CAS_810 : CStmt := (CStmt.mk 810 (CStKind.ckStorageDead 2))

def CAS_811 : CStmt := (CStmt.mk 811 (CStKind.ckStorageDead 1))

def CAS_812 : CStmt := (CStmt.mk 812 CStKind.ckUnwindTerminate)

def CAB_56 : CBlock := (CBlock.mk 135 [CAS_809, CAS_810, CAS_811, CAS_812])

def CAS_813 : CStmt := (CStmt.mk 813 (CStKind.ckDrop (CPlace.mk 107 []) 148 CAB_56))

def CAS_820 : CStmt := (CStmt.mk 820 (CStKind.ckStorageDead 3))

def CAS_821 : CStmt := (CStmt.mk 821 (CStKind.ckStorageDead 2))

def CAS_822 : CStmt := (CStmt.mk 822 (CStKind.ckStorageDead 1))

def CAS_823 : CStmt := (CStmt.mk 823 CStKind.ckUnwindTerminate)

def CAB_57 : CBlock := (CBlock.mk 137 [CAS_820, CAS_821, CAS_822, CAS_823])

def CAS_824 : CStmt := (CStmt.mk 824 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_57))

def CAS_831 : CStmt := (CStmt.mk 831 (CStKind.ckStorageDead 3))

def CAS_832 : CStmt := (CStmt.mk 832 (CStKind.ckStorageDead 2))

def CAS_833 : CStmt := (CStmt.mk 833 (CStKind.ckStorageDead 1))

def CAS_834 : CStmt := (CStmt.mk 834 CStKind.ckUnwindResume)

def CAB_54 : CBlock := (CBlock.mk 139 [CAS_802, CAS_813, CAS_824, CAS_831, CAS_832, CAS_833, CAS_834])

def CAS_835 : CStmt := (CStmt.mk 835 (CStKind.ckCall 34 [(COperand.coMove (CPlace.mk 108 [])), (COperand.coMove (CPlace.mk 109 []))] (CPlace.mk 106 []) CAB_54))

def CAS_836 : CStmt := (CStmt.mk 836 (CStKind.ckStorageDead 109))

end MirAlloc
