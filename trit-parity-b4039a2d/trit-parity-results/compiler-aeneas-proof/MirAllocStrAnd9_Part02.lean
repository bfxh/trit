import MirStrCore
import MirAllocStrAnd9_Part01

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_AND_84 : List String := [
  "        StorageDead(_19);",
  "        StorageDead(_17);",
  "        StorageDead(_16);",
  "        StorageDead(_15);",
  "        goto -> bb7;",
  "    }",
  "",
  "    bb13: {",
  "        StorageLive(_54);",
  "        _54 = std::option::Option::<Vec<u64>>::None;",
  "        drop(((*_1).2: std::option::Option<std::vec::Vec<u64>>)) -> [return: bb16, unwind: bb17];",
  "    }"
]

def EXPECT_CODES_AND_84 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 55, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 51, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 52, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 78, 111, 110, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 100, 114, 111, 112, 40, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 49, 54, 44, 32, 117, 110, 119, 105, 110, 100, 58, 32, 98, 98, 49, 55, 93, 59],
  [32, 32, 32, 32, 125]
]

theorem line_str_AND_c84_0 : MirFull.lineCodesOfStr "        StorageDead(_19);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 57, 41, 59] := by decide

theorem line_str_AND_c84_1 : MirFull.lineCodesOfStr "        StorageDead(_17);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 55, 41, 59] := by decide

theorem line_str_AND_c84_2 : MirFull.lineCodesOfStr "        StorageDead(_16);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 54, 41, 59] := by decide

theorem line_str_AND_c84_3 : MirFull.lineCodesOfStr "        StorageDead(_15);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 53, 41, 59] := by decide

theorem line_str_AND_c84_4 : MirFull.lineCodesOfStr "        goto -> bb7;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 55, 59] := by decide

theorem line_str_AND_c84_5 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c84_6 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c84_7 : MirFull.lineCodesOfStr "    bb13: {" = [32, 32, 32, 32, 98, 98, 49, 51, 58, 32, 123] := by decide

theorem line_str_AND_c84_8 : MirFull.lineCodesOfStr "        StorageLive(_54);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 52, 41, 59] := by decide

theorem line_str_AND_c84_9 : MirFull.lineCodesOfStr "        _54 = std::option::Option::<Vec<u64>>::None;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 52, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 78, 111, 110, 101, 59] := by decide

theorem line_str_AND_c84_10 : MirFull.lineCodesOfStr "        drop(((*_1).2: std::option::Option<std::vec::Vec<u64>>)) -> [return: bb16, unwind: bb17];" = [32, 32, 32, 32, 32, 32, 32, 32, 100, 114, 111, 112, 40, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 49, 54, 44, 32, 117, 110, 119, 105, 110, 100, 58, 32, 98, 98, 49, 55, 93, 59] := by decide

theorem line_str_AND_c84_11 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem chunk_str_map_AND_84 : (STRS_AND_84).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_84 := by
  simp only [STRS_AND_84, EXPECT_CODES_AND_84, List.map_cons, List.map_nil, line_str_AND_c84_0, line_str_AND_c84_1, line_str_AND_c84_2, line_str_AND_c84_3, line_str_AND_c84_4, line_str_AND_c84_5, line_str_AND_c84_6, line_str_AND_c84_7, line_str_AND_c84_8, line_str_AND_c84_9, line_str_AND_c84_10, line_str_AND_c84_11]

def STRS_AND_85 : List String := [
  "",
  "    bb14: {",
  "        StorageLive(_53);",
  "        _55 = const false;",
  "        _53 = move ((_11 as Some).0: std::vec::Vec<u64>);",
  "        _51 = TriVec::replace_unknowns(move _1, move _53) -> [return: bb15, unwind: bb23];",
  "    }",
  "",
  "    bb15: {",
  "        StorageDead(_53);",
  "        goto -> bb18;",
  "    }"
]

def EXPECT_CODES_AND_85 : List (List Nat) := [
  [],
  [32, 32, 32, 32, 98, 98, 49, 52, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 53, 32, 61, 32, 99, 111, 110, 115, 116, 32, 102, 97, 108, 115, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 51, 32, 61, 32, 109, 111, 118, 101, 32, 40, 40, 95, 49, 49, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 49, 32, 61, 32, 84, 114, 105, 86, 101, 99, 58, 58, 114, 101, 112, 108, 97, 99, 101, 95, 117, 110, 107, 110, 111, 119, 110, 115, 40, 109, 111, 118, 101, 32, 95, 49, 44, 32, 109, 111, 118, 101, 32, 95, 53, 51, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 49, 53, 44, 32, 117, 110, 119, 105, 110, 100, 58, 32, 98, 98, 50, 51, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 53, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 56, 59],
  [32, 32, 32, 32, 125]
]

