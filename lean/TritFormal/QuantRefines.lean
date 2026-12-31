/-
trit-formal / QuantRefines.lean

**`trit-ops::quant`（`quant.rs` 部分）的隔离 refinement 证明**
（对应 `crates/trit-ops/src/quant.rs` 的 `QuantReport` 与
`quantize_with_report`）。

证明口径：
- `runLoopGo` 精确重放 `quantize_with_report` 的 `for (v, t) in values.iter().zip(&trits)`
  累加循环；`runLoopGo_eq` 证明任意初值下三个累加器分别为
  `err + Σ residual^2`、`norm + Σ v^2`、`zeros + count(t=0)`；
- `quantReportModel_eq` 把模型报告拆成三个分量与两个 `ratioOf`：
  `relErrSq = ratioOf err norm`（范数为 0 回退 `0/1`），
  `zeroRatio = ratioOf zeros len`（空输入回退 `0/1`）；
- `countZeros_le_length` 给出零计数上界；
- 边界：不建模 f32/f64 舍入与 `sqrt` 数值（`relErrSq` 是 `report.rel_err`
  的平方），不重复证明 `scale_for` / `quantize` / `check`（它们在
  `quant/scale.rs` 与 `quant/check.rs` 的独立待补项里），输入以配对列表
  `samples` 建模，长度一致性由 `quantize` 的等长输出保证。
-/

import TritFormal.Spec.QuantSpec

namespace TritFormal
namespace QuantRefines

open QuantSpec

theorem runLoopGo_eq (scale : Int) (samples : List Sample)
    (err norm zeros : Nat) :
    runLoopGo scale samples err norm zeros =
      (err + sumSqResidual scale samples,
       norm + sumSqValues samples,
       zeros + countZeros samples) := by
  induction samples generalizing err norm zeros with
  | nil =>
      simp [runLoopGo, sumSqResidual, sumSqValues, countZeros]
  | cons s ss ih =>
      simp only [runLoopGo, sumSqResidual, sumSqValues, countZeros, ih]
      simp [Nat.add_assoc]

theorem runLoop_eq (scale : Int) (samples : List Sample) :
    runLoop scale samples =
      (sumSqResidual scale samples, sumSqValues samples, countZeros samples) := by
  simp [runLoop, runLoopGo_eq]

theorem quantReportModel_eq (scale : Int) (samples : List Sample) :
    quantReportModel scale samples =
      { err := sumSqResidual scale samples
        norm := sumSqValues samples
        zeros := countZeros samples
        relErrSq := ratioOf (sumSqResidual scale samples) (sumSqValues samples)
        zeroRatio := ratioOf (countZeros samples) samples.length } := by
  simp [quantReportModel, runLoop_eq]

theorem countZeros_le_length (samples : List Sample) :
    countZeros samples ≤ samples.length := by
  induction samples with
  | nil => simp [countZeros]
  | cons s ss ih =>
      simp only [countZeros, List.length_cons]
      by_cases h : s.trit = 0
      · simp [h]
        simpa [Nat.add_comm] using Nat.succ_le_succ ih
      · simp [h]
        exact Nat.le_succ_of_le ih

theorem quant_refines (scale : Int) (samples : List Sample) :
    QuantRefines scale samples := by
  refine ⟨runLoop_eq scale samples, ?_, ?_, ?_, countZeros_le_length samples⟩
  · intro h
    rw [quantReportModel_eq]
    simp [ratioOf, h]
  · intro h
    subst h
    simp [quantReportModel_eq, ratioOf]
  · intro hne
    rw [quantReportModel_eq]
    have hlen : samples.length ≠ 0 := by
      cases samples with
      | nil => exact absurd rfl hne
      | cons s ss => simp
    simp [ratioOf, hlen]

/-! ### 证明三件套锚点 -/

/-- 正例锚点：两样本（trit 0 / 1），scale=2，误差 32、范数 52、零占比 1/2。 -/
theorem quant_positive :
    quantReportModel 2
      [ { value := 4, trit := 0 }, { value := 6, trit := 1 } ] =
    { err := 32
      norm := 52
      zeros := 1
      relErrSq := ⟨32, 52⟩
      zeroRatio := ⟨1, 2⟩ } := by
  decide

/-- 反例锚点：空输入与全零范数输入都必须回退 `0/1`。 -/
theorem quant_negative :
    (quantReportModel 3 []).zeroRatio ≠ ⟨1, 0⟩ ∧
    quantReportModel 3 [] =
      { err := 0
        norm := 0
        zeros := 0
        relErrSq := ⟨0, 1⟩
        zeroRatio := ⟨0, 1⟩ } ∧
    (quantReportModel 4
      [ { value := 0, trit := 1 }, { value := 0, trit := -1 } ]).relErrSq =
      ⟨0, 1⟩ := by
  decide

-- @proof-triple positive: quant_positive
-- @proof-triple negative: quant_negative
-- @proof-triple hardened: quant_refines

end QuantRefines
end TritFormal