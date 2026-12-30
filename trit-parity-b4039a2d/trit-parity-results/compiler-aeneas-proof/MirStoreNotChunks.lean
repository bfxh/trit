import MirStoreParser
import MirStoreNotAst

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirStore


def ST_NOT_0 : FoldState := initFoldN

def ST_NOT_1 : FoldState := (FoldState.mk 0 [] none [1] true false)

def ST_NOT_2 : FoldState := (FoldState.mk 3 [] none [1] true false)

def ST_NOT_3 : FoldState := (FoldState.mk 6 [] none [1] true false)

def ST_NOT_4 : FoldState := (FoldState.mk 5 [] none [1] true false)

def ST_NOT_5 : FoldState := (FoldState.mk 9 [] none [1] true false)

def ST_NOT_6 : FoldState := (FoldState.mk 13 [] none [1] true false)

def ST_NOT_7 : FoldState := (FoldState.mk 6 [] none [1] true false)

def ST_NOT_8 : FoldState := (FoldState.mk 4 [] none [1] true false)

def ST_NOT_9 : FoldState := (FoldState.mk 3 [] none [1] true false)

def ST_NOT_10 : FoldState := (FoldState.mk 9 [] none [1] true false)

def ST_NOT_11 : FoldState := (FoldState.mk 7 [] none [1] true false)

def ST_NOT_12 : FoldState := (FoldState.mk 6 [] none [1] true false)

def ST_NOT_13 : FoldState := (FoldState.mk 3 [] none [1] true false)

def ST_NOT_14 : FoldState := (FoldState.mk 6 [] none [1] true false)

def ST_NOT_15 : FoldState := (FoldState.mk 4 [] none [1] true false)

def ST_NOT_16 : FoldState := (FoldState.mk 4 [] none [1] true false)

def ST_NOT_17 : FoldState := (FoldState.mk 1 [] none [1] true false)

def ST_NOT_18 : FoldState := (FoldState.mk 1 [] none [1] true false)

def ST_NOT_19 : FoldState := (FoldState.mk 0 [(Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 1 false [] none)) [1] true false)

def ST_NOT_20 : FoldState := (FoldState.mk 0 [(Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 1 false [(.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩))] none)) [1] true false)

def ST_NOT_21 : FoldState := (FoldState.mk 0 [(Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 3 false [] none)) [1] true false)

def ST_NOT_22 : FoldState := (FoldState.mk 0 [(Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] none [1] true false)

def ST_NOT_23 : FoldState := (FoldState.mk 0 [(Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 5 false [(.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩))] none)) [1] true false)

def ST_NOT_24 : FoldState := (FoldState.mk 0 [(Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 5 false [(.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩))] none)) [1] true false)

def ST_NOT_25 : FoldState := (FoldState.mk 0 [(Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 5 false [(.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩))] none)) [1] true false)

def ST_NOT_26 : FoldState := (FoldState.mk 0 [(Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 6 false [(.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩))] none)) [1] true false)

def ST_NOT_27 : FoldState := (FoldState.mk 0 [(Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] none [1] true false)

def ST_NOT_28 : FoldState := (FoldState.mk 0 [(Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] none)) [1] true false)

def ST_NOT_29 : FoldState := (FoldState.mk 0 [(Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 8 false [(.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1)))] none)) [1] true false)

def ST_NOT_30 : FoldState := (FoldState.mk 0 [(Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 8 false [(.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1)))] none)) [1] true false)

def ST_NOT_31 : FoldState := (FoldState.mk 0 [(Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11)), (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue)), (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 10 false [] none)) [1] true false)

def ST_NOT_32 : FoldState := (FoldState.mk 0 [(Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11)), (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue)), (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 10 false [(.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩))] none)) [1] true false)

def ST_NOT_33 : FoldState := (FoldState.mk 0 [(Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue)), (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11)), (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue)), (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 11 false [] none)) [1] true false)

def ST_NOT_34 : FoldState := (FoldState.mk 0 [(Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue)), (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11)), (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue)), (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 11 false [(.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩))] none)) [1] true false)

def ST_NOT_35 : FoldState := (FoldState.mk 0 [(Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16)), (Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue)), (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11)), (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue)), (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩))] none)) [1] true false)

def ST_NOT_36 : FoldState := (FoldState.mk 0 [(Blk.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] (.goto 11)), (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16)), (Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue)), (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11)), (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue)), (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 13 false [] (some (.goto 15)))) [1] true false)

def ST_NOT_37 : FoldState := (FoldState.mk 0 [(Blk.mk 14 false [(.assignP ⟨16, []⟩ .constMax)] (.goto 15)), (Blk.mk 13 false [] (.goto 15)), (Blk.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] (.goto 11)), (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16)), (Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue)), (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11)), (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue)), (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 15 false [] none)) [1] true false)

def ST_NOT_38 : FoldState := (FoldState.mk 0 [(Blk.mk 16 false [(.assignP ⟨53, []⟩ (.bin .add (.readP ⟨56, []⟩) (.constN 1)))] (.goto 18)), (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1)), (Blk.mk 14 false [(.assignP ⟨16, []⟩ .constMax)] (.goto 15)), (Blk.mk 13 false [] (.goto 15)), (Blk.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] (.goto 11)), (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16)), (Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue)), (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11)), (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue)), (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] none [1] true false)

