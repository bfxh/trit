/-
trit-formal / Spec/IntervalSpec.lean

**规格隔离层**：`crates/trit-ops/src/interval.rs` 的隔离契约。

模型口径：
- 浮点端点用 `Option Int` 表示：`none` 对应 NaN / ±Inf / 构造越界，
  `some z` 对应有限端点；`Boundary` 只保存 `lo ≤ hi` 的活区间；
- `finishModel` 严格复刻 `Interval::finish` 的两步：先向两端各加宽 1 个
  模型单位（Int 上的 `lo - 1` / `hi + 1`，对应实现里 `widen_down` /
  `widen_up` 的 1 ulp），再做有限范围闸（`intervalBound` 对应 f64 有限域）；
  任何溢出折叠为 `none`（EMPTY）；
- `addModel/subModel/mulModel/divModel/sqrtModel` 按决策表建模 Empty 吸收、
  分母含零拒绝、sqrt 负定义域拒绝、四端点 min/max 结构；Int 上的 `/` 只承担
  端点组合结构，真实 IEEE 除法舍入与 1 ulp 位级行为由 Rust 锚点及
  `WidenBitsSpec` 承接；
- `widenDownBits/widenUpBits` 按 `f64` 位模式逐分支复刻 `widen_down` /
  `widen_up`：NaN 原样、±Inf 饱和/退到最大有限值、±0 落到最小 subnormal
  边界、普通正负有限数位模式 ±1。
- `containsModel` / `subsetModel` 建模点包含与子集（Empty 是任何区间子集）。
-/

import Init.Data.UInt.Bitwise

namespace TritFormal
namespace IntervalSpec

abbrev F64Bits := UInt64

/-- f64 有限值的模型边界（只用于 finish 的溢出闸）。 -/
def intervalBound : Int := 1152921504606846976

/-! ## 位级加宽（`widen_down` / `widen_up`） -/

/-- `widen_down` 的位模式模型：严格向 −∞ 走一个可表示值。 -/
def widenDownBits (b : F64Bits) : F64Bits :=
  let abs := b &&& 0x7FFF_FFFF_FFFF_FFFF
  if abs > 0x7FF0_0000_0000_0000 then
    b
  else if b = 0x7FF0_0000_0000_0000 then
    0x7FEF_FFFF_FFFF_FFFF
  else if b = 0xFFF0_0000_0000_0000 then
    b
  else if abs = 0 then
    0x8000_0000_0000_0001
  else if (b &&& 0x8000_0000_0000_0000) = 0 then
    b - 1
  else
    b + 1

/-- `widen_up` 的位模式模型：严格向 +∞ 走一个可表示值。 -/
def widenUpBits (b : F64Bits) : F64Bits :=
  let abs := b &&& 0x7FFF_FFFF_FFFF_FFFF
  if abs > 0x7FF0_0000_0000_0000 then
    b
  else if b = 0x7FF0_0000_0000_0000 then
    b
  else if b = 0xFFF0_0000_0000_0000 then
    0xFFEF_FFFF_FFFF_FFFF
  else if abs = 0 then
    1
  else if (b &&& 0x8000_0000_0000_0000) = 0 then
    b + 1
  else
    b - 1

