import MirAllocHeapLemmas
import MirAllocStdChain_Part01

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain
def SFN_17 : FnD := (FnD.mk 17 2 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 4) []))))] (STm.sCallFn 26 [(SRV.sRead (P.mk (SRoot.loc 3) []))] 0 1)), (Blk.mk 1 [] STm.sRet), (Blk.mk 2 [] (STm.sUbT 900003))] "")

def SFN_19 : FnD := (FnD.mk 19 0 SFnKind.kBody [(Blk.mk 0 [] (STm.sCallFn 31 [] 0 1)), (Blk.mk 1 [] (STm.sUbT 900003)), (Blk.mk 2 [] (STm.sUbT 900003))] "")

def SFN_20 : FnD := (FnD.mk 20 3 SFnKind.kExt [] "__rust_dealloc")

def SFN_21 : FnD := (FnD.mk 21 1 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 2 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] (STm.sCallFn 35 [(SRV.sRead (P.mk (SRoot.loc 2) []))] 0 1)), (Blk.mk 1 [] STm.sRet), (Blk.mk 2 [] STm.sResume)] "")

def SFN_22 : FnD := (FnD.mk 22 2 SFnKind.kExt [] "__rust_alloc_error_handler")

def SFN_23 : FnD := (FnD.mk 23 2 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 37 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 3 1)), (Blk.mk 1 [] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 3) [])) [(0, 3)] 2)), (Blk.mk 2 [(SSt.sAssign 0 (SRV.sAgg []))] STm.sRet), (Blk.mk 3 [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.glob 20) []))), (SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 6) [SStep.deref])))] (STm.sCallFn 38 [(SRV.sRead (P.mk (SRoot.loc 9) []))] 8 4)), (Blk.mk 4 [] (STm.sCallFn 39 [(SRV.sRead (P.mk (SRoot.loc 8) [])), (SRV.sConst (SConst.cB false))] 7 5)), (Blk.mk 5 [] (STm.sUbT 900003)), (Blk.mk 6 [] (STm.sUbT 900003)), (Blk.mk 7 [] STm.sTermT), (Blk.mk 8 [] STm.sTermT)] "")

def SFN_24 : FnD := (FnD.mk 24 1 SFnKind.kBody [(Blk.mk 0 [] (STm.sCallFn 41 [] 2 1)), (Blk.mk 1 [(SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 5) []))] 4 2)), (Blk.mk 2 [] (STm.sCallFn 42 [] 6 3)), (Blk.mk 3 [] (STm.sCallFn 43 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))] 3 4)), (Blk.mk 4 [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sRaw (P.mk (SRoot.loc 9) [SStep.deref]))), (SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 12) []))] 11 5)), (Blk.mk 5 [] (STm.sCallFn 44 [(SRV.sRead (P.mk (SRoot.loc 8) [])), (SRV.sRead (P.mk (SRoot.loc 10) [])), (SRV.sRead (P.mk (SRoot.loc 11) []))] 7 6)), (Blk.mk 6 [(SSt.sAssign 14 (SRV.sRead (P.mk (SRoot.loc 7) []))), (SSt.sAssign 13 (SRV.sBin SBin.sNe (SRV.sRead (P.mk (SRoot.loc 14) [])) (SRV.sConst (SConst.cU 0))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 13) [])) [(0, 9)] 7)), (Blk.mk 7 [] (STm.sCallFn 41 [] 0 10)), (Blk.mk 8 [] STm.sResume), (Blk.mk 9 [(SSt.sAssign 15 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 15) []))))] (STm.sGoto 10)), (Blk.mk 10 [] STm.sRet), (Blk.mk 11 [] (STm.sUbT 900003)), (Blk.mk 12 [] STm.sResume), (Blk.mk 13 [] STm.sResume), (Blk.mk 14 [] STm.sResume), (Blk.mk 15 [] STm.sResume), (Blk.mk 16 [] STm.sResume)] "")

def SFN_25 : FnD := (FnD.mk 25 1 SFnKind.kExt [] "malloc")

def SFN_26 : FnD := (FnD.mk 26 1 SFnKind.kExt [] "free")

