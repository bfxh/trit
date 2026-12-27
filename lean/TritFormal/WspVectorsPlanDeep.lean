/-
自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`
来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply` / `Journal::undo` / `plan::verify_plan`）
-/
import TritFormal.WspVectorsPlanVerify
import TritFormal.WspVectorsPlanIndex
import TritFormal.WspCore
import TritFormal.WspPatch
import TritFormal.WspJournal
import TritFormal.WspNetJournal
import TritFormal.WspNet
import TritFormal.WSPPlanVerify
import TritFormal.WSPPlanGauge
import TritFormal.WSPPlanRow
import TritFormal.WSPPlanLift
import TritFormal.WSPPlanSearch
import TritFormal.WSPPlanCandidates
import TritFormal.WSPPlanRowSearch
import TritFormal.WSPPlanTypes
import TritFormal.WSPWeightProgramSemantics
import TritFormal.WSPProgram
import TritFormal.WSP2Geom
import TritFormal.WSP2Scan
import TritFormal.WSP2IndexRead
import TritFormal.WSP2IndexJson
import TritFormal.WSP2IndexIO
import TritFormal.WSPWire
import TritFormal.WSPNetF32
import TritFormal.WSPNetRest
import TritFormal.WSPRepairSearch
import TritFormal.WSPRepairCore
import TritFormal.WSPGaugeChoiceFast
import TritFormal.WSPPlanErrors
import TritFormal.WSPCanonicalEntry
import TritFormal.WSPNetLayers

namespace WspVectors

open WTrit

section PlanCandidates

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanCandidates

/-- 一个隐藏候选条目：层、行、逐样本目标与评分。 -/
structure CandidateItemCase where
  layer : Nat
  row : Nat
  targets : List Trit
  score : Nat
  deriving DecidableEq

/-- 一组隐藏候选对拍用例。 -/
structure CandidateCase where
  name : String
  layers : List PlanLayerCase
  samples : List PlanSampleCase
  used : List (Nat × Nat)
  maxBranch : Nat
  expected : List CandidateItemCase
  deriving DecidableEq

def CandidateCase.toNet (c : CandidateCase) : PlanNet :=
  { layers := c.layers.map PlanLayerCase.toLayer }

def CandidateCase.toSamples (c : CandidateCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

/-- Lean `hiddenCandidates`（含激活收集、翻转模式、去重、评分、排序截断）与 Rust 一致。 -/
def CandidateCase.agree (c : CandidateCase) : Bool :=
  let net := c.toNet
  let samples := c.toSamples
  let actual := hiddenCandidates net samples (mismatchIndices net samples) c.used c.maxBranch
  let expected := c.expected.map fun e =>
    ({ layer := e.layer, row := e.row, targets := e.targets, score := e.score } : HiddenCandidate)
  decide (actual = expected)

/-- Rust 侧真跑 `hidden_candidates` 得到的候选表。 -/
def candidateCases : List CandidateCase := [
  { name := "candidates_two_layer_all_neg", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], used := [], maxBranch := 64, expected := [{ layer := 0, row := 0, targets := [.True, .False, .False, .False], score := 2 },
    { layer := 0, row := 0, targets := [.False, .False, .True, .False], score := 2 },
    { layer := 0, row := 1, targets := [.True, .False, .False, .False], score := 2 },
    { layer := 0, row := 1, targets := [.False, .True, .False, .False], score := 2 },
    { layer := 0, row := 0, targets := [.False, .True, .False, .False], score := 1 },
    { layer := 0, row := 0, targets := [.True, .True, .True, .False], score := 1 },
    { layer := 0, row := 1, targets := [.False, .False, .True, .False], score := 1 },
    { layer := 0, row := 1, targets := [.True, .True, .True, .False], score := 1 }] },
  { name := "candidates_used_row0_truncated", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], used := [(0, 0)], maxBranch := 3, expected := [{ layer := 0, row := 1, targets := [.True, .False, .False, .False], score := 2 },
    { layer := 0, row := 1, targets := [.False, .True, .False, .False], score := 2 },
    { layer := 0, row := 1, targets := [.False, .False, .True, .False], score := 1 }] },
  { name := "candidates_residual_hidden", layers := [{ rows := 2, cols := 2, w := [[.True, .True], [.True, .False]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.True] }], used := [], maxBranch := 64, expected := [{ layer := 0, row := 0, targets := [.True, .False, .False, .False], score := 3 },
    { layer := 0, row := 0, targets := [.True, .False, .False, .True], score := 3 },
    { layer := 0, row := 0, targets := [.True, .True, .False, .True], score := 2 },
    { layer := 0, row := 1, targets := [.True, .True, .Unknown, .False], score := 2 },
    { layer := 0, row := 1, targets := [.True, .False, .Unknown, .False], score := 2 },
    { layer := 0, row := 1, targets := [.True, .Unknown, .Unknown, .True], score := 2 },
    { layer := 0, row := 1, targets := [.True, .True, .Unknown, .True], score := 2 },
    { layer := 0, row := 1, targets := [.True, .False, .Unknown, .True], score := 2 }] },
  { name := "candidates_three_layers_order", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 2, cols := 2, w := [[.Unknown, .Unknown], [.Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], used := [], maxBranch := 6, expected := [{ layer := 1, row := 0, targets := [.False, .False, .False, .False], score := 4 },
    { layer := 1, row := 1, targets := [.False, .False, .False, .False], score := 4 },
    { layer := 1, row := 0, targets := [.False, .Unknown, .Unknown, .Unknown], score := 1 },
    { layer := 1, row := 0, targets := [.Unknown, .False, .Unknown, .Unknown], score := 1 },
    { layer := 1, row := 0, targets := [.Unknown, .Unknown, .False, .Unknown], score := 1 },
    { layer := 1, row := 0, targets := [.Unknown, .Unknown, .Unknown, .False], score := 1 }] },
  { name := "candidates_single_layer_empty", layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], used := [], maxBranch := 64, expected := [] }
]

