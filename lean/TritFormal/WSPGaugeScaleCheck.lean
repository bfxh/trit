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
- `decode`：把位模式解成 IEEE-754 binary32 的精确有理数值（subnormal 用 `m·2^-149`，
  normal 用 `(2^23+m)·2^(e-150)`；非有限位模式越出 `checkScale` 的值域，置 0）；
- `decode_pos`：`checkScale b = true` ⇒ `0 < decode b`（subnormal 非零由
  `F32Bits.mantField_ne_zero_of_zero` 提供，normal 由 `2^23 + m > 0` 提供）；
- `scaleGate_safeChecked`：`ScaleGate` 直接推出 DSL 层的
  `SafeChecked (.setScale k row (decode b))`，不再把 `toRat` 的正性当假设；
- `safeChecked_scaleGate`：反向只在“`value` 确有位模式来源”时成立——`Rat` 里 `1/3` 这样
  的值没有 f32 位模式，所以反向必须带 `∃ b, v = decode b`；
- `scaleGate_bits_iff`：`checkScale` 等价于三条掩码事实（符号位 0、指数域非全 1、位模式非零），
  与 Rust 的 `is_finite()` / `> 0.0` 逐位同义。

边界：`decode` 是“位模式 → 精确有理数值”的静态解码，不建模 f32 算术（round-to-nearest、
溢出、NaN 传播、下溢），也不建模 `Patch` 的事务执行；`decide` 表与 Rust
`tests/gauge_scale_check.rs` 共用同一张位模式表。
-/

import TritFormal.WSPGaugeRuleCheck
import TritFormal.WSPF32Bits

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

/-- 位模式的 IEEE-754 binary32 精确值（无舍入的有理数）：指数域为 0 时是
`m·2^-149`（subnormal 与零），否则是 `(2^23 + m)·2^(e-150)`（normal）。非有限位模式
（`e = 255`）不在 `checkScale` 的取值域内，这里置 0 作为全函数补全。 -/
def decode (b : F32Bits.Bits) : Rat :=
  if expNat b = 0 then
    (mantNat b : Rat) * (2 : Rat) ^ (-149 : Int)
  else if expNat b = 255 then 0
  else
    ((2 ^ 23 + mantNat b : Nat) : Rat) * (2 : Rat) ^ ((expNat b : Int) - 150)

/-- `checkScale` 通过的位模式解码后严格为正。 -/
theorem decode_pos (b : F32Bits.Bits) (h : F32Bits.checkScale b = true) :
    0 < decode b := by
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
  · rw [decode]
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
    have hpow : (0 : Rat) < (2 : Rat) ^ (-149 : Int) := Rat.zpow_pos h2
    exact Rat.mul_pos hmpos hpow
  · rw [decode]
    simp only [he0, he255, ↓reduceIte]
    have hnum : 0 < (2 ^ 23 + mantNat b : Nat) := Nat.pos_of_ne_zero (by omega)
    have hpos : (0 : Rat) < ((2 ^ 23 + mantNat b : Nat) : Rat) := Rat.natCast_pos.mpr hnum
    exact Rat.mul_pos hpos (Rat.zpow_pos h2)

/-! ### `decode` 的具体值锚点（同一张位模式表） -/

/-- `1.0f32` 的解码值是 `1`。 -/
theorem decode_one : decode 0x3F800000 = 1 := by
  simp [decode, expNat, mantNat, F32Bits.expField, F32Bits.mantField]
  simpa [Rat.zpow_neg, Rat.zpow_natCast] using
    (Rat.mul_inv_cancel (8388608 : Rat) (by decide))

/-- `0.5f32` 的解码值是 `1/2`。 -/
theorem decode_half : decode 0x3F000000 = 1/2 := by
  simp [decode, expNat, mantNat, F32Bits.expField, F32Bits.mantField]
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
  simp [decode, expNat, mantNat, F32Bits.expField, F32Bits.mantField]

/-- 最大有限正值的解码值是 `(2^24 - 1)·2^104`。 -/
theorem decode_maxFinite :
    decode 0x7F7FFFFF = ((2 ^ 24 - 1 : Nat) : Rat) * (2 : Rat) ^ (104 : Int) := by
  simp [decode, expNat, mantNat, F32Bits.expField, F32Bits.mantField]

/-- `+0.0` 的解码值是 `0`。 -/
theorem decode_posZero : decode 0x00000000 = 0 := by
  simp [decode, expNat, mantNat, F32Bits.expField, F32Bits.mantField]

/-- 非有限位模式不在 `checkScale` 值域内，`decode` 的补全值是 `0`（quiet NaN 示例）。 -/
theorem decode_nan : decode 0x7FC00000 = 0 := by
  simp [decode, expNat, F32Bits.expField]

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

/-- 反向：`SafeChecked` 的 `setScale` 只有在 `value` 确有位模式来源时才回到位模式门。

`Rat` 比 f32 宽（`1/3` 没有精确位模式），所以这条必须带 `hb`。 -/
theorem safeChecked_scaleGate
    {n : Net} {k row : Nat} {v : Rat} {x : List Trit}
    (h : SafeChecked (.setScale k row v) n x)
    (hb : ∃ b, v = decode b ∧ F32Bits.checkScale b = true) :
    ∃ b, ScaleGate n k row b := by
  rcases h with ⟨pre, post, L0, hlayers, hlen, hrow, _hpos⟩
  rcases hb with ⟨b, _hv, hscale⟩
  exact ⟨b, pre, post, L0, hlayers, hlen, hrow, hscale⟩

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