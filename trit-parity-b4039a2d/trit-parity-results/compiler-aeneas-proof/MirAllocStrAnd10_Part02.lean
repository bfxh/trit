import MirStrCore
import MirAllocStrAnd10_Part01

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_AND_94 : List String := [
  "        _66 = Shl(const 1_u64, copy _65);",
  "        _7 = Sub(move _66, const 1_u64);",
  "        StorageDead(_66);",
  "        goto -> bb28;",
  "    }",
  "",
  "    bb27: {",
  "        _7 = const u64::MAX;",
  "        goto -> bb28;",
  "    }",
  "",
  "    bb28: {"
]

def EXPECT_CODES_AND_94 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 54, 54, 32, 61, 32, 83, 104, 108, 40, 99, 111, 110, 115, 116, 32, 49, 95, 117, 54, 52, 44, 32, 99, 111, 112, 121, 32, 95, 54, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 32, 61, 32, 83, 117, 98, 40, 109, 111, 118, 101, 32, 95, 54, 54, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 54, 52, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 54, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 50, 56, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 50, 55, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 32, 61, 32, 99, 111, 110, 115, 116, 32, 117, 54, 52, 58, 58, 77, 65, 88, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 50, 56, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 50, 56, 58, 32, 123]
]

theorem line_str_AND_c94_0 : MirFull.lineCodesOfStr "        _66 = Shl(const 1_u64, copy _65);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 54, 54, 32, 61, 32, 83, 104, 108, 40, 99, 111, 110, 115, 116, 32, 49, 95, 117, 54, 52, 44, 32, 99, 111, 112, 121, 32, 95, 54, 53, 41, 59] := by decide

theorem line_str_AND_c94_1 : MirFull.lineCodesOfStr "        _7 = Sub(move _66, const 1_u64);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 32, 61, 32, 83, 117, 98, 40, 109, 111, 118, 101, 32, 95, 54, 54, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 117, 54, 52, 41, 59] := by decide

theorem line_str_AND_c94_2 : MirFull.lineCodesOfStr "        StorageDead(_66);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 54, 54, 41, 59] := by decide

theorem line_str_AND_c94_3 : MirFull.lineCodesOfStr "        goto -> bb28;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 50, 56, 59] := by decide

theorem line_str_AND_c94_4 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c94_5 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c94_6 : MirFull.lineCodesOfStr "    bb27: {" = [32, 32, 32, 32, 98, 98, 50, 55, 58, 32, 123] := by decide

theorem line_str_AND_c94_7 : MirFull.lineCodesOfStr "        _7 = const u64::MAX;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 32, 61, 32, 99, 111, 110, 115, 116, 32, 117, 54, 52, 58, 58, 77, 65, 88, 59] := by decide

theorem line_str_AND_c94_8 : MirFull.lineCodesOfStr "        goto -> bb28;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 50, 56, 59] := by decide

theorem line_str_AND_c94_9 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c94_10 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c94_11 : MirFull.lineCodesOfStr "    bb28: {" = [32, 32, 32, 32, 98, 98, 50, 56, 58, 32, 123] := by decide

theorem chunk_str_map_AND_94 : (STRS_AND_94).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_94 := by
  simp only [STRS_AND_94, EXPECT_CODES_AND_94, List.map_cons, List.map_nil, line_str_AND_c94_0, line_str_AND_c94_1, line_str_AND_c94_2, line_str_AND_c94_3, line_str_AND_c94_4, line_str_AND_c94_5, line_str_AND_c94_6, line_str_AND_c94_7, line_str_AND_c94_8, line_str_AND_c94_9, line_str_AND_c94_10, line_str_AND_c94_11]

def STRS_AND_95 : List String := [
  "        StorageDead(_65);",
  "        StorageDead(_8);",
  "        StorageLive(_10);",
  "        StorageLive(_70);",
  "        StorageLive(_71);",
  "        _71 = discriminant(((*_1).2: std::option::Option<std::vec::Vec<u64>>));",
  "        _70 = Eq(copy _71, const 1_isize);",
  "        StorageDead(_71);",
  "        _10 = Not(move _70);",
  "        StorageDead(_70);",
  "        switchInt(move _10) -> [0: bb3, otherwise: bb2];",
  "    }"
]

def EXPECT_CODES_AND_95 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 54, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 49, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 48, 32, 61, 32, 69, 113, 40, 99, 111, 112, 121, 32, 95, 55, 49, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 105, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 49, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 48, 32, 61, 32, 78, 111, 116, 40, 109, 111, 118, 101, 32, 95, 55, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 48, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 49, 48, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 51, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 50, 93, 59],
  [32, 32, 32, 32, 125]
]

