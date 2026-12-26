/-
自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`
来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply` / `Journal::undo` / `plan::verify_plan`）
-/
import TritFormal.WspVectorsRuntime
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

section NetF32Vectors

open TritFormal.WSP
open TritFormal.WSP.NetF32

structure NfScalesCase where
name : String
rows : Nat
cols : Nat
trits : List Trit
bias : List Trit
scales : List UInt32
accepted : Bool
deriving DecidableEq

def NfScalesCase.agree (c : NfScalesCase) : Bool :=
(withScalesF c.rows c.cols c.trits c.bias c.scales).isSome == c.accepted

/-- Rust `Layer::with_scales` 的构造门用例。 -/
def nfScalesCases : List NfScalesCase := [
  { name := "valid_basic", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], accepted := true },
  { name := "rows_zero", rows := 0, cols := 2, trits := [], bias := [], scales := [], accepted := false },
  { name := "cols_zero", rows := 2, cols := 0, trits := [], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], accepted := false },
  { name := "trits_short", rows := 2, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], accepted := false },
  { name := "trits_long", rows := 2, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], accepted := false },
  { name := "bias_short", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216, 1056964608], accepted := false },
  { name := "bias_long", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True, Ternary.False], scales := [1065353216, 1056964608], accepted := false },
  { name := "scales_short", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216], accepted := false },
  { name := "scales_long", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1065353216, 1073741824], accepted := false },
  { name := "scale_zero", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [0], accepted := false },
  { name := "scale_neg_zero", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2147483648], accepted := false },
  { name := "scale_negative", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [3212836864], accepted := false },
  { name := "scale_inf", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2139095040], accepted := false },
  { name := "scale_neg_inf", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [4286578688], accepted := false },
  { name := "scale_qnan", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2143289344], accepted := false },
  { name := "scale_snan", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2139095041], accepted := false },
  { name := "scale_neg_nan", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [4290772992], accepted := false },
  { name := "scale_min_subnormal", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1], accepted := true },
  { name := "scale_max_finite", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2139095039], accepted := true },
  { name := "scale_one", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], accepted := true },
  { name := "scale_neg_tiny", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2147483649], accepted := false }
]

theorem nf_scales_agree : nfScalesCases.all NfScalesCase.agree = true := by decide

structure NfBiasCase where
name : String
rows : Nat
cols : Nat
trits : List Trit
bias : List Trit
scales : List UInt32
initial : List UInt32
values : List UInt32
expected : Option (List UInt32)
deriving DecidableEq

def NfBiasCase.startLayer (c : NfBiasCase) : LayerF :=
{ rows := c.rows, cols := c.cols, trits := c.trits, bias := c.bias
, scales := c.scales, biasF := c.initial, resid := false }

def NfBiasCase.agree (c : NfBiasCase) : Bool :=
((withBiasF32F c.startLayer c.values).map (fun l => l.biasF)) == c.expected

/-- Rust `Layer::with_bias_f32` 的写入 / 清空 / 拒绝用例。 -/
def nfBiasCases : List NfBiasCase := [
  { name := "set_valid", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [1048576000, 3204448256], expected := some [1048576000, 3204448256] },
  { name := "set_zero_and_neg_zero", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [0, 2147483648], expected := some [0, 2147483648] },
  { name := "set_subnormal_and_max", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [1, 2139095039], expected := some [1, 2139095039] },
  { name := "clear_already_empty", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [], expected := some [] },
  { name := "clear_existing", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [1048576000, 3204448256], values := [], expected := some [] },
  { name := "replace_existing", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [1048576000, 3204448256], values := [1069547520, 1075838976], expected := some [1069547520, 1075838976] },
  { name := "len_short", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [1048576000], expected := none },
  { name := "len_long", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [1048576000, 3204448256, 1065353216], expected := none },
  { name := "nan", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [1048576000, 2143289344], expected := none },
  { name := "inf", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [2139095040, 3204448256], expected := none },
  { name := "neg_inf", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [1048576000, 3204448256], values := [3204448256, 4286578688], expected := none },
  { name := "neg_nan", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [4290772992, 0], expected := none }
]

theorem nf_bias_f32_agree : nfBiasCases.all NfBiasCase.agree = true := by decide

structure NfSignCase where
bits : UInt32
expected : Trit
deriving DecidableEq

def NfSignCase.agree (c : NfSignCase) : Bool := signF32 c.bits == c.expected

