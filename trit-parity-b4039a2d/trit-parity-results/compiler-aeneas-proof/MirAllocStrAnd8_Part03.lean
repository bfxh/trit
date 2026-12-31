import MirStrCore
import MirAllocStrAnd8_Part02

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_AND_78 : List String := [
  "        _43 = BitAnd(move _44, move _45);",
  "        StorageDead(_45);",
  "        StorageDead(_44);",
  "        StorageLive(_46);",
  "        StorageLive(_47);",
  "        _47 = BitOr(copy _31, copy _43);",
  "        _46 = Not(move _47);",
  "        StorageDead(_47);",
  "        _28 = BitAnd(move _46, move _26);",
  "        StorageDead(_46);",
  "        StorageDead(_43);",
  "        StorageDead(_38);"
]

def EXPECT_CODES_AND_78 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 51, 32, 61, 32, 66, 105, 116, 65, 110, 100, 40, 109, 111, 118, 101, 32, 95, 52, 52, 44, 32, 109, 111, 118, 101, 32, 95, 52, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 55, 32, 61, 32, 66, 105, 116, 79, 114, 40, 99, 111, 112, 121, 32, 95, 51, 49, 44, 32, 99, 111, 112, 121, 32, 95, 52, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 54, 32, 61, 32, 78, 111, 116, 40, 109, 111, 118, 101, 32, 95, 52, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 56, 32, 61, 32, 66, 105, 116, 65, 110, 100, 40, 109, 111, 118, 101, 32, 95, 52, 54, 44, 32, 109, 111, 118, 101, 32, 95, 50, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 56, 41, 59]
]

theorem line_str_AND_c78_0 : MirFull.lineCodesOfStr "        _43 = BitAnd(move _44, move _45);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 51, 32, 61, 32, 66, 105, 116, 65, 110, 100, 40, 109, 111, 118, 101, 32, 95, 52, 52, 44, 32, 109, 111, 118, 101, 32, 95, 52, 53, 41, 59] := by decide

theorem line_str_AND_c78_1 : MirFull.lineCodesOfStr "        StorageDead(_45);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 53, 41, 59] := by decide

theorem line_str_AND_c78_2 : MirFull.lineCodesOfStr "        StorageDead(_44);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 52, 41, 59] := by decide

theorem line_str_AND_c78_3 : MirFull.lineCodesOfStr "        StorageLive(_46);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 54, 41, 59] := by decide

theorem line_str_AND_c78_4 : MirFull.lineCodesOfStr "        StorageLive(_47);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 52, 55, 41, 59] := by decide

theorem line_str_AND_c78_5 : MirFull.lineCodesOfStr "        _47 = BitOr(copy _31, copy _43);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 55, 32, 61, 32, 66, 105, 116, 79, 114, 40, 99, 111, 112, 121, 32, 95, 51, 49, 44, 32, 99, 111, 112, 121, 32, 95, 52, 51, 41, 59] := by decide

theorem line_str_AND_c78_6 : MirFull.lineCodesOfStr "        _46 = Not(move _47);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 52, 54, 32, 61, 32, 78, 111, 116, 40, 109, 111, 118, 101, 32, 95, 52, 55, 41, 59] := by decide

theorem line_str_AND_c78_7 : MirFull.lineCodesOfStr "        StorageDead(_47);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 55, 41, 59] := by decide

theorem line_str_AND_c78_8 : MirFull.lineCodesOfStr "        _28 = BitAnd(move _46, move _26);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 56, 32, 61, 32, 66, 105, 116, 65, 110, 100, 40, 109, 111, 118, 101, 32, 95, 52, 54, 44, 32, 109, 111, 118, 101, 32, 95, 50, 54, 41, 59] := by decide

theorem line_str_AND_c78_9 : MirFull.lineCodesOfStr "        StorageDead(_46);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 54, 41, 59] := by decide

theorem line_str_AND_c78_10 : MirFull.lineCodesOfStr "        StorageDead(_43);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 51, 41, 59] := by decide

theorem line_str_AND_c78_11 : MirFull.lineCodesOfStr "        StorageDead(_38);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 56, 41, 59] := by decide

