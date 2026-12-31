import MirStrCore
import MirAllocStrRepl2_Part01

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_REPL_14 : List String := [
  "        goto -> bb9;",
  "    }",
  "",
  "    bb3: {",
  "        ((*_1).2: std::option::Option<std::vec::Vec<u64>>) = move _5;",
  "        StorageDead(_5);",
  "        _0 = const ();",
  "        goto -> bb5;",
  "    }",
  "",
  "    bb4 (cleanup): {",
  "        ((*_1).2: std::option::Option<std::vec::Vec<u64>>) = move _5;"
]

def EXPECT_CODES_REPL_14 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 57, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 32, 61, 32, 109, 111, 118, 101, 32, 95, 53, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 48, 32, 61, 32, 99, 111, 110, 115, 116, 32, 40, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 52, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 32, 61, 32, 109, 111, 118, 101, 32, 95, 53, 59]
]

theorem line_str_REPL_c14_0 : MirFull.lineCodesOfStr "        goto -> bb9;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 57, 59] := by decide

theorem line_str_REPL_c14_1 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c14_2 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c14_3 : MirFull.lineCodesOfStr "    bb3: {" = [32, 32, 32, 32, 98, 98, 51, 58, 32, 123] := by decide

theorem line_str_REPL_c14_4 : MirFull.lineCodesOfStr "        ((*_1).2: std::option::Option<std::vec::Vec<u64>>) = move _5;" = [32, 32, 32, 32, 32, 32, 32, 32, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 32, 61, 32, 109, 111, 118, 101, 32, 95, 53, 59] := by decide

theorem line_str_REPL_c14_5 : MirFull.lineCodesOfStr "        StorageDead(_5);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 41, 59] := by decide

theorem line_str_REPL_c14_6 : MirFull.lineCodesOfStr "        _0 = const ();" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 48, 32, 61, 32, 99, 111, 110, 115, 116, 32, 40, 41, 59] := by decide

theorem line_str_REPL_c14_7 : MirFull.lineCodesOfStr "        goto -> bb5;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 59] := by decide

theorem line_str_REPL_c14_8 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c14_9 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c14_10 : MirFull.lineCodesOfStr "    bb4 (cleanup): {" = [32, 32, 32, 32, 98, 98, 52, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123] := by decide

theorem line_str_REPL_c14_11 : MirFull.lineCodesOfStr "        ((*_1).2: std::option::Option<std::vec::Vec<u64>>) = move _5;" = [32, 32, 32, 32, 32, 32, 32, 32, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 32, 61, 32, 109, 111, 118, 101, 32, 95, 53, 59] := by decide

theorem chunk_str_map_REPL_14 : (STRS_REPL_14).map MirFull.lineCodesOfStr = EXPECT_CODES_REPL_14 := by
  simp only [STRS_REPL_14, EXPECT_CODES_REPL_14, List.map_cons, List.map_nil, line_str_REPL_c14_0, line_str_REPL_c14_1, line_str_REPL_c14_2, line_str_REPL_c14_3, line_str_REPL_c14_4, line_str_REPL_c14_5, line_str_REPL_c14_6, line_str_REPL_c14_7, line_str_REPL_c14_8, line_str_REPL_c14_9, line_str_REPL_c14_10, line_str_REPL_c14_11]

def STRS_REPL_15 : List String := [
  "        goto -> bb9;",
  "    }",
  "",
  "    bb5: {",
  "        return;",
  "    }",
  "",
  "    bb6 (cleanup): {",
  "        resume;",
  "    }",
  "",
  "    bb7: {"
]

def EXPECT_CODES_REPL_15 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 57, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 53, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 114, 101, 116, 117, 114, 110, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 54, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 114, 101, 115, 117, 109, 101, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 55, 58, 32, 123]
]

theorem line_str_REPL_c15_0 : MirFull.lineCodesOfStr "        goto -> bb9;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 57, 59] := by decide

theorem line_str_REPL_c15_1 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c15_2 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c15_3 : MirFull.lineCodesOfStr "    bb5: {" = [32, 32, 32, 32, 98, 98, 53, 58, 32, 123] := by decide

theorem line_str_REPL_c15_4 : MirFull.lineCodesOfStr "        return;" = [32, 32, 32, 32, 32, 32, 32, 32, 114, 101, 116, 117, 114, 110, 59] := by decide

theorem line_str_REPL_c15_5 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c15_6 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c15_7 : MirFull.lineCodesOfStr "    bb6 (cleanup): {" = [32, 32, 32, 32, 98, 98, 54, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123] := by decide