/-- 位级加宽的边界契约。 -/
structure WidenBitsSpec : Prop where
  down_pos_zero : widenDownBits 0x0000_0000_0000_0000 = 0x8000_0000_0000_0001
  down_neg_zero : widenDownBits 0x8000_0000_0000_0000 = 0x8000_0000_0000_0001
  up_pos_zero : widenUpBits 0x0000_0000_0000_0000 = 0x0000_0000_0000_0001
  up_neg_zero : widenUpBits 0x8000_0000_0000_0000 = 0x0000_0000_0000_0001
  down_one : widenDownBits 0x3FF0_0000_0000_0000 = 0x3FEF_FFFF_FFFF_FFFF
  up_one : widenUpBits 0x3FF0_0000_0000_0000 = 0x3FF0_0000_0000_0001
  down_neg_one : widenDownBits 0xBFF0_0000_0000_0000 = 0xBFF0_0000_0000_0001
  up_neg_one : widenUpBits 0xBFF0_0000_0000_0000 = 0xBFEF_FFFF_FFFF_FFFF
  down_pos_inf : widenDownBits 0x7FF0_0000_0000_0000 = 0x7FEF_FFFF_FFFF_FFFF
  up_pos_inf_saturates : widenUpBits 0x7FF0_0000_0000_0000 = 0x7FF0_0000_0000_0000
  down_neg_inf_saturates : widenDownBits 0xFFF0_0000_0000_0000 = 0xFFF0_0000_0000_0000
  up_neg_inf : widenUpBits 0xFFF0_0000_0000_0000 = 0xFFEF_FFFF_FFFF_FFFF
  down_nan_identity : widenDownBits 0x7FF8_0000_0000_0000 = 0x7FF8_0000_0000_0000
  up_nan_identity : widenUpBits 0x7FF8_0000_0000_0000 = 0x7FF8_0000_0000_0000

/-! ## 区间模型 -/

/-- 活区间的有限端点（模型单位）。 -/
structure Boundary where
  lo : Int
  hi : Int
  deriving DecidableEq, Repr

/-- `Interval::new`：两端都是有限值且 `lo ≤ hi` 才存活；否则 EMPTY。 -/
def newModel (lo hi : Option Int) : Option Boundary :=
  match lo, hi with
  | some a, some b => if a ≤ b then some ⟨a, b⟩ else none
  | _, _ => none

/-- `Interval::point` 的模型。 -/
def pointModel (x : Int) : Option Boundary := newModel (some x) (some x)

/-- `Interval::finish`：向两端各加宽 1 后做有限性闸，溢出即 EMPTY。 -/
def finishModel (lo hi : Int) : Option Boundary :=
  let lo' := lo - 1
  let hi' := hi + 1
  if -intervalBound ≤ lo' ∧ lo' ≤ hi' ∧ hi' ≤ intervalBound then
    some ⟨lo', hi'⟩
  else
    none

/-- 宽度；EMPTY 无宽度。 -/
def widthModel : Option Boundary → Option Int
  | none => none
  | some b => some (b.hi - b.lo)

/-- 点包含；EMPTY 不含任何点。 -/
def containsModel (iv : Option Boundary) (x : Int) : Bool :=
  match iv with
  | none => false
  | some b => decide (b.lo ≤ x ∧ x ≤ b.hi)

/-- 子集关系；EMPTY 是任何区间的子集。 -/
def subsetModel (a b : Option Boundary) : Bool :=
  match a, b with
  | none, _ => true
  | some _, none => false
  | some x, some y => decide (y.lo ≤ x.lo ∧ x.hi ≤ y.hi)

/-- 四端点积/商的最小值与最大值。 -/
def min4 (a b c d : Int) : Int := min (min a b) (min c d)

def max4 (a b c d : Int) : Int := max (max a b) (max c d)

/-- 加法：Empty 吸收，端点相加后加宽。 -/
def addModel (a b : Option Boundary) : Option Boundary :=
  match a, b with
  | some x, some y => finishModel (x.lo + y.lo) (x.hi + y.hi)
  | _, _ => none

/-- 减法：`[a.lo - b.hi, a.hi - b.lo]`。 -/
def subModel (a b : Option Boundary) : Option Boundary :=
  match a, b with
  | some x, some y => finishModel (x.lo - y.hi) (x.hi - y.lo)
  | _, _ => none

/-- 乘法：四端点积的 min/max 后加宽。 -/
def mulModel (a b : Option Boundary) : Option Boundary :=
  match a, b with
  | some x, some y =>
      let c0 := x.lo * y.lo
      let c1 := x.lo * y.hi
      let c2 := x.hi * y.lo
      let c3 := x.hi * y.hi
      finishModel (min4 c0 c1 c2 c3) (max4 c0 c1 c2 c3)
  | _, _ => none