def ST_NOT_39 : FoldState := (FoldState.mk 0 [(Blk.mk 17 false [(.assignP ⟨53, []⟩ (.readP ⟨56, []⟩))] (.goto 18)), (Blk.mk 16 false [(.assignP ⟨53, []⟩ (.bin .add (.readP ⟨56, []⟩) (.constN 1)))] (.goto 18)), (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1)), (Blk.mk 14 false [(.assignP ⟨16, []⟩ .constMax)] (.goto 15)), (Blk.mk 13 false [] (.goto 15)), (Blk.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] (.goto 11)), (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16)), (Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue)), (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11)), (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue)), (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] (some (CurBlock.mk 18 false [] none)) [1] true false)

def ST_NOT_40 : FoldState := (FoldState.mk 0 [(Blk.mk 18 false [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] (.switchInt (.readP ⟨54, []⟩) [(0, 14)] 13)), (Blk.mk 17 false [(.assignP ⟨53, []⟩ (.readP ⟨56, []⟩))] (.goto 18)), (Blk.mk 16 false [(.assignP ⟨53, []⟩ (.bin .add (.readP ⟨56, []⟩) (.constN 1)))] (.goto 18)), (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1)), (Blk.mk 14 false [(.assignP ⟨16, []⟩ .constMax)] (.goto 15)), (Blk.mk 13 false [] (.goto 15)), (Blk.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] (.goto 11)), (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16)), (Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue)), (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11)), (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue)), (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret), (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2)), (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1)), (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5)), (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5)), (Blk.mk 2 false [] .unreachable), (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)), (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))] none [1] true true)

def C_NOT_0 : List (List Nat) := [
  [102, 110, 32, 98, 117, 108, 107, 58, 58, 60, 105, 109, 112, 108, 32, 97, 116, 32, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 57, 51, 58, 49, 58, 32, 57, 51, 58, 49, 50, 62, 58, 58, 110, 111, 116, 40, 95, 49, 58, 32, 38, 109, 117, 116, 32, 84, 114, 105, 86, 101, 99, 41, 32, 45, 62, 32, 40, 41, 32, 123],
  [32, 32, 32, 32, 100, 101, 98, 117, 103, 32, 115, 101, 108, 102, 32, 61, 62, 32, 95, 49, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 48, 58, 32, 40, 41, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 95, 50, 58, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 52, 58, 32, 115, 116, 100, 58, 58, 105, 116, 101, 114, 58, 58, 69, 110, 117, 109, 101, 114, 97, 116, 101, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 62, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 53, 58, 32, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 54, 58, 32, 38, 109, 117, 116, 32, 91, 117, 54, 52, 93, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 55, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 40, 117, 115, 105, 122, 101, 44, 32, 38, 109, 117, 116, 32, 117, 54, 52, 41, 62, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 49, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 38, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 50, 58, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 51, 58, 32, 117, 54, 52, 59]
]

def C_NOT_1 : List (List Nat) := [
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 52, 58, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 53, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 54, 58, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 100, 101, 98, 117, 103, 32, 109, 97, 115, 107, 32, 61, 62, 32, 95, 50, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 100, 101, 98, 117, 103, 32, 105, 116, 101, 114, 32, 61, 62, 32, 95, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 56, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 57, 58, 32, 38, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 100, 101, 98, 117, 103, 32, 119, 32, 61, 62, 32, 95, 56, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 100, 101, 98, 117, 103, 32, 111, 110, 101, 115, 32, 61, 62, 32, 95, 57, 59]
]

def C_NOT_2 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 49, 48, 58, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 100, 101, 98, 117, 103, 32, 120, 32, 61, 62, 32, 95, 49, 48, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 55, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 109, 97, 115, 107, 95, 111, 102, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 53, 51, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 53, 52, 58, 32, 98, 111, 111, 108, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 53, 53, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 55, 51, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 55, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 35, 91, 116, 114, 97, 99, 107, 95, 99, 97, 108, 108, 101, 114, 93, 32, 99, 111, 114, 101, 58, 58, 110, 117, 109, 58, 58, 60, 105, 109, 112, 108, 32, 117, 115, 105, 122, 101, 62, 58, 58, 100, 105, 118, 95, 99, 101, 105, 108, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 53, 54, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 53, 56, 58, 32, 98, 111, 111, 108, 59]
]

def C_NOT_3 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 55, 53, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 53, 55, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 55, 54, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 97, 115, 95, 114, 101, 102, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 52, 52, 58, 32, 105, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 52, 53, 58, 32, 38, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 54, 32, 123]
]

def C_NOT_4 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 38, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 109, 97, 112, 95, 111, 114, 58, 58, 60, 117, 54, 52, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 51, 50, 48, 58, 53, 52, 58, 32, 51, 50, 48, 58, 54, 50, 125, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 52, 54, 58, 32, 38, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 56, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 57, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 84, 114, 105, 86, 101, 99, 58, 58, 110, 111, 116, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 52, 55, 58, 32, 38, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 48, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 35, 91, 116, 114, 97, 99, 107, 95, 99, 97, 108, 108, 101, 114, 93, 32, 60, 86, 101, 99, 60, 117, 54, 52, 62, 32, 97, 115, 32, 73, 110, 100, 101, 120, 60, 117, 115, 105, 122, 101, 62, 62, 58, 58, 105, 110, 100, 101, 120, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 86, 101, 99, 60, 117, 54, 52, 62, 32, 97, 115, 32, 68, 101, 114, 101, 102, 62, 58, 58, 100, 101, 114, 101, 102, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 115, 108, 105, 99, 101, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 52, 56, 58, 32, 42, 99, 111, 110, 115, 116, 32, 91, 117, 54, 52, 93, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 52, 57, 58, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 59]
]