theorem line_str_REPL_c15_8 : MirFull.lineCodesOfStr "        resume;" = [32, 32, 32, 32, 32, 32, 32, 32, 114, 101, 115, 117, 109, 101, 59] := by decide

theorem line_str_REPL_c15_9 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c15_10 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c15_11 : MirFull.lineCodesOfStr "    bb7: {" = [32, 32, 32, 32, 98, 98, 55, 58, 32, 123] := by decide

theorem chunk_str_map_REPL_15 : (STRS_REPL_15).map MirFull.lineCodesOfStr = EXPECT_CODES_REPL_15 := by
  simp only [STRS_REPL_15, EXPECT_CODES_REPL_15, List.map_cons, List.map_nil, line_str_REPL_c15_0, line_str_REPL_c15_1, line_str_REPL_c15_2, line_str_REPL_c15_3, line_str_REPL_c15_4, line_str_REPL_c15_5, line_str_REPL_c15_6, line_str_REPL_c15_7, line_str_REPL_c15_8, line_str_REPL_c15_9, line_str_REPL_c15_10, line_str_REPL_c15_11]

def STRS_REPL_16 : List String := [
  "        drop(_2) -> [return: bb5, unwind continue];",
  "    }",
  "",
  "    bb8 (cleanup): {",
  "        drop(_2) -> [return: bb6, unwind terminate(cleanup)];",
  "    }",
  "",
  "    bb9 (cleanup): {",
  "        switchInt(copy _7) -> [0: bb6, otherwise: bb8];",
  "    }",
  "",
  "    bb10: {"
]

def EXPECT_CODES_REPL_16 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 100, 114, 111, 112, 40, 95, 50, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 53, 44, 32, 117, 110, 119, 105, 110, 100, 32, 99, 111, 110, 116, 105, 110, 117, 101, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 56, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 100, 114, 111, 112, 40, 95, 50, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 54, 44, 32, 117, 110, 119, 105, 110, 100, 32, 116, 101, 114, 109, 105, 110, 97, 116, 101, 40, 99, 108, 101, 97, 110, 117, 112, 41, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 57, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 99, 111, 112, 121, 32, 95, 55, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 54, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 56, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 48, 58, 32, 123]
]

theorem line_str_REPL_c16_0 : MirFull.lineCodesOfStr "        drop(_2) -> [return: bb5, unwind continue];" = [32, 32, 32, 32, 32, 32, 32, 32, 100, 114, 111, 112, 40, 95, 50, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 53, 44, 32, 117, 110, 119, 105, 110, 100, 32, 99, 111, 110, 116, 105, 110, 117, 101, 93, 59] := by decide

theorem line_str_REPL_c16_1 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c16_2 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c16_3 : MirFull.lineCodesOfStr "    bb8 (cleanup): {" = [32, 32, 32, 32, 98, 98, 56, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123] := by decide

theorem line_str_REPL_c16_4 : MirFull.lineCodesOfStr "        drop(_2) -> [return: bb6, unwind terminate(cleanup)];" = [32, 32, 32, 32, 32, 32, 32, 32, 100, 114, 111, 112, 40, 95, 50, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 54, 44, 32, 117, 110, 119, 105, 110, 100, 32, 116, 101, 114, 109, 105, 110, 97, 116, 101, 40, 99, 108, 101, 97, 110, 117, 112, 41, 93, 59] := by decide

theorem line_str_REPL_c16_5 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c16_6 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c16_7 : MirFull.lineCodesOfStr "    bb9 (cleanup): {" = [32, 32, 32, 32, 98, 98, 57, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123] := by decide

theorem line_str_REPL_c16_8 : MirFull.lineCodesOfStr "        switchInt(copy _7) -> [0: bb6, otherwise: bb8];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 99, 111, 112, 121, 32, 95, 55, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 54, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 56, 93, 59] := by decide

theorem line_str_REPL_c16_9 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_REPL_c16_10 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_REPL_c16_11 : MirFull.lineCodesOfStr "    bb10: {" = [32, 32, 32, 32, 98, 98, 49, 48, 58, 32, 123] := by decide

theorem chunk_str_map_REPL_16 : (STRS_REPL_16).map MirFull.lineCodesOfStr = EXPECT_CODES_REPL_16 := by
  simp only [STRS_REPL_16, EXPECT_CODES_REPL_16, List.map_cons, List.map_nil, line_str_REPL_c16_0, line_str_REPL_c16_1, line_str_REPL_c16_2, line_str_REPL_c16_3, line_str_REPL_c16_4, line_str_REPL_c16_5, line_str_REPL_c16_6, line_str_REPL_c16_7, line_str_REPL_c16_8, line_str_REPL_c16_9, line_str_REPL_c16_10, line_str_REPL_c16_11]