theorem line_str_AND_c85_0 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c85_1 : MirFull.lineCodesOfStr "    bb14: {" = [32, 32, 32, 32, 98, 98, 49, 52, 58, 32, 123] := by decide

theorem line_str_AND_c85_2 : MirFull.lineCodesOfStr "        StorageLive(_53);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 51, 41, 59] := by decide

theorem line_str_AND_c85_3 : MirFull.lineCodesOfStr "        _55 = const false;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 53, 32, 61, 32, 99, 111, 110, 115, 116, 32, 102, 97, 108, 115, 101, 59] := by decide

theorem line_str_AND_c85_4 : MirFull.lineCodesOfStr "        _53 = move ((_11 as Some).0: std::vec::Vec<u64>);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 51, 32, 61, 32, 109, 111, 118, 101, 32, 40, 40, 95, 49, 49, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 59] := by decide

theorem line_str_AND_c85_5 : MirFull.lineCodesOfStr "        _51 = TriVec::replace_unknowns(move _1, move _53) -> [return: bb15, unwind: bb23];" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 49, 32, 61, 32, 84, 114, 105, 86, 101, 99, 58, 58, 114, 101, 112, 108, 97, 99, 101, 95, 117, 110, 107, 110, 111, 119, 110, 115, 40, 109, 111, 118, 101, 32, 95, 49, 44, 32, 109, 111, 118, 101, 32, 95, 53, 51, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 49, 53, 44, 32, 117, 110, 119, 105, 110, 100, 58, 32, 98, 98, 50, 51, 93, 59] := by decide

theorem line_str_AND_c85_6 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c85_7 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c85_8 : MirFull.lineCodesOfStr "    bb15: {" = [32, 32, 32, 32, 98, 98, 49, 53, 58, 32, 123] := by decide

theorem line_str_AND_c85_9 : MirFull.lineCodesOfStr "        StorageDead(_53);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 51, 41, 59] := by decide

theorem line_str_AND_c85_10 : MirFull.lineCodesOfStr "        goto -> bb18;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 56, 59] := by decide

theorem line_str_AND_c85_11 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem chunk_str_map_AND_85 : (STRS_AND_85).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_85 := by
  simp only [STRS_AND_85, EXPECT_CODES_AND_85, List.map_cons, List.map_nil, line_str_AND_c85_0, line_str_AND_c85_1, line_str_AND_c85_2, line_str_AND_c85_3, line_str_AND_c85_4, line_str_AND_c85_5, line_str_AND_c85_6, line_str_AND_c85_7, line_str_AND_c85_8, line_str_AND_c85_9, line_str_AND_c85_10, line_str_AND_c85_11]

def STRS_AND_86 : List String := [
  "",
  "    bb16: {",
  "        ((*_1).2: std::option::Option<std::vec::Vec<u64>>) = move _54;",
  "        StorageDead(_54);",
  "        goto -> bb18;",
  "    }",
  "",
  "    bb17 (cleanup): {",
  "        ((*_1).2: std::option::Option<std::vec::Vec<u64>>) = move _54;",
  "        goto -> bb23;",
  "    }",
  ""
]

def EXPECT_CODES_AND_86 : List (List Nat) := [
  [],
  [32, 32, 32, 32, 98, 98, 49, 54, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 32, 61, 32, 109, 111, 118, 101, 32, 95, 53, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 56, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 55, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 32, 61, 32, 109, 111, 118, 101, 32, 95, 53, 52, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 50, 51, 59],
  [32, 32, 32, 32, 125],
  []
]

theorem line_str_AND_c86_0 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c86_1 : MirFull.lineCodesOfStr "    bb16: {" = [32, 32, 32, 32, 98, 98, 49, 54, 58, 32, 123] := by decide

theorem line_str_AND_c86_2 : MirFull.lineCodesOfStr "        ((*_1).2: std::option::Option<std::vec::Vec<u64>>) = move _54;" = [32, 32, 32, 32, 32, 32, 32, 32, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 32, 61, 32, 109, 111, 118, 101, 32, 95, 53, 52, 59] := by decide

theorem line_str_AND_c86_3 : MirFull.lineCodesOfStr "        StorageDead(_54);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 52, 41, 59] := by decide

theorem line_str_AND_c86_4 : MirFull.lineCodesOfStr "        goto -> bb18;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 56, 59] := by decide

