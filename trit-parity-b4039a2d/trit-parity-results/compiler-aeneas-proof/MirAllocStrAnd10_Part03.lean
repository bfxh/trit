import MirStrCore
import MirAllocStrAnd10_Part02

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_AND_98 : List String := [
  "        _98 = Le(copy _96, const 9223372036854775800_usize);",
  "        switchInt(move _98) -> [0: bb35, otherwise: bb34];",
  "    }",
  "",
  "    bb34: {",
  "        _99 = Layout { size: copy _96, align: const std::mem::Alignment {{ _inner_repr_trick: mem::alignment::AlignmentEnum::_Align1Shl3 }} };",
  "        StorageDead(_98);",
  "        switchInt(copy _96) -> [0: bb29, otherwise: bb30];",
  "    }",
  "",
  "    bb35: {",
  "        StorageDead(_98);"
]

def EXPECT_CODES_AND_98 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 56, 32, 61, 32, 76, 101, 40, 99, 111, 112, 121, 32, 95, 57, 54, 44, 32, 99, 111, 110, 115, 116, 32, 57, 50, 50, 51, 51, 55, 50, 48, 51, 54, 56, 53, 52, 55, 55, 53, 56, 48, 48, 95, 117, 115, 105, 122, 101, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 57, 56, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 51, 53, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 51, 52, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 52, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 57, 32, 61, 32, 76, 97, 121, 111, 117, 116, 32, 123, 32, 115, 105, 122, 101, 58, 32, 99, 111, 112, 121, 32, 95, 57, 54, 44, 32, 97, 108, 105, 103, 110, 58, 32, 99, 111, 110, 115, 116, 32, 115, 116, 100, 58, 58, 109, 101, 109, 58, 58, 65, 108, 105, 103, 110, 109, 101, 110, 116, 32, 123, 123, 32, 95, 105, 110, 110, 101, 114, 95, 114, 101, 112, 114, 95, 116, 114, 105, 99, 107, 58, 32, 109, 101, 109, 58, 58, 97, 108, 105, 103, 110, 109, 101, 110, 116, 58, 58, 65, 108, 105, 103, 110, 109, 101, 110, 116, 69, 110, 117, 109, 58, 58, 95, 65, 108, 105, 103, 110, 49, 83, 104, 108, 51, 32, 125, 125, 32, 125, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 56, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 99, 111, 112, 121, 32, 95, 57, 54, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 50, 57, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 51, 48, 93, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 53, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 56, 41, 59]
]

theorem line_str_AND_c98_0 : MirFull.lineCodesOfStr "        _98 = Le(copy _96, const 9223372036854775800_usize);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 56, 32, 61, 32, 76, 101, 40, 99, 111, 112, 121, 32, 95, 57, 54, 44, 32, 99, 111, 110, 115, 116, 32, 57, 50, 50, 51, 51, 55, 50, 48, 51, 54, 56, 53, 52, 55, 55, 53, 56, 48, 48, 95, 117, 115, 105, 122, 101, 41, 59] := by decide

theorem line_str_AND_c98_1 : MirFull.lineCodesOfStr "        switchInt(move _98) -> [0: bb35, otherwise: bb34];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 109, 111, 118, 101, 32, 95, 57, 56, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 51, 53, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 51, 52, 93, 59] := by decide

theorem line_str_AND_c98_2 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c98_3 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c98_4 : MirFull.lineCodesOfStr "    bb34: {" = [32, 32, 32, 32, 98, 98, 51, 52, 58, 32, 123] := by decide

theorem line_str_AND_c98_5 : MirFull.lineCodesOfStr "        _99 = Layout { size: copy _96, align: const std::mem::Alignment {{ _inner_repr_trick: mem::alignment::AlignmentEnum::_Align1Shl3 }} };" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 57, 57, 32, 61, 32, 76, 97, 121, 111, 117, 116, 32, 123, 32, 115, 105, 122, 101, 58, 32, 99, 111, 112, 121, 32, 95, 57, 54, 44, 32, 97, 108, 105, 103, 110, 58, 32, 99, 111, 110, 115, 116, 32, 115, 116, 100, 58, 58, 109, 101, 109, 58, 58, 65, 108, 105, 103, 110, 109, 101, 110, 116, 32, 123, 123, 32, 95, 105, 110, 110, 101, 114, 95, 114, 101, 112, 114, 95, 116, 114, 105, 99, 107, 58, 32, 109, 101, 109, 58, 58, 97, 108, 105, 103, 110, 109, 101, 110, 116, 58, 58, 65, 108, 105, 103, 110, 109, 101, 110, 116, 69, 110, 117, 109, 58, 58, 95, 65, 108, 105, 103, 110, 49, 83, 104, 108, 51, 32, 125, 125, 32, 125, 59] := by decide

theorem line_str_AND_c98_6 : MirFull.lineCodesOfStr "        StorageDead(_98);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 56, 41, 59] := by decide

theorem line_str_AND_c98_7 : MirFull.lineCodesOfStr "        switchInt(copy _96) -> [0: bb29, otherwise: bb30];" = [32, 32, 32, 32, 32, 32, 32, 32, 115, 119, 105, 116, 99, 104, 73, 110, 116, 40, 99, 111, 112, 121, 32, 95, 57, 54, 41, 32, 45, 62, 32, 91, 48, 58, 32, 98, 98, 50, 57, 44, 32, 111, 116, 104, 101, 114, 119, 105, 115, 101, 58, 32, 98, 98, 51, 48, 93, 59] := by decide

