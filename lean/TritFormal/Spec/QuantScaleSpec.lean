/-
trit-formal / Spec/QuantScaleSpec.lean

**规格隔离层**：`crates/trit-ops/src/quant/{check,scale}.rs` 的隔离契约。

模型口径：
- `QuantCheck` 直接按 f32 位模式建模（`is_finite` = 指数域不是全 1；
  有限位模式上的 `> 0.0` = 符号位 0 且不为零），对应
  `check::inverse_scale` 的“先校验 scale，再按顺序找第一个非有限输入”；
- 错误枚举 `QuantErrorModel` 的字段与 Rust `QuantError` 对齐；返回值
  `Except Unit` 只建模成功/失败分类，`1.0 / scale` 的具体 f32 数值不在
  本规格内（Rust 锚点对 `quantize` 的有效 scale 行为做数值断言）；
- `Scheme` / `scale_for` 用 `List Int`（整数单位）建模：
  `meanAbsQ`、`absMaxQ`、`optimalQ` 分别对应 `mean(|w|)`、`max(|w|)` 与
  `1.224 * sd` 的**正性**（`Q.pos`），不建模 f32 舍入与 `sqrt` 的具体值；
- 三条口径都绝不返回 0 scale：空输入返回 `1.0`，其余退到 `1e-8`；
  f32 数值链路由 `crates/trit-ops/tests/lean_quant_scale_anchor.rs` 承接；
- `quantizeSignModel` 只建模“scale 非正/非有限 ⇒ 拒绝”的错误通道与输出
  长度保持；`round` / `clamp` 的 f32 细节由 Rust 锚点与现有
  `QuantSpec`（报告统计）承接。
-/

import Init.Data.UInt.Bitwise
import TritFormal.Spec.TritSpec

namespace TritFormal
namespace QuantScaleSpec

open TritSpec

/-! ## 输入校验（`quant/check.rs`） -/

/-- f32 位模式。 -/
abbrev F32Bits := UInt32

/-- 指数域（第 23–30 位）。 -/
def expField (b : F32Bits) : UInt32 := (b >>> 23) &&& 0xFF

/-- 有限：指数域不是全 1（对应 Rust `f32::is_finite`）。 -/
def isFiniteb (b : F32Bits) : Bool := expField b != 0xFF

/-- 符号位为 1（包含 `-0.0` 与负 NaN）。 -/
def negative (b : F32Bits) : Bool := (b &&& 0x80000000) != 0

/-- 有限正数：`is_finite() && scale > 0.0`（有限位模式上等价于符号位 0 且非零）。 -/
def finitePositive (b : F32Bits) : Bool := isFiniteb b && !negative b && b != 0

/-- `inverse_scale` 的结果模型（自带 `DecidableEq`，便于锚点用 `decide` 闭合）。 -/
inductive QuantCheckResult where
  | ok
  | invalidScale (scale : F32Bits)
  | nonFinite (index : Nat) (value : F32Bits)
  deriving DecidableEq, Repr

/-- 从 `start` 开始找第一个非有限值。 -/
def firstNonFiniteGo (start : Nat) : List F32Bits → Option (Nat × F32Bits)
  | [] => none
  | b :: bs =>
      if isFiniteb b then firstNonFiniteGo (start + 1) bs
      else some (start, b)

/-- `inverse_scale` 的模型：scale 优先，随后按顺序第一个非有限输入。 -/
def inverseScaleModel (values : List F32Bits) (scale : F32Bits) :
    QuantCheckResult :=
  if finitePositive scale then
    match firstNonFiniteGo 0 values with
    | some p => .nonFinite p.1 p.2
    | none => .ok
  else
    .invalidScale scale

/-! ## scale 选择（`quant/scale.rs`） -/

/-- `Scheme` 的隔离模型。 -/
inductive Scheme where
  | absMean
  | absMax
  | optimal
  deriving DecidableEq, Repr

/-- 非负有理数（只用于正性判定，不做约分）。 -/
structure Q where
  num : Nat
  den : Nat
  deriving DecidableEq, Repr

/-- 正性：分子大于 0（本模型所有分母都为正）。 -/
def Q.pos (q : Q) : Bool := q.num > 0

/-- `1.0`。 -/
def qOne : Q := ⟨1, 1⟩

/-- 退化回退 `1e-8`。 -/
def qFallback : Q := ⟨1, 100000000⟩

/-- `Σ |v|`。 -/
def sumAbs : List Int → Nat
  | [] => 0
  | v :: vs => v.natAbs + sumAbs vs

/-- `Σ v`。 -/
def sumVal : List Int → Int
  | [] => 0
  | v :: vs => v + sumVal vs

/-- `max |v|`。 -/
def maxAbs : List Int → Nat
  | [] => 0
  | v :: vs => max v.natAbs (maxAbs vs)

/-- `Σ (n·v - Σv)²`：与方差 `n³` 倍成正比，仅用于 `sd > 0` 的判定。 -/
def sumDevSq (n : Nat) (s : Int) : List Int → Nat
  | [] => 0
  | v :: vs =>
      let d := n * v - s
      d.natAbs * d.natAbs + sumDevSq n s vs

