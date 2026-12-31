import MirStrCore

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_AND_70 : List String := [
  "        _9 = Not(move _72);",
  "        StorageDead(_72);",
  "        StorageDead(_10);",
  "        StorageLive(_11);",
  "        switchInt(move _9) -> [0: bb5, otherwise: bb4];",
  "    }",
  "",
  "    bb3: {",
  "        _9 = const false;",
  "        StorageDead(_10);",
  "        StorageLive(_11);",
  "        goto -> bb5;"
]

def EXPECT_CODES_AND_70 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 32, 61, 32, 78, 111, 116, 40, 109, 111, 118, 101, 32, 95, 55, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 57, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 53, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 52, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 32, 61, 32, 99, 111, 110, 115, 116, 32, 102, 97, 108, 115, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 59]
]

theorem line_str_AND_c70_0 : MirFull.lineCodesOfStr "        _9 = Not(move _72);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 32, 61, 32, 78, 111, 116, 40, 109, 111, 118, 101, 32, 95, 55, 50, 41, 59] := by decide

theorem line_str_AND_c70_1 : MirFull.lineCodesOfStr "        StorageDead(_72);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 50, 41, 59] := by decide

theorem line_str_AND_c70_2 : MirFull.lineCodesOfStr "        StorageDead(_10);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 48, 41, 59] := by decide

theorem line_str_AND_c70_3 : MirFull.lineCodesOfStr "        StorageLive(_11);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 49, 41, 59] := by decide

theorem line_str_AND_c70_4 : MirFull.lineCodesOfStr "        switchInt(move _9) -> [0: bb5, otherwise: bb4];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 57, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 53, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 52, 93, 59] := by decide

theorem line_str_AND_c70_5 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c70_6 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c70_7 : MirFull.lineCodesOfStr "    bb3: {" = [32, 32, 32, 32, 98, 98, 51, 58, 32, 123] := by decide

theorem line_str_AND_c70_8 : MirFull.lineCodesOfStr "        _9 = const false;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 32, 61, 32, 99, 111, 110, 115, 116, 32, 102, 97, 108, 115, 101, 59] := by decide

theorem line_str_AND_c70_9 : MirFull.lineCodesOfStr "        StorageDead(_10);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 48, 41, 59] := by decide

theorem line_str_AND_c70_10 : MirFull.lineCodesOfStr "        StorageLive(_11);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 49, 41, 59] := by decide

theorem line_str_AND_c70_11 : MirFull.lineCodesOfStr "        goto -> bb5;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 59] := by decide

theorem chunk_str_map_AND_70 : (STRS_AND_70).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_70 := by
  simp only [STRS_AND_70, EXPECT_CODES_AND_70, List.map_cons, List.map_nil, line_str_AND_c70_0, line_str_AND_c70_1, line_str_AND_c70_2, line_str_AND_c70_3, line_str_AND_c70_4, line_str_AND_c70_5, line_str_AND_c70_6, line_str_AND_c70_7, line_str_AND_c70_8, line_str_AND_c70_9, line_str_AND_c70_10, line_str_AND_c70_11]

def STRS_AND_71 : List String := [
  "    }",
  "",
  "    bb4: {",
  "        _55 = const true;",
  "        _11 = std::option::Option::<Vec<u64>>::None;",
  "        goto -> bb6;",
  "    }",
  "",
  "    bb5: {",
  "        StorageLive(_12);",
  "        StorageLive(_13);",
  "        _13 = copy (((*_1).1: std::vec::Vec<u64>).1: usize);"
]

def EXPECT_CODES_AND_71 : List (List Nat) := [
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 52, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 53, 32, 61, 32, 99, 111, 110, 115, 116, 32, 116, 114, 117, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 49, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 78, 111, 110, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 54, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 53, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 51, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 40, 42, 95, 49, 41, 46, 49, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 46, 49, 58, 32, 117, 115, 105, 122, 101, 41, 59]
]

theorem line_str_AND_c71_0 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c71_1 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c71_2 : MirFull.lineCodesOfStr "    bb4: {" = [32, 32, 32, 32, 98, 98, 52, 58, 32, 123] := by decide

theorem line_str_AND_c71_3 : MirFull.lineCodesOfStr "        _55 = const true;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 53, 32, 61, 32, 99, 111, 110, 115, 116, 32, 116, 114, 117, 101, 59] := by decide

theorem line_str_AND_c71_4 : MirFull.lineCodesOfStr "        _11 = std::option::Option::<Vec<u64>>::None;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 49, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 78, 111, 110, 101, 59] := by decide

theorem line_str_AND_c71_5 : MirFull.lineCodesOfStr "        goto -> bb6;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 54, 59] := by decide

theorem line_str_AND_c71_6 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c71_7 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c71_8 : MirFull.lineCodesOfStr "    bb5: {" = [32, 32, 32, 32, 98, 98, 53, 58, 32, 123] := by decide

theorem line_str_AND_c71_9 : MirFull.lineCodesOfStr "        StorageLive(_12);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 50, 41, 59] := by decide

