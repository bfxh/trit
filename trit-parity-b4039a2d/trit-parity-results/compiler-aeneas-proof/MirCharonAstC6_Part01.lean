import MirCharonAstC5

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1022 : CStmt := (CStmt.mk 1022 (CStKind.ckStorageLive 17))

def CAS_1023 : CStmt := (CStmt.mk 1023 (CStKind.ckStorageLive 18))

def CAS_1024 : CStmt := (CStmt.mk 1024 (CStKind.ckAssign (CPlace.mk 18 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 13 [])))))

def CAS_1025 : CStmt := (CStmt.mk 1025 (CStKind.ckAssign (CPlace.mk 17 []) (CRValue.crAggregate 5 false (some 0 : Option Nat) [])))

def CAB_72 : CBlock := (CBlock.mk 189 [CAS_1025])

def CAS_1027 : CStmt := (CStmt.mk 1027 (CStKind.ckStorageLive 19))

def CAS_1028 : CStmt := (CStmt.mk 1028 (CStKind.ckStorageLive 20))

def CAS_1029 : CStmt := (CStmt.mk 1029 (CStKind.ckStorageLive 21))

def CAS_1030 : CStmt := (CStmt.mk 1030 (CStKind.ckAssign (CPlace.mk 21 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 1)]) CRefKind.crShared)))

def CAS_1037 : CStmt := (CStmt.mk 1037 (CStKind.ckStorageDead 3))

def CAS_1038 : CStmt := (CStmt.mk 1038 (CStKind.ckStorageDead 2))

def CAS_1039 : CStmt := (CStmt.mk 1039 (CStKind.ckStorageDead 1))

def CAS_1040 : CStmt := (CStmt.mk 1040 CStKind.ckUnwindResume)

def CAB_74 : CBlock := (CBlock.mk 191 [CAS_1037, CAS_1038, CAS_1039, CAS_1040])

def CAS_1041 : CStmt := (CStmt.mk 1041 (CStKind.ckCall 28 [(COperand.coMove (CPlace.mk 21 []))] (CPlace.mk 20 []) CAB_74))

def CAS_1042 : CStmt := (CStmt.mk 1042 (CStKind.ckStorageDead 21))

def CAS_1049 : CStmt := (CStmt.mk 1049 (CStKind.ckStorageDead 3))

def CAS_1050 : CStmt := (CStmt.mk 1050 (CStKind.ckStorageDead 2))

def CAS_1051 : CStmt := (CStmt.mk 1051 (CStKind.ckStorageDead 1))

def CAS_1052 : CStmt := (CStmt.mk 1052 CStKind.ckUnwindResume)

def CAB_75 : CBlock := (CBlock.mk 193 [CAS_1049, CAS_1050, CAS_1051, CAS_1052])

def CAS_1053 : CStmt := (CStmt.mk 1053 (CStKind.ckCall 22 [(COperand.coMove (CPlace.mk 20 []))] (CPlace.mk 19 []) CAB_75))

def CAS_1054 : CStmt := (CStmt.mk 1054 (CStKind.ckStorageDead 20))

def CAS_1055 : CStmt := (CStmt.mk 1055 (CStKind.ckAssign (CPlace.mk 17 []) (CRValue.crAggregate 5 false (some 1 : Option Nat) [(COperand.coMove (CPlace.mk 19 []))])))

def CAS_1062 : CStmt := (CStmt.mk 1062 (CStKind.ckStorageDead 3))

def CAS_1063 : CStmt := (CStmt.mk 1063 (CStKind.ckStorageDead 2))

def CAS_1064 : CStmt := (CStmt.mk 1064 (CStKind.ckStorageDead 1))

def CAS_1065 : CStmt := (CStmt.mk 1065 CStKind.ckUnwindResume)

def CAB_76 : CBlock := (CBlock.mk 195 [CAS_1062, CAS_1063, CAS_1064, CAS_1065])

def CAS_1066 : CStmt := (CStmt.mk 1066 (CStKind.ckDrop (CPlace.mk 19 []) 148 CAB_76))

