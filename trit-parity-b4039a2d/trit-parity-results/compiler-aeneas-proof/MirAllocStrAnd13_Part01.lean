import MirStrCore

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_AND_120 : List String := [
  "        _27 = discriminant(_3);",
  "        switchInt(move _27) -> [0: bb8, 1: bb8, 2: bb9, otherwise: bb1];",
  "    }",
  "",
  "    bb56: {",
  "        _143 = Add(copy _146, const 1_usize);",
  "        goto -> bb58;",
  "    }",
  "",
  "    bb57: {",
  "        _143 = copy _146;",
  "        goto -> bb58;"
]

def EXPECT_CODES_AND_120 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 55, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 95, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 50, 55, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 56, 44, 32, 49, 58, 32, 98, 98, 56, 44, 32, 50, 58, 32, 98, 98, 57, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 49, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 53, 54, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 52, 51, 32, 61, 32, 65, 100, 100, 40, 99, 111, 112, 121, 32, 95, 49, 52, 54, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 56, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 53, 55, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 52, 51, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 52, 54, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 56, 59]
]

theorem line_str_AND_c120_0 : MirFull.lineCodesOfStr "        _27 = discriminant(_3);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 55, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 95, 51, 41, 59] := by decide

theorem line_str_AND_c120_1 : MirFull.lineCodesOfStr "        switchInt(move _27) -> [0: bb8, 1: bb8, 2: bb9, otherwise: bb1];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 50, 55, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 56, 44, 32, 49, 58, 32, 98, 98, 56, 44, 32, 50, 58, 32, 98, 98, 57, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 49, 93, 59] := by decide

theorem line_str_AND_c120_2 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c120_3 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c120_4 : MirFull.lineCodesOfStr "    bb56: {" = [32, 32, 32, 32, 98, 98, 53, 54, 58, 32, 123] := by decide

theorem line_str_AND_c120_5 : MirFull.lineCodesOfStr "        _143 = Add(copy _146, const 1_usize);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 52, 51, 32, 61, 32, 65, 100, 100, 40, 99, 111, 112, 121, 32, 95, 49, 52, 54, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 115, 105, 122, 101, 41, 59] := by decide

theorem line_str_AND_c120_6 : MirFull.lineCodesOfStr "        goto -> bb58;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 56, 59] := by decide

theorem line_str_AND_c120_7 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c120_8 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c120_9 : MirFull.lineCodesOfStr "    bb57: {" = [32, 32, 32, 32, 98, 98, 53, 55, 58, 32, 123] := by decide

theorem line_str_AND_c120_10 : MirFull.lineCodesOfStr "        _143 = copy _146;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 52, 51, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 52, 54, 59] := by decide

theorem line_str_AND_c120_11 : MirFull.lineCodesOfStr "        goto -> bb58;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 56, 59] := by decide

theorem chunk_str_map_AND_120 : (STRS_AND_120).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_120 := by
  simp only [STRS_AND_120, EXPECT_CODES_AND_120, List.map_cons, List.map_nil, line_str_AND_c120_0, line_str_AND_c120_1, line_str_AND_c120_2, line_str_AND_c120_3, line_str_AND_c120_4, line_str_AND_c120_5, line_str_AND_c120_6, line_str_AND_c120_7, line_str_AND_c120_8, line_str_AND_c120_9, line_str_AND_c120_10, line_str_AND_c120_11]

def STRS_AND_121 : List String := [
  "    }",
  "",
  "    bb58: {",
  "        StorageDead(_148);",
  "        StorageDead(_147);",
  "        StorageDead(_146);",
  "        StorageLive(_144);",
  "        StorageLive(_145);",
  "        _145 = Add(copy _16, const 1_usize);",
  "        _144 = Eq(move _143, move _145);",
  "        switchInt(move _144) -> [0: bb54, otherwise: bb53];",
  "    }"
]

def EXPECT_CODES_AND_121 : List (List Nat) := [
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 53, 56, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 52, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 52, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 52, 53, 32, 61, 32, 65, 100, 100, 40, 99, 111, 112, 121, 32, 95, 49, 54, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 52, 52, 32, 61, 32, 69, 113, 40, 109, 111, 118, 101, 32, 95, 49, 52, 51, 44, 32, 109, 111, 118, 101, 32, 95, 49, 52, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 49, 52, 52, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 53, 52, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 53, 51, 93, 59],
  [32, 32, 32, 32, 125]
]

theorem line_str_AND_c121_0 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c121_1 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c121_2 : MirFull.lineCodesOfStr "    bb58: {" = [32, 32, 32, 32, 98, 98, 53, 56, 58, 32, 123] := by decide

theorem line_str_AND_c121_3 : MirFull.lineCodesOfStr "        StorageDead(_148);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 56, 41, 59] := by decide

