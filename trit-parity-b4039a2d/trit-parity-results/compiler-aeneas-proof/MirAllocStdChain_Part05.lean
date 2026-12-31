import MirAllocHeapLemmas
import MirAllocStdChain_Part04

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain
theorem findSBlk_16_17 : findSBlk 17 (FnD.blocks SFN_16) = some ((Blk.mk 17 [] STm.sResume)) := by rfl

theorem findSBlk_16_18 : findSBlk 18 (FnD.blocks SFN_16) = some ((Blk.mk 18 [] STm.sResume)) := by rfl

theorem findSBlk_17_0 : findSBlk 0 (FnD.blocks SFN_17) = some ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 4) []))))] (STm.sCallFn 26 [(SRV.sRead (P.mk (SRoot.loc 3) []))] 0 1))) := by rfl

theorem findSBlk_17_1 : findSBlk 1 (FnD.blocks SFN_17) = some ((Blk.mk 1 [] STm.sRet)) := by rfl

theorem findSBlk_17_2 : findSBlk 2 (FnD.blocks SFN_17) = some ((Blk.mk 2 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_19_0 : findSBlk 0 (FnD.blocks SFN_19) = some ((Blk.mk 0 [] (STm.sCallFn 31 [] 0 1))) := by rfl

theorem findSBlk_19_1 : findSBlk 1 (FnD.blocks SFN_19) = some ((Blk.mk 1 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_19_2 : findSBlk 2 (FnD.blocks SFN_19) = some ((Blk.mk 2 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_21_0 : findSBlk 0 (FnD.blocks SFN_21) = some ((Blk.mk 0 [(SSt.sAssign 2 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] (STm.sCallFn 35 [(SRV.sRead (P.mk (SRoot.loc 2) []))] 0 1))) := by rfl

theorem findSBlk_21_1 : findSBlk 1 (FnD.blocks SFN_21) = some ((Blk.mk 1 [] STm.sRet)) := by rfl

theorem findSBlk_21_2 : findSBlk 2 (FnD.blocks SFN_21) = some ((Blk.mk 2 [] STm.sResume)) := by rfl

theorem findSBlk_23_0 : findSBlk 0 (FnD.blocks SFN_23) = some ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 37 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 3 1))) := by rfl

theorem findSBlk_23_1 : findSBlk 1 (FnD.blocks SFN_23) = some ((Blk.mk 1 [] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 3) [])) [(0, 3)] 2))) := by rfl

theorem findSBlk_23_2 : findSBlk 2 (FnD.blocks SFN_23) = some ((Blk.mk 2 [(SSt.sAssign 0 (SRV.sAgg []))] STm.sRet)) := by rfl

theorem findSBlk_23_3 : findSBlk 3 (FnD.blocks SFN_23) = some ((Blk.mk 3 [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.glob 20) []))), (SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 6) [SStep.deref])))] (STm.sCallFn 38 [(SRV.sRead (P.mk (SRoot.loc 9) []))] 8 4))) := by rfl

theorem findSBlk_23_4 : findSBlk 4 (FnD.blocks SFN_23) = some ((Blk.mk 4 [] (STm.sCallFn 39 [(SRV.sRead (P.mk (SRoot.loc 8) [])), (SRV.sConst (SConst.cB false))] 7 5))) := by rfl

theorem findSBlk_23_5 : findSBlk 5 (FnD.blocks SFN_23) = some ((Blk.mk 5 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_23_6 : findSBlk 6 (FnD.blocks SFN_23) = some ((Blk.mk 6 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_23_7 : findSBlk 7 (FnD.blocks SFN_23) = some ((Blk.mk 7 [] STm.sTermT)) := by rfl

theorem findSBlk_23_8 : findSBlk 8 (FnD.blocks SFN_23) = some ((Blk.mk 8 [] STm.sTermT)) := by rfl

theorem findSBlk_24_0 : findSBlk 0 (FnD.blocks SFN_24) = some ((Blk.mk 0 [] (STm.sCallFn 41 [] 2 1))) := by rfl

theorem findSBlk_24_1 : findSBlk 1 (FnD.blocks SFN_24) = some ((Blk.mk 1 [(SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 5) []))] 4 2))) := by rfl

theorem findSBlk_24_2 : findSBlk 2 (FnD.blocks SFN_24) = some ((Blk.mk 2 [] (STm.sCallFn 42 [] 6 3))) := by rfl

theorem findSBlk_24_3 : findSBlk 3 (FnD.blocks SFN_24) = some ((Blk.mk 3 [] (STm.sCallFn 43 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))] 3 4))) := by rfl

