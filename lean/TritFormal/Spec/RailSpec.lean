/-
trit-formal / Spec/RailSpec.lean

**规格隔离层**：这里只放 `crates/trit-ops/src/pack.rs` 中 `Rail` 位平面
构造/校验（`Rail::from_planes`）的纯定义与契约，不放任何 `theorem`、`lemma`、
`axiom`、`partial` 或证明脚本。
`RailRefines.lean` 负责证明模型实现满足这里的 `RailFromPlanesRefines`。

规格口径：
- 字数与 Rust 一致：`len.div_ceil(64).max(1)`（至少一个字，空行也占一个字）；
- `pos` / `neg` 长度必须相等且等于分配字数；
- 任意字的 `pos &&& neg = 0`（双导轨不重叠）；
- `len % 64 != 0` 时最后一个字的 `len % 64` 以上尾位必须为零（尾位干净）。
-/
import TritFormal.TriPlaneWord

namespace TritFormal
namespace RailSpec

open TriPlane

/-- `ceil(len / 64)`，对应 Rust `len.div_ceil(64)`。 -/
def wordCount (len : Nat) : Nat := (len + 63) / 64

/-- Rust `Rail::from_trits` / `from_planes` 分配的字数：至少 1 个字。 -/
def allocWords (len : Nat) : Nat := max 1 (wordCount len)

/-- 按字下标读取位平面，越界读出 `0#64`（对应模型中的防越界默认值）。 -/
def wordAt (planes : List Word64) (i : Nat) : Word64 :=
  planes.getD i 0#64

/-- 尾位掩码：`len = 0` 时空 Rail 仍占一个字，整个字都必须干净；`len` 为正
且恰好整字时没有尾位，掩码为 0；其余情况只覆盖 `len % 64` 以上的尾位。 -/
def tailMask (len : Nat) : Word64 :=
  if len = 0 then WordBits.allOnes
  else if len % 64 = 0 then 0#64
  else WordBits.allOnes <<< (len % 64)

/-- 双导轨逐字不重叠：`p &&& n = 0`。 -/
def noOverlap (pos neg : List Word64) : Prop :=
  ∀ w, w < pos.length → (wordAt pos w &&& wordAt neg w) = 0#64

/-- 尾字在 `tailMask len` 覆盖的位上必须清零：`len = 0` 检查整个字；
`len % 64 = 0` 且 `len > 0` 时掩码为 0，自然成立。 -/
def tailClean (pos neg : List Word64) (len : Nat) : Prop :=
  ((wordAt pos (pos.length - 1) ||| wordAt neg (pos.length - 1)) &&& tailMask len) = 0#64

/-- `Rail::from_planes` 的隔离契约：长度、字数、不重叠与尾位四项校验。 -/
structure RailFromPlanesRefines (pos neg : List Word64) (len : Nat) : Prop where
  words_len : pos.length = neg.length
  words_alloc : pos.length = allocWords len
  non_overlap : noOverlap pos neg
  tail_clean : tailClean pos neg len

end RailSpec
end TritFormal