/-- `mean(|w|)` 的契约值。 -/
def meanAbsQ (values : List Int) : Q := ⟨sumAbs values, values.length⟩

/-- `max(|w|)` 的契约值。 -/
def absMaxQ (values : List Int) : Q := ⟨maxAbs values, 1⟩

/-- `1.224 * sd` 的契约值；只保留正性所需的分子。 -/
def optimalQ (values : List Int) : Q :=
  let n := values.length
  let s := sumVal values
  ⟨sumDevSq n s values * 1224, n * n * n * 1000⟩

/-- `scale_for` 的模型：空输入 `1.0`；三种口径在契约值非正时退回 `1e-8`。 -/
def scaleForModel (values : List Int) (scheme : Scheme) : Q :=
  if values = [] then
    qOne
  else
    match scheme with
    | .absMean => if (meanAbsQ values).pos then meanAbsQ values else qFallback
    | .absMax => if (absMaxQ values).pos then absMaxQ values else qFallback
    | .optimal => if (optimalQ values).pos then optimalQ values else qFallback

/-- `quantize` 的结果模型（scale 校验失败或成功输出符号分类）。 -/
inductive QuantizeResult where
  | ok (out : List Tri)
  | invalidScaleQ
  deriving DecidableEq, Repr

/-- `quantize` 的符号分类模型：正值 → `pos`，负值 → `neg`，零 → `zero`；
正 scale 时逐元素保持符号与长度。 -/
def quantizeSignModel (values : List Int) (scale : Q) : QuantizeResult :=
  if scale.pos then
    .ok (values.map (fun v =>
      if v > 0 then Tri.pos else if v < 0 then Tri.neg else Tri.zero))
  else
    .invalidScaleQ

/-- `quant/check.rs` 的 refinement 契约。 -/
structure QuantCheckRefines where
  /-- 校验成功当且仅当 scale 有限正且所有输入有限。 -/
  ok_iff : ∀ values scale,
    inverseScaleModel values scale = .ok ↔
      finitePositive scale = true ∧ ∀ b ∈ values, isFiniteb b = true
  /-- 非法 scale 优先于输入非有限。 -/
  invalid_first : ∀ values scale, finitePositive scale = false →
    inverseScaleModel values scale = .invalidScale scale
  /-- scale 合法时，若首非有限值为 `(i, b)` 则报对应错误。 -/
  nonfinite_first : ∀ values scale i b,
    finitePositive scale = true → firstNonFiniteGo 0 values = some (i, b) →
    inverseScaleModel values scale = .nonFinite i b
  /-- 扫描不到非有限值时全部输入有限。 -/
  scan_none_iff : ∀ values,
    firstNonFiniteGo 0 values = none ↔ ∀ b ∈ values, isFiniteb b = true
  /-- 扫描到非有限值时该值确实非有限且来自输入。 -/
  scan_some_props : ∀ values i b,
    firstNonFiniteGo 0 values = some (i, b) →
    isFiniteb b = false ∧ b ∈ values

/-- `quant/scale.rs` 的 refinement 契约。 -/
structure QuantScaleRefines where
  /-- 空输入对三种口径都返回 `1.0`。 -/
  empty_returns_one : ∀ scheme, scaleForModel [] scheme = qOne
  /-- AbsMean 结果恒为正（零值退回 `1e-8`）。 -/
  absMean_positive : ∀ values, (scaleForModel values .absMean).pos = true
  /-- AbsMax 结果恒为正。 -/
  absMax_positive : ∀ values, (scaleForModel values .absMax).pos = true
  /-- Optimal 结果恒为正。 -/
  optimal_positive : ∀ values, (scaleForModel values .optimal).pos = true
  /-- 非空且 `mean(|w|)` 非正时精确退回 `1e-8`。 -/
  absMean_fallback : ∀ values, values ≠ [] → (meanAbsQ values).pos = false →
    scaleForModel values .absMean = qFallback
  /-- 非空且 `max(|w|)` 非正时精确退回 `1e-8`。 -/
  absMax_fallback : ∀ values, values ≠ [] → (absMaxQ values).pos = false →
    scaleForModel values .absMax = qFallback
  /-- 非空且 `sd` 非正时精确退回 `1e-8`。 -/
  optimal_fallback : ∀ values, values ≠ [] → (optimalQ values).pos = false →
    scaleForModel values .optimal = qFallback
  /-- 非空且契约值非正时，AbsMean 返回契约值本身。 -/
  absMean_value : ∀ values, values ≠ [] → (meanAbsQ values).pos = true →
    scaleForModel values .absMean = meanAbsQ values
  /-- 正 scale 的量化模型保持输入长度。 -/
  quantize_length : ∀ values scale out,
    quantizeSignModel values scale = .ok out → out.length = values.length
  /-- 非正 scale 被拒绝。 -/
  quantize_invalid : ∀ values scale, scale.pos = false →
    quantizeSignModel values scale = .invalidScaleQ

end QuantScaleSpec
end TritFormal