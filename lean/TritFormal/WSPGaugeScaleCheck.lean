/-
trit-formal / WSPGaugeScaleCheck.lean

`GaugeRule::check` 的 `setScale` 分支有两条来源不同的前提：

1. **结构**：层存在、`row < rows`——`WSPGaugeRuleCheck.SafeChecked` 已经对齐；
2. **数值**：`!to.is_finite() || to <= 0.0` 拒绝——`WSPF32Bits.checkScale` 按位模式给出。

两边此前各自成立，但没有接起来：`SafeChecked` 的 `setScale` 用 `0 < value : Rat`，而 Rust
拿到的 `value` 是 f32，能出现 `NaN` / `±∞` / `-0.0` 这些有理数里没有的位模式。本文件补这条
缝：

- `ScaleGate n k row b`：Rust `check` 在 `setScale` 上真正接受的位模式集合（层存在 ∧
  `row < rows` ∧ `checkScale b = true`）；
- `magnitude` / `decode`：把位模式解成 IEEE-754 binary32 的精确有理数值。`magnitude` 是绝对值
  形式（subnormal 用 `m·2^-149`，normal 用 `(2^23+m)·2^(e-150)`），`decode` 再按符号位取正负
  （非有限位模式越出 `checkScale` 的值域，置 0；`-0.0` 与 `+0.0` 在 `Rat` 里同为 0）；
- `decode_pos`：`checkScale b = true` ⇒ `0 < decode b`（subnormal 非零由
  `F32Bits.mantField_ne_zero_of_zero` 提供，normal 由 `2^23 + m > 0` 提供）；
- `decode_pos_iff`：`0 < decode b` ⇔ `checkScale b = true`——反向里负号位、指数域全 1、零位
  模式三种失败都只能让 `decode b ≤ 0`，正性反过来唯一确定位模式门；
- `scaleGate_safeChecked` / `safeChecked_scaleGate` / `scaleGate_iff_safeChecked`：
  `ScaleGate n k row b` 与 `SafeChecked (.setScale k row (decode b)) n x` 互相等价，两个方向都不
  再带 `toRat` 正性或“位模式另有来源”的额外假设；
- `safeChecked_scaleGate_value`：任意 `Rat` 值 `v` 只有确有位模式来源（`∃ b, v = decode b`）才
  能回到某个位模式门——`Rat` 里 `1/3` 这样的值没有 f32 位模式；
- `scaleGate_bits_iff`：`checkScale` 等价于三条掩码事实（符号位 0、指数域非全 1、位模式非零），
  与 Rust 的 `is_finite()` / `> 0.0` 逐位同义。

边界：`decode` 是“位模式 → 精确有理数值”的静态解码，不建模 f32 算术（round-to-nearest、
溢出、NaN 传播、下溢），也不建模 `Patch` 的事务执行；`decide` 表与 Rust
`tests/gauge_scale_check.rs` 共用同一张位模式表。
-/

import Init.Data.Order.PackageFactories
import Init.Grind.Ordered.Rat
import TritFormal.WSPGaugeRuleCheck
import TritFormal.WSPF32Bits
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeScaleCheck

open GaugeDsl
open GaugeRuleCheck

/-- Rust `GaugeRule::check` 在 `setScale` 上接受的位模式：层存在、行号在界内、`checkScale` 通过。 -/
def ScaleGate (n : Net) (k row : Nat) (b : F32Bits.Bits) : Prop :=
  ∃ (pre post : List Layer) (L0 : Layer),
    n.layers = pre ++ L0 :: post ∧ pre.length = k ∧ row < L0.rows ∧
      F32Bits.checkScale b = true

/-- 符号位判定与掩码等价：`negative b = false` ⇔ 最高位为 0。 -/
theorem negative_false_iff (b : F32Bits.Bits) :
    F32Bits.negative b = false ↔ (b &&& 0x80000000) = 0 := by
  simp [F32Bits.negative]