theorem line_str_AND_c71_10 : MirFull.lineCodesOfStr "        StorageLive(_13);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 51, 41, 59] := by decide

theorem line_str_AND_c71_11 : MirFull.lineCodesOfStr "        _13 = copy (((*_1).1: std::vec::Vec<u64>).1: usize);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 51, 32, 61, 32, 99, 111, 112, 121, 32, 40, 40, 40, 42, 95, 49, 41, 46, 49, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 46, 49, 58, 32, 117, 115, 105, 122, 101, 41, 59] := by decide

theorem chunk_str_map_AND_71 : (STRS_AND_71).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_71 := by
  simp only [STRS_AND_71, EXPECT_CODES_AND_71, List.map_cons, List.map_nil, line_str_AND_c71_0, line_str_AND_c71_1, line_str_AND_c71_2, line_str_AND_c71_3, line_str_AND_c71_4, line_str_AND_c71_5, line_str_AND_c71_6, line_str_AND_c71_7, line_str_AND_c71_8, line_str_AND_c71_9, line_str_AND_c71_10, line_str_AND_c71_11]

def STRS_AND_72 : List String := [
  "        StorageLive(_74);",
  "        _74 = Le(copy _13, const 1152921504606846975_usize);",
  "        assume(move _74);",
  "        StorageDead(_74);",
  "        StorageLive(_75);",
  "        StorageLive(_76);",
  "        StorageLive(_77);",
  "        StorageLive(_86);",
  "        StorageLive(_93);",
  "        StorageLive(_94);",
  "        StorageLive(_95);",
  "        _95 = copy _13 as u64 (IntToInt);"
]

def EXPECT_CODES_AND_72 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 52, 32, 61, 32, 76, 101, 40, 99, 111, 112, 121, 32, 95, 49, 51, 44, 32, 99, 111, 110, 115, 116, 32, 49, 49, 53, 50, 57, 50, 49, 53, 48, 52, 54, 48, 54, 56, 52, 54, 57, 55, 53, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 97, 115, 115, 117, 109, 101, 40, 109, 111, 118, 101, 32, 95, 55, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 56, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 53, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 51, 32, 97, 115, 32, 117, 54, 52, 32, 40, 73, 110, 116, 84, 111, 73, 110, 116, 41, 59]
]

theorem line_str_AND_c72_0 : MirFull.lineCodesOfStr "        StorageLive(_74);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 52, 41, 59] := by decide

theorem line_str_AND_c72_1 : MirFull.lineCodesOfStr "        _74 = Le(copy _13, const 1152921504606846975_usize);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 52, 32, 61, 32, 76, 101, 40, 99, 111, 112, 121, 32, 95, 49, 51, 44, 32, 99, 111, 110, 115, 116, 32, 49, 49, 53, 50, 57, 50, 49, 53, 48, 52, 54, 48, 54, 56, 52, 54, 57, 55, 53, 95, 117, 115, 105, 122, 101, 41, 59] := by decide

theorem line_str_AND_c72_2 : MirFull.lineCodesOfStr "        assume(move _74);" = [32, 32, 32, 32, 32, 32, 32, 32, 97, 115, 115, 117, 109, 101, 40, 109, 111, 118, 101, 32, 95, 55, 52, 41, 59] := by decide

theorem line_str_AND_c72_3 : MirFull.lineCodesOfStr "        StorageDead(_74);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 52, 41, 59] := by decide

theorem line_str_AND_c72_4 : MirFull.lineCodesOfStr "        StorageLive(_75);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 53, 41, 59] := by decide

theorem line_str_AND_c72_5 : MirFull.lineCodesOfStr "        StorageLive(_76);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 54, 41, 59] := by decide

theorem line_str_AND_c72_6 : MirFull.lineCodesOfStr "        StorageLive(_77);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 55, 41, 59] := by decide

theorem line_str_AND_c72_7 : MirFull.lineCodesOfStr "        StorageLive(_86);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 56, 54, 41, 59] := by decide

theorem line_str_AND_c72_8 : MirFull.lineCodesOfStr "        StorageLive(_93);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 51, 41, 59] := by decide

theorem line_str_AND_c72_9 : MirFull.lineCodesOfStr "        StorageLive(_94);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 52, 41, 59] := by decide

theorem line_str_AND_c72_10 : MirFull.lineCodesOfStr "        StorageLive(_95);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 53, 41, 59] := by decide

theorem line_str_AND_c72_11 : MirFull.lineCodesOfStr "        _95 = copy _13 as u64 (IntToInt);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 53, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 51, 32, 97, 115, 32, 117, 54, 52, 32, 40, 73, 110, 116, 84, 111, 73, 110, 116, 41, 59] := by decide