def C_NOT_5 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 53, 48, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 58, 58, 112, 116, 114, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 54, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 58, 58, 110, 111, 110, 95, 110, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 53, 49, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 56, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 56, 62, 58, 58, 99, 97, 115, 116, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 56, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 56, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 57, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123]
]

def C_NOT_6 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 55, 48, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 35, 91, 116, 114, 97, 99, 107, 95, 99, 97, 108, 108, 101, 114, 93, 32, 99, 111, 114, 101, 58, 58, 115, 108, 105, 99, 101, 58, 58, 105, 110, 100, 101, 120, 58, 58, 60, 105, 109, 112, 108, 32, 73, 110, 100, 101, 120, 60, 117, 115, 105, 122, 101, 62, 32, 102, 111, 114, 32, 91, 117, 54, 52, 93, 62, 58, 58, 105, 110, 100, 101, 120, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 55, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 35, 91, 116, 114, 97, 99, 107, 95, 99, 97, 108, 108, 101, 114, 93, 32, 60, 117, 115, 105, 122, 101, 32, 97, 115, 32, 83, 108, 105, 99, 101, 73, 110, 100, 101, 120, 60, 91, 117, 54, 52, 93, 62, 62, 58, 58, 105, 110, 100, 101, 120, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 53, 50, 58, 32, 98, 111, 111, 108, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_NOT_7 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 48, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 69, 110, 117, 109, 101, 114, 97, 116, 101, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 62, 32, 97, 115, 32, 73, 116, 101, 114, 97, 116, 111, 114, 62, 58, 58, 110, 101, 120, 116, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 48, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 38, 109, 117, 116, 32, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 50, 58, 32, 40, 117, 115, 105, 122, 101, 44, 32, 98, 111, 111, 108, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 51, 58, 32, 40, 117, 115, 105, 122, 101, 44, 32, 38, 109, 117, 116, 32, 117, 54, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 49, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 51, 49, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 52, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_NOT_8 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 50, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 40, 117, 115, 105, 122, 101, 44, 32, 38, 109, 117, 116, 32, 117, 54, 52, 41, 62, 32, 97, 115, 32, 70, 114, 111, 109, 82, 101, 115, 105, 100, 117, 97, 108, 60, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 33, 62, 62, 62, 58, 58, 102, 114, 111, 109, 95, 114, 101, 115, 105, 100, 117, 97, 108, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 51, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 38, 109, 117, 116, 32, 117, 54, 52, 62, 32, 97, 115, 32, 84, 114, 121, 62, 58, 58, 98, 114, 97, 110, 99, 104, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 51, 52, 58, 32, 38, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 54, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_NOT_9 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 56, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 32, 97, 115, 32, 73, 116, 101, 114, 97, 116, 111, 114, 62, 58, 58, 110, 101, 120, 116, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 51, 53, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 55, 58, 32, 98, 111, 111, 108, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 51, 56, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 57, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 52, 48, 58, 32, 38, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 57, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 51, 54, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 48, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 49, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 35, 91, 116, 114, 97, 99, 107, 95, 99, 97, 108, 108, 101, 114, 93, 32, 99, 111, 114, 101, 58, 58, 110, 117, 109, 58, 58, 60, 105, 109, 112, 108, 32, 117, 115, 105, 122, 101, 62, 58, 58, 117, 110, 99, 104, 101, 99, 107, 101, 100, 95, 115, 117, 98, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 117, 98, 95, 99, 104, 101, 99, 107, 115, 58, 58, 99, 104, 101, 99, 107, 95, 108, 97, 110, 103, 117, 97, 103, 101, 95, 117, 98, 41, 32, 123]
]

def C_NOT_10 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 54, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 117, 98, 95, 99, 104, 101, 99, 107, 115, 58, 58, 99, 104, 101, 99, 107, 95, 108, 97, 110, 103, 117, 97, 103, 101, 95, 117, 98, 58, 58, 114, 117, 110, 116, 105, 109, 101, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 119, 105, 116, 104, 111, 117, 116, 95, 112, 114, 111, 118, 101, 110, 97, 110, 99, 101, 95, 109, 117, 116, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 109, 117, 116, 95, 112, 116, 114, 58, 58, 60, 105, 109, 112, 108, 32, 42, 109, 117, 116, 32, 117, 54, 52, 62, 58, 58, 97, 100, 100, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 109, 117, 116, 95, 112, 116, 114, 58, 58, 60, 105, 109, 112, 108, 32, 42, 109, 117, 116, 32, 117, 54, 52, 62, 58, 58, 99, 97, 115, 116, 58, 58, 60, 40, 41, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 56, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 32, 97, 115, 32, 80, 97, 114, 116, 105, 97, 108, 69, 113, 62, 58, 58, 101, 113, 41, 32, 123]
]

def C_NOT_11 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 52, 49, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 52, 50, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 57, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 48, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 100, 100, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 52, 51, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_NOT_12 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 109, 117, 116, 58, 58, 60, 39, 95, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 86, 101, 99, 60, 117, 54, 52, 62, 32, 97, 115, 32, 68, 101, 114, 101, 102, 77, 117, 116, 62, 58, 58, 100, 101, 114, 101, 102, 95, 109, 117, 116, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 56, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 109, 117, 116, 95, 115, 108, 105, 99, 101, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 57, 58, 32, 42, 109, 117, 116, 32, 91, 117, 54, 52, 93, 59]
]

