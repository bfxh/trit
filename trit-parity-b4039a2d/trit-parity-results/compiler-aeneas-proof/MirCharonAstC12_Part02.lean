import MirCharonAstC11
import MirCharonAstC12_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1994 : CStmt := (CStmt.mk 1994 (CStKind.ckStorageDead 5))

def CAS_1995 : CStmt := (CStmt.mk 1995 CStKind.ckBorrowck)

def CAS_1996 : CStmt := (CStmt.mk 1996 (CStKind.ckStorageLive 6))

def CAS_1997 : CStmt := (CStmt.mk 1997 (CStKind.ckStorageLive 7))

def CAS_1998 : CStmt := (CStmt.mk 1998 (CStKind.ckStorageLive 8))

def CAS_1999 : CStmt := (CStmt.mk 1999 (CStKind.ckAssign (CPlace.mk 8 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [])))))

def CAS_2000 : CStmt := (CStmt.mk 2000 (CStKind.ckAssign (CPlace.mk 9 []) (CRValue.crBinary CBOp.cbAdd (COperand.coCopy (CPlace.mk 8 [])) (COperand.coConst (CConstVal.cIntC 1)))))

def CAS_2002 : CStmt := (CStmt.mk 2002 (CStKind.ckAssign (CPlace.mk 7 []) (CRValue.crUse (COperand.coMove (CPlace.mk 9 [])))))

def CAS_2003 : CStmt := (CStmt.mk 2003 (CStKind.ckStorageDead 8))

def CAS_2004 : CStmt := (CStmt.mk 2004 (CStKind.ckStorageLive 10))

def CAS_2005 : CStmt := (CStmt.mk 2005 (CStKind.ckAssign (CPlace.mk 10 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 4 [])))))

def CAS_2006 : CStmt := (CStmt.mk 2006 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crBinary CBOp.cbEq (COperand.coMove (CPlace.mk 7 [])) (COperand.coMove (CPlace.mk 10 [])))))

def CAB_153 : CBlock := (CBlock.mk 404 [])

def CAS_2008 : CStmt := (CStmt.mk 2008 (CStKind.ckStorageDead 10))

def CAS_2009 : CStmt := (CStmt.mk 2009 (CStKind.ckStorageDead 7))

def CAS_2010 : CStmt := (CStmt.mk 2010 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crUse (COperand.coGlobal 6))))

def CAS_2011 : CStmt := (CStmt.mk 2011 (CStKind.ckStorageDead 6))

def CAS_2012 : CStmt := (CStmt.mk 2012 (CStKind.ckStorageDead 4))

def CAS_2013 : CStmt := (CStmt.mk 2013 (CStKind.ckStorageDead 9))

def CAS_2014 : CStmt := (CStmt.mk 2014 (CStKind.ckStorageDead 3))

def CAS_2015 : CStmt := (CStmt.mk 2015 (CStKind.ckStorageDead 2))

def CAS_2016 : CStmt := (CStmt.mk 2016 (CStKind.ckStorageDead 1))

def CAS_2017 : CStmt := (CStmt.mk 2017 CStKind.ckReturn)

def CAB_154 : CBlock := (CBlock.mk 407 [CAS_2008, CAS_2009, CAS_2010, CAS_2011, CAS_2012, CAS_2013, CAS_2014, CAS_2015, CAS_2016, CAS_2017])

def CAS_2018 : CStmt := (CStmt.mk 2018 (CStKind.ckSwitch (CScrutinee.csVal (COperand.coMove (CPlace.mk 6 []))) [(Prod.mk (CPat.cpBool false) 1)] ((some 0) : Option Nat) [CAB_153, CAB_154]))

def CAS_2019 : CStmt := (CStmt.mk 2019 (CStKind.ckStorageDead 10))

def CAS_2020 : CStmt := (CStmt.mk 2020 (CStKind.ckStorageDead 7))

def CAS_2021 : CStmt := (CStmt.mk 2021 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 3 [])))))

def CAS_2022 : CStmt := (CStmt.mk 2022 (CStKind.ckStorageDead 6))

def CAS_2023 : CStmt := (CStmt.mk 2023 (CStKind.ckStorageDead 4))

def CAS_2024 : CStmt := (CStmt.mk 2024 (CStKind.ckStorageDead 9))

