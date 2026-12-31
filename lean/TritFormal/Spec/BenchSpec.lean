/-
trit-formal / Spec/BenchSpec.lean

**规格隔离层**：`crates/trit-ops/src/bench.rs` 的隔离契约。

模型口径：
- `f16Bits` 复刻 `to_f16` 的位域截断：符号位保留，指数按
  `e = ((bits >> 23) & 0xff) - 127 + 15` 重新偏置；`e <= 0` 折叠为带符号零，
  `e >= 31` 折叠为带符号无穷，其余写入 `sign | e << 10 | mant`。
  模型用 `Nat` 位算术表达同样的分支，不建模 IEEE 舍入（Rust 实现本来就是截断）。
- `packNibble` / `nibbleLo` / `nibbleHi` 建模 Q4_0 的 nibble 打包与解包；
  `q4ZeroBlock` 建模全零 32 元素块（scale 0 + 16 个 `0x88`）；块数由
  `q4PackedLen` 给出（`len / 32 * 18`，尾部不足 32 元素被忽略）。
- `xorshift64` 与 `triOfMod3` 逐位复刻 `ternary_weights` 的伪随机状态转移：
  种子先 `seed | 1`，每产出一个 trit 前执行三次 xorshift，再把 `state % 3`
  映射为 `-1 / 0 / +1`。模型不主张统计分布，只固定确定性与长度。
- `kernelCount` / `rotationStep` 建模 `run_all` / `measure_rounds` 的 7 内核
  轮转（起点 `r * 3`）；`rounds` 下限折算为 `clampRounds`。
-/

import Init.Data.UInt.Bitwise
import TritFormal.Spec.TritSpec

namespace TritFormal
namespace BenchSpec

open TritSpec

abbrev F32Bits := UInt32

/-! ## `to_f16` 位转换 -/

/-- f32 位模式转 binary16 位模式（截断尾数、无舍入）。 -/
def f16Bits (b : F32Bits) : Nat :=
  let n := b.toNat
  let sign := (n / 2147483648) % 2 * 32768
  let e := (n / 8388608) % 256
  let mant := (n / 8192) % 1024
  if e ≤ 112 then
    sign
  else if e ≥ 143 then
    sign + 0x7C00
  else
    sign + (e - 112) * 1024 + mant

/-- `to_f16` 的位域契约。 -/
structure F16BitsSpec : Prop where
  zero_bits : f16Bits 0x00000000 = 0x0000
  neg_zero_bits : f16Bits 0x80000000 = 0x8000
  one_bits : f16Bits 0x3F800000 = 0x3C00
  neg_one_bits : f16Bits 0xBF800000 = 0xBC00
  max_f16_bits : f16Bits 0x477FE000 = 0x7BFF
  overflow_inf_bits : f16Bits 0x47800000 = 0x7C00
  neg_overflow_inf_bits : f16Bits 0xC7800000 = 0xFC00
  underflow_flush_zero : f16Bits 0x38000000 = 0x0000
  underflow_mant_flush_zero : f16Bits 0x387FE000 = 0x0000
  min_normal_bits : f16Bits 0x38800000 = 0x0400
  truncates_mantissa : f16Bits 0x3F801FFF = 0x3C00
  range : ∀ b : F32Bits, f16Bits b < 65536

/-! ## Q4_0 打包 -/

/-- 两个 4-bit nibble 合成一个字节（低 nibble 在前）。 -/
def packNibble (q0 q1 : Nat) : Nat := q0 % 16 + (q1 % 16) * 16

/-- 字节低 4 位。 -/
def nibbleLo (b : Nat) : Nat := b % 16

/-- 字节高 4 位。 -/
def nibbleHi (b : Nat) : Nat := (b / 16) % 16

/-- `pack_q4` 输出长度：每 32 元素块 18 字节，尾部不足一块被忽略。 -/
def q4PackedLen (elems : Nat) : Nat := (elems / 32) * 18

/-- 全零 32 元素块的 packed 结果：2 字节零 scale + 16 字节 `0x88`。 -/
def q4ZeroBlock : List Nat := [0, 0] ++ List.replicate 16 (packNibble 8 8)

