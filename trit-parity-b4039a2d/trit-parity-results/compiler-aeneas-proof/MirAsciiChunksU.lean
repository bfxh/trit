import MirAsciiParser

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 50000

namespace MirFull

def ST_U_0 : FoldState := initFoldN

def ST_U_1 : FoldState := (FoldState.mk 1 [] none [1] true false)

def ST_U_2 : FoldState := (FoldState.mk 9 [] none [1] true false)

def ST_U_3 : FoldState := (FoldState.mk 3 [] none [1] true false)

def ST_U_4 : FoldState := (FoldState.mk 9 [] none [1] true false)

def ST_U_5 : FoldState := (FoldState.mk 7 [] none [1] true false)

def ST_U_6 : FoldState := (FoldState.mk 5 [] none [1] true false)

def ST_U_7 : FoldState := (FoldState.mk 8 [] none [1] true false)

def ST_U_8 : FoldState := (FoldState.mk 8 [] none [1] true false)

def ST_U_9 : FoldState := (FoldState.mk 12 [] none [1] true false)

def ST_U_10 : FoldState := (FoldState.mk 11 [] none [1] true false)

def ST_U_11 : FoldState := (FoldState.mk 10 [] none [1] true false)

def ST_U_12 : FoldState := (FoldState.mk 13 [] none [1] true false)

def ST_U_13 : FoldState := (FoldState.mk 11 [] none [1] true false)

def ST_U_14 : FoldState := (FoldState.mk 3 [] none [1] true false)

def ST_U_15 : FoldState := (FoldState.mk 0 [MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 1 false [] none)) [1] true false)

def ST_U_16 : FoldState := (FoldState.mk 0 [MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩))] none)) [1] true false)

def ST_U_17 : FoldState := (FoldState.mk 0 [MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 3 false [(.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩))] none)) [1] true false)

def ST_U_18 : FoldState := (FoldState.mk 0 [MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 3 false [(.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩))] none)) [1] true false)

def ST_U_19 : FoldState := (FoldState.mk 0 [MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 3 false [(.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩))] none)) [1] true false)

def ST_U_20 : FoldState := (FoldState.mk 0 [MBlock.mk 4 false [] .ret, MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6), MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 5 false [] none)) [1] true false)

def ST_U_21 : FoldState := (FoldState.mk 0 [MBlock.mk 5 false [] (.goto 4), MBlock.mk 4 false [] .ret, MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6), MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] none [1] true false)

def ST_U_22 : FoldState := (FoldState.mk 0 [MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 5), MBlock.mk 5 false [] (.goto 4), MBlock.mk 4 false [] .ret, MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6), MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 7 false [(.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 18 (.constN 0)), (.assign 0 (.constN 0))] none)) [1] true false)

def ST_U_23 : FoldState := (FoldState.mk 0 [MBlock.mk 7 false [(.assign 0 (.constN 0)), (.assign 18 (.constN 0)), (.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 28 (.cast .transmute (.readP ⟨17, []⟩)))] (.call .ctPtrOffset [(.readP ⟨28, []⟩), (.readP ⟨27, []⟩)] 19 11 .uUnreachable), MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 5), MBlock.mk 5 false [] (.goto 4), MBlock.mk 4 false [] .ret, MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6), MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 8 false [(.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 22 (.readP ⟨18, []⟩))] none)) [1] true false)

def ST_U_24 : FoldState := (FoldState.mk 0 [MBlock.mk 8 false [(.assign 22 (.readP ⟨18, []⟩)), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 20 (.cast .transmute (.readP ⟨21, []⟩))), (.assign 32 (.readP ⟨20, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨32, []⟩)] 31 12 .uUnreachable), MBlock.mk 7 false [(.assign 0 (.constN 0)), (.assign 18 (.constN 0)), (.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 28 (.cast .transmute (.readP ⟨17, []⟩)))] (.call .ctPtrOffset [(.readP ⟨28, []⟩), (.readP ⟨27, []⟩)] 19 11 .uUnreachable), MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 5), MBlock.mk 5 false [] (.goto 4), MBlock.mk 4 false [] .ret, MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6), MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 9 false [] none)) [1] true false)

