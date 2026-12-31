import MirAllocHeapLemmas
import MirAllocStdChain_Part02

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain
theorem findSFn_43 : findSFn 43 S_PROG = some SFN_43 := by rfl

theorem findSFn_44 : findSFn 44 S_PROG = some SFN_44 := by rfl

theorem findSFn_45 : findSFn 45 S_PROG = some SFN_45 := by rfl

theorem findSFn_46 : findSFn 46 S_PROG = some SFN_46 := by rfl

theorem findSFn_51 : findSFn 51 S_PROG = some SFN_51 := by rfl

theorem findSFn_52 : findSFn 52 S_PROG = some SFN_52 := by rfl

theorem findSFn_54 : findSFn 54 S_PROG = some SFN_54 := by rfl

theorem findSFn_55 : findSFn 55 S_PROG = some SFN_55 := by rfl

theorem findSFn_70 : findSFn 70 S_PROG = some SFN_70 := by rfl

theorem findSFn_104 : findSFn 104 S_PROG = some SFN_104 := by rfl

theorem fnSProg_0 : findSFn 0 S_PROG = some SFN_0 := findSFn_0

theorem fnSProg_1 : findSFn 1 S_PROG = some SFN_1 := findSFn_1

theorem fnSProg_2 : findSFn 2 S_PROG = some SFN_2 := findSFn_2

theorem fnSProg_3 : findSFn 3 S_PROG = some SFN_3 := findSFn_3

theorem fnSProg_4 : findSFn 4 S_PROG = some SFN_4 := findSFn_4

theorem fnSProg_6 : findSFn 6 S_PROG = some SFN_6 := findSFn_6

theorem fnSProg_7 : findSFn 7 S_PROG = some SFN_7 := findSFn_7

theorem fnSProg_8 : findSFn 8 S_PROG = some SFN_8 := findSFn_8

theorem fnSProg_9 : findSFn 9 S_PROG = some SFN_9 := findSFn_9

theorem fnSProg_10 : findSFn 10 S_PROG = some SFN_10 := findSFn_10

theorem fnSProg_11 : findSFn 11 S_PROG = some SFN_11 := findSFn_11

theorem fnSProg_12 : findSFn 12 S_PROG = some SFN_12 := findSFn_12

theorem fnSProg_13 : findSFn 13 S_PROG = some SFN_13 := findSFn_13

theorem fnSProg_15 : findSFn 15 S_PROG = some SFN_15 := findSFn_15

theorem fnSProg_16 : findSFn 16 S_PROG = some SFN_16 := findSFn_16

theorem fnSProg_17 : findSFn 17 S_PROG = some SFN_17 := findSFn_17

theorem fnSProg_19 : findSFn 19 S_PROG = some SFN_19 := findSFn_19

theorem fnSProg_20 : findSFn 20 S_PROG = some SFN_20 := findSFn_20

theorem fnSProg_21 : findSFn 21 S_PROG = some SFN_21 := findSFn_21

theorem fnSProg_22 : findSFn 22 S_PROG = some SFN_22 := findSFn_22

theorem fnSProg_23 : findSFn 23 S_PROG = some SFN_23 := findSFn_23

theorem fnSProg_24 : findSFn 24 S_PROG = some SFN_24 := findSFn_24

theorem fnSProg_25 : findSFn 25 S_PROG = some SFN_25 := findSFn_25

theorem fnSProg_26 : findSFn 26 S_PROG = some SFN_26 := findSFn_26

theorem fnSProg_27 : findSFn 27 S_PROG = some SFN_27 := findSFn_27

theorem fnSProg_31 : findSFn 31 S_PROG = some SFN_31 := findSFn_31

theorem fnSProg_35 : findSFn 35 S_PROG = some SFN_35 := findSFn_35

theorem fnSProg_37 : findSFn 37 S_PROG = some SFN_37 := findSFn_37

theorem fnSProg_38 : findSFn 38 S_PROG = some SFN_38 := findSFn_38

theorem fnSProg_39 : findSFn 39 S_PROG = some SFN_39 := findSFn_39

theorem fnSProg_41 : findSFn 41 S_PROG = some SFN_41 := findSFn_41

theorem fnSProg_42 : findSFn 42 S_PROG = some SFN_42 := findSFn_42

theorem fnSProg_43 : findSFn 43 S_PROG = some SFN_43 := findSFn_43

theorem fnSProg_44 : findSFn 44 S_PROG = some SFN_44 := findSFn_44

theorem fnSProg_45 : findSFn 45 S_PROG = some SFN_45 := findSFn_45

theorem fnSProg_46 : findSFn 46 S_PROG = some SFN_46 := findSFn_46

theorem fnSProg_51 : findSFn 51 S_PROG = some SFN_51 := findSFn_51

theorem fnSProg_52 : findSFn 52 S_PROG = some SFN_52 := findSFn_52

theorem fnSProg_54 : findSFn 54 S_PROG = some SFN_54 := findSFn_54

theorem fnSProg_55 : findSFn 55 S_PROG = some SFN_55 := findSFn_55

theorem fnSProg_70 : findSFn 70 S_PROG = some SFN_70 := findSFn_70

theorem fnSProg_104 : findSFn 104 S_PROG = some SFN_104 := findSFn_104

theorem findSBlk_0_0 : findSBlk 0 (FnD.blocks SFN_0) = some ((Blk.mk 0 [] (STm.sCallFn 7 [] 2 1))) := by rfl

theorem findSBlk_0_1 : findSBlk 1 (FnD.blocks SFN_0) = some ((Blk.mk 1 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 2))) := by rfl

theorem findSBlk_0_2 : findSBlk 2 (FnD.blocks SFN_0) = some ((Blk.mk 2 [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 9 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 5 3))) := by rfl

theorem findSBlk_0_3 : findSBlk 3 (FnD.blocks SFN_0) = some ((Blk.mk 3 [] (STm.sCallFn 10 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 0 4))) := by rfl

theorem findSBlk_0_4 : findSBlk 4 (FnD.blocks SFN_0) = some ((Blk.mk 4 [] STm.sRet)) := by rfl

theorem findSBlk_0_5 : findSBlk 5 (FnD.blocks SFN_0) = some ((Blk.mk 5 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_0_6 : findSBlk 6 (FnD.blocks SFN_0) = some ((Blk.mk 6 [] STm.sResume)) := by rfl

theorem findSBlk_0_7 : findSBlk 7 (FnD.blocks SFN_0) = some ((Blk.mk 7 [] STm.sResume)) := by rfl

end StdChain
end MirAlloc
