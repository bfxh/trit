import BorrowTreeAllocLayoutProofs
open BorrowAllocProof
#eval cStructLayout [CField.mk 1 1, CField.mk 8 8, CField.mk 2 2]
#eval cStructLayout [CField.mk 8 8, CField.mk 1 1, CField.mk 8 8]
#eval cStructLayout [CField.mk 4 4, CField.mk 16 16, CField.mk 1 1]