def ST_U_25 : FoldState := (FoldState.mk 0 [MBlock.mk 10 false [] (.goto 8), MBlock.mk 9 false [] (.goto 5), MBlock.mk 8 false [(.assign 22 (.readP ⟨18, []⟩)), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 20 (.cast .transmute (.readP ⟨21, []⟩))), (.assign 32 (.readP ⟨20, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨32, []⟩)] 31 12 .uUnreachable), MBlock.mk 7 false [(.assign 0 (.constN 0)), (.assign 18 (.constN 0)), (.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 28 (.cast .transmute (.readP ⟨17, []⟩)))] (.call .ctPtrOffset [(.readP ⟨28, []⟩), (.readP ⟨27, []⟩)] 19 11 .uUnreachable), MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 5), MBlock.mk 5 false [] (.goto 4), MBlock.mk 4 false [] .ret, MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6), MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 11 false [] none)) [1] true false)

def ST_U_26 : FoldState := (FoldState.mk 0 [MBlock.mk 11 false [] (.goto 8), MBlock.mk 10 false [] (.goto 8), MBlock.mk 9 false [] (.goto 5), MBlock.mk 8 false [(.assign 22 (.readP ⟨18, []⟩)), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 20 (.cast .transmute (.readP ⟨21, []⟩))), (.assign 32 (.readP ⟨20, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨32, []⟩)] 31 12 .uUnreachable), MBlock.mk 7 false [(.assign 0 (.constN 0)), (.assign 18 (.constN 0)), (.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 28 (.cast .transmute (.readP ⟨17, []⟩)))] (.call .ctPtrOffset [(.readP ⟨28, []⟩), (.readP ⟨27, []⟩)] 19 11 .uUnreachable), MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 5), MBlock.mk 5 false [] (.goto 4), MBlock.mk 4 false [] .ret, MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6), MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 12 false [(.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩))), (.assign 30 (.cast .intToInt (.readP ⟨31, []⟩)))] (some (.assertTerm (.notB (.readP ⟨33, [(.field 1)]⟩)) 13 .uContinue)))) [1] true false)

def ST_U_27 : FoldState := (FoldState.mk 0 [MBlock.mk 12 false [(.assign 30 (.cast .intToInt (.readP ⟨31, []⟩))), (.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩)))] (.assertTerm (.notB (.readP ⟨33, [(.field 1)]⟩)) 13 .uContinue), MBlock.mk 11 false [] (.goto 8), MBlock.mk 10 false [] (.goto 8), MBlock.mk 9 false [] (.goto 5), MBlock.mk 8 false [(.assign 22 (.readP ⟨18, []⟩)), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 20 (.cast .transmute (.readP ⟨21, []⟩))), (.assign 32 (.readP ⟨20, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨32, []⟩)] 31 12 .uUnreachable), MBlock.mk 7 false [(.assign 0 (.constN 0)), (.assign 18 (.constN 0)), (.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 28 (.cast .transmute (.readP ⟨17, []⟩)))] (.call .ctPtrOffset [(.readP ⟨28, []⟩), (.readP ⟨27, []⟩)] 19 11 .uUnreachable), MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 5), MBlock.mk 5 false [] (.goto 4), MBlock.mk 4 false [] .ret, MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6), MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] (some (CurBlock.mk 13 false [(.assign 18 (.readP ⟨23, []⟩)), (.assign 23 (.bin .addUnchecked (.readP ⟨18, []⟩) (.constN 1))), (.assign 0 (.readP ⟨33, [(.field 0)]⟩))] none)) [1] true false)

def ST_U_28 : FoldState := (FoldState.mk 0 [MBlock.mk 13 false [(.assign 0 (.readP ⟨33, [(.field 0)]⟩)), (.assign 23 (.bin .addUnchecked (.readP ⟨18, []⟩) (.constN 1))), (.assign 18 (.readP ⟨23, []⟩)), (.assign 25 (.readP ⟨18, []⟩)), (.assign 24 (.bin .eq (.readP ⟨19, []⟩) (.readP ⟨25, []⟩)))] (.switchInt (.readP ⟨24, []⟩) [(0, 10)] 9), MBlock.mk 12 false [(.assign 30 (.cast .intToInt (.readP ⟨31, []⟩))), (.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩)))] (.assertTerm (.notB (.readP ⟨33, [(.field 1)]⟩)) 13 .uContinue), MBlock.mk 11 false [] (.goto 8), MBlock.mk 10 false [] (.goto 8), MBlock.mk 9 false [] (.goto 5), MBlock.mk 8 false [(.assign 22 (.readP ⟨18, []⟩)), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 20 (.cast .transmute (.readP ⟨21, []⟩))), (.assign 32 (.readP ⟨20, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨32, []⟩)] 31 12 .uUnreachable), MBlock.mk 7 false [(.assign 0 (.constN 0)), (.assign 18 (.constN 0)), (.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 28 (.cast .transmute (.readP ⟨17, []⟩)))] (.call .ctPtrOffset [(.readP ⟨28, []⟩), (.readP ⟨27, []⟩)] 19 11 .uUnreachable), MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 5), MBlock.mk 5 false [] (.goto 4), MBlock.mk 4 false [] .ret, MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6), MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4), MBlock.mk 1 false [] .unreachable, MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)] none [1] true true)