theorem line_str_AND_c98_8 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c98_9 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c98_10 : MirFull.lineCodesOfStr "    bb35: {" = [32, 32, 32, 32, 98, 98, 51, 53, 58, 32, 123] := by decide

theorem line_str_AND_c98_11 : MirFull.lineCodesOfStr "        StorageDead(_98);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 57, 56, 41, 59] := by decide

theorem chunk_str_map_AND_98 : (STRS_AND_98).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_98 := by
  simp only [STRS_AND_98, EXPECT_CODES_AND_98, List.map_cons, List.map_nil, line_str_AND_c98_0, line_str_AND_c98_1, line_str_AND_c98_2, line_str_AND_c98_3, line_str_AND_c98_4, line_str_AND_c98_5, line_str_AND_c98_6, line_str_AND_c98_7, line_str_AND_c98_8, line_str_AND_c98_9, line_str_AND_c98_10, line_str_AND_c98_11]

def STRS_AND_99 : List String := [
  "        goto -> bb36;",
  "    }",
  "",
  "    bb36: {",
  "        _77 = Result::<alloc::raw_vec::RawVecInner, TryReserveError>::Err(const TryReserveError {{ kind: CapacityOverflow }});",
  "        goto -> bb64;",
  "    }",
  "",
  "    bb37: {",
  "        StorageLive(_105);",
  "        StorageLive(_107);",
  "        _107 = copy _102 as usize (Transmute);"
]

def EXPECT_CODES_AND_99 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 51, 54, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 54, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 55, 32, 61, 32, 82, 101, 115, 117, 108, 116, 58, 58, 60, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 44, 32, 84, 114, 121, 82, 101, 115, 101, 114, 118, 101, 69, 114, 114, 111, 114, 62, 58, 58, 69, 114, 114, 40, 99, 111, 110, 115, 116, 32, 84, 114, 121, 82, 101, 115, 101, 114, 118, 101, 69, 114, 114, 111, 114, 32, 123, 123, 32, 107, 105, 110, 100, 58, 32, 67, 97, 112, 97, 99, 105, 116, 121, 79, 118, 101, 114, 102, 108, 111, 119, 32, 125, 125, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 54, 52, 59],
  [32, 32, 32, 32, 125],
  [],
  [32, 32, 32, 32, 98, 98, 51, 55, 58, 32, 123],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 48, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 48, 55, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 48, 55, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 48, 50, 32, 97, 115, 32, 117, 115, 105, 122, 101, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59]
]

theorem line_str_AND_c99_0 : MirFull.lineCodesOfStr "        goto -> bb36;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 51, 54, 59] := by decide

theorem line_str_AND_c99_1 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c99_2 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c99_3 : MirFull.lineCodesOfStr "    bb36: {" = [32, 32, 32, 32, 98, 98, 51, 54, 58, 32, 123] := by decide

theorem line_str_AND_c99_4 : MirFull.lineCodesOfStr "        _77 = Result::<alloc::raw_vec::RawVecInner, TryReserveError>::Err(const TryReserveError {{ kind: CapacityOverflow }});" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 55, 55, 32, 61, 32, 82, 101, 115, 117, 108, 116, 58, 58, 60, 97, 108, 108, 111, 99, 58, 58, 114, 97, 119, 95, 118, 101, 99, 58, 58, 82, 97, 119, 86, 101, 99, 73, 110, 110, 101, 114, 44, 32, 84, 114, 121, 82, 101, 115, 101, 114, 118, 101, 69, 114, 114, 111, 114, 62, 58, 58, 69, 114, 114, 40, 99, 111, 110, 115, 116, 32, 84, 114, 121, 82, 101, 115, 101, 114, 118, 101, 69, 114, 114, 111, 114, 32, 123, 123, 32, 107, 105, 110, 100, 58, 32, 67, 97, 112, 97, 99, 105, 116, 121, 79, 118, 101, 114, 102, 108, 111, 119, 32, 125, 125, 41, 59] := by decide

theorem line_str_AND_c99_5 : MirFull.lineCodesOfStr "        goto -> bb64;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 54, 52, 59] := by decide

theorem line_str_AND_c99_6 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c99_7 : MirFull.lineCodesOfStr "" = [] := by decide

theorem line_str_AND_c99_8 : MirFull.lineCodesOfStr "    bb37: {" = [32, 32, 32, 32, 98, 98, 51, 55, 58, 32, 123] := by decide

theorem line_str_AND_c99_9 : MirFull.lineCodesOfStr "        StorageLive(_105);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 48, 53, 41, 59] := by decide

theorem line_str_AND_c99_10 : MirFull.lineCodesOfStr "        StorageLive(_107);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40, 95, 49, 48, 55, 41, 59] := by decide

theorem line_str_AND_c99_11 : MirFull.lineCodesOfStr "        _107 = copy _102 as usize (Transmute);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 48, 55, 32, 61, 32, 99, 111, 112, 121, 32, 95, 49, 48, 50, 32, 97, 115, 32, 117, 115, 105, 122, 101, 32, 40, 84, 114, 97, 110, 115, 109, 117, 116, 101, 41, 59] := by decide

theorem chunk_str_map_AND_99 : (STRS_AND_99).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_99 := by
  simp only [STRS_AND_99, EXPECT_CODES_AND_99, List.map_cons, List.map_nil, line_str_AND_c99_0, line_str_AND_c99_1, line_str_AND_c99_2, line_str_AND_c99_3, line_str_AND_c99_4, line_str_AND_c99_5, line_str_AND_c99_6, line_str_AND_c99_7, line_str_AND_c99_8, line_str_AND_c99_9, line_str_AND_c99_10, line_str_AND_c99_11]

end MirAlloc