/-- `checkScale` 的三条掩码形式：符号位为 0、指数域不是全 1、位模式不是零。 -/
theorem scaleGate_bits_iff (b : F32Bits.Bits) :
    F32Bits.checkScale b = true ↔
      (b &&& 0x80000000) = 0 ∧ F32Bits.expField b ≠ 0xFF ∧ b ≠ 0 := by
  rw [F32Bits.checkScale_iff, negative_false_iff]
  simp only [F32Bits.isFiniteb, F32Bits.expField, bne_iff_ne]
  constructor <;> rintro ⟨h1, h2, h3⟩ <;> exact ⟨h2, h1, h3⟩

/-- 指数域按位取出的自然数值。 -/
def expNat (b : F32Bits.Bits) : Nat := (F32Bits.expField b).toNat

/-- 尾数域按位取出的自然数值。 -/
def mantNat (b : F32Bits.Bits) : Nat := (F32Bits.mantField b).toNat

/-- 位模式的 IEEE-754 binary32 绝对值（无舍入的有理数）：指数域为 0 时是
`m·2^-149`（subnormal 与零），否则是 `(2^23 + m)·2^(e-150)`（normal）。非有限位模式
（`e = 255`）不在 `checkScale` 的取值域内，这里置 0 作为全函数补全。 -/
def magnitude (b : F32Bits.Bits) : Rat :=
  if expNat b = 0 then
    (mantNat b : Rat) * (2 : Rat) ^ (-149 : Int)
  else if expNat b = 255 then 0
  else
    ((2 ^ 23 + mantNat b : Nat) : Rat) * (2 : Rat) ^ ((expNat b : Int) - 150)

/-- 位模式的 IEEE-754 binary32 精确值（无舍入的有理数）：`magnitude` 再按符号位取正负。
非有限位模式置 0 补全；`-0.0` 与 `+0.0` 在 `Rat` 里同为 0。 -/
def decode (b : F32Bits.Bits) : Rat :=
  if F32Bits.negative b then -magnitude b else magnitude b

/-- 任意自然数强转成的有理数非负。 -/
private theorem rat_natCast_nonneg (n : Nat) : (0 : Rat) ≤ (n : Rat) := by
  by_cases hn : n = 0
  · simp [hn]
  · exact Rat.le_of_lt (Rat.natCast_pos.mpr (Nat.pos_of_ne_zero hn))

/-- `magnitude` 永远非负。 -/
theorem magnitude_nonneg (b : F32Bits.Bits) : 0 ≤ magnitude b := by
  have h2 : (0 : Rat) < 2 := by decide
  by_cases he0 : expNat b = 0
  · rw [magnitude]
    simp only [he0, ↓reduceIte]
    exact Rat.mul_nonneg (rat_natCast_nonneg _) (Rat.le_of_lt (Rat.zpow_pos h2))
  · by_cases he255 : expNat b = 255
    · rw [magnitude]
      simp [he255]
    · rw [magnitude]
      simp only [he0, he255, ↓reduceIte]
      exact Rat.mul_nonneg (rat_natCast_nonneg _) (Rat.le_of_lt (Rat.zpow_pos h2))

/-- `checkScale` 通过的位模式绝对值严格为正。 -/
theorem magnitude_pos_of_checkScale (b : F32Bits.Bits) (h : F32Bits.checkScale b = true) :
    0 < magnitude b := by
  rw [F32Bits.checkScale_iff] at h
  rcases h with ⟨hfin, hneg, hne⟩
  have hexp_ne : F32Bits.expField b ≠ 0xFF := by
    simpa [F32Bits.isFiniteb, bne_iff_ne] using hfin
  have h2 : (0 : Rat) < 2 := by decide
  have he255 : expNat b ≠ 255 := by
    intro he
    apply hexp_ne
    apply UInt32.toNat_inj.mp
    simpa [expNat] using he
  by_cases he0 : expNat b = 0
  · rw [magnitude]
    simp only [he0, ↓reduceIte]
    have hexp0 : F32Bits.expField b = 0 := by
      apply UInt32.toNat_inj.mp
      simpa [expNat] using he0
    have hmne : F32Bits.mantField b ≠ 0 := F32Bits.mantField_ne_zero_of_zero b hne hneg hexp0
    have hm0 : mantNat b ≠ 0 := by
      intro hm
      apply hmne
      apply UInt32.toNat_inj.mp
      simpa [mantNat] using hm
    have hmpos : (0 : Rat) < (mantNat b : Rat) := Rat.natCast_pos.mpr (Nat.pos_of_ne_zero hm0)
    exact Rat.mul_pos hmpos (Rat.zpow_pos h2)
  · rw [magnitude]
    simp only [he0, he255, ↓reduceIte]
    have hnum : 0 < (2 ^ 23 + mantNat b : Nat) := Nat.pos_of_ne_zero (by omega)
    have hpos : (0 : Rat) < ((2 ^ 23 + mantNat b : Nat) : Rat) := Rat.natCast_pos.mpr hnum
    exact Rat.mul_pos hpos (Rat.zpow_pos h2)