/-- `sign_f32` 对 -0.0 / NaN / ±∞ / subnormal / 有限非零的位模式判定。 -/
def nfSignCases : List NfSignCase := [
  { bits := 2147483648, expected := Ternary.Unknown },
  { bits := 0, expected := Ternary.Unknown },
  { bits := 2143289344, expected := Ternary.Unknown },
  { bits := 2139095041, expected := Ternary.Unknown },
  { bits := 4290772992, expected := Ternary.Unknown },
  { bits := 4286578689, expected := Ternary.Unknown },
  { bits := 2139095040, expected := Ternary.True },
  { bits := 4286578688, expected := Ternary.False },
  { bits := 1, expected := Ternary.True },
  { bits := 2147483649, expected := Ternary.False },
  { bits := 8388607, expected := Ternary.True },
  { bits := 2155872255, expected := Ternary.False },
  { bits := 8388608, expected := Ternary.True },
  { bits := 2155872256, expected := Ternary.False },
  { bits := 2139095039, expected := Ternary.True },
  { bits := 4286578687, expected := Ternary.False },
  { bits := 1065353216, expected := Ternary.True },
  { bits := 3212836864, expected := Ternary.False }
]

theorem nf_sign_f32_agree : nfSignCases.all NfSignCase.agree = true := by decide

structure NfReadoutCase where
name : String
layers : List LayerF
input : List UInt32
expected : Option (List UInt32)
deriving DecidableEq

def NfReadoutCase.agree (c : NfReadoutCase) : Bool :=
readoutF c.layers c.input == c.expected

/-- Rust `Net::readout` 的 f32 乘加 / 符号判决 / `raw_trit` 逐位用例。 -/
def nfReadoutCases : List NfReadoutCase := [
  { name := "single_layer_raw",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [], resid := false }],
    input := [1036831949, 1045220557],
    expected := some [1055286887, 3192704205] },
  { name := "single_layer_sequential_rounding",
    layers := [{ rows := 1, cols := 3, trits := [Ternary.True, Ternary.True, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1266679808, 1065353216, 1065353216],
    expected := some [1266679808] },
  { name := "single_layer_scale_roundtrip",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.True], scales := [1036831949], biasF := [], resid := false }],
    input := [1079194419],
    expected := some [1054615799] },
  { name := "single_layer_subnormal_scale",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1], biasF := [], resid := false }],
    input := [1056964608, 1069547520, 1077936128],
    expected := none },
  { name := "single_layer_overflow_inf",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.True], scales := [2139095039], biasF := [], resid := false }],
    input := [1073741824],
    expected := some [2139095040] },
  { name := "two_layer_with_bias_f32",
    layers := [{ rows := 2, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.False], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1073741824], biasF := [1048576000, 3204448256], resid := false }],
    input := [1056964608, 3217031168, 1073741824],
    expected := some [1069547520, 3235905536] },
  { name := "two_layer_input_short",
    layers := [{ rows := 2, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.False], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1073741824], biasF := [1048576000, 3204448256], resid := false }],
    input := [1056964608, 3217031168],
    expected := none },
  { name := "two_layer_input_long",
    layers := [{ rows := 2, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.False], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1073741824], biasF := [1048576000, 3204448256], resid := false }],
    input := [1056964608, 3217031168, 1073741824, 0],
    expected := none },
  { name := "three_layer_sign_activate_raw_trit",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.True, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1069547520], biasF := [], resid := false }, { rows := 3, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.True, Ternary.Unknown, Ternary.True], bias := [Ternary.Unknown, Ternary.True, Ternary.False], scales := [1065353216, 1048576000, 1073741824], biasF := [], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.True, Ternary.Unknown, Ternary.True, Ternary.False], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1040187392], biasF := [], resid := false }],
    input := [1036831949, 3215353446],
    expected := some [1065353216, 0] },
  { name := "three_layer_negative_hidden",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.True, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1069547520], biasF := [], resid := false }, { rows := 3, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.True, Ternary.Unknown, Ternary.True], bias := [Ternary.Unknown, Ternary.True, Ternary.False], scales := [1065353216, 1048576000, 1073741824], biasF := [], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.True, Ternary.Unknown, Ternary.True, Ternary.False], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1040187392], biasF := [], resid := false }],
    input := [3229614080, 3192704205],
    expected := some [3212836864, 1048576000] },
  { name := "bound_neg_zero",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2147483648],
    expected := some [0] },
  { name := "bound_pos_zero",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [0],
    expected := some [0] },
  { name := "bound_qnan",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2143289344],
    expected := some [0] },
  { name := "bound_snan",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2139095041],
    expected := some [0] },
  { name := "bound_neg_nan",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [4290772992],
    expected := some [0] },
  { name := "bound_pos_inf",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2139095040],
    expected := some [1065353216] },
  { name := "bound_neg_inf",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [4286578688],
    expected := some [3212836864] },
  { name := "bound_min_subnormal",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1],
    expected := some [1065353216] },
  { name := "bound_neg_min_subnormal",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2147483649],
    expected := some [3212836864] },
  { name := "bound_max_finite",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2139095039],
    expected := some [1065353216] },
  { name := "bound_neg_max_finite",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [4286578687],
    expected := some [3212836864] },
  { name := "bound_one",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1065353216],
    expected := some [1065353216] },
  { name := "bound_neg_one",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [3212836864],
    expected := some [3212836864] },
  { name := "first_layer_underflow_to_zero",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1056964608],
    expected := some [0] },
  { name := "first_layer_tie_even_to_pos",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1069547520],
    expected := some [1065353216] },
  { name := "first_layer_overflow_to_pos",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.True], scales := [2139095039], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1073741824],
    expected := some [1065353216] },
  { name := "first_layer_nan_is_zero",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2143289344],
    expected := some [0] },
  { name := "residual_flags_ignored_by_readout",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := true }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := true }],
    input := [3221225472],
    expected := some [3212836864] }
]