/-- 隐藏候选生成与 Lean 模型逐例一致。 -/
theorem candidate_agree : candidateCases.all CandidateCase.agree = true := by decide

end PlanCandidates

section PlanSearch

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanRowSearch
open TritFormal.WSP.PlanSearch

/-- 期望诊断：成功计划步骤表或失败分类 + 节点数 + 失配数。 -/
inductive SearchVerdict where
  | solved (steps : List PlanStepCase) (nodes : Nat)
  | failed (reason : PlanFailureReason) (nodes : Nat) (mismatches : Nat)
  deriving DecidableEq

/-- 一次 `plan_edits_detailed` 搜索对拍用例。 -/
structure SearchCase where
  name : String
  layers : List PlanLayerCase
  samples : List PlanSampleCase
  options : PlanOptions
  expected : SearchVerdict

def SearchCase.toNet (c : SearchCase) : PlanNet :=
  { layers := c.layers.map PlanLayerCase.toLayer }

def SearchCase.toSamples (c : SearchCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

/-- Lean 搜索模型（含独立复核门）与 Rust 结果一致。 -/
def SearchCase.agree (c : SearchCase) : Bool :=
  let actual := planEditsDetailedModel solveRowModel c.toNet c.toSamples c.options
  match c.expected, actual with
  | .solved expectedSteps nodes, .solved plan actualNodes =>
      decide (plan.steps = expectedSteps.map PlanStepCase.toStep) &&
      decide (actualNodes = nodes) &&
      decide (verifyPlan c.toNet plan c.toSamples = true)
  | .failed expectedReason nodes mismatches, .failed failure =>
      decide (failure.reason = expectedReason) &&
      decide (failure.nodes = nodes) &&
      decide (failure.mismatches = mismatches)
  | _, _ => false

/-- Rust 侧真跑 `plan_edits_detailed` 得到的搜索对拍用例表。 -/
def searchCases : List SearchCase := [
  { name := "search_single_solved", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.False], resid := false }], samples := [{ input := [.True], output := [.False] },
    { input := [.False], output := [.False] },
    { input := [.Unknown], output := [.False] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.solved [{ layer := 0, row := 0, beforeW := [.True], beforeB := .False, afterW := [.Unknown], afterB := .False, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }, { input := [.False], target := .False, preactivation := -1 }, { input := [.Unknown], target := .False, preactivation := -1 }] }] 4 },
  { name := "search_single_exact", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True] },
    { input := [.False], output := [.False] },
    { input := [.Unknown], output := [.Unknown] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.solved [] 1 },
  { name := "search_single_infeasible", layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] }], options := { maxRowChanges := 1, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.failed (PlanFailureReason.rowInfeasible 0 0 1) 2 1 },
  { name := "search_row_budget_zero", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.False] }], options := { maxRowChanges := 6, maxRowNodes := 0, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.failed (PlanFailureReason.rowBudgetExhausted 0 0) 0 1 },
  { name := "search_total_budget_zero", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.False] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 0, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.failed (PlanFailureReason.totalBudgetExhausted) 0 1 },
  { name := "search_two_layer_hidden_exhausted", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] }], options := { maxRowChanges := 0, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 1 }, expected := SearchVerdict.failed (PlanFailureReason.hiddenCandidatesExhausted 1 0) 2 1 },
  { name := "search_residual_hidden_exhausted", layers := [{ rows := 2, cols := 2, w := [[.True, .True], [.True, .False]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.True] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.failed (PlanFailureReason.hiddenCandidatesExhausted 8 0) 341 2 },
  { name := "search_residual_hidden_solved", layers := [{ rows := 2, cols := 2, w := [[.Unknown, .Unknown], [.Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.Unknown, .Unknown]], b := [.Unknown], resid := false }], samples := [{ input := [.Unknown, .Unknown], output := [.False] },
    { input := [.Unknown, .True], output := [.True] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.solved [{ layer := 0, row := 0, beforeW := [.Unknown, .Unknown], beforeB := .Unknown, afterW := [.Unknown, .False], afterB := .True, changed := 2, checks := [{ input := [.Unknown, .Unknown], target := .True, preactivation := 1 }, { input := [.Unknown, .True], target := .Unknown, preactivation := 0 }] }, { layer := 1, row := 0, beforeW := [.Unknown, .Unknown], beforeB := .Unknown, afterW := [.False, .True], afterB := .Unknown, changed := 2, checks := [{ input := [.True, .Unknown], target := .False, preactivation := -1 }, { input := [.Unknown, .True], target := .True, preactivation := 1 }] }] 20 }
]

/-- 搜索控制流、失败分类与节点预算与 Lean 模型逐例一致。 -/
theorem search_agree : searchCases.all SearchCase.agree = true := by decide

end PlanSearch

section PlanSearchDeep

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanSearch

/-- 深层残差网络搜索对拍：残差两层 + 输出层的成功与隐藏候选耗尽。 -/
def deepSearchCases : List SearchCase := [
  { name := "search_deep_residual_solved", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.solved [{ layer := 2, row := 0, beforeW := [.True, .True], beforeB := .Unknown, afterW := [.True, .True], afterB := .False, changed := 1, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] }] 5 },
  { name := "search_deep_residual_hidden_exhausted", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] }], options := { maxRowChanges := 0, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 1 }, expected := SearchVerdict.failed (PlanFailureReason.hiddenCandidatesExhausted 1 0) 2 1 }
]

