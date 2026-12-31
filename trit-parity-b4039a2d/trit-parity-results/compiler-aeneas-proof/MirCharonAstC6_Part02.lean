import MirCharonAstC5
import MirCharonAstC6_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1113 : CStmt := (CStmt.mk 1113 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_80))

def CAS_1120 : CStmt := (CStmt.mk 1120 (CStKind.ckStorageDead 3))

def CAS_1121 : CStmt := (CStmt.mk 1121 (CStKind.ckStorageDead 2))

def CAS_1122 : CStmt := (CStmt.mk 1122 (CStKind.ckStorageDead 1))

def CAS_1123 : CStmt := (CStmt.mk 1123 CStKind.ckUnwindResume)

def CAB_79 : CBlock := (CBlock.mk 210 [CAS_1113, CAS_1120, CAS_1121, CAS_1122, CAS_1123])

def CAS_1124 : CStmt := (CStmt.mk 1124 (CStKind.ckCall 30 [(COperand.coMove (CPlace.mk 23 []))] (CPlace.mk 22 []) CAB_79))

def CAS_1125 : CStmt := (CStmt.mk 1125 (CStKind.ckStorageDead 23))

def CAS_1126 : CStmt := (CStmt.mk 1126 (CStKind.ckStorageLive 26))

def CAS_1127 : CStmt := (CStmt.mk 1127 (CStKind.ckAssign (CPlace.mk 26 []) (CRValue.crUse (COperand.coMove (CPlace.mk 22 [])))))

def CAS_1129 : CStmt := (CStmt.mk 1129 (CStKind.ckStorageLive 27))

def CAS_1130 : CStmt := (CStmt.mk 1130 (CStKind.ckStorageLive 28))

def CAS_1131 : CStmt := (CStmt.mk 1131 (CStKind.ckStorageLive 29))

def CAS_1132 : CStmt := (CStmt.mk 1132 (CStKind.ckAssign (CPlace.mk 29 []) (CRValue.crRef (CPlace.mk 26 []) CRefKind.crMut)))

def CAS_1133 : CStmt := (CStmt.mk 1133 (CStKind.ckAssign (CPlace.mk 28 []) (CRValue.crRef (CPlace.mk 29 [CPStep.cDeref]) CRefKind.crTwoPhaseMut)))

def CAS_1140 : CStmt := (CStmt.mk 1140 (CStKind.ckStorageDead 3))

def CAS_1141 : CStmt := (CStmt.mk 1141 (CStKind.ckStorageDead 2))

def CAS_1142 : CStmt := (CStmt.mk 1142 (CStKind.ckStorageDead 1))

def CAS_1143 : CStmt := (CStmt.mk 1143 CStKind.ckUnwindTerminate)

def CAB_83 : CBlock := (CBlock.mk 212 [CAS_1140, CAS_1141, CAS_1142, CAS_1143])

def CAS_1144 : CStmt := (CStmt.mk 1144 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_83))

def CAS_1151 : CStmt := (CStmt.mk 1151 (CStKind.ckStorageDead 3))

def CAS_1152 : CStmt := (CStmt.mk 1152 (CStKind.ckStorageDead 2))

def CAS_1153 : CStmt := (CStmt.mk 1153 (CStKind.ckStorageDead 1))

def CAS_1154 : CStmt := (CStmt.mk 1154 CStKind.ckUnwindResume)

def CAB_82 : CBlock := (CBlock.mk 214 [CAS_1144, CAS_1151, CAS_1152, CAS_1153, CAS_1154])

def CAS_1155 : CStmt := (CStmt.mk 1155 (CStKind.ckCall 31 [(COperand.coMove (CPlace.mk 28 []))] (CPlace.mk 27 []) CAB_82))

def CAS_1156 : CStmt := (CStmt.mk 1156 (CStKind.ckStorageDead 28))

def CAS_1158 : CStmt := (CStmt.mk 1158 (CStKind.ckBreak 0))

