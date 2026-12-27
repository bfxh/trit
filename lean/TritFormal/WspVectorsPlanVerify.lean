/-
自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`
来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply` / `Journal::undo` / `plan::verify_plan`）
-/
import TritFormal.WspVectorsPlan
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

section PlanVerify

open TritFormal.WSP
open TritFormal.WSP.PlanVerify

/-- 一层夹具（与 Rust `Net::new` 真跑构造）。 -/
structure PlanLayerCase where
  rows : Nat
  cols : Nat
  w : List (List Trit)
  b : List Trit
  resid : Bool
  deriving DecidableEq

/-- 一条 oracle 样本。 -/
structure PlanSampleCase where
  input : List Trit
  output : List Trit
  deriving DecidableEq

/-- 一条行级见证。 -/
structure PlanCheckCase where
  input : List Trit
  target : Trit
  preactivation : Int
  deriving DecidableEq

/-- 一条计划步骤。 -/
structure PlanStepCase where
  layer : Nat
  row : Nat
  beforeW : List Trit
  beforeB : Trit
  afterW : List Trit
  afterB : Trit
  changed : Nat
  checks : List PlanCheckCase
  deriving DecidableEq

/-- 一条补丁编辑。 -/
inductive PlanEditCase where
  | setTrit (layer row col : Nat) (to : Trit)
  | setBias (layer row : Nat) (to : Trit)
  deriving DecidableEq

/-- 一个 `verify_plan` 对拍用例：网络、oracle、计划与 Rust 侧期望结果。 -/
structure PlanCase where
  name : String
  layers : List PlanLayerCase
  samples : List PlanSampleCase
  steps : List PlanStepCase
  patch : List PlanEditCase
  expected : Bool
  deriving DecidableEq

def PlanLayerCase.toLayer (c : PlanLayerCase) : PlanLayer :=
  { rows := c.rows, cols := c.cols, w := c.w, b := c.b, resid := c.resid }

def PlanSampleCase.toSample (c : PlanSampleCase) : Sample :=
  { input := c.input, output := c.output }

def PlanCheckCase.toCheck (c : PlanCheckCase) : RowCheck :=
  { input := c.input, target := c.target, preactivation := c.preactivation }

def PlanStepCase.toStep (c : PlanStepCase) : PlanStep :=
  { layer := c.layer, row := c.row, beforeW := c.beforeW, beforeB := c.beforeB,
    afterW := c.afterW, afterB := c.afterB, changed := c.changed,
    checks := c.checks.map PlanCheckCase.toCheck }

def PlanEditCase.toEdit : PlanEditCase → PlanEdit
  | .setTrit layer row col to => .setTrit layer row col to
  | .setBias layer row to => .setBias layer row to

def PlanCase.toNet (c : PlanCase) : PlanNet :=
  { layers := c.layers.map PlanLayerCase.toLayer }

def PlanCase.toPlan (c : PlanCase) : Plan :=
  { steps := c.steps.map PlanStepCase.toStep, patch := c.patch.map PlanEditCase.toEdit }

