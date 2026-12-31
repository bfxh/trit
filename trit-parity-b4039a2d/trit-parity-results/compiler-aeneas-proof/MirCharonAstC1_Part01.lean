import MirCharonAstC0

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_182 : CStmt := (CStmt.mk 182 (CStKind.ckStorageLive 23))

def CAS_183 : CStmt := (CStmt.mk 183 (CStKind.ckStorageLive 24))

def CAS_184 : CStmt := (CStmt.mk 184 (CStKind.ckStorageLive 25))

def CAS_185 : CStmt := (CStmt.mk 185 (CStKind.ckAssign (CPlace.mk 25 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 1)]) CRefKind.crShared)))

def CAS_192 : CStmt := (CStmt.mk 192 (CStKind.ckStorageDead 3))

def CAS_193 : CStmt := (CStmt.mk 193 (CStKind.ckStorageDead 2))

def CAS_194 : CStmt := (CStmt.mk 194 (CStKind.ckStorageDead 1))

def CAS_195 : CStmt := (CStmt.mk 195 CStKind.ckUnwindTerminate)

def CAB_17 : CBlock := (CBlock.mk 41 [CAS_192, CAS_193, CAS_194, CAS_195])

def CAS_196 : CStmt := (CStmt.mk 196 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_17))

def CAS_203 : CStmt := (CStmt.mk 203 (CStKind.ckStorageDead 3))

def CAS_204 : CStmt := (CStmt.mk 204 (CStKind.ckStorageDead 2))

def CAS_205 : CStmt := (CStmt.mk 205 (CStKind.ckStorageDead 1))

def CAS_206 : CStmt := (CStmt.mk 206 CStKind.ckUnwindResume)

def CAB_16 : CBlock := (CBlock.mk 43 [CAS_196, CAS_203, CAS_204, CAS_205, CAS_206])

def CAS_207 : CStmt := (CStmt.mk 207 (CStKind.ckCall 28 [(COperand.coMove (CPlace.mk 25 []))] (CPlace.mk 24 []) CAB_16))

def CAS_208 : CStmt := (CStmt.mk 208 (CStKind.ckStorageDead 25))

def CAS_209 : CStmt := (CStmt.mk 209 (CStKind.ckAssign (CPlace.mk 23 []) (CRValue.crAggregate 1 false (none : Option Nat) [(COperand.coConst (CConstVal.cIntC 0)), (COperand.coMove (CPlace.mk 24 []))])))

def CAS_210 : CStmt := (CStmt.mk 210 (CStKind.ckStorageDead 24))

def CAS_217 : CStmt := (CStmt.mk 217 (CStKind.ckStorageDead 3))

def CAS_218 : CStmt := (CStmt.mk 218 (CStKind.ckStorageDead 2))

def CAS_219 : CStmt := (CStmt.mk 219 (CStKind.ckStorageDead 1))

def CAS_220 : CStmt := (CStmt.mk 220 CStKind.ckUnwindTerminate)

def CAB_19 : CBlock := (CBlock.mk 45 [CAS_217, CAS_218, CAS_219, CAS_220])

def CAS_221 : CStmt := (CStmt.mk 221 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_19))

def CAS_228 : CStmt := (CStmt.mk 228 (CStKind.ckStorageDead 3))

def CAS_229 : CStmt := (CStmt.mk 229 (CStKind.ckStorageDead 2))

def CAS_230 : CStmt := (CStmt.mk 230 (CStKind.ckStorageDead 1))

def CAS_231 : CStmt := (CStmt.mk 231 CStKind.ckUnwindResume)

def CAB_18 : CBlock := (CBlock.mk 47 [CAS_221, CAS_228, CAS_229, CAS_230, CAS_231])

def CAS_232 : CStmt := (CStmt.mk 232 (CStKind.ckCall 30 [(COperand.coMove (CPlace.mk 23 []))] (CPlace.mk 22 []) CAB_18))

def CAS_233 : CStmt := (CStmt.mk 233 (CStKind.ckStorageDead 23))

def CAS_234 : CStmt := (CStmt.mk 234 (CStKind.ckStorageLive 26))

def CAS_235 : CStmt := (CStmt.mk 235 (CStKind.ckAssign (CPlace.mk 26 []) (CRValue.crUse (COperand.coMove (CPlace.mk 22 [])))))

def CAS_237 : CStmt := (CStmt.mk 237 (CStKind.ckStorageLive 27))

def CAS_238 : CStmt := (CStmt.mk 238 (CStKind.ckStorageLive 28))

def CAS_239 : CStmt := (CStmt.mk 239 (CStKind.ckStorageLive 29))

def CAS_240 : CStmt := (CStmt.mk 240 (CStKind.ckAssign (CPlace.mk 29 []) (CRValue.crRef (CPlace.mk 26 []) CRefKind.crMut)))

def CAS_241 : CStmt := (CStmt.mk 241 (CStKind.ckAssign (CPlace.mk 28 []) (CRValue.crRef (CPlace.mk 29 [CPStep.cDeref]) CRefKind.crTwoPhaseMut)))

def CAS_248 : CStmt := (CStmt.mk 248 (CStKind.ckStorageDead 3))

def CAS_249 : CStmt := (CStmt.mk 249 (CStKind.ckStorageDead 2))

def CAS_250 : CStmt := (CStmt.mk 250 (CStKind.ckStorageDead 1))

def CAS_251 : CStmt := (CStmt.mk 251 CStKind.ckUnwindTerminate)

def CAB_22 : CBlock := (CBlock.mk 49 [CAS_248, CAS_249, CAS_250, CAS_251])

def CAS_252 : CStmt := (CStmt.mk 252 (CStKind.ckDrop (CPlace.mk 17 []) 49 CAB_22))

def CAS_259 : CStmt := (CStmt.mk 259 (CStKind.ckStorageDead 3))

def CAS_260 : CStmt := (CStmt.mk 260 (CStKind.ckStorageDead 2))

def CAS_261 : CStmt := (CStmt.mk 261 (CStKind.ckStorageDead 1))

def CAS_262 : CStmt := (CStmt.mk 262 CStKind.ckUnwindResume)

def CAB_21 : CBlock := (CBlock.mk 51 [CAS_252, CAS_259, CAS_260, CAS_261, CAS_262])

def CAS_263 : CStmt := (CStmt.mk 263 (CStKind.ckCall 31 [(COperand.coMove (CPlace.mk 28 []))] (CPlace.mk 27 []) CAB_21))

def CAS_264 : CStmt := (CStmt.mk 264 (CStKind.ckStorageDead 28))

def CAS_266 : CStmt := (CStmt.mk 266 (CStKind.ckBreak 0))

def CAB_23 : CBlock := (CBlock.mk 52 [CAS_266])

def CAB_24 : CBlock := (CBlock.mk 53 [])

def CAS_268 : CStmt := (CStmt.mk 268 (CStKind.ckSwitch (CScrutinee.csDisc (CPlace.mk 27 [])) [(Prod.mk (CPat.cpDisc 5 0) 0), (Prod.mk (CPat.cpDisc 5 1) 1)] (none : Option Nat) [CAB_23, CAB_24]))

def CAS_269 : CStmt := (CStmt.mk 269 (CStKind.ckStorageLive 30))

def CAS_270 : CStmt := (CStmt.mk 270 (CStKind.ckAssign (CPlace.mk 30 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 27 [(CPStep.cField (some 1) 0)])))))

def CAS_271 : CStmt := (CStmt.mk 271 (CStKind.ckStorageLive 31))

def CAS_272 : CStmt := (CStmt.mk 272 (CStKind.ckStorageLive 32))

end MirAlloc
