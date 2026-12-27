/-
trit-formal / Spec/RailDotSpec.lean

**规格隔离层**：这里只放 `crates/trit-ops/src/pack.rs` 中 `Rail::dot` /
`Rail::dot_scalar` 的纯定义与契约，不放任何 `theorem`、`lemma`、`axiom`、
`partial` 或证明脚本。
`RailDotRefines.lean` 负责证明按字 `AND + popcount` 的点积模型与逐 trit
标量点积模型一致。

规格口径：
- `dot` 对每个字算 `positive = (ap & bp) | (an & bn)`、
  `negative = (ap & bn) | (an & bp)`，累加 `countOnes positive - countOnes negative`；
- `dot_scalar` 逐下标读取两个 `Rail` 的 trit 并求和 `a_i * b_i`；
- 两个 `Rail` 必须都是合法的双导轨：字数一致、两导轨不重叠、尾位干净。
-/
import TritFormal.Spec.RailSpec
import TritFormal.Spec.RailBitsSpec
import TritFormal.TriPlaneWordCount

namespace TritFormal
namespace RailDotSpec

open TriPlane
open RailSpec
open RailBitsSpec

/-- `dot` 的正贡献字：`(ap & bp) | (an & bn)`。 -/
def positiveWord (ap an bp bn : Word64) : Word64 :=
  (ap &&& bp) ||| (an &&& bn)

/-- `dot` 的负贡献字：`(ap & bn) | (an & bp)`。 -/
def negativeWord (ap an bp bn : Word64) : Word64 :=
  (ap &&& bn) ||| (an &&& bp)

/-- 单字点积贡献：正贡献的 popcount 减负贡献的 popcount。 -/
def wordScore (ap an bp bn : Word64) : Int :=
  (WordBits.countOnes (positiveWord ap an bp bn) : Int) -
    (WordBits.countOnes (negativeWord ap an bp bn) : Int)

/-- `Rail::dot` 的模型：按两个 `Rail` 的最短字数逐字累加。 -/
def dotWords (posA negA posB negB : List Word64) : Int :=
  let n := min (min posA.length negA.length) (min posB.length negB.length)
  ((List.range n).map fun w =>
    wordScore (wordAt posA w) (wordAt negA w)
      (wordAt posB w) (wordAt negB w)).sum

/-- `Rail::dot_scalar` 的模型：逐 trit 读取后求 `a_i * b_i` 之和。 -/
def dotScalar (posA negA posB negB : List Word64) (len : Nat) : Int :=
  ((List.range len).map fun i =>
    readAt posA negA i * readAt posB negB i).sum

/-- `Rail::dot` / `Rail::dot_scalar` 的隔离契约：在合法双导轨上两种点积相等。 -/
structure RailDotRefines (posA negA posB negB : List Word64) (len : Nat) : Prop where
  dot_eq : dotWords posA negA posB negB = dotScalar posA negA posB negB len

end RailDotSpec
end TritFormal