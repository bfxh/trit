import MirAllocStringBridgeCommon
import MirAllocChunksAll
import MirAllocStrRepl1
import MirAllocStrRepl2
import MirAllocStrRepl3

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc

theorem ceq_REPL_0 : C_REPL_0 = EXPECT_CODES_REPL_0 := by rfl
theorem ceq_REPL_1 : C_REPL_1 = EXPECT_CODES_REPL_1 := by rfl
theorem ceq_REPL_2 : C_REPL_2 = EXPECT_CODES_REPL_2 := by rfl
theorem ceq_REPL_3 : C_REPL_3 = EXPECT_CODES_REPL_3 := by rfl
theorem ceq_REPL_4 : C_REPL_4 = EXPECT_CODES_REPL_4 := by rfl
theorem ceq_REPL_5 : C_REPL_5 = EXPECT_CODES_REPL_5 := by rfl
theorem ceq_REPL_6 : C_REPL_6 = EXPECT_CODES_REPL_6 := by rfl
theorem ceq_REPL_7 : C_REPL_7 = EXPECT_CODES_REPL_7 := by rfl
theorem ceq_REPL_8 : C_REPL_8 = EXPECT_CODES_REPL_8 := by rfl
theorem ceq_REPL_9 : C_REPL_9 = EXPECT_CODES_REPL_9 := by rfl
theorem ceq_REPL_10 : C_REPL_10 = EXPECT_CODES_REPL_10 := by rfl
theorem ceq_REPL_11 : C_REPL_11 = EXPECT_CODES_REPL_11 := by rfl
theorem ceq_REPL_12 : C_REPL_12 = EXPECT_CODES_REPL_12 := by rfl
theorem ceq_REPL_13 : C_REPL_13 = EXPECT_CODES_REPL_13 := by rfl
theorem ceq_REPL_14 : C_REPL_14 = EXPECT_CODES_REPL_14 := by rfl
theorem ceq_REPL_15 : C_REPL_15 = EXPECT_CODES_REPL_15 := by rfl
theorem ceq_REPL_16 : C_REPL_16 = EXPECT_CODES_REPL_16 := by rfl
theorem ceq_REPL_17 : C_REPL_17 = EXPECT_CODES_REPL_17 := by rfl
theorem ceq_REPL_18 : C_REPL_18 = EXPECT_CODES_REPL_18 := by rfl
theorem ceq_REPL_19 : C_REPL_19 = EXPECT_CODES_REPL_19 := by rfl
theorem ceq_REPL_20 : C_REPL_20 = EXPECT_CODES_REPL_20 := by rfl
theorem ceq_REPL_21 : C_REPL_21 = EXPECT_CODES_REPL_21 := by rfl
theorem ceq_REPL_22 : C_REPL_22 = EXPECT_CODES_REPL_22 ++ [[]] := by rfl

/-- All 274 physical lines of the pure-LF `repl` MIR slice as `String` literals. -/
def ALL_PHYS_STR_REPL : List String := STRS_REPL_0 ++ (STRS_REPL_1 ++ (STRS_REPL_2 ++ (STRS_REPL_3 ++ (STRS_REPL_4 ++ (STRS_REPL_5 ++ (STRS_REPL_6 ++ (STRS_REPL_7 ++ (STRS_REPL_8 ++ (STRS_REPL_9 ++ (STRS_REPL_10 ++ (STRS_REPL_11 ++ (STRS_REPL_12 ++ (STRS_REPL_13 ++ (STRS_REPL_14 ++ (STRS_REPL_15 ++ (STRS_REPL_16 ++ (STRS_REPL_17 ++ (STRS_REPL_18 ++ (STRS_REPL_19 ++ (STRS_REPL_20 ++ (STRS_REPL_21 ++ (STRS_REPL_22))))))))))))))))))))))

