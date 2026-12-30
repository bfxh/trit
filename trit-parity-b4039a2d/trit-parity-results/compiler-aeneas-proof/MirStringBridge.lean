import MirAsciiChunksU
import MirAsciiChunksR
import MirFullResults
import MirStrBatchU1
import MirStrBatchU2
import MirStrBatchU3
import MirStrBatchU4
import MirStrBatchR1
import MirStrBatchR2

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirFull

/-- String-lines `.mir` parser entry: maps each `String` line through `lineCodesOfStr`
(`s.toList.map Char.toNat`) and runs the proven ASCII-code parser `parseMirLinesC`. -/
def parseMirStringLines (fid : Nat) (lines : List String) : Option MFunc :=
  parseMirLinesC fid (lines.map lineCodesOfStr)

theorem parseMirStringLines_eq_parseMirLinesC (fid : Nat) (lines : List String) :
    parseMirStringLines fid lines = parseMirLinesC fid (lines.map lineCodesOfStr) := by
  rfl

def ALL_STR_U : List String := STRS_U_0 ++ (STRS_U_1 ++ (STRS_U_2 ++ (STRS_U_3 ++ (STRS_U_4 ++ (STRS_U_5 ++ (STRS_U_6 ++ (STRS_U_7 ++ (STRS_U_8 ++ (STRS_U_9 ++ (STRS_U_10 ++ (STRS_U_11 ++ (STRS_U_12 ++ (STRS_U_13 ++ (STRS_U_14 ++ (STRS_U_15 ++ (STRS_U_16 ++ (STRS_U_17 ++ (STRS_U_18 ++ (STRS_U_19 ++ (STRS_U_20 ++ (STRS_U_21 ++ (STRS_U_22 ++ (STRS_U_23 ++ (STRS_U_24 ++ (STRS_U_25 ++ (STRS_U_26 ++ (STRS_U_27)))))))))))))))))))))))))))

def ALL_STR_R : List String := STRS_R_0 ++ (STRS_R_1 ++ (STRS_R_2 ++ (STRS_R_3 ++ (STRS_R_4 ++ (STRS_R_5 ++ (STRS_R_6 ++ (STRS_R_7 ++ (STRS_R_8 ++ (STRS_R_9 ++ (STRS_R_10 ++ (STRS_R_11 ++ (STRS_R_12 ++ (STRS_R_13)))))))))))))

theorem all_str_map_u_eq : ALL_STR_U.map lineCodesOfStr = ALL_LINES_U := by
  simp only [ALL_STR_U, ALL_LINES_U, List.map_append, chunk_str_map_U_0, chunk_str_map_U_1, chunk_str_map_U_2, chunk_str_map_U_3, chunk_str_map_U_4, chunk_str_map_U_5, chunk_str_map_U_6, chunk_str_map_U_7, chunk_str_map_U_8, chunk_str_map_U_9, chunk_str_map_U_10, chunk_str_map_U_11, chunk_str_map_U_12, chunk_str_map_U_13, chunk_str_map_U_14, chunk_str_map_U_15, chunk_str_map_U_16, chunk_str_map_U_17, chunk_str_map_U_18, chunk_str_map_U_19, chunk_str_map_U_20, chunk_str_map_U_21, chunk_str_map_U_22, chunk_str_map_U_23, chunk_str_map_U_24, chunk_str_map_U_25, chunk_str_map_U_26, chunk_str_map_U_27, EXPECT_CODES_U_0, EXPECT_CODES_U_1, EXPECT_CODES_U_2, EXPECT_CODES_U_3, EXPECT_CODES_U_4, EXPECT_CODES_U_5, EXPECT_CODES_U_6, EXPECT_CODES_U_7, EXPECT_CODES_U_8, EXPECT_CODES_U_9, EXPECT_CODES_U_10, EXPECT_CODES_U_11, EXPECT_CODES_U_12, EXPECT_CODES_U_13, EXPECT_CODES_U_14, EXPECT_CODES_U_15, EXPECT_CODES_U_16, EXPECT_CODES_U_17, EXPECT_CODES_U_18, EXPECT_CODES_U_19, EXPECT_CODES_U_20, EXPECT_CODES_U_21, EXPECT_CODES_U_22, EXPECT_CODES_U_23, EXPECT_CODES_U_24, EXPECT_CODES_U_25, EXPECT_CODES_U_26, EXPECT_CODES_U_27, C_U_0, C_U_1, C_U_2, C_U_3, C_U_4, C_U_5, C_U_6, C_U_7, C_U_8, C_U_9, C_U_10, C_U_11, C_U_12, C_U_13, C_U_14, C_U_15, C_U_16, C_U_17, C_U_18, C_U_19, C_U_20, C_U_21, C_U_22, C_U_23, C_U_24, C_U_25, C_U_26, C_U_27]

