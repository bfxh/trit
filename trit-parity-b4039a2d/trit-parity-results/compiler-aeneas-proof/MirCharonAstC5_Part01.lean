import MirCharonAstC4

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_837 : CStmt := (CStmt.mk 837 (CStKind.ckStorageDead 108))

def CAS_844 : CStmt := (CStmt.mk 844 (CStKind.ckStorageDead 3))

def CAS_845 : CStmt := (CStmt.mk 845 (CStKind.ckStorageDead 2))

def CAS_846 : CStmt := (CStmt.mk 846 (CStKind.ckStorageDead 1))

def CAS_847 : CStmt := (CStmt.mk 847 CStKind.ckUnwindTerminate)

def CAB_59 : CBlock := (CBlock.mk 141 [CAS_844, CAS_845, CAS_846, CAS_847])

def CAS_848 : CStmt := (CStmt.mk 848 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_59))

def CAS_855 : CStmt := (CStmt.mk 855 (CStKind.ckStorageDead 3))

def CAS_856 : CStmt := (CStmt.mk 856 (CStKind.ckStorageDead 2))

def CAS_857 : CStmt := (CStmt.mk 857 (CStKind.ckStorageDead 1))

def CAS_858 : CStmt := (CStmt.mk 858 CStKind.ckUnwindResume)

def CAB_58 : CBlock := (CBlock.mk 143 [CAS_848, CAS_855, CAS_856, CAS_857, CAS_858])

def CAS_859 : CStmt := (CStmt.mk 859 (CStKind.ckDrop (CPlace.mk 107 []) 148 CAB_58))

def CAS_860 : CStmt := (CStmt.mk 860 (CStKind.ckStorageDead 107))

def CAB_53 : CBlock := (CBlock.mk 147 [CAS_786, CAS_787, CAS_788, CAS_789, CAS_790, CAS_791, CAS_835, CAS_836, CAS_837, CAS_859, CAS_860])

def CAS_862 : CStmt := (CStmt.mk 862 (CStKind.ckSwitch (CScrutinee.csDisc (CPlace.mk 17 [])) [(Prod.mk (CPat.cpDisc 5 0) 0), (Prod.mk (CPat.cpDisc 5 1) 1)] (none : Option Nat) [CAB_47, CAB_53]))

def CAS_863 : CStmt := (CStmt.mk 863 (CStKind.ckStorageDead 106))

def CAS_864 : CStmt := (CStmt.mk 864 (CStKind.ckStorageLive 111))

def CAS_865 : CStmt := (CStmt.mk 865 (CStKind.ckAssign (CPlace.mk 111 []) (CRValue.crAggregate 0 true (none : Option Nat) [])))

def CAS_866 : CStmt := (CStmt.mk 866 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crAggregate 10 false (some 0 : Option Nat) [(COperand.coMove (CPlace.mk 111 []))])))

def CAS_867 : CStmt := (CStmt.mk 867 (CStKind.ckStorageDead 111))

def CAS_874 : CStmt := (CStmt.mk 874 (CStKind.ckStorageDead 3))

def CAS_875 : CStmt := (CStmt.mk 875 (CStKind.ckStorageDead 2))

def CAS_876 : CStmt := (CStmt.mk 876 (CStKind.ckStorageDead 1))

def CAS_877 : CStmt := (CStmt.mk 877 CStKind.ckUnwindResume)

def CAB_60 : CBlock := (CBlock.mk 151 [CAS_874, CAS_875, CAS_876, CAS_877])

def CAS_878 : CStmt := (CStmt.mk 878 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_60))

def CAS_879 : CStmt := (CStmt.mk 879 (CStKind.ckStorageDead 17))

def CAS_880 : CStmt := (CStmt.mk 880 (CStKind.ckStorageDead 13))

def CAS_881 : CStmt := (CStmt.mk 881 (CStKind.ckStorageDead 11))

def CAS_888 : CStmt := (CStmt.mk 888 (CStKind.ckStorageDead 3))

def CAS_889 : CStmt := (CStmt.mk 889 (CStKind.ckStorageDead 2))

