/-
trit-formal / WSPF32Bits.lean

`Edit::SetScale` 校验里的 f32 判定，以及 `bias_f32` 的有限性，按**位模式**建模。

Rust 侧只看两条判定（`crates/trit-wspace/src/edit/ops.rs:70`）：

    Edit::SetScale { layer, row, to } => {
        if row >= target.rows() { return Err(Error::OutOfBounds { .. }); }
        if !to.is_finite() || to <= 0.0 {
            return Err(Error::InvalidScale { row, value: to });
        }
    }

以及 `Layer::with_bias_f32`（`crates/trit-wspace/src/net.rs:127`）要求每个 `bias_f32` 都有限。

## 为什么用 `UInt32` 位模式，而不是 Lean 的 `Float32` 或定点有理数

* Rust 的这两条判定只用到 `is_finite` / `> 0.0`，规范键（`canonical.rs` 的层键尾部）
  也是直接存 `to_bits()` 的位模式；位模式是两侧的共同语言。
* `-0.0`、subnormal、NaN 载荷这三类只有位模式能精确区分：`-0.0` 与 `+0.0` 在有理数
  近似里分不开，NaN / Inf 根本没有有理数像。
* Lean 的 `Float32` 到 `Float` 的转换是 C 侧 extern，无法在定理里拆开，拿它当模型反而
  把可证的部分变成不透明。

## 建模边界（重要）

本文件只覆盖**分类层**：`is_finite` / 符号 / 是否零，也就是 `check` 真正读的那几个比特。
f32 的算术（round-to-nearest、`resid` 跳连的数值语义）、`setScale` 的数值大小关系
都**不**在这里建模；因此这是“判定逐位对齐”，不是“整个 f32 语义与 Rust 等价”。

`resid` 不在这一层：它是 `Layer::resid: bool`（`crates/trit-wspace/src/net.rs:29`），只有一位，与 f32 无关。

幅度（`bias_f32`）的写入模型在本文件末节：`set_bias`（`crates/trit-wspace/src/net.rs:252`）**无条件清空整层**，
不看新旧位模式，所以 `writeBias` 取的是“这一层有没有同层 `SetBias`”这一位，而不是新偏置的位模式；
未被点名则幅度一位不动。`diff_exact` 对“靶幅度既非原值也非空”的拒绝因此是精确的；
比较按位模式，`+0.0` / `-0.0` 不相等。

判定与 Rust 的对齐由两处钉子保证：

1. 本文件里的 `checkScale_*` 具体位模式引理（`decide` 关闭），表与 Rust 侧测试
   `crates/trit-wspace/tests/f32_scale_bits.rs` 逐条相同；
2. 一般性定理 `isFiniteb_iff_not_nan_inf` / `checkScale_iff` / `allFinite_iff`，
   把“指数域全 1 = 非有限”“有限位模式上 `> 0.0` = 符号位 0 且非零”固定下来。
-/

import Init.Grind.Homo.Extra
import Init.Data.UInt.Bitwise
import Init.RCases
import Init.Data.Int.OfNat
namespace TritFormal
namespace WSP
namespace F32Bits

/-- f32 位模式。 -/
abbrev Bits := UInt32

/-- 指数域（第 23–30 位）。 -/
def expField (b : Bits) : UInt32 := (b >>> 23) &&& 0xFF

/-- 尾数域（低 23 位）。 -/
def mantField (b : Bits) : UInt32 := b &&& 0x7FFFFF

/-- 符号位为 1（包含 `-0.0` 与负 NaN）。 -/
def negative (b : Bits) : Bool := (b &&& 0x80000000) != 0

/-- NaN：指数域全 1 且尾数非零。 -/
def isNaNb (b : Bits) : Bool := expField b == 0xFF && mantField b != 0

/-- 无穷：指数域全 1 且尾数为零。 -/
def isInfb (b : Bits) : Bool := expField b == 0xFF && mantField b == 0

/-- 有限：指数域不是全 1。对应 Rust `f32::is_finite`。 -/
def isFiniteb (b : Bits) : Bool := expField b != 0xFF

/-- 零（`+0.0` 或 `-0.0`）：除符号位外全零。 -/
def isZero (b : Bits) : Bool := (b &&& 0x7FFFFFFF) == 0

/-- `Edit::SetScale` 的判定：`to.is_finite() && to > 0.0`。
在有限位模式上 `to > 0.0` 就是“符号位为 0 且不是 `+0.0`”。 -/
def checkScale (b : Bits) : Bool := isFiniteb b && !negative b && b != 0

/-- 一张 `bias_f32` 表全部有限，对应 `Layer::with_bias_f32` 的校验。 -/
def allFinite : List Bits → Bool
  | [] => true
  | b :: bs => isFiniteb b && allFinite bs

