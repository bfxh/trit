import MirStrCore
import MirAllocStrAnd9_Part02

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_AND_88 : List String := [
  "        resume;",
  "    }",
  "",
  "    bb21 (cleanup): {",
  "        switchInt(copy _55) -> [0: bb20, otherwise: bb22];",
  "    }",
  "",
  "    bb22 (cleanup): {",
  "        drop(((_11 as Some).0: std::vec::Vec<u64>)) -> [return: bb20, unwind terminate(cleanup)];",
  "    }",
  "",
  "    bb23 (cleanup): {"
]

def EXPECT_CODES_AND_88 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 114, 101, 115, 117, 109, 101, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 50, 49, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 99, 111, 112, 121, 32, 95, 53, 53, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 50, 48, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 50, 50, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 50, 50, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 100, 114, 111, 112, 40, 40, 40, 95, 49, 49, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 50, 48, 44, 32, 117, 110, 119, 105, 110, 100, 32, 116, 101, 114, 109, 105, 110, 97, 116, 101, 40, 99, 108, 101, 97, 110, 117, 112, 41, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 50, 51, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123]
]

theorem line_str_AND_c88_0 : MirFull.lineCodesOfStr "        resume;" = [32, 32, 32, 32, 32, 32, 32, 32, 114, 101, 115, 117, 109, 101, 59] := by decide

theorem line_str_AND_c88_1 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c88_2 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c88_3 : MirFull.lineCodesOfStr "    bb21 (cleanup): {" = [32, 32, 32, 32, 98, 98, 50, 49, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123] := by decide

theorem line_str_AND_c88_4 : MirFull.lineCodesOfStr "        switchInt(copy _55) -> [0: bb20, otherwise: bb22];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 99, 111, 112, 121, 32, 95, 53, 53, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 50, 48, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 50, 50, 93, 59] := by decide

theorem line_str_AND_c88_5 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c88_6 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c88_7 : MirFull.lineCodesOfStr "    bb22 (cleanup): {" = [32, 32, 32, 32, 98, 98, 50, 50, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123] := by decide

theorem line_str_AND_c88_8 : MirFull.lineCodesOfStr "        drop(((_11 as Some).0: std::vec::Vec<u64>)) -> [return: bb20, unwind terminate(cleanup)];" = [32, 32, 32, 32, 32, 32, 32, 32, 100, 114, 111, 112, 40, 40, 40, 95, 49, 49, 32, 97, 115, 32, 83, 111, 109, 101, 41, 46, 48, 58, 32, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 41, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 50, 48, 44, 32, 117, 110, 119, 105, 110, 100, 32, 116, 101, 114, 109, 105, 110, 97, 116, 101, 40, 99, 108, 101, 97, 110, 117, 112, 41, 93, 59] := by decide

theorem line_str_AND_c88_9 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c88_10 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c88_11 : MirFull.lineCodesOfStr "    bb23 (cleanup): {" = [32, 32, 32, 32, 98, 98, 50, 51, 32, 40, 99, 108, 101, 97, 110, 117, 112, 41, 58, 32, 123] := by decide

theorem chunk_str_map_AND_88 : (STRS_AND_88).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_88 := by
  simp only [STRS_AND_88, EXPECT_CODES_AND_88, List.map_cons, List.map_nil, line_str_AND_c88_0, line_str_AND_c88_1, line_str_AND_c88_2, line_str_AND_c88_3, line_str_AND_c88_4, line_str_AND_c88_5, line_str_AND_c88_6, line_str_AND_c88_7, line_str_AND_c88_8, line_str_AND_c88_9, line_str_AND_c88_10, line_str_AND_c88_11]

def STRS_AND_89 : List String := [
  "        _56 = discriminant(_11);",
  "        switchInt(move _56) -> [1: bb21, otherwise: bb20];",
  "    }",
  "",
  "    bb24: {",
  "        StorageDead(_59);",
  "        StorageDead(_58);",
  "        StorageDead(_57);",
  "        StorageDead(_5);",
  "        StorageDead(_4);",
  "        StorageLive(_7);",
  "        StorageLive(_8);"
]

def EXPECT_CODES_AND_89 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 54, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 95, 49, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 53, 54, 41, 32, 45, 62, 32, 91, 49, 58, 32, 98, 98, 50, 49, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 50, 48, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 50, 52, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 57, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 56, 41, 59]
]

theorem line_str_AND_c89_0 : MirFull.lineCodesOfStr "        _56 = discriminant(_11);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 54, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 95, 49, 49, 41, 59] := by decide

theorem line_str_AND_c89_1 : MirFull.lineCodesOfStr "        switchInt(move _56) -> [1: bb21, otherwise: bb20];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 53, 54, 41, 32, 45, 62, 32, 91, 49, 58, 32, 98, 98, 50, 49, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 50, 48, 93, 59] := by decide

theorem line_str_AND_c89_2 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c89_3 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c89_4 : MirFull.lineCodesOfStr "    bb24: {" = [32, 32, 32, 32, 98, 98, 50, 52, 58, 32, 123] := by decide

theorem line_str_AND_c89_5 : MirFull.lineCodesOfStr "        StorageDead(_59);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 57, 41, 59] := by decide

theorem line_str_AND_c89_6 : MirFull.lineCodesOfStr "        StorageDead(_58);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 56, 41, 59] := by decide

theorem line_str_AND_c89_7 : MirFull.lineCodesOfStr "        StorageDead(_57);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 55, 41, 59] := by decide

theorem line_str_AND_c89_8 : MirFull.lineCodesOfStr "        StorageDead(_5);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 53, 41, 59] := by decide

theorem line_str_AND_c89_9 : MirFull.lineCodesOfStr "        StorageDead(_4);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 52, 41, 59] := by decide

theorem line_str_AND_c89_10 : MirFull.lineCodesOfStr "        StorageLive(_7);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 41, 59] := by decide

theorem line_str_AND_c89_11 : MirFull.lineCodesOfStr "        StorageLive(_8);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 56, 41, 59] := by decide

theorem chunk_str_map_AND_89 : (STRS_AND_89).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_89 := by
  simp only [STRS_AND_89, EXPECT_CODES_AND_89, List.map_cons, List.map_nil, line_str_AND_c89_0, line_str_AND_c89_1, line_str_AND_c89_2, line_str_AND_c89_3, line_str_AND_c89_4, line_str_AND_c89_5, line_str_AND_c89_6, line_str_AND_c89_7, line_str_AND_c89_8, line_str_AND_c89_9, line_str_AND_c89_10, line_str_AND_c89_11]

end MirAlloc
