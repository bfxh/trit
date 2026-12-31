import MirStrCore
import MirAllocStrAnd12_Part02

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_AND_118 : List String := [
  "        StorageDead(_142);",
  "        _23 = copy (*_137);",
  "        StorageDead(_137);",
  "        StorageDead(_140);",
  "        StorageDead(_138);",
  "        StorageDead(_136);",
  "        goto -> bb51;",
  "    }",
  "",
  "    bb53: {",
  "        StorageDead(_145);",
  "        goto -> bb55;"
]

def EXPECT_CODES_AND_118 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 51, 32, 61, 32, 99, 111, 112, 121, 32, 40, 42, 95, 49, 51, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 51, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 51, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 51, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 49, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 53, 51, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 53, 59]
]

theorem line_str_AND_c118_0 : MirFull.lineCodesOfStr "        StorageDead(_142);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 50, 41, 59] := by decide

theorem line_str_AND_c118_1 : MirFull.lineCodesOfStr "        _23 = copy (*_137);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 51, 32, 61, 32, 99, 111, 112, 121, 32, 40, 42, 95, 49, 51, 55, 41, 59] := by decide

theorem line_str_AND_c118_2 : MirFull.lineCodesOfStr "        StorageDead(_137);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 51, 55, 41, 59] := by decide

theorem line_str_AND_c118_3 : MirFull.lineCodesOfStr "        StorageDead(_140);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 48, 41, 59] := by decide

theorem line_str_AND_c118_4 : MirFull.lineCodesOfStr "        StorageDead(_138);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 51, 56, 41, 59] := by decide

theorem line_str_AND_c118_5 : MirFull.lineCodesOfStr "        StorageDead(_136);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 51, 54, 41, 59] := by decide

theorem line_str_AND_c118_6 : MirFull.lineCodesOfStr "        goto -> bb51;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 49, 59] := by decide

theorem line_str_AND_c118_7 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c118_8 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c118_9 : MirFull.lineCodesOfStr "    bb53: {" = [32, 32, 32, 32, 98, 98, 53, 51, 58, 32, 123] := by decide

theorem line_str_AND_c118_10 : MirFull.lineCodesOfStr "        StorageDead(_145);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 53, 41, 59] := by decide

theorem line_str_AND_c118_11 : MirFull.lineCodesOfStr "        goto -> bb55;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 53, 59] := by decide

theorem chunk_str_map_AND_118 : (STRS_AND_118).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_118 := by
  simp only [STRS_AND_118, EXPECT_CODES_AND_118, List.map_cons, List.map_nil, line_str_AND_c118_0, line_str_AND_c118_1, line_str_AND_c118_2, line_str_AND_c118_3, line_str_AND_c118_4, line_str_AND_c118_5, line_str_AND_c118_6, line_str_AND_c118_7, line_str_AND_c118_8, line_str_AND_c118_9, line_str_AND_c118_10, line_str_AND_c118_11]

def STRS_AND_119 : List String := [
  "    }",
  "",
  "    bb54: {",
  "        StorageDead(_145);",
  "        _26 = const u64::MAX;",
  "        goto -> bb55;",
  "    }",
  "",
  "    bb55: {",
  "        StorageDead(_144);",
  "        StorageDead(_143);",
  "        StorageDead(_25);"
]

def EXPECT_CODES_AND_119 : List (List Nat) := [
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 53, 52, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 54, 32, 61, 32, 99, 111, 110, 115, 116, 32, 117, 54, 52, 58, 58, 77, 65, 88, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 53, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 53, 53, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 53, 41, 59]
]

theorem line_str_AND_c119_0 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c119_1 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c119_2 : MirFull.lineCodesOfStr "    bb54: {" = [32, 32, 32, 32, 98, 98, 53, 52, 58, 32, 123] := by decide

theorem line_str_AND_c119_3 : MirFull.lineCodesOfStr "        StorageDead(_145);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 53, 41, 59] := by decide

theorem line_str_AND_c119_4 : MirFull.lineCodesOfStr "        _26 = const u64::MAX;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 50, 54, 32, 61, 32, 99, 111, 110, 115, 116, 32, 117, 54, 52, 58, 58, 77, 65, 88, 59] := by decide

theorem line_str_AND_c119_5 : MirFull.lineCodesOfStr "        goto -> bb55;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 53, 53, 59] := by decide

theorem line_str_AND_c119_6 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c119_7 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c119_8 : MirFull.lineCodesOfStr "    bb55: {" = [32, 32, 32, 32, 98, 98, 53, 53, 58, 32, 123] := by decide

theorem line_str_AND_c119_9 : MirFull.lineCodesOfStr "        StorageDead(_144);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 52, 41, 59] := by decide

theorem line_str_AND_c119_10 : MirFull.lineCodesOfStr "        StorageDead(_143);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 52, 51, 41, 59] := by decide

theorem line_str_AND_c119_11 : MirFull.lineCodesOfStr "        StorageDead(_25);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 50, 53, 41, 59] := by decide

theorem chunk_str_map_AND_119 : (STRS_AND_119).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_119 := by
  simp only [STRS_AND_119, EXPECT_CODES_AND_119, List.map_cons, List.map_nil, line_str_AND_c119_0, line_str_AND_c119_1, line_str_AND_c119_2, line_str_AND_c119_3, line_str_AND_c119_4, line_str_AND_c119_5, line_str_AND_c119_6, line_str_AND_c119_7, line_str_AND_c119_8, line_str_AND_c119_9, line_str_AND_c119_10, line_str_AND_c119_11]

end MirAlloc
