/-
trit-formal / WSPRepairCore.lean

`repair/{options,softplus,energy}.rs` 的独立模块模型：

- `defaultROpts`：对齐 `RepairOptions::default()` 的 7 个字段；
- `isGtTwenty` / `softplusWith`：对齐 `softplus` 的 `value > 20.0` 直通分支
  （`+inf` 直通，NaN / `-inf` / 普通值走 `libm::log1pf(expf(value))` 表）；
  `softplus` 的超越函数值由 Rust 真跑表提供，不再依赖平台 `f32::exp`；
- `softArg` / `addTerms` / `energyLoop` / `energyF`：对齐 `repair/energy.rs` 的
  逐样本 `readout → target 分支 → f32 顺序累加 → 10.0 × keep.loss` 循环，
  其中 `natToBits` 用 `roundDyad` 复现 `usize as f32`。

边界：libm 的 `expf` / `log1pf` 仍以 Rust 表作为外部读数（`softplusTable`），
本文件只建模分支、表查找、目标选择与 f32 顺序累加；`keep.loss` 的失败路径以
`none` 表示（vector 只生成成功样例）。
-/

-- @proof-triple positive: softplusWith_gt
-- @proof-triple negative: softplusWith_nan_not_passthrough
-- @proof-triple hardened: energyLoop_none_of_readout_none

import TritFormal.WSPRepairSearch

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace RepairCore

open RepairSearch
open NetF32

/-- `RepairOptions::default()` 的字段模型。 -/
def defaultROpts : ROpts :=
  { maxEdits := 8
  , beamWidth := 64
  , exhaustivePairs := 20000
  , exhaustiveStates := 200000
  , scope := none
  , rowOps := false
  , keepTable := none }

theorem defaultROpts_maxEdits : defaultROpts.maxEdits = 8 := rfl
theorem defaultROpts_beamWidth : defaultROpts.beamWidth = 64 := rfl
theorem defaultROpts_exhaustivePairs : defaultROpts.exhaustivePairs = 20000 := rfl
theorem defaultROpts_exhaustiveStates : defaultROpts.exhaustiveStates = 200000 := rfl
theorem defaultROpts_scope : defaultROpts.scope = none := rfl
theorem defaultROpts_rowOps : defaultROpts.rowOps = false := rfl
theorem defaultROpts_keepTable : defaultROpts.keepTable = none := rfl

/-! ## `softplus.rs` 的阈值分支 -/

/-- `20.0_f32` 的位模式。 -/
def twentyBits : Bits := 0x41A00000

/-- 按位模式判断 `value > 20.0`：排除负数与 NaN 后，正数/正无穷按无符号位序比较。 -/
def isGtTwenty (b : Bits) : Bool :=
  !F32Bits.negative b && !F32Bits.isNaNb b && decide (twentyBits < b)

theorem isGtTwenty_pos_inf : isGtTwenty 0x7F800000 = true := by decide
theorem isGtTwenty_neg_inf : isGtTwenty 0xFF800000 = false := by decide
theorem isGtTwenty_nan : isGtTwenty 0x7FC00000 = false := by decide
theorem isGtTwenty_neg_nan : isGtTwenty 0xFFC00000 = false := by decide
theorem isGtTwenty_twenty : isGtTwenty 0x41A00000 = false := by decide
theorem isGtTwenty_above : isGtTwenty 0x41A00001 = true := by decide

/-- `softplus` 表查找：`softplusTable` 由 Rust 真跑 `libm::log1pf(expf(v))` 生成。 -/
def lookupSP : List (Bits × Bits) → Bits → Option Bits
  | [], _ => none
  | (k, v) :: rest, b => if k == b then some v else lookupSP rest b

/-- `softplus` 的模型：`> 20` 直通，否则查 libm 表（查不到返回 `none`）。 -/
def softplusWith (table : List (Bits × Bits)) (b : Bits) : Option Bits :=
  if isGtTwenty b then some b else lookupSP table b

