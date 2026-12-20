/-
trit-formal / WSPRepairCore.lean

`repair/{options,softplus,energy}.rs` 的独立模块模型：

- `defaultROpts`：对齐 `RepairOptions::default()` 的 7 个字段；
- `isGtTwenty` / `isLtNegTwenty` / `softplusBits`：对齐 `softplus` 的 `> 20` 直通、
  `NaN` 规范 quiet NaN、`< -20` 取 0 与 `|x| ≤ 20` 的三段幂基多项式
  （`[0,4]` 7 次、`[4,10]` 6 次、`[10,20]` 4 次，Horner 仅用 `f32Add` / `f32Mul`），
  不再依赖 `libm::expf` / `log1pf` 外部表；
- `softArg` / `addTerms` / `energyLoop` / `energyF`：对齐 `repair/energy.rs` 的
  逐样本 `readout → target 分支 → f32 顺序累加 → 10.0 × keep.loss` 循环，
  其中 `natToBits` 用 `roundDyad` 复现 `usize as f32`。

边界：多项式只保证与 Rust 同式的逐位可执行语义；近似误差（绝对值 < 6e-5）不是
本文件形式化的命题；`keep.loss` 的失败路径以 `none` 表示（vector 只生成成功样例）。
-/

-- @proof-triple positive: softplusBits_gt
-- @proof-triple negative: softplusBits_neg_inf_ne_neg_inf
-- @proof-triple hardened: energyLoop_none_of_readout_none
import Init.Data.Order.PackageFactories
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

/-! ## `softplus.rs` 的阈值分支与分段多项式 -/

/-- `20.0_f32` 的位模式。 -/
def twentyBits : Bits := 0x41A00000

/-- 按位模式判断 `value > 20.0`：排除负数与 NaN 后，正数/正无穷按无符号位序比较。 -/
def isGtTwenty (b : Bits) : Bool :=
  !F32Bits.negative b && !F32Bits.isNaNb b && decide (twentyBits < b)

/-- 按位模式判断 `value < -20.0`：负数且非 NaN，幅值位序大于 `20.0`。 -/
def isLtNegTwenty (b : Bits) : Bool :=
  F32Bits.negative b && !F32Bits.isNaNb b && decide (twentyBits < (b &&& 0x7FFFFFFF))

theorem isGtTwenty_pos_inf : isGtTwenty 0x7F800000 = true := by decide
theorem isGtTwenty_neg_inf : isGtTwenty 0xFF800000 = false := by decide
theorem isGtTwenty_nan : isGtTwenty 0x7FC00000 = false := by decide
theorem isGtTwenty_neg_nan : isGtTwenty 0xFFC00000 = false := by decide
theorem isGtTwenty_twenty : isGtTwenty 0x41A00000 = false := by decide
theorem isGtTwenty_above : isGtTwenty 0x41A00001 = true := by decide
theorem isLtNegTwenty_neg_inf : isLtNegTwenty 0xFF800000 = true := by decide
theorem isLtNegTwenty_neg_twenty : isLtNegTwenty 0xC1A00000 = false := by decide
theorem isLtNegTwenty_neg_above : isLtNegTwenty 0xC1A00001 = true := by decide

/-- 分段多项式的 Horner 求值：系数表按升幂排列，从最高项向常数项左折叠。 -/
def horner (coeffs : List Bits) (u : Bits) : Bits :=
  match coeffs.reverse with
  | [] => posZero
  | c :: rest => rest.foldl (fun acc ck => f32Add (f32Mul acc u) ck) c

def spP0 : List Bits :=
  [0x3E01F858, 0xBE741C58, 0x3E572C79, 0xBDDADAA6,
   0x3CCE098F, 0x3BD5D862, 0xBBD762FE, 0x3AA1A4A4]

def spP1 : List Bits :=
  [0x3A6EBA79, 0xBB357A36, 0x3B87250F, 0xBB771695,
   0x3B3E1DEE, 0xBB238D83, 0x3A97E326]

