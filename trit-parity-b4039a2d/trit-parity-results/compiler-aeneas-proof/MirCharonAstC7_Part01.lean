import MirCharonAstC6

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1199 : CStmt := (CStmt.mk 1199 (CStKind.ckAssign (CPlace.mk 37 []) (CRValue.crRef (CPlace.mk 2 [CPStep.cDeref, (CPStep.cField (none) 1)]) CRefKind.crShared)))

def CAS_1200 : CStmt := (CStmt.mk 1200 (CStKind.ckStorageLive 38))

def CAS_1201 : CStmt := (CStmt.mk 1201 (CStKind.ckAssign (CPlace.mk 38 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 30 [])))))

def CAS_1208 : CStmt := (CStmt.mk 1208 (CStKind.ckStorageDead 3))

def CAS_1209 : CStmt := (CStmt.mk 1209 (CStKind.ckStorageDead 2))

def CAS_1210 : CStmt := (CStmt.mk 1210 (CStKind.ckStorageDead 1))

def CAS_1211 : CStmt := (CStmt.mk 1211 CStKind.ckUnwindTerminate)

def CAB_89 : CBlock := (CBlock.mk 224 [CAS_1208, CAS_1209, CAS_1210, CAS_1211])

def CAS_1212 : CStmt := (CStmt.mk 1212 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_89))

def CAS_1219 : CStmt := (CStmt.mk 1219 (CStKind.ckStorageDead 3))

def CAS_1220 : CStmt := (CStmt.mk 1220 (CStKind.ckStorageDead 2))

def CAS_1221 : CStmt := (CStmt.mk 1221 (CStKind.ckStorageDead 1))

def CAS_1222 : CStmt := (CStmt.mk 1222 CStKind.ckUnwindResume)

def CAB_88 : CBlock := (CBlock.mk 226 [CAS_1212, CAS_1219, CAS_1220, CAS_1221, CAS_1222])

def CAS_1223 : CStmt := (CStmt.mk 1223 (CStKind.ckCall 32 [(COperand.coMove (CPlace.mk 37 [])), (COperand.coMove (CPlace.mk 38 []))] (CPlace.mk 36 []) CAB_88))

def CAS_1224 : CStmt := (CStmt.mk 1224 (CStKind.ckAssign (CPlace.mk 35 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 36 [CPStep.cDeref])))))

def CAS_1225 : CStmt := (CStmt.mk 1225 (CStKind.ckStorageDead 38))

def CAS_1226 : CStmt := (CStmt.mk 1226 (CStKind.ckStorageDead 37))

def CAS_1227 : CStmt := (CStmt.mk 1227 CStKind.ckBorrowck)

def CAS_1228 : CStmt := (CStmt.mk 1228 (CStKind.ckStorageDead 36))

def CAS_1229 : CStmt := (CStmt.mk 1229 (CStKind.ckStorageLive 39))

def CAS_1230 : CStmt := (CStmt.mk 1230 (CStKind.ckStorageLive 40))

def CAS_1231 : CStmt := (CStmt.mk 1231 (CStKind.ckStorageLive 41))

def CAS_1232 : CStmt := (CStmt.mk 1232 (CStKind.ckAssign (CPlace.mk 41 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) CRefKind.crShared)))

def CAS_1239 : CStmt := (CStmt.mk 1239 (CStKind.ckStorageDead 3))

def CAS_1240 : CStmt := (CStmt.mk 1240 (CStKind.ckStorageDead 2))

def CAS_1241 : CStmt := (CStmt.mk 1241 (CStKind.ckStorageDead 1))

def CAS_1242 : CStmt := (CStmt.mk 1242 CStKind.ckUnwindTerminate)

def CAB_91 : CBlock := (CBlock.mk 228 [CAS_1239, CAS_1240, CAS_1241, CAS_1242])

def CAS_1243 : CStmt := (CStmt.mk 1243 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_91))