def C_NOT_13 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 48, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 49, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 57, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 109, 117, 116, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 48, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 58, 58, 112, 116, 114, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 58, 58, 110, 111, 110, 95, 110, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 50, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 56, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 56, 62, 58, 58, 99, 97, 115, 116, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 56, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_NOT_14 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 54, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 99, 111, 114, 101, 58, 58, 115, 108, 105, 99, 101, 58, 58, 60, 105, 109, 112, 108, 32, 91, 117, 54, 52, 93, 62, 58, 58, 105, 116, 101, 114, 95, 109, 117, 116, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 58, 58, 60, 39, 95, 44, 32, 117, 54, 52, 62, 58, 58, 110, 101, 119, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 52, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 91, 117, 54, 52, 93, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 54, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 56, 32, 123]
]

def C_NOT_15 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 50, 51, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 57, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 50, 53, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 48, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 119, 105, 116, 104, 111, 117, 116, 95, 112, 114, 111, 118, 101, 110, 97, 110, 99, 101, 95, 109, 117, 116, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 54, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 35, 91, 116, 114, 97, 99, 107, 95, 99, 97, 108, 108, 101, 114, 93, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 109, 117, 116, 95, 112, 116, 114, 58, 58, 60, 105, 109, 112, 108, 32, 42, 109, 117, 116, 32, 117, 54, 52, 62, 58, 58, 97, 100, 100, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_NOT_16 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 91, 117, 54, 52, 93, 62, 58, 58, 102, 114, 111, 109, 95, 109, 117, 116, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 55, 58, 32, 42, 109, 117, 116, 32, 91, 117, 54, 52, 93, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 91, 117, 54, 52, 93, 62, 58, 58, 99, 97, 115, 116, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 56, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 57, 58, 32, 42, 109, 117, 116, 32, 91, 117, 54, 52, 93, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 91, 117, 54, 52, 93, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_NOT_17 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 32, 97, 115, 32, 73, 116, 101, 114, 97, 116, 111, 114, 62, 58, 58, 101, 110, 117, 109, 101, 114, 97, 116, 101, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 56, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 69, 110, 117, 109, 101, 114, 97, 116, 101, 58, 58, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 62, 58, 58, 110, 101, 119, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 57, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 69, 110, 117, 109, 101, 114, 97, 116, 101, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 62, 32, 97, 115, 32, 73, 110, 116, 111, 73, 116, 101, 114, 97, 116, 111, 114, 62, 58, 58, 105, 110, 116, 111, 95, 105, 116, 101, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 125],
  [32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 108, 97, 115, 116, 95, 109, 97, 115, 107, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 55, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 56, 58, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_NOT_18 : List (List Nat) := [
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 48, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 42, 95, 49, 41, 46, 48, 58, 32, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 55, 32, 61, 32, 82, 101, 109, 40, 99, 111, 112, 121, 32, 95, 51, 44, 32, 99, 111, 110, 115, 116, 32, 54, 52, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 99, 111, 112, 121, 32, 95, 49, 55, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 52, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 51, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 58, 32, 123]
]

def C_NOT_19 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 53, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 95, 52, 46, 48, 58, 32, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 54, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 95, 52, 46, 48, 58, 32, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 41, 46, 49, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 56, 32, 61, 32, 99, 111, 112, 121, 32, 95, 51, 54, 32, 97, 115, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 49, 32, 61, 32, 99, 111, 112, 121, 32, 95, 51, 53, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59]
]

def C_NOT_20 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 50, 32, 61, 32, 99, 111, 112, 121, 32, 95, 51, 56, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 55, 32, 61, 32, 69, 113, 40, 99, 111, 112, 121, 32, 95, 52, 49, 44, 32, 99, 111, 112, 121, 32, 95, 52, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 51, 55, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 56, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 55, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 50, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 58, 32, 123]
]

def C_NOT_21 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 56, 32, 61, 32, 83, 104, 108, 40, 99, 111, 110, 115, 116, 32, 49, 95, 117, 54, 52, 44, 32, 99, 111, 112, 121, 32, 95, 49, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 32, 61, 32, 83, 117, 98, 40, 109, 111, 118, 101, 32, 95, 49, 56, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 54, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 52, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 32, 61, 32, 99, 111, 110, 115, 116, 32, 117, 54, 52, 58, 58, 77, 65, 88, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 59],
  [32, 32, 32, 32, 125],
  []
]

def C_NOT_22 : List (List Nat) := [
  [32, 32, 32, 32, 98, 98, 53, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 50, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 40, 40, 40, 42, 95, 49, 41, 46, 49, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 46, 48, 58, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 60, 117, 54, 52, 62, 41, 46, 48, 58, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 56, 62, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 48, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 50, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 49, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 40, 42, 95, 49, 41, 46, 49, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 46, 49, 58, 32, 117, 115, 105, 122, 101, 41, 59]
]

def C_NOT_23 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 57, 32, 61, 32, 42, 109, 117, 116, 32, 91, 117, 54, 52, 93, 32, 102, 114, 111, 109, 32, 40, 99, 111, 112, 121, 32, 95, 50, 48, 44, 32, 99, 111, 112, 121, 32, 95, 50, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 54, 32, 61, 32, 38, 109, 117, 116, 32, 40, 42, 95, 49, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 55, 32, 61, 32, 38, 114, 97, 119, 32, 109, 117, 116, 32, 40, 42, 95, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 52, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 55, 32, 97, 115, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 91, 117, 54, 52, 93, 62, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 56, 41, 59]
]

