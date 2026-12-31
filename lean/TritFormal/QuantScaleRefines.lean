/-
trit-formal / QuantScaleRefines.lean

**`trit-ops::quant::{check, scale}` 的隔离 refinement 证明**
（对应 `crates/trit-ops/src/quant/check.rs` 与 `quant/scale.rs`）。

证明口径：
- `isFiniteb` / `finitePositive` 按 f32 位模式精确定义；`inverse_scale` 的
  错误优先级（非法 scale 优先，其次按输入顺序第一个非有限元素）由
  `firstNonFiniteGo` 的递归扫描与 `QuantCheckRefines` 对齐；
- `scaleForModel` 的三条口径只追踪契约值的正性与 `1e-8` 回退；f32 数值
  计算（均值、方差、sqrt、舍入）不在定理内，由 Rust 锚点对 `scale_for`
  的实际结果（空输入 / 全零 / AbsMax 负值 / Optimal 常数）对拍；
- `quantizeSignModel` 只建模 scale 拒绝通道与长度保持，具体 `round` 与
  `clamp` 的数值语义由 Rust 锚点断言；
- 结果类型使用自定义 `QuantCheckResult` / `QuantizeResult`，带有
  `DecidableEq`，锚点可由内核 `decide` 闭合。
-/

import Init.Omega
import TritFormal.Spec.QuantScaleSpec

namespace TritFormal
namespace QuantScaleRefines

open TritSpec
open QuantScaleSpec

/-! ### 非有限扫描 -/

theorem firstNonFiniteGo_none_iff (values : List F32Bits) (start : Nat) :
    firstNonFiniteGo start values = none ↔
      ∀ b ∈ values, isFiniteb b = true := by
  induction values generalizing start with
  | nil => simp [firstNonFiniteGo]
  | cons x xs ih =>
      rw [firstNonFiniteGo]
      cases hx : isFiniteb x with
      | true => simp [hx, ih]
      | false => simp [hx]

theorem firstNonFiniteGo_some_props :
    ∀ (values : List F32Bits) (start i : Nat) (b : F32Bits),
      firstNonFiniteGo start values = some (i, b) →
      isFiniteb b = false ∧ b ∈ values := by
  intro values
  induction values with
  | nil =>
      intro start i b h
      simp [firstNonFiniteGo] at h
  | cons x xs ih =>
      intro start i b h
      rw [firstNonFiniteGo] at h
      cases hx : isFiniteb x with
      | true =>
          simp [hx] at h
          have hp := ih (start + 1) i b h
          exact ⟨hp.1, List.mem_cons_of_mem x hp.2⟩
      | false =>
          simp [hx] at h
          rcases h with ⟨rfl, rfl⟩
          exact ⟨hx, by simp⟩

theorem quantCheck_ok_iff (values : List F32Bits) (scale : F32Bits) :
    inverseScaleModel values scale = .ok ↔
      finitePositive scale = true ∧ ∀ b ∈ values, isFiniteb b = true := by
  unfold inverseScaleModel
  cases h : finitePositive scale with
  | false => simp [h]
  | true =>
      simp only [h, if_true]
      cases hscan : firstNonFiniteGo 0 values with
      | none =>
          have hall := (firstNonFiniteGo_none_iff values 0).mp hscan
          simpa using hall
      | some p =>
          rcases p with ⟨i, b⟩
          have hp := firstNonFiniteGo_some_props values 0 i b hscan
          have hnot : ¬ (∀ x ∈ values, isFiniteb x = true) := by
            intro hall
            have hb := hall b hp.2
            rw [hp.1] at hb
            cases hb
          simp [hnot]

theorem quantCheck_invalid_first (values : List F32Bits) (scale : F32Bits)
    (h : finitePositive scale = false) :
    inverseScaleModel values scale = .invalidScale scale := by
  simp [inverseScaleModel, h]

theorem quantCheck_nonfinite_first (values : List F32Bits) (scale : F32Bits)
    (i : Nat) (b : F32Bits) (hscale : finitePositive scale = true)
    (hscan : firstNonFiniteGo 0 values = some (i, b)) :
    inverseScaleModel values scale = .nonFinite i b := by
  simp [inverseScaleModel, hscale, hscan]

/-! ### scale 选择 -/

theorem qOne_pos : qOne.pos = true := by decide
theorem qFallback_pos : qFallback.pos = true := by decide

theorem scaleForModel_empty (scheme : Scheme) : scaleForModel [] scheme = qOne := by
  simp [scaleForModel]

theorem scaleForModel_absMean_positive (values : List Int) :
    (scaleForModel values .absMean).pos = true := by
  by_cases hempty : values = []
  · have e : scaleForModel values .absMean = qOne := by
      simp [scaleForModel, hempty]
    rw [e]
    exact qOne_pos
  · by_cases hp : (meanAbsQ values).pos = true
    · have e : scaleForModel values .absMean = meanAbsQ values := by
        simp [scaleForModel, hempty, hp]
      rw [e]
      exact hp
    · have hpf : (meanAbsQ values).pos = false := by
        cases h : (meanAbsQ values).pos <;> simp_all
      have e : scaleForModel values .absMean = qFallback := by
        simp [scaleForModel, hempty, hpf]
      rw [e]
      exact qFallback_pos