def C_U_0 : List (List Nat) := [
  [102, 110, 32, 98, 117, 108, 107, 58, 58, 60, 105, 109, 112, 108, 32, 97, 116, 32, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 57, 51, 58, 49, 58, 32, 57, 51, 58, 49, 50, 62, 58, 58, 99, 111, 117, 110, 116, 95, 117, 110, 107, 110, 111, 119, 110, 115, 40, 95, 49, 58, 32, 38, 84, 114, 105, 86, 101, 99, 41, 32, 45, 62, 32, 117, 115, 105, 122, 101, 32, 123],
  [32, 32, 32, 32, 100, 101, 98, 117, 103, 32, 115, 101, 108, 102, 32, 61, 62, 32, 95, 49, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 48, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 38, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 59],
  [32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 97, 115, 95, 114, 101, 102, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 58, 32, 105, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 52, 58, 32, 38, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 125],
  [32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 38, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 109, 97, 112, 95, 111, 114, 58, 58, 60, 117, 115, 105, 122, 101, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 54, 58, 52, 50, 58, 32, 50, 56, 54, 58, 53, 48, 125, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 53, 58, 32, 38, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 59]
]

def C_U_1 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 84, 114, 105, 86, 101, 99, 58, 58, 99, 111, 117, 110, 116, 95, 117, 110, 107, 110, 111, 119, 110, 115, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 86, 101, 99, 60, 117, 54, 52, 62, 32, 97, 115, 32, 68, 101, 114, 101, 102, 62, 58, 58, 100, 101, 114, 101, 102, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 115, 108, 105, 99, 101, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 54, 58, 32, 42, 99, 111, 110, 115, 116, 32, 91, 117, 54, 52, 93, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 55, 58, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 56, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 56, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 57, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 48, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 58, 58, 112, 116, 114, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 58, 58, 110, 111, 110, 95, 110, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 57, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 56, 62, 59]
]

def C_U_2 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 56, 62, 58, 58, 99, 97, 115, 116, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 56, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_U_3 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 99, 111, 114, 101, 58, 58, 115, 108, 105, 99, 101, 58, 58, 60, 105, 109, 112, 108, 32, 91, 117, 54, 52, 93, 62, 58, 58, 105, 116, 101, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 54, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 58, 58, 60, 39, 95, 44, 32, 117, 54, 52, 62, 58, 58, 110, 101, 119, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 49, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 91, 117, 54, 52, 93, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 50, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 51, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 55, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 49, 48, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 56, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 49, 57, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 119, 105, 116, 104, 111, 117, 116, 95, 112, 114, 111, 118, 101, 110, 97, 110, 99, 101, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 119, 105, 116, 104, 111, 117, 116, 95, 112, 114, 111, 118, 101, 110, 97, 110, 99, 101, 95, 109, 117, 116, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123]
]

def C_U_4 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 54, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 35, 91, 116, 114, 97, 99, 107, 95, 99, 97, 108, 108, 101, 114, 93, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 109, 117, 116, 95, 112, 116, 114, 58, 58, 60, 105, 109, 112, 108, 32, 42, 109, 117, 116, 32, 117, 54, 52, 62, 58, 58, 97, 100, 100, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 48, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 91, 117, 54, 52, 93, 62, 58, 58, 102, 114, 111, 109, 95, 114, 101, 102, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 91, 117, 54, 52, 93, 62, 58, 58, 99, 97, 115, 116, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 52, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 53, 58, 32, 42, 109, 117, 116, 32, 91, 117, 54, 52, 93, 59]
]

def C_U_5 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 91, 117, 54, 52, 93, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 32, 97, 115, 32, 73, 116, 101, 114, 97, 116, 111, 114, 62, 58, 58, 109, 97, 112, 58, 58, 60, 117, 115, 105, 122, 101, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 56, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 105, 116, 101, 114, 58, 58, 77, 97, 112, 58, 58, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 62, 58, 58, 110, 101, 119, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 50, 57, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 115, 116, 100, 58, 58, 105, 116, 101, 114, 58, 58, 77, 97, 112, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 62, 32, 97, 115, 32, 73, 116, 101, 114, 97, 116, 111, 114, 62, 58, 58, 115, 117, 109, 58, 58, 60, 117, 115, 105, 122, 101, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 48, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 117, 115, 105, 122, 101, 32, 97, 115, 32, 83, 117, 109, 62, 58, 58, 115, 117, 109, 58, 58, 60, 115, 116, 100, 58, 58, 105, 116, 101, 114, 58, 58, 77, 97, 112, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 62, 62, 41, 32, 123]
]

