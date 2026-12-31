import MirAllocHeapLemmas
import MirAllocStdChain_Part03

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain
theorem findSBlk_0_8 : findSBlk 8 (FnD.blocks SFN_0) = some ((Blk.mk 8 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_1_0 : findSBlk 0 (FnD.blocks SFN_1) = some ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 11 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1))) := by rfl

theorem findSBlk_1_1 : findSBlk 1 (FnD.blocks SFN_1) = some ((Blk.mk 1 [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 12 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 0 2))) := by rfl

theorem findSBlk_1_2 : findSBlk 2 (FnD.blocks SFN_1) = some ((Blk.mk 2 [] STm.sRet)) := by rfl

theorem findSBlk_1_3 : findSBlk 3 (FnD.blocks SFN_1) = some ((Blk.mk 3 [] STm.sResume)) := by rfl

theorem findSBlk_1_4 : findSBlk 4 (FnD.blocks SFN_1) = some ((Blk.mk 4 [] STm.sResume)) := by rfl

theorem findSBlk_2_0 : findSBlk 0 (FnD.blocks SFN_2) = some ((Blk.mk 0 [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 2 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 3) []))]))] (STm.sCallFn 13 [(SRV.sRead (P.mk (SRoot.loc 2) [(SStep.field 0)]))] 0 1))) := by rfl

theorem findSBlk_2_1 : findSBlk 1 (FnD.blocks SFN_2) = some ((Blk.mk 1 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_2_2 : findSBlk 2 (FnD.blocks SFN_2) = some ((Blk.mk 2 [] STm.sResume)) := by rfl

theorem findSBlk_3_0 : findSBlk 0 (FnD.blocks SFN_3) = some ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 15 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 3 1))) := by rfl

theorem findSBlk_3_1 : findSBlk 1 (FnD.blocks SFN_3) = some ((Blk.mk 1 [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 16 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 0 2))) := by rfl

theorem findSBlk_3_2 : findSBlk 2 (FnD.blocks SFN_3) = some ((Blk.mk 2 [] STm.sRet)) := by rfl

theorem findSBlk_3_3 : findSBlk 3 (FnD.blocks SFN_3) = some ((Blk.mk 3 [] STm.sTermT)) := by rfl

theorem findSBlk_3_4 : findSBlk 4 (FnD.blocks SFN_3) = some ((Blk.mk 4 [] STm.sTermT)) := by rfl

theorem findSBlk_4_0 : findSBlk 0 (FnD.blocks SFN_4) = some ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 15 [(SRV.sRead (P.mk (SRoot.loc 6) [])), (SRV.sRead (P.mk (SRoot.loc 7) []))] 5 1))) := by rfl

theorem findSBlk_4_1 : findSBlk 1 (FnD.blocks SFN_4) = some ((Blk.mk 1 [] (STm.sCallFn 17 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 0 2))) := by rfl

theorem findSBlk_4_2 : findSBlk 2 (FnD.blocks SFN_4) = some ((Blk.mk 2 [] STm.sRet)) := by rfl

theorem findSBlk_4_3 : findSBlk 3 (FnD.blocks SFN_4) = some ((Blk.mk 3 [] STm.sTermT)) := by rfl

theorem findSBlk_4_4 : findSBlk 4 (FnD.blocks SFN_4) = some ((Blk.mk 4 [] STm.sTermT)) := by rfl

theorem findSBlk_6_0 : findSBlk 0 (FnD.blocks SFN_6) = some ((Blk.mk 0 [] (STm.sCallFn 19 [] 0 1))) := by rfl

theorem findSBlk_6_1 : findSBlk 1 (FnD.blocks SFN_6) = some ((Blk.mk 1 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_6_2 : findSBlk 2 (FnD.blocks SFN_6) = some ((Blk.mk 2 [] STm.sResume)) := by rfl

theorem findSBlk_8_0 : findSBlk 0 (FnD.blocks SFN_8) = some ((Blk.mk 0 [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 0)])))] STm.sRet)) := by rfl

theorem findSBlk_9_0 : findSBlk 0 (FnD.blocks SFN_9) = some ((Blk.mk 0 [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] STm.sRet)) := by rfl

theorem findSBlk_12_0 : findSBlk 0 (FnD.blocks SFN_12) = some ((Blk.mk 0 [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 5) []))] 4 1))) := by rfl

theorem findSBlk_12_1 : findSBlk 1 (FnD.blocks SFN_12) = some ((Blk.mk 1 [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 9 [(SRV.sRead (P.mk (SRoot.loc 7) []))] 6 2))) := by rfl

theorem findSBlk_12_2 : findSBlk 2 (FnD.blocks SFN_12) = some ((Blk.mk 2 [] (STm.sCallFn 20 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))] 0 3))) := by rfl

theorem findSBlk_12_3 : findSBlk 3 (FnD.blocks SFN_12) = some ((Blk.mk 3 [] STm.sRet)) := by rfl

theorem findSBlk_12_4 : findSBlk 4 (FnD.blocks SFN_12) = some ((Blk.mk 4 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_12_5 : findSBlk 5 (FnD.blocks SFN_12) = some ((Blk.mk 5 [] STm.sResume)) := by rfl

theorem findSBlk_12_6 : findSBlk 6 (FnD.blocks SFN_12) = some ((Blk.mk 6 [] STm.sResume)) := by rfl

theorem findSBlk_13_0 : findSBlk 0 (FnD.blocks SFN_13) = some ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1))) := by rfl

