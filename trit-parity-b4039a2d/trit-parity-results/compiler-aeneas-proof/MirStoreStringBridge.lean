import MirStoreNotChunks
import MirWholeStringBridge
import MirStoreStrBatch1
import MirStoreStrBatch2
import MirStoreStrBatch3
import MirStoreStrBatch4

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 200000
set_option maxHeartbeats 100000000

namespace MirStore

/-- All 473 physical lines of the pure-LF `.mir` slice as `String` literals. -/
def ALL_PHYS_STR_NOT : List String := STRS_NOT_0 ++ (STRS_NOT_1 ++ (STRS_NOT_2 ++ (STRS_NOT_3 ++ (STRS_NOT_4 ++ (STRS_NOT_5 ++ (STRS_NOT_6 ++ (STRS_NOT_7 ++ (STRS_NOT_8 ++ (STRS_NOT_9 ++ (STRS_NOT_10 ++ (STRS_NOT_11 ++ (STRS_NOT_12 ++ (STRS_NOT_13 ++ (STRS_NOT_14 ++ (STRS_NOT_15 ++ (STRS_NOT_16 ++ (STRS_NOT_17 ++ (STRS_NOT_18 ++ (STRS_NOT_19 ++ (STRS_NOT_20 ++ (STRS_NOT_21 ++ (STRS_NOT_22 ++ (STRS_NOT_23 ++ (STRS_NOT_24 ++ (STRS_NOT_25 ++ (STRS_NOT_26 ++ (STRS_NOT_27 ++ (STRS_NOT_28 ++ (STRS_NOT_29 ++ (STRS_NOT_30 ++ (STRS_NOT_31 ++ (STRS_NOT_32 ++ (STRS_NOT_33 ++ (STRS_NOT_34 ++ (STRS_NOT_35 ++ (STRS_NOT_36 ++ (STRS_NOT_37 ++ (STRS_NOT_38 ++ (STRS_NOT_39)))))))))))))))))))))))))))))))))))))))

/-- `List String` entry for the store fragment on `not`. -/
def parseMirStoreStringLines (fid : Nat) (ls : List String) : Option Func :=
  parseMirStoreLines fid (ls.map MirFull.lineCodesOfStr)

/-- Whole-`String` entry for the store fragment on `not`: splits the single `String` internally via
`MirFull.splitCodesNL` on character codes before parsing. -/
def parseMirStoreWholeString (fid : Nat) (raw : String) : Option Func :=
  parseMirStoreLines fid (MirFull.splitCodesNL (MirFull.lineCodesOfStr raw))

/-- Universal symbolic internal line-splitting lemma for the store parser on any joined `List String`
whose lines contain no newline code `10`. -/
theorem parseMirStoreWholeString_join_generic (fid : Nat) (ls : List String)
    (hno : ∀ l, l ∈ ls.map MirFull.lineCodesOfStr → (10 : Nat) ∉ l) :
    parseMirStoreWholeString fid (MirFull.joinLinesWithNl ls) =
      parseMirStoreLines fid ((ls.map MirFull.lineCodesOfStr) ++ [[]]) := by
  simp only [parseMirStoreWholeString, MirFull.joinLinesWithNl_toCodes, MirFull.splitCodesNL_flattenWithNl _ hno]

theorem all_phys_str_map_eq : ALL_PHYS_STR_NOT.map MirFull.lineCodesOfStr = EXPECT_CODES_NOT_0 ++ (EXPECT_CODES_NOT_1 ++ (EXPECT_CODES_NOT_2 ++ (EXPECT_CODES_NOT_3 ++ (EXPECT_CODES_NOT_4 ++ (EXPECT_CODES_NOT_5 ++ (EXPECT_CODES_NOT_6 ++ (EXPECT_CODES_NOT_7 ++ (EXPECT_CODES_NOT_8 ++ (EXPECT_CODES_NOT_9 ++ (EXPECT_CODES_NOT_10 ++ (EXPECT_CODES_NOT_11 ++ (EXPECT_CODES_NOT_12 ++ (EXPECT_CODES_NOT_13 ++ (EXPECT_CODES_NOT_14 ++ (EXPECT_CODES_NOT_15 ++ (EXPECT_CODES_NOT_16 ++ (EXPECT_CODES_NOT_17 ++ (EXPECT_CODES_NOT_18 ++ (EXPECT_CODES_NOT_19 ++ (EXPECT_CODES_NOT_20 ++ (EXPECT_CODES_NOT_21 ++ (EXPECT_CODES_NOT_22 ++ (EXPECT_CODES_NOT_23 ++ (EXPECT_CODES_NOT_24 ++ (EXPECT_CODES_NOT_25 ++ (EXPECT_CODES_NOT_26 ++ (EXPECT_CODES_NOT_27 ++ (EXPECT_CODES_NOT_28 ++ (EXPECT_CODES_NOT_29 ++ (EXPECT_CODES_NOT_30 ++ (EXPECT_CODES_NOT_31 ++ (EXPECT_CODES_NOT_32 ++ (EXPECT_CODES_NOT_33 ++ (EXPECT_CODES_NOT_34 ++ (EXPECT_CODES_NOT_35 ++ (EXPECT_CODES_NOT_36 ++ (EXPECT_CODES_NOT_37 ++ (EXPECT_CODES_NOT_38 ++ (EXPECT_CODES_NOT_39))))))))))))))))))))))))))))))))))))))) := by
  simp only [ALL_PHYS_STR_NOT, List.map_append, chunk_str_map_NOT_0, chunk_str_map_NOT_1, chunk_str_map_NOT_2, chunk_str_map_NOT_3, chunk_str_map_NOT_4, chunk_str_map_NOT_5, chunk_str_map_NOT_6, chunk_str_map_NOT_7, chunk_str_map_NOT_8, chunk_str_map_NOT_9, chunk_str_map_NOT_10, chunk_str_map_NOT_11, chunk_str_map_NOT_12, chunk_str_map_NOT_13, chunk_str_map_NOT_14, chunk_str_map_NOT_15, chunk_str_map_NOT_16, chunk_str_map_NOT_17, chunk_str_map_NOT_18, chunk_str_map_NOT_19, chunk_str_map_NOT_20, chunk_str_map_NOT_21, chunk_str_map_NOT_22, chunk_str_map_NOT_23, chunk_str_map_NOT_24, chunk_str_map_NOT_25, chunk_str_map_NOT_26, chunk_str_map_NOT_27, chunk_str_map_NOT_28, chunk_str_map_NOT_29, chunk_str_map_NOT_30, chunk_str_map_NOT_31, chunk_str_map_NOT_32, chunk_str_map_NOT_33, chunk_str_map_NOT_34, chunk_str_map_NOT_35, chunk_str_map_NOT_36, chunk_str_map_NOT_37, chunk_str_map_NOT_38, chunk_str_map_NOT_39]