def C_NOT_24 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 57, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 52, 32, 97, 115, 32, 42, 109, 117, 116, 32, 91, 117, 54, 52, 93, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 56, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 57, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 80, 116, 114, 84, 111, 80, 116, 114, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 51, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 56, 32, 97, 115, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 54, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 51, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 53, 32, 61, 32, 79, 102, 102, 115, 101, 116, 40, 99, 111, 112, 121, 32, 95, 50, 54, 44, 32, 99, 111, 112, 121, 32, 95, 50, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 32, 61, 32, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 58, 58, 60, 39, 95, 44, 32, 117, 54, 52, 62, 32, 123, 32, 112, 116, 114, 58, 32, 99, 111, 112, 121, 32, 95, 50, 51, 44, 32, 101, 110, 100, 95, 111, 114, 95, 108, 101, 110, 58, 32, 99, 111, 112, 121, 32, 95, 50, 53, 44, 32, 95, 109, 97, 114, 107, 101, 114, 58, 32, 99, 111, 110, 115, 116, 32, 80, 104, 97, 110, 116, 111, 109, 68, 97, 116, 97, 58, 58, 60, 38, 109, 117, 116, 32, 117, 54, 52, 62, 32, 125, 59]
]

def C_NOT_25 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 32, 61, 32, 69, 110, 117, 109, 101, 114, 97, 116, 101, 58, 58, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 62, 32, 123, 32, 105, 116, 101, 114, 58, 32, 99, 111, 112, 121, 32, 95, 53, 44, 32, 99, 111, 117, 110, 116, 58, 32, 99, 111, 110, 115, 116, 32, 48, 95, 117, 115, 105, 122, 101, 32, 125, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 54, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 40, 95, 52, 46, 49, 58, 32, 117, 115, 105, 122, 101, 41, 32, 61, 32, 109, 111, 118, 101, 32, 40, 95, 51, 50, 46, 48, 58, 32, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 51, 32, 61, 32, 40, 99, 111, 112, 121, 32, 95, 51, 49, 44, 32, 99, 111, 112, 121, 32, 95, 51, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 40, 117, 115, 105, 122, 101, 44, 32, 38, 109, 117, 116, 32, 117, 54, 52, 41, 62, 58, 58, 83, 111, 109, 101, 40, 109, 111, 118, 101, 32, 95, 51, 51, 41, 59]
]

def C_NOT_26 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 56, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 40, 95, 55, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 40, 117, 115, 105, 122, 101, 44, 32, 38, 109, 117, 116, 32, 117, 54, 52, 41, 41, 46, 48, 58, 32, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 40, 95, 55, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 40, 117, 115, 105, 122, 101, 44, 32, 38, 109, 117, 116, 32, 117, 54, 52, 41, 41, 46, 49, 58, 32, 38, 109, 117, 116, 32, 117, 54, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 52, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 52, 52, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 57, 44, 32, 49, 58, 32, 98, 98, 49, 48, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 50, 93, 59],
  [32, 32, 32, 32, 125]
]

def C_NOT_27 : List (List Nat) := [
  [],
  [32, 32, 32, 32, 98, 98, 55, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 48, 32, 61, 32, 99, 111, 110, 115, 116, 32, 40, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 54, 41, 59]
]

def C_NOT_28 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 114, 101, 116, 117, 114, 110, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 56, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 51, 32, 61, 32, 79, 102, 102, 115, 101, 116, 40, 99, 111, 112, 121, 32, 95, 52, 49, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 57, 32, 61, 32, 99, 111, 112, 121, 32, 95, 52, 51, 32, 97, 115, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 51, 41, 59]
]

def C_NOT_29 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 40, 40, 95, 52, 46, 48, 58, 32, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 77, 117, 116, 60, 39, 95, 44, 32, 117, 54, 52, 62, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 41, 32, 61, 32, 109, 111, 118, 101, 32, 95, 51, 57, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 48, 32, 61, 32, 38, 109, 117, 116, 32, 40, 42, 95, 52, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 48, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 38, 109, 117, 116, 32, 117, 54, 52, 62, 58, 58, 83, 111, 109, 101, 40, 99, 111, 112, 121, 32, 95, 52, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 52, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 95, 51, 48, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 38, 109, 117, 116, 32, 117, 54, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 49, 41, 59]
]

def C_NOT_30 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 49, 32, 61, 32, 99, 111, 112, 121, 32, 40, 95, 52, 46, 49, 58, 32, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 50, 32, 61, 32, 65, 100, 100, 87, 105, 116, 104, 79, 118, 101, 114, 102, 108, 111, 119, 40, 99, 111, 112, 121, 32, 40, 95, 52, 46, 49, 58, 32, 117, 115, 105, 122, 101, 41, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 97, 115, 115, 101, 114, 116, 40, 33, 109, 111, 118, 101, 32, 40, 95, 51, 50, 46, 49, 58, 32, 98, 111, 111, 108, 41, 44, 32, 34, 97, 116, 116, 101, 109, 112, 116, 32, 116, 111, 32, 99, 111, 109, 112, 117, 116, 101, 32, 96, 123, 125, 32, 43, 32, 123, 125, 96, 44, 32, 119, 104, 105, 99, 104, 32, 119, 111, 117, 108, 100, 32, 111, 118, 101, 114, 102, 108, 111, 119, 34, 44, 32, 99, 111, 112, 121, 32, 40, 95, 52, 46, 49, 58, 32, 117, 115, 105, 122, 101, 41, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 115, 105, 122, 101, 41, 32, 45, 62, 32, 91, 115, 117, 99, 99, 101, 115, 115, 58, 32, 98, 98, 54, 44, 32, 117, 110, 119, 105, 110, 100, 32, 99, 111, 110, 116, 105, 110, 117, 101, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 57, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 48, 32, 61, 32, 99, 111, 110, 115, 116, 32, 48, 95, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 49, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 48, 58, 32, 123]
]