theorem all_phys_str_map_mirfull_REPL : ALL_PHYS_STR_REPL.map MirFull.lineCodesOfStr = EXPECT_CODES_REPL_0 ++ (EXPECT_CODES_REPL_1 ++ (EXPECT_CODES_REPL_2 ++ (EXPECT_CODES_REPL_3 ++ (EXPECT_CODES_REPL_4 ++ (EXPECT_CODES_REPL_5 ++ (EXPECT_CODES_REPL_6 ++ (EXPECT_CODES_REPL_7 ++ (EXPECT_CODES_REPL_8 ++ (EXPECT_CODES_REPL_9 ++ (EXPECT_CODES_REPL_10 ++ (EXPECT_CODES_REPL_11 ++ (EXPECT_CODES_REPL_12 ++ (EXPECT_CODES_REPL_13 ++ (EXPECT_CODES_REPL_14 ++ (EXPECT_CODES_REPL_15 ++ (EXPECT_CODES_REPL_16 ++ (EXPECT_CODES_REPL_17 ++ (EXPECT_CODES_REPL_18 ++ (EXPECT_CODES_REPL_19 ++ (EXPECT_CODES_REPL_20 ++ (EXPECT_CODES_REPL_21 ++ (EXPECT_CODES_REPL_22)))))))))))))))))))))) := by
  simp only [ALL_PHYS_STR_REPL, List.map_append, chunk_str_map_REPL_0, chunk_str_map_REPL_1, chunk_str_map_REPL_2, chunk_str_map_REPL_3, chunk_str_map_REPL_4, chunk_str_map_REPL_5, chunk_str_map_REPL_6, chunk_str_map_REPL_7, chunk_str_map_REPL_8, chunk_str_map_REPL_9, chunk_str_map_REPL_10, chunk_str_map_REPL_11, chunk_str_map_REPL_12, chunk_str_map_REPL_13, chunk_str_map_REPL_14, chunk_str_map_REPL_15, chunk_str_map_REPL_16, chunk_str_map_REPL_17, chunk_str_map_REPL_18, chunk_str_map_REPL_19, chunk_str_map_REPL_20, chunk_str_map_REPL_21, chunk_str_map_REPL_22]

theorem all_phys_str_map_REPL : ALL_PHYS_STR_REPL.map MirAlloc.lineCodesOfStr = EXPECT_CODES_REPL_0 ++ (EXPECT_CODES_REPL_1 ++ (EXPECT_CODES_REPL_2 ++ (EXPECT_CODES_REPL_3 ++ (EXPECT_CODES_REPL_4 ++ (EXPECT_CODES_REPL_5 ++ (EXPECT_CODES_REPL_6 ++ (EXPECT_CODES_REPL_7 ++ (EXPECT_CODES_REPL_8 ++ (EXPECT_CODES_REPL_9 ++ (EXPECT_CODES_REPL_10 ++ (EXPECT_CODES_REPL_11 ++ (EXPECT_CODES_REPL_12 ++ (EXPECT_CODES_REPL_13 ++ (EXPECT_CODES_REPL_14 ++ (EXPECT_CODES_REPL_15 ++ (EXPECT_CODES_REPL_16 ++ (EXPECT_CODES_REPL_17 ++ (EXPECT_CODES_REPL_18 ++ (EXPECT_CODES_REPL_19 ++ (EXPECT_CODES_REPL_20 ++ (EXPECT_CODES_REPL_21 ++ (EXPECT_CODES_REPL_22)))))))))))))))))))))) :=
  (map_lcl_eq_map_mirfull ALL_PHYS_STR_REPL).trans all_phys_str_map_mirfull_REPL

theorem exp_chain_eq_all_codes_REPL : (EXPECT_CODES_REPL_0 ++ (EXPECT_CODES_REPL_1 ++ (EXPECT_CODES_REPL_2 ++ (EXPECT_CODES_REPL_3 ++ (EXPECT_CODES_REPL_4 ++ (EXPECT_CODES_REPL_5 ++ (EXPECT_CODES_REPL_6 ++ (EXPECT_CODES_REPL_7 ++ (EXPECT_CODES_REPL_8 ++ (EXPECT_CODES_REPL_9 ++ (EXPECT_CODES_REPL_10 ++ (EXPECT_CODES_REPL_11 ++ (EXPECT_CODES_REPL_12 ++ (EXPECT_CODES_REPL_13 ++ (EXPECT_CODES_REPL_14 ++ (EXPECT_CODES_REPL_15 ++ (EXPECT_CODES_REPL_16 ++ (EXPECT_CODES_REPL_17 ++ (EXPECT_CODES_REPL_18 ++ (EXPECT_CODES_REPL_19 ++ (EXPECT_CODES_REPL_20 ++ (EXPECT_CODES_REPL_21 ++ (EXPECT_CODES_REPL_22))))))))))))))))))))))) ++ [[]] = ALL_CODES_REPL := by
  unfold ALL_CODES_REPL
  rw [ceq_REPL_0, ceq_REPL_1, ceq_REPL_2, ceq_REPL_3, ceq_REPL_4, ceq_REPL_5, ceq_REPL_6, ceq_REPL_7, ceq_REPL_8, ceq_REPL_9, ceq_REPL_10, ceq_REPL_11, ceq_REPL_12, ceq_REPL_13, ceq_REPL_14, ceq_REPL_15, ceq_REPL_16, ceq_REPL_17, ceq_REPL_18, ceq_REPL_19, ceq_REPL_20, ceq_REPL_21, ceq_REPL_22]
  simp only [List.append_assoc]