/-- 有限 ⇔ 既不是 NaN 也不是无穷。 -/
theorem isFiniteb_iff_not_nan_inf (b : Bits) :
    isFiniteb b = true ↔ isNaNb b = false ∧ isInfb b = false := by
  simp only [isFiniteb, isNaNb, isInfb]
  by_cases h : expField b = 0xFF
  · by_cases hm : mantField b = 0 <;> simp [h, hm]
  · simp [h]

/-- `checkScale` 的三条件形式：有限、符号位为 0、不是 `+0.0`。 -/
theorem checkScale_iff (b : Bits) :
    checkScale b = true ↔ isFiniteb b = true ∧ negative b = false ∧ b ≠ 0 := by
  simp [checkScale, Bool.and_eq_true, and_assoc]

/-- `checkScale` 通过则一定有限。 -/
theorem checkScale_finite {b : Bits} (h : checkScale b = true) : isFiniteb b = true :=
  ((checkScale_iff b).mp h).1

/-- `checkScale` 通过则不是 `-0.0`：符号位必须为 0。 -/
theorem checkScale_not_negative {b : Bits} (h : checkScale b = true) : negative b = false :=
  ((checkScale_iff b).mp h).2.1

/-- `bias_f32` 全有限 ⇔ 每一项都有限。 -/
theorem allFinite_iff (bs : List Bits) :
    allFinite bs = true ↔ ∀ b ∈ bs, isFiniteb b = true := by
  induction bs with
  | nil => simp [allFinite]
  | cons b bs ih =>
      simp only [allFinite, Bool.and_eq_true, List.mem_cons, forall_eq_or_imp]
      rw [ih]

/-- `checkScale` 通过则一定不是 NaN。 -/
theorem checkScale_not_nan {b : Bits} (h : checkScale b = true) : isNaNb b = false :=
  ((isFiniteb_iff_not_nan_inf b).mp (checkScale_finite h)).1

/-- `checkScale` 通过则一定不是无穷。 -/
theorem checkScale_not_inf {b : Bits} (h : checkScale b = true) : isInfb b = false :=
  ((isFiniteb_iff_not_nan_inf b).mp (checkScale_finite h)).2

/-- 任何符号位为 1 的位模式都过不了 `checkScale`，`-0.0` 与负 subnormal 都在此列。 -/
theorem checkScale_of_negative {b : Bits} (h : negative b = true) : checkScale b = false := by
  simp [checkScale, h]

/-- `+0.0` 过不了：`to > 0.0` 不成立。 -/
theorem checkScale_zero : checkScale 0 = false := by decide

/-- 指数域为零、符号位为 0 且位模式非零 ⇒ 尾数域非零：这正是 subnormal 非零的位层面事实，
也是把 `checkScale` 接回 IEEE 数值时唯一需要拆位的地方。 -/
theorem mantField_ne_zero_of_zero (b : Bits) (hne : b ≠ 0)
    (hneg : negative b = false) (hexp : expField b = 0) :
    mantField b ≠ 0 := by
  intro hm
  apply hne
  apply UInt32.toNat_inj.mp
  have hn : b.toNat = 0 := by
    have h1 : b.toNat &&& 0x7FFFFF = 0 := by
      have := congrArg UInt32.toNat hm
      simpa [mantField] using this
    have h2 : (b.toNat >>> 23) &&& 0xFF = 0 := by
      have := congrArg UInt32.toNat hexp
      simpa [expField] using this
    have h3 : b.toNat &&& 0x80000000 = 0 := by
      have hs : (b &&& 0x80000000) = 0 := by
        simpa [negative, bne_iff_ne] using hneg
      have := congrArg UInt32.toNat hs
      simpa using this
    have h4 : b.toNat < 2 ^ 32 := by
      simpa [UInt32.size] using UInt32.toNat_lt_size b
    grind
  simpa using hn

/-! ### 具体位模式：与 Rust 侧同一张表 -/

/-- `1.0f32` 的位模式。 -/
def oneBits : Bits := 0x3F800000

/-- `0.5f32` 的位模式。 -/
def halfBits : Bits := 0x3F000000

/-- 最小正 subnormal（`f32::from_bits(1)`）。 -/
def minSubnormalBits : Bits := 0x00000001

/-- 最大有限正值（`f32::from_bits(0x7F7FFFFF)`）。 -/
def maxFiniteBits : Bits := 0x7F7FFFFF

theorem checkScale_one : checkScale oneBits = true := by decide

theorem checkScale_half : checkScale halfBits = true := by decide

theorem checkScale_minSubnormal : checkScale minSubnormalBits = true := by decide

theorem checkScale_maxFinite : checkScale maxFiniteBits = true := by decide

/-- `+0.0` 不通过：需要 `> 0.0`。 -/
theorem checkScale_posZero : checkScale 0x00000000 = false := by decide

/-- `-0.0` 不通过，且判定确实读到了符号位。 -/
theorem checkScale_negZero : checkScale 0x80000000 = false := by decide

theorem negative_negZero : negative 0x80000000 = true := by decide

