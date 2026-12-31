import MirCharonAstC11

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1944 : CStmt := (CStmt.mk 1944 (CStKind.ckStorageDead 2))

def CAS_1945 : CStmt := (CStmt.mk 1945 (CStKind.ckStorageDead 1))

def CAS_1946 : CStmt := (CStmt.mk 1946 CStKind.ckUnwindResume)

def CAB_142 : CBlock := (CBlock.mk 376 [CAS_1939, CAS_1943, CAS_1944, CAS_1945, CAS_1946])

def CAS_1947 : CStmt := (CStmt.mk 1947 (CStKind.ckDrop (CPlace.mk 12 []) 148 CAB_142))

def CAS_1948 : CStmt := (CStmt.mk 1948 (CStKind.ckStorageDead 12))

def CAS_1949 : CStmt := (CStmt.mk 1949 (CStKind.ckAssign (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) (CRValue.crUse (COperand.coMove (CPlace.mk 11 [])))))

def CAS_1950 : CStmt := (CStmt.mk 1950 (CStKind.ckStorageDead 2))

def CAS_1951 : CStmt := (CStmt.mk 1951 (CStKind.ckStorageDead 1))

def CAS_1952 : CStmt := (CStmt.mk 1952 CStKind.ckUnwindTerminate)

def CAB_146 : CBlock := (CBlock.mk 378 [CAS_1950, CAS_1951, CAS_1952])

def CAS_1953 : CStmt := (CStmt.mk 1953 (CStKind.ckDrop (CPlace.mk 11 []) 49 CAB_146))

def CAS_1954 : CStmt := (CStmt.mk 1954 (CStKind.ckStorageDead 2))

def CAS_1955 : CStmt := (CStmt.mk 1955 (CStKind.ckStorageDead 1))

def CAS_1956 : CStmt := (CStmt.mk 1956 CStKind.ckUnwindTerminate)

def CAB_147 : CBlock := (CBlock.mk 380 [CAS_1954, CAS_1955, CAS_1956])

def CAS_1957 : CStmt := (CStmt.mk 1957 (CStKind.ckDrop (CPlace.mk 2 []) 148 CAB_147))

def CAS_1958 : CStmt := (CStmt.mk 1958 (CStKind.ckStorageDead 2))

def CAS_1959 : CStmt := (CStmt.mk 1959 (CStKind.ckStorageDead 1))

def CAS_1960 : CStmt := (CStmt.mk 1960 CStKind.ckUnwindResume)

def CAB_145 : CBlock := (CBlock.mk 383 [CAS_1949, CAS_1953, CAS_1957, CAS_1958, CAS_1959, CAS_1960])

def CAS_1961 : CStmt := (CStmt.mk 1961 (CStKind.ckDrop (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) 49 CAB_145))

def CAS_1962 : CStmt := (CStmt.mk 1962 (CStKind.ckAssign (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) (CRValue.crUse (COperand.coMove (CPlace.mk 11 [])))))

def CAS_1963 : CStmt := (CStmt.mk 1963 (CStKind.ckStorageDead 2))

def CAS_1964 : CStmt := (CStmt.mk 1964 (CStKind.ckStorageDead 1))

def CAS_1965 : CStmt := (CStmt.mk 1965 CStKind.ckUnwindTerminate)

def CAB_149 : CBlock := (CBlock.mk 385 [CAS_1963, CAS_1964, CAS_1965])

def CAS_1966 : CStmt := (CStmt.mk 1966 (CStKind.ckDrop (CPlace.mk 2 []) 148 CAB_149))

def CAS_1967 : CStmt := (CStmt.mk 1967 (CStKind.ckStorageDead 2))

def CAS_1968 : CStmt := (CStmt.mk 1968 (CStKind.ckStorageDead 1))

def CAS_1969 : CStmt := (CStmt.mk 1969 CStKind.ckUnwindResume)

def CAB_148 : CBlock := (CBlock.mk 387 [CAS_1966, CAS_1967, CAS_1968, CAS_1969])