/-- 深层残差搜索与 Lean 模型逐例一致（含残差前向与复核门）。 -/
theorem deep_search_agree : deepSearchCases.all SearchCase.agree = true := by decide

end PlanSearchDeep

section PlanLiftDeep

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanLift

/-- 深层残差 `plan_edits_detailed` 成功用例。 -/
def deepLiftSolvedCases : List LiftSolvedCase := [
  { name := "lift_deep_residual_output", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], steps := [{ layer := 2, row := 0, beforeW := [.True, .True], beforeB := .Unknown, afterW := [.True, .True], afterB := .False, changed := 1, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] }] }
]

/-- 深层残差成功计划的 `makeStep` 对拍表。 -/
def deepLiftStepCases : List LiftStepCase := [
  { name := "lift_deep_residual_output_step0", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, layerIndex := 2, row := 0, afterW := [.True, .True], afterB := .False, changed := 1, constraints := [{ input := [.True, .True], target := .True }, { input := [.True, .False], target := .False }, { input := [.False, .True], target := .False }, { input := [.False, .False], target := .False }], expected := { layer := 2, row := 0, beforeW := [.True, .True], beforeB := .Unknown, afterW := [.True, .True], afterB := .False, changed := 1, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] } }
]

/-- 深层残差计划复核门与 `verifyPlan` 与 Rust 一致。 -/
theorem deep_lift_solved_agree : deepLiftSolvedCases.all LiftSolvedCase.agree = true := by decide