theorem line_str_AND_c121_4 : MirFull.lineCodesOfStr "        StorageDead(_147);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 55, 41, 59] := by decide

theorem line_str_AND_c121_5 : MirFull.lineCodesOfStr "        StorageDead(_146);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 54, 41, 59] := by decide

theorem line_str_AND_c121_6 : MirFull.lineCodesOfStr "        StorageLive(_144);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 52, 52, 41, 59] := by decide

theorem line_str_AND_c121_7 : MirFull.lineCodesOfStr "        StorageLive(_145);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 52, 53, 41, 59] := by decide

theorem line_str_AND_c121_8 : MirFull.lineCodesOfStr "        _145 = Add(copy _16, const 1_usize);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 52, 53, 32, 61, 32, 65, 100, 100, 40, 99, 111, 112, 121, 32, 95, 49, 54, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 115, 105, 122, 101, 41, 59] := by decide

theorem line_str_AND_c121_9 : MirFull.lineCodesOfStr "        _144 = Eq(move _143, move _145);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 52, 52, 32, 61, 32, 69, 113, 40, 109, 111, 118, 101, 32, 95, 49, 52, 51, 44, 32, 109, 111, 118, 101, 32, 95, 49, 52, 53, 41, 59] := by decide

theorem line_str_AND_c121_10 : MirFull.lineCodesOfStr "        switchInt(move _144) -> [0: bb54, otherwise: bb53];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 49, 52, 52, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 53, 52, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 53, 51, 93, 59] := by decide

theorem line_str_AND_c121_11 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem chunk_str_map_AND_121 : (STRS_AND_121).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_121 := by
  simp only [STRS_AND_121, EXPECT_CODES_AND_121, List.map_cons, List.map_nil, line_str_AND_c121_0, line_str_AND_c121_1, line_str_AND_c121_2, line_str_AND_c121_3, line_str_AND_c121_4, line_str_AND_c121_5, line_str_AND_c121_6, line_str_AND_c121_7, line_str_AND_c121_8, line_str_AND_c121_9, line_str_AND_c121_10, line_str_AND_c121_11]

def STRS_AND_122 : List String := [
  "",
  "    bb59: {",
  "        _48 = &mut (*_149)[_16];",
  "        StorageDead(_154);",
  "        StorageDead(_149);",
  "        (*_48) = copy _31;",
  "        StorageDead(_48);",
  "        _49 = discriminant(_11);",
  "        switchInt(move _49) -> [1: bb11, 0: bb12, otherwise: bb1];",
  "    }",
  "",
  "    bb60: {"
]

def EXPECT_CODES_AND_122 : List (List Nat) := [
  [],
  [32, 32, 32, 32, 98, 98, 53, 57, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 56, 32, 61, 32, 38, 109, 117, 116, 32, 40, 42, 95, 49, 52, 57, 41, 91, 95, 49, 54, 93, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 53, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 40, 42, 95, 52, 56, 41, 32, 61, 32, 99, 111, 112, 121, 32, 95, 51, 49, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 57, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 95, 49, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 52, 57, 41, 32, 45, 62, 32, 91, 49, 58, 32, 98, 98, 49, 49, 44, 32, 48, 58, 32, 98, 98, 49, 50, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 49, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 54, 48, 58, 32, 123]
]

theorem line_str_AND_c122_0 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c122_1 : MirFull.lineCodesOfStr "    bb59: {" = [32, 32, 32, 32, 98, 98, 53, 57, 58, 32, 123] := by decide

theorem line_str_AND_c122_2 : MirFull.lineCodesOfStr "        _48 = &mut (*_149)[_16];" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 56, 32, 61, 32, 38, 109, 117, 116, 32, 40, 42, 95, 49, 52, 57, 41, 91, 95, 49, 54, 93, 59] := by decide

theorem line_str_AND_c122_3 : MirFull.lineCodesOfStr "        StorageDead(_154);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 53, 52, 41, 59] := by decide

theorem line_str_AND_c122_4 : MirFull.lineCodesOfStr "        StorageDead(_149);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 57, 41, 59] := by decide

theorem line_str_AND_c122_5 : MirFull.lineCodesOfStr "        (*_48) = copy _31;" = [32, 32, 32, 32, 32, 32, 32, 32, 40, 42, 95, 52, 56, 41, 32, 61, 32, 99, 111, 112, 121, 32, 95, 51, 49, 59] := by decide

theorem line_str_AND_c122_6 : MirFull.lineCodesOfStr "        StorageDead(_48);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 56, 41, 59] := by decide

theorem line_str_AND_c122_7 : MirFull.lineCodesOfStr "        _49 = discriminant(_11);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 57, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 95, 49, 49, 41, 59] := by decide

