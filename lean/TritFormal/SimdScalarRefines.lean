/-
trit-formal / SimdScalarRefines.lean

**`trit-ops::simd::{act, scalar}` 的隔离 refinement 证明**
（对应 `crates/trit-ops/src/simd/act.rs` 与 `simd/scalar.rs`）。

证明口径：
- `act.rs`：`checkActModel` 的长度对齐优先与首个非有限下标由递归扫描证明；
  `quantizeActQ8Model` 的 `qLen / dLen` 及 `qLen = dLen * 32` 由长度取模
  与 `Nat.mod_add_div` 推出；
- `scalar.rs`：f16 位域分类用具体边界位模式闭合；掩码点积的空列表行为、
  单块 3-bit 算例、zip 点积单元素、Q4 nibble 偏移与块级乘积模型均与 Rust
  锚点逐项对拍；f16 浮点解码数值与 f32 舍入不在定理内。
-/

import TritFormal.Spec.SimdScalarSpec

namespace TritFormal
namespace SimdScalarRefines

open QuantScaleSpec (F32Bits isFiniteb firstNonFiniteGo)
open SimdScalarSpec

/-! ### act.rs -/

theorem simd_scan_none_iff (values : List F32Bits) (start : Nat) :
    firstNonFiniteGo start values = none ↔
      ∀ b ∈ values, isFiniteb b = true := by
  induction values generalizing start with
  | nil => simp [firstNonFiniteGo]
  | cons x xs ih =>
      rw [firstNonFiniteGo]
      cases hx : isFiniteb x with
      | true => simp [hx, ih]
      | false => simp [hx]

theorem simd_scan_some_props :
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

theorem checkActModel_ok_iff (values : List F32Bits) :
    checkActModel values = .ok ↔
      values.length % 32 = 0 ∧ ∀ b ∈ values, isFiniteb b = true := by
  unfold checkActModel
  by_cases ha : values.length % 32 = 0
  · simp only [ha, if_true]
    cases hscan : firstNonFiniteGo 0 values with
    | none =>
        have hall := (simd_scan_none_iff values 0).mp hscan
        simpa using hall
    | some p =>
        rcases p with ⟨i, b⟩
        have hp := simd_scan_some_props values 0 i b hscan
        have hnot : ¬ (∀ x ∈ values, isFiniteb x = true) := by
          intro hall
          have hb := hall b hp.2
          rw [hp.1] at hb
          cases hb
        simp [hnot]
  · have hna : values.length % 32 ≠ 0 := ha
    simp [hna]

theorem act_not_aligned_first (values : List F32Bits)
    (h : values.length % 32 ≠ 0) :
    quantizeActQ8Model values = .notAligned values.length := by
  simp [quantizeActQ8Model, checkActModel, h]

theorem act_nonfinite_first (values : List F32Bits) (i : Nat) (b : F32Bits)
    (haligned : values.length % 32 = 0)
    (hscan : firstNonFiniteGo 0 values = some (i, b)) :
    quantizeActQ8Model values = .nonFinite i b := by
  simp [quantizeActQ8Model, checkActModel, haligned, hscan]

theorem act_output_lengths (values : List F32Bits) (out : ActQ8Shape)
    (h : quantizeActQ8Model values = .ok out) :
    out.qLen = values.length ∧ out.dLen = values.length / 32 := by
  unfold quantizeActQ8Model at h
  cases hc : checkActModel values with
  | notAligned l => simp [hc] at h
  | nonFinite i b => simp [hc] at h
  | ok =>
      simp [hc] at h
      subst h
      simp

theorem act_block_cover (values : List F32Bits) (out : ActQ8Shape)
    (h : quantizeActQ8Model values = .ok out) :
    out.qLen = out.dLen * 32 := by
  unfold quantizeActQ8Model at h
  cases hc : checkActModel values with
  | notAligned l => simp [hc] at h
  | nonFinite i b => simp [hc] at h
  | ok =>
      simp [hc] at h
      subst h
      have hok := (checkActModel_ok_iff values).mp hc
      have hmod : values.length % 32 = 0 := hok.1
      have hdiv := Nat.mod_add_div values.length 32
      simp
      omega

theorem simd_act_refines : ActQuantRefines := by
  refine ⟨act_not_aligned_first, checkActModel_ok_iff, act_nonfinite_first,
    act_output_lengths, act_block_cover⟩

/-! ### scalar.rs -/