def C_U_6 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 115, 116, 100, 58, 58, 105, 116, 101, 114, 58, 58, 77, 97, 112, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 62, 32, 97, 115, 32, 73, 116, 101, 114, 97, 116, 111, 114, 62, 58, 58, 102, 111, 108, 100, 58, 58, 60, 117, 115, 105, 122, 101, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 60, 117, 115, 105, 122, 101, 32, 97, 115, 32, 83, 117, 109, 62, 58, 58, 115, 117, 109, 60, 115, 116, 100, 58, 58, 105, 116, 101, 114, 58, 58, 77, 97, 112, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 62, 62, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 125, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 105, 116, 101, 114, 58, 58, 97, 100, 97, 112, 116, 101, 114, 115, 58, 58, 109, 97, 112, 58, 58, 109, 97, 112, 95, 102, 111, 108, 100, 58, 58, 60, 38, 117, 54, 52, 44, 32, 117, 115, 105, 122, 101, 44, 32, 117, 115, 105, 122, 101, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 60, 117, 115, 105, 122, 101, 32, 97, 115, 32, 83, 117, 109, 62, 58, 58, 115, 117, 109, 60, 115, 116, 100, 58, 58, 105, 116, 101, 114, 58, 58, 77, 97, 112, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 62, 62, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 125, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 32, 97, 115, 32, 73, 116, 101, 114, 97, 116, 111, 114, 62, 58, 58, 102, 111, 108, 100, 58, 58, 60, 117, 115, 105, 122, 101, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 105, 116, 101, 114, 58, 58, 97, 100, 97, 112, 116, 101, 114, 115, 58, 58, 109, 97, 112, 58, 58, 109, 97, 112, 95, 102, 111, 108, 100, 60, 38, 117, 54, 52, 44, 32, 117, 115, 105, 122, 101, 44, 32, 117, 115, 105, 122, 101, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 60, 117, 115, 105, 122, 101, 32, 97, 115, 32, 83, 117, 109, 62, 58, 58, 115, 117, 109, 60, 115, 116, 100, 58, 58, 105, 116, 101, 114, 58, 58, 77, 97, 112, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 62, 62, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 125, 62, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 125, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 54, 58, 32, 98, 111, 111, 108, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 50, 48, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 49, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 50, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 51, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 52, 58, 32, 98, 111, 111, 108, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 53, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 52, 32, 123]
]

def C_U_7 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 49, 55, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 53, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 54, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 32, 97, 115, 32, 80, 97, 114, 116, 105, 97, 108, 69, 113, 62, 58, 58, 101, 113, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 54, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 54, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_U_8 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 99, 111, 110, 115, 116, 95, 112, 116, 114, 58, 58, 60, 105, 109, 112, 108, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 62, 58, 58, 97, 100, 100, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 99, 111, 110, 115, 116, 95, 112, 116, 114, 58, 58, 60, 105, 109, 112, 108, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 62, 58, 58, 99, 97, 115, 116, 58, 58, 60, 40, 41, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 55, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 49, 56, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 56, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 51, 57, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 57, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 100, 100, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 57, 58, 32, 42, 109, 117, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 48, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123]
]

def C_U_9 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 35, 91, 116, 114, 97, 99, 107, 95, 99, 97, 108, 108, 101, 114, 93, 32, 99, 111, 114, 101, 58, 58, 110, 117, 109, 58, 58, 60, 105, 109, 112, 108, 32, 117, 115, 105, 122, 101, 62, 58, 58, 117, 110, 99, 104, 101, 99, 107, 101, 100, 95, 97, 100, 100, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 117, 98, 95, 99, 104, 101, 99, 107, 115, 58, 58, 99, 104, 101, 99, 107, 95, 108, 97, 110, 103, 117, 97, 103, 101, 95, 117, 98, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 117, 98, 95, 99, 104, 101, 99, 107, 115, 58, 58, 99, 104, 101, 99, 107, 95, 108, 97, 110, 103, 117, 97, 103, 101, 95, 117, 98, 58, 58, 114, 117, 110, 116, 105, 109, 101, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 53, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 105, 116, 101, 114, 58, 58, 97, 100, 97, 112, 116, 101, 114, 115, 58, 58, 109, 97, 112, 58, 58, 109, 97, 112, 95, 102, 111, 108, 100, 58, 58, 60, 38, 117, 54, 52, 44, 32, 117, 115, 105, 122, 101, 44, 32, 117, 115, 105, 122, 101, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 60, 117, 115, 105, 122, 101, 32, 97, 115, 32, 83, 117, 109, 62, 58, 58, 115, 117, 109, 60, 115, 116, 100, 58, 58, 105, 116, 101, 114, 58, 58, 77, 97, 112, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 62, 62, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 125, 62, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 48, 58, 32, 117, 115, 105, 122, 101, 59]
]

