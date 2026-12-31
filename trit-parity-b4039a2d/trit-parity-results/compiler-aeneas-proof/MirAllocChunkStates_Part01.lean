import MirAllocParser

set_option linter.unusedVariables false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def ST_AND_0 : FoldState := initFoldA

def ST_AND_1 : FoldState := (FoldState.mk 0 [] none [1, 2, 3] true false)

def ST_AND_2 : FoldState := (FoldState.mk 0 [] none [1, 2, 3] true false)

def ST_AND_3 : FoldState := (FoldState.mk 0 [] none [1, 2, 3] true false)

def ST_AND_4 : FoldState := (FoldState.mk 2 [] none [1, 2, 3] true false)

def ST_AND_5 : FoldState := (FoldState.mk 0 [] none [1, 2, 3] true false)

def ST_AND_6 : FoldState := (FoldState.mk 4 [] none [1, 2, 3] true false)

def ST_AND_7 : FoldState := (FoldState.mk 8 [] none [1, 2, 3] true false)

def ST_AND_8 : FoldState := (FoldState.mk 12 [] none [1, 2, 3] true false)

def ST_AND_9 : FoldState := (FoldState.mk 15 [] none [1, 2, 3] true false)

def ST_AND_10 : FoldState := (FoldState.mk 17 [] none [1, 2, 3] true false)

def ST_AND_11 : FoldState := (FoldState.mk 18 [] none [1, 2, 3] true false)

def ST_AND_12 : FoldState := (FoldState.mk 12 [] none [1, 2, 3] true false)

def ST_AND_13 : FoldState := (FoldState.mk 19 [] none [1, 2, 3] true false)

def ST_AND_14 : FoldState := (FoldState.mk 13 [] none [1, 2, 3] true false)

def ST_AND_15 : FoldState := (FoldState.mk 11 [] none [1, 2, 3] true false)

def ST_AND_16 : FoldState := (FoldState.mk 9 [] none [1, 2, 3] true false)

def ST_AND_17 : FoldState := (FoldState.mk 13 [] none [1, 2, 3] true false)

def ST_AND_18 : FoldState := (FoldState.mk 9 [] none [1, 2, 3] true false)

def ST_AND_19 : FoldState := (FoldState.mk 16 [] none [1, 2, 3] true false)

def ST_AND_20 : FoldState := (FoldState.mk 15 [] none [1, 2, 3] true false)

def ST_AND_21 : FoldState := (FoldState.mk 8 [] none [1, 2, 3] true false)

def ST_AND_22 : FoldState := (FoldState.mk 10 [] none [1, 2, 3] true false)

def ST_AND_23 : FoldState := (FoldState.mk 18 [] none [1, 2, 3] true false)

def ST_AND_24 : FoldState := (FoldState.mk 12 [] none [1, 2, 3] true false)

def ST_AND_25 : FoldState := (FoldState.mk 9 [] none [1, 2, 3] true false)

def ST_AND_26 : FoldState := (FoldState.mk 13 [] none [1, 2, 3] true false)

def ST_AND_27 : FoldState := (FoldState.mk 8 [] none [1, 2, 3] true false)

def ST_AND_28 : FoldState := (FoldState.mk 11 [] none [1, 2, 3] true false)

def ST_AND_29 : FoldState := (FoldState.mk 8 [] none [1, 2, 3] true false)

def ST_AND_30 : FoldState := (FoldState.mk 6 [] none [1, 2, 3] true false)

def ST_AND_31 : FoldState := (FoldState.mk 6 [] none [1, 2, 3] true false)

def ST_AND_32 : FoldState := (FoldState.mk 5 [] none [1, 2, 3] true false)

def ST_AND_33 : FoldState := (FoldState.mk 4 [] none [1, 2, 3] true false)

def ST_AND_34 : FoldState := (FoldState.mk 8 [] none [1, 2, 3] true false)

def ST_AND_35 : FoldState := (FoldState.mk 8 [] none [1, 2, 3] true false)

def ST_AND_36 : FoldState := (FoldState.mk 7 [] none [1, 2, 3] true false)

def ST_AND_37 : FoldState := (FoldState.mk 11 [] none [1, 2, 3] true false)

def ST_AND_38 : FoldState := (FoldState.mk 9 [] none [1, 2, 3] true false)

def ST_AND_39 : FoldState := (FoldState.mk 9 [] none [1, 2, 3] true false)

def ST_AND_40 : FoldState := (FoldState.mk 19 [] none [1, 2, 3] true false)

def ST_AND_41 : FoldState := (FoldState.mk 13 [] none [1, 2, 3] true false)

def ST_AND_42 : FoldState := (FoldState.mk 15 [] none [1, 2, 3] true false)

def ST_AND_43 : FoldState := (FoldState.mk 15 [] none [1, 2, 3] true false)

def ST_AND_44 : FoldState := (FoldState.mk 13 [] none [1, 2, 3] true false)

def ST_AND_45 : FoldState := (FoldState.mk 13 [] none [1, 2, 3] true false)

def ST_AND_46 : FoldState := (FoldState.mk 13 [] none [1, 2, 3] true false)

def ST_AND_47 : FoldState := (FoldState.mk 15 [] none [1, 2, 3] true false)

def ST_AND_48 : FoldState := (FoldState.mk 9 [] none [1, 2, 3] true false)

def ST_AND_49 : FoldState := (FoldState.mk 16 [] none [1, 2, 3] true false)

def ST_AND_50 : FoldState := (FoldState.mk 19 [] none [1, 2, 3] true false)

def ST_AND_51 : FoldState := (FoldState.mk 15 [] none [1, 2, 3] true false)

def ST_AND_52 : FoldState := (FoldState.mk 17 [] none [1, 2, 3] true false)

def ST_AND_53 : FoldState := (FoldState.mk 16 [] none [1, 2, 3] true false)

def ST_AND_54 : FoldState := (FoldState.mk 14 [] none [1, 2, 3] true false)

def ST_AND_55 : FoldState := (FoldState.mk 13 [] none [1, 2, 3] true false)

def ST_AND_56 : FoldState := (FoldState.mk 13 [] none [1, 2, 3] true false)

def ST_AND_57 : FoldState := (FoldState.mk 13 [] none [1, 2, 3] true false)

def ST_AND_58 : FoldState := (FoldState.mk 7 [] none [1, 2, 3] true false)

def ST_AND_59 : FoldState := (FoldState.mk 9 [] none [1, 2, 3] true false)

end MirAlloc
