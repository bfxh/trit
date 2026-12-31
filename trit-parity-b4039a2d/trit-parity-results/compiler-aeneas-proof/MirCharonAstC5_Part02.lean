import MirCharonAstC4
import MirCharonAstC5_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_934 : CStmt := (CStmt.mk 934 (CStKind.ckAssign (CPlace.mk 8 []) (CRValue.crUse (COperand.coMove (CPlace.mk 4 [(CPStep.cField (some 1) 0)])))))

def CAS_935 : CStmt := (CStmt.mk 935 (CStKind.ckStorageLive 9))

def CAS_936 : CStmt := (CStmt.mk 936 (CStKind.ckAssign (CPlace.mk 9 []) (CRValue.crUse (COperand.coMove (CPlace.mk 8 [])))))

def CAS_943 : CStmt := (CStmt.mk 943 (CStKind.ckStorageDead 3))

def CAS_944 : CStmt := (CStmt.mk 944 (CStKind.ckStorageDead 2))

def CAS_945 : CStmt := (CStmt.mk 945 (CStKind.ckStorageDead 1))

def CAS_946 : CStmt := (CStmt.mk 946 CStKind.ckUnwindResume)

def CAB_66 : CBlock := (CBlock.mk 169 [CAS_943, CAS_944, CAS_945, CAS_946])

def CAS_947 : CStmt := (CStmt.mk 947 (CStKind.ckCall 27 [(COperand.coMove (CPlace.mk 9 []))] (CPlace.mk 0 []) CAB_66))

def CAS_948 : CStmt := (CStmt.mk 948 (CStKind.ckStorageDead 9))

def CAS_949 : CStmt := (CStmt.mk 949 (CStKind.ckStorageDead 8))

def CAS_950 : CStmt := (CStmt.mk 950 (CStKind.ckStorageDead 4))

def CAS_958 : CStmt := (CStmt.mk 958 (CStKind.ckStorageDead 3))

def CAS_959 : CStmt := (CStmt.mk 959 (CStKind.ckStorageDead 2))

def CAS_960 : CStmt := (CStmt.mk 960 (CStKind.ckStorageDead 1))

def CAS_961 : CStmt := (CStmt.mk 961 CStKind.ckReturn)

def CAB_65 : CBlock := (CBlock.mk 173 [CAS_933, CAS_934, CAS_935, CAS_936, CAS_947, CAS_948, CAS_949, CAS_950, CAS_958, CAS_959, CAS_960, CAS_961])

def CAS_962 : CStmt := (CStmt.mk 962 (CStKind.ckSwitch (CScrutinee.csDisc (CPlace.mk 4 [])) [(Prod.mk (CPat.cpDisc 12 0) 0), (Prod.mk (CPat.cpDisc 12 1) 1)] (none : Option Nat) [CAB_64, CAB_65]))

def CAS_963 : CStmt := (CStmt.mk 963 (CStKind.ckStorageLive 10))

def CAS_964 : CStmt := (CStmt.mk 964 (CStKind.ckAssign (CPlace.mk 10 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 4 [(CPStep.cField (some 0) 0)])))))

def CAS_966 : CStmt := (CStmt.mk 966 (CStKind.ckStorageDead 10))

def CAS_967 : CStmt := (CStmt.mk 967 (CStKind.ckStorageDead 4))

def CAS_969 : CStmt := (CStmt.mk 969 (CStKind.ckStorageLive 11))

def CAS_970 : CStmt := (CStmt.mk 970 (CStKind.ckStorageLive 12))

def CAS_971 : CStmt := (CStmt.mk 971 (CStKind.ckAssign (CPlace.mk 12 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 0)])))))

def CAS_978 : CStmt := (CStmt.mk 978 (CStKind.ckStorageDead 3))

def CAS_979 : CStmt := (CStmt.mk 979 (CStKind.ckStorageDead 2))

def CAS_980 : CStmt := (CStmt.mk 980 (CStKind.ckStorageDead 1))

def CAS_981 : CStmt := (CStmt.mk 981 CStKind.ckUnwindResume)

def CAB_67 : CBlock := (CBlock.mk 177 [CAS_978, CAS_979, CAS_980, CAS_981])

