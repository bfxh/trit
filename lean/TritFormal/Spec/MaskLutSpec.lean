/-
trit-formal / Spec/MaskLutSpec.lean

**规格隔离层**：这里只放 `crates/trit-ops/src/simd.rs` 的
`build_mask_lut` / `MASK_LUT` 的纯定义与契约，不放任何 `theorem`、`lemma`、
`axiom`、`partial` 或证明脚本。
`MaskLutRefines.lean` 负责证明模型实现满足这里的 `MaskLutRefines`。

规格口径：
- 表是 256 行 × 8 列；第 `b` 行第 `k` 列对应 `(b >> k) & 1 == 1`，命中为
  `-1`，否则为 `0`；
- `MaskLutRefines` 要求 8 位字节下标（`b < 256`）与 8 个 lane（`k < 8`）内
  逐项等于 `lutEntry`，表外行列保持为 `0`（Rust 侧索引前 `& 0xFF` 保证
  `b < 256`，这里把边界也写进契约，防止越界查表被静默当成命中）。
-/
namespace TritFormal
namespace MaskLutSpec

/-- 字节 `b` 的第 `k` 位（`0 ≤ k < 8`）：等价于 Rust 的 `(b >> k) & 1 == 1`。 -/
def bitAt (b k : Nat) : Bool :=
  (b / 2 ^ k) % 2 == 1

/-- `MASK_LUT[b][k]` 的逐项数学值：位为 1 时写 `-1`，否则写 `0`。 -/
def lutEntry (b k : Nat) : Int :=
  if bitAt b k then -1 else 0

/-- 8 位字节掩码 × 8 lane 查表的隔离契约。 -/
structure MaskLutRefines (lut : Nat → Nat → Int) : Prop where
  /-- `b < 256` 且 `k < 8` 时，表项等于第 `k` 位命中的 `-1` / `0`。 -/
  in_range : ∀ b k, b < 256 → k < 8 → lut b k = lutEntry b k
  /-- 行号越过 256 时表项保持清零。 -/
  out_range_b : ∀ b k, 256 ≤ b → lut b k = 0
  /-- lane 号越过 8 时表项保持清零。 -/
  out_range_k : ∀ b k, 8 ≤ k → lut b k = 0

end MaskLutSpec
end TritFormal