def C_U_10 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 54, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 84, 114, 105, 86, 101, 99, 58, 58, 99, 111, 117, 110, 116, 95, 117, 110, 107, 110, 111, 119, 110, 115, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 49, 58, 32, 117, 51, 50, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 50, 58, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 99, 111, 114, 101, 58, 58, 110, 117, 109, 58, 58, 60, 105, 109, 112, 108, 32, 117, 54, 52, 62, 58, 58, 99, 111, 117, 110, 116, 95, 111, 110, 101, 115, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 54, 56, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 60, 117, 115, 105, 122, 101, 32, 97, 115, 32, 83, 117, 109, 62, 58, 58, 115, 117, 109, 58, 58, 60, 115, 116, 100, 58, 58, 105, 116, 101, 114, 58, 58, 77, 97, 112, 60, 115, 116, 100, 58, 58, 115, 108, 105, 99, 101, 58, 58, 73, 116, 101, 114, 60, 39, 95, 44, 32, 117, 54, 52, 62, 44, 32, 123, 99, 108, 111, 115, 117, 114, 101, 64, 99, 114, 97, 116, 101, 115, 47, 116, 114, 105, 116, 45, 111, 114, 105, 103, 47, 115, 114, 99, 47, 98, 117, 108, 107, 46, 114, 115, 58, 50, 56, 55, 58, 51, 49, 58, 32, 50, 56, 55, 58, 51, 52, 125, 62, 62, 58, 58, 123, 99, 108, 111, 115, 117, 114, 101, 35, 48, 125, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 51, 51, 58, 32, 40, 117, 115, 105, 122, 101, 44, 32, 98, 111, 111, 108, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 48, 32, 123]
]

def C_U_11 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 95, 49, 57, 58, 32, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 49, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 50, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 48, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 111, 102, 102, 115, 101, 116, 95, 102, 114, 111, 109, 95, 117, 110, 115, 105, 103, 110, 101, 100, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 55, 58, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 49, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 50, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 54, 52, 62, 58, 58, 97, 115, 95, 112, 116, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 51, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 35, 91, 116, 114, 97, 99, 107, 95, 99, 97, 108, 108, 101, 114, 93, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 109, 117, 116, 95, 112, 116, 114, 58, 58, 60, 105, 109, 112, 108, 32, 42, 109, 117, 116, 32, 117, 54, 52, 62, 58, 58, 111, 102, 102, 115, 101, 116, 95, 102, 114, 111, 109, 95, 117, 110, 115, 105, 103, 110, 101, 100, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 108, 101, 116, 32, 109, 117, 116, 32, 95, 50, 56, 58, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 59]
]

def C_U_12 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 52, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 35, 91, 116, 114, 97, 99, 107, 95, 99, 97, 108, 108, 101, 114, 93, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 99, 111, 110, 115, 116, 95, 112, 116, 114, 58, 58, 60, 105, 109, 112, 108, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 62, 58, 58, 111, 102, 102, 115, 101, 116, 95, 102, 114, 111, 109, 95, 117, 110, 115, 105, 103, 110, 101, 100, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 53, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 54, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 117, 98, 95, 99, 104, 101, 99, 107, 115, 58, 58, 99, 104, 101, 99, 107, 95, 108, 97, 110, 103, 117, 97, 103, 101, 95, 117, 98, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 55, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 117, 98, 95, 99, 104, 101, 99, 107, 115, 58, 58, 99, 104, 101, 99, 107, 95, 108, 97, 110, 103, 117, 97, 103, 101, 95, 117, 98, 58, 58, 114, 117, 110, 116, 105, 109, 101, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 53, 56, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 109, 101, 109, 58, 58, 115, 105, 122, 101, 95, 111, 102, 58, 58, 60, 117, 54, 52, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_U_13 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 56, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 99, 111, 110, 115, 116, 95, 112, 116, 114, 58, 58, 60, 105, 109, 112, 108, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 62, 58, 58, 97, 100, 100, 114, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 115, 99, 111, 112, 101, 32, 52, 57, 32, 40, 105, 110, 108, 105, 110, 101, 100, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 99, 111, 110, 115, 116, 95, 112, 116, 114, 58, 58, 60, 105, 109, 112, 108, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 62, 58, 58, 99, 97, 115, 116, 58, 58, 60, 40, 41, 62, 41, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125]
]