theorem f16_zero_kind : f16Kind 0x0000 = .subnormalOrZero := by decide
theorem f16_neg_zero_kind : f16Kind 0x8000 = .subnormalOrZero := by decide
theorem f16_one_kind : f16Kind 0x3C00 = .normal := by decide
theorem f16_inf_kind : f16Kind 0x7C00 = .inf := by decide
theorem f16_neg_inf_kind : f16Kind 0xFC00 = .inf := by decide
theorem f16_nan_kind : f16Kind 0x7E00 = .nan := by decide
theorem f16_sign : f16Negative 0x8000 = true ∧ f16Negative 0x3C00 = false := by
  decide

theorem mask_empty (neg : List UInt64) (x : List Int) :
    rowDotMaskGo [] neg x = 0 := by
  simp [rowDotMaskGo]

theorem mask_empty_neg (pos : List UInt64) (x : List Int) :
    rowDotMaskGo pos [] x = 0 := by
  cases pos <;> simp [rowDotMaskGo]

theorem mask2_eq (pa na pb nb : List UInt64) (x : List Int) :
    rowDotMask2Model pa na pb nb x =
      (rowDotMaskModel pa na x, rowDotMaskModel pb nb x) := by
  rfl

theorem mask_block_example :
    rowDotMaskGo [0b101] [0b010] (List.replicate 64 1) = 1 := by
  decide

theorem zip_empty_left (x : List Int) : rowDotZip [] x = 0 := by
  simp [rowDotZip]

theorem zip_empty_right (w : List Int) : rowDotZip w [] = 0 := by
  cases w <;> simp [rowDotZip]

theorem zip_singleton : rowDotZip [3] [4] = 12 := by decide

theorem q4_empty_bytes (q : List Int) : q4BlockDot [] q = 0 := by
  simp [q4BlockDot, q4BlockDotGo]

theorem q4_empty_q (b : List Nat) : q4BlockDot b [] = 0 := by
  simp [q4BlockDot]
  cases b <;> simp [q4BlockDotGo]

theorem q4_nibble_lo : loNib 0x88 = 0 ∧ hiNib 0x88 = 0 := by decide

theorem q4_nibble_hi : loNib 0x00 = -8 ∧ hiNib 0x00 = -8 := by decide

theorem q4_model_empty : rowDotQ4Model [] [] [] = 0 := by
  simp [rowDotQ4Model, sumBlockTriples]

theorem q4_model_example : rowDotQ4Model [2] [5] [3] = 30 := by decide

theorem f16_refines : F16Refines := by
  refine ⟨f16_zero_kind, f16_neg_zero_kind, f16_one_kind, f16_inf_kind,
    f16_neg_inf_kind, f16_nan_kind, f16_sign⟩

theorem mask_dot_refines : MaskDotRefines := by
  refine ⟨mask_empty, mask_empty_neg, mask2_eq, mask_block_example,
    zip_empty_left, zip_empty_right, zip_singleton⟩

theorem q4_refines : Q4Refines := by
  refine ⟨q4_empty_bytes, q4_empty_q, q4_nibble_lo, q4_nibble_hi,
    q4_model_empty, q4_model_example⟩

theorem simd_scalar_inner_refines : SimdScalarRefines :=
  ⟨f16_refines, mask_dot_refines, q4_refines⟩

/-- 顶层组合 refinement：act 与 scalar 两条契约同时成立。 -/
theorem simd_scalar_checked_refines :
    ActQuantRefines ∧ SimdScalarRefines :=
  ⟨simd_act_refines, simd_scalar_inner_refines⟩

/-! ### 证明三件套锚点 -/

/-- 正例锚点：32 个有限输入通过校验并给出 `(32, 1)`；空掩码为 0；
单块 3-bit 双导轨算例为 1；Q4 nibble 偏移正确。 -/
theorem simd_scalar_positive :
    quantizeActQ8Model (List.replicate 32 0x3F800000) = .ok ⟨32, 1⟩ ∧
    rowDotMaskGo [] [] [] = 0 ∧
    rowDotMaskGo [0b101] [0b010] (List.replicate 64 1) = 1 ∧
    loNib 0x88 = 0 ∧ hiNib 0x88 = 0 := by
  decide

/-- 反例锚点：未对齐输入不能被接受；NaN 输入不能通过；单块不能误加为 3；
`0x00` 字节不能解码成偏移 0。 -/
theorem simd_scalar_negative :
    quantizeActQ8Model [0x3F800000] ≠ .ok ⟨1, 0⟩ ∧
    quantizeActQ8Model (List.replicate 32 0x7FC00000) ≠ .ok ⟨32, 1⟩ ∧
    rowDotMaskGo [0b101] [0b010] (List.replicate 64 1) ≠ 3 ∧
    loNib 0x00 ≠ 0 := by
  decide

-- @proof-triple positive: simd_scalar_positive
-- @proof-triple negative: simd_scalar_negative
-- @proof-triple hardened: simd_scalar_checked_refines

end SimdScalarRefines
end TritFormal