set_option maxRecDepth 200000 in
theorem nf_readout_agree : nfReadoutCases.all NfReadoutCase.agree = true := by decide

structure NfPermuteCase where
name : String
layers : List LayerF
layer : Nat
perm : List Nat
expected : Option (List LayerF)
deriving DecidableEq

def NfPermuteCase.agree (c : NfPermuteCase) : Bool :=
permuteRowsF c.layers c.layer c.perm == c.expected

/-- Rust `Net::permute_rows` 的成功置换与拒绝路径用例。 -/
def nfPermuteCases : List NfPermuteCase := [
  { name := "two_layer_perm_3", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0, 1], expected := some [{ rows := 3, cols := 3, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.False, Ternary.True, Ternary.Unknown], scales := [1073741824, 1056964608, 1067450368], biasF := [1065353216, 1048576000, 3204448256], resid := false }, { rows := 2, cols := 3, trits := [Ternary.False, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.False, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }] },
  { name := "two_layer_identity_perm", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [0, 1, 2], expected := some [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }] },
  { name := "three_layer_perm_last_hidden", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1069547520, 1048576000], biasF := [1073741824, 3221225472], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }], layer := 1, perm := [1, 0], expected := some [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 2, cols := 2, trits := [Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False], bias := [Ternary.Unknown, Ternary.True], scales := [1048576000, 1069547520], biasF := [3221225472, 1073741824], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }] },
  { name := "residual_target_rejected", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [], resid := true }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0, 1], expected := none },
  { name := "residual_next_rejected", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1065353216, 1065353216, 1065353216], biasF := [], resid := false }, { rows := 3, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.True], bias := [Ternary.Unknown, Ternary.Unknown, Ternary.Unknown], scales := [1065353216, 1065353216, 1065353216], biasF := [], resid := true }, { rows := 1, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0, 1], expected := none },
  { name := "residual_hidden_rejected", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1065353216, 1065353216, 1065353216], biasF := [], resid := false }, { rows := 3, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.True], bias := [Ternary.Unknown, Ternary.Unknown, Ternary.Unknown], scales := [1065353216, 1065353216, 1065353216], biasF := [], resid := true }, { rows := 1, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }], layer := 1, perm := [2, 0, 1], expected := none },
  { name := "output_layer_rejected", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 1, perm := [1, 0], expected := none },
  { name := "single_layer_output_rejected", layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }], layer := 0, perm := [0], expected := none },
  { name := "layer_out_of_bounds", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 2, perm := [0], expected := none },
  { name := "perm_too_short", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0], expected := none },
  { name := "perm_too_long", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0, 1, 0], expected := none },
  { name := "perm_duplicate", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 2, 1], expected := none },
  { name := "perm_out_of_range", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0, 3], expected := none }
]

/-- Rust `Net::state_hash` 的 FNV-1a 64 数值用例：每个用例按 ≤12 字节分块，
每块单独 `decide`，再用 `fnvBytes_append` 拼回整条哈希（避开 kernel 对
45 字节以上 Nat 折叠的递归深度限制）。 -/

theorem nf_hash_0 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = 8189561772960380888 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] = 16017767204982922434 := by decide
  have e3 : fnvBytes 16017767204982922434 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 597588948365403644 := by decide
  have e4 : fnvBytes 597588948365403644 [1, 255, 0] = 8189561772960380888 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_1 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1077936128, 1040187392], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1048576000], biasF := [], resid := false }] = 8189561772960380888 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1077936128, 1040187392], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1048576000], biasF := [], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] = 16017767204982922434 := by decide
  have e3 : fnvBytes 16017767204982922434 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 597588948365403644 := by decide
  have e4 : fnvBytes 597588948365403644 [1, 255, 0] = 8189561772960380888 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_2 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [1048576000, 3204448256], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [1077936128], resid := false }] = 8189561772960380888 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [1048576000, 3204448256], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [1077936128], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] = 16017767204982922434 := by decide
  have e3 : fnvBytes 16017767204982922434 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 597588948365403644 := by decide
  have e4 : fnvBytes 597588948365403644 [1, 255, 0] = 8189561772960380888 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_3 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = 7284854023248387261 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 255, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 255, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 255, 0, 1, 1, 255, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [0, 1, 255, 0, 1, 1, 255, 1, 0, 0, 0, 0] = 18374080464465602053 := by decide
  have e3 : fnvBytes 18374080464465602053 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 13082709443062134095 := by decide
  have e4 : fnvBytes 13082709443062134095 [1, 255, 0] = 7284854023248387261 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_4 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.True, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = 7841834554492566886 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.True, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0] = 15774041751631023852 := by decide
  have e3 : fnvBytes 15774041751631023852 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 3436105841286421842 := by decide
  have e4 : fnvBytes 3436105841286421842 [1, 255, 0] = 7841834554492566886 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_5 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := true }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = 14422521057472319691 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := true }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 1, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 1, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [1, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [1, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] = 11725248505816082095 := by decide
  have e3 : fnvBytes 11725248505816082095 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 5471944473740423973 := by decide
  have e4 : fnvBytes 5471944473740423973 [1, 255, 0] = 14422521057472319691 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_6 : stateHash [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }] = 9569602557161128299 := by
  have hb : stateBytes [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }] = [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0] = 18383369606874523765 := by decide
  have e1 : fnvBytes 18383369606874523765 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 16725870342094316839 := by decide
  have e2 : fnvBytes 16725870342094316839 [0, 1, 255, 0] = 9569602557161128299 := by decide
  rw [e0, e1, e2]