def CAS_890 : CStmt := (CStmt.mk 890 (CStKind.ckStorageDead 1))

def CAS_891 : CStmt := (CStmt.mk 891 CStKind.ckReturn)

def CAB_0 : CBlock := (CBlock.mk 162 [CAS_0, CAS_8, CAS_9, CAS_10, CAS_11, CAS_12, CAS_13, CAS_24, CAS_25, CAS_26, CAS_37, CAS_38, CAS_70, CAS_71, CAS_72, CAS_74, CAS_75, CAS_77, CAS_78, CAS_79, CAS_90, CAS_91, CAS_92, CAS_93, CAS_94, CAS_95, CAS_96, CAS_107, CAS_127, CAS_128, CAS_129, CAS_130, CAS_131, CAS_132, CAS_177, CAS_178, CAS_179, CAS_181, CAS_182, CAS_183, CAS_184, CAS_185, CAS_207, CAS_208, CAS_209, CAS_210, CAS_232, CAS_233, CAS_234, CAS_235, CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865, CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891])

def charonAst_did12 : CBody := (CBody.mk 3 CAB_0)

def CAS_892 : CStmt := (CStmt.mk 892 (CStKind.ckStorageLive 0))

def CAS_900 : CStmt := (CStmt.mk 900 (CStKind.ckStorageLive 4))

def CAS_901 : CStmt := (CStmt.mk 901 (CStKind.ckStorageLive 5))

def CAS_902 : CStmt := (CStmt.mk 902 (CStKind.ckStorageLive 6))

def CAS_903 : CStmt := (CStmt.mk 903 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref]) CRefKind.crShared)))

def CAS_904 : CStmt := (CStmt.mk 904 (CStKind.ckStorageLive 7))

def CAS_905 : CStmt := (CStmt.mk 905 (CStKind.ckAssign (CPlace.mk 7 []) (CRValue.crRef (CPlace.mk 2 [CPStep.cDeref]) CRefKind.crShared)))

def CAS_912 : CStmt := (CStmt.mk 912 (CStKind.ckStorageDead 3))

def CAS_913 : CStmt := (CStmt.mk 913 (CStKind.ckStorageDead 2))

def CAS_914 : CStmt := (CStmt.mk 914 (CStKind.ckStorageDead 1))

def CAS_915 : CStmt := (CStmt.mk 915 CStKind.ckUnwindResume)

def CAB_62 : CBlock := (CBlock.mk 164 [CAS_912, CAS_913, CAS_914, CAS_915])

def CAS_916 : CStmt := (CStmt.mk 916 (CStKind.ckCall 23 [(COperand.coMove (CPlace.mk 6 [])), (COperand.coMove (CPlace.mk 7 []))] (CPlace.mk 5 []) CAB_62))

def CAS_917 : CStmt := (CStmt.mk 917 (CStKind.ckStorageDead 7))

def CAS_918 : CStmt := (CStmt.mk 918 (CStKind.ckStorageDead 6))

def CAS_925 : CStmt := (CStmt.mk 925 (CStKind.ckStorageDead 3))

def CAS_926 : CStmt := (CStmt.mk 926 (CStKind.ckStorageDead 2))

def CAS_927 : CStmt := (CStmt.mk 927 (CStKind.ckStorageDead 1))

def CAS_928 : CStmt := (CStmt.mk 928 CStKind.ckUnwindResume)

def CAB_63 : CBlock := (CBlock.mk 166 [CAS_925, CAS_926, CAS_927, CAS_928])

def CAS_929 : CStmt := (CStmt.mk 929 (CStKind.ckCall 24 [(COperand.coMove (CPlace.mk 5 []))] (CPlace.mk 4 []) CAB_63))

def CAS_930 : CStmt := (CStmt.mk 930 (CStKind.ckStorageDead 5))

def CAB_64 : CBlock := (CBlock.mk 167 [])

def CAS_933 : CStmt := (CStmt.mk 933 (CStKind.ckStorageLive 8))

end MirAlloc