def CAS_2025 : CStmt := (CStmt.mk 2025 (CStKind.ckStorageDead 3))

def CAS_2026 : CStmt := (CStmt.mk 2026 (CStKind.ckStorageDead 2))

def CAS_2027 : CStmt := (CStmt.mk 2027 (CStKind.ckStorageDead 1))

def CAS_2028 : CStmt := (CStmt.mk 2028 CStKind.ckReturn)

def CAB_151 : CBlock := (CBlock.mk 413 [CAS_1983, CAS_1984, CAS_1985, CAS_1986, CAS_1987, CAS_1993, CAS_1994, CAS_1995, CAS_1996, CAS_1997, CAS_1998, CAS_1999, CAS_2000, CAS_2002, CAS_2003, CAS_2004, CAS_2005, CAS_2006, CAS_2018, CAS_2019, CAS_2020, CAS_2021, CAS_2022, CAS_2023, CAS_2024, CAS_2025, CAS_2026, CAS_2027, CAS_2028])

def charonAst_did36 : CBody := (CBody.mk 3 CAB_151)

def CAS_2029 : CStmt := (CStmt.mk 2029 (CStKind.ckStorageLive 0))

def CAS_2030 : CStmt := (CStmt.mk 2030 (CStKind.ckStorageLive 3))

def CAS_2031 : CStmt := (CStmt.mk 2031 (CStKind.ckAssign (CPlace.mk 3 []) (CRValue.crUse (COperand.coMove (CPlace.mk 2 [(CPStep.cField (none) 0)])))))

def CAS_2032 : CStmt := (CStmt.mk 2032 (CStKind.ckStorageLive 4))

def CAS_2033 : CStmt := (CStmt.mk 2033 (CStKind.ckStorageLive 5))

def CAS_2034 : CStmt := (CStmt.mk 2034 (CStKind.ckAssign (CPlace.mk 5 []) (CRValue.crRef (CPlace.mk 3 [CPStep.cDeref]) CRefKind.crShared)))

def CAS_2035 : CStmt := (CStmt.mk 2035 (CStKind.ckStorageLive 6))

def CAS_2036 : CStmt := (CStmt.mk 2036 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [(CPStep.cField (none) 0), CPStep.cDeref])))))

def CAS_2037 : CStmt := (CStmt.mk 2037 (CStKind.ckStorageDead 3))

def CAS_2038 : CStmt := (CStmt.mk 2038 (CStKind.ckStorageDead 2))

def CAS_2039 : CStmt := (CStmt.mk 2039 (CStKind.ckStorageDead 1))

def CAS_2040 : CStmt := (CStmt.mk 2040 CStKind.ckUnwindResume)

def CAB_156 : CBlock := (CBlock.mk 415 [CAS_2037, CAS_2038, CAS_2039, CAS_2040])

def CAS_2041 : CStmt := (CStmt.mk 2041 (CStKind.ckCall 32 [(COperand.coMove (CPlace.mk 5 [])), (COperand.coMove (CPlace.mk 6 []))] (CPlace.mk 4 []) CAB_156))

def CAS_2042 : CStmt := (CStmt.mk 2042 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 4 [CPStep.cDeref])))))

def CAS_2043 : CStmt := (CStmt.mk 2043 (CStKind.ckStorageDead 6))

def CAS_2044 : CStmt := (CStmt.mk 2044 (CStKind.ckStorageDead 5))

def CAS_2045 : CStmt := (CStmt.mk 2045 (CStKind.ckStorageDead 4))

def CAS_2046 : CStmt := (CStmt.mk 2046 (CStKind.ckStorageDead 3))

def CAS_2047 : CStmt := (CStmt.mk 2047 (CStKind.ckStorageDead 2))

def CAS_2048 : CStmt := (CStmt.mk 2048 (CStKind.ckStorageDead 1))

def CAS_2049 : CStmt := (CStmt.mk 2049 CStKind.ckReturn)

def CAB_155 : CBlock := (CBlock.mk 418 [CAS_2029, CAS_2030, CAS_2031, CAS_2032, CAS_2033, CAS_2034, CAS_2035, CAS_2036, CAS_2041, CAS_2042, CAS_2043, CAS_2044, CAS_2045, CAS_2046, CAS_2047, CAS_2048, CAS_2049])

end MirAlloc