def CAS_982 : CStmt := (CStmt.mk 982 (CStKind.ckCall 25 [(COperand.coMove (CPlace.mk 12 []))] (CPlace.mk 11 []) CAB_67))

def CAS_983 : CStmt := (CStmt.mk 983 (CStKind.ckStorageDead 12))

def CAS_984 : CStmt := (CStmt.mk 984 CStKind.ckBorrowck)

def CAS_985 : CStmt := (CStmt.mk 985 (CStKind.ckStorageLive 13))

def CAS_986 : CStmt := (CStmt.mk 986 (CStKind.ckStorageLive 14))

def CAS_987 : CStmt := (CStmt.mk 987 (CStKind.ckStorageLive 15))

def CAS_988 : CStmt := (CStmt.mk 988 (CStKind.ckAssign (CPlace.mk 15 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) CRefKind.crShared)))

def CAS_995 : CStmt := (CStmt.mk 995 (CStKind.ckStorageDead 3))

def CAS_996 : CStmt := (CStmt.mk 996 (CStKind.ckStorageDead 2))

def CAS_997 : CStmt := (CStmt.mk 997 (CStKind.ckStorageDead 1))

def CAS_998 : CStmt := (CStmt.mk 998 CStKind.ckUnwindResume)

def CAB_68 : CBlock := (CBlock.mk 179 [CAS_995, CAS_996, CAS_997, CAS_998])

def CAS_999 : CStmt := (CStmt.mk 999 (CStKind.ckCall 26 [(COperand.coMove (CPlace.mk 15 []))] (CPlace.mk 14 []) CAB_68))

def CAS_1000 : CStmt := (CStmt.mk 1000 (CStKind.ckStorageDead 15))

def CAS_1001 : CStmt := (CStmt.mk 1001 (CStKind.ckStorageLive 16))

def CAS_1002 : CStmt := (CStmt.mk 1002 (CStKind.ckAssign (CPlace.mk 16 []) (CRValue.crRef (CPlace.mk 2 [CPStep.cDeref, (CPStep.cField (none) 2)]) CRefKind.crShared)))

def CAS_1009 : CStmt := (CStmt.mk 1009 (CStKind.ckStorageDead 3))

def CAS_1010 : CStmt := (CStmt.mk 1010 (CStKind.ckStorageDead 2))

def CAS_1011 : CStmt := (CStmt.mk 1011 (CStKind.ckStorageDead 1))

def CAS_1012 : CStmt := (CStmt.mk 1012 CStKind.ckUnwindResume)

def CAB_70 : CBlock := (CBlock.mk 181 [CAS_1009, CAS_1010, CAS_1011, CAS_1012])

def CAS_1013 : CStmt := (CStmt.mk 1013 (CStKind.ckCall 26 [(COperand.coMove (CPlace.mk 16 []))] (CPlace.mk 13 []) CAB_70))

def CAS_1014 : CStmt := (CStmt.mk 1014 (CStKind.ckStorageDead 16))

def CAB_69 : CBlock := (CBlock.mk 184 [CAS_1000, CAS_1001, CAS_1002, CAS_1013, CAS_1014])

def CAS_1016 : CStmt := (CStmt.mk 1016 (CStKind.ckStorageDead 15))

def CAS_1017 : CStmt := (CStmt.mk 1017 (CStKind.ckAssign (CPlace.mk 13 []) (CRValue.crUse (COperand.coConst (CConstVal.cBoolC false)))))

def CAB_71 : CBlock := (CBlock.mk 186 [CAS_1016, CAS_1017])

def CAS_1019 : CStmt := (CStmt.mk 1019 (CStKind.ckSwitch (CScrutinee.csVal (COperand.coMove (CPlace.mk 14 []))) [(Prod.mk (CPat.cpBool false) 1)] ((some 0) : Option Nat) [CAB_69, CAB_71]))

def CAS_1020 : CStmt := (CStmt.mk 1020 (CStKind.ckStorageDead 14))

def CAS_1021 : CStmt := (CStmt.mk 1021 CStKind.ckBorrowck)

end MirAlloc
