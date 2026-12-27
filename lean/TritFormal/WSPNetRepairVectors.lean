/-
自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`
来源：`crates/trit-wspace/examples/net_repair_vectors.rs`（真跑 `Net::readout` / `Net::state_key` / `repair`）
-/
import TritFormal.WSPNetReadout
import TritFormal.WSPNetStateKey
import TritFormal.WSPRepair
import TritFormal.WSPRepairDedup
import TritFormal.WSP
import TritFormal.WSPNetLayers

namespace WspNetRepairVectors

open TritFormal.WSP
open TritFormal.WSP.NetReadout
open TritFormal.WSP.NetStateKey
open TritFormal.WSP.Repair
open TritFormal.WSP.RepairDedup
open TritFormal.WSP.Tx

/-- 读数用例：`Q` 精确有理数交叉相乘，比较 Rust f32 读数的精确有理值。 -/
structure ReadoutCase where
  name : String
  layers : List Layer
  input : List Q
  expected : Option (List (Int × Nat))

def ReadoutCase.agree (c : ReadoutCase) : Bool :=
  match readout c.layers c.input, c.expected with
  | some actual, some exp =>
      actual.length == exp.length &&
      (List.zipWith (fun q (n, d) => q.num * (d : Int) == n * (q.den : Int)) actual exp).all id
  | none, none => true
  | _, _ => false

def readoutCases : List ReadoutCase := [
  { name := "readout_single", layers := [{ rows := 2, cols := 3, w := [[.True, .False, .Unknown], [.Unknown, .True, .True]], b := [.False, .Unknown], s := [2, 1] }], input := [{ num := 1, den := 1 }, { num := -2, den := 1 }, { num := 1, den := 2 }], expected := some [(4, 1), (-3, 2)] },
  { name := "readout_two_layers", layers := [{ rows := 2, cols := 3, w := [[.True, .Unknown, .False], [.False, .True, .Unknown]], b := [.Unknown, .True], s := [2, 3] }, { rows := 1, cols := 2, w := [[.True, .False]], b := [.Unknown], s := [4] }], input := [{ num := 1, den := 1 }, { num := -2, den := 1 }, { num := 1, den := 2 }], expected := some [(8, 1)] },
  { name := "readout_bad_len", layers := [{ rows := 2, cols := 3, w := [[.True, .False, .Unknown], [.Unknown, .True, .True]], b := [.False, .Unknown], s := [2, 1] }], input := [{ num := 1, den := 1 }], expected := none }
]

/-- 读数与 Rust 一致：单层 raw、两层 raw→sign→raw_trit、长度不对 none。 -/
theorem readout_agree : readoutCases.all ReadoutCase.agree = true := by decide

/-- 状态键用例：与 Rust `Net::state_key()` 的字节逐位一致。 -/
structure StateKeyCase where
  name : String
  net : KeyNet
  expectedBytes : List Nat

def StateKeyCase.agree (c : StateKeyCase) : Bool :=
  keyNetBytes c.net == c.expectedBytes

def stateKeyCases : List StateKeyCase := [
  { name := "state_key_base", net := { layers := [{ rows := 2, cols := 2, w := [.True, .Unknown, .False, .True], b := [.Unknown, .False], resid := false }] }, expectedBytes := [1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 255, 1, 0, 255] },
  { name := "state_key_scale_same", net := { layers := [{ rows := 2, cols := 2, w := [.True, .Unknown, .False, .True], b := [.Unknown, .False], resid := false }] }, expectedBytes := [1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 255, 1, 0, 255] },
  { name := "state_key_residual", net := { layers := [{ rows := 2, cols := 2, w := [.True, .Unknown, .False, .True], b := [.Unknown, .False], resid := true }] }, expectedBytes := [1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 255, 1, 0, 255] }
]

/-- 无损状态键与 Rust 字节布局逐位一致（scale 变化不改变字节键）。 -/
theorem state_key_agree : stateKeyCases.all StateKeyCase.agree = true := by decide

/-- 小网络修补用例：1 层 1×2 的三值权重 + 偏置共 3 个参数。 -/
structure RepairCase where
  name : String
  inputs : List (List Trit)
  targets : List Trit
  initial : State
  expectedDepth : Option Nat
  fuel : Nat

def RepairCase.evalFlat (s : State) (x : List Trit) : Trit :=
  signOf ((s.getD 2 .Unknown).toInt
    + (s.getD 0 .Unknown).toInt * (x.getD 0 .Unknown).toInt
    + (s.getD 1 .Unknown).toInt * (x.getD 1 .Unknown).toInt)

def RepairCase.goal (c : RepairCase) : State → Bool :=
  fun s => (List.zipWith (fun x t => RepairCase.evalFlat s x == t) c.inputs c.targets).all id

def RepairCase.agree (c : RepairCase) : Bool :=
  search (allCands 3) c.goal c.fuel 0 (layerAt (allCands 3) 0 c.initial) == c.expectedDepth

def repairCases : List RepairCase := [
  { name := "repair_zero_edits",
    inputs := [[.True, .Unknown]],
    targets := [.True],
    initial := [.True, .True, .Unknown],
    expectedDepth := some 0,
    fuel := 1 },
  { name := "repair_one_edit",
    inputs := [[.True, .True]],
    targets := [.False],
    initial := [.True, .Unknown, .Unknown],
    expectedDepth := some 1,
    fuel := 2 },
  { name := "repair_two_edits",
    inputs := [[.True, .Unknown], [.Unknown, .True]],
    targets := [.False, .False],
    initial := [.True, .Unknown, .Unknown],
    expectedDepth := some 2,
    fuel := 3 }
]

/-- 小网络 BFS 首次命中深度与 Rust `repair` 的最短补丁长度一致。 -/
theorem repair_agree : repairCases.all RepairCase.agree = true := by decide

end WspNetRepairVectors