theorem all_str_map_r_eq : ALL_STR_R.map lineCodesOfStr = ALL_LINES_R := by
  simp only [ALL_STR_R, ALL_LINES_R, List.map_append, chunk_str_map_R_0, chunk_str_map_R_1, chunk_str_map_R_2, chunk_str_map_R_3, chunk_str_map_R_4, chunk_str_map_R_5, chunk_str_map_R_6, chunk_str_map_R_7, chunk_str_map_R_8, chunk_str_map_R_9, chunk_str_map_R_10, chunk_str_map_R_11, chunk_str_map_R_12, chunk_str_map_R_13, EXPECT_CODES_R_0, EXPECT_CODES_R_1, EXPECT_CODES_R_2, EXPECT_CODES_R_3, EXPECT_CODES_R_4, EXPECT_CODES_R_5, EXPECT_CODES_R_6, EXPECT_CODES_R_7, EXPECT_CODES_R_8, EXPECT_CODES_R_9, EXPECT_CODES_R_10, EXPECT_CODES_R_11, EXPECT_CODES_R_12, EXPECT_CODES_R_13, C_R_0, C_R_1, C_R_2, C_R_3, C_R_4, C_R_5, C_R_6, C_R_7, C_R_8, C_R_9, C_R_10, C_R_11, C_R_12, C_R_13]

theorem parse_mir_string_lines_u_ok : parseMirStringLines 1000 ALL_STR_U = some FU := by
  simp only [parseMirStringLines, all_str_map_u_eq, parse_mir_lines_u_ok]

theorem parse_mir_string_lines_r_ok : parseMirStringLines 2000 ALL_STR_R = some FR := by
  simp only [parseMirStringLines, all_str_map_r_eq, parse_mir_lines_r_ok]

theorem string_run_u_eq (fuel : Nat) (mem : List (Nat × MVal)) (args : List MVal) :
    runParsed (parseMirStringLines 1000 ALL_STR_U) fuel mem args =
      runParsed (parseMirLinesC 1000 ALL_LINES_U) fuel mem args := by
  rw [parse_mir_string_lines_u_ok, parse_mir_lines_u_ok]

theorem string_run_r_eq (fuel : Nat) (mem : List (Nat × MVal)) (args : List MVal) :
    runParsed (parseMirStringLines 2000 ALL_STR_R) fuel mem args =
      runParsed (parseMirLinesC 2000 ALL_LINES_R) fuel mem args := by
  rw [parse_mir_string_lines_r_ok, parse_mir_lines_r_ok]

/-- End-to-end `String`-lines parse -> AST -> interpreter equivalence (reusing proven R26 theorem). -/
theorem string_mir_count_unknowns_equiv (T D : Nat) (hTD : T < D) (uo : Option (List W))
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (hsum : natPopOpt uo < 18446744073709551616)
    (fuel : Nat) (hf : 1000 * (uLenW uo + 1) + 20000 ≤ fuel) :
    runParsed (parseMirStringLines 1000 ALL_STR_U) fuel (initMem T D uo) [.ptr ⟨T, []⟩] =
      runParsed (parseMirStringLines 2000 ALL_STR_R) fuel (initMem T D uo) [.ptr ⟨T, []⟩] ∧
    runParsed (parseMirStringLines 1000 ALL_STR_U) fuel (initMem T D uo) [.ptr ⟨T, []⟩] = .ok (.u (uSumW uo)) ∧
    runParsed (parseMirStringLines 2000 ALL_STR_R) fuel (initMem T D uo) [.ptr ⟨T, []⟩] = .ok (.u (uSumW uo)) := by
  rw [string_run_u_eq, string_run_r_eq]
  exact parsed_count_unknowns_equiv T D hTD uo hbound hsum fuel hf

theorem string_mir_nat_exact (T D : Nat) (hTD : T < D) (uo : Option (List W))
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (hsum : natPopOpt uo < 18446744073709551616)
    (fuel : Nat) (hf : 1000 * (uLenW uo + 1) + 20000 ≤ fuel) :
    outToNat (runParsed (parseMirStringLines 1000 ALL_STR_U) fuel (initMem T D uo) [.ptr ⟨T, []⟩]) =
      some (natPopOpt uo) ∧
    outToNat (runParsed (parseMirStringLines 2000 ALL_STR_R) fuel (initMem T D uo) [.ptr ⟨T, []⟩]) =
      some (natPopOpt uo) := by
  rw [string_run_u_eq, string_run_r_eq]
  exact parsed_count_unknowns_nat_exact T D hTD uo hbound hsum fuel hf

theorem string_mir_rewrite_nat_mod (T D : Nat) (hTD : T < D) (xs : List W)
    (hbound : xs.length ≤ 1152921504606846975)
    (fuel : Nat) (hf : 500 * (xs.length + 1) + 3000 ≤ fuel) :
    outToNat (runParsed (parseMirStringLines 2000 ALL_STR_R) fuel
      (initMem T D (some xs)) [.ptr ⟨T, []⟩]) =
      some (natPopList xs % 18446744073709551616) := by
  rw [string_run_r_eq]
  exact parsed_rewrite_nat_mod_unconditional T D hTD xs hbound fuel hf

end MirFull