/-- `checkScale` 通过的位模式解码后严格为正。 -/
theorem decode_pos (b : F32Bits.Bits) (h : F32Bits.checkScale b = true) :
    0 < decode b := by
  have hneg : F32Bits.negative b = false := by
    rw [F32Bits.checkScale_iff] at h
    exact h.2.1
  rw [decode]
  simp only [hneg, Bool.false_eq_true, ↓reduceIte]
  exact magnitude_pos_of_checkScale b h

/-- 反方向：解码值严格为正，当且仅当位模式通过 `checkScale`。负号位、指数域全 1 与零
位模式都只能让 `decode` 落到 `≤ 0`。 -/
theorem decode_pos_iff (b : F32Bits.Bits) :
    0 < decode b ↔ F32Bits.checkScale b = true := by
  constructor
  · intro hpos
    rw [F32Bits.checkScale_iff]
    refine ⟨?_, ?_, ?_⟩
    · by_cases hfin : F32Bits.isFiniteb b = true
      · exact hfin
      · exfalso
        have hfalse : F32Bits.isFiniteb b = false := by
          cases h : F32Bits.isFiniteb b with
          | false => rfl
          | true => exact absurd h hfin
        have hexp : F32Bits.expField b = 0xFF := by
          simpa [F32Bits.isFiniteb, bne_iff_ne] using hfalse
        have hmag0 : magnitude b = 0 := by
          rw [magnitude]
          have he : expNat b = 255 := by simp [expNat, hexp]
          simp [he]
        have hdec0 : decode b = 0 := by
          rw [decode]
          by_cases hneg : F32Bits.negative b = true <;> simp [hneg, hmag0]
        rw [hdec0] at hpos
        exact Rat.lt_irrefl hpos
    · cases hneg : F32Bits.negative b
      · rfl
      · exfalso
        have hdec : decode b = -magnitude b := by
          rw [decode]
          simp only [hneg, ↓reduceIte]
        rw [hdec] at hpos
        have hnle : -(magnitude b) ≤ 0 := by
          have := Rat.neg_le_neg (magnitude_nonneg b)
          simpa using this
        exact (Rat.not_lt.mpr hnle) hpos
    · intro hb
      subst b
      have hdec0 : decode 0 = 0 := by
        rw [decode]
        have hneg : F32Bits.negative 0 = false := by decide
        have hmag : magnitude 0 = 0 := by
          rw [magnitude]
          simp [expNat, mantNat, F32Bits.expField, F32Bits.mantField]
        simp [hneg, hmag]
      rw [hdec0] at hpos
      exact Rat.lt_irrefl hpos
  · intro h
    exact decode_pos b h

/-! ### `decode` 的具体值锚点（同一张位模式表） -/

/-- `1.0f32` 的解码值是 `1`。 -/
theorem decode_one : decode 0x3F800000 = 1 := by
  have hneg : F32Bits.negative 0x3F800000 = false := by decide
  simp [decode, hneg, magnitude, expNat, mantNat, F32Bits.expField, F32Bits.mantField]
  simpa [Rat.zpow_neg, Rat.zpow_natCast] using
    (Rat.mul_inv_cancel (8388608 : Rat) (by decide))