def PlanCase.toSamples (c : PlanCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

/-- Lean `verifyPlan` 重算，与 Rust `verify_plan` 的期望结果比。 -/
def PlanCase.agree (c : PlanCase) : Bool :=
  decide (verifyPlan c.toNet c.toPlan c.toSamples = c.expected)

/-- Rust 侧真跑 `verify_plan` 得到的用例表。 -/
def planCases : List PlanCase := [
  { name := "accept_empty_exact",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.True] }],
    steps := [],
    patch := [],
    expected := true },
  { name := "accept_weight_edit",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := true },
  { name := "accept_bias_edit",
    layers := [{ rows := 1, cols := 1, w := [[.Unknown]], b := [.False], resid := false }],
    samples := [{ input := [.True], output := [.True] }],
    steps := [{ layer := 0, row := 0, beforeW := [.Unknown], beforeB := .False, afterW := [.Unknown], afterB := .True, changed := 1, checks := [{ input := [.True], target := .True, preactivation := 1 }] }],
    patch := [PlanEditCase.setBias 0 0 .True],
    expected := true },
  { name := "accept_residual_bias",
    layers := [{ rows := 1, cols := 1, w := [[.Unknown]], b := [.False], resid := true }],
    samples := [{ input := [.True], output := [.True] }],
    steps := [{ layer := 0, row := 0, beforeW := [.Unknown], beforeB := .False, afterW := [.Unknown], afterB := .True, changed := 1, checks := [{ input := [.True], target := .True, preactivation := 1 }] }],
    patch := [PlanEditCase.setBias 0 0 .True],
    expected := true },
  { name := "accept_residual_cancel_oracle",
    layers := [{ rows := 1, cols := 1, w := [[.False]], b := [.Unknown], resid := true }],
    samples := [{ input := [.False], output := [.Unknown] }],
    steps := [],
    patch := [],
    expected := true },
  { name := "accept_two_layer_output_edit",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }, { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 1, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 1 0 0 .False],
    expected := true },
  { name := "accept_two_layer_hidden_edit",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }, { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := true },
  { name := "accept_2x2_row_edit",
    layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .True], resid := false }],
    samples := [{ input := [.True, .Unknown], output := [.False, .True] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True, .Unknown], beforeB := .Unknown, afterW := [.False, .Unknown], afterB := .Unknown, changed := 1, checks := [{ input := [.True, .Unknown], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := true },
  { name := "reject_patch_mismatch",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [],
    expected := false },
  { name := "reject_changed",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 0, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := false },
  { name := "reject_witness_target",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .True, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := false },
  { name := "reject_witness_pre",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := 0 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := false },
  { name := "reject_duplicate_step",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.True] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.True], afterB := .Unknown, changed := 0, checks := [{ input := [.True], target := .True, preactivation := 1 }] }, { layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.True], afterB := .Unknown, changed := 0, checks := [{ input := [.True], target := .True, preactivation := 1 }] }],
    patch := [],
    expected := false },
  { name := "reject_before_mismatch",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.Unknown], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := false },
  { name := "reject_out_of_range_layer",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 1, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [] }],
    patch := [PlanEditCase.setTrit 1 0 0 .False],
    expected := false },
  { name := "reject_out_of_range_row",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 1, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [] }],
    patch := [PlanEditCase.setTrit 0 1 0 .False],
    expected := false },
  { name := "reject_oracle_mismatch",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [],
    patch := [],
    expected := false }
]

/-- `verify_plan` 与 Lean `verifyPlan` 逐例一致（含接受与各类篡改拒绝）。 -/
theorem plan_verify_agree : planCases.all PlanCase.agree = true := by decide

end PlanVerify

section GaugeAlign

open TritFormal.WSP
open TritFormal.WSP.PlanGauge

/-- 一层 gauge 夹具（scale / bias_f32 以 32 位模式表示）。 -/
structure GaugeLayerCase where
  rows : Nat
  cols : Nat
  w : List (List Trit)
  b : List Trit
  s : List UInt32
  m : List UInt32
  resid : Bool
  deriving DecidableEq

/-- 一个三值网络夹具。 -/
structure GaugeNetCase where
  inputDim : Nat
  layers : List GaugeLayerCase
  deriving DecidableEq

/-- 一个 `align_gauge` 对拍用例：源网络、目标网络与 Rust 侧真实输出。 -/
structure GaugeCase where
  name : String
  src : GaugeNetCase
  dst : GaugeNetCase
  expected : Option (List SPerm)
  deriving DecidableEq

def GaugeLayerCase.toLayer (c : GaugeLayerCase) : GLayer :=
  { rows := c.rows, cols := c.cols, w := c.w, b := c.b, s := c.s, m := c.m, resid := c.resid }

def GaugeNetCase.toNet (c : GaugeNetCase) : GNet :=
  { inputDim := c.inputDim, layers := c.layers.map GaugeLayerCase.toLayer }

/-- Lean `alignGauge` 与 Rust 的置换表逐条一致；Some 还要过约束与 `verifyAlignment`。 -/
def GaugeCase.agree (c : GaugeCase) : Bool :=
  decide (alignGauge c.src.toNet c.dst.toNet = c.expected) &&
  match c.expected with
  | none => true
  | some qs => constraintsOK c.src.inputDim (c.src.layers.map GaugeLayerCase.toLayer) qs &&
      verifyAlignment c.src.toNet c.dst.toNet qs