theorem line_str_AND_c122_8 : MirFull.lineCodesOfStr "        switchInt(move _49) -> [1: bb11, 0: bb12, otherwise: bb1];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 52, 57, 41, 32, 45, 62, 32, 91, 49, 58, 32, 98, 98, 49, 49, 44, 32, 48, 58, 32, 98, 98, 49, 50, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 49, 93, 59] := by decide

theorem line_str_AND_c122_9 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c122_10 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c122_11 : MirFull.lineCodesOfStr "    bb60: {" = [32, 32, 32, 32, 98, 98, 54, 48, 58, 32, 123] := by decide

theorem chunk_str_map_AND_122 : (STRS_AND_122).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_122 := by
  simp only [STRS_AND_122, EXPECT_CODES_AND_122, List.map_cons, List.map_nil, line_str_AND_c122_0, line_str_AND_c122_1, line_str_AND_c122_2, line_str_AND_c122_3, line_str_AND_c122_4, line_str_AND_c122_5, line_str_AND_c122_6, line_str_AND_c122_7, line_str_AND_c122_8, line_str_AND_c122_9, line_str_AND_c122_10, line_str_AND_c122_11]

def STRS_AND_123 : List String := [
  "        StorageDead(_157);",
  "        StorageLive(_159);",
  "        _159 = &mut (((_11 as Some).0: std::vec::Vec<u64>).0: alloc::raw_vec::RawVec<u64>);",
  "        _158 = alloc::raw_vec::RawVec::<u64>::grow_one(move _159) -> [return: bb61, unwind: bb23];",
  "    }",
  "",
  "    bb61: {",
  "        StorageDead(_159);",
  "        goto -> bb63;",
  "    }",
  "",
  "    bb62: {"
]

def EXPECT_CODES_AND_123 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 53, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 53, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 53, 57, 32, 61, 32, 38, 109, 117, 116, 32, 40, 40, 40, 95, 49, 49, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 46, 48, 58, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 60, 117, 54, 52, 62, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 53, 56, 32, 61, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 103, 114, 111, 119, 95, 111, 110, 101, 40, 109, 111, 118, 101, 32, 95, 49, 53, 57, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 54, 49, 44, 32, 117, 110, 119, 105, 110, 100, 58, 32, 98, 98, 50, 51, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 54, 49, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 53, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 54, 51, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 54, 50, 58, 32, 123]
]

theorem line_str_AND_c123_0 : MirFull.lineCodesOfStr "        StorageDead(_157);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 53, 55, 41, 59] := by decide

theorem line_str_AND_c123_1 : MirFull.lineCodesOfStr "        StorageLive(_159);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 53, 57, 41, 59] := by decide

theorem line_str_AND_c123_2 : MirFull.lineCodesOfStr "        _159 = &mut (((_11 as Some).0: std::vec::Vec<u64>).0: alloc::raw_vec::RawVec<u64>);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 53, 57, 32, 61, 32, 38, 109, 117, 116, 32, 40, 40, 40, 95, 49, 49, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 46, 48, 58, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 60, 117, 54, 52, 62, 41, 59] := by decide

theorem line_str_AND_c123_3 : MirFull.lineCodesOfStr "        _158 = alloc::raw_vec::RawVec::<u64>::grow_one(move _159) -> [return: bb61, unwind: bb23];" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 53, 56, 32, 61, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 58, 58, 103, 114, 111, 119, 95, 111, 110, 101, 40, 109, 111, 118, 101, 32, 95, 49, 53, 57, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 54, 49, 44, 32, 117, 110, 119, 105, 110, 100, 58, 32, 98, 98, 50, 51, 93, 59] := by decide

theorem line_str_AND_c123_4 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c123_5 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c123_6 : MirFull.lineCodesOfStr "    bb61: {" = [32, 32, 32, 32, 98, 98, 54, 49, 58, 32, 123] := by decide

theorem line_str_AND_c123_7 : MirFull.lineCodesOfStr "        StorageDead(_159);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 53, 57, 41, 59] := by decide

theorem line_str_AND_c123_8 : MirFull.lineCodesOfStr "        goto -> bb63;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 54, 51, 59] := by decide

theorem line_str_AND_c123_9 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c123_10 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c123_11 : MirFull.lineCodesOfStr "    bb62: {" = [32, 32, 32, 32, 98, 98, 54, 50, 58, 32, 123] := by decide

theorem chunk_str_map_AND_123 : (STRS_AND_123).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_123 := by
  simp only [STRS_AND_123, EXPECT_CODES_AND_123, List.map_cons, List.map_nil, line_str_AND_c123_0, line_str_AND_c123_1, line_str_AND_c123_2, line_str_AND_c123_3, line_str_AND_c123_4, line_str_AND_c123_5, line_str_AND_c123_6, line_str_AND_c123_7, line_str_AND_c123_8, line_str_AND_c123_9, line_str_AND_c123_10, line_str_AND_c123_11]

end MirAlloc