/-- Q4_0 nibble 与块长度契约。 -/
structure PackQ4Spec : Prop where
  nibble_88 : packNibble 8 8 = 0x88
  nibble_0f : packNibble 0 15 = 0xF0
  nibble_roundtrip_lo : ∀ q, q < 16 → nibbleLo (packNibble q 0) = q
  nibble_roundtrip_hi : ∀ q, q < 16 → nibbleHi (packNibble 0 q) = q
  zero_block_scale : q4ZeroBlock.take 2 = [0, 0]
  zero_block_body : q4ZeroBlock.drop 2 = List.replicate 16 0x88
  zero_block_len : q4ZeroBlock.length = 18
  len_empty : q4PackedLen 0 = 0
  len_below_block : q4PackedLen 31 = 0
  len_one_block : q4PackedLen 32 = 18
  len_odd_tail_ignored : q4PackedLen 33 = 18

/-! ## 确定性三值权重 -/

/-- xorshift64 状态转移（与 `ternary_weights` 的三次移位异或一致）。 -/
def xorshift64 (s : UInt64) : UInt64 :=
  let s1 := s ^^^ (s <<< 13)
  let s2 := s1 ^^^ (s1 >>> 7)
  s2 ^^^ (s2 <<< 17)

/-- `(state % 3) - 1` 到平衡三值的映射。 -/
def triOfMod3 (r : Nat) : Tri :=
  if r = 0 then .neg else if r = 1 then .zero else .pos

/-- 产出 `n` 个 trit 并返回最终状态。 -/
def ternaryRowGo : Nat → UInt64 → List Tri × UInt64
  | 0, s => ([], s)
  | n + 1, s =>
      let s' := xorshift64 s
      let rest := ternaryRowGo n s'
      (triOfMod3 (s' % 3).toNat :: rest.1, rest.2)

/-- 产出 `rows` 行（状态跨行共享）。 -/
def ternaryWeightsGo : Nat → Nat → UInt64 → List (List Tri)
  | 0, _, _ => []
  | r + 1, cols, s =>
      let p := ternaryRowGo cols s
      p.1 :: ternaryWeightsGo r cols p.2

/-- `ternary_weights(rows, cols, seed)` 的模型。 -/
def ternaryWeightsModel (rows cols : Nat) (seed : UInt64) : List (List Tri) :=
  ternaryWeightsGo rows cols (seed ||| 1)

/-- 三值伪随机权重的确定性契约。 -/
structure TernaryWeightsSpec : Prop where
  seed_zero_first_trit : ternaryWeightsModel 1 1 0 = [[.neg]]
  seed_zero_first_row : ternaryWeightsModel 1 3 0 = [[.neg, .pos, .neg]]
  row_length : ∀ rows cols seed,
    ∀ row ∈ ternaryWeightsModel rows cols seed, row.length = cols
  outer_length : ∀ rows cols seed,
    (ternaryWeightsModel rows cols seed).length = rows
  seed_even_forced_odd : ((2 : UInt64) ||| 1) = 3
  seed_odd_stable : ((3 : UInt64) ||| 1) = 3

/-! ## 7 内核轮转与轮数下限 -/

/-- `run_all` 的内核个数。 -/
def kernelCount : Nat := 7

/-- 第 `r` 轮的轮转起点（`r * 3`）。 -/
def rotationStep (r : Nat) : Nat := (r * 3) % kernelCount

/-- `rounds.max(1)` 的模型。 -/
def clampRounds (rounds : Nat) : Nat := max rounds 1

/-- 基准轮转与轮数契约。 -/
structure RotationSpec : Prop where
  kernel_count : kernelCount = 7
  rotation_cycle :
    (List.range 7).map rotationStep = [0, 3, 6, 2, 5, 1, 4]
  rotation_in_range : ∀ r, rotationStep r < kernelCount
  rounds_zero_clamped : clampRounds 0 = 1
  rounds_positive : clampRounds 5 = 5

/-- `bench.rs` 的整体 refinement 契约。 -/
structure BenchRefines : Prop where
  f16 : F16BitsSpec
  pack : PackQ4Spec
  weights : TernaryWeightsSpec
  rotation : RotationSpec

end BenchSpec
end TritFormal