/-- 负的 subnormal 不通过。 -/
theorem checkScale_negMinSubnormal : checkScale 0x80000001 = false := by decide

/-- `+∞` 有限性先挂掉。 -/
theorem checkScale_posInf : checkScale 0x7F800000 = false := by decide

/-- `-∞` 两个条件都挂掉。 -/
theorem checkScale_negInf : checkScale 0xFF800000 = false := by decide

/-- quiet NaN（`f32::NAN`）不通过。 -/
theorem checkScale_nan : checkScale 0x7FC00000 = false := by decide

/-- 负 NaN 不通过。 -/
theorem checkScale_negNan : checkScale 0xFFC00000 = false := by decide

/-- 全 1 位模式不是数。 -/
theorem isFiniteb_allOnes : isFiniteb 0xFFFFFFFF = false := by decide

/-- `+∞` 是无穷但不是 NaN，可以直接看出 `isFiniteb` 与 NaN 判定的分工。 -/
theorem isInfb_posInf : isInfb 0x7F800000 = true := by decide

theorem isNaNb_nan : isNaNb 0x7FC00000 = true := by decide

/-- 一张最小 `bias_f32` 表：`[0.0, -0.0, 1.0]` 全部有限。 -/
theorem allFinite_zero_one :
    allFinite [0x00000000, 0x80000000, oneBits] = true := by decide

/-- 带 `+∞` 的表不通过，对应 `with_bias_f32` 的拒绝。 -/
theorem allFinite_posInf_false :
    allFinite [oneBits, 0x7F800000] = false := by decide

/-- 带 NaN 的表不通过。 -/
theorem allFinite_nan_false :
    allFinite [0x7FC00000] = false := by decide

/-! ### 幅度写入：位模式相等才保留

`Patch::diff_exact` 用位模式（而不是 `==`）比 `bias_f32`：`+0.0` 与 `-0.0` 数值相等，
`canonical.rs` 的规范键里却是两个键。下面的模型把"编辑只能保留或清空幅度"钉住，
于是"靶幅度既非原值也非空"时拒绝是**精确**的，不是偷懒。
-/

/-- 幅度状态：`none` 表示这一层没有 f32 读数。 -/
abbrev Mag := Option Bits

/-- `Layer::set_bias`（`crates/trit-wspace/src/net.rs:252`）对幅度的影响：**被点名就整层清空**，没点名则一位不动。
参数是“这一层有没有同层 `SetBias`”（对应 `edit/exact/mag/bits.rs::clears`），不是新偏置的位模式：
三值偏置一旦被编辑，旧 f32 读数就不再对应，哪怕新旧位模式相同也一样。 -/
def writeBias (touched : Bool) (m : Mag) : Mag := if touched then none else m

/-- 没被点名：幅度原样。 -/
theorem writeBias_false (m : Mag) : writeBias false m = m := rfl

/-- 被点名：幅度恒空。 -/
theorem writeBias_true (m : Mag) : writeBias true m = none := rfl

/-- 位模式相同也照清：`reconcile` 首档（#1411）必须拒绝，不能因为“位模式没变”就放行。 -/
theorem writeBias_clears_same_bits (b : Bits) : writeBias true (some b) = none := rfl

/-- 一条编辑之后幅度只有两种可能：还是原样，或者被清空。 -/
theorem writeBias_eq_or_none (touched : Bool) (m : Mag) :
    writeBias touched m = m ∨ writeBias touched m = none := by
  cases touched with
  | false => exact Or.inl rfl
  | true => exact Or.inr rfl

/-- 靶幅度既不是原值也不是空 ⇒ 没有任何编辑能到达它（`diff_exact` 拒绝的正是这种）。 -/
theorem unreachable_of_ne (m t : Mag) (h₁ : t ≠ m) (h₂ : t ≠ none) (touched : Bool) :
    writeBias touched m ≠ t := by
  rcases writeBias_eq_or_none touched m with h | h
  · rw [h]; exact fun ht => h₁ ht.symm
  · rw [h]; exact fun ht => h₂ ht.symm

/-- `+0.0` 判为零。 -/
theorem isZero_posZero : isZero 0x00000000 = true := by decide

/-- `-0.0` 也判为零：`isZero` 分不开两个零。 -/
theorem isZero_negZero : isZero 0x80000000 = true := by decide

/-- 但位模式不同：数值相等不足以做差集门。 -/
theorem posZero_ne_negZero_bits : (0x00000000 : Bits) ≠ 0x80000000 := by decide

/-- 具体对照：原值 `+0.0`、靶 `-0.0` 不可达，所以必须拒绝而不是给空补丁。 -/
theorem negZero_mag_unreachable :
    writeBias true (some 0x00000000) ≠ some 0x80000000 := by decide

end F32Bits
end WSP
end TritFormal

-- @proof-triple positive: writeBias_eq_or_none
-- @proof-triple negative: negZero_mag_unreachable
-- @proof-triple hardened: isFiniteb_allOnes