theorem line_str_AND_c86_5 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c86_6 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c86_7 : MirFull.lineCodesOfStr "    bb17 (cleanup): {" = [32, 32, 32, 32, 98, 98, 49, 55, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123] := by decide

theorem line_str_AND_c86_8 : MirFull.lineCodesOfStr "        ((*_1).2: std::option::Option<std::vec::Vec<u64>>) = move _54;" = [32, 32, 32, 32, 32, 32, 32, 32, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 32, 61, 32, 109, 111, 118, 101, 32, 95, 53, 52, 59] := by decide

theorem line_str_AND_c86_9 : MirFull.lineCodesOfStr "        goto -> bb23;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 50, 51, 59] := by decide

theorem line_str_AND_c86_10 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c86_11 : MirFull.lineCodesOfStr "" = [] := by decide

theorem chunk_str_map_AND_86 : (STRS_AND_86).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_86 := by
  simp only [STRS_AND_86, EXPECT_CODES_AND_86, List.map_cons, List.map_nil, line_str_AND_c86_0, line_str_AND_c86_1, line_str_AND_c86_2, line_str_AND_c86_3, line_str_AND_c86_4, line_str_AND_c86_5, line_str_AND_c86_6, line_str_AND_c86_7, line_str_AND_c86_8, line_str_AND_c86_9, line_str_AND_c86_10, line_str_AND_c86_11]

def STRS_AND_87 : List String := [
  "    bb18: {",
  "        _0 = Result::<(), ShapeError>::Ok(const ());",
  "        StorageDead(_11);",
  "        StorageDead(_7);",
  "        goto -> bb19;",
  "    }",
  "",
  "    bb19: {",
  "        return;",
  "    }",
  "",
  "    bb20 (cleanup): {"
]

def EXPECT_CODES_AND_87 : List (List Nat) := [
  [32, 32, 32, 32, 98, 98, 49, 56, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 48, 32, 61, 32, 82, 101, 115, 117, 108, 116, 58, 58, 60, 40, 41, 44, 32, 83, 104, 97, 112, 101, 69, 114, 114, 111, 114, 62, 58, 58, 79, 107, 40, 99, 111, 110, 115, 116, 32, 40, 41, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 57, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 57, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 114, 101, 116, 117, 114, 110, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 50, 48, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123]
]

theorem line_str_AND_c87_0 : MirFull.lineCodesOfStr "    bb18: {" = [32, 32, 32, 32, 98, 98, 49, 56, 58, 32, 123] := by decide

theorem line_str_AND_c87_1 : MirFull.lineCodesOfStr "        _0 = Result::<(), ShapeError>::Ok(const ());" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 48, 32, 61, 32, 82, 101, 115, 117, 108, 116, 58, 58, 60, 40, 41, 44, 32, 83, 104, 97, 112, 101, 69, 114, 114, 111, 114, 62, 58, 58, 79, 107, 40, 99, 111, 110, 115, 116, 32, 40, 41, 41, 59] := by decide

theorem line_str_AND_c87_2 : MirFull.lineCodesOfStr "        StorageDead(_11);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 49, 41, 59] := by decide

theorem line_str_AND_c87_3 : MirFull.lineCodesOfStr "        StorageDead(_7);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 41, 59] := by decide

theorem line_str_AND_c87_4 : MirFull.lineCodesOfStr "        goto -> bb19;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 57, 59] := by decide

theorem line_str_AND_c87_5 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c87_6 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c87_7 : MirFull.lineCodesOfStr "    bb19: {" = [32, 32, 32, 32, 98, 98, 49, 57, 58, 32, 123] := by decide

theorem line_str_AND_c87_8 : MirFull.lineCodesOfStr "        return;" = [32, 32, 32, 32, 32, 32, 32, 32, 114, 101, 116, 117, 114, 110, 59] := by decide

theorem line_str_AND_c87_9 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c87_10 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c87_11 : MirFull.lineCodesOfStr "    bb20 (cleanup): {" = [32, 32, 32, 32, 98, 98, 50, 48, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123] := by decide

theorem chunk_str_map_AND_87 : (STRS_AND_87).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_87 := by
  simp only [STRS_AND_87, EXPECT_CODES_AND_87, List.map_cons, List.map_nil, line_str_AND_c87_0, line_str_AND_c87_1, line_str_AND_c87_2, line_str_AND_c87_3, line_str_AND_c87_4, line_str_AND_c87_5, line_str_AND_c87_6, line_str_AND_c87_7, line_str_AND_c87_8, line_str_AND_c87_9, line_str_AND_c87_10, line_str_AND_c87_11]

end MirAlloc
