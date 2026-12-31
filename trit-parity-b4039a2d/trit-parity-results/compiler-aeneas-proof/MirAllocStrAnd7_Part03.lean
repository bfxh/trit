import MirStrCore
import MirAllocStrAnd7_Part02

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_AND_68 : List String := [
  "    }",
  "",
  "    bb0: {",
  "        StorageLive(_4);",
  "        StorageLive(_5);",
  "        StorageLive(_57);",
  "        StorageLive(_58);",
  "        _58 = copy ((*_1).0: usize);",
  "        StorageLive(_59);",
  "        _59 = copy ((*_2).0: usize);",
  "        _57 = Eq(move _58, move _59);",
  "        switchInt(move _57) -> [0: bb25, otherwise: bb24];"
]

def EXPECT_CODES_AND_68 : List (List Nat) := [
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 48, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 56, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 42, 95, 49, 41, 46, 48, 58, 32, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 57, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 42, 95, 50, 41, 46, 48, 58, 32, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 55, 32, 61, 32, 69, 113, 40, 109, 111, 118, 101, 32, 95, 53, 56, 44, 32, 109, 111, 118, 101, 32, 95, 53, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 53, 55, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 50, 53, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 50, 52, 93, 59]
]

theorem line_str_AND_c68_0 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c68_1 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c68_2 : MirFull.lineCodesOfStr "    bb0: {" = [32, 32, 32, 32, 98, 98, 48, 58, 32, 123] := by decide

theorem line_str_AND_c68_3 : MirFull.lineCodesOfStr "        StorageLive(_4);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 41, 59] := by decide

theorem line_str_AND_c68_4 : MirFull.lineCodesOfStr "        StorageLive(_5);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 41, 59] := by decide

theorem line_str_AND_c68_5 : MirFull.lineCodesOfStr "        StorageLive(_57);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 55, 41, 59] := by decide

theorem line_str_AND_c68_6 : MirFull.lineCodesOfStr "        StorageLive(_58);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 56, 41, 59] := by decide

theorem line_str_AND_c68_7 : MirFull.lineCodesOfStr "        _58 = copy ((*_1).0: usize);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 56, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 42, 95, 49, 41, 46, 48, 58, 32, 117, 115, 105, 122, 101, 41, 59] := by decide

theorem line_str_AND_c68_8 : MirFull.lineCodesOfStr "        StorageLive(_59);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 53, 57, 41, 59] := by decide

theorem line_str_AND_c68_9 : MirFull.lineCodesOfStr "        _59 = copy ((*_2).0: usize);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 57, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 42, 95, 50, 41, 46, 48, 58, 32, 117, 115, 105, 122, 101, 41, 59] := by decide

theorem line_str_AND_c68_10 : MirFull.lineCodesOfStr "        _57 = Eq(move _58, move _59);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 55, 32, 61, 32, 69, 113, 40, 109, 111, 118, 101, 32, 95, 53, 56, 44, 32, 109, 111, 118, 101, 32, 95, 53, 57, 41, 59] := by decide

theorem line_str_AND_c68_11 : MirFull.lineCodesOfStr "        switchInt(move _57) -> [0: bb25, otherwise: bb24];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 53, 55, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 50, 53, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 50, 52, 93, 59] := by decide

theorem chunk_str_map_AND_68 : (STRS_AND_68).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_68 := by
  simp only [STRS_AND_68, EXPECT_CODES_AND_68, List.map_cons, List.map_nil, line_str_AND_c68_0, line_str_AND_c68_1, line_str_AND_c68_2, line_str_AND_c68_3, line_str_AND_c68_4, line_str_AND_c68_5, line_str_AND_c68_6, line_str_AND_c68_7, line_str_AND_c68_8, line_str_AND_c68_9, line_str_AND_c68_10, line_str_AND_c68_11]

def STRS_AND_69 : List String := [
  "    }",
  "",
  "    bb1: {",
  "        unreachable;",
  "    }",
  "",
  "    bb2: {",
  "        StorageLive(_72);",
  "        StorageLive(_73);",
  "        _73 = discriminant(((*_2).2: std::option::Option<std::vec::Vec<u64>>));",
  "        _72 = Eq(copy _73, const 1_isize);",
  "        StorageDead(_73);"
]

def EXPECT_CODES_AND_69 : List (List Nat) := [
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 49, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 50, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 51, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 40, 40, 42, 95, 50, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 50, 32, 61, 32, 69, 113, 40, 99, 111, 112, 121, 32, 95, 55, 51, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 105, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 51, 41, 59]
]

theorem line_str_AND_c69_0 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c69_1 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c69_2 : MirFull.lineCodesOfStr "    bb1: {" = [32, 32, 32, 32, 98, 98, 49, 58, 32, 123] := by decide

theorem line_str_AND_c69_3 : MirFull.lineCodesOfStr "        unreachable;" = [32, 32, 32, 32, 32, 32, 32, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 59] := by decide

theorem line_str_AND_c69_4 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c69_5 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c69_6 : MirFull.lineCodesOfStr "    bb2: {" = [32, 32, 32, 32, 98, 98, 50, 58, 32, 123] := by decide

theorem line_str_AND_c69_7 : MirFull.lineCodesOfStr "        StorageLive(_72);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 50, 41, 59] := by decide

theorem line_str_AND_c69_8 : MirFull.lineCodesOfStr "        StorageLive(_73);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 51, 41, 59] := by decide

theorem line_str_AND_c69_9 : MirFull.lineCodesOfStr "        _73 = discriminant(((*_2).2: std::option::Option<std::vec::Vec<u64>>));" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 51, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 40, 40, 42, 95, 50, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 41, 59] := by decide

theorem line_str_AND_c69_10 : MirFull.lineCodesOfStr "        _72 = Eq(copy _73, const 1_isize);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 50, 32, 61, 32, 69, 113, 40, 99, 111, 112, 121, 32, 95, 55, 51, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 105, 115, 105, 122, 101, 41, 59] := by decide

theorem line_str_AND_c69_11 : MirFull.lineCodesOfStr "        StorageDead(_73);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 51, 41, 59] := by decide

theorem chunk_str_map_AND_69 : (STRS_AND_69).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_69 := by
  simp only [STRS_AND_69, EXPECT_CODES_AND_69, List.map_cons, List.map_nil, line_str_AND_c69_0, line_str_AND_c69_1, line_str_AND_c69_2, line_str_AND_c69_3, line_str_AND_c69_4, line_str_AND_c69_5, line_str_AND_c69_6, line_str_AND_c69_7, line_str_AND_c69_8, line_str_AND_c69_9, line_str_AND_c69_10, line_str_AND_c69_11]

end MirAlloc
