import MirStrCore
import MirAllocStrAnd13_Part02

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc
def STRS_AND_128 : List String := [
  "        StorageDead(_76);",
  "        _12 = Vec::<u64> { buf: move _75, len: const 0_usize };",
  "        StorageDead(_75);",
  "        StorageDead(_13);",
  "        _55 = const true;",
  "        _11 = std::option::Option::<Vec<u64>>::Some(move _12);",
  "        StorageDead(_12);",
  "        goto -> bb6;",
  "    }",
  "}"
]

def EXPECT_CODES_AND_128 : List (List Nat) := [
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 54, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 50, 32, 61, 32, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 32, 123, 32, 98, 117, 102, 58, 32, 109, 111, 118, 101, 32, 95, 55, 53, 44, 32, 108, 101, 110, 58, 32, 99, 111, 110, 115, 116, 32, 48, 95, 117, 115, 105, 122, 101, 32, 125, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 53, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 51, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 53, 32, 61, 32, 99, 111, 110, 115, 116, 32, 116, 114, 117, 101, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 49, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 83, 111, 109, 101, 40, 109, 111, 118, 101, 32, 95, 49, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 50, 41, 59],
  [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 54, 59],
  [32, 32, 32, 32, 125],
  [125]
]

theorem line_str_AND_c128_0 : MirFull.lineCodesOfStr "        StorageDead(_76);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 54, 41, 59] := by decide

theorem line_str_AND_c128_1 : MirFull.lineCodesOfStr "        _12 = Vec::<u64> { buf: move _75, len: const 0_usize };" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 50, 32, 61, 32, 86, 101, 99, 58, 58, 60, 117, 54, 52, 62, 32, 123, 32, 98, 117, 102, 58, 32, 109, 111, 118, 101, 32, 95, 55, 53, 44, 32, 108, 101, 110, 58, 32, 99, 111, 110, 115, 116, 32, 48, 95, 117, 115, 105, 122, 101, 32, 125, 59] := by decide

theorem line_str_AND_c128_2 : MirFull.lineCodesOfStr "        StorageDead(_75);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 55, 53, 41, 59] := by decide

theorem line_str_AND_c128_3 : MirFull.lineCodesOfStr "        StorageDead(_13);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 51, 41, 59] := by decide

theorem line_str_AND_c128_4 : MirFull.lineCodesOfStr "        _55 = const true;" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 53, 53, 32, 61, 32, 99, 111, 110, 115, 116, 32, 116, 114, 117, 101, 59] := by decide

theorem line_str_AND_c128_5 : MirFull.lineCodesOfStr "        _11 = std::option::Option::<Vec<u64>>::Some(move _12);" = [32, 32, 32, 32, 32, 32, 32, 32, 95, 49, 49, 32, 61, 32, 115, 116, 100, 58, 58, 111, 112, 116, 105, 111, 110, 58, 58, 79, 112, 116, 105, 111, 110, 58, 58, 60, 86, 101, 99, 60, 117, 54, 52, 62, 62, 58, 58, 83, 111, 109, 101, 40, 109, 111, 118, 101, 32, 95, 49, 50, 41, 59] := by decide

theorem line_str_AND_c128_6 : MirFull.lineCodesOfStr "        StorageDead(_12);" = [32, 32, 32, 32, 32, 32, 32, 32, 83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40, 95, 49, 50, 41, 59] := by decide

theorem line_str_AND_c128_7 : MirFull.lineCodesOfStr "        goto -> bb6;" = [32, 32, 32, 32, 32, 32, 32, 32, 103, 111, 116, 111, 32, 45, 62, 32, 98, 98, 54, 59] := by decide

theorem line_str_AND_c128_8 : MirFull.lineCodesOfStr "    }" = [32, 32, 32, 32, 125] := by decide

theorem line_str_AND_c128_9 : MirFull.lineCodesOfStr "}" = [125] := by decide

theorem chunk_str_map_AND_128 : (STRS_AND_128).map MirFull.lineCodesOfStr = EXPECT_CODES_AND_128 := by
  simp only [STRS_AND_128, EXPECT_CODES_AND_128, List.map_cons, List.map_nil, line_str_AND_c128_0, line_str_AND_c128_1, line_str_AND_c128_2, line_str_AND_c128_3, line_str_AND_c128_4, line_str_AND_c128_5, line_str_AND_c128_6, line_str_AND_c128_7, line_str_AND_c128_8, line_str_AND_c128_9]

end MirAlloc