def C_U_14 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 32, 32, 32, 32, 125],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 48, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 51, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 50, 44, 32, 49, 58, 32, 98, 98, 51, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 49, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 58, 32, 123]
]

def C_U_15 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 50, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 48, 32, 61, 32, 99, 111, 110, 115, 116, 32, 48, 95, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 52, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 32, 61, 32, 38, 40, 40, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 59]
]

def C_U_16 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 38, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 83, 111, 109, 101, 40, 99, 111, 112, 121, 32, 95, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 95, 50, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 38, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 41, 59]
]

def C_U_17 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 40, 40, 42, 95, 53, 41, 46, 48, 58, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 60, 117, 54, 52, 62, 41, 46, 48, 58, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 56, 62, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 32, 61, 32, 99, 111, 112, 121, 32, 95, 57, 32, 97, 115, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 56, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 42, 95, 53, 41, 46, 49, 58, 32, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 54, 32, 61, 32, 42, 99, 111, 110, 115, 116, 32, 91, 117, 54, 52, 93, 32, 102, 114, 111, 109, 32, 40, 99, 111, 112, 121, 32, 95, 55, 44, 32, 99, 111, 112, 121, 32, 95, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 49, 32, 61, 32, 99, 111, 112, 121, 32, 95, 54, 32, 97, 115, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 91, 117, 54, 52, 93, 62, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 53, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 49, 32, 97, 115, 32, 42, 109, 117, 116, 32, 91, 117, 54, 52, 93, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59]
]

def C_U_18 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 52, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 53, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 80, 116, 114, 84, 111, 80, 116, 114, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 48, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 52, 32, 97, 115, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 51, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 48, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 50, 32, 61, 32, 79, 102, 102, 115, 101, 116, 40, 99, 111, 112, 121, 32, 95, 49, 51, 44, 32, 99, 111, 112, 121, 32, 95, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 55, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 50, 32, 97, 115, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 54, 41, 59]
]

def C_U_19 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 54, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 55, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 54, 32, 61, 32, 69, 113, 40, 99, 111, 112, 121, 32, 95, 49, 51, 44, 32, 99, 111, 112, 121, 32, 95, 50, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 49, 54, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 55, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 54, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 52, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 114, 101, 116, 117, 114, 110, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 53, 58, 32, 123]
]

def C_U_20 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 52, 59],
  [32, 32, 32, 32, 125],
  []
]

def C_U_21 : List (List Nat) := [
  [32, 32, 32, 32, 98, 98, 54, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 48, 32, 61, 32, 99, 111, 110, 115, 116, 32, 48, 95, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 55, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 48, 32, 61, 32, 99, 111, 110, 115, 116, 32, 48, 95, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 56, 32, 61, 32, 99, 111, 110, 115, 116, 32, 48, 95, 117, 115, 105, 122, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 55, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 48, 32, 97, 115, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59]
]

def C_U_22 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 56, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 55, 32, 97, 115, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 57, 32, 61, 32, 112, 116, 114, 95, 111, 102, 102, 115, 101, 116, 95, 102, 114, 111, 109, 95, 117, 110, 115, 105, 103, 110, 101, 100, 58, 58, 60, 117, 54, 52, 62, 40, 109, 111, 118, 101, 32, 95, 50, 56, 44, 32, 109, 111, 118, 101, 32, 95, 50, 55, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 49, 49, 44, 32, 117, 110, 119, 105, 110, 100, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 56, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 50, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 56, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 57, 32, 61, 32, 79, 102, 102, 115, 101, 116, 40, 99, 111, 112, 121, 32, 95, 49, 51, 44, 32, 99, 111, 112, 121, 32, 95, 50, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 49, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 57, 32, 97, 115, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59]
]