theorem line_str_AND_c95_0 : MirFull.lineCodesOfStr "        StorageDead(_65);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 54, 53, 41, 59] := by decide

theorem line_str_AND_c95_1 : MirFull.lineCodesOfStr "        StorageDead(_8);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 56, 41, 59] := by decide

theorem line_str_AND_c95_2 : MirFull.lineCodesOfStr "        StorageLive(_10);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 48, 41, 59] := by decide

theorem line_str_AND_c95_3 : MirFull.lineCodesOfStr "        StorageLive(_70);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 48, 41, 59] := by decide

theorem line_str_AND_c95_4 : MirFull.lineCodesOfStr "        StorageLive(_71);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 55, 49, 41, 59] := by decide

theorem line_str_AND_c95_5 : MirFull.lineCodesOfStr "        _71 = discriminant(((*_1).2: std::option::Option<std::vec::Vec<u64>>));" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 49, 32, 61, 32, 100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116, 40, 40, 40, 42, 95, 49, 41, 46, 50, 58, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 60, 115, 116, 100, 58, 58, 118, 101, 99, 58, 58, 86, 101, 99, 60, 117, 54, 52, 62, 62, 41, 41, 59] := by decide

theorem line_str_AND_c95_6 : MirFull.lineCodesOfStr "        _70 = Eq(copy _71, const 1_isize);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 48, 32, 61, 32, 69, 113, 40, 99, 111, 112, 121, 32, 95, 55, 49, 44, 32, 99, 111, 110, 115, 116, 32, 49, 95, 105, 115, 105, 122, 101, 41, 59] := by decide

theorem line_str_AND_c95_7 : MirFull.lineCodesOfStr "        StorageDead(_71);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 49, 41, 59] := by decide

theorem line_str_AND_c95_8 : MirFull.lineCodesOfStr "        _10 = Not(move _70);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 48, 32, 61, 32, 78, 111, 116, 40, 109, 111, 118, 101, 32, 95, 55, 48, 41, 59] := by decide

theorem line_str_AND_c95_9 : MirFull.lineCodesOfStr "        StorageDead(_70);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 48, 41, 59] := by decide

theorem line_str_AND_c95_10 : MirFull.lineCodesOfStr "        switchInt(move _10) -> [0: bb3, otherwise: bb2];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 49, 48, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 51, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 50, 93, 59] := by decide

theorem line_str_AND_c95_11 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem chunk_str_map_AND_95 : (STRS_AND_95).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_95 := by
  simp only [STRS_AND_95, EXPECT_CODES_AND_95, List.map_cons, List.map_nil, line_str_AND_c95_0, line_str_AND_c95_1, line_str_AND_c95_2, line_str_AND_c95_3, line_str_AND_c95_4, line_str_AND_c95_5, line_str_AND_c95_6, line_str_AND_c95_7, line_str_AND_c95_8, line_str_AND_c95_9, line_str_AND_c95_10, line_str_AND_c95_11]

def STRS_AND_96 : List String := [
  "",
  "    bb29: {",
  "        _77 = Result::<alloc::raw_vec::RawVecInner, TryReserveError>::Ok(const alloc::raw_vec::RawVecInner {{ ptr: NonNull::<u8> {{ pointer: {0x8 as *const u8} is !null }}, cap: core::num::niche_types::UsizeNoHighBit(0_usize is 0..=9223372036854775807), alloc: std::alloc::Global }});",
  "        goto -> bb65;",
  "    }",
  "",
  "    bb30: {",
  "        StorageLive(_85);",
  "        StorageLive(_102);",
  "        _104 = alloc::alloc::__rust_no_alloc_shim_is_unstable_v2() -> [return: bb38, unwind unreachable];",
  "    }",
  ""
]