/-- 深层残差步骤 `makeStep` 与 Rust 一致。 -/
theorem deep_lift_step_agree : deepLiftStepCases.all LiftStepCase.agree = true := by decide

end PlanLiftDeep

section PlanErrors

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanErrors

/-- 错误门：`check_arch`、`solve_row` 或 `plan_edits_detailed` 的前置错误。 -/
inductive ErrorGate where
| checkArch
| row
| plan
deriving DecidableEq

structure ErrConstraintCase where
  input : List Trit
deriving DecidableEq

def ErrConstraintCase.toConstraint (c : ErrConstraintCase) : RowConstraint :=
  { input := c.input, target := .Unknown }

/-- 一个错误门对拍用例。 -/
structure PlanErrorCase where
  name : String
  gate : ErrorGate
  layers : List PlanLayerCase
  samples : List PlanSampleCase
  row : Nat
  constraints : List ErrConstraintCase
  expected : Option PlanError
deriving DecidableEq

def PlanErrorCase.toNet (c : PlanErrorCase) : PlanNet :=
  { layers := c.layers.map PlanLayerCase.toLayer }

def PlanErrorCase.toSamples (c : PlanErrorCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

def PlanErrorCase.result (c : PlanErrorCase) : Option PlanError :=
  match c.gate with
  | .checkArch => checkArch c.toNet c.toSamples
  | .plan => planGate c.toNet c.toSamples
  | .row =>
    match c.layers with
    | [] => none
    | l :: _ => rowError l.toLayer c.row (c.constraints.map ErrConstraintCase.toConstraint)

def PlanErrorCase.agree (c : PlanErrorCase) : Bool :=
  decide (c.result = c.expected)

/-- Rust 侧真跑 `check_arch` / `solve_row` / `plan_edits_detailed` 得到的错误门用例。 -/
def planErrorCases : List PlanErrorCase := [
  { name := "err_arch_input", gate := .checkArch, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True] }], row := 0, constraints := [], expected := some { kind := .inputDim, expected := 1, got := 2 } },
  { name := "err_arch_output", gate := .checkArch, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True, .True] }], row := 0, constraints := [], expected := some { kind := .outputDim, expected := 2, got := 1 } },
  { name := "err_arch_input_before_output", gate := .checkArch, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True, .True] }], row := 0, constraints := [], expected := some { kind := .inputDim, expected := 1, got := 2 } },
  { name := "err_row_out_of_bounds", gate := .row, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] }], row := 1, constraints := [{ input := [.True, .True] }], expected := some { kind := .rowOutOfBounds, expected := 1, got := 1 } },
  { name := "err_row_residual_before_constraint", gate := .row, layers := [{ rows := 2, cols := 3, w := [[.Unknown, .Unknown, .Unknown], [.Unknown, .Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := true }], samples := [{ input := [.True, .True, .True], output := [.True, .True] }], row := 0, constraints := [{ input := [.True] }], expected := some { kind := .residual, expected := 2, got := 3 } },
  { name := "err_row_out_of_bounds_before_residual", gate := .row, layers := [{ rows := 2, cols := 3, w := [[.Unknown, .Unknown, .Unknown], [.Unknown, .Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := true }], samples := [{ input := [.True, .True, .True], output := [.True, .True] }], row := 2, constraints := [{ input := [.True] }], expected := some { kind := .rowOutOfBounds, expected := 2, got := 2 } },
  { name := "err_row_constraint_input", gate := .row, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] }], row := 0, constraints := [{ input := [.True] }], expected := some { kind := .constraintInput, expected := 2, got := 1 } },
  { name := "err_row_ok", gate := .row, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] }], row := 0, constraints := [{ input := [.Unknown, .Unknown] }], expected := none },
  { name := "err_plan_residual_first_layer", gate := .plan, layers := [{ rows := 2, cols := 3, w := [[.Unknown, .Unknown, .Unknown], [.Unknown, .Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := true }], samples := [{ input := [.True, .True, .True], output := [.True, .True] }], row := 0, constraints := [], expected := some { kind := .residual, expected := 2, got := 3 } },
  { name := "err_plan_residual_later_layer", gate := .plan, layers := [{ rows := 3, cols := 3, w := [[.True, .Unknown, .Unknown], [.Unknown, .True, .Unknown], [.Unknown, .Unknown, .True]], b := [.Unknown, .Unknown, .Unknown], resid := false }, { rows := 2, cols := 3, w := [[.Unknown, .Unknown, .Unknown], [.Unknown, .Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.Unknown, .Unknown]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .False, .True], output := [.True] }], row := 0, constraints := [], expected := some { kind := .residual, expected := 2, got := 3 } },
  { name := "err_plan_input_mismatch", gate := .plan, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True] }], row := 0, constraints := [], expected := some { kind := .inputDim, expected := 1, got := 2 } },
  { name := "err_plan_output_mismatch", gate := .plan, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True, .True] }], row := 0, constraints := [], expected := some { kind := .outputDim, expected := 2, got := 1 } }
]