end NetF32Vectors

section NetRestVectors

open TritFormal.WSP
open TritFormal.WSP.NetF32
open TritFormal.WSP.NetRest

structure NfAccessCase where
name : String
layer : LayerF
biasF : List UInt32
scales : List UInt32
resid : Bool
restored : List UInt32
restoredLayer : LayerF
residualized : LayerF
deriving DecidableEq

def NfAccessCase.agree (c : NfAccessCase) : Bool :=
biasF32 c.layer == c.biasF && layerScales c.layer == c.scales &&
isResidualF c.layer == c.resid &&
restoreBiasF32 c.layer c.restored == c.restoredLayer &&
residualF c.layer == c.residualized

/-- Rust `Layer::bias_f32` / `scales` / `restore_bias_f32` / `residual` 用例。 -/
def nfAccessCases : List NfAccessCase := [
  { name := "access_no_bias", layer := { rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [], resid := false }, biasF := [], scales := [1056964608, 1048576000], resid := false, restored := [0, 0], restoredLayer := { rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [0, 0], resid := false }, residualized := { rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [], resid := true } },
  { name := "access_with_bias", layer := { rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1073741824], biasF := [1048576000, 3204448256], resid := false }, biasF := [1048576000, 3204448256], scales := [1065353216, 1073741824], resid := false, restored := [1069547520, 3222274048], restoredLayer := { rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1073741824], biasF := [1069547520, 3222274048], resid := false }, residualized := { rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1073741824], biasF := [1048576000, 3204448256], resid := true } },
  { name := "access_already_resid", layer := { rows := 1, cols := 2, trits := [Ternary.True, Ternary.Unknown], bias := [Ternary.True], scales := [1056964608], biasF := [1077936128], resid := true }, biasF := [1077936128], scales := [1056964608], resid := true, restored := [1073741824], restoredLayer := { rows := 1, cols := 2, trits := [Ternary.True, Ternary.Unknown], bias := [Ternary.True], scales := [1056964608], biasF := [1073741824], resid := true }, residualized := { rows := 1, cols := 2, trits := [Ternary.True, Ternary.Unknown], bias := [Ternary.True], scales := [1056964608], biasF := [1077936128], resid := true } }
]

theorem nf_access_agree : nfAccessCases.all NfAccessCase.agree = true := by decide

structure NfAreaCase where
name : String
rows : Nat
cols : Nat
expected : AreaOutcome
deriving DecidableEq

def NfAreaCase.agree (c : NfAreaCase) : Bool :=
checkedAreaF c.rows c.cols == c.expected

/-- Rust `net/shape.rs::checked_area` 的零维 / 合法 / 64 位溢出用例。 -/
def nfAreaCases : List NfAreaCase := [
  { name := "area_rows_zero", rows := 0, cols := 2, expected := AreaOutcome.empty },
  { name := "area_cols_zero", rows := 2, cols := 0, expected := AreaOutcome.empty },
  { name := "area_both_zero", rows := 0, cols := 0, expected := AreaOutcome.empty },
  { name := "area_one", rows := 1, cols := 1, expected := AreaOutcome.ok 1 },
  { name := "area_two_by_three", rows := 2, cols := 3, expected := AreaOutcome.ok 6 },
  { name := "area_overflow_max_two", rows := 18446744073709551615, cols := 2, expected := AreaOutcome.overflow },
  { name := "area_large_ok", rows := 65536, cols := 65536, expected := AreaOutcome.ok 4294967296 },
  { name := "area_max_by_one", rows := 18446744073709551615, cols := 1, expected := AreaOutcome.ok 18446744073709551615 }
]

theorem nf_area_agree : nfAreaCases.all NfAreaCase.agree = true := by decide

structure NfForwardCase where
name : String
layers : List LayerF
input : List Trit
expected : Option (List Trit)
deriving DecidableEq

def NfForwardCase.agree (c : NfForwardCase) : Bool :=
forwardF c.layers c.input == c.expected

