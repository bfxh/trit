/-
trit-formal / BenchRefines.lean

**`trit-ops::bench` 的隔离 refinement 证明**
（对应 `crates/trit-ops/src/bench.rs` 的 `to_f16`、`pack_q4` nibble 结构、
`ternary_weights` 状态转移、`run_all` / `measure_rounds` 的 7 内核轮转）。

证明口径：
- `f16Bits` 与 `to_f16` 共用同一组位域判断（`e ≤ 0`、`e ≥ 31`），
  这里证明边界算例与 16 位范围上界；
- `packNibble` 的 nibble 往返与全零块 18 字节结构；
- `ternaryWeightsModel` 的行数/行长保持与固定种子前三个 trit；
- `rotationStep` 在 7 个内核上的完整置换 `[0, 3, 6, 2, 5, 1, 4]`。
-/

import TritFormal.Spec.BenchSpec

namespace TritFormal
namespace BenchRefines

open BenchSpec
open TritSpec

/-! ### `to_f16` 位域 -/

theorem f16Bits_lt (b : F32Bits) : f16Bits b < 65536 := by
  simp only [f16Bits]
  have hmod2 : ((b.toNat / 2147483648) % 2) < 2 := Nat.mod_lt _ (by decide)
  have hmod256 : ((b.toNat / 8388608) % 256) < 256 := Nat.mod_lt _ (by decide)
  have hmod1024 : ((b.toNat / 8192) % 1024) < 1024 := Nat.mod_lt _ (by decide)
  split
  · omega
  · split
    · omega
    · omega

theorem f16BitsSpec_proof : F16BitsSpec := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, f16Bits_lt⟩ <;> decide

/-! ### Q4_0 nibble 与块结构 -/

theorem nibble_roundtrip_lo (q : Nat) (h : q < 16) :
    nibbleLo (packNibble q 0) = q := by
  have hq : q % 16 = q := Nat.mod_eq_of_lt h
  simp [packNibble, nibbleLo, hq]

theorem nibble_roundtrip_hi (q : Nat) (h : q < 16) :
    nibbleHi (packNibble 0 q) = q := by
  have hq : q % 16 = q := Nat.mod_eq_of_lt h
  have hmul : q * 16 / 16 = q := Nat.mul_div_cancel q (by decide : 0 < 16)
  simp [packNibble, nibbleHi, hq, hmul]

theorem packQ4Spec_proof : PackQ4Spec := by
  refine ⟨?_, ?_, nibble_roundtrip_lo, nibble_roundtrip_hi, ?_, ?_, ?_,
    ?_, ?_, ?_, ?_⟩ <;> decide

/-! ### 确定性三值权重 -/

theorem ternaryRowGo_length : ∀ n s, (ternaryRowGo n s).1.length = n := by
  intro n
  induction n with
  | zero =>
      intro s
      rfl
  | succ n ih =>
      intro s
      simp [ternaryRowGo, ih]

theorem ternaryWeightsGo_length :
    ∀ rows cols s, (ternaryWeightsGo rows cols s).length = rows := by
  intro rows
  induction rows with
  | zero =>
      intro cols s
      rfl
  | succ rows ih =>
      intro cols s
      simp [ternaryWeightsGo, ih]

theorem ternaryWeightsGo_row_length :
    ∀ rows cols s, ∀ row ∈ ternaryWeightsGo rows cols s, row.length = cols := by
  intro rows
  induction rows with
  | zero =>
      intro cols s row h
      simp [ternaryWeightsGo] at h
  | succ rows ih =>
      intro cols s row h
      simp [ternaryWeightsGo] at h
      rcases h with rfl | hmem
      · exact ternaryRowGo_length cols s
      · exact ih cols (ternaryRowGo cols s).2 row hmem

theorem ternaryWeightsSpec_proof : TernaryWeightsSpec := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · decide
  · decide
  · intro rows cols seed
    exact ternaryWeightsGo_row_length rows cols (seed ||| 1)
  · intro rows cols seed
    exact ternaryWeightsGo_length rows cols (seed ||| 1)
  · decide
  · decide

/-! ### 轮转与轮数 -/

theorem rotation_range (r : Nat) : rotationStep r < kernelCount :=
  Nat.mod_lt _ (by decide)

theorem rotationSpec_proof : RotationSpec := by
  refine ⟨?_, ?_, rotation_range, ?_, ?_⟩ <;> decide

/-! ### 主 refinement 定理 -/

theorem bench_refines : BenchRefines :=
  ⟨f16BitsSpec_proof, packQ4Spec_proof, ternaryWeightsSpec_proof, rotationSpec_proof⟩

/-! ### 证明三件套锚点 -/

/-- 正例锚点：f16 关键边界、Q4 字节、固定种子三值、轮转首轮起点。 -/
theorem bench_positive :
    f16Bits 0x3F800000 = 0x3C00 ∧
    packNibble 8 8 = 0x88 ∧
    ternaryWeightsModel 1 3 0 = [[.neg, .pos, .neg]] ∧
    rotationStep 2 = 6 := by
  decide

/-- 反例锚点：溢出不能截成有限数、尾部 1 元素不能多算一块、舍入低位必须截断。 -/
theorem bench_negative :
    f16Bits 0x47800000 ≠ 0x7BFF ∧
    q4PackedLen 33 ≠ 36 ∧
    f16Bits 0x3F801FFF ≠ 0x3C01 := by
  decide

-- @proof-triple positive: bench_positive
-- @proof-triple negative: bench_negative
-- @proof-triple hardened: bench_refines

end BenchRefines
end TritFormal