theorem softplusWith_gt (table : List (Bits × Bits)) {b : Bits}
    (h : isGtTwenty b = true) : softplusWith table b = some b := by
  simp [softplusWith, h]

theorem softplusWith_not_gt (table : List (Bits × Bits)) {b : Bits}
    (h : isGtTwenty b = false) : softplusWith table b = lookupSP table b := by
  simp [softplusWith, h]

/-- NaN 不满足 `> 20.0`：空表时不会错误直通。 -/
theorem softplusWith_nan_not_passthrough :
    ¬ softplusWith [] 0x7FC00000 = some 0x7FC00000 := by decide

/-! ## `repair/energy.rs` -/

/-- `target` 对应的 softplus 自变量：`Pos → -v`、`Neg → v`、`Zero → |v|`。 -/
def softArg : Trit → Bits → Bits
  | .True, v => v ^^^ 0x80000000
  | .False, v => v
  | .Unknown, v => v &&& 0x7FFFFFFF

/-- `usize as f32`（小整数范围与 Rust 一致；用 `roundDyad` 复用 IEEE 舍入）。 -/
def natToBits (n : Nat) : Bits :=
  roundDyad { m := Int.ofNat n, e := 0 } (n == 0)

/-- 一行 `raw` 与 `want` 的 softplus 插值累加（`zip` 截断与 Rust 一致）。 -/
def addTerms (table : List (Bits × Bits)) : Bits → List Bits → List Trit → Option Bits
  | total, [], _ => some total
  | total, _, [] => some total
  | total, v :: vs, t :: ts =>
      match softplusWith table (softArg t v) with
      | none => none
      | some term => addTerms table (f32Add total term) vs ts

/-- `energy` 的外层样本循环（`inputs.zip(outputs)` 截断；readout 失败返回 `none`）。 -/
def energyLoop (table : List (Bits × Bits)) (layers : List LayerF) :
    List (List Trit) → List (List Trit) → Bits → Option Bits
  | [], _, total => some total
  | _, [], total => some total
  | input :: inputs, want :: wants, total =>
      match readoutF layers (input.map tritBits) with
      | none => none
      | some raw =>
          match addTerms table total raw want with
          | none => none
          | some total' => energyLoop table layers inputs wants total'

/-- `repair/energy.rs::energy`：keep 表存在时追加 `10.0 * keep.loss as f32`。 -/
def energyF (table : List (Bits × Bits)) (layers : List LayerF)
    (inputs : List (List Trit)) (wants : List (List Trit))
    (keepLoss : Option Nat) : Option Bits :=
  match energyLoop table layers inputs wants posZero with
  | none => none
  | some total =>
      match keepLoss with
      | none => some total
      | some loss => some (f32Add total (f32Mul 0x41200000 (natToBits loss)))

theorem energyLoop_nil (table : List (Bits × Bits)) (layers : List LayerF)
    (wants : List (List Trit)) (total : Bits) :
    energyLoop table layers [] wants total = some total := rfl

theorem energyLoop_none_of_readout_none (table : List (Bits × Bits)) (layers : List LayerF)
    (input : List Trit) (inputs : List (List Trit)) (want : List Trit) (wants : List (List Trit))
    (total : Bits) (h : readoutF layers (input.map tritBits) = none) :
    energyLoop table layers (input :: inputs) (want :: wants) total = none := by
  simp [energyLoop, h]

theorem energyF_none_of_readout_none (table : List (Bits × Bits)) (layers : List LayerF)
    (input : List Trit) (inputs : List (List Trit)) (want : List Trit) (wants : List (List Trit))
    (keepLoss : Option Nat) (h : readoutF layers (input.map tritBits) = none) :
    energyF table layers (input :: inputs) (want :: wants) keepLoss = none := by
  simp [energyF, energyLoop, h]

end RepairCore
end WSP
end TritFormal