def STRS_REPL_17 : List String := [
  "        StorageLive(_27);",
  "        StorageLive(_21);",
  "        _21 = copy (_3.0: std::ptr::NonNull<u64>);",
  "        StorageLive(_22);",
  "        _22 = copy (_3.1: *const u64);",
  "        StorageLive(_23);",
  "        StorageLive(_24);",
  "        _24 = copy _22 as std::ptr::NonNull<u64> (Transmute);",
  "        _27 = copy _21 as *mut u64 (Transmute);",
  "        StorageLive(_28);",
  "        _28 = copy _24 as *mut u64 (Transmute);",
  "        _23 = Eq(copy _27, copy _28);"
]

def EXPECT_CODES_REPL_17 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 49, 32, 61, 32, 99, 111, 112, 121, 32, 40, 95, 51, 46, 48, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 50, 32, 61, 32, 99, 111, 112, 121, 32, 40, 95, 51, 46, 49, 58, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 52, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 50, 32, 97, 115, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 55, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 49, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 56, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 52, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 51, 32, 61, 32, 69, 113, 40, 99, 111, 112, 121, 32, 95, 50, 55, 44, 32, 99, 111, 112, 121, 32, 95, 50, 56, 41, 59]
]

theorem line_str_REPL_c17_0 : MirFull.lineCodesOfStr "        StorageLive(_27);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 55, 41, 59] := by decide

theorem line_str_REPL_c17_1 : MirFull.lineCodesOfStr "        StorageLive(_21);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 49, 41, 59] := by decide

theorem line_str_REPL_c17_2 : MirFull.lineCodesOfStr "        _21 = copy (_3.0: std::ptr::NonNull<u64>);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 49, 32, 61, 32, 99, 111, 112, 121, 32, 40, 95, 51, 46, 48, 58, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 41, 59] := by decide

theorem line_str_REPL_c17_3 : MirFull.lineCodesOfStr "        StorageLive(_22);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 50, 41, 59] := by decide

theorem line_str_REPL_c17_4 : MirFull.lineCodesOfStr "        _22 = copy (_3.1: *const u64);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 50, 32, 61, 32, 99, 111, 112, 121, 32, 40, 95, 51, 46, 49, 58, 32, 42, 99, 111, 110, 115, 116, 32, 117, 54, 52, 41, 59] := by decide

theorem line_str_REPL_c17_5 : MirFull.lineCodesOfStr "        StorageLive(_23);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 51, 41, 59] := by decide

theorem line_str_REPL_c17_6 : MirFull.lineCodesOfStr "        StorageLive(_24);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 52, 41, 59] := by decide

theorem line_str_REPL_c17_7 : MirFull.lineCodesOfStr "        _24 = copy _22 as std::ptr::NonNull<u64> (Transmute);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 52, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 50, 32, 97, 115, 32, 115, 116, 100, 58, 58, 112, 116, 114, 58, 58, 78, 111, 110, 78, 117, 108, 108, 60, 117, 54, 52, 62, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59] := by decide

theorem line_str_REPL_c17_8 : MirFull.lineCodesOfStr "        _27 = copy _21 as *mut u64 (Transmute);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 55, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 49, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59] := by decide

theorem line_str_REPL_c17_9 : MirFull.lineCodesOfStr "        StorageLive(_28);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 56, 41, 59] := by decide

theorem line_str_REPL_c17_10 : MirFull.lineCodesOfStr "        _28 = copy _24 as *mut u64 (Transmute);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 56, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 52, 32, 97, 115, 32, 42, 109, 117, 116, 32, 117, 54, 52, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59] := by decide

theorem line_str_REPL_c17_11 : MirFull.lineCodesOfStr "        _23 = Eq(copy _27, copy _28);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 51, 32, 61, 32, 69, 113, 40, 99, 111, 112, 121, 32, 95, 50, 55, 44, 32, 99, 111, 112, 121, 32, 95, 50, 56, 41, 59] := by decide

theorem chunk_str_map_REPL_17 : (STRS_REPL_17).map MirFull.lineCodesOfStr = EXPECT_CODES_REPL_17 := by
  simp only [STRS_REPL_17, EXPECT_CODES_REPL_17, List.map_cons, List.map_nil, line_str_REPL_c17_0, line_str_REPL_c17_1, line_str_REPL_c17_2, line_str_REPL_c17_3, line_str_REPL_c17_4, line_str_REPL_c17_5, line_str_REPL_c17_6, line_str_REPL_c17_7, line_str_REPL_c17_8, line_str_REPL_c17_9, line_str_REPL_c17_10, line_str_REPL_c17_11]

end MirAlloc
