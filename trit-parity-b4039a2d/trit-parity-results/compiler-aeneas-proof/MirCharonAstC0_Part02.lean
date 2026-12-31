import MirCharonAstTypes
import MirCharonAstC0_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_96 : CStmt := (CStmt.mk 96 (CStKind.ckAssign (CPlace.mk 15 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) CRefKind.crShared)))

def CAS_103 : CStmt := (CStmt.mk 103 (CStKind.ckStorageDead 3))

def CAS_104 : CStmt := (CStmt.mk 104 (CStKind.ckStorageDead 2))

def CAS_105 : CStmt := (CStmt.mk 105 (CStKind.ckStorageDead 1))

def CAS_106 : CStmt := (CStmt.mk 106 CStKind.ckUnwindResume)

def CAB_7 : CBlock := (CBlock.mk 16 [CAS_103, CAS_104, CAS_105, CAS_106])

def CAS_107 : CStmt := (CStmt.mk 107 (CStKind.ckCall 26 [(COperand.coMove (CPlace.mk 15 []))] (CPlace.mk 14 []) CAB_7))

def CAS_108 : CStmt := (CStmt.mk 108 (CStKind.ckStorageDead 15))

def CAS_109 : CStmt := (CStmt.mk 109 (CStKind.ckStorageLive 16))

def CAS_110 : CStmt := (CStmt.mk 110 (CStKind.ckAssign (CPlace.mk 16 []) (CRValue.crRef (CPlace.mk 2 [CPStep.cDeref, (CPStep.cField (none) 2)]) CRefKind.crShared)))

def CAS_117 : CStmt := (CStmt.mk 117 (CStKind.ckStorageDead 3))

def CAS_118 : CStmt := (CStmt.mk 118 (CStKind.ckStorageDead 2))

def CAS_119 : CStmt := (CStmt.mk 119 (CStKind.ckStorageDead 1))

def CAS_120 : CStmt := (CStmt.mk 120 CStKind.ckUnwindResume)

def CAB_9 : CBlock := (CBlock.mk 18 [CAS_117, CAS_118, CAS_119, CAS_120])

def CAS_121 : CStmt := (CStmt.mk 121 (CStKind.ckCall 26 [(COperand.coMove (CPlace.mk 16 []))] (CPlace.mk 13 []) CAB_9))

def CAS_122 : CStmt := (CStmt.mk 122 (CStKind.ckStorageDead 16))

def CAB_8 : CBlock := (CBlock.mk 21 [CAS_108, CAS_109, CAS_110, CAS_121, CAS_122])

def CAS_124 : CStmt := (CStmt.mk 124 (CStKind.ckStorageDead 15))

def CAS_125 : CStmt := (CStmt.mk 125 (CStKind.ckAssign (CPlace.mk 13 []) (CRValue.crUse (COperand.coConst (CConstVal.cBoolC false)))))

def CAB_10 : CBlock := (CBlock.mk 23 [CAS_124, CAS_125])

def CAS_127 : CStmt := (CStmt.mk 127 (CStKind.ckSwitch (CScrutinee.csVal (COperand.coMove (CPlace.mk 14 []))) [(Prod.mk (CPat.cpBool false) 1)] ((some 0) : Option Nat) [CAB_8, CAB_10]))

def CAS_128 : CStmt := (CStmt.mk 128 (CStKind.ckStorageDead 14))

def CAS_129 : CStmt := (CStmt.mk 129 CStKind.ckBorrowck)

def CAS_130 : CStmt := (CStmt.mk 130 (CStKind.ckStorageLive 17))

def CAS_131 : CStmt := (CStmt.mk 131 (CStKind.ckStorageLive 18))

def CAS_132 : CStmt := (CStmt.mk 132 (CStKind.ckAssign (CPlace.mk 18 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 13 [])))))

def CAS_133 : CStmt := (CStmt.mk 133 (CStKind.ckAssign (CPlace.mk 17 []) (CRValue.crAggregate 5 false (some 0 : Option Nat) [])))

def CAB_11 : CBlock := (CBlock.mk 26 [CAS_133])