/-- Rust 侧真跑 `align_gauge` 得到的用例表。 -/
def gaugeCases : List GaugeCase := [
  { name := "accept_single_identity", src := { inputDim := 1, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 1, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := some [{ perm := [0], flip := [false] }] },
  { name := "accept_plain_signed", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .False]], b := [.Unknown, .True], s := [0x3F800000, 0x40000000], m := [0x3F000000, 0xBFC00000], resid := false }, { rows := 1, cols := 2, w := [[.False, .True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.Unknown, .True], [.True, .Unknown]], b := [.False, .Unknown], s := [0x40000000, 0x3F800000], m := [0x3FC00000, 0x3F000000], resid := false }, { rows := 1, cols := 2, w := [[.False, .False]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := some [{ perm := [1, 0], flip := [true, false] }, { perm := [0], flip := [false] }] },
  { name := "accept_plain_identity", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .False]], b := [.Unknown, .True], s := [0x3F800000, 0x40000000], m := [0x3F000000, 0xBFC00000], resid := false }, { rows := 1, cols := 2, w := [[.False, .True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .False]], b := [.Unknown, .True], s := [0x3F800000, 0x40000000], m := [0x3F000000, 0xBFC00000], resid := false }, { rows := 1, cols := 2, w := [[.False, .True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := some [{ perm := [0, 1], flip := [false, false] }, { perm := [0], flip := [false] }] },
  { name := "accept_residual_identity", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := true }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := true }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := some [{ perm := [0, 1], flip := [false, false] }, { perm := [0], flip := [false] }] },
  { name := "accept_residual_coupled", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x40000000], m := [0x3E800000, 0xBF400000], resid := false }, { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .False]], b := [.Unknown, .True], s := [0x3F800000, 0x3F800000], m := [0x3F000000, 0x3FC00000], resid := true }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.Unknown, .True], [.False, .Unknown]], b := [.Unknown, .Unknown], s := [0x40000000, 0x3F800000], m := [0xBF400000, 0xBE800000], resid := false }, { rows := 2, cols := 2, w := [[.False, .Unknown], [.Unknown, .True]], b := [.True, .Unknown], s := [0x3F800000, 0x3F800000], m := [0x3FC00000, 0xBF000000], resid := true }, { rows := 1, cols := 2, w := [[.Unknown, .False]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := some [{ perm := [1, 0], flip := [false, true] }, { perm := [1, 0], flip := [false, true] }, { perm := [0], flip := [false] }] },
  { name := "reject_residual_coupling", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := true }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.Unknown, .True], [.True, .Unknown]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := true }, { rows := 1, cols := 2, w := [[.Unknown, .True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := none },
  { name := "reject_scale_mismatch", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := false }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x40000000, 0x3F800000], m := [], resid := false }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := none },
  { name := "reject_bias_f32_mismatch", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [0x3F000000, 0xBFC00000], resid := false }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [0x3F000000, 0x3FC00000], resid := false }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := none },
  { name := "reject_output_permutation", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := false }, { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := false }, { rows := 2, cols := 2, w := [[.Unknown, .True], [.True, .Unknown]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := false }] }, expected := none },
  { name := "reject_bias_mismatch", src := { inputDim := 1, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 1, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.True], s := [0x3F800000], m := [], resid := false }] }, expected := none }
]

/-- `align_gauge` 与 Lean `alignGauge` 逐例一致（含残差耦合与输出层约束）。 -/
theorem gauge_align_agree : gaugeCases.all GaugeCase.agree = true := by decide

end GaugeAlign

section PlanRow

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow

/-- 一层行探测夹具。 -/
structure RowLayoutCase where
  rows : Nat
  cols : Nat
  w : List (List Trit)
  b : List Trit
  resid : Bool
  deriving DecidableEq

def RowLayoutCase.toLayer (c : RowLayoutCase) : PlanLayer :=
  { rows := c.rows, cols := c.cols, w := c.w, b := c.b, resid := c.resid }

/-- 一条输入→目标约束（对应 Rust `RowConstraint`）。 -/
structure RowConstraintCase where
  input : List Trit
  target : Trit
  deriving DecidableEq

