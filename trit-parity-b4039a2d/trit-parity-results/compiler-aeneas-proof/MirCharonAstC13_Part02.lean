import MirCharonAstC12
import MirCharonAstC13_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_2103 : CStmt := (CStmt.mk 2103 CStKind.ckUnwindResume)

def CAB_162 : CBlock := (CBlock.mk 430 [CAS_2100, CAS_2101, CAS_2102, CAS_2103])

def CAS_2104 : CStmt := (CStmt.mk 2104 (CStKind.ckCall 32 [(COperand.coMove (CPlace.mk 5 [])), (COperand.coMove (CPlace.mk 6 []))] (CPlace.mk 4 []) CAB_162))

def CAS_2105 : CStmt := (CStmt.mk 2105 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 4 [CPStep.cDeref])))))

def CAS_2106 : CStmt := (CStmt.mk 2106 (CStKind.ckStorageDead 6))

def CAS_2107 : CStmt := (CStmt.mk 2107 (CStKind.ckStorageDead 5))

def CAS_2108 : CStmt := (CStmt.mk 2108 (CStKind.ckStorageDead 4))

def CAS_2109 : CStmt := (CStmt.mk 2109 (CStKind.ckStorageDead 3))

def CAS_2110 : CStmt := (CStmt.mk 2110 (CStKind.ckStorageDead 2))

def CAS_2111 : CStmt := (CStmt.mk 2111 (CStKind.ckStorageDead 1))

def CAS_2112 : CStmt := (CStmt.mk 2112 CStKind.ckReturn)

def CAB_161 : CBlock := (CBlock.mk 433 [CAS_2092, CAS_2093, CAS_2094, CAS_2095, CAS_2096, CAS_2097, CAS_2098, CAS_2099, CAS_2104, CAS_2105, CAS_2106, CAS_2107, CAS_2108, CAS_2109, CAS_2110, CAS_2111, CAS_2112])

def charonAst_did156 : CBody := (CBody.mk 2 CAB_161)

def CAS_2113 : CStmt := (CStmt.mk 2113 (CStKind.ckStorageLive 0))

def CAS_2114 : CStmt := (CStmt.mk 2114 (CStKind.ckStorageLive 3))

def CAS_2115 : CStmt := (CStmt.mk 2115 (CStKind.ckAssign (CPlace.mk 3 []) (CRValue.crUse (COperand.coMove (CPlace.mk 2 [(CPStep.cField (none) 0)])))))

def CAS_2116 : CStmt := (CStmt.mk 2116 (CStKind.ckStorageLive 4))

def CAS_2117 : CStmt := (CStmt.mk 2117 (CStKind.ckAssign (CPlace.mk 4 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 3 [CPStep.cDeref])))))

def CAS_2118 : CStmt := (CStmt.mk 2118 (CStKind.ckStorageLive 5))

def CAS_2119 : CStmt := (CStmt.mk 2119 (CStKind.ckAssign (CPlace.mk 5 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 4 [])))))

def CAS_2120 : CStmt := (CStmt.mk 2120 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crBinary CBOp.cbEq (COperand.coMove (CPlace.mk 5 [])) (COperand.coConst (CConstVal.cIntC 0)))))

def CAS_2121 : CStmt := (CStmt.mk 2121 (CStKind.ckStorageDead 5))

def CAS_2122 : CStmt := (CStmt.mk 2122 (CStKind.ckStorageDead 4))

def CAS_2123 : CStmt := (CStmt.mk 2123 (CStKind.ckStorageDead 3))

def CAS_2124 : CStmt := (CStmt.mk 2124 (CStKind.ckStorageDead 2))

def CAS_2125 : CStmt := (CStmt.mk 2125 (CStKind.ckStorageDead 1))

def CAS_2126 : CStmt := (CStmt.mk 2126 CStKind.ckReturn)

def CAB_163 : CBlock := (CBlock.mk 435 [CAS_2113, CAS_2114, CAS_2115, CAS_2116, CAS_2117, CAS_2118, CAS_2119, CAS_2120, CAS_2121, CAS_2122, CAS_2123, CAS_2124, CAS_2125, CAS_2126])

def charonAst_did191 : CBody := (CBody.mk 2 CAB_163)

def CAS_2127 : CStmt := (CStmt.mk 2127 (CStKind.ckStorageLive 0))

def CAS_2128 : CStmt := (CStmt.mk 2128 (CStKind.ckStorageLive 3))

def CAS_2129 : CStmt := (CStmt.mk 2129 (CStKind.ckAssign (CPlace.mk 3 []) (CRValue.crRef (CPlace.mk 1 []) CRefKind.crMut)))

def CAS_2130 : CStmt := (CStmt.mk 2130 (CStKind.ckStorageDead 3))

def CAS_2131 : CStmt := (CStmt.mk 2131 (CStKind.ckStorageDead 2))

def CAS_2132 : CStmt := (CStmt.mk 2132 (CStKind.ckStorageDead 1))

def CAS_2133 : CStmt := (CStmt.mk 2133 CStKind.ckUnwindResume)

def CAB_165 : CBlock := (CBlock.mk 437 [CAS_2130, CAS_2131, CAS_2132, CAS_2133])

def CAS_2134 : CStmt := (CStmt.mk 2134 (CStKind.ckCall 191 [(COperand.coMove (CPlace.mk 3 [])), (COperand.coMove (CPlace.mk 2 []))] (CPlace.mk 0 []) CAB_165))

def CAS_2135 : CStmt := (CStmt.mk 2135 (CStKind.ckStorageDead 3))

def CAS_2136 : CStmt := (CStmt.mk 2136 (CStKind.ckStorageDead 2))

def CAS_2137 : CStmt := (CStmt.mk 2137 (CStKind.ckStorageDead 1))

def CAS_2138 : CStmt := (CStmt.mk 2138 CStKind.ckReturn)

def CAB_164 : CBlock := (CBlock.mk 440 [CAS_2127, CAS_2128, CAS_2129, CAS_2134, CAS_2135, CAS_2136, CAS_2137, CAS_2138])

def charonAst_did212 : CBody := (CBody.mk 2 CAB_164)

end MirAlloc