def CAS_135 : CStmt := (CStmt.mk 135 (CStKind.ckStorageLive 19))

def CAS_136 : CStmt := (CStmt.mk 136 (CStKind.ckStorageLive 20))

def CAS_137 : CStmt := (CStmt.mk 137 (CStKind.ckStorageLive 21))

def CAS_138 : CStmt := (CStmt.mk 138 (CStKind.ckAssign (CPlace.mk 21 []) (CRValue.crRef (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 1)]) CRefKind.crShared)))

def CAS_145 : CStmt := (CStmt.mk 145 (CStKind.ckStorageDead 3))

def CAS_146 : CStmt := (CStmt.mk 146 (CStKind.ckStorageDead 2))

def CAS_147 : CStmt := (CStmt.mk 147 (CStKind.ckStorageDead 1))

def CAS_148 : CStmt := (CStmt.mk 148 CStKind.ckUnwindResume)

def CAB_13 : CBlock := (CBlock.mk 28 [CAS_145, CAS_146, CAS_147, CAS_148])

def CAS_149 : CStmt := (CStmt.mk 149 (CStKind.ckCall 28 [(COperand.coMove (CPlace.mk 21 []))] (CPlace.mk 20 []) CAB_13))

def CAS_150 : CStmt := (CStmt.mk 150 (CStKind.ckStorageDead 21))

def CAS_157 : CStmt := (CStmt.mk 157 (CStKind.ckStorageDead 3))

def CAS_158 : CStmt := (CStmt.mk 158 (CStKind.ckStorageDead 2))

def CAS_159 : CStmt := (CStmt.mk 159 (CStKind.ckStorageDead 1))

def CAS_160 : CStmt := (CStmt.mk 160 CStKind.ckUnwindResume)

def CAB_14 : CBlock := (CBlock.mk 30 [CAS_157, CAS_158, CAS_159, CAS_160])

def CAS_161 : CStmt := (CStmt.mk 161 (CStKind.ckCall 22 [(COperand.coMove (CPlace.mk 20 []))] (CPlace.mk 19 []) CAB_14))

def CAS_162 : CStmt := (CStmt.mk 162 (CStKind.ckStorageDead 20))

def CAS_163 : CStmt := (CStmt.mk 163 (CStKind.ckAssign (CPlace.mk 17 []) (CRValue.crAggregate 5 false (some 1 : Option Nat) [(COperand.coMove (CPlace.mk 19 []))])))

def CAS_170 : CStmt := (CStmt.mk 170 (CStKind.ckStorageDead 3))

def CAS_171 : CStmt := (CStmt.mk 171 (CStKind.ckStorageDead 2))

def CAS_172 : CStmt := (CStmt.mk 172 (CStKind.ckStorageDead 1))

def CAS_173 : CStmt := (CStmt.mk 173 CStKind.ckUnwindResume)

def CAB_15 : CBlock := (CBlock.mk 32 [CAS_170, CAS_171, CAS_172, CAS_173])

def CAS_174 : CStmt := (CStmt.mk 174 (CStKind.ckDrop (CPlace.mk 19 []) 148 CAB_15))

def CAS_175 : CStmt := (CStmt.mk 175 (CStKind.ckStorageDead 19))

def CAB_12 : CBlock := (CBlock.mk 37 [CAS_135, CAS_136, CAS_137, CAS_138, CAS_149, CAS_150, CAS_161, CAS_162, CAS_163, CAS_174, CAS_175])

def CAS_177 : CStmt := (CStmt.mk 177 (CStKind.ckSwitch (CScrutinee.csVal (COperand.coMove (CPlace.mk 18 []))) [(Prod.mk (CPat.cpBool false) 1)] ((some 0) : Option Nat) [CAB_11, CAB_12]))

def CAS_178 : CStmt := (CStmt.mk 178 (CStKind.ckStorageDead 18))

def CAS_179 : CStmt := (CStmt.mk 179 CStKind.ckBorrowck)

def CAS_181 : CStmt := (CStmt.mk 181 (CStKind.ckStorageLive 22))

end MirAlloc
