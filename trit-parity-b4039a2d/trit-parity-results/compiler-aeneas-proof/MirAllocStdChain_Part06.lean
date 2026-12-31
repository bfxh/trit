import MirAllocHeapLemmas
import MirAllocStdChain_Part05

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain
theorem findSBlk_41_3 : findSBlk 3 (FnD.blocks SFN_41) = some ((Blk.mk 3 [] STm.sResume)) := by rfl

theorem findSBlk_41_4 : findSBlk 4 (FnD.blocks SFN_41) = some ((Blk.mk 4 [] STm.sResume)) := by rfl

theorem findSBlk_42_0 : findSBlk 0 (FnD.blocks SFN_42) = some ((Blk.mk 0 [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.glob 9) [])))] STm.sRet)) := by rfl

theorem findSBlk_52_0 : findSBlk 0 (FnD.blocks SFN_52) = some ((Blk.mk 0 [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 70 [(SRV.sRead (P.mk (SRoot.loc 5) []))] 4 1))) := by rfl

theorem findSBlk_52_1 : findSBlk 1 (FnD.blocks SFN_52) = some ((Blk.mk 1 [(SSt.sAssign 0 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.loc 4) []))))] STm.sRet)) := by rfl

theorem findSBlk_52_2 : findSBlk 2 (FnD.blocks SFN_52) = some ((Blk.mk 2 [] STm.sResume)) := by rfl

theorem findSBlk_70_0 : findSBlk 0 (FnD.blocks SFN_70) = some ((Blk.mk 0 [(SSt.sAssign 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.glob 17) []))))] (STm.sCallFn 104 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sConst (SConst.cU 1))] 4 1))) := by rfl

theorem findSBlk_70_1 : findSBlk 1 (FnD.blocks SFN_70) = some ((Blk.mk 1 [] (STm.sUbT 900010))) := by rfl

theorem findSBlk_70_2 : findSBlk 2 (FnD.blocks SFN_70) = some ((Blk.mk 2 [(SSt.sAssign 2 (SRV.sRead (P.mk (SRoot.loc 4) [(SStep.field 0)]))), (SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 35 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 5 3))) := by rfl

theorem findSBlk_70_3 : findSBlk 3 (FnD.blocks SFN_70) = some ((Blk.mk 3 [(SSt.sAssign 0 (SRV.sBin SBin.sSubUB (SRV.sRead (P.mk (SRoot.loc 2) [])) (SRV.sRead (P.mk (SRoot.loc 5) []))))] STm.sRet)) := by rfl

theorem findSBlk_70_4 : findSBlk 4 (FnD.blocks SFN_70) = some ((Blk.mk 4 [] STm.sResume)) := by rfl

theorem findSBlk_70_5 : findSBlk 5 (FnD.blocks SFN_70) = some ((Blk.mk 5 [] STm.sResume)) := by rfl

theorem findSBlk_70_6 : findSBlk 6 (FnD.blocks SFN_70) = some ((Blk.mk 6 [] (STm.sUbT 900003))) := by rfl

end StdChain
end MirAlloc