/-- `0.5f32` 的解码值是 `1/2`。 -/
theorem decode_half : decode 0x3F000000 = 1/2 := by
  have hneg : F32Bits.negative 0x3F000000 = false := by decide
  simp [decode, hneg, magnitude, expNat, mantNat, F32Bits.expField, F32Bits.mantField]
  have h23 : (8388608 : Rat) * (2 : Rat) ^ (-23 : Int) = 1 := by
    simpa [Rat.zpow_neg, Rat.zpow_natCast] using
      (Rat.mul_inv_cancel (8388608 : Rat) (by decide))
  have hz : (2 : Rat) ^ (-24 : Int) =
      (2 : Rat) ^ (-1 : Int) * (2 : Rat) ^ (-23 : Int) := by
    rw [← Rat.zpow_add (by decide : (2 : Rat) ≠ 0)]
    congr 1
  rw [hz, ← Rat.mul_assoc, Rat.mul_comm (8388608 : Rat) ((2 : Rat) ^ (-1 : Int)),
    Rat.mul_assoc, h23, Rat.mul_one, Rat.div_def, Rat.one_mul]
  simp [Rat.zpow_neg]

/-- 最小正 subnormal 的解码值是 `2^-149`。 -/
theorem decode_minSubnormal : decode 0x00000001 = (2 : Rat) ^ (-149 : Int) := by
  have hneg : F32Bits.negative 0x00000001 = false := by decide
  simp [decode, hneg, magnitude, expNat, mantNat, F32Bits.expField, F32Bits.mantField]

/-- 最大有限正值的解码值是 `(2^24 - 1)·2^104`。 -/
theorem decode_maxFinite :
    decode 0x7F7FFFFF = ((2 ^ 24 - 1 : Nat) : Rat) * (2 : Rat) ^ (104 : Int) := by
  have hneg : F32Bits.negative 0x7F7FFFFF = false := by decide
  simp [decode, hneg, magnitude, expNat, mantNat, F32Bits.expField, F32Bits.mantField]

/-- `+0.0` 的解码值是 `0`。 -/
theorem decode_posZero : decode 0x00000000 = 0 := by
  have hneg : F32Bits.negative 0x00000000 = false := by decide
  simp [decode, hneg, magnitude, expNat, mantNat, F32Bits.expField, F32Bits.mantField]

/-- `-0.0` 的解码值也是 `0`（`Rat` 不区分正负零）。 -/
theorem decode_negZero : decode 0x80000000 = 0 := by
  have hneg : F32Bits.negative 0x80000000 = true := by decide
  simp [decode, hneg, magnitude, expNat, mantNat, F32Bits.expField, F32Bits.mantField]

/-- 非有限位模式不在 `checkScale` 值域内，`decode` 的补全值是 `0`（quiet NaN 示例）。 -/
theorem decode_nan : decode 0x7FC00000 = 0 := by
  have hneg : F32Bits.negative 0x7FC00000 = false := by decide
  simp [decode, hneg, magnitude, expNat, F32Bits.expField]

/-- 负 quiet NaN 同样补全为 `0`。 -/
theorem decode_negNan : decode 0xFFC00000 = 0 := by
  have hneg : F32Bits.negative 0xFFC00000 = true := by decide
  simp [decode, hneg, magnitude, expNat, F32Bits.expField]

/-- `-1.0f32` 的解码值是 `-1`（符号位进入解码值）。 -/
theorem decode_negOne : decode 0xBF800000 = -1 := by
  have hneg : F32Bits.negative 0xBF800000 = true := by decide
  simp [decode, hneg, magnitude, expNat, mantNat, F32Bits.expField, F32Bits.mantField]
  simpa [Rat.zpow_neg, Rat.zpow_natCast] using
    congrArg (fun x : Rat => -x) (Rat.mul_inv_cancel (8388608 : Rat) (by decide))

/-- `-0.5f32` 的解码值是 `-(1/2)`。 -/
theorem decode_negHalf : decode 0xBF000000 = -(1/2) := by
  have hneg : F32Bits.negative 0xBF000000 = true := by decide
  simp [decode, hneg, magnitude, expNat, mantNat, F32Bits.expField, F32Bits.mantField]
  have h23 : (8388608 : Rat) * (2 : Rat) ^ (-23 : Int) = 1 := by
    simpa [Rat.zpow_neg, Rat.zpow_natCast] using
      (Rat.mul_inv_cancel (8388608 : Rat) (by decide))
  have hz : (2 : Rat) ^ (-24 : Int) =
      (2 : Rat) ^ (-1 : Int) * (2 : Rat) ^ (-23 : Int) := by
    rw [← Rat.zpow_add (by decide : (2 : Rat) ≠ 0)]
    congr 1
  rw [hz, ← Rat.mul_assoc, Rat.mul_comm (8388608 : Rat) ((2 : Rat) ^ (-1 : Int)),
    Rat.mul_assoc, h23, Rat.mul_one]
  simp [Rat.zpow_neg, Rat.div_def]

