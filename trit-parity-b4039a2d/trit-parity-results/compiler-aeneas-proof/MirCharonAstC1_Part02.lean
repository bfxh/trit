import MirCharonAstC0
import MirCharonAstC1_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_273 : CStmt := (CStmt.mk 273 (CStKind.ckStorageLive 33))

def CAS_274 : CStmt := (CStmt.mk 274 (CStKind.ckAssign (CPlace.mk 33 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 1)]) CRefKind.crShared)))

def CAS_275 : CStmt := (CStmt.mk 275 (CStKind.ckStorageLive 34))

def CAS_276 : CStmt := (CStmt.mk 276 (CStKind.ckAssign (CPlace.mk 34 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 30 [])))))

def CAS_283 : CStmt := (CStmt.mk 283 (CStKind.ckStorageDead 3))

def CAS_284 : CStmt := (CStmt.mk 284 (CStKind.ckStorageDead 2))

def CAS_285 : CStmt := (CStmt.mk 285 (CStKind.ckStorageDead 1))

def CAS_286 : CStmt := (CStmt.mk 286 CStKind.ckUnwindTerminate)

def CAB_26 : CBlock := (CBlock.mk 57 [CAS_283, CAS_284, CAS_285, CAS_286])

def CAS_287 : CStmt := (CStmt.mk 287 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_26))

def CAS_294 : CStmt := (CStmt.mk 294 (CStKind.ckStorageDead 3))

def CAS_295 : CStmt := (CStmt.mk 295 (CStKind.ckStorageDead 2))

def CAS_296 : CStmt := (CStmt.mk 296 (CStKind.ckStorageDead 1))

def CAS_297 : CStmt := (CStmt.mk 297 CStKind.ckUnwindResume)

def CAB_25 : CBlock := (CBlock.mk 59 [CAS_287, CAS_294, CAS_295, CAS_296, CAS_297])

def CAS_298 : CStmt := (CStmt.mk 298 (CStKind.ckCall 32 [(COperand.coMove (CPlace.mk 33 [])), (COperand.coMove (CPlace.mk 34 []))] (CPlace.mk 32 []) CAB_25))

def CAS_299 : CStmt := (CStmt.mk 299 (CStKind.ckAssign (CPlace.mk 31 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 32 [CPStep.cDeref])))))

def CAS_300 : CStmt := (CStmt.mk 300 (CStKind.ckStorageDead 34))

def CAS_301 : CStmt := (CStmt.mk 301 (CStKind.ckStorageDead 33))

def CAS_302 : CStmt := (CStmt.mk 302 CStKind.ckBorrowck)

def CAS_303 : CStmt := (CStmt.mk 303 (CStKind.ckStorageDead 32))

def CAS_304 : CStmt := (CStmt.mk 304 (CStKind.ckStorageLive 35))

def CAS_305 : CStmt := (CStmt.mk 305 (CStKind.ckStorageLive 36))

def CAS_306 : CStmt := (CStmt.mk 306 (CStKind.ckStorageLive 37))

def CAS_307 : CStmt := (CStmt.mk 307 (CStKind.ckAssign (CPlace.mk 37 []) (CRValue.crRef (CPlace.mk 2 [CPStep.cDeref, (CPStep.cField (none) 1)]) CRefKind.crShared)))

def CAS_308 : CStmt := (CStmt.mk 308 (CStKind.ckStorageLive 38))

def CAS_309 : CStmt := (CStmt.mk 309 (CStKind.ckAssign (CPlace.mk 38 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 30 [])))))

def CAS_316 : CStmt := (CStmt.mk 316 (CStKind.ckStorageDead 3))

def CAS_317 : CStmt := (CStmt.mk 317 (CStKind.ckStorageDead 2))

def CAS_318 : CStmt := (CStmt.mk 318 (CStKind.ckStorageDead 1))

def CAS_319 : CStmt := (CStmt.mk 319 CStKind.ckUnwindTerminate)

def CAB_28 : CBlock := (CBlock.mk 61 [CAS_316, CAS_317, CAS_318, CAS_319])

def CAS_320 : CStmt := (CStmt.mk 320 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_28))

def CAS_327 : CStmt := (CStmt.mk 327 (CStKind.ckStorageDead 3))

def CAS_328 : CStmt := (CStmt.mk 328 (CStKind.ckStorageDead 2))

def CAS_329 : CStmt := (CStmt.mk 329 (CStKind.ckStorageDead 1))

def CAS_330 : CStmt := (CStmt.mk 330 CStKind.ckUnwindResume)

def CAB_27 : CBlock := (CBlock.mk 63 [CAS_320, CAS_327, CAS_328, CAS_329, CAS_330])

def CAS_331 : CStmt := (CStmt.mk 331 (CStKind.ckCall 32 [(COperand.coMove (CPlace.mk 37 [])), (COperand.coMove (CPlace.mk 38 []))] (CPlace.mk 36 []) CAB_27))

def CAS_332 : CStmt := (CStmt.mk 332 (CStKind.ckAssign (CPlace.mk 35 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 36 [CPStep.cDeref])))))

def CAS_333 : CStmt := (CStmt.mk 333 (CStKind.ckStorageDead 38))

def CAS_334 : CStmt := (CStmt.mk 334 (CStKind.ckStorageDead 37))

def CAS_335 : CStmt := (CStmt.mk 335 CStKind.ckBorrowck)

def CAS_336 : CStmt := (CStmt.mk 336 (CStKind.ckStorageDead 36))

def CAS_337 : CStmt := (CStmt.mk 337 (CStKind.ckStorageLive 39))

def CAS_338 : CStmt := (CStmt.mk 338 (CStKind.ckStorageLive 40))

def CAS_339 : CStmt := (CStmt.mk 339 (CStKind.ckStorageLive 41))

def CAS_340 : CStmt := (CStmt.mk 340 (CStKind.ckAssign (CPlace.mk 41 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) CRefKind.crShared)))

def CAS_347 : CStmt := (CStmt.mk 347 (CStKind.ckStorageDead 3))

def CAS_348 : CStmt := (CStmt.mk 348 (CStKind.ckStorageDead 2))

def CAS_349 : CStmt := (CStmt.mk 349 (CStKind.ckStorageDead 1))

def CAS_350 : CStmt := (CStmt.mk 350 CStKind.ckUnwindTerminate)

def CAB_30 : CBlock := (CBlock.mk 65 [CAS_347, CAS_348, CAS_349, CAS_350])

def CAS_351 : CStmt := (CStmt.mk 351 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_30))

def CAS_358 : CStmt := (CStmt.mk 358 (CStKind.ckStorageDead 3))

def CAS_359 : CStmt := (CStmt.mk 359 (CStKind.ckStorageDead 2))

def CAS_360 : CStmt := (CStmt.mk 360 (CStKind.ckStorageDead 1))

def CAS_361 : CStmt := (CStmt.mk 361 CStKind.ckUnwindResume)

def CAB_29 : CBlock := (CBlock.mk 67 [CAS_351, CAS_358, CAS_359, CAS_360, CAS_361])

def CAS_362 : CStmt := (CStmt.mk 362 (CStKind.ckCall 33 [(COperand.coMove (CPlace.mk 41 []))] (CPlace.mk 40 []) CAB_29))

end MirAlloc
