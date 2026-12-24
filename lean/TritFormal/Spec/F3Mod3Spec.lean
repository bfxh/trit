/-
trit-formal / Spec/F3Mod3Spec.lean

**规格隔离层**：`crates/trit-core/src/f3.rs` 中 `TriVec::sum_mod3` /
`TriVec::dot_mod3` 的纯契约，不放任何 `theorem`、`lemma`、`axiom`、`partial`
或证明脚本。`F3Mod3Refines.lean` 负责证明按字 `popcount + mod 3` 的实现与
逐 trit 标量 GF(3) 运算一致。

规格口径（与 Rust 模块文档一致）：
- 三值在 GF(3) 的数字约定为 `False = 0`、`True = 1`、`Unknown = 2`；
- 双位平面中 `ones` 是 digit-1 平面，`unknowns` 是 digit-2 平面，
  逐 bit 的数字权重是 `one + 2 * two`（非法 `(1,1)` 也自然按 `3 ≡ 0 (mod 3)` 处理）；
- `sum_mod3` 实现为 `(count_ones(ones) % 3 + 2 * count_ones(unknowns) % 3) % 3`；
- `dot_mod3` 逐字计算 `(x1 & w1) | (x2 & w2)` 与 `(x1 & w2) | (x2 & w1)` 的
  popcount，再按 `(same % 3 + 2 * (diff % 3)) % 3` 合成；
- `unknowns` 平面缺失时按全零平面处理，`wordAt` 对越界字读出 `0#64`；
- 输出映射 `residueToTernary` 与 Rust 私有函数 `residue_to_ternary` 一致：
  `0 -> False`、`1 -> True`、`2 -> Unknown`。
-/
import TritFormal.Spec.RailSpec
import TritFormal.TriPlaneWordCount

namespace TritFormal
namespace F3Mod3Spec

open TriPlane

/-- 按 `(word, bit)` 坐标读取位平面；越界字按零字处理。 -/
def bitAt (ws : List Word64) (i : Nat) : Bool :=
  (RailSpec.wordAt ws (i / 64)).getLsbD (i % 64)

/-- 单个 bit 的 GF(3) 数字权重：`one + 2 * two`（合法双位平面取值在 `{0,1,2}`）。 -/
def bitWeight (one two : Bool) : Nat :=
  (if one then 1 else 0) + 2 * (if two then 1 else 0)

/-- 单个 bit 的 GF(3) 数字（模 3 归约）。 -/
def digitMod3 (one two : Bool) : Nat :=
  bitWeight one two % 3

/-- 模 3 余数到 `Ternary` 的映射，对应 Rust `residue_to_ternary`。 -/
def residueToTernary (residue : Nat) : Ternary :=
  match residue % 3 with
  | 0 => .False
  | 1 => .True
  | _ => .Unknown

/-- 逐字 popcount 求和，对应 Rust `BitPlane::count_ones` 的迭代累加。 -/
def sumCountOnes (ws : List Word64) : Nat :=
  ((List.range ws.length).map fun w => WordBits.countOnes (RailSpec.wordAt ws w)).sum

/-- `sum_mod3` 的字级模型：`(ones 的 popcount + 2 * unknowns 的 popcount) % 3`。 -/
def sumMod3Words (ones twos : List Word64) : Nat :=
  (sumCountOnes ones % 3 + 2 * (sumCountOnes twos % 3)) % 3

/-- 单个字内逐 bit 的 GF(3) 数字值之和。 -/
def wordSumScalar (one two : Word64) : Nat :=
  ((List.range 64).map fun j =>
    bitWeight (one.getLsbD j) (two.getLsbD j)).sum

/-- `sum_mod3` 的逐 bit 标量模型（覆盖两平面中较长者的全部字）。 -/
def sumMod3Scalar (ones twos : List Word64) : Nat :=
  let n := max ones.length twos.length
  (((List.range n).map fun w =>
    wordSumScalar (RailSpec.wordAt ones w) (RailSpec.wordAt twos w)).sum) % 3

/-- `sum_mod3` 最终返回的三值。 -/
def ternarySumMod3 (ones twos : List Word64) : Ternary :=
  residueToTernary (sumMod3Words ones twos)

/-- `dot_mod3` 的 digit-1 乘积平面：`(x1 & w1) | (x2 & w2)`。 -/
def productOneWord (x1 x2 w1 w2 : Word64) : Word64 :=
  (x1 &&& w1) ||| (x2 &&& w2)

/-- `dot_mod3` 的 digit-2 乘积平面：`(x1 & w2) | (x2 & w1)`。 -/
def productTwoWord (x1 x2 w1 w2 : Word64) : Word64 :=
  (x1 &&& w2) ||| (x2 &&& w1)

/-- `dot_mod3` 的字级模型：`(same % 3 + 2 * (diff % 3)) % 3`。 -/
def dotMod3Words (x1 x2 w1 w2 : List Word64) : Nat :=
  let n := x1.length
  let same := ((List.range n).map fun w =>
    WordBits.countOnes (productOneWord
      (RailSpec.wordAt x1 w) (RailSpec.wordAt x2 w)
      (RailSpec.wordAt w1 w) (RailSpec.wordAt w2 w))).sum
  let diff := ((List.range n).map fun w =>
    WordBits.countOnes (productTwoWord
      (RailSpec.wordAt x1 w) (RailSpec.wordAt x2 w)
      (RailSpec.wordAt w1 w) (RailSpec.wordAt w2 w))).sum
  (same % 3 + 2 * (diff % 3)) % 3

/-- 单个字内逐 bit 的 GF(3) 乘积之和（`digit(x) * digit(w)`）。 -/
def wordDotScalar (x1 x2 w1 w2 : Word64) : Nat :=
  ((List.range 64).map fun j =>
    digitMod3 (x1.getLsbD j) (x2.getLsbD j) *
      digitMod3 (w1.getLsbD j) (w2.getLsbD j)).sum

/-- `dot_mod3` 的逐 bit 标量模型，按 `x` 的 `ones` 字数展开。 -/
def dotMod3Scalar (x1 x2 w1 w2 : List Word64) (n : Nat) : Nat :=
  (((List.range n).map fun w =>
    wordDotScalar (RailSpec.wordAt x1 w) (RailSpec.wordAt x2 w)
      (RailSpec.wordAt w1 w) (RailSpec.wordAt w2 w)).sum) % 3

/-- `dot_mod3` 最终返回的三值。 -/
def ternaryDotMod3 (x1 x2 w1 w2 : List Word64) : Ternary :=
  residueToTernary (dotMod3Words x1 x2 w1 w2)

/-- `TriVec::sum_mod3` 的隔离契约。 -/
structure F3SumRefines (ones twos : List Word64) : Prop where
  residue_eq : sumMod3Words ones twos = sumMod3Scalar ones twos
  output_eq : ternarySumMod3 ones twos =
    residueToTernary (sumMod3Scalar ones twos)

/-- `TriVec::dot_mod3` 的隔离契约；`x1.length` 是 Rust 循环的字数。 -/
structure F3DotRefines (x1 x2 w1 w2 : List Word64) : Prop where
  residue_eq : dotMod3Words x1 x2 w1 w2 =
    dotMod3Scalar x1 x2 w1 w2 x1.length
  output_eq : ternaryDotMod3 x1 x2 w1 w2 =
    residueToTernary (dotMod3Scalar x1 x2 w1 w2 x1.length)

end F3Mod3Spec
end TritFormal