def CAB_84 : CBlock := (CBlock.mk 215 [CAS_1158])

def CAB_85 : CBlock := (CBlock.mk 216 [])

def CAS_1160 : CStmt := (CStmt.mk 1160 (CStKind.ckSwitch (CScrutinee.csDisc (CPlace.mk 27 [])) [(Prod.mk (CPat.cpDisc 5 0) 0), (Prod.mk (CPat.cpDisc 5 1) 1)] (none : Option Nat) [CAB_84, CAB_85]))

def CAS_1161 : CStmt := (CStmt.mk 1161 (CStKind.ckStorageLive 30))

def CAS_1162 : CStmt := (CStmt.mk 1162 (CStKind.ckAssign (CPlace.mk 30 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 27 [(CPStep.cField (some 1) 0)])))))

def CAS_1163 : CStmt := (CStmt.mk 1163 (CStKind.ckStorageLive 31))

def CAS_1164 : CStmt := (CStmt.mk 1164 (CStKind.ckStorageLive 32))

def CAS_1165 : CStmt := (CStmt.mk 1165 (CStKind.ckStorageLive 33))

def CAS_1166 : CStmt := (CStmt.mk 1166 (CStKind.ckAssign (CPlace.mk 33 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 1)]) CRefKind.crShared)))

def CAS_1167 : CStmt := (CStmt.mk 1167 (CStKind.ckStorageLive 34))

def CAS_1168 : CStmt := (CStmt.mk 1168 (CStKind.ckAssign (CPlace.mk 34 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 30 [])))))

def CAS_1175 : CStmt := (CStmt.mk 1175 (CStKind.ckStorageDead 3))

def CAS_1176 : CStmt := (CStmt.mk 1176 (CStKind.ckStorageDead 2))

def CAS_1177 : CStmt := (CStmt.mk 1177 (CStKind.ckStorageDead 1))

def CAS_1178 : CStmt := (CStmt.mk 1178 CStKind.ckUnwindTerminate)

def CAB_87 : CBlock := (CBlock.mk 220 [CAS_1175, CAS_1176, CAS_1177, CAS_1178])

def CAS_1179 : CStmt := (CStmt.mk 1179 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_87))

def CAS_1186 : CStmt := (CStmt.mk 1186 (CStKind.ckStorageDead 3))

def CAS_1187 : CStmt := (CStmt.mk 1187 (CStKind.ckStorageDead 2))

def CAS_1188 : CStmt := (CStmt.mk 1188 (CStKind.ckStorageDead 1))

def CAS_1189 : CStmt := (CStmt.mk 1189 CStKind.ckUnwindResume)

def CAB_86 : CBlock := (CBlock.mk 222 [CAS_1179, CAS_1186, CAS_1187, CAS_1188, CAS_1189])

def CAS_1190 : CStmt := (CStmt.mk 1190 (CStKind.ckCall 32 [(COperand.coMove (CPlace.mk 33 [])), (COperand.coMove (CPlace.mk 34 []))] (CPlace.mk 32 []) CAB_86))

def CAS_1191 : CStmt := (CStmt.mk 1191 (CStKind.ckAssign (CPlace.mk 31 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 32 [CPStep.cDeref])))))

def CAS_1192 : CStmt := (CStmt.mk 1192 (CStKind.ckStorageDead 34))

def CAS_1193 : CStmt := (CStmt.mk 1193 (CStKind.ckStorageDead 33))

def CAS_1194 : CStmt := (CStmt.mk 1194 CStKind.ckBorrowck)

def CAS_1195 : CStmt := (CStmt.mk 1195 (CStKind.ckStorageDead 32))

def CAS_1196 : CStmt := (CStmt.mk 1196 (CStKind.ckStorageLive 35))

def CAS_1197 : CStmt := (CStmt.mk 1197 (CStKind.ckStorageLive 36))

def CAS_1198 : CStmt := (CStmt.mk 1198 (CStKind.ckStorageLive 37))

end MirAlloc