def RowConstraintCase.toConstraint (c : RowConstraintCase) : RowConstraint :=
  { input := c.input, target := c.target }

/-- 一条行级见证（对应 Rust `RowCheck`）。 -/
structure RowCheckCase where
  input : List Trit
  target : Trit
  preactivation : Int
  deriving DecidableEq

def RowCheckCase.toCheck (c : RowCheckCase) : RowCheck :=
  { input := c.input, target := c.target, preactivation := c.preactivation }

/-- `row_preactivation` / `row_output` / `verify_row_checks` 对拍用例。 -/
structure RowProbeCase where
  name : String
  layer : RowLayoutCase
  row : Nat
  weights : List Trit
  bias : Trit
  input : List Trit
  expectedPre : Int
  expectedOut : Trit
  checks : List RowCheckCase
  expectedVerify : Bool
  deriving DecidableEq

/-- Lean 重算三个公开探针，与 Rust 期望逐项一致。 -/
def RowProbeCase.agree (c : RowProbeCase) : Bool :=
  decide (rowPre c.weights c.bias c.input = c.expectedPre) &&
  decide (rowOut c.layer.toLayer c.row c.weights c.bias c.input = c.expectedOut) &&
  decide (verifyRowChecks c.layer.toLayer c.row c.weights c.bias
    (c.checks.map RowCheckCase.toCheck) = c.expectedVerify)

/-- `solve_row` 对拍用例：Rust 输出（无解为 `none`）与穷举参照。 -/
structure RowSolveCase where
  name : String
  layer : RowLayoutCase
  row : Nat
  constraints : List RowConstraintCase
  maxChanges : Nat
  expected : Option (List Trit × Trit × Nat)
  deriving DecidableEq

/-- Lean 穷举参照 `minimalChanges` 与 Rust 结果核验：解的约束、改动数、最小性。 -/
def RowSolveCase.agree (c : RowSolveCase) : Bool :=
  let L := c.layer.toLayer
  let oldW := c.layer.w.getD c.row []
  let oldB := c.layer.b.getD c.row .Unknown
  let cs := c.constraints.map RowConstraintCase.toConstraint
  match c.expected with
  | none => decide (minimalChanges L c.row oldW oldB cs c.maxChanges = none)
  | some (ws, b, k) =>
      rowSatisfies L c.row ws b cs &&
      decide (changedCount oldW ws oldB b = k) &&
      decide (minimalChanges L c.row oldW oldB cs c.maxChanges = some k)

/-- Rust 侧真跑行探针得到的用例表。 -/
def rowProbeCases : List RowProbeCase := [
  { name := "plain_pos_accept", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, row := 0, weights := [.True, .True], bias := .Unknown, input := [.True, .True], expectedPre := 2, expectedOut := .True, checks := [{ input := [.True, .True], target := .True, preactivation := 2 }], expectedVerify := true },
  { name := "plain_neg_tampered_pre", layer := { rows := 2, cols := 2, w := [[.False, .True], [.Unknown, .False]], b := [.False, .Unknown], resid := false }, row := 1, weights := [.False, .True], bias := .False, input := [.True, .False], expectedPre := -3, expectedOut := .False, checks := [{ input := [.True, .False], target := .False, preactivation := -2 }], expectedVerify := false },
  { name := "residual_skip_zero", layer := { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .False]], b := [.Unknown, .Unknown], resid := true }, row := 1, weights := [.Unknown, .False], bias := .Unknown, input := [.True, .False], expectedPre := 1, expectedOut := .Unknown, checks := [{ input := [.True, .False], target := .Unknown, preactivation := 1 }], expectedVerify := true },
  { name := "plain_wrong_target_rejected", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, row := 0, weights := [.True, .True], bias := .Unknown, input := [.True, .True], expectedPre := 2, expectedOut := .True, checks := [{ input := [.True, .True], target := .False, preactivation := 2 }], expectedVerify := false }
]