def SFN_27 : FnD := (FnD.mk 27 2 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.glob 7) []))), (SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 5) [SStep.deref]))), (SSt.sAssign 6 (SRV.sAgg []))] (STm.sCallFn 45 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))] 3 1)), (Blk.mk 1 [(SSt.sAssign 9 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 46 [(SRV.sRead (P.mk (SRoot.loc 9) []))] 8 2)), (Blk.mk 2 [] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 8) [])) [(0, 4)] 3)), (Blk.mk 3 [(SSt.sAssign 7 (SRV.sCast (SRV.sConst (SConst.cFn 47))))] (STm.sGoto 5)), (Blk.mk 4 [(SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 7 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] (STm.sGoto 5)), (Blk.mk 5 [(SSt.sAssign 12 (SRV.sRead (P.mk (SRoot.loc 7) []))), (SSt.sAssign 13 (SRV.sRead (P.mk (SRoot.loc 1) [(SStep.field 0), SStep.deref])))] (STm.sCallDyn (SRV.sRead (P.mk (SRoot.loc 12) [])) [(SRV.sRead (P.mk (SRoot.loc 13) []))] 11 6)), (Blk.mk 6 [] (STm.sCallFn 6 [] 0 7)), (Blk.mk 7 [] (STm.sUbT 900003)), (Blk.mk 8 [] STm.sResume), (Blk.mk 9 [] STm.sResume), (Blk.mk 10 [] STm.sResume), (Blk.mk 11 [] STm.sResume)] "")

def SFN_31 : FnD := (FnD.mk 31 0 SFnKind.kExt [] "abort")

def SFN_35 : FnD := (FnD.mk 35 1 SFnKind.kPure [] "")

def SFN_37 : FnD := (FnD.mk 37 2 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 51 [(SRV.sRead (P.mk (SRoot.loc 5) []))] 4 1)), (Blk.mk 1 [(SSt.sAssign 6 (SRV.sDisc (P.mk (SRoot.loc 4) [])))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 6) [])) [(1, 2)] 5)), (Blk.mk 2 [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 4) [(SStep.field 0)]))), (SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 8 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 52 [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))] 0 3)), (Blk.mk 3 [] (STm.sGoto 6)), (Blk.mk 4 [] STm.sResume), (Blk.mk 5 [(SSt.sAssign 0 (SRV.sConst (SConst.cB false)))] (STm.sGoto 6)), (Blk.mk 6 [] STm.sRet), (Blk.mk 7 [] STm.sResume)] "")

def SFN_38 : FnD := (FnD.mk 38 1 SFnKind.kPure [] "")

def SFN_39 : FnD := (FnD.mk 39 2 SFnKind.kPure [] "")

def SFN_41 : FnD := (FnD.mk 41 0 SFnKind.kBody [(Blk.mk 0 [] (STm.sCallFn 54 [(SRV.sConst (SConst.cU 0))] 1 1)), (Blk.mk 1 [(SSt.sAssign 2 (SRV.sAgg []))] (STm.sCallFn 55 [(SRV.sRead (P.mk (SRoot.loc 1) [])), (SRV.sRead (P.mk (SRoot.loc 2) []))] 0 2)), (Blk.mk 2 [] STm.sRet), (Blk.mk 3 [] STm.sResume), (Blk.mk 4 [] STm.sResume)] "")

def SFN_42 : FnD := (FnD.mk 42 0 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.glob 9) [])))] STm.sRet)] "")

def SFN_43 : FnD := (FnD.mk 43 2 SFnKind.kPure [] "")

def SFN_44 : FnD := (FnD.mk 44 3 SFnKind.kExt [] "posix_memalign")

def SFN_45 : FnD := (FnD.mk 45 2 SFnKind.kPure [] "")

def SFN_46 : FnD := (FnD.mk 46 1 SFnKind.kPure [] "")

def SFN_51 : FnD := (FnD.mk 51 1 SFnKind.kPure [] "")

def SFN_52 : FnD := (FnD.mk 52 2 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 70 [(SRV.sRead (P.mk (SRoot.loc 5) []))] 4 1)), (Blk.mk 1 [(SSt.sAssign 0 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.loc 4) []))))] STm.sRet), (Blk.mk 2 [] STm.sResume)] "")

def SFN_54 : FnD := (FnD.mk 54 1 SFnKind.kPure [] "")

def SFN_55 : FnD := (FnD.mk 55 2 SFnKind.kPure [] "")

