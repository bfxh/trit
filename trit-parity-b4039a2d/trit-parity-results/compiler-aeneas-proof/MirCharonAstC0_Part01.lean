import MirCharonAstTypes

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_0 : CStmt := (CStmt.mk 0 (CStKind.ckStorageLive 0))

def CAS_8 : CStmt := (CStmt.mk 8 (CStKind.ckStorageLive 4))

def CAS_9 : CStmt := (CStmt.mk 9 (CStKind.ckStorageLive 5))

def CAS_10 : CStmt := (CStmt.mk 10 (CStKind.ckStorageLive 6))

def CAS_11 : CStmt := (CStmt.mk 11 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref]) CRefKind.crShared)))

def CAS_12 : CStmt := (CStmt.mk 12 (CStKind.ckStorageLive 7))

def CAS_13 : CStmt := (CStmt.mk 13 (CStKind.ckAssign (CPlace.mk 7 []) (CRValue.crRef (CPlace.mk 2 [CPStep.cDeref]) CRefKind.crShared)))

def CAS_20 : CStmt := (CStmt.mk 20 (CStKind.ckStorageDead 3))

def CAS_21 : CStmt := (CStmt.mk 21 (CStKind.ckStorageDead 2))

def CAS_22 : CStmt := (CStmt.mk 22 (CStKind.ckStorageDead 1))

def CAS_23 : CStmt := (CStmt.mk 23 CStKind.ckUnwindResume)

def CAB_1 : CBlock := (CBlock.mk 1 [CAS_20, CAS_21, CAS_22, CAS_23])

def CAS_24 : CStmt := (CStmt.mk 24 (CStKind.ckCall 23 [(COperand.coMove (CPlace.mk 6 [])), (COperand.coMove (CPlace.mk 7 []))] (CPlace.mk 5 []) CAB_1))

def CAS_25 : CStmt := (CStmt.mk 25 (CStKind.ckStorageDead 7))

def CAS_26 : CStmt := (CStmt.mk 26 (CStKind.ckStorageDead 6))

def CAS_33 : CStmt := (CStmt.mk 33 (CStKind.ckStorageDead 3))

def CAS_34 : CStmt := (CStmt.mk 34 (CStKind.ckStorageDead 2))

def CAS_35 : CStmt := (CStmt.mk 35 (CStKind.ckStorageDead 1))

def CAS_36 : CStmt := (CStmt.mk 36 CStKind.ckUnwindResume)

def CAB_2 : CBlock := (CBlock.mk 3 [CAS_33, CAS_34, CAS_35, CAS_36])

def CAS_37 : CStmt := (CStmt.mk 37 (CStKind.ckCall 24 [(COperand.coMove (CPlace.mk 5 []))] (CPlace.mk 4 []) CAB_2))

def CAS_38 : CStmt := (CStmt.mk 38 (CStKind.ckStorageDead 5))

def CAB_3 : CBlock := (CBlock.mk 4 [])

def CAS_41 : CStmt := (CStmt.mk 41 (CStKind.ckStorageLive 8))

def CAS_42 : CStmt := (CStmt.mk 42 (CStKind.ckAssign (CPlace.mk 8 []) (CRValue.crUse (COperand.coMove (CPlace.mk 4 [(CPStep.cField (some 1) 0)])))))

def CAS_43 : CStmt := (CStmt.mk 43 (CStKind.ckStorageLive 9))

def CAS_44 : CStmt := (CStmt.mk 44 (CStKind.ckAssign (CPlace.mk 9 []) (CRValue.crUse (COperand.coMove (CPlace.mk 8 [])))))

def CAS_51 : CStmt := (CStmt.mk 51 (CStKind.ckStorageDead 3))

def CAS_52 : CStmt := (CStmt.mk 52 (CStKind.ckStorageDead 2))

def CAS_53 : CStmt := (CStmt.mk 53 (CStKind.ckStorageDead 1))

def CAS_54 : CStmt := (CStmt.mk 54 CStKind.ckUnwindResume)

def CAB_5 : CBlock := (CBlock.mk 6 [CAS_51, CAS_52, CAS_53, CAS_54])

def CAS_55 : CStmt := (CStmt.mk 55 (CStKind.ckCall 27 [(COperand.coMove (CPlace.mk 9 []))] (CPlace.mk 0 []) CAB_5))

def CAS_56 : CStmt := (CStmt.mk 56 (CStKind.ckStorageDead 9))

def CAS_57 : CStmt := (CStmt.mk 57 (CStKind.ckStorageDead 8))

def CAS_58 : CStmt := (CStmt.mk 58 (CStKind.ckStorageDead 4))

def CAS_66 : CStmt := (CStmt.mk 66 (CStKind.ckStorageDead 3))

def CAS_67 : CStmt := (CStmt.mk 67 (CStKind.ckStorageDead 2))

def CAS_68 : CStmt := (CStmt.mk 68 (CStKind.ckStorageDead 1))

def CAS_69 : CStmt := (CStmt.mk 69 CStKind.ckReturn)

def CAB_4 : CBlock := (CBlock.mk 10 [CAS_41, CAS_42, CAS_43, CAS_44, CAS_55, CAS_56, CAS_57, CAS_58, CAS_66, CAS_67, CAS_68, CAS_69])

def CAS_70 : CStmt := (CStmt.mk 70 (CStKind.ckSwitch (CScrutinee.csDisc (CPlace.mk 4 [])) [(Prod.mk (CPat.cpDisc 12 0) 0), (Prod.mk (CPat.cpDisc 12 1) 1)] (none : Option Nat) [CAB_3, CAB_4]))

def CAS_71 : CStmt := (CStmt.mk 71 (CStKind.ckStorageLive 10))

def CAS_72 : CStmt := (CStmt.mk 72 (CStKind.ckAssign (CPlace.mk 10 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 4 [(CPStep.cField (some 0) 0)])))))

def CAS_74 : CStmt := (CStmt.mk 74 (CStKind.ckStorageDead 10))

def CAS_75 : CStmt := (CStmt.mk 75 (CStKind.ckStorageDead 4))

def CAS_77 : CStmt := (CStmt.mk 77 (CStKind.ckStorageLive 11))

def CAS_78 : CStmt := (CStmt.mk 78 (CStKind.ckStorageLive 12))

def CAS_79 : CStmt := (CStmt.mk 79 (CStKind.ckAssign (CPlace.mk 12 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 0)])))))

def CAS_86 : CStmt := (CStmt.mk 86 (CStKind.ckStorageDead 3))

def CAS_87 : CStmt := (CStmt.mk 87 (CStKind.ckStorageDead 2))

def CAS_88 : CStmt := (CStmt.mk 88 (CStKind.ckStorageDead 1))

def CAS_89 : CStmt := (CStmt.mk 89 CStKind.ckUnwindResume)

def CAB_6 : CBlock := (CBlock.mk 14 [CAS_86, CAS_87, CAS_88, CAS_89])

def CAS_90 : CStmt := (CStmt.mk 90 (CStKind.ckCall 25 [(COperand.coMove (CPlace.mk 12 []))] (CPlace.mk 11 []) CAB_6))

def CAS_91 : CStmt := (CStmt.mk 91 (CStKind.ckStorageDead 12))

def CAS_92 : CStmt := (CStmt.mk 92 CStKind.ckBorrowck)

def CAS_93 : CStmt := (CStmt.mk 93 (CStKind.ckStorageLive 13))

def CAS_94 : CStmt := (CStmt.mk 94 (CStKind.ckStorageLive 14))

def CAS_95 : CStmt := (CStmt.mk 95 (CStKind.ckStorageLive 15))

end MirAlloc