/-- Rust `Net::forward` 的残差跳连同形 / 异形 / 长度错误 / 双层路径。 -/
def nfForwardCases : List NfForwardCase := [
  { name := "fwd_single_plain", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1065353216, 1056964608], biasF := [], resid := false }], input := [Ternary.True, Ternary.False], expected := some [Ternary.True, Ternary.False] },
  { name := "fwd_single_resid_same", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1065353216, 1056964608], biasF := [], resid := true }], input := [Ternary.True, Ternary.False], expected := some [Ternary.True, Ternary.False] },
  { name := "fwd_single_resid_shape_none", layers := [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.True], scales := [1065353216], biasF := [], resid := true }], input := [Ternary.True, Ternary.False], expected := none },
  { name := "fwd_single_plain_shape_ok", layers := [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.True], scales := [1065353216], biasF := [], resid := false }], input := [Ternary.True, Ternary.False], expected := some [Ternary.True] },
  { name := "fwd_two_layer_resid_middle", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1065353216, 1056964608], biasF := [], resid := true }, { rows := 2, cols := 2, trits := [Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1056964608, 1065353216], biasF := [], resid := false }], input := [Ternary.False, Ternary.True], expected := some [Ternary.Unknown, Ternary.True] },
  { name := "fwd_two_layer_plain", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1065353216, 1056964608], biasF := [], resid := false }, { rows := 2, cols := 2, trits := [Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1056964608, 1065353216], biasF := [], resid := false }], input := [Ternary.False, Ternary.True], expected := some [Ternary.False, Ternary.True] },
  { name := "fwd_input_len_bad", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1065353216, 1056964608], biasF := [], resid := true }], input := [Ternary.True], expected := none }
]

theorem nf_forward_agree : nfForwardCases.all NfForwardCase.agree = true := by decide

end NetRestVectors

section RepairSearchVectors

open TritFormal.WSP
open TritFormal.WSP.NetF32
open TritFormal.WSP.RepairSearch

structure RepairSearchCase where
name : String
net : List LayerF
oracle : List ProbeEntry
opts : ROpts
expected : Option RRepair
deriving DecidableEq

def RepairSearchCase.agree (c : RepairSearchCase) : Bool :=
repairModel c.net c.oracle c.opts == c.expected