def EXPECT_CODES_AND_96 : List (List Nat) := [
  [],
  [32, 32, 32, 32, 98, 98, 50, 57, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 55, 32, 61, 32, 82, 101, 115, 117, 108, 116, 58, 58, 60, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 44, 32, 84, 114, 121, 82, 101, 115, 101, 114, 118, 101, 69, 114, 114, 111, 114, 62, 58, 58, 79, 107, 40, 99, 111, 110, 115, 116, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 32, 123, 123, 32, 112, 116, 114, 58, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 56, 62, 32, 123, 123, 32, 112, 111, 105, 110, 116, 101, 114, 58, 32, 123, 48, 120, 56, 32, 97, 115, 32, 42, 99, 111, 110, 115, 116, 32, 117, 56, 125, 32, 105, 115, 32, 33, 110, 117, 108, 108, 32, 125, 125, 44, 32, 99, 97, 112, 58, 32, 99, 111, 114, 101, 58, 58, 110, 117, 109, 58, 58, 110, 105, 99, 104, 101, 95, 116, 121, 112, 101, 115, 58, 58, 85, 115, 105, 122, 101, 78, 111, 72, 105, 103, 104, 66, 105, 116, 40, 48, 95, 117, 115, 105, 122, 101, 32, 105, 115, 32, 48, 46, 46, 61, 57, 50, 50, 51, 51, 55, 50, 48, 51, 54, 56, 53, 52, 55, 55, 53, 56, 48, 55, 41, 44, 32, 97, 108, 108, 111, 99, 58, 32, 115, 116, 100, 58, 58, 97, 108, 108, 111, 99, 58, 58, 71, 108, 111, 98, 97, 108, 32, 125, 125, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 54, 53, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 48, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 56, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 48, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 48, 52, 32, 61, 32, 97, 108, 108, 111, 99, 58, 58, 97, 108, 108, 111, 99, 58, 58, 95, 95, 114, 117, 115, 116, 95, 110, 111, 95, 97, 108, 108, 111, 99, 95, 115, 104, 105, 109, 95, 105, 115, 95, 117, 110, 115, 116, 97, 98, 108, 101, 95, 118, 50, 40, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 51, 56, 44, 32, 117, 110, 119, 105, 110, 100, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 93, 59],
  [32, 32, 32, 32, 125],
  []
]

theorem line_str_AND_c96_0 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c96_1 : MirFull.lineCodesOfStr "    bb29: {" = [32, 32, 32, 32, 98, 98, 50, 57, 58, 32, 123] := by decide

theorem line_str_AND_c96_2 : MirFull.lineCodesOfStr "        _77 = Result::<alloc::raw_vec::RawVecInner, TryReserveError>::Ok(const alloc::raw_vec::RawVecInner {{ ptr: NonNull::<u8> {{ pointer: {0x8 as *const u8} is !null }}, cap: core::num::niche_types::UsizeNoHighBit(0_usize is 0..=9223372036854775807), alloc: std::alloc::Global }});" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 55, 32, 61, 32, 82, 101, 115, 117, 108, 116, 58, 58, 60, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 44, 32, 84, 114, 121, 82, 101, 115, 101, 114, 118, 101, 69, 114, 114, 111, 114, 62, 58, 58, 79, 107, 40, 99, 111, 110, 115, 116, 32, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 32, 123, 123, 32, 112, 116, 114, 58, 32, 78, 111, 110, 78, 117, 108, 108, 58, 58, 60, 117, 56, 62, 32, 123, 123, 32, 112, 111, 105, 110, 116, 101, 114, 58, 32, 123, 48, 120, 56, 32, 97, 115, 32, 42, 99, 111, 110, 115, 116, 32, 117, 56, 125, 32, 105, 115, 32, 33, 110, 117, 108, 108, 32, 125, 125, 44, 32, 99, 97, 112, 58, 32, 99, 111, 114, 101, 58, 58, 110, 117, 109, 58, 58, 110, 105, 99, 104, 101, 95, 116, 121, 112, 101, 115, 58, 58, 85, 115, 105, 122, 101, 78, 111, 72, 105, 103, 104, 66, 105, 116, 40, 48, 95, 117, 115, 105, 122, 101, 32, 105, 115, 32, 48, 46, 46, 61, 57, 50, 50, 51, 51, 55, 50, 48, 51, 54, 56, 53, 52, 55, 55, 53, 56, 48, 55, 41, 44, 32, 97, 108, 108, 111, 99, 58, 32, 115, 116, 100, 58, 58, 97, 108, 108, 111, 99, 58, 58, 71, 108, 111, 98, 97, 108, 32, 125, 125, 41, 59] := by decide

theorem line_str_AND_c96_3 : MirFull.lineCodesOfStr "        goto -> bb65;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 54, 53, 59] := by decide

theorem line_str_AND_c96_4 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c96_5 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c96_6 : MirFull.lineCodesOfStr "    bb30: {" = [32, 32, 32, 32, 98, 98, 51, 48, 58, 32, 123] := by decide

theorem line_str_AND_c96_7 : MirFull.lineCodesOfStr "        StorageLive(_85);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 56, 53, 41, 59] := by decide

theorem line_str_AND_c96_8 : MirFull.lineCodesOfStr "        StorageLive(_102);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 48, 50, 41, 59] := by decide