theorem ec_concat_append_nil_eq : (EXPECT_CODES_NOT_0 ++ (EXPECT_CODES_NOT_1 ++ (EXPECT_CODES_NOT_2 ++ (EXPECT_CODES_NOT_3 ++ (EXPECT_CODES_NOT_4 ++ (EXPECT_CODES_NOT_5 ++ (EXPECT_CODES_NOT_6 ++ (EXPECT_CODES_NOT_7 ++ (EXPECT_CODES_NOT_8 ++ (EXPECT_CODES_NOT_9 ++ (EXPECT_CODES_NOT_10 ++ (EXPECT_CODES_NOT_11 ++ (EXPECT_CODES_NOT_12 ++ (EXPECT_CODES_NOT_13 ++ (EXPECT_CODES_NOT_14 ++ (EXPECT_CODES_NOT_15 ++ (EXPECT_CODES_NOT_16 ++ (EXPECT_CODES_NOT_17 ++ (EXPECT_CODES_NOT_18 ++ (EXPECT_CODES_NOT_19 ++ (EXPECT_CODES_NOT_20 ++ (EXPECT_CODES_NOT_21 ++ (EXPECT_CODES_NOT_22 ++ (EXPECT_CODES_NOT_23 ++ (EXPECT_CODES_NOT_24 ++ (EXPECT_CODES_NOT_25 ++ (EXPECT_CODES_NOT_26 ++ (EXPECT_CODES_NOT_27 ++ (EXPECT_CODES_NOT_28 ++ (EXPECT_CODES_NOT_29 ++ (EXPECT_CODES_NOT_30 ++ (EXPECT_CODES_NOT_31 ++ (EXPECT_CODES_NOT_32 ++ (EXPECT_CODES_NOT_33 ++ (EXPECT_CODES_NOT_34 ++ (EXPECT_CODES_NOT_35 ++ (EXPECT_CODES_NOT_36 ++ (EXPECT_CODES_NOT_37 ++ (EXPECT_CODES_NOT_38 ++ (EXPECT_CODES_NOT_39)))))))))))))))))))))))))))))))))))))))) ++ [[]] = ALL_LINES_NOT := by decide

theorem phys_str_map_append_nil_eq :
    (ALL_PHYS_STR_NOT.map MirFull.lineCodesOfStr) ++ [[]] = ALL_LINES_NOT := by
  rw [all_phys_str_map_eq]
  exact ec_concat_append_nil_eq

theorem all_lines_not_no_nl : ∀ l, l ∈ ALL_LINES_NOT → (10 : Nat) ∉ l := by decide

/-- Full `List String` input including the final empty element after trailing newline (`474` elements). -/
def ALL_STR_FULL_NOT : List String := ALL_PHYS_STR_NOT ++ [""]

theorem all_str_full_not_map_eq : ALL_STR_FULL_NOT.map MirFull.lineCodesOfStr = ALL_LINES_NOT := by
  simp only [ALL_STR_FULL_NOT, List.map_append, all_phys_str_map_eq, List.map_cons, List.map_nil]
  have he : MirFull.lineCodesOfStr "" = [] := by
    simp only [MirFull.lineCodesOfStr, MirFull.empty_codes_eq]
  rw [he]
  exact ec_concat_append_nil_eq

theorem parse_mir_store_not_string_ok : parseMirStoreStringLines 5000 ALL_STR_FULL_NOT = some NOT_FN := by
  rw [parseMirStoreStringLines, all_str_full_not_map_eq]
  exact parse_mir_store_not_lines_ok

/-- Single `String` built by joining the 473 physical lines with `\n` after each line (pure-LF file content). -/
def RAW_WHOLE_NOT_STR : String := MirFull.joinLinesWithNl ALL_PHYS_STR_NOT

theorem parse_mir_store_not_whole_string_ok :
    parseMirStoreWholeString 5000 RAW_WHOLE_NOT_STR = some NOT_FN := by
  have hno : ∀ l, l ∈ ALL_PHYS_STR_NOT.map MirFull.lineCodesOfStr → (10 : Nat) ∉ l := by
    intro l hl
    apply all_lines_not_no_nl l
    rw [← phys_str_map_append_nil_eq]
    exact List.mem_append_left _ hl
  have hg := parseMirStoreWholeString_join_generic 5000 ALL_PHYS_STR_NOT hno
  rw [phys_str_map_append_nil_eq] at hg
  rw [RAW_WHOLE_NOT_STR, hg]
  exact parse_mir_store_not_lines_ok

end MirStore