theorem phys_str_map_mirfull_append_nil_eq_REPL : (ALL_PHYS_STR_REPL.map MirFull.lineCodesOfStr) ++ [[]] = ALL_CODES_REPL :=
  (congrArg (fun l => l ++ [[]]) all_phys_str_map_mirfull_REPL).trans exp_chain_eq_all_codes_REPL

theorem phys_str_map_append_nil_eq_REPL : (ALL_PHYS_STR_REPL.map MirAlloc.lineCodesOfStr) ++ [[]] = ALL_CODES_REPL := by
  exact (congrArg (fun l => l ++ [[]]) all_phys_str_map_REPL).trans exp_chain_eq_all_codes_REPL

theorem all_codes_no_nl_bool_REPL : allNoNlB ALL_CODES_REPL = true := by decide
theorem all_lines_no_nl_REPL : ∀ l, l ∈ ALL_CODES_REPL → (10 : Nat) ∉ l := allNoNlB_true_mem _ all_codes_no_nl_bool_REPL

def ALL_STR_FULL_REPL : List String := ALL_PHYS_STR_REPL ++ [""]

theorem all_str_full_map_mirfull_eq_REPL : ALL_STR_FULL_REPL.map MirFull.lineCodesOfStr = ALL_CODES_REPL := by
  have h1 : ALL_STR_FULL_REPL.map MirFull.lineCodesOfStr = (ALL_PHYS_STR_REPL ++ [""]).map MirFull.lineCodesOfStr :=
    congrArg (List.map MirFull.lineCodesOfStr) (rfl : ALL_STR_FULL_REPL = ALL_PHYS_STR_REPL ++ [""])
  have h2 : (ALL_PHYS_STR_REPL ++ [""]).map MirFull.lineCodesOfStr =
      (ALL_PHYS_STR_REPL.map MirFull.lineCodesOfStr) ++ [MirFull.lineCodesOfStr ""] := by
    simp only [List.map_append, List.map_cons, List.map_nil]
  have h3 : (ALL_PHYS_STR_REPL.map MirFull.lineCodesOfStr) ++ [MirFull.lineCodesOfStr ""] =
      (ALL_PHYS_STR_REPL.map MirFull.lineCodesOfStr) ++ [[]] :=
    congrArg (fun l => (ALL_PHYS_STR_REPL.map MirFull.lineCodesOfStr) ++ [l]) (by decide : MirFull.lineCodesOfStr "" = [])
  exact ((h1.trans h2).trans h3).trans phys_str_map_mirfull_append_nil_eq_REPL

theorem all_str_full_map_eq_REPL : ALL_STR_FULL_REPL.map MirAlloc.lineCodesOfStr = ALL_CODES_REPL :=
  (map_lcl_eq_map_mirfull ALL_STR_FULL_REPL).trans all_str_full_map_mirfull_eq_REPL

theorem parse_mir_alloc_repl_string_ok : parseMirAllocStringLines FID_REPL ALL_STR_FULL_REPL = some REPL_FN :=
  Eq.trans (congrArg (parseMirAllocLines FID_REPL) all_str_full_map_eq_REPL) parse_mir_alloc_repl_lines_ok

def RAW_WHOLE_REPL_STR : String := joinLinesWithNl ALL_PHYS_STR_REPL

theorem parse_mir_alloc_repl_whole_string_ok : parseMirAllocWholeString FID_REPL RAW_WHOLE_REPL_STR = some REPL_FN := by
  have hno : ∀ l, l ∈ ALL_PHYS_STR_REPL.map MirAlloc.lineCodesOfStr → (10 : Nat) ∉ l := by
    intro l hl
    apply all_lines_no_nl_REPL l
    have hm : l ∈ (ALL_PHYS_STR_REPL.map MirAlloc.lineCodesOfStr) ++ [[]] := List.mem_append_left _ hl
    rw [phys_str_map_append_nil_eq_REPL] at hm
    exact hm
  have hg := parseMirAllocWholeString_join_generic FID_REPL ALL_PHYS_STR_REPL hno
  exact (hg.trans (congrArg (parseMirAllocLines FID_REPL) (phys_str_map_append_nil_eq_REPL))).trans parse_mir_alloc_repl_lines_ok

end MirAlloc