/-- 符号位为 1 的位模式一律被拒（含 `-0.0` 与负 subnormal）。 -/
theorem scaleGate_negative_false {b : F32Bits.Bits} (h : F32Bits.negative b = true) :
    F32Bits.checkScale b = false :=
  F32Bits.checkScale_of_negative h

/-- 指数域全 1 的位模式一律被拒（NaN 与 `±∞`）。 -/
theorem scaleGate_nonfinite_false {b : F32Bits.Bits} (h : F32Bits.expField b = 0xFF) :
    F32Bits.checkScale b = false := by
  simp [F32Bits.checkScale, F32Bits.isFiniteb, h]

/-- 位模式为零（`+0.0`）一律被拒。 -/
theorem scaleGate_zero_false : F32Bits.checkScale 0 = false :=
  F32Bits.checkScale_zero

/-- 位模式层面的门 ⇒ DSL 层的 `SafeChecked`：用 `decode` 取值，`decode_pos` 提供正性，
不再带 `toRat` 正性假设。 -/
theorem scaleGate_safeChecked {n : Net} {k row : Nat} {b : F32Bits.Bits} {x : List Trit}
    (h : ScaleGate n k row b) :
    SafeChecked (.setScale k row (decode b)) n x := by
  rcases h with ⟨pre, post, L0, hlayers, hlen, hrow, hscale⟩
  exact ⟨pre, post, L0, hlayers, hlen, hrow, decode_pos b hscale⟩

/-- 反向（位模式层）：`SafeChecked` 的 `setScale` 分支接受 `decode b`，则由
`decode_pos_iff` 直接取回 `checkScale b = true`，不需要额外假设。 -/
theorem safeChecked_scaleGate {n : Net} {k row : Nat} {b : F32Bits.Bits} {x : List Trit}
    (h : SafeChecked (.setScale k row (decode b)) n x) :
    ScaleGate n k row b := by
  rcases h with ⟨pre, post, L0, hlayers, hlen, hrow, hpos⟩
  exact ⟨pre, post, L0, hlayers, hlen, hrow, (decode_pos_iff b).mp hpos⟩

/-- `setScale` 的位模式门与 DSL 层 `SafeChecked` 在固定位模式 `b` 上完全等价。 -/
theorem scaleGate_iff_safeChecked {n : Net} {k row : Nat} {b : F32Bits.Bits} {x : List Trit} :
    ScaleGate n k row b ↔ SafeChecked (.setScale k row (decode b)) n x :=
  ⟨scaleGate_safeChecked, safeChecked_scaleGate⟩

/-- 值层的反向：任意 `Rat` 值只要确有位模式来源 `∃ b, v = decode b` 就回到位模式门。
`Rat` 比 f32 宽（`1/3` 没有精确位模式），但这个界不涉及正性：正性由 `SafeChecked` 给出后
经 `decode_pos_iff` 反推出 `checkScale`。 -/
theorem safeChecked_scaleGate_value
    {n : Net} {k row : Nat} {v : Rat} {x : List Trit}
    (h : SafeChecked (.setScale k row v) n x)
    (hb : ∃ b, v = decode b) :
    ∃ b, ScaleGate n k row b := by
  rcases hb with ⟨b, hv⟩
  rw [hv] at h
  exact ⟨b, safeChecked_scaleGate h⟩

/-- 结构部分独立于位模式：`ScaleGate` 只看层与行号时就是 `SafeChecked` 的结构项。 -/
theorem scaleGate_structure {n : Net} {k row : Nat} {b : F32Bits.Bits}
    (h : ScaleGate n k row b) :
    ∃ (pre post : List Layer) (L0 : Layer),
      n.layers = pre ++ L0 :: post ∧ pre.length = k ∧ row < L0.rows := by
  rcases h with ⟨pre, post, L0, hlayers, hlen, hrow, _hscale⟩
  exact ⟨pre, post, L0, hlayers, hlen, hrow⟩