theorem findSBlk_24_4 : findSBlk 4 (FnD.blocks SFN_24) = some ((Blk.mk 4 [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sRaw (P.mk (SRoot.loc 9) [SStep.deref]))), (SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 12) []))] 11 5))) := by rfl

theorem findSBlk_24_5 : findSBlk 5 (FnD.blocks SFN_24) = some ((Blk.mk 5 [] (STm.sCallFn 44 [(SRV.sRead (P.mk (SRoot.loc 8) [])), (SRV.sRead (P.mk (SRoot.loc 10) [])), (SRV.sRead (P.mk (SRoot.loc 11) []))] 7 6))) := by rfl

theorem findSBlk_24_6 : findSBlk 6 (FnD.blocks SFN_24) = some ((Blk.mk 6 [(SSt.sAssign 14 (SRV.sRead (P.mk (SRoot.loc 7) []))), (SSt.sAssign 13 (SRV.sBin SBin.sNe (SRV.sRead (P.mk (SRoot.loc 14) [])) (SRV.sConst (SConst.cU 0))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 13) [])) [(0, 9)] 7))) := by rfl

theorem findSBlk_24_7 : findSBlk 7 (FnD.blocks SFN_24) = some ((Blk.mk 7 [] (STm.sCallFn 41 [] 0 10))) := by rfl

theorem findSBlk_24_8 : findSBlk 8 (FnD.blocks SFN_24) = some ((Blk.mk 8 [] STm.sResume)) := by rfl

theorem findSBlk_24_9 : findSBlk 9 (FnD.blocks SFN_24) = some ((Blk.mk 9 [(SSt.sAssign 15 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 15) []))))] (STm.sGoto 10))) := by rfl

theorem findSBlk_24_10 : findSBlk 10 (FnD.blocks SFN_24) = some ((Blk.mk 10 [] STm.sRet)) := by rfl

theorem findSBlk_24_11 : findSBlk 11 (FnD.blocks SFN_24) = some ((Blk.mk 11 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_24_12 : findSBlk 12 (FnD.blocks SFN_24) = some ((Blk.mk 12 [] STm.sResume)) := by rfl

theorem findSBlk_24_13 : findSBlk 13 (FnD.blocks SFN_24) = some ((Blk.mk 13 [] STm.sResume)) := by rfl

theorem findSBlk_24_14 : findSBlk 14 (FnD.blocks SFN_24) = some ((Blk.mk 14 [] STm.sResume)) := by rfl

theorem findSBlk_24_15 : findSBlk 15 (FnD.blocks SFN_24) = some ((Blk.mk 15 [] STm.sResume)) := by rfl

theorem findSBlk_24_16 : findSBlk 16 (FnD.blocks SFN_24) = some ((Blk.mk 16 [] STm.sResume)) := by rfl

theorem findSBlk_27_0 : findSBlk 0 (FnD.blocks SFN_27) = some ((Blk.mk 0 [(SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.glob 7) []))), (SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 5) [SStep.deref]))), (SSt.sAssign 6 (SRV.sAgg []))] (STm.sCallFn 45 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))] 3 1))) := by rfl

theorem findSBlk_27_1 : findSBlk 1 (FnD.blocks SFN_27) = some ((Blk.mk 1 [(SSt.sAssign 9 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 46 [(SRV.sRead (P.mk (SRoot.loc 9) []))] 8 2))) := by rfl

theorem findSBlk_27_2 : findSBlk 2 (FnD.blocks SFN_27) = some ((Blk.mk 2 [] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 8) [])) [(0, 4)] 3))) := by rfl

theorem findSBlk_27_3 : findSBlk 3 (FnD.blocks SFN_27) = some ((Blk.mk 3 [(SSt.sAssign 7 (SRV.sCast (SRV.sConst (SConst.cFn 47))))] (STm.sGoto 5))) := by rfl

