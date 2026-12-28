/-
trit-formal / Spec/QuantSpec.lean

**规格隔离层**：`crates/trit-ops/src/quant.rs` 的 `QuantReport` 与
`quantize_with_report` 的隔离契约。

模型口径：
- 输入 `samples : List Sample` 对应 Rust `values.iter().zip(&trits)` 的
  逐元素对；`value` / `scale` / `trit` 用整数单位表示（`Int`），
  平方误差与范数用 `Nat`（`x.natAbs * x.natAbs`）；
- `runLoop` 精确重放 `quantize_with_report` 的累加循环：
  `err += (v - t*scale)^2`、`norm += v^2`、`zeros += (t = 0)`；
- `relErrSq` 是 `report.rel_err` 的平方：`norm > 0` 时为 `err / norm`
  的有理比值 `Ratio err norm`，`norm = 0` 时回退到 `Ratio 0 1`；
  `zero_ratio` 在 `samples` 为空时回退 `Ratio 0 1`，否则为
  `Ratio zeros samples.length`；
- 边界：f32/f64 舍入、`sqrt` 的具体数值、以及 `quantize` 本身（在
  `quant/scale.rs` 与 `quant/check.rs` 的独立待补项里）不在本规格内；
  `zip` 长度一致性由 `quantize` 返回与输入等长的 `Vec<Trit>` 保证，
  这里直接以配对列表为输入。
-/

import TritFormal.Spec.SkeletonSpec

namespace TritFormal
namespace QuantSpec

/-- 一对 `(value, trit)`；`trit` 取值 -1/0/1（由 `Trit` 类型保证）。 -/
structure Sample where
  value : Int
  trit : Int
  deriving DecidableEq

/-- 误差能量与范数的平方（无符号整数）。 -/
def sq (x : Int) : Nat := x.natAbs * x.natAbs

/-- 单个样本的残差 `v - t * scale`。 -/
def residual (scale : Int) (s : Sample) : Int := s.value - s.trit * scale

/-- 误差平方和。 -/
def sumSqResidual (scale : Int) : List Sample → Nat
  | [] => 0
  | s :: ss => sq (residual scale s) + sumSqResidual scale ss

/-- 原值平方和。 -/
def sumSqValues : List Sample → Nat
  | [] => 0
  | s :: ss => sq s.value + sumSqValues ss

/-- 三值零的计数。 -/
def countZeros : List Sample → Nat
  | [] => 0
  | s :: ss => (if s.trit = 0 then 1 else 0) + countZeros ss

/-- 循环重放：累加器 `(err, norm, zeros)`。 -/
def runLoopGo (scale : Int) : List Sample → Nat → Nat → Nat → Nat × Nat × Nat
  | [], err, norm, zeros => (err, norm, zeros)
  | s :: ss, err, norm, zeros =>
      runLoopGo scale ss
        (err + sq (residual scale s))
        (norm + sq s.value)
        (zeros + (if s.trit = 0 then 1 else 0))

/-- 从零开始的累加器入口。 -/
def runLoop (scale : Int) (samples : List Sample) : Nat × Nat × Nat :=
  runLoopGo scale samples 0 0 0

/-- 有理比值（不做约分；分母为 0 时回退 `0/1`）。 -/
structure Ratio where
  num : Nat
  den : Nat
  deriving DecidableEq

def ratioOf (num den : Nat) : Ratio :=
  if den = 0 then ⟨0, 1⟩ else ⟨num, den⟩

/-- `quantize_with_report` 的可观测模型。 -/
structure QuantReportModel where
  err : Nat
  norm : Nat
  zeros : Nat
  relErrSq : Ratio
  zeroRatio : Ratio
  deriving DecidableEq

def quantReportModel (scale : Int) (samples : List Sample) : QuantReportModel :=
  let acc := runLoop scale samples
  { err := acc.1
    norm := acc.2.1
    zeros := acc.2.2
    relErrSq := ratioOf acc.1 acc.2.1
    zeroRatio := ratioOf acc.2.2 samples.length }

/-- `quantize_with_report` 的 refinement 契约。 -/
structure QuantRefines (scale : Int) (samples : List Sample) : Prop where
  /-- 循环累加等于逐项平方误差/范数/零计数之和。 -/
  loop_eq : runLoop scale samples =
    (sumSqResidual scale samples, sumSqValues samples, countZeros samples)
  /-- 报告的平方相对误差在范数为 0 时精确回退到 `0/1`。 -/
  rel_fallback : sumSqValues samples = 0 →
    (quantReportModel scale samples).relErrSq = ⟨0, 1⟩
  /-- 空输入时零占比精确回退到 `0/1`。 -/
  zero_fallback : samples = [] →
    (quantReportModel scale samples).zeroRatio = ⟨0, 1⟩
  /-- 非空输入的零占比恰为 `zeros / len`。 -/
  zero_nonempty : samples ≠ [] →
    (quantReportModel scale samples).zeroRatio =
      ⟨countZeros samples, samples.length⟩
  /-- 零计数不会超过样本数。 -/
  zeros_le_length : countZeros samples ≤ samples.length

end QuantSpec
end TritFormal