/-
trit-formal / MaskLutRefines.lean

**`trit-ops::simd::MASK_LUT` 构造的隔离 refinement**：把 Rust
`const fn build_mask_lut() -> [[i32; 8]; 256]` 的两层填表循环建模成
`fillRow` / `fillTable`，逐项证明 256 × 8 表满足 `MaskLutSpec.MaskLutRefines`。

Rust 原始循环：
- 外层 `b = 0..255`；内层 `k = 0..7`；
- `table[b][k] = if (b >> k) & 1 == 1 { -1 } else { 0 }`。

`maskLutModel` 是 `fillTable 256` 的 256×8 函数模型；`maskLut_refines`
证明每一项都与 `lutEntry` 对齐且表外为零。`row_dot_mask` 自己按
`(p >> (k * 8)) & 0xFF` 取行号，索引永远落在 `b < 256`，本层不涉及
AVX2 浮点累加顺序或寄存器语义。
-/
import TritFormal.Spec.MaskLutSpec
import Init.Omega

namespace TritFormal
namespace MaskLutRefines

open MaskLutSpec

/-- 逐步填第 `b` 行前 `n` 个 lane：先清零，再按 `k = 0..n-1` 写入 `lutEntry`。 -/
def fillRow (b : Nat) : Nat → (Nat → Int)
  | 0 => fun _ => 0
  | k + 1 =>
      fun j => if j = k then lutEntry b k else fillRow b k j

/-- 逐步填前 `n` 行：第 `b` 行填满 8 个 lane，其余行沿用之前结果。 -/
def fillTable : Nat → (Nat → Nat → Int)
  | 0 => fun _ _ => 0
  | b + 1 =>
      fun b' k =>
        if b' = b then fillRow b 8 k else fillTable b b' k

/-- Rust `build_mask_lut` 的 256×8 函数模型。 -/
def maskLutModel : Nat → Nat → Int := fillTable 256

/-- 填完 `n` 个 lane 后，第 `j` 列等于 `lutEntry b j`（`j < n`），否则为 0。 -/
theorem fillRow_apply (b n j : Nat) :
    fillRow b n j = if j < n then lutEntry b j else 0 := by
  induction n generalizing j with
  | zero => simp [fillRow]
  | succ n ih =>
      unfold fillRow
      by_cases hjn : j = n
      · subst j
        simp
      · simp only [hjn, ite_false]
        rw [ih j]
        by_cases hj : j < n
        · have hlt : j < n + 1 := by omega
          simp [hj, hlt]
        · have hlt : ¬ j < n + 1 := by omega
          simp [hj, hlt]

/-- 填完前 `n` 行后，只在 `b < n` 且 `k < 8` 的行列取 `lutEntry`，其余为 0。 -/
theorem fillTable_apply (n b k : Nat) :
    fillTable n b k = if b < n then (if k < 8 then lutEntry b k else 0) else 0 := by
  induction n generalizing b k with
  | zero => simp [fillTable]
  | succ n ih =>
      unfold fillTable
      by_cases hbn : b = n
      · subst b
        simp [fillRow_apply]
      · simp only [hbn, ite_false]
        rw [ih b k]
        by_cases hb : b < n
        · have hlt : b < n + 1 := by omega
          simp [hb, hlt]
        · have hlt : ¬ b < n + 1 := by omega
          simp [hb, hlt]

theorem maskLut_in_range (b k : Nat) (hb : b < 256) (hk : k < 8) :
    maskLutModel b k = lutEntry b k := by
  rw [maskLutModel, fillTable_apply]
  simp [hb, hk]

theorem maskLut_out_range_b (b k : Nat) (hb : 256 ≤ b) :
    maskLutModel b k = 0 := by
  rw [maskLutModel, fillTable_apply]
  have : ¬ b < 256 := by omega
  simp [this]

theorem maskLut_out_range_k (b k : Nat) (hk : 8 ≤ k) :
    maskLutModel b k = 0 := by
  rw [maskLutModel, fillTable_apply]
  by_cases hb : b < 256
  · have hk' : ¬ k < 8 := by omega
    simp [hb, hk']
  · simp [hb]

/-- **主定理**：`build_mask_lut` 的 256×8 表满足逐项 `MaskLutRefines`。 -/
theorem maskLut_refines : MaskLutRefines maskLutModel where
  in_range := maskLut_in_range
  out_range_b := maskLut_out_range_b
  out_range_k := maskLut_out_range_k

/-- 正例锚点：最低位为 1 的字节在 lane 0 写入 `-1`，lane 1 保持 `0`。 -/
theorem maskLut_low_bit_is_neg :
    maskLutModel 1 0 = -1 ∧ maskLutModel 1 1 = 0 := by
  rw [maskLut_in_range 1 0 (by decide) (by decide),
      maskLut_in_range 1 1 (by decide) (by decide)]
  decide

/-- 反例锚点：表项依赖位序，不能把全部 8 个 lane 当成同一个符号。 -/
theorem maskLut_bit_order_matters :
    maskLutModel 1 0 ≠ maskLutModel 1 1 := by
  rw [maskLut_in_range 1 0 (by decide) (by decide),
      maskLut_in_range 1 1 (by decide) (by decide)]
  decide

end MaskLutRefines
end TritFormal

-- @proof-triple positive: maskLut_low_bit_is_neg
-- @proof-triple negative: maskLut_bit_order_matters
-- @proof-triple hardened: maskLut_refines