def SFN_70 : FnD := (FnD.mk 70 1 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.glob 17) []))))] (STm.sCallFn 104 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sConst (SConst.cU 1))] 4 1)), (Blk.mk 1 [] (STm.sUbT 900010)), (Blk.mk 2 [(SSt.sAssign 2 (SRV.sRead (P.mk (SRoot.loc 4) [(SStep.field 0)]))), (SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 35 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 5 3)), (Blk.mk 3 [(SSt.sAssign 0 (SRV.sBin SBin.sSubUB (SRV.sRead (P.mk (SRoot.loc 2) [])) (SRV.sRead (P.mk (SRoot.loc 5) []))))] STm.sRet), (Blk.mk 4 [] STm.sResume), (Blk.mk 5 [] STm.sResume), (Blk.mk 6 [] (STm.sUbT 900003))] "")

def SFN_104 : FnD := (FnD.mk 104 2 SFnKind.kPure [] "")

def S_PROG : List FnD := [SFN_0, SFN_1, SFN_2, SFN_3, SFN_4, SFN_6, SFN_7, SFN_8, SFN_9, SFN_10, SFN_11, SFN_12, SFN_13, SFN_15, SFN_16, SFN_17, SFN_19, SFN_20, SFN_21, SFN_22, SFN_23, SFN_24, SFN_25, SFN_26, SFN_27, SFN_31, SFN_35, SFN_37, SFN_38, SFN_39, SFN_41, SFN_42, SFN_43, SFN_44, SFN_45, SFN_46, SFN_51, SFN_52, SFN_54, SFN_55, SFN_70, SFN_104]

theorem findSFn_0 : findSFn 0 S_PROG = some SFN_0 := by rfl

theorem findSFn_1 : findSFn 1 S_PROG = some SFN_1 := by rfl

theorem findSFn_2 : findSFn 2 S_PROG = some SFN_2 := by rfl

theorem findSFn_3 : findSFn 3 S_PROG = some SFN_3 := by rfl

theorem findSFn_4 : findSFn 4 S_PROG = some SFN_4 := by rfl

theorem findSFn_6 : findSFn 6 S_PROG = some SFN_6 := by rfl

theorem findSFn_7 : findSFn 7 S_PROG = some SFN_7 := by rfl

theorem findSFn_8 : findSFn 8 S_PROG = some SFN_8 := by rfl

theorem findSFn_9 : findSFn 9 S_PROG = some SFN_9 := by rfl

theorem findSFn_10 : findSFn 10 S_PROG = some SFN_10 := by rfl

theorem findSFn_11 : findSFn 11 S_PROG = some SFN_11 := by rfl

theorem findSFn_12 : findSFn 12 S_PROG = some SFN_12 := by rfl

theorem findSFn_13 : findSFn 13 S_PROG = some SFN_13 := by rfl

theorem findSFn_15 : findSFn 15 S_PROG = some SFN_15 := by rfl

theorem findSFn_16 : findSFn 16 S_PROG = some SFN_16 := by rfl

theorem findSFn_17 : findSFn 17 S_PROG = some SFN_17 := by rfl

theorem findSFn_19 : findSFn 19 S_PROG = some SFN_19 := by rfl

theorem findSFn_20 : findSFn 20 S_PROG = some SFN_20 := by rfl

theorem findSFn_21 : findSFn 21 S_PROG = some SFN_21 := by rfl

theorem findSFn_22 : findSFn 22 S_PROG = some SFN_22 := by rfl

theorem findSFn_23 : findSFn 23 S_PROG = some SFN_23 := by rfl

theorem findSFn_24 : findSFn 24 S_PROG = some SFN_24 := by rfl

theorem findSFn_25 : findSFn 25 S_PROG = some SFN_25 := by rfl

theorem findSFn_26 : findSFn 26 S_PROG = some SFN_26 := by rfl

theorem findSFn_27 : findSFn 27 S_PROG = some SFN_27 := by rfl

theorem findSFn_31 : findSFn 31 S_PROG = some SFN_31 := by rfl

theorem findSFn_35 : findSFn 35 S_PROG = some SFN_35 := by rfl

theorem findSFn_37 : findSFn 37 S_PROG = some SFN_37 := by rfl

theorem findSFn_38 : findSFn 38 S_PROG = some SFN_38 := by rfl

theorem findSFn_39 : findSFn 39 S_PROG = some SFN_39 := by rfl

theorem findSFn_41 : findSFn 41 S_PROG = some SFN_41 := by rfl

theorem findSFn_42 : findSFn 42 S_PROG = some SFN_42 := by rfl

end StdChain
end MirAlloc