def C_NOT_31 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 53, 32, 61, 32, 38, 40, 40, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 49, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 38, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 83, 111, 109, 101, 40, 99, 111, 112, 121, 32, 95, 52, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 54, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 95, 49, 49, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 38, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 49, 41, 59]
]

def C_NOT_32 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 49, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 40, 40, 42, 95, 52, 54, 41, 46, 48, 58, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 60, 117, 54, 52, 62, 41, 46, 48, 58, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 56, 62, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 57, 32, 61, 32, 99, 111, 112, 121, 32, 95, 53, 49, 32, 97, 115, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 48, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 42, 95, 52, 54, 41, 46, 49, 58, 32, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 56, 32, 61, 32, 42, 99, 111, 110, 115, 116, 32, 91, 117, 54, 52, 93, 32, 102, 114, 111, 109, 32, 40, 99, 111, 112, 121, 32, 95, 52, 57, 44, 32, 99, 111, 112, 121, 32, 95, 53, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 50, 32, 61, 32, 76, 116, 40, 99, 111, 112, 121, 32, 95, 56, 44, 32, 99, 111, 112, 121, 32, 95, 53, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 97, 115, 115, 101, 114, 116, 40, 109, 111, 118, 101, 32, 95, 53, 50, 44, 32, 34, 105, 110, 100, 101, 120, 32, 111, 117, 116, 32, 111, 102, 32, 98, 111, 117, 110, 100, 115, 58, 32, 116, 104, 101, 32, 108, 101, 110, 103, 116, 104, 32, 105, 115, 32, 123, 125, 32, 98, 117, 116, 32, 116, 104, 101, 32, 105, 110, 100, 101, 120, 32, 105, 115, 32, 123, 125, 34, 44, 32, 99, 111, 112, 121, 32, 95, 53, 48, 44, 32, 99, 111, 112, 121, 32, 95, 56, 41, 32, 45, 62, 32, 91, 115, 117, 99, 99, 101, 115, 115, 58, 32, 98, 98, 49, 50, 44, 32, 117, 110, 119, 105, 110, 100, 32, 99, 111, 110, 116, 105, 110, 117, 101, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 49, 58, 32, 123]
]

def C_NOT_33 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 52, 32, 61, 32, 99, 111, 112, 121, 32, 40, 42, 95, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 51, 32, 61, 32, 66, 105, 116, 79, 114, 40, 109, 111, 118, 101, 32, 95, 49, 52, 44, 32, 109, 111, 118, 101, 32, 95, 49, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 50, 32, 61, 32, 78, 111, 116, 40, 109, 111, 118, 101, 32, 95, 49, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 53, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 42, 95, 49, 41, 46, 48, 58, 32, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 54, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 59]
]

def C_NOT_34 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 54, 32, 61, 32, 68, 105, 118, 40, 99, 111, 112, 121, 32, 95, 49, 53, 44, 32, 99, 111, 110, 115, 116, 32, 54, 52, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 55, 32, 61, 32, 82, 101, 109, 40, 99, 111, 112, 121, 32, 95, 49, 53, 44, 32, 99, 111, 110, 115, 116, 32, 54, 52, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 56, 32, 61, 32, 71, 116, 40, 99, 111, 112, 121, 32, 95, 53, 55, 44, 32, 99, 111, 110, 115, 116, 32, 48, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 53, 56, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 49, 55, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 49, 54, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 50, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 55, 32, 61, 32, 38, 40, 42, 95, 52, 56, 41, 91, 95, 56, 93, 59]
]

def C_NOT_35 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 48, 32, 61, 32, 99, 111, 112, 121, 32, 40, 42, 95, 52, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 49, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 51, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 53, 59]
]

def C_NOT_36 : List (List Nat) := [
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 52, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 54, 32, 61, 32, 99, 111, 110, 115, 116, 32, 117, 54, 52, 58, 58, 77, 65, 88, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 53, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 53, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 53, 41, 59]
]

def C_NOT_37 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 40, 42, 95, 57, 41, 32, 61, 32, 66, 105, 116, 65, 110, 100, 40, 109, 111, 118, 101, 32, 95, 49, 50, 44, 32, 109, 111, 118, 101, 32, 95, 49, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 54, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 51, 32, 61, 32, 65, 100, 100, 40, 99, 111, 112, 121, 32, 95, 53, 54, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 56, 59],
  [32, 32, 32, 32, 125]
]

def C_NOT_38 : List (List Nat) := [
  [],
  [32, 32, 32, 32, 98, 98, 49, 55, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 51, 32, 61, 32, 99, 111, 112, 121, 32, 95, 53, 54, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 56, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 56, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 53, 41, 59]
]