theorem findSBlk_13_1 : findSBlk 1 (FnD.blocks SFN_13) = some ((Blk.mk 1 [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 5 2))) := by rfl

theorem findSBlk_13_2 : findSBlk 2 (FnD.blocks SFN_13) = some ((Blk.mk 2 [] (STm.sCallFn 22 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 2 3))) := by rfl

theorem findSBlk_13_3 : findSBlk 3 (FnD.blocks SFN_13) = some ((Blk.mk 3 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_13_4 : findSBlk 4 (FnD.blocks SFN_13) = some ((Blk.mk 4 [] STm.sResume)) := by rfl

theorem findSBlk_13_5 : findSBlk 5 (FnD.blocks SFN_13) = some ((Blk.mk 5 [] STm.sResume)) := by rfl

theorem findSBlk_13_6 : findSBlk 6 (FnD.blocks SFN_13) = some ((Blk.mk 6 [] STm.sResume)) := by rfl

theorem findSBlk_15_0 : findSBlk 0 (FnD.blocks SFN_15) = some ((Blk.mk 0 [(SSt.sAssign 10 SRV.sUbChecks), (SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 10) [])))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 3) [])) [(0, 4)] 1))) := by rfl

theorem findSBlk_15_1 : findSBlk 1 (FnD.blocks SFN_15) = some ((Blk.mk 1 [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 23 [(SRV.sRead (P.mk (SRoot.loc 5) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))] 4 2))) := by rfl

theorem findSBlk_15_2 : findSBlk 2 (FnD.blocks SFN_15) = some ((Blk.mk 2 [] (STm.sGoto 4))) := by rfl

theorem findSBlk_15_3 : findSBlk 3 (FnD.blocks SFN_15) = some ((Blk.mk 3 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_15_4 : findSBlk 4 (FnD.blocks SFN_15) = some ((Blk.mk 4 [(SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 9 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) [])))), (SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))] STm.sRet)) := by rfl

theorem findSBlk_16_0 : findSBlk 0 (FnD.blocks SFN_16) = some ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1))) := by rfl

theorem findSBlk_16_1 : findSBlk 1 (FnD.blocks SFN_16) = some ((Blk.mk 1 [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 2) [])) [(0, 13)] 2))) := by rfl

theorem findSBlk_16_2 : findSBlk 2 (FnD.blocks SFN_16) = some ((Blk.mk 2 [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 7) []))] 6 3))) := by rfl

theorem findSBlk_16_3 : findSBlk 3 (FnD.blocks SFN_16) = some ((Blk.mk 3 [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 9) []))] 8 4))) := by rfl

theorem findSBlk_16_4 : findSBlk 4 (FnD.blocks SFN_16) = some ((Blk.mk 4 [(SSt.sAssign 5 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 6) [])) (SRV.sRead (P.mk (SRoot.loc 8) []))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 5) [])) [(0, 10)] 5))) := by rfl

theorem findSBlk_16_5 : findSBlk 5 (FnD.blocks SFN_16) = some ((Blk.mk 5 [(SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 12) []))] 11 6))) := by rfl

theorem findSBlk_16_6 : findSBlk 6 (FnD.blocks SFN_16) = some ((Blk.mk 6 [] (STm.sCallFn 25 [(SRV.sRead (P.mk (SRoot.loc 11) []))] 10 7))) := by rfl

theorem findSBlk_16_7 : findSBlk 7 (FnD.blocks SFN_16) = some ((Blk.mk 7 [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] (STm.sGoto 16))) := by rfl

theorem findSBlk_16_8 : findSBlk 8 (FnD.blocks SFN_16) = some ((Blk.mk 8 [] (STm.sUbT 900003))) := by rfl

theorem findSBlk_16_9 : findSBlk 9 (FnD.blocks SFN_16) = some ((Blk.mk 9 [] STm.sResume)) := by rfl

theorem findSBlk_16_10 : findSBlk 10 (FnD.blocks SFN_16) = some ((Blk.mk 10 [] (STm.sGoto 14))) := by rfl

theorem findSBlk_16_11 : findSBlk 11 (FnD.blocks SFN_16) = some ((Blk.mk 11 [] STm.sResume)) := by rfl

theorem findSBlk_16_12 : findSBlk 12 (FnD.blocks SFN_16) = some ((Blk.mk 12 [] STm.sResume)) := by rfl

theorem findSBlk_16_13 : findSBlk 13 (FnD.blocks SFN_16) = some ((Blk.mk 13 [] (STm.sGoto 14))) := by rfl

theorem findSBlk_16_14 : findSBlk 14 (FnD.blocks SFN_16) = some ((Blk.mk 14 [(SSt.sAssign 14 (SRV.sRef (P.mk (SRoot.loc 1) []))), (SSt.sAssign 13 (SRV.sRef (P.mk (SRoot.loc 14) [SStep.deref])))] (STm.sCallFn 24 [(SRV.sRead (P.mk (SRoot.loc 13) []))] 0 15))) := by rfl

theorem findSBlk_16_15 : findSBlk 15 (FnD.blocks SFN_16) = some ((Blk.mk 15 [] (STm.sGoto 16))) := by rfl

theorem findSBlk_16_16 : findSBlk 16 (FnD.blocks SFN_16) = some ((Blk.mk 16 [] STm.sRet)) := by rfl

end StdChain
end MirAlloc