/-! ### 具体位模式：与 Rust `tests/gauge_scale_check.rs` 同一张表 -/

/-- `1.0f32`。 -/
theorem gate_one : F32Bits.checkScale 0x3F800000 = true := by decide

/-- `0.5f32`。 -/
theorem gate_half : F32Bits.checkScale 0x3F000000 = true := by decide

/-- 最小正 subnormal。 -/
theorem gate_minSubnormal : F32Bits.checkScale 0x00000001 = true := by decide

/-- 最大有限正值。 -/
theorem gate_maxFinite : F32Bits.checkScale 0x7F7FFFFF = true := by decide

/-- `+0.0`。 -/
theorem gate_posZero : F32Bits.checkScale 0x00000000 = false := by decide

/-- `-0.0`。 -/
theorem gate_negZero : F32Bits.checkScale 0x80000000 = false := by decide

/-- 负的最小 subnormal。 -/
theorem gate_negMinSubnormal : F32Bits.checkScale 0x80000001 = false := by decide

/-- `+∞`。 -/
theorem gate_posInf : F32Bits.checkScale 0x7F800000 = false := by decide

/-- `-∞`。 -/
theorem gate_negInf : F32Bits.checkScale 0xFF800000 = false := by decide

/-- quiet NaN。 -/
theorem gate_nan : F32Bits.checkScale 0x7FC00000 = false := by decide

/-- 负 quiet NaN。 -/
theorem gate_negNan : F32Bits.checkScale 0xFFC00000 = false := by decide

/-- 全 1 位模式。 -/
theorem gate_allOnes : F32Bits.checkScale 0xFFFFFFFF = false := by decide

/-! ### 规则层的具体例子：层 / 行界与 `seq` -/

/-- 单层 `2×2`，`w` 全 `Unknown`，`s` 全 1。 -/
def net2x2 : Net where
  layers := [{ rows := 2, cols := 2, w := [[.Unknown, .Unknown], [.Unknown, .Unknown]],
               b := [.Unknown, .Unknown], s := [1, 1] }]

/-- 第 0 层第 0 行的 `1.0` 位模式通过。 -/
theorem gate_net2x2_row0 : ScaleGate net2x2 0 0 0x3F800000 := by
  refine ⟨[], [], _, rfl, rfl, ?_, gate_one⟩
  simp

/-- 行号越界（`row = 2`）被结构项拒绝。 -/
theorem not_gate_net2x2_row2 : ¬ ScaleGate net2x2 0 2 0x3F800000 := by
  rintro ⟨pre, post, L0, hlayers, _hlen, hrow, _hscale⟩
  cases pre with
  | nil =>
      simp only [List.nil_append] at hlayers
      rcases hlayers with ⟨rfl, rfl, rfl⟩
      simp at hrow
  | cons p ps =>
      simp [net2x2] at hlayers

/-- 层号越界被结构项拒绝。 -/
theorem not_gate_net2x2_layer1 : ¬ ScaleGate net2x2 1 0 0x3F800000 := by
  rintro ⟨pre, post, L0, hlayers, hlen, _hrow, _hscale⟩
  cases pre with
  | nil =>
      simp only [List.nil_append] at hlayers
      rcases hlayers with ⟨rfl, rfl, rfl⟩
      simp at hlen
  | cons p ps =>
      simp [net2x2] at hlayers

/-- 位模式被拒：结构再对也不通过。 -/
theorem not_gate_net2x2_nan : ¬ ScaleGate net2x2 0 0 0x7FC00000 := by
  rintro ⟨pre, post, L0, hlayers, _hlen, _hrow, hscale⟩
  rw [gate_nan] at hscale
  exact Bool.false_ne_true hscale

end GaugeScaleCheck
end WSP
end TritFormal

-- @proof-triple positive: decode_pos_iff
-- @proof-triple negative: not_gate_net2x2_row2
-- @proof-triple hardened: scaleGate_iff_safeChecked
