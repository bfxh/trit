import MirCharonAllBodyParse
import MirCharonAstC13

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem charon_ast_def_eq_did12 : R35TAST_0 = charonAst_did12 := by rfl
theorem charon_body_parse_charonAst_did12 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did12 extra) = some (charonAst_did12, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did12]; exact charon_body_parse_did12 extra

theorem charon_ast_def_eq_did13 : R35TAST_135 = charonAst_did13 := by rfl
theorem charon_body_parse_charonAst_did13 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did13 extra) = some (charonAst_did13, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did13]; exact charon_body_parse_did13 extra

theorem charon_ast_def_eq_did23 : R35TAST_270 = charonAst_did23 := by rfl
theorem charon_body_parse_charonAst_did23 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did23 extra) = some (charonAst_did23, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did23]; exact charon_body_parse_did23 extra

theorem charon_ast_def_eq_did25 : R35TAST_281 = charonAst_did25 := by rfl
theorem charon_body_parse_charonAst_did25 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did25 extra) = some (charonAst_did25, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did25]; exact charon_body_parse_did25 extra

theorem charon_ast_def_eq_did34 : R35TAST_290 = charonAst_did34 := by rfl
theorem charon_body_parse_charonAst_did34 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did34 extra) = some (charonAst_did34, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did34]; exact charon_body_parse_did34 extra

theorem charon_ast_def_eq_did36 : R35TAST_306 = charonAst_did36 := by rfl
theorem charon_body_parse_charonAst_did36 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did36 extra) = some (charonAst_did36, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did36]; exact charon_body_parse_did36 extra

theorem charon_ast_def_eq_did40 : R35TAST_318 = charonAst_did40 := by rfl
theorem charon_body_parse_charonAst_did40 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did40 extra) = some (charonAst_did40, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did40]; exact charon_body_parse_did40 extra

theorem charon_ast_def_eq_did41 : R35TAST_324 = charonAst_did41 := by rfl
theorem charon_body_parse_charonAst_did41 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did41 extra) = some (charonAst_did41, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did41]; exact charon_body_parse_did41 extra

theorem charon_ast_def_eq_did155 : R35TAST_330 = charonAst_did155 := by rfl
theorem charon_body_parse_charonAst_did155 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did155 extra) = some (charonAst_did155, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did155]; exact charon_body_parse_did155 extra

theorem charon_ast_def_eq_did156 : R35TAST_336 = charonAst_did156 := by rfl
theorem charon_body_parse_charonAst_did156 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did156 extra) = some (charonAst_did156, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did156]; exact charon_body_parse_did156 extra

theorem charon_ast_def_eq_did191 : R35TAST_342 = charonAst_did191 := by rfl
theorem charon_body_parse_charonAst_did191 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did191 extra) = some (charonAst_did191, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did191]; exact charon_body_parse_did191 extra

theorem charon_ast_def_eq_did212 : R35TAST_347 = charonAst_did212 := by rfl
theorem charon_body_parse_charonAst_did212 : ∀ extra : List Nat, cBody 1000000 (charonSliceBuf_did212 extra) = some (charonAst_did212, (125 :: extra)) := by intro extra; rw [← charon_ast_def_eq_did212]; exact charon_body_parse_did212 extra

end MirAlloc