theorem chunk_str_map_AND_72 : (STRS_AND_72).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_72 := by
  simp only [STRS_AND_72, EXPECT_CODES_AND_72, List.map_cons, List.map_nil, line_str_AND_c72_0, line_str_AND_c72_1, line_str_AND_c72_2, line_str_AND_c72_3, line_str_AND_c72_4, line_str_AND_c72_5, line_str_AND_c72_6, line_str_AND_c72_7, line_str_AND_c72_8, line_str_AND_c72_9, line_str_AND_c72_10, line_str_AND_c72_11]

def STRS_AND_73 : List String := [
  "        _94 = MulWithOverflow(move _95, const 8_u64);",
  "        StorageDead(_95);",
  "        StorageLive(_92);",
  "        _92 = copy (_94.0: u64);",
  "        _93 = copy (_94.1: bool);",
  "        StorageDead(_94);",
  "        _96 = copy _92 as usize (IntToInt);",
  "        StorageDead(_92);",
  "        switchInt(copy _93) -> [0: bb33, otherwise: bb31];",
  "    }",
  "",
  "    bb6: {"
]

def EXPECT_CODES_AND_73 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 52, 32, 61, 32, 77, 117, 108, 87, 105, 116, 104, 79, 118, 101, 114, 102, 108, 111, 119, 40, 109, 111, 118, 101, 32, 95, 57, 53, 44, 32, 99, 111, 110, 115, 116, 32, 56, 95, 117, 54, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 50, 32, 61, 32, 99, 111, 112, 121, 32, 40, 95, 57, 52, 46, 48, 58, 32, 117, 54, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 51, 32, 61, 32, 99, 111, 112, 121, 32, 40, 95, 57, 52, 46, 49, 58, 32, 98, 111, 111, 108, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 54, 32, 61, 32, 99, 111, 112, 121, 32, 95, 57, 50, 32, 97, 115, 32, 117, 115, 105, 122, 101, 32, 40, 73, 110, 116, 84, 111, 73, 110, 116, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 99, 111, 112, 121, 32, 95, 57, 51, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 51, 51, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 51, 49, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 54, 58, 32, 123]
]

theorem line_str_AND_c73_0 : MirFull.lineCodesOfStr "        _94 = MulWithOverflow(move _95, const 8_u64);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 52, 32, 61, 32, 77, 117, 108, 87, 105, 116, 104, 79, 118, 101, 114, 102, 108, 111, 119, 40, 109, 111, 118, 101, 32, 95, 57, 53, 44, 32, 99, 111, 110, 115, 116, 32, 56, 95, 117, 54, 52, 41, 59] := by decide

theorem line_str_AND_c73_1 : MirFull.lineCodesOfStr "        StorageDead(_95);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 53, 41, 59] := by decide

theorem line_str_AND_c73_2 : MirFull.lineCodesOfStr "        StorageLive(_92);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 50, 41, 59] := by decide

theorem line_str_AND_c73_3 : MirFull.lineCodesOfStr "        _92 = copy (_94.0: u64);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 50, 32, 61, 32, 99, 111, 112, 121, 32, 40, 95, 57, 52, 46, 48, 58, 32, 117, 54, 52, 41, 59] := by decide

theorem line_str_AND_c73_4 : MirFull.lineCodesOfStr "        _93 = copy (_94.1: bool);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 51, 32, 61, 32, 99, 111, 112, 121, 32, 40, 95, 57, 52, 46, 49, 58, 32, 98, 111, 111, 108, 41, 59] := by decide

theorem line_str_AND_c73_5 : MirFull.lineCodesOfStr "        StorageDead(_94);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 52, 41, 59] := by decide

theorem line_str_AND_c73_6 : MirFull.lineCodesOfStr "        _96 = copy _92 as usize (IntToInt);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 54, 32, 61, 32, 99, 111, 112, 121, 32, 95, 57, 50, 32, 97, 115, 32, 117, 115, 105, 122, 101, 32, 40, 73, 110, 116, 84, 111, 73, 110, 116, 41, 59] := by decide

theorem line_str_AND_c73_7 : MirFull.lineCodesOfStr "        StorageDead(_92);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 50, 41, 59] := by decide

theorem line_str_AND_c73_8 : MirFull.lineCodesOfStr "        switchInt(copy _93) -> [0: bb33, otherwise: bb31];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 99, 111, 112, 121, 32, 95, 57, 51, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 51, 51, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 51, 49, 93, 59] := by decide

theorem line_str_AND_c73_9 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c73_10 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c73_11 : MirFull.lineCodesOfStr "    bb6: {" = [32, 32, 32, 32, 98, 98, 54, 58, 32, 123] := by decide

theorem chunk_str_map_AND_73 : (STRS_AND_73).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_73 := by
  simp only [STRS_AND_73, EXPECT_CODES_AND_73, List.map_cons, List.map_nil, line_str_AND_c73_0, line_str_AND_c73_1, line_str_AND_c73_2, line_str_AND_c73_3, line_str_AND_c73_4, line_str_AND_c73_5, line_str_AND_c73_6, line_str_AND_c73_7, line_str_AND_c73_8, line_str_AND_c73_9, line_str_AND_c73_10, line_str_AND_c73_11]

end MirAlloc