def C_U_23 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 48, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 49, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 50, 32, 61, 32, 99, 111, 112, 121, 32, 40, 42, 95, 50, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 49, 32, 61, 32, 99, 116, 112, 111, 112, 58, 58, 60, 117, 54, 52, 62, 40, 109, 111, 118, 101, 32, 95, 51, 50, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 49, 50, 44, 32, 117, 110, 119, 105, 110, 100, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 57, 58, 32, 123]
]

def C_U_24 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 48, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 56, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 49, 58, 32, 123]
]

def C_U_25 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 56, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 50, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 48, 32, 61, 32, 109, 111, 118, 101, 32, 95, 51, 49, 32, 97, 115, 32, 117, 115, 105, 122, 101, 32, 40, 73, 110, 116, 84, 111, 73, 110, 116, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 51, 32, 61, 32, 65, 100, 100, 87, 105, 116, 104, 79, 118, 101, 114, 102, 108, 111, 119, 40, 99, 111, 112, 121, 32, 95, 48, 44, 32, 99, 111, 112, 121, 32, 95, 51, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 97, 115, 115, 101, 114, 116, 40, 33, 109, 111, 118, 101, 32, 40, 95, 51, 51, 46, 49, 58, 32, 98, 111, 111, 108, 41, 44, 32, 34, 97, 116, 116, 101, 109, 112, 116, 32, 116, 111, 32, 99, 111, 109, 112, 117, 116, 101, 32, 96, 123, 125, 32, 43, 32, 123, 125, 96, 44, 32, 119, 104, 105, 99, 104, 32, 119, 111, 117, 108, 100, 32, 111, 118, 101, 114, 102, 108, 111, 119, 34, 44, 32, 99, 111, 112, 121, 32, 95, 48, 44, 32, 99, 111, 112, 121, 32, 95, 51, 48, 41, 32, 45, 62, 32, 91, 115, 117, 99, 99, 101, 115, 115, 58, 32, 98, 98, 49, 51, 44, 32, 117, 110, 119, 105, 110, 100, 32, 99, 111, 110, 116, 105, 110, 117, 101, 93, 59]
]

def C_U_26 : List (List Nat) := [
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 51, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 48, 32, 61, 32, 109, 111, 118, 101, 32, 40, 95, 51, 51, 46, 48, 58, 32, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 51, 32, 61, 32, 65, 100, 100, 85, 110, 99, 104, 101, 99, 107, 101, 100, 40, 99, 111, 112, 121, 32, 95, 49, 56, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 56, 32, 61, 32, 109, 111, 118, 101, 32, 95, 50, 51, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 53, 41, 59]
]

def C_U_27 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 53, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 56, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 52, 32, 61, 32, 69, 113, 40, 99, 111, 112, 121, 32, 95, 49, 57, 44, 32, 109, 111, 118, 101, 32, 95, 50, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 50, 52, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 49, 48, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 57, 93, 59],
  [32, 32, 32, 32, 125],
  [125],
  []
]

def ALL_LINES_U : List (List Nat) := C_U_0 ++ (C_U_1 ++ (C_U_2 ++ (C_U_3 ++ (C_U_4 ++ (C_U_5 ++ (C_U_6 ++ (C_U_7 ++ (C_U_8 ++ (C_U_9 ++ (C_U_10 ++ (C_U_11 ++ (C_U_12 ++ (C_U_13 ++ (C_U_14 ++ (C_U_15 ++ (C_U_16 ++ (C_U_17 ++ (C_U_18 ++ (C_U_19 ++ (C_U_20 ++ (C_U_21 ++ (C_U_22 ++ (C_U_23 ++ (C_U_24 ++ (C_U_25 ++ (C_U_26 ++ (C_U_27)))))))))))))))))))))))))))

theorem chunk_U_0_ok : parseLinesC C_U_0 ST_U_0 = some ST_U_1 := by decide

theorem chunk_U_1_ok : parseLinesC C_U_1 ST_U_1 = some ST_U_2 := by decide

theorem chunk_U_2_ok : parseLinesC C_U_2 ST_U_2 = some ST_U_3 := by decide

theorem chunk_U_3_ok : parseLinesC C_U_3 ST_U_3 = some ST_U_4 := by decide

theorem chunk_U_4_ok : parseLinesC C_U_4 ST_U_4 = some ST_U_5 := by decide

theorem chunk_U_5_ok : parseLinesC C_U_5 ST_U_5 = some ST_U_6 := by decide

theorem chunk_U_6_ok : parseLinesC C_U_6 ST_U_6 = some ST_U_7 := by decide

theorem chunk_U_7_ok : parseLinesC C_U_7 ST_U_7 = some ST_U_8 := by decide