theorem chunk_str_map_AND_78 : (STRS_AND_78).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_78 := by
  simp only [STRS_AND_78, EXPECT_CODES_AND_78, List.map_cons, List.map_nil, line_str_AND_c78_0, line_str_AND_c78_1, line_str_AND_c78_2, line_str_AND_c78_3, line_str_AND_c78_4, line_str_AND_c78_5, line_str_AND_c78_6, line_str_AND_c78_7, line_str_AND_c78_8, line_str_AND_c78_9, line_str_AND_c78_10, line_str_AND_c78_11]

def STRS_AND_79 : List String := [
  "        StorageDead(_35);",
  "        goto -> bb10;",
  "    }",
  "",
  "    bb9: {",
  "        StorageLive(_29);",
  "        _29 = BitOr(move _21, move _23);",
  "        StorageLive(_30);",
  "        _30 = copy _26;",
  "        _28 = BitAnd(move _29, move _30);",
  "        StorageDead(_30);",
  "        StorageDead(_29);"
]

def EXPECT_CODES_AND_79 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 48, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 57, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 57, 32, 61, 32, 66, 105, 116, 79, 114, 40, 109, 111, 118, 101, 32, 95, 50, 49, 44, 32, 109, 111, 118, 101, 32, 95, 50, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 48, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 54, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 56, 32, 61, 32, 66, 105, 116, 65, 110, 100, 40, 109, 111, 118, 101, 32, 95, 50, 57, 44, 32, 109, 111, 118, 101, 32, 95, 51, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 57, 41, 59]
]

theorem line_str_AND_c79_0 : MirFull.lineCodesOfStr "        StorageDead(_35);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 53, 41, 59] := by decide

theorem line_str_AND_c79_1 : MirFull.lineCodesOfStr "        goto -> bb10;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 49, 48, 59] := by decide

theorem line_str_AND_c79_2 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c79_3 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c79_4 : MirFull.lineCodesOfStr "    bb9: {" = [32, 32, 32, 32, 98, 98, 57, 58, 32, 123] := by decide

theorem line_str_AND_c79_5 : MirFull.lineCodesOfStr "        StorageLive(_29);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 50, 57, 41, 59] := by decide

theorem line_str_AND_c79_6 : MirFull.lineCodesOfStr "        _29 = BitOr(move _21, move _23);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 57, 32, 61, 32, 66, 105, 116, 79, 114, 40, 109, 111, 118, 101, 32, 95, 50, 49, 44, 32, 109, 111, 118, 101, 32, 95, 50, 51, 41, 59] := by decide

theorem line_str_AND_c79_7 : MirFull.lineCodesOfStr "        StorageLive(_30);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 51, 48, 41, 59] := by decide

theorem line_str_AND_c79_8 : MirFull.lineCodesOfStr "        _30 = copy _26;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 51, 48, 32, 61, 32, 99, 111, 112, 121, 32, 95, 50, 54, 59] := by decide

theorem line_str_AND_c79_9 : MirFull.lineCodesOfStr "        _28 = BitAnd(move _29, move _30);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 56, 32, 61, 32, 66, 105, 116, 65, 110, 100, 40, 109, 111, 118, 101, 32, 95, 50, 57, 44, 32, 109, 111, 118, 101, 32, 95, 51, 48, 41, 59] := by decide

theorem line_str_AND_c79_10 : MirFull.lineCodesOfStr "        StorageDead(_30);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 51, 48, 41, 59] := by decide

theorem line_str_AND_c79_11 : MirFull.lineCodesOfStr "        StorageDead(_29);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 57, 41, 59] := by decide

theorem chunk_str_map_AND_79 : (STRS_AND_79).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_79 := by
  simp only [STRS_AND_79, EXPECT_CODES_AND_79, List.map_cons, List.map_nil, line_str_AND_c79_0, line_str_AND_c79_1, line_str_AND_c79_2, line_str_AND_c79_3, line_str_AND_c79_4, line_str_AND_c79_5, line_str_AND_c79_6, line_str_AND_c79_7, line_str_AND_c79_8, line_str_AND_c79_9, line_str_AND_c79_10, line_str_AND_c79_11]

end MirAlloc