/-- Rust 侧真跑 `solve_row` 得到的用例表。 -/
def rowSolveCases : List RowSolveCase := [
  { name := "solve_two_weight_flip", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True, .True], target := .False }], maxChanges := 3, expected := some ([.False, .False], .Unknown, 2) },
  { name := "solve_conflict_infeasible", layer := { rows := 1, cols := 1, w := [[.Unknown]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True], target := .True }, { input := [.True], target := .False }], maxChanges := 2, expected := none },
  { name := "solve_already_satisfied", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True], target := .True }], maxChanges := 1, expected := some ([.True], .Unknown, 0) },
  { name := "solve_bias_only", layer := { rows := 1, cols := 2, w := [[.Unknown, .Unknown]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.Unknown, .Unknown], target := .True }], maxChanges := 1, expected := some ([.Unknown, .Unknown], .True, 1) },
  { name := "solve_residual_skip_zero", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := true }, row := 0, constraints := [{ input := [.True], target := .Unknown }], maxChanges := 2, expected := some ([.False], .Unknown, 1) },
  { name := "solve_residual_unreachable", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := true }, row := 0, constraints := [{ input := [.False], target := .True }], maxChanges := 2, expected := none },
  { name := "solve_no_constraints", layer := { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.False], resid := false }, row := 0, constraints := [], maxChanges := 2, expected := some ([.True, .Unknown], .False, 0) }
]

/-- 行 pre-activation / 输出 / 记录复核与 Lean 模型逐例一致。 -/
theorem row_probe_agree : rowProbeCases.all RowProbeCase.agree = true := by decide

/-- `solve_row` 的解有效性、最小改动数与无解分类与穷举参照逐例一致。 -/
theorem row_solve_agree : rowSolveCases.all RowSolveCase.agree = true := by decide

end PlanRow

section PlanLift

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanLift

/-- 一个 `plan_edits_detailed` 成功用例：网络、oracle 与 Rust 产出的步骤。 -/
structure LiftSolvedCase where
  name : String
  layers : List PlanLayerCase
  samples : List PlanSampleCase
  steps : List PlanStepCase

def LiftSolvedCase.toNet (c : LiftSolvedCase) : PlanNet :=
  { layers := c.layers.map PlanLayerCase.toLayer }

def LiftSolvedCase.toSamples (c : LiftSolvedCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

def LiftSolvedCase.toSteps (c : LiftSolvedCase) : List PlanStep :=
  c.steps.map PlanStepCase.toStep

def LiftSolvedCase.toPlan (c : LiftSolvedCase) : Plan :=
  { steps := c.toSteps, patch := compilePatch c.toSteps }

/-- Lean 复核门与 `verifyPlan` 重算 Rust 的成功计划。 -/
def LiftSolvedCase.agree (c : LiftSolvedCase) : Bool :=
  decide (planEditsResult c.toNet c.toSamples c.toSteps 0 = some c.toPlan) &&
  decide (verifyPlan c.toNet c.toPlan c.toSamples = true)

/-- 一条从 solved 计划提取的 `makeStep` 对拍用例。 -/
structure LiftStepCase where
  name : String
  layer : PlanLayerCase
  layerIndex : Nat
  row : Nat
  afterW : List Trit
  afterB : Trit
  changed : Nat
  constraints : List RowConstraintCase
  expected : PlanStepCase

/-- Lean `makeStep` 重建出的步骤与 Rust `PlanStep` 逐字段相等。 -/
def LiftStepCase.agree (c : LiftStepCase) : Bool :=
  decide (makeStep c.layer.toLayer c.layerIndex c.row c.afterW c.afterB c.changed
    (c.constraints.map RowConstraintCase.toConstraint) = some c.expected.toStep)

/-- 单层输出行无解用例：Rust 诊断与 `outputConstraints` 穷举参照对照。 -/
structure LiftRowInfeasibleCase where
  name : String
  layer : PlanLayerCase
  samples : List PlanSampleCase
  maxChanges : Nat

def LiftRowInfeasibleCase.toNet (c : LiftRowInfeasibleCase) : PlanNet :=
  { layers := [c.layer.toLayer] }

def LiftRowInfeasibleCase.toSamples (c : LiftRowInfeasibleCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

/-- `planEditsResult` 必须失败，且输出行约束在 `maxChanges` 内无解。 -/
def LiftRowInfeasibleCase.agree (c : LiftRowInfeasibleCase) : Bool :=
  let L := c.layer.toLayer
  let samples := c.toSamples
  let constraints := outputConstraints samples 0
  let oldW := c.layer.w.getD 0 []
  let oldB := c.layer.b.getD 0 .Unknown
  decide (planEditsResult c.toNet samples [] 0 = none) &&
  decide (minimalChanges L 0 oldW oldB constraints c.maxChanges = none)

/-- Rust 侧真跑 `plan_edits_detailed` 得到的成功用例表。 -/
def liftSolvedCases : List LiftSolvedCase := [
  { name := "lift_output_edit_1x1", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.False], resid := false }], samples := [{ input := [.True], output := [.False] },
    { input := [.False], output := [.False] },
    { input := [.Unknown], output := [.False] }], steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .False, afterW := [.Unknown], afterB := .False, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }, { input := [.False], target := .False, preactivation := -1 }, { input := [.Unknown], target := .False, preactivation := -1 }] }] },
  { name := "lift_output_already_exact", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.False], resid := false }], samples := [{ input := [.True], output := [.Unknown] },
    { input := [.False], output := [.False] },
    { input := [.Unknown], output := [.False] }], steps := [] },
  { name := "lift_output_edit_two_layer", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.False], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], steps := [{ layer := 1, row := 0, beforeW := [.True, .Unknown], beforeB := .False, afterW := [.True, .True], afterB := .False, changed := 1, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] }] },
  { name := "lift_hidden_row_pushback", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.Unknown] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], steps := [{ layer := 0, row := 1, beforeW := [.Unknown, .True], beforeB := .Unknown, afterW := [.True, .True], afterB := .False, changed := 2, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] }] }
]

