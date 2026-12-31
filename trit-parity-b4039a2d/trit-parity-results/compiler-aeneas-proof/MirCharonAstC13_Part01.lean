import MirCharonAstC12

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def charonAst_did40 : CBody := (CBody.mk 2 CAB_155)

def CAS_2050 : CStmt := (CStmt.mk 2050 (CStKind.ckStorageLive 0))

def CAS_2051 : CStmt := (CStmt.mk 2051 (CStKind.ckStorageLive 3))

def CAS_2052 : CStmt := (CStmt.mk 2052 (CStKind.ckAssign (CPlace.mk 3 []) (CRValue.crUse (COperand.coMove (CPlace.mk 2 [(CPStep.cField (none) 0)])))))

def CAS_2053 : CStmt := (CStmt.mk 2053 (CStKind.ckStorageLive 4))

def CAS_2054 : CStmt := (CStmt.mk 2054 (CStKind.ckStorageLive 5))

def CAS_2055 : CStmt := (CStmt.mk 2055 (CStKind.ckAssign (CPlace.mk 5 []) (CRValue.crRef (CPlace.mk 3 [CPStep.cDeref]) CRefKind.crShared)))

def CAS_2056 : CStmt := (CStmt.mk 2056 (CStKind.ckStorageLive 6))

def CAS_2057 : CStmt := (CStmt.mk 2057 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [(CPStep.cField (none) 0), CPStep.cDeref])))))

def CAS_2058 : CStmt := (CStmt.mk 2058 (CStKind.ckStorageDead 3))

def CAS_2059 : CStmt := (CStmt.mk 2059 (CStKind.ckStorageDead 2))

def CAS_2060 : CStmt := (CStmt.mk 2060 (CStKind.ckStorageDead 1))

def CAS_2061 : CStmt := (CStmt.mk 2061 CStKind.ckUnwindResume)

def CAB_158 : CBlock := (CBlock.mk 420 [CAS_2058, CAS_2059, CAS_2060, CAS_2061])

def CAS_2062 : CStmt := (CStmt.mk 2062 (CStKind.ckCall 32 [(COperand.coMove (CPlace.mk 5 [])), (COperand.coMove (CPlace.mk 6 []))] (CPlace.mk 4 []) CAB_158))

def CAS_2063 : CStmt := (CStmt.mk 2063 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 4 [CPStep.cDeref])))))

def CAS_2064 : CStmt := (CStmt.mk 2064 (CStKind.ckStorageDead 6))

def CAS_2065 : CStmt := (CStmt.mk 2065 (CStKind.ckStorageDead 5))

def CAS_2066 : CStmt := (CStmt.mk 2066 (CStKind.ckStorageDead 4))

def CAS_2067 : CStmt := (CStmt.mk 2067 (CStKind.ckStorageDead 3))

def CAS_2068 : CStmt := (CStmt.mk 2068 (CStKind.ckStorageDead 2))

def CAS_2069 : CStmt := (CStmt.mk 2069 (CStKind.ckStorageDead 1))

def CAS_2070 : CStmt := (CStmt.mk 2070 CStKind.ckReturn)

def CAB_157 : CBlock := (CBlock.mk 423 [CAS_2050, CAS_2051, CAS_2052, CAS_2053, CAS_2054, CAS_2055, CAS_2056, CAS_2057, CAS_2062, CAS_2063, CAS_2064, CAS_2065, CAS_2066, CAS_2067, CAS_2068, CAS_2069, CAS_2070])

def charonAst_did41 : CBody := (CBody.mk 2 CAB_157)

def CAS_2071 : CStmt := (CStmt.mk 2071 (CStKind.ckStorageLive 0))

def CAS_2072 : CStmt := (CStmt.mk 2072 (CStKind.ckStorageLive 3))

def CAS_2073 : CStmt := (CStmt.mk 2073 (CStKind.ckAssign (CPlace.mk 3 []) (CRValue.crUse (COperand.coMove (CPlace.mk 2 [(CPStep.cField (none) 0)])))))

def CAS_2074 : CStmt := (CStmt.mk 2074 (CStKind.ckStorageLive 4))

