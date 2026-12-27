/-
trit-formal / Spec/RailBitsSpec.lean

**规格隔离层**：这里只放 `crates/trit-ops/src/pack.rs` 中 `Rail` 的双向导轨
编解码（`Rail::from_trits` / `Rail::to_trits`）的纯定义与契约，不放任何
`theorem`、`lemma`、`axiom`、`partial` 或证明脚本。
`RailBitsRefines.lean` 负责证明模型实现满足这里的 `RailFromTritsRefines` 与
`RailToTritsRefines`。

规格口径：
- `from_trits` 先用 `len.div_ceil(64).max(1)` 分配双导轨，再调用 `pack_row`；
- 第 `i` 个 trit 为 `+1` 时只在 `pos[i/64]` 的 `i%64` 位为 1，`-1` 时只在
  `neg` 同位为 1，`0` 不置位；
- `to_trits` 按位读出 `(pos_bit, neg_bit)`：`(true, false) -> +1`、
  `(false, true) -> -1`，其余组合为 `0`；
- 合法 trit（`-1` / `0` / `1`）经 `from_trits` 后必须由 `to_trits` 原样还原。
-/
import TritFormal.Spec.RailSpec
import TritFormal.Spec.PackRowSpec

namespace TritFormal
namespace RailBitsSpec

open TriPlane
open RailSpec

/-- 合法 trit 取值：`-1`、`0`、`1`。 -/
def validTrit (t : Int) : Prop := t = -1 ∨ t = 0 ∨ t = 1

/-- 整个列表只含合法 trit。 -/
def validTrits (trits : List Int) : Prop := ∀ t ∈ trits, validTrit t

/-- `Rail::from_trits` 的正导轨字列表：按 `allocWords` 取 `packRow` 的每个字。 -/
def fromTritsPos (trits : List Int) : List Word64 :=
  (List.range (allocWords trits.length)).map fun w => (PackRowSpec.packRow trits).1 w

/-- `Rail::from_trits` 的负导轨字列表。 -/
def fromTritsNeg (trits : List Int) : List Word64 :=
  (List.range (allocWords trits.length)).map fun w => (PackRowSpec.packRow trits).2 w

/-- 按 `(pos_bit, neg_bit)` 取标量 trit：`(true, false) -> +1`、`(false, true) -> -1`，其余为 `0`。 -/
def valAt (p n : Bool) : Int :=
  if p && !n then 1 else if !p && n then -1 else 0

/-- 读取 `Rail::to_trits` 在下标 `i` 处的 trit。 -/
def readAt (pos neg : List Word64) (i : Nat) : Int :=
  valAt ((wordAt pos (i / 64)).getLsbD (i % 64))
    ((wordAt neg (i / 64)).getLsbD (i % 64))

/-- `Rail::to_trits` 的模型输出：逐下标读取并截断到 `len`。 -/
def toTritsModel (pos neg : List Word64) (len : Nat) : List Int :=
  (List.range len).map fun i => readAt pos neg i

/-- `Rail::from_trits` 的隔离契约：字列表相等、字数正确、逐 trit 落位正确，
以及合法 trit 的往返还原。 -/
structure RailFromTritsRefines (trits : List Int) (pos neg : List Word64) : Prop where
  pos_eq : pos = fromTritsPos trits
  neg_eq : neg = fromTritsNeg trits
  pos_len : pos.length = allocWords trits.length
  neg_len : neg.length = allocWords trits.length
  pos_bit : ∀ i, i < trits.length →
    (wordAt pos (i / 64)).getLsbD (i % 64) = decide (trits.getD i 0 = 1)
  neg_bit : ∀ i, i < trits.length →
    (wordAt neg (i / 64)).getLsbD (i % 64) = decide (trits.getD i 0 = -1)
  roundtrip : validTrits trits → toTritsModel pos neg trits.length = trits

/-- `Rail::to_trits` 的隔离契约：输出就是逐下标读取模型，且长度等于 `len`。 -/
structure RailToTritsRefines (pos neg : List Word64) (len : Nat)
    (out : List Int) : Prop where
  out_eq : out = toTritsModel pos neg len
  out_len : out.length = len

end RailBitsSpec
end TritFormal