/-- 形状错误分类、expected/got 与错误门优先级与 Rust 逐例一致。 -/
theorem plan_error_agree : planErrorCases.all PlanErrorCase.agree = true := by decide

end PlanErrors

section PlanTypesVectors

open TritFormal.WSP
open TritFormal.WSP.PlanTypes

/-- `PlanOptions::default` 向量。 -/
structure PlanOptionCase where
  name : String
  maxRowChanges : Nat
  maxRowNodes : Nat
  maxTotalNodes : Nat
  maxHiddenEdits : Nat
  maxBranch : Nat
  deriving DecidableEq

def PlanOptionCase.agree (c : PlanOptionCase) : Bool :=
  let o := defaultPlanOptions
  decide (o.maxRowChanges = c.maxRowChanges && o.maxRowNodes = c.maxRowNodes &&
    o.maxTotalNodes = c.maxTotalNodes && o.maxHiddenEdits = c.maxHiddenEdits &&
    o.maxBranch = c.maxBranch) &&
  decide (defaultPlanOptions = PlanSearch.defaultPlanOptions)

/-- `PlanFailure` 字段与原因分类向量。 -/
structure PlanFailureCase where
  name : String
  reason : PlanFailureReason
  nodes : Nat
  mismatches : Nat
  expected : PlanFailure
  deriving DecidableEq

def PlanFailureCase.agree (c : PlanFailureCase) : Bool :=
  decide (({ reason := c.reason, nodes := c.nodes, mismatches := c.mismatches } : PlanFailure) = c.expected)

def planOptionCases : List PlanOptionCase := [
  { name := "plan_options_default", maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }
]

def planFailureCases : List PlanFailureCase := [
  { name := "failure_empty_network", reason := PlanSearch.PlanFailureReason.emptyNetwork, nodes := 0, mismatches := 1, expected := { reason := PlanSearch.PlanFailureReason.emptyNetwork, nodes := 0, mismatches := 1 } },
  { name := "failure_row_infeasible", reason := PlanSearch.PlanFailureReason.rowInfeasible 1 2 3, nodes := 17, mismatches := 2, expected := { reason := PlanSearch.PlanFailureReason.rowInfeasible 1 2 3, nodes := 17, mismatches := 2 } },
  { name := "failure_row_budget_exhausted", reason := PlanSearch.PlanFailureReason.rowBudgetExhausted 0 4, nodes := 200000, mismatches := 3, expected := { reason := PlanSearch.PlanFailureReason.rowBudgetExhausted 0 4, nodes := 200000, mismatches := 3 } },
  { name := "failure_total_budget_exhausted", reason := PlanSearch.PlanFailureReason.totalBudgetExhausted, nodes := 2000000, mismatches := 1, expected := { reason := PlanSearch.PlanFailureReason.totalBudgetExhausted, nodes := 2000000, mismatches := 1 } },
  { name := "failure_no_hidden_candidates", reason := PlanSearch.PlanFailureReason.noHiddenCandidates, nodes := 9, mismatches := 1, expected := { reason := PlanSearch.PlanFailureReason.noHiddenCandidates, nodes := 9, mismatches := 1 } },
  { name := "failure_hidden_candidates_exhausted", reason := PlanSearch.PlanFailureReason.hiddenCandidatesExhausted 4 2, nodes := 512, mismatches := 5, expected := { reason := PlanSearch.PlanFailureReason.hiddenCandidatesExhausted 4 2, nodes := 512, mismatches := 5 } },
  { name := "failure_verification_failed", reason := PlanSearch.PlanFailureReason.verificationFailed, nodes := 33, mismatches := 0, expected := { reason := PlanSearch.PlanFailureReason.verificationFailed, nodes := 33, mismatches := 0 } }
]