theorem chunk_U_8_ok : parseLinesC C_U_8 ST_U_8 = some ST_U_9 := by decide

theorem chunk_U_9_ok : parseLinesC C_U_9 ST_U_9 = some ST_U_10 := by decide

theorem chunk_U_10_ok : parseLinesC C_U_10 ST_U_10 = some ST_U_11 := by decide

theorem chunk_U_11_ok : parseLinesC C_U_11 ST_U_11 = some ST_U_12 := by decide

theorem chunk_U_12_ok : parseLinesC C_U_12 ST_U_12 = some ST_U_13 := by decide

theorem chunk_U_13_ok : parseLinesC C_U_13 ST_U_13 = some ST_U_14 := by decide

theorem chunk_U_14_ok : parseLinesC C_U_14 ST_U_14 = some ST_U_15 := by decide

theorem chunk_U_15_ok : parseLinesC C_U_15 ST_U_15 = some ST_U_16 := by decide

theorem chunk_U_16_ok : parseLinesC C_U_16 ST_U_16 = some ST_U_17 := by decide

theorem chunk_U_17_ok : parseLinesC C_U_17 ST_U_17 = some ST_U_18 := by decide

theorem chunk_U_18_ok : parseLinesC C_U_18 ST_U_18 = some ST_U_19 := by decide

theorem chunk_U_19_ok : parseLinesC C_U_19 ST_U_19 = some ST_U_20 := by decide

theorem chunk_U_20_ok : parseLinesC C_U_20 ST_U_20 = some ST_U_21 := by decide

theorem chunk_U_21_ok : parseLinesC C_U_21 ST_U_21 = some ST_U_22 := by decide

theorem chunk_U_22_ok : parseLinesC C_U_22 ST_U_22 = some ST_U_23 := by decide

theorem chunk_U_23_ok : parseLinesC C_U_23 ST_U_23 = some ST_U_24 := by decide

theorem chunk_U_24_ok : parseLinesC C_U_24 ST_U_24 = some ST_U_25 := by decide

theorem chunk_U_25_ok : parseLinesC C_U_25 ST_U_25 = some ST_U_26 := by decide

theorem chunk_U_26_ok : parseLinesC C_U_26 ST_U_26 = some ST_U_27 := by decide

theorem chunk_U_27_ok : parseLinesC C_U_27 ST_U_27 = some ST_U_28 := by decide

theorem parseLinesC_ALL_LINES_U_ok : parseLinesC ALL_LINES_U ST_U_0 = some ST_U_28 := by
  exact (parseLinesC_append_eq chunk_U_0_ok (parseLinesC_append_eq chunk_U_1_ok (parseLinesC_append_eq chunk_U_2_ok (parseLinesC_append_eq chunk_U_3_ok (parseLinesC_append_eq chunk_U_4_ok (parseLinesC_append_eq chunk_U_5_ok (parseLinesC_append_eq chunk_U_6_ok (parseLinesC_append_eq chunk_U_7_ok (parseLinesC_append_eq chunk_U_8_ok (parseLinesC_append_eq chunk_U_9_ok (parseLinesC_append_eq chunk_U_10_ok (parseLinesC_append_eq chunk_U_11_ok (parseLinesC_append_eq chunk_U_12_ok (parseLinesC_append_eq chunk_U_13_ok (parseLinesC_append_eq chunk_U_14_ok (parseLinesC_append_eq chunk_U_15_ok (parseLinesC_append_eq chunk_U_16_ok (parseLinesC_append_eq chunk_U_17_ok (parseLinesC_append_eq chunk_U_18_ok (parseLinesC_append_eq chunk_U_19_ok (parseLinesC_append_eq chunk_U_20_ok (parseLinesC_append_eq chunk_U_21_ok (parseLinesC_append_eq chunk_U_22_ok (parseLinesC_append_eq chunk_U_23_ok (parseLinesC_append_eq chunk_U_24_ok (parseLinesC_append_eq chunk_U_25_ok (parseLinesC_append_eq chunk_U_26_ok chunk_U_27_ok)))))))))))))))))))))))))))

theorem parse_mir_lines_u_ok : parseMirLinesC 1000 ALL_LINES_U = some FU := by
  rw [parseMirLinesC]
  have h0 : parseLinesC ALL_LINES_U initFoldN = some ST_U_28 := by
    have h := parseLinesC_ALL_LINES_U_ok
    rw [ST_U_0] at h
    exact h
  rw [h0]
  rfl

end MirFull