def spP2 : List Bits :=
  [0x351FF648, 0x3624E446, 0xB5FAD333, 0xB7BAB2B4, 0x37BF8B41]

/-- Rust `softplus`：`> 20` 直通、NaN 归一到 quiet NaN、`< -20` 取 0，否则按
`t = |x|` 三段 Horner 计算 `ln(1 + e^{-t})`，非负时再加回 `x`。 -/
def softplusBits (b : Bits) : Bits :=
  if isGtTwenty b then b
  else if F32Bits.isNaNb b then qnanBits
  else if isLtNegTwenty b then posZero
  else
    let t := b &&& 0x7FFFFFFF
    let g :=
      if decide (t ≤ 0x40800000) then
        horner spP0 (f32Add (f32Mul t 0x3F000000) 0xBF800000)
      else if decide (t ≤ 0x41200000) then
        horner spP1 (f32Add (f32Mul t 0x3EAAAAAB) 0xC0155555)
      else
        horner spP2 (f32Add (f32Mul t 0x3E4CCCCD) 0xC0400000)
    if F32Bits.negative b then g else f32Add g b

theorem softplusBits_gt {b : Bits} (h : isGtTwenty b = true) :
    softplusBits b = b := by
  simp [softplusBits, h]

theorem softplusBits_nan : softplusBits 0x7FC00000 = 0x7FC00000 := by decide
theorem softplusBits_neg_nan : softplusBits 0xFFC00000 = 0x7FC00000 := by decide
theorem softplusBits_neg_inf : softplusBits 0xFF800000 = 0x00000000 := by decide

/-- `-∞` 不直通：它落到 `< -20` 的 0 分支。 -/
theorem softplusBits_neg_inf_ne_neg_inf : softplusBits 0xFF800000 ≠ 0xFF800000 := by decide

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
def addTerms : Bits → List Bits → List Trit → Bits
  | total, [], _ => total
  | total, _, [] => total
  | total, v :: vs, t :: ts =>
      addTerms (f32Add total (softplusBits (softArg t v))) vs ts

/-- `energy` 的外层样本循环（`inputs.zip(outputs)` 截断；readout 失败返回 `none`）。 -/
def energyLoop (layers : List LayerF) :
    List (List Trit) → List (List Trit) → Bits → Option Bits
  | [], _, total => some total
  | _, [], total => some total
  | input :: inputs, want :: wants, total =>
      match readoutF layers (input.map tritBits) with
      | none => none
      | some raw =>
          energyLoop layers inputs wants (addTerms total raw want)

/-- `repair/energy.rs::energy`：keep 表存在时追加 `10.0 * keep.loss as f32`。 -/
def energyF (layers : List LayerF)
    (inputs : List (List Trit)) (wants : List (List Trit))
    (keepLoss : Option Nat) : Option Bits :=
  match energyLoop layers inputs wants posZero with
  | none => none
  | some total =>
      match keepLoss with
      | none => some total
      | some loss => some (f32Add total (f32Mul 0x41200000 (natToBits loss)))

theorem energyLoop_nil (layers : List LayerF)
    (wants : List (List Trit)) (total : Bits) :
    energyLoop layers [] wants total = some total := rfl

theorem energyLoop_none_of_readout_none (layers : List LayerF)
    (input : List Trit) (inputs : List (List Trit)) (want : List Trit) (wants : List (List Trit))
    (total : Bits) (h : readoutF layers (input.map tritBits) = none) :
    energyLoop layers (input :: inputs) (want :: wants) total = none := by
  simp [energyLoop, h]

theorem energyF_none_of_readout_none (layers : List LayerF)
    (input : List Trit) (inputs : List (List Trit)) (want : List Trit) (wants : List (List Trit))
    (keepLoss : Option Nat) (h : readoutF layers (input.map tritBits) = none) :
    energyF layers (input :: inputs) (want :: wants) keepLoss = none := by
  simp [energyF, energyLoop, h]

end RepairCore
end WSP
end TritFormal