theorem plan_options_agree : planOptionCases.all PlanOptionCase.agree = true := by decide

theorem plan_failure_agree : planFailureCases.all PlanFailureCase.agree = true := by decide

end PlanTypesVectors

section PlanRowSearchVectors

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanRowSearch

/-- `solve_row` 搜索状态机对拍用例（含精确节点数与预算分类）。 -/
structure RowSearchCase where
  name : String
  layer : PlanLayerCase
  row : Nat
  constraints : List RowConstraintCase
  maxChanges : Nat
  maxNodes : Nat
  expected : RowSolveOutcome
  deriving DecidableEq

def RowSearchCase.agree (c : RowSearchCase) : Bool :=
  let L := c.layer.toLayer
  let actual := solveRowModel L c.row (c.layer.w.getD c.row [])
    (c.layer.b.getD c.row .Unknown)
    (c.constraints.map RowConstraintCase.toConstraint)
    { maxChanges := c.maxChanges, maxNodes := c.maxNodes }
  decide (actual = c.expected) && actual.budgetOk c.maxNodes

def rowSearchCases : List RowSearchCase := [
  { name := "row_search_two_flip", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True, .True], target := .False }], maxChanges := 3, maxNodes := 200000, expected := RowSolveOutcome.solved { newW := [.False, .False], newB := .Unknown, changed := 2, nodes := 5 } },
  { name := "row_search_infeasible", layer := { rows := 1, cols := 1, w := [[.Unknown]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True], target := .True }, { input := [.True], target := .False }], maxChanges := 1, maxNodes := 10000, expected := RowSolveOutcome.infeasible 4 },
  { name := "row_search_budget_one", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True, .True], target := .False }], maxChanges := 2, maxNodes := 1, expected := RowSolveOutcome.budgetExhausted 1 },
  { name := "row_search_iterative", layer := { rows := 1, cols := 2, w := [[.Unknown, .Unknown]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True, .True], target := .True }, { input := [.False, .False], target := .False }], maxChanges := 2, maxNodes := 100000, expected := RowSolveOutcome.solved { newW := [.True, .Unknown], newB := .Unknown, changed := 1, nodes := 3 } },
  { name := "row_search_residual", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := true }, row := 0, constraints := [{ input := [.True], target := .Unknown }, { input := [.False], target := .Unknown }], maxChanges := 2, maxNodes := 100000, expected := RowSolveOutcome.solved { newW := [.False], newB := .Unknown, changed := 1, nodes := 3 } },
  { name := "row_search_satisfied_zero_changes", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True], target := .True }], maxChanges := 0, maxNodes := 100, expected := RowSolveOutcome.solved { newW := [.True], newB := .Unknown, changed := 0, nodes := 1 } },
  { name := "row_search_no_constraints", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }, row := 0, constraints := [], maxChanges := 0, maxNodes := 0, expected := RowSolveOutcome.solved { newW := [.True], newB := .Unknown, changed := 0, nodes := 0 } }
]

theorem row_search_agree : rowSearchCases.all RowSearchCase.agree = true := by decide

end PlanRowSearchVectors

end WspVectors
