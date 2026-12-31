import MirStrCore
import MirAllocStrRepl2_Part02

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_REPL_18 : List String := [
  "        StorageDead(_28);",
  "        switchInt(move _23) -> [0: bb14, otherwise: bb13];",
  "    }",
  "",
  "    bb11: {",
  "        StorageDead(_20);",
  "        goto -> bb10;",
  "    }",
  "",
  "    bb12: {",
  "        StorageDead(_20);",
  "        StorageDead(_3);"
]

def EXPECT_CODES_REPL_18 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 50, 51, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 49, 52, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 49, 51, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 49, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 48, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 50, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 41, 59]
]

theorem line_str_REPL_c18_0 : MirFull.lineCodesOfStr "        StorageDead(_28);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 56, 41, 59] := by decide

theorem line_str_REPL_c18_1 : MirFull.lineCodesOfStr "        switchInt(move _23) -> [0: bb14, otherwise: bb13];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 50, 51, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 49, 52, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 49, 51, 93, 59] := by decide

theorem line_str_REPL_c18_2 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c18_3 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c18_4 : MirFull.lineCodesOfStr "    bb11: {" = [32, 32, 32, 32, 98, 98, 49, 49, 58, 32, 123] := by decide

theorem line_str_REPL_c18_5 : MirFull.lineCodesOfStr "        StorageDead(_20);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 48, 41, 59] := by decide

theorem line_str_REPL_c18_6 : MirFull.lineCodesOfStr "        goto -> bb10;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 48, 59] := by decide

theorem line_str_REPL_c18_7 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c18_8 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c18_9 : MirFull.lineCodesOfStr "    bb12: {" = [32, 32, 32, 32, 98, 98, 49, 50, 58, 32, 123] := by decide

theorem line_str_REPL_c18_10 : MirFull.lineCodesOfStr "        StorageDead(_20);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 48, 41, 59] := by decide

theorem line_str_REPL_c18_11 : MirFull.lineCodesOfStr "        StorageDead(_3);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 41, 59] := by decide

theorem chunk_str_map_REPL_18 : (STRS_REPL_18).map MirFull.lineCodesOfStr = EXPECT_CODES_REPL_18 := by
  simp only [STRS_REPL_18, EXPECT_CODES_REPL_18, List.map_cons, List.map_nil, line_str_REPL_c18_0, line_str_REPL_c18_1, line_str_REPL_c18_2, line_str_REPL_c18_3, line_str_REPL_c18_4, line_str_REPL_c18_5, line_str_REPL_c18_6, line_str_REPL_c18_7, line_str_REPL_c18_8, line_str_REPL_c18_9, line_str_REPL_c18_10, line_str_REPL_c18_11]

def STRS_REPL_19 : List String := [
  "        StorageLive(_5);",
  "        StorageLive(_6);",
  "        _7 = const false;",
  "        _6 = move _2;",
  "        _5 = std::option::Option::<Vec<u64>>::Some(move _6);",
  "        StorageDead(_6);",
  "        drop(((*_1).2: std::option::Option<std::vec::Vec<u64>>)) -> [return: bb3, unwind: bb4];",
  "    }",
  "",
  "    bb13: {",
  "        StorageDead(_24);",
  "        StorageDead(_23);"
]

def EXPECT_CODES_REPL_19 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 32, 61, 32, 99, 111, 110, 115, 116, 32, 102, 97, 108, 115, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 54, 32, 61, 32, 109, 111, 118, 101, 32, 95, 50, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 83, 111, 109, 101, 40, 109, 111, 118, 101, 32, 95, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 100, 114, 111, 112, 40, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 51, 44, 32, 117, 110, 119, 105, 110, 100, 58, 32, 98, 98, 52, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 51, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 51, 41, 59]
]

theorem line_str_REPL_c19_0 : MirFull.lineCodesOfStr "        StorageLive(_5);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 41, 59] := by decide

theorem line_str_REPL_c19_1 : MirFull.lineCodesOfStr "        StorageLive(_6);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 54, 41, 59] := by decide

theorem line_str_REPL_c19_2 : MirFull.lineCodesOfStr "        _7 = const false;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 32, 61, 32, 99, 111, 110, 115, 116, 32, 102, 97, 108, 115, 101, 59] := by decide

theorem line_str_REPL_c19_3 : MirFull.lineCodesOfStr "        _6 = move _2;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 54, 32, 61, 32, 109, 111, 118, 101, 32, 95, 50, 59] := by decide

theorem line_str_REPL_c19_4 : MirFull.lineCodesOfStr "        _5 = std::option::Option::<Vec<u64>>::Some(move _6);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 83, 111, 109, 101, 40, 109, 111, 118, 101, 32, 95, 54, 41, 59] := by decide

theorem line_str_REPL_c19_5 : MirFull.lineCodesOfStr "        StorageDead(_6);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 54, 41, 59] := by decide

theorem line_str_REPL_c19_6 : MirFull.lineCodesOfStr "        drop(((*_1).2: std::option::Option<std::vec::Vec<u64>>)) -> [return: bb3, unwind: bb4];" = [32, 32, 32, 32, 32, 32, 32, 32, 100, 114, 111, 112, 40, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 51, 44, 32, 117, 110, 119, 105, 110, 100, 58, 32, 98, 98, 52, 93, 59] := by decide

theorem line_str_REPL_c19_7 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c19_8 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c19_9 : MirFull.lineCodesOfStr "    bb13: {" = [32, 32, 32, 32, 98, 98, 49, 51, 58, 32, 123] := by decide

theorem line_str_REPL_c19_10 : MirFull.lineCodesOfStr "        StorageDead(_24);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 52, 41, 59] := by decide

theorem line_str_REPL_c19_11 : MirFull.lineCodesOfStr "        StorageDead(_23);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 51, 41, 59] := by decide

theorem chunk_str_map_REPL_19 : (STRS_REPL_19).map MirFull.lineCodesOfStr = EXPECT_CODES_REPL_19 := by
  simp only [STRS_REPL_19, EXPECT_CODES_REPL_19, List.map_cons, List.map_nil, line_str_REPL_c19_0, line_str_REPL_c19_1, line_str_REPL_c19_2, line_str_REPL_c19_3, line_str_REPL_c19_4, line_str_REPL_c19_5, line_str_REPL_c19_6, line_str_REPL_c19_7, line_str_REPL_c19_8, line_str_REPL_c19_9, line_str_REPL_c19_10, line_str_REPL_c19_11]

end MirAlloc