def CAS_1250 : CStmt := (CStmt.mk 1250 (CStKind.ckStorageDead 3))

def CAS_1251 : CStmt := (CStmt.mk 1251 (CStKind.ckStorageDead 2))

def CAS_1252 : CStmt := (CStmt.mk 1252 (CStKind.ckStorageDead 1))

def CAS_1253 : CStmt := (CStmt.mk 1253 CStKind.ckUnwindResume)

def CAB_90 : CBlock := (CBlock.mk 230 [CAS_1243, CAS_1250, CAS_1251, CAS_1252, CAS_1253])

def CAS_1254 : CStmt := (CStmt.mk 1254 (CStKind.ckCall 33 [(COperand.coMove (CPlace.mk 41 []))] (CPlace.mk 40 []) CAB_90))

def CAS_1255 : CStmt := (CStmt.mk 1255 (CStKind.ckStorageDead 41))

def CAS_1256 : CStmt := (CStmt.mk 1256 (CStKind.ckStorageLive 42))

def CAS_1257 : CStmt := (CStmt.mk 1257 (CStKind.ckStorageLive 43))

def CAS_1258 : CStmt := (CStmt.mk 1258 (CStKind.ckAssign (CPlace.mk 43 []) (CRValue.crRef (CPlace.mk 30 []) CRefKind.crShared)))

def CAS_1259 : CStmt := (CStmt.mk 1259 (CStKind.ckAssign (CPlace.mk 42 []) (CRValue.crAggregate 15 false (none : Option Nat) [(COperand.coMove (CPlace.mk 43 []))])))

def CAS_1260 : CStmt := (CStmt.mk 1260 (CStKind.ckStorageDead 43))

def CAS_1267 : CStmt := (CStmt.mk 1267 (CStKind.ckStorageDead 3))

def CAS_1268 : CStmt := (CStmt.mk 1268 (CStKind.ckStorageDead 2))

def CAS_1269 : CStmt := (CStmt.mk 1269 (CStKind.ckStorageDead 1))

def CAS_1270 : CStmt := (CStmt.mk 1270 CStKind.ckUnwindTerminate)

def CAB_93 : CBlock := (CBlock.mk 232 [CAS_1267, CAS_1268, CAS_1269, CAS_1270])

def CAS_1271 : CStmt := (CStmt.mk 1271 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_93))

def CAS_1278 : CStmt := (CStmt.mk 1278 (CStKind.ckStorageDead 3))

def CAS_1279 : CStmt := (CStmt.mk 1279 (CStKind.ckStorageDead 2))

def CAS_1280 : CStmt := (CStmt.mk 1280 (CStKind.ckStorageDead 1))

def CAS_1281 : CStmt := (CStmt.mk 1281 CStKind.ckUnwindResume)

def CAB_92 : CBlock := (CBlock.mk 234 [CAS_1271, CAS_1278, CAS_1279, CAS_1280, CAS_1281])

def CAS_1282 : CStmt := (CStmt.mk 1282 (CStKind.ckCall 35 [(COperand.coMove (CPlace.mk 40 [])), (COperand.coConst (CConstVal.cIntC 0)), (COperand.coMove (CPlace.mk 42 []))] (CPlace.mk 39 []) CAB_92))

def CAS_1283 : CStmt := (CStmt.mk 1283 (CStKind.ckStorageDead 42))

def CAS_1284 : CStmt := (CStmt.mk 1284 (CStKind.ckStorageDead 40))

def CAS_1285 : CStmt := (CStmt.mk 1285 CStKind.ckBorrowck)

def CAS_1286 : CStmt := (CStmt.mk 1286 (CStKind.ckStorageLive 44))

def CAS_1287 : CStmt := (CStmt.mk 1287 (CStKind.ckStorageLive 45))

def CAS_1288 : CStmt := (CStmt.mk 1288 (CStKind.ckStorageLive 46))

end MirAlloc