def C_NOT_39 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 53, 32, 61, 32, 65, 100, 100, 40, 99, 111, 112, 121, 32, 95, 56, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 52, 32, 61, 32, 69, 113, 40, 109, 111, 118, 101, 32, 95, 53, 51, 44, 32, 109, 111, 118, 101, 32, 95, 53, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 53, 52, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 49, 52, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 49, 51, 93, 59],
  [32, 32, 32, 32, 125],
  [125],
  []
]

def ALL_LINES_NOT : List (List Nat) := C_NOT_0 ++ (C_NOT_1 ++ (C_NOT_2 ++ (C_NOT_3 ++ (C_NOT_4 ++ (C_NOT_5 ++ (C_NOT_6 ++ (C_NOT_7 ++ (C_NOT_8 ++ (C_NOT_9 ++ (C_NOT_10 ++ (C_NOT_11 ++ (C_NOT_12 ++ (C_NOT_13 ++ (C_NOT_14 ++ (C_NOT_15 ++ (C_NOT_16 ++ (C_NOT_17 ++ (C_NOT_18 ++ (C_NOT_19 ++ (C_NOT_20 ++ (C_NOT_21 ++ (C_NOT_22 ++ (C_NOT_23 ++ (C_NOT_24 ++ (C_NOT_25 ++ (C_NOT_26 ++ (C_NOT_27 ++ (C_NOT_28 ++ (C_NOT_29 ++ (C_NOT_30 ++ (C_NOT_31 ++ (C_NOT_32 ++ (C_NOT_33 ++ (C_NOT_34 ++ (C_NOT_35 ++ (C_NOT_36 ++ (C_NOT_37 ++ (C_NOT_38 ++ (C_NOT_39)))))))))))))))))))))))))))))))))))))))

theorem chunk_NOT_0_ok : parseLinesS C_NOT_0 ST_NOT_0 = some ST_NOT_1 := by decide

theorem chunk_NOT_1_ok : parseLinesS C_NOT_1 ST_NOT_1 = some ST_NOT_2 := by decide

theorem chunk_NOT_2_ok : parseLinesS C_NOT_2 ST_NOT_2 = some ST_NOT_3 := by decide

theorem chunk_NOT_3_ok : parseLinesS C_NOT_3 ST_NOT_3 = some ST_NOT_4 := by decide

theorem chunk_NOT_4_ok : parseLinesS C_NOT_4 ST_NOT_4 = some ST_NOT_5 := by decide

theorem chunk_NOT_5_ok : parseLinesS C_NOT_5 ST_NOT_5 = some ST_NOT_6 := by decide

theorem chunk_NOT_6_ok : parseLinesS C_NOT_6 ST_NOT_6 = some ST_NOT_7 := by decide

theorem chunk_NOT_7_ok : parseLinesS C_NOT_7 ST_NOT_7 = some ST_NOT_8 := by decide

theorem chunk_NOT_8_ok : parseLinesS C_NOT_8 ST_NOT_8 = some ST_NOT_9 := by decide

theorem chunk_NOT_9_ok : parseLinesS C_NOT_9 ST_NOT_9 = some ST_NOT_10 := by decide

theorem chunk_NOT_10_ok : parseLinesS C_NOT_10 ST_NOT_10 = some ST_NOT_11 := by decide

theorem chunk_NOT_11_ok : parseLinesS C_NOT_11 ST_NOT_11 = some ST_NOT_12 := by decide

theorem chunk_NOT_12_ok : parseLinesS C_NOT_12 ST_NOT_12 = some ST_NOT_13 := by decide

theorem chunk_NOT_13_ok : parseLinesS C_NOT_13 ST_NOT_13 = some ST_NOT_14 := by decide

theorem chunk_NOT_14_ok : parseLinesS C_NOT_14 ST_NOT_14 = some ST_NOT_15 := by decide

theorem chunk_NOT_15_ok : parseLinesS C_NOT_15 ST_NOT_15 = some ST_NOT_16 := by decide

theorem chunk_NOT_16_ok : parseLinesS C_NOT_16 ST_NOT_16 = some ST_NOT_17 := by decide

theorem chunk_NOT_17_ok : parseLinesS C_NOT_17 ST_NOT_17 = some ST_NOT_18 := by decide

theorem chunk_NOT_18_ok : parseLinesS C_NOT_18 ST_NOT_18 = some ST_NOT_19 := by decide

theorem chunk_NOT_19_ok : parseLinesS C_NOT_19 ST_NOT_19 = some ST_NOT_20 := by decide

theorem chunk_NOT_20_ok : parseLinesS C_NOT_20 ST_NOT_20 = some ST_NOT_21 := by decide

theorem chunk_NOT_21_ok : parseLinesS C_NOT_21 ST_NOT_21 = some ST_NOT_22 := by decide

theorem chunk_NOT_22_ok : parseLinesS C_NOT_22 ST_NOT_22 = some ST_NOT_23 := by decide

theorem chunk_NOT_23_ok : parseLinesS C_NOT_23 ST_NOT_23 = some ST_NOT_24 := by decide

theorem chunk_NOT_24_ok : parseLinesS C_NOT_24 ST_NOT_24 = some ST_NOT_25 := by decide

theorem chunk_NOT_25_ok : parseLinesS C_NOT_25 ST_NOT_25 = some ST_NOT_26 := by decide

theorem chunk_NOT_26_ok : parseLinesS C_NOT_26 ST_NOT_26 = some ST_NOT_27 := by decide