/-- Rust 计划中每一步的 `makeStep` 对拍表。 -/
def liftStepCases : List LiftStepCase := [
  { name := "lift_output_edit_1x1_step0", layer := { rows := 1, cols := 1, w := [[.True]], b := [.False], resid := false }, layerIndex := 0, row := 0, afterW := [.Unknown], afterB := .False, changed := 1, constraints := [{ input := [.True], target := .False }, { input := [.False], target := .False }, { input := [.Unknown], target := .False }], expected := { layer := 0, row := 0, beforeW := [.True], beforeB := .False, afterW := [.Unknown], afterB := .False, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }, { input := [.False], target := .False, preactivation := -1 }, { input := [.Unknown], target := .False, preactivation := -1 }] } },
  { name := "lift_output_edit_two_layer_step0", layer := { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.False], resid := false }, layerIndex := 1, row := 0, afterW := [.True, .True], afterB := .False, changed := 1, constraints := [{ input := [.True, .True], target := .True }, { input := [.True, .False], target := .False }, { input := [.False, .True], target := .False }, { input := [.False, .False], target := .False }], expected := { layer := 1, row := 0, beforeW := [.True, .Unknown], beforeB := .False, afterW := [.True, .True], afterB := .False, changed := 1, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] } },
  { name := "lift_hidden_row_pushback_step0", layer := { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, layerIndex := 0, row := 1, afterW := [.True, .True], afterB := .False, changed := 2, constraints := [{ input := [.True, .True], target := .True }, { input := [.True, .False], target := .False }, { input := [.False, .True], target := .False }, { input := [.False, .False], target := .False }], expected := { layer := 0, row := 1, beforeW := [.Unknown, .True], beforeB := .Unknown, afterW := [.True, .True], afterB := .False, changed := 2, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] } }
]

/-- Rust 侧真跑失败诊断得到的输出行无解用例表。 -/
def liftRowInfeasibleCases : List LiftRowInfeasibleCase := [
  { name := "lift_row_infeasible_output", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, samples := [{ input := [.True, .True], output := [.False] }], maxChanges := 1 }
]

/-- 计划成功路径的独立复核门与 `verifyPlan` 与 Rust 一致。 -/
theorem lift_solved_agree : liftSolvedCases.all LiftSolvedCase.agree = true := by decide

/-- 计划步骤构造 `makeStep` 的字段、见证与复核与 Rust 逐例一致。 -/
theorem lift_step_agree : liftStepCases.all LiftStepCase.agree = true := by decide

/-- 单层输出行无解：失败门与 `outputConstraints` 穷举参照一致。 -/
theorem lift_row_infeasible_agree : liftRowInfeasibleCases.all LiftRowInfeasibleCase.agree = true := by decide

end PlanLift

end WspVectors