def CAS_2075 : CStmt := (CStmt.mk 2075 (CStKind.ckStorageLive 5))

def CAS_2076 : CStmt := (CStmt.mk 2076 (CStKind.ckAssign (CPlace.mk 5 []) (CRValue.crRef (CPlace.mk 3 [CPStep.cDeref]) CRefKind.crShared)))

def CAS_2077 : CStmt := (CStmt.mk 2077 (CStKind.ckStorageLive 6))

def CAS_2078 : CStmt := (CStmt.mk 2078 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [(CPStep.cField (none) 0), CPStep.cDeref])))))

def CAS_2079 : CStmt := (CStmt.mk 2079 (CStKind.ckStorageDead 3))

def CAS_2080 : CStmt := (CStmt.mk 2080 (CStKind.ckStorageDead 2))

def CAS_2081 : CStmt := (CStmt.mk 2081 (CStKind.ckStorageDead 1))

def CAS_2082 : CStmt := (CStmt.mk 2082 CStKind.ckUnwindResume)

def CAB_160 : CBlock := (CBlock.mk 425 [CAS_2079, CAS_2080, CAS_2081, CAS_2082])

def CAS_2083 : CStmt := (CStmt.mk 2083 (CStKind.ckCall 32 [(COperand.coMove (CPlace.mk 5 [])), (COperand.coMove (CPlace.mk 6 []))] (CPlace.mk 4 []) CAB_160))

def CAS_2084 : CStmt := (CStmt.mk 2084 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 4 [CPStep.cDeref])))))

def CAS_2085 : CStmt := (CStmt.mk 2085 (CStKind.ckStorageDead 6))

def CAS_2086 : CStmt := (CStmt.mk 2086 (CStKind.ckStorageDead 5))

def CAS_2087 : CStmt := (CStmt.mk 2087 (CStKind.ckStorageDead 4))

def CAS_2088 : CStmt := (CStmt.mk 2088 (CStKind.ckStorageDead 3))

def CAS_2089 : CStmt := (CStmt.mk 2089 (CStKind.ckStorageDead 2))

def CAS_2090 : CStmt := (CStmt.mk 2090 (CStKind.ckStorageDead 1))

def CAS_2091 : CStmt := (CStmt.mk 2091 CStKind.ckReturn)

def CAB_159 : CBlock := (CBlock.mk 428 [CAS_2071, CAS_2072, CAS_2073, CAS_2074, CAS_2075, CAS_2076, CAS_2077, CAS_2078, CAS_2083, CAS_2084, CAS_2085, CAS_2086, CAS_2087, CAS_2088, CAS_2089, CAS_2090, CAS_2091])

def charonAst_did155 : CBody := (CBody.mk 2 CAB_159)

def CAS_2092 : CStmt := (CStmt.mk 2092 (CStKind.ckStorageLive 0))

def CAS_2093 : CStmt := (CStmt.mk 2093 (CStKind.ckStorageLive 3))

def CAS_2094 : CStmt := (CStmt.mk 2094 (CStKind.ckAssign (CPlace.mk 3 []) (CRValue.crUse (COperand.coMove (CPlace.mk 2 [(CPStep.cField (none) 0)])))))

def CAS_2095 : CStmt := (CStmt.mk 2095 (CStKind.ckStorageLive 4))

def CAS_2096 : CStmt := (CStmt.mk 2096 (CStKind.ckStorageLive 5))

def CAS_2097 : CStmt := (CStmt.mk 2097 (CStKind.ckAssign (CPlace.mk 5 []) (CRValue.crRef (CPlace.mk 3 [CPStep.cDeref]) CRefKind.crShared)))

def CAS_2098 : CStmt := (CStmt.mk 2098 (CStKind.ckStorageLive 6))

def CAS_2099 : CStmt := (CStmt.mk 2099 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [(CPStep.cField (none) 0), CPStep.cDeref])))))

def CAS_2100 : CStmt := (CStmt.mk 2100 (CStKind.ckStorageDead 3))

def CAS_2101 : CStmt := (CStmt.mk 2101 (CStKind.ckStorageDead 2))

def CAS_2102 : CStmt := (CStmt.mk 2102 (CStKind.ckStorageDead 1))

end MirAlloc