theorem line_str_AND_c96_9 : MirFull.lineCodesOfStr "        _104 = alloc::alloc::__rust_no_alloc_shim_is_unstable_v2() -> [return: bb38, unwind unreachable];" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 48, 52, 32, 61, 32, 97, 108, 108, 111, 99, 58, 58, 97, 108, 108, 111, 99, 58, 58, 95, 95, 114, 117, 115, 116, 95, 110, 111, 95, 97, 108, 108, 111, 99, 95, 115, 104, 105, 109, 95, 105, 115, 95, 117, 110, 115, 116, 97, 98, 108, 101, 95, 118, 50, 40, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 51, 56, 44, 32, 117, 110, 119, 105, 110, 100, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 93, 59] := by decide

theorem line_str_AND_c96_10 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c96_11 : MirFull.lineCodesOfStr "" = [] := by decide

theorem chunk_str_map_AND_96 : (STRS_AND_96).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_96 := by
  simp only [STRS_AND_96, EXPECT_CODES_AND_96, List.map_cons, List.map_nil, line_str_AND_c96_0, line_str_AND_c96_1, line_str_AND_c96_2, line_str_AND_c96_3, line_str_AND_c96_4, line_str_AND_c96_5, line_str_AND_c96_6, line_str_AND_c96_7, line_str_AND_c96_8, line_str_AND_c96_9, line_str_AND_c96_10, line_str_AND_c96_11]

def STRS_AND_97 : List String := [
  "    bb31: {",
  "        _97 = std::intrinsics::cold_path() -> [return: bb32, unwind unreachable];",
  "    }",
  "",
  "    bb32: {",
  "        StorageDead(_93);",
  "        goto -> bb36;",
  "    }",
  "",
  "    bb33: {",
  "        StorageDead(_93);",
  "        StorageLive(_98);"
]

def EXPECT_CODES_AND_97 : List (List Nat) := [
  [32, 32, 32, 32, 98, 98, 51, 49, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 55, 32, 61, 32, 115, 116, 100, 58, 58, 105, 110, 116, 114, 105, 110, 115, 105, 99, 115, 58, 58, 99, 111, 108, 100, 95, 112, 97, 116, 104, 40, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 51, 50, 44, 32, 117, 110, 119, 105, 110, 100, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 50, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 51, 54, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 51, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 56, 41, 59]
]

theorem line_str_AND_c97_0 : MirFull.lineCodesOfStr "    bb31: {" = [32, 32, 32, 32, 98, 98, 51, 49, 58, 32, 123] := by decide

theorem line_str_AND_c97_1 : MirFull.lineCodesOfStr "        _97 = std::intrinsics::cold_path() -> [return: bb32, unwind unreachable];" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 55, 32, 61, 32, 115, 116, 100, 58, 58, 105, 110, 116, 114, 105, 110, 115, 105, 99, 115, 58, 58, 99, 111, 108, 100, 95, 112, 97, 116, 104, 40, 41, 32, 45, 62, 32, 91, 114, 101, 116, 117, 114, 110, 58, 32, 98, 98, 51, 50, 44, 32, 117, 110, 119, 105, 110, 100, 32, 117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101, 93, 59] := by decide

theorem line_str_AND_c97_2 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c97_3 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c97_4 : MirFull.lineCodesOfStr "    bb32: {" = [32, 32, 32, 32, 98, 98, 51, 50, 58, 32, 123] := by decide

theorem line_str_AND_c97_5 : MirFull.lineCodesOfStr "        StorageDead(_93);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 51, 41, 59] := by decide

theorem line_str_AND_c97_6 : MirFull.lineCodesOfStr "        goto -> bb36;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 51, 54, 59] := by decide

theorem line_str_AND_c97_7 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c97_8 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c97_9 : MirFull.lineCodesOfStr "    bb33: {" = [32, 32, 32, 32, 98, 98, 51, 51, 58, 32, 123] := by decide

theorem line_str_AND_c97_10 : MirFull.lineCodesOfStr "        StorageDead(_93);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 51, 41, 59] := by decide

theorem line_str_AND_c97_11 : MirFull.lineCodesOfStr "        StorageLive(_98);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 57, 56, 41, 59] := by decide

theorem chunk_str_map_AND_97 : (STRS_AND_97).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_97 := by
  simp only [STRS_AND_97, EXPECT_CODES_AND_97, List.map_cons, List.map_nil, line_str_AND_c97_0, line_str_AND_c97_1, line_str_AND_c97_2, line_str_AND_c97_3, line_str_AND_c97_4, line_str_AND_c97_5, line_str_AND_c97_6, line_str_AND_c97_7, line_str_AND_c97_8, line_str_AND_c97_9, line_str_AND_c97_10, line_str_AND_c97_11]

end MirAlloc