theorem scaleForModel_absMax_positive (values : List Int) :
    (scaleForModel values .absMax).pos = true := by
  by_cases hempty : values = []
  · have e : scaleForModel values .absMax = qOne := by
      simp [scaleForModel, hempty]
    rw [e]
    exact qOne_pos
  · by_cases hp : (absMaxQ values).pos = true
    · have e : scaleForModel values .absMax = absMaxQ values := by
        simp [scaleForModel, hempty, hp]
      rw [e]
      exact hp
    · have hpf : (absMaxQ values).pos = false := by
        cases h : (absMaxQ values).pos <;> simp_all
      have e : scaleForModel values .absMax = qFallback := by
        simp [scaleForModel, hempty, hpf]
      rw [e]
      exact qFallback_pos

theorem scaleForModel_optimal_positive (values : List Int) :
    (scaleForModel values .optimal).pos = true := by
  by_cases hempty : values = []
  · have e : scaleForModel values .optimal = qOne := by
      simp [scaleForModel, hempty]
    rw [e]
    exact qOne_pos
  · by_cases hp : (optimalQ values).pos = true
    · have e : scaleForModel values .optimal = optimalQ values := by
        simp [scaleForModel, hempty, hp]
      rw [e]
      exact hp
    · have hpf : (optimalQ values).pos = false := by
        cases h : (optimalQ values).pos <;> simp_all
      have e : scaleForModel values .optimal = qFallback := by
        simp [scaleForModel, hempty, hpf]
      rw [e]
      exact qFallback_pos

theorem scaleForModel_absMean_fallback (values : List Int) (hne : values ≠ [])
    (hpos : (meanAbsQ values).pos = false) :
    scaleForModel values .absMean = qFallback := by
  simp [scaleForModel, hne, hpos]

theorem scaleForModel_absMax_fallback (values : List Int) (hne : values ≠ [])
    (hpos : (absMaxQ values).pos = false) :
    scaleForModel values .absMax = qFallback := by
  simp [scaleForModel, hne, hpos]

theorem scaleForModel_optimal_fallback (values : List Int) (hne : values ≠ [])
    (hpos : (optimalQ values).pos = false) :
    scaleForModel values .optimal = qFallback := by
  simp [scaleForModel, hne, hpos]

theorem scaleForModel_absMean_value (values : List Int) (hne : values ≠ [])
    (hpos : (meanAbsQ values).pos = true) :
    scaleForModel values .absMean = meanAbsQ values := by
  simp [scaleForModel, hne, hpos]

theorem quantizeSignModel_length (values : List Int) (scale : Q)
    (out : List Tri) (h : quantizeSignModel values scale = .ok out) :
    out.length = values.length := by
  unfold quantizeSignModel at h
  cases hp : scale.pos with
  | true =>
      simp [hp] at h
      subst h
      simp
  | false =>
      simp [hp] at h

theorem quantizeSignModel_invalid (values : List Int) (scale : Q)
    (h : scale.pos = false) :
    quantizeSignModel values scale = .invalidScaleQ := by
  simp [quantizeSignModel, h]

theorem quant_check_refines : QuantCheckRefines := by
  refine ⟨quantCheck_ok_iff, quantCheck_invalid_first,
    quantCheck_nonfinite_first, ?_, ?_⟩
  · intro values
    exact firstNonFiniteGo_none_iff values 0
  · intro values i b h
    exact firstNonFiniteGo_some_props values 0 i b h

theorem quant_scale_refines : QuantScaleRefines := by
  refine ⟨scaleForModel_empty, scaleForModel_absMean_positive,
    scaleForModel_absMax_positive, scaleForModel_optimal_positive,
    scaleForModel_absMean_fallback, scaleForModel_absMax_fallback,
    scaleForModel_optimal_fallback, scaleForModel_absMean_value,
    quantizeSignModel_length, quantizeSignModel_invalid⟩

/-- 顶层组合 refinement：输入校验与 scale 选择两条契约同时成立。 -/
theorem quant_scale_checked_refines :
    QuantCheckRefines ∧ QuantScaleRefines :=
  ⟨quant_check_refines, quant_scale_refines⟩

/-! ### 证明三件套锚点 -/

/-- 正例锚点：非法 scale 报 `invalidScale`；合法 scale + 首非有限输入报索引 1；
空输入 AbsMean 返回 `1.0`；全零 AbsMax 退回 `1e-8`。 -/
theorem quant_scale_positive :
    inverseScaleModel [0x3F800000, 0x7FC00000] 0x00000000 =
      .invalidScale 0x00000000 ∧
    inverseScaleModel [0x3F800000, 0x7FC00000] 0x3F800000 =
      .nonFinite 1 0x7FC00000 ∧
    scaleForModel [] .absMean = qOne ∧
    scaleForModel [0, 0] .absMax = qFallback := by
  decide

/-- 反例锚点：合法输入不能被报错；AbsMean 不能被误判为 `1e-8`；
量化的正 scale 不能落入拒绝分支。 -/
theorem quant_scale_negative :
    inverseScaleModel [0x3F800000] 0x3F800000 ≠
      .invalidScale 0x3F800000 ∧
    scaleForModel [1, -2] .absMean ≠ qFallback ∧
    quantizeSignModel [1, -2] (scaleForModel [1, -2] .absMean) ≠
      .invalidScaleQ := by
  decide

-- @proof-triple positive: quant_scale_positive
-- @proof-triple negative: quant_scale_negative
-- @proof-triple hardened: quant_scale_checked_refines

end QuantScaleRefines
end TritFormal