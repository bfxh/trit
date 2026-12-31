import MirAllocSymShape
import MirAllocCheck

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

/-- Combine the three `Option Func` parse results into `Option (List Func)` for `PROG`. -/
def parsedProgOf (pa po pr : Option Func) : Option (List Func) :=
  pa.bind (fun a => po.bind (fun o => pr.bind (fun r => some [a, o, r])))

/-- Constant-head runner on `Option (List Func)`; keeps `match` behind a named constant so
`isDefEq` on `runWithProgOpt a ... = runWithProgOpt a ...` does not unfold into the parser. -/
def runWithProgOpt (op : Option (List Func)) (fuel fid : Nat) (s : MState) (args : List MVal) : Outcome :=
  match op with
  | some prog => evalFn prog fuel fid s args
  | none => .ub UB_BADVAL s

/-- Whole-`String` parse bridge: running `parseMirAllocWholeString` on the three raw whole-`String`
MIR literals yields `some PROG`. Proved purely with `congrArg`/`Eq.trans` (no `rw` auto-`rfl`). -/
theorem parsedProgOf_raw_whole :
    parsedProgOf (parseMirAllocWholeString FID_AND RAW_WHOLE_AND_STR)
      (parseMirAllocWholeString FID_OR RAW_WHOLE_OR_STR)
      (parseMirAllocWholeString FID_REPL RAW_WHOLE_REPL_STR) = some PROG := by
  have ha := parse_mir_alloc_and_whole_string_ok
  have ho := parse_mir_alloc_or_whole_string_ok
  have hr := parse_mir_alloc_repl_whole_string_ok
  have h1 := congrArg (fun x => parsedProgOf x
    (parseMirAllocWholeString FID_OR RAW_WHOLE_OR_STR)
    (parseMirAllocWholeString FID_REPL RAW_WHOLE_REPL_STR)) ha
  have h2 := congrArg (fun x => parsedProgOf (some AND_FN) x
    (parseMirAllocWholeString FID_REPL RAW_WHOLE_REPL_STR)) ho
  have h3 := congrArg (fun x => parsedProgOf (some AND_FN) (some OR_FN) x) hr
  have h4 : parsedProgOf (some AND_FN) (some OR_FN) (some REPL_FN) = some PROG := by rfl
  exact ((h1.trans h2).trans h3).trans h4

/-- Entry-point execution on `PROG` obtained by parsing the three whole `String` MIR literals. -/
def evalParsedFromWhole (fuel fid : Nat) (s : MState) (args : List MVal) : Outcome :=
  runWithProgOpt
    (parsedProgOf (parseMirAllocWholeString FID_AND RAW_WHOLE_AND_STR)
      (parseMirAllocWholeString FID_OR RAW_WHOLE_OR_STR)
      (parseMirAllocWholeString FID_REPL RAW_WHOLE_REPL_STR))
    fuel fid s args

/-- Symbolic bridge: `evalParsedFromWhole` equals `evalFn PROG` without re-running the parser. -/
theorem evalParsedFromWhole_eq (fuel fid : Nat) (s : MState) (args : List MVal) :
    evalParsedFromWhole fuel fid s args = evalFn PROG fuel fid s args := by
  have hcong : runWithProgOpt
      (parsedProgOf (parseMirAllocWholeString FID_AND RAW_WHOLE_AND_STR)
        (parseMirAllocWholeString FID_OR RAW_WHOLE_OR_STR)
        (parseMirAllocWholeString FID_REPL RAW_WHOLE_REPL_STR)) fuel fid s args =
      runWithProgOpt (some PROG) fuel fid s args :=
    congrArg (fun op : Option (List Func) => runWithProgOpt op fuel fid s args) parsedProgOf_raw_whole
  have hright : runWithProgOpt (some PROG) fuel fid s args = evalFn PROG fuel fid s args := by rfl
  exact hcong.trans hright

/-- Pure equality transport at a generic `fid : Nat` (no `if` on `Bool`, avoiding `Decidable` instance mvars). -/
theorem parsedRunGoodOn_at_fid (c : CaseInput) (fid : Nat) (s0 : MState) (args : List MVal)
    (h : RunGoodOn c (evalFn PROG c.fuel fid s0 args)) :
    RunGoodOn c (evalParsedFromWhole c.fuel fid s0 args) := by
  rw [evalParsedFromWhole_eq]
  exact h

/-- Whole-`String`-parsed `PROG` execution of `and_assign` / `or_assign` for shape mismatch returns
`Result::Err(ShapeError)` with the entire allocator/memory state unchanged, for all `fuel ≥ 3`.
Follows from `and_shape_err_ast` / `or_shape_err_ast` via `runWithProgOpt` on `some PROG`. -/
theorem parsedAndOr_shape_err_on_whole_prog (isOr : Bool) (lenW1 lenW2 : W) (hne : lenW1 ≠ lenW2)
    (extraMem : List (Nat × MVal)) (live : List (Nat × Nat)) (nextPtr : Nat) (al fl : List (Nat × Nat))
    (algTag : Nat) (fuel : Nat) (hf : 3 ≤ fuel) :
    runWithProgOpt (some PROG) fuel (if isOr then FID_OR else FID_AND)
      (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
        .ok (shapeErrResVal lenW1 lenW2) (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) := by
  cases isOr with
  | false =>
      have h0 : runWithProgOpt (some PROG) fuel (if false then FID_OR else FID_AND)
          (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
          evalFn PROG fuel FID_AND (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) := by rfl
      exact h0.trans (and_shape_err_ast lenW1 lenW2 hne extraMem live nextPtr al fl algTag fuel hf)
  | true =>
      have h1 : runWithProgOpt (some PROG) fuel (if true then FID_OR else FID_AND)
          (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
          evalFn PROG fuel FID_OR (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) := by rfl
      exact h1.trans (or_shape_err_ast lenW1 lenW2 hne extraMem live nextPtr al fl algTag fuel hf)


/-- Universal shape-error theorem directly on `evalParsedFromWhole` (all three functions parsed
from their whole `String` MIR literals via `parseMirAllocWholeString`). -/
theorem parsedWholeString_shape_err (isOr : Bool) (lenW1 lenW2 : W) (hne : lenW1 ≠ lenW2)
    (extraMem : List (Nat × MVal)) (live : List (Nat × Nat)) (nextPtr : Nat) (al fl : List (Nat × Nat))
    (algTag : Nat) (fuel : Nat) (hf : 3 ≤ fuel) :
    evalParsedFromWhole fuel (if isOr then FID_OR else FID_AND)
      (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
        .ok (shapeErrResVal lenW1 lenW2) (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) := by
  rw [evalParsedFromWhole_eq]
  cases isOr with
  | false => exact and_shape_err_ast lenW1 lenW2 hne extraMem live nextPtr al fl algTag fuel hf
  | true => exact or_shape_err_ast lenW1 lenW2 hne extraMem live nextPtr al fl algTag fuel hf

end MirAlloc