def CAS_1067 : CStmt := (CStmt.mk 1067 (CStKind.ckStorageDead 19))

def CAB_73 : CBlock := (CBlock.mk 200 [CAS_1027, CAS_1028, CAS_1029, CAS_1030, CAS_1041, CAS_1042, CAS_1053, CAS_1054, CAS_1055, CAS_1066, CAS_1067])

def CAS_1069 : CStmt := (CStmt.mk 1069 (CStKind.ckSwitch (CScrutinee.csVal (COperand.coMove (CPlace.mk 18 []))) [(Prod.mk (CPat.cpBool false) 1)] ((some 0) : Option Nat) [CAB_72, CAB_73]))

def CAS_1070 : CStmt := (CStmt.mk 1070 (CStKind.ckStorageDead 18))

def CAS_1071 : CStmt := (CStmt.mk 1071 CStKind.ckBorrowck)

def CAS_1073 : CStmt := (CStmt.mk 1073 (CStKind.ckStorageLive 22))

def CAS_1074 : CStmt := (CStmt.mk 1074 (CStKind.ckStorageLive 23))

def CAS_1075 : CStmt := (CStmt.mk 1075 (CStKind.ckStorageLive 24))

def CAS_1076 : CStmt := (CStmt.mk 1076 (CStKind.ckStorageLive 25))

def CAS_1077 : CStmt := (CStmt.mk 1077 (CStKind.ckAssign (CPlace.mk 25 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 1)]) CRefKind.crShared)))

def CAS_1084 : CStmt := (CStmt.mk 1084 (CStKind.ckStorageDead 3))

def CAS_1085 : CStmt := (CStmt.mk 1085 (CStKind.ckStorageDead 2))

def CAS_1086 : CStmt := (CStmt.mk 1086 (CStKind.ckStorageDead 1))

def CAS_1087 : CStmt := (CStmt.mk 1087 CStKind.ckUnwindTerminate)

def CAB_78 : CBlock := (CBlock.mk 204 [CAS_1084, CAS_1085, CAS_1086, CAS_1087])

def CAS_1088 : CStmt := (CStmt.mk 1088 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_78))

def CAS_1095 : CStmt := (CStmt.mk 1095 (CStKind.ckStorageDead 3))

def CAS_1096 : CStmt := (CStmt.mk 1096 (CStKind.ckStorageDead 2))

def CAS_1097 : CStmt := (CStmt.mk 1097 (CStKind.ckStorageDead 1))

def CAS_1098 : CStmt := (CStmt.mk 1098 CStKind.ckUnwindResume)

def CAB_77 : CBlock := (CBlock.mk 206 [CAS_1088, CAS_1095, CAS_1096, CAS_1097, CAS_1098])

def CAS_1099 : CStmt := (CStmt.mk 1099 (CStKind.ckCall 28 [(COperand.coMove (CPlace.mk 25 []))] (CPlace.mk 24 []) CAB_77))

def CAS_1100 : CStmt := (CStmt.mk 1100 (CStKind.ckStorageDead 25))

def CAS_1101 : CStmt := (CStmt.mk 1101 (CStKind.ckAssign (CPlace.mk 23 []) (CRValue.crAggregate 1 false (none : Option Nat) [(COperand.coConst (CConstVal.cIntC 0)), (COperand.coMove (CPlace.mk 24 []))])))

def CAS_1102 : CStmt := (CStmt.mk 1102 (CStKind.ckStorageDead 24))

def CAS_1109 : CStmt := (CStmt.mk 1109 (CStKind.ckStorageDead 3))

def CAS_1110 : CStmt := (CStmt.mk 1110 (CStKind.ckStorageDead 2))

def CAS_1111 : CStmt := (CStmt.mk 1111 (CStKind.ckStorageDead 1))

def CAS_1112 : CStmt := (CStmt.mk 1112 CStKind.ckUnwindTerminate)

def CAB_80 : CBlock := (CBlock.mk 208 [CAS_1109, CAS_1110, CAS_1111, CAS_1112])

end MirAlloc