def CAS_1970 : CStmt := (CStmt.mk 1970 (CStKind.ckDrop (CPlace.mk 11 []) 49 CAB_148))

def CAS_1971 : CStmt := (CStmt.mk 1971 (CStKind.ckStorageDead 11))

def CAS_1972 : CStmt := (CStmt.mk 1972 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crAggregate 0 true (none : Option Nat) [])))

def CAB_141 : CBlock := (CBlock.mk 392 [CAS_1928, CAS_1929, CAS_1930, CAS_1931, CAS_1932, CAS_1933, CAS_1934, CAS_1935, CAS_1947, CAS_1948, CAS_1961, CAS_1962, CAS_1970, CAS_1971, CAS_1972])

def CAS_1974 : CStmt := (CStmt.mk 1974 (CStKind.ckSwitch (CScrutinee.csVal (COperand.coMove (CPlace.mk 3 []))) [(Prod.mk (CPat.cpBool false) 1)] ((some 0) : Option Nat) [CAB_135, CAB_141]))

def CAS_1975 : CStmt := (CStmt.mk 1975 (CStKind.ckStorageDead 3))

def CAS_1976 : CStmt := (CStmt.mk 1976 (CStKind.ckStorageDead 2))

def CAS_1977 : CStmt := (CStmt.mk 1977 (CStKind.ckStorageDead 1))

def CAS_1978 : CStmt := (CStmt.mk 1978 CStKind.ckUnwindResume)

def CAB_150 : CBlock := (CBlock.mk 395 [CAS_1976, CAS_1977, CAS_1978])

def CAS_1979 : CStmt := (CStmt.mk 1979 (CStKind.ckDrop (CPlace.mk 2 []) 148 CAB_150))

def CAS_1980 : CStmt := (CStmt.mk 1980 (CStKind.ckStorageDead 2))

def CAS_1981 : CStmt := (CStmt.mk 1981 (CStKind.ckStorageDead 1))

def CAS_1982 : CStmt := (CStmt.mk 1982 CStKind.ckReturn)

def CAB_128 : CBlock := (CBlock.mk 401 [CAS_1859, CAS_1860, CAS_1861, CAS_1862, CAS_1863, CAS_1864, CAS_1865, CAS_1866, CAS_1874, CAS_1875, CAS_1876, CAS_1884, CAS_1885, CAS_1886, CAS_1887, CAS_1888, CAS_1896, CAS_1974, CAS_1975, CAS_1979, CAS_1980, CAS_1981, CAS_1982])

def charonAst_did34 : CBody := (CBody.mk 2 CAB_128)

def CAS_1983 : CStmt := (CStmt.mk 1983 (CStKind.ckStorageLive 0))

def CAS_1984 : CStmt := (CStmt.mk 1984 (CStKind.ckStorageLive 9))

def CAS_1985 : CStmt := (CStmt.mk 1985 (CStKind.ckStorageLive 4))

def CAS_1986 : CStmt := (CStmt.mk 1986 (CStKind.ckStorageLive 5))

def CAS_1987 : CStmt := (CStmt.mk 1987 (CStKind.ckAssign (CPlace.mk 5 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 2 [])))))

def CAS_1988 : CStmt := (CStmt.mk 1988 (CStKind.ckStorageDead 9))

def CAS_1989 : CStmt := (CStmt.mk 1989 (CStKind.ckStorageDead 3))

def CAS_1990 : CStmt := (CStmt.mk 1990 (CStKind.ckStorageDead 2))

def CAS_1991 : CStmt := (CStmt.mk 1991 (CStKind.ckStorageDead 1))

def CAS_1992 : CStmt := (CStmt.mk 1992 CStKind.ckUnwindResume)

def CAB_152 : CBlock := (CBlock.mk 403 [CAS_1988, CAS_1989, CAS_1990, CAS_1991, CAS_1992])

def CAS_1993 : CStmt := (CStmt.mk 1993 (CStKind.ckCall 152 [(COperand.coMove (CPlace.mk 5 [])), (COperand.coConst (CConstVal.cIntC 64))] (CPlace.mk 4 []) CAB_152))

end MirAlloc