/-- Rust `repair` 搜索控制流（候选 / scope / 剪枝 / 半径 1、2 / 束搜索 / keep）用例；
Oracle loss 与 energy 由 Rust 真跑取表，Lean 做 f32 位 `total_cmp` 排序。 -/
def repairSearchCases : List RepairSearchCase := [
  { name := "bfs_distance1",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 8, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True], beforeLoss := 6, afterLoss := 0, evaluated := 2 } },
  { name := "bfs_distance2",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown], beforeLoss := 9, afterLoss := 0, evaluated := 13 } },
  { name := "bfs_budget_exhausted",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 1, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := none },
    expected := none },
  { name := "zero_loss_keep_ok",
    net := [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1118167596 }, { key := 10341220026436533901, loss := 6, energy := 1116392645 }, { key := 9569652035184397794, loss := 4, energy := 1111213144 }, { key := 9457877891845510671, loss := 9, energy := 1120718021 }, { key := 10217933986612900918, loss := 6, energy := 1116316550 }, { key := 9593295933232716513, loss := 6, energy := 1115999429 }, { key := 9459003791752609510, loss := 7, energy := 1118167596 }, { key := 10216808086705802079, loss := 6, energy := 1116392645 }, { key := 9594421833139815352, loss := 4, energy := 1111213144 }, { key := 9675184270490550425, loss := 8, energy := 1119300653 }, { key := 10341080388459751104, loss := 6, energy := 1116203773 }, { key := 9569602557161128299, loss := 4, energy := 1110857818 }, { key := 9458041719078114110, loss := 6, energy := 1116465917 }, { key := 10217682198450040599, loss := 6, energy := 1115978219 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1119300653 }, { key := 10216725623333686254, loss := 6, energy := 1116203773 }, { key := 9594473510186341269, loss := 4, energy := 1110857818 }, { key := 9675183170978922214, loss := 7, energy := 1118167596 }, { key := 10341081487971379315, loss := 6, energy := 1116392645 }, { key := 9569601457649500088, loss := 4, energy := 1111213144 }, { key := 9458042818589742321, loss := 9, energy := 1120718021 }, { key := 10217681098938412388, loss := 6, energy := 1116316550 }, { key := 9593518034581615135, loss := 6, energy := 1115999429 }, { key := 9458997194682840244, loss := 7, energy := 1118167596 }, { key := 10216726722845314465, loss := 6, energy := 1116392645 }, { key := 9594472410674713058, loss := 4, energy := 1111213144 }],
    opts := { maxEdits := 8, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := some [{ key := 9675176573909152948, loss := 7, energy := 0 }, { key := 10341220026436533901, loss := 6, energy := 0 }, { key := 9569652035184397794, loss := 4, energy := 0 }, { key := 9457877891845510671, loss := 9, energy := 0 }, { key := 10217933986612900918, loss := 6, energy := 0 }, { key := 9593295933232716513, loss := 6, energy := 0 }, { key := 9459003791752609510, loss := 7, energy := 0 }, { key := 10216808086705802079, loss := 6, energy := 0 }, { key := 9594421833139815352, loss := 4, energy := 0 }, { key := 9675184270490550425, loss := 8, energy := 0 }, { key := 10341080388459751104, loss := 6, energy := 0 }, { key := 9569602557161128299, loss := 4, energy := 0 }, { key := 9458041719078114110, loss := 6, energy := 0 }, { key := 10217682198450040599, loss := 6, energy := 0 }, { key := 9593516935069986924, loss := 0, energy := 0 }, { key := 9458998294194468455, loss := 8, energy := 0 }, { key := 10216725623333686254, loss := 6, energy := 0 }, { key := 9594473510186341269, loss := 4, energy := 0 }, { key := 9675183170978922214, loss := 7, energy := 0 }, { key := 10341081487971379315, loss := 6, energy := 0 }, { key := 9569601457649500088, loss := 4, energy := 0 }, { key := 9458042818589742321, loss := 9, energy := 0 }, { key := 10217681098938412388, loss := 6, energy := 0 }, { key := 9593518034581615135, loss := 6, energy := 0 }, { key := 9458997194682840244, loss := 7, energy := 0 }, { key := 10216726722845314465, loss := 6, energy := 0 }, { key := 9594472410674713058, loss := 4, energy := 0 }] },
    expected := some { patch := [], beforeLoss := 0, afterLoss := 0, evaluated := 0 } },
  { name := "zero_loss_keep_reject",
    net := [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1100690196 }, { key := 9569652035184397794, loss := 4, energy := 1099401393 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1099117332 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1101836469 }, { key := 10341080388459751104, loss := 6, energy := 1099934709 }, { key := 9569602557161128299, loss := 4, energy := 1098473833 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1099032493 }, { key := 9593516935069986924, loss := 0, energy := 1096767465 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1098473833 }, { key := 9675183170978922214, loss := 7, energy := 1102547121 }, { key := 10341081487971379315, loss := 6, energy := 1100690196 }, { key := 9569601457649500088, loss := 4, energy := 1099401393 }, { key := 9458042818589742321, loss := 9, energy := 1102263060 }, { key := 10217681098938412388, loss := 6, energy := 1100385816 }, { key := 9593518034581615135, loss := 6, energy := 1099117332 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1100690196 }, { key := 9594472410674713058, loss := 4, energy := 1099401393 }],
    opts := { maxEdits := 8, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := some [{ key := 9675176573909152948, loss := 0, energy := 0 }, { key := 10341220026436533901, loss := 1, energy := 0 }, { key := 9569652035184397794, loss := 1, energy := 0 }, { key := 9457877891845510671, loss := 0, energy := 0 }, { key := 10217933986612900918, loss := 0, energy := 0 }, { key := 9593295933232716513, loss := 1, energy := 0 }, { key := 9459003791752609510, loss := 0, energy := 0 }, { key := 10216808086705802079, loss := 0, energy := 0 }, { key := 9594421833139815352, loss := 0, energy := 0 }, { key := 9675184270490550425, loss := 1, energy := 0 }, { key := 10341080388459751104, loss := 1, energy := 0 }, { key := 9569602557161128299, loss := 1, energy := 0 }, { key := 9458041719078114110, loss := 0, energy := 0 }, { key := 10217682198450040599, loss := 1, energy := 0 }, { key := 9593516935069986924, loss := 1, energy := 0 }, { key := 9458998294194468455, loss := 0, energy := 0 }, { key := 10216725623333686254, loss := 0, energy := 0 }, { key := 9594473510186341269, loss := 1, energy := 0 }, { key := 9675183170978922214, loss := 1, energy := 0 }, { key := 10341081487971379315, loss := 1, energy := 0 }, { key := 9569601457649500088, loss := 1, energy := 0 }, { key := 9458042818589742321, loss := 1, energy := 0 }, { key := 10217681098938412388, loss := 1, energy := 0 }, { key := 9593518034581615135, loss := 1, energy := 0 }, { key := 9458997194682840244, loss := 0, energy := 0 }, { key := 10216726722845314465, loss := 1, energy := 0 }, { key := 9594472410674713058, loss := 1, energy := 0 }] },
    expected := none },
  { name := "max_edits_zero",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 0, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := none },
    expected := none },
  { name := "heuristic_radius1",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.False], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 1, energy := 1067981071 }, { key := 10341220026436533901, loss := 1, energy := 1060204706 }, { key := 9569652035184397794, loss := 0, energy := 1050698811 }, { key := 9457877891845510671, loss := 1, energy := 1074274182 }, { key := 10217933986612900918, loss := 1, energy := 1067981071 }, { key := 9593295933232716513, loss := 1, energy := 1060204706 }, { key := 9459003791752609510, loss := 1, energy := 1078139916 }, { key := 10216808086705802079, loss := 1, energy := 1074274182 }, { key := 9594421833139815352, loss := 1, energy := 1067981071 }, { key := 9675184270490550425, loss := 1, energy := 1060204706 }, { key := 10341080388459751104, loss := 0, energy := 1050698811 }, { key := 9569602557161128299, loss := 0, energy := 1040316504 }, { key := 9458041719078114110, loss := 1, energy := 1067981071 }, { key := 10217682198450040599, loss := 1, energy := 1060204706 }, { key := 9593516935069986924, loss := 0, energy := 1050698811 }, { key := 9458998294194468455, loss := 1, energy := 1074274182 }, { key := 10216725623333686254, loss := 1, energy := 1067981071 }, { key := 9594473510186341269, loss := 1, energy := 1060204706 }, { key := 9675183170978922214, loss := 0, energy := 1050698811 }, { key := 10341081487971379315, loss := 0, energy := 1040316504 }, { key := 9569601457649500088, loss := 0, energy := 1028064012 }, { key := 9458042818589742321, loss := 1, energy := 1060204706 }, { key := 10217681098938412388, loss := 0, energy := 1050698811 }, { key := 9593518034581615135, loss := 0, energy := 1040316504 }, { key := 9458997194682840244, loss := 1, energy := 1067981071 }, { key := 10216726722845314465, loss := 1, energy := 1060204706 }, { key := 9594472410674713058, loss := 0, energy := 1050698811 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.Unknown], beforeLoss := 1, afterLoss := 0, evaluated := 1 } },
  { name := "heuristic_radius2",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown], beforeLoss := 9, afterLoss := 0, evaluated := 13 } },
  { name := "heuristic_radius1_none",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 1, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := none },
  { name := "heuristic_skip_pairs_beam_depth2",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 0, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown], beforeLoss := 9, afterLoss := 0, evaluated := 9 } },
  { name := "beam_width_one_depth3",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.False], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 3, beamWidth := 1, exhaustivePairs := 0, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown, .setTrit 0 0 1 Ternary.Unknown], beforeLoss := 7, afterLoss := 0, evaluated := 12 } },
  { name := "beam_depth3",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.False], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 3, beamWidth := 64, exhaustivePairs := 0, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown, .setTrit 0 0 1 Ternary.Unknown], beforeLoss := 7, afterLoss := 0, evaluated := 19 } },
  { name := "scope_order_radius2",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := some [.setBias 0 0 Ternary.Unknown, .setTrit 0 0 0 Ternary.True], rowOps := false, keepTable := none },
    expected := some { patch := [.setBias 0 0 Ternary.Unknown, .setTrit 0 0 0 Ternary.True], beforeLoss := 9, afterLoss := 0, evaluated := 3 } },
  { name := "scope_row_negate",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 1, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := some [.setTrit 0 0 0 Ternary.Unknown], rowOps := true, keepTable := none },
    expected := some { patch := [.negateRow 0 0], beforeLoss := 6, afterLoss := 0, evaluated := 2 } },
  { name := "scope_row_swap",
    net := [{ rows := 2, cols := 1, trits := [Ternary.False, Ternary.True], bias := [Ternary.Unknown, Ternary.Unknown], scales := [1065353216, 1065353216], biasF := [], resid := false }],
    oracle := [{ key := 221513930059990993, loss := 3, energy := 1086883894 }, { key := 10299446705208461142, loss := 3, energy := 1084380903 }, { key := 13742448571932437479, loss := 3, energy := 1082689590 }, { key := 9266541900591641968, loss := 3, energy := 1088575207 }, { key := 6842537062197294571, loss := 3, energy := 1086072215 }, { key := 13839628914456770394, loss := 3, energy := 1084380902 }, { key := 10038109891843778075, loss := 3, energy := 1090798619 }, { key := 6070969070945158464, loss := 3, energy := 1088575206 }, { key := 14121430446135481861, loss := 3, energy := 1086883894 }, { key := 411791014354018034, loss := 3, energy := 1085177527 }, { key := 10484094289967183213, loss := 3, energy := 1082576472 }, { key := 13515579740658738908, loss := 2, energy := 1079836012 }, { key := 9225446553983764307, loss := 3, energy := 1086868840 }, { key := 6807071215124721880, loss := 3, energy := 1084267784 }, { key := 13725913023843193705, loss := 2, energy := 1082674535 }, { key := 9849521657410304680, loss := 3, energy := 1089371831 }, { key := 6182996111698181507, loss := 3, energy := 1086770775 }, { key := 14349988127269734078, loss := 3, energy := 1085177527 }, { key := 411228064400563227, loss := 3, energy := 1086883894 }, { key := 10485220189874282052, loss := 2, energy := 1084380903 }, { key := 13514453840751640069, loss := 2, energy := 1082689590 }, { key := 9226009503937219114, loss := 3, energy := 1088575207 }, { key := 6805945315217623041, loss := 2, energy := 1086072215 }, { key := 13727038923750292544, loss := 2, energy := 1084380903 }, { key := 9848395757503205841, loss := 3, energy := 1090798619 }, { key := 6183559061651636314, loss := 3, energy := 1088575207 }, { key := 14349425177316279271, loss := 3, energy := 1086883894 }, { key := 221559010036747644, loss := 3, energy := 1085177527 }, { key := 10299546760766628343, loss := 2, energy := 1082674535 }, { key := 13742172594513756518, loss := 2, energy := 1079836013 }, { key := 9266364879219499997, loss := 3, energy := 1086770775 }, { key := 6842305065243742050, loss := 3, energy := 1084267784 }, { key := 13839772950480066035, loss := 3, energy := 1082576471 }, { key := 10037842710518122802, loss := 3, energy := 1089371831 }, { key := 6070827233945119245, loss := 3, energy := 1086868839 }, { key := 14121484322205264200, loss := 3, energy := 1085177526 }, { key := 411917458191262299, loss := 2, energy := 1083471160 }, { key := 10484165758223016928, loss := 2, energy := 1079609777 }, { key := 13515464291937776753, loss := 0, energy := 1076423278 }, { key := 9225232149216263162, loss := 2, energy := 1085064408 }, { key := 6806911785938631285, loss := 2, energy := 1082463353 }, { key := 13725940511633898980, loss := 2, energy := 1079609776 }, { key := 9849397412596316837, loss := 2, energy := 1087665464 }, { key := 6182746522558577610, loss := 2, energy := 1085064408 }, { key := 14350105775013952655, loss := 2, energy := 1083471159 }, { key := 410960883074907954, loss := 3, energy := 1085177526 }, { key := 10485122333339371273, loss := 2, energy := 1082674534 }, { key := 13514507716821422408, loss := 2, energy := 1079836013 }, { key := 9226188724332617507, loss := 3, energy := 1086770775 }, { key := 6805955210822276940, loss := 3, energy := 1084267784 }, { key := 13726897086750253325, loss := 3, energy := 1082576471 }, { key := 9848440837479962492, loss := 3, energy := 1089371831 }, { key := 6183703097674931955, loss := 3, energy := 1086868839 }, { key := 14349149199897598310, loss := 3, energy := 1085177527 }, { key := 221560109548375855, loss := 3, energy := 1086883894 }, { key := 10299545661255000132, loss := 2, energy := 1084380902 }, { key := 13742173694025384729, loss := 2, energy := 1082689589 }, { key := 9266363779707871786, loss := 3, energy := 1088575207 }, { key := 6842306164755370261, loss := 2, energy := 1086072215 }, { key := 13839771850968437824, loss := 2, energy := 1084380902 }, { key := 10037843810029751013, loss := 3, energy := 1090798619 }, { key := 6070826134433491034, loss := 3, energy := 1088575207 }, { key := 14121485421716892411, loss := 3, energy := 1086883894 }, { key := 411916358679634088, loss := 3, energy := 1085177527 }, { key := 10484166857734645139, loss := 3, energy := 1082576471 }, { key := 13515463192426148542, loss := 2, energy := 1079836012 }, { key := 9225233248727891373, loss := 3, energy := 1086868840 }, { key := 6806910686427003074, loss := 3, energy := 1084267784 }, { key := 13725941611145527191, loss := 2, energy := 1082674534 }, { key := 9849396313084688626, loss := 3, energy := 1089371831 }, { key := 6182747622070205821, loss := 3, energy := 1086770776 }, { key := 14350104675502324444, loss := 3, energy := 1085177526 }, { key := 410961982586536165, loss := 3, energy := 1086883894 }, { key := 10485121233827743062, loss := 3, energy := 1084380902 }, { key := 13514508816333050619, loss := 3, energy := 1082689590 }, { key := 9226187624820989296, loss := 3, energy := 1088575206 }, { key := 6805956310333905151, loss := 3, energy := 1086072215 }, { key := 13726895987238625114, loss := 3, energy := 1084380903 }, { key := 9848441936991590703, loss := 3, energy := 1090798619 }, { key := 6183701998163303744, loss := 3, energy := 1088575207 }, { key := 14349150299409226521, loss := 3, energy := 1086883894 }],
    opts := { maxEdits := 1, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := some [.setTrit 0 0 0 Ternary.Unknown], rowOps := true, keepTable := none },
    expected := some { patch := [.swapRows 0 0 1], beforeLoss := 2, afterLoss := 0, evaluated := 3 } },
  { name := "threshold_bfs_27",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 27, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown], beforeLoss := 9, afterLoss := 0, evaluated := 13 } },
  { name := "threshold_heuristic_26",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 26, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown], beforeLoss := 9, afterLoss := 0, evaluated := 13 } },
  { name := "empty_scope_none",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := some [], rowOps := false, keepTable := none },
    expected := none }
]

set_option maxRecDepth 200000 in
theorem repair_search_agree : repairSearchCases.all RepairSearchCase.agree = true := by decide

end RepairSearchVectors

end WspVectors