theorem chunk_NOT_27_ok : parseLinesS C_NOT_27 ST_NOT_27 = some ST_NOT_28 := by decide

theorem chunk_NOT_28_ok : parseLinesS C_NOT_28 ST_NOT_28 = some ST_NOT_29 := by decide

theorem chunk_NOT_29_ok : parseLinesS C_NOT_29 ST_NOT_29 = some ST_NOT_30 := by decide

theorem chunk_NOT_30_ok : parseLinesS C_NOT_30 ST_NOT_30 = some ST_NOT_31 := by decide

theorem chunk_NOT_31_ok : parseLinesS C_NOT_31 ST_NOT_31 = some ST_NOT_32 := by decide

theorem chunk_NOT_32_ok : parseLinesS C_NOT_32 ST_NOT_32 = some ST_NOT_33 := by decide

theorem chunk_NOT_33_ok : parseLinesS C_NOT_33 ST_NOT_33 = some ST_NOT_34 := by decide

theorem chunk_NOT_34_ok : parseLinesS C_NOT_34 ST_NOT_34 = some ST_NOT_35 := by decide

theorem chunk_NOT_35_ok : parseLinesS C_NOT_35 ST_NOT_35 = some ST_NOT_36 := by decide

theorem chunk_NOT_36_ok : parseLinesS C_NOT_36 ST_NOT_36 = some ST_NOT_37 := by decide

theorem chunk_NOT_37_ok : parseLinesS C_NOT_37 ST_NOT_37 = some ST_NOT_38 := by decide

theorem chunk_NOT_38_ok : parseLinesS C_NOT_38 ST_NOT_38 = some ST_NOT_39 := by decide

theorem chunk_NOT_39_ok : parseLinesS C_NOT_39 ST_NOT_39 = some ST_NOT_40 := by decide

theorem parseLinesS_ALL_LINES_NOT_ok : parseLinesS ALL_LINES_NOT ST_NOT_0 = some ST_NOT_40 := by
  unfold ALL_LINES_NOT
  exact (parseLinesS_append_eq chunk_NOT_0_ok (parseLinesS_append_eq chunk_NOT_1_ok (parseLinesS_append_eq chunk_NOT_2_ok (parseLinesS_append_eq chunk_NOT_3_ok (parseLinesS_append_eq chunk_NOT_4_ok (parseLinesS_append_eq chunk_NOT_5_ok (parseLinesS_append_eq chunk_NOT_6_ok (parseLinesS_append_eq chunk_NOT_7_ok (parseLinesS_append_eq chunk_NOT_8_ok (parseLinesS_append_eq chunk_NOT_9_ok (parseLinesS_append_eq chunk_NOT_10_ok (parseLinesS_append_eq chunk_NOT_11_ok (parseLinesS_append_eq chunk_NOT_12_ok (parseLinesS_append_eq chunk_NOT_13_ok (parseLinesS_append_eq chunk_NOT_14_ok (parseLinesS_append_eq chunk_NOT_15_ok (parseLinesS_append_eq chunk_NOT_16_ok (parseLinesS_append_eq chunk_NOT_17_ok (parseLinesS_append_eq chunk_NOT_18_ok (parseLinesS_append_eq chunk_NOT_19_ok (parseLinesS_append_eq chunk_NOT_20_ok (parseLinesS_append_eq chunk_NOT_21_ok (parseLinesS_append_eq chunk_NOT_22_ok (parseLinesS_append_eq chunk_NOT_23_ok (parseLinesS_append_eq chunk_NOT_24_ok (parseLinesS_append_eq chunk_NOT_25_ok (parseLinesS_append_eq chunk_NOT_26_ok (parseLinesS_append_eq chunk_NOT_27_ok (parseLinesS_append_eq chunk_NOT_28_ok (parseLinesS_append_eq chunk_NOT_29_ok (parseLinesS_append_eq chunk_NOT_30_ok (parseLinesS_append_eq chunk_NOT_31_ok (parseLinesS_append_eq chunk_NOT_32_ok (parseLinesS_append_eq chunk_NOT_33_ok (parseLinesS_append_eq chunk_NOT_34_ok (parseLinesS_append_eq chunk_NOT_35_ok (parseLinesS_append_eq chunk_NOT_36_ok (parseLinesS_append_eq chunk_NOT_37_ok (parseLinesS_append_eq chunk_NOT_38_ok chunk_NOT_39_ok)))))))))))))))))))))))))))))))))))))))

theorem parse_mir_store_not_lines_ok : parseMirStoreLines 5000 ALL_LINES_NOT = some NOT_FN := by
  rw [parseMirStoreLines]
  have h0 : parseLinesS ALL_LINES_NOT initFoldN = some ST_NOT_40 := by
    have h := parseLinesS_ALL_LINES_NOT_ok
    rw [ST_NOT_0] at h
    exact h
  rw [h0]
  rfl

/-- Kernel-checked negative gate: a `Call` line from real MIR is rejected by the store-fragment parser (returns `none`). -/
theorem store_parser_rejects_call_line : parseBodyLine (lexLineN [95, 48, 32, 61, 32, 99, 97, 108, 108, 32, 84, 114, 105, 86, 101, 99, 58, 58, 99, 111, 117, 110, 116, 95, 117, 110, 107, 110, 111, 119, 110, 115, 40, 109, 111, 118, 101, 32, 95, 49, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 49, 44, 32, 117, 110, 119, 105, 110, 100, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 93, 59]) = none := by decide


end MirStore