theorem findSBlk_27_4 : findSBlk 4 (FnD.blocks SFN_27) = some ((Blk.mk 4 [(SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 7 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] (STm.sGoto 5))) := by rfl

theorem findSBlk_27_5 : findSBlk 5 (FnD.blocks SFN_27) = some ((Blk.mk 5 [(SSt.sAssign 12 (SRV.sRead (P.mk (SRoot.loc 7) []))), (SSt.sAssign 13 (SRV.sRead (P.mk (SRoot.loc 1) [(SStep.field 0), SStep.deref])))] (STm.sCallDyn (SRV.sRead (P.mk (SRoot.loc 12) [])) [(SRV.sRead (P.mk (SRoot.loc 13) []))] 11 6))) := by rfl

theorem findSBlk_27_6 : findSBlk 6 (FnD.blocks SFN_27) = some ((Blk.mk 6 [] (STm.sCallFn 6 [] 0 7))) := by rfl

theorem findSBlk_27_7 : findSBlk 7 (FnD.blocks SFN_27) = some ((Blk.mk 7 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_27_8 : findSBlk 8 (FnD.blocks SFN_27) = some ((Blk.mk 8 [] STm.sResume)) := by rfl

theorem findSBlk_27_9 : findSBlk 9 (FnD.blocks SFN_27) = some ((Blk.mk 9 [] STm.sResume)) := by rfl

theorem findSBlk_27_10 : findSBlk 10 (FnD.blocks SFN_27) = some ((Blk.mk 10 [] STm.sResume)) := by rfl

theorem findSBlk_27_11 : findSBlk 11 (FnD.blocks SFN_27) = some ((Blk.mk 11 [] STm.sResume)) := by rfl

theorem findSBlk_37_0 : findSBlk 0 (FnD.blocks SFN_37) = some ((Blk.mk 0 [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 51 [(SRV.sRead (P.mk (SRoot.loc 5) []))] 4 1))) := by rfl

theorem findSBlk_37_1 : findSBlk 1 (FnD.blocks SFN_37) = some ((Blk.mk 1 [(SSt.sAssign 6 (SRV.sDisc (P.mk (SRoot.loc 4) [])))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 6) [])) [(1, 2)] 5))) := by rfl

theorem findSBlk_37_2 : findSBlk 2 (FnD.blocks SFN_37) = some ((Blk.mk 2 [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 4) [(SStep.field 0)]))), (SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 8 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 52 [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))] 0 3))) := by rfl

theorem findSBlk_37_3 : findSBlk 3 (FnD.blocks SFN_37) = some ((Blk.mk 3 [] (STm.sGoto 6))) := by rfl

theorem findSBlk_37_4 : findSBlk 4 (FnD.blocks SFN_37) = some ((Blk.mk 4 [] STm.sResume)) := by rfl

theorem findSBlk_37_5 : findSBlk 5 (FnD.blocks SFN_37) = some ((Blk.mk 5 [(SSt.sAssign 0 (SRV.sConst (SConst.cB false)))] (STm.sGoto 6))) := by rfl

theorem findSBlk_37_6 : findSBlk 6 (FnD.blocks SFN_37) = some ((Blk.mk 6 [] STm.sRet)) := by rfl

theorem findSBlk_37_7 : findSBlk 7 (FnD.blocks SFN_37) = some ((Blk.mk 7 [] STm.sResume)) := by rfl

theorem findSBlk_41_0 : findSBlk 0 (FnD.blocks SFN_41) = some ((Blk.mk 0 [] (STm.sCallFn 54 [(SRV.sConst (SConst.cU 0))] 1 1))) := by rfl

theorem findSBlk_41_1 : findSBlk 1 (FnD.blocks SFN_41) = some ((Blk.mk 1 [(SSt.sAssign 2 (SRV.sAgg []))] (STm.sCallFn 55 [(SRV.sRead (P.mk (SRoot.loc 1) [])), (SRV.sRead (P.mk (SRoot.loc 2) []))] 0 2))) := by rfl

theorem findSBlk_41_2 : findSBlk 2 (FnD.blocks SFN_41) = some ((Blk.mk 2 [] STm.sRet)) := by rfl

end StdChain
end MirAlloc