/-- 除法：分母区间含 0 直接拒绝，否则四端点商取 min/max 后加宽。 -/
def divModel (a b : Option Boundary) : Option Boundary :=
  match a, b with
  | some x, some y =>
      if y.lo ≤ 0 ∧ 0 ≤ y.hi then
        none
      else
        let c0 := x.lo / y.lo
        let c1 := x.lo / y.hi
        let c2 := x.hi / y.lo
        let c3 := x.hi / y.hi
        finishModel (min4 c0 c1 c2 c3) (max4 c0 c1 c2 c3)
  | _, _ => none

/-- 非负端点的单调平方根代理（只保留非负域与单调外形，不建模 f64 sqrt 数值）。 -/
def intSqrt (z : Int) : Int :=
  if z < 0 then 0 else z / 2

/-- 平方根：Empty 吸收，`lo < 0` 拒绝，否则两端开方后加宽。 -/
def sqrtModel : Option Boundary → Option Boundary
  | none => none
  | some b =>
      if b.lo < 0 then none
      else finishModel (intSqrt b.lo) (intSqrt b.hi)

/-- 构造、Empty 吸收与运算入口契约。 -/
structure IntervalCoreSpec : Prop where
  /-- 构造：倒序区间折叠为 Empty。 -/
  new_inverted : ∀ lo hi, hi < lo → newModel (some lo) (some hi) = none
  /-- 构造：缺失端点（NaN/Inf 模型）折叠为 Empty。 -/
  new_none_left : ∀ hi, newModel none hi = none
  new_none_right : ∀ lo, newModel lo none = none
  /-- 构造：合法有限区间保留两端。 -/
  new_valid : ∀ lo hi, lo ≤ hi → newModel (some lo) (some hi) = some ⟨lo, hi⟩
  /-- Empty 在四则与平方根中吸收一切。 -/
  add_empty_left : ∀ b, addModel none b = none
  add_empty_right : ∀ a, addModel a none = none
  sub_empty_left : ∀ b, subModel none b = none
  mul_empty_left : ∀ b, mulModel none b = none
  div_empty_left : ∀ b, divModel none b = none
  sqrt_empty : sqrtModel none = none

/-- finish 加宽/溢出闸与定义域拒绝契约。 -/
structure IntervalGuardSpec : Prop where
  /-- finish 先向两端各加宽 1，再做有限范围闸。 -/
  finish_widens : finishModel 0 10 = some ⟨-1, 11⟩
  finish_low_overflow : finishModel (-intervalBound) 0 = none
  finish_high_overflow : finishModel 0 intervalBound = none
  /-- 除法分母含 0 拒绝。 -/
  div_zero_denominator :
    ∀ a lo hi, lo ≤ 0 → 0 ≤ hi → divModel a (some ⟨lo, hi⟩) = none
  /-- sqrt 定义域违规拒绝。 -/
  sqrt_negative : ∀ lo hi, lo < 0 → sqrtModel (some ⟨lo, hi⟩) = none

/-- 点包含与子集契约。 -/
structure IntervalSetSpec : Prop where
  /-- 点包含：Empty 不含点，点区间只含自身。 -/
  contains_empty : ∀ x, containsModel none x = false
  contains_point : ∀ x y, containsModel (pointModel x) y = true ↔ x = y
  /-- 子集：Empty 是任何区间的子集。 -/
  subset_empty_left : ∀ b, subsetModel none b = true

/-- 区间算术的整体 refinement 契约。 -/
structure IntervalRefines : Prop where
  core : IntervalCoreSpec
  guards : IntervalGuardSpec
  set : IntervalSetSpec
  widenBits : WidenBitsSpec

end IntervalSpec
end TritFormal