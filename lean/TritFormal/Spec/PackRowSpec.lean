/-
trit-formal / Spec/PackRowSpec.lean

**规格隔离层**：这里只放 `trit-ops::pack::pack_row`（把一行平衡三值
打包成 `pos` / `neg` 双导轨位平面）的纯定义与契约，不放任何
`theorem`、`lemma`、`axiom`、`partial` 或证明脚本。
`PackRowRefines.lean` 负责证明模型实现满足这里的 `PackRowRefines`。

规格口径：
- `packRow` 镜像 Rust 循环：第 `i` 个 trit 为 `+1` 时在 `pos[i/64]` 的
  `i % 64` 位为 1，为 `-1` 时在 `neg` 同位为 1，`0` 与其他值不置位；
- `PackRowRefines` 要求在 `trits.length ≤ bpr * 64` 时：超出 `bpr` 的字保持
  清零；每个 trit 下标所在的位恰好按 `±1` 置位；任何被置 1 的位都来自
  对应下标的 `±1` 项（不允许出现额外位或错位）。
-/
import TritFormal.TriPlaneWord

namespace TritFormal
namespace PackRowSpec

open TriPlane

/-- 写第 `w` 个字，其余字保持不变。 -/
def setWord (planes : Nat → Word64) (w : Nat) (v : Word64) : Nat → Word64 :=
  fun j => if j = w then v else planes j

/-- 全零位平面。 -/
def zeroPlane : Nat → Word64 := fun _ => 0#64

/-- `pack_row` 的函数式模型：按 trit 下标递增处理，只做 `|||` 置位。 -/
def packRowAux (trits : List Int) (i : Nat)
    (pos neg : Nat → Word64) : (Nat → Word64) × (Nat → Word64) :=
  match trits with
  | [] => (pos, neg)
  | t :: rest =>
      let w := i / 64
      let pos' :=
        if t = 1 then setWord pos w (pos w ||| WordBits.withBit i) else pos
      let neg' :=
        if t = -1 then setWord neg w (neg w ||| WordBits.withBit i) else neg
      packRowAux rest (i + 1) pos' neg'

/-- 从清零的双导轨出发打包整行 trit。 -/
def packRow (trits : List Int) : (Nat → Word64) × (Nat → Word64) :=
  packRowAux trits 0 zeroPlane zeroPlane

/-- `pack_row` 的隔离契约：双导轨按 trit 下标逐位正确，且没有额外置位。 -/
structure PackRowRefines (trits : List Int) (bpr : Nat)
    (pos neg : Nat → Word64) : Prop where
  /-- 超出 `bpr` 个字的正导轨保持清零。 -/
  pos_zero_beyond : ∀ w, bpr ≤ w → pos w = 0#64
  /-- 超出 `bpr` 个字的负导轨保持清零。 -/
  neg_zero_beyond : ∀ w, bpr ≤ w → neg w = 0#64
  /-- 每个下标 `i` 的正导轨位恰好等于 `trits[i] = 1`。 -/
  pos_set : ∀ i, i < trits.length →
    (pos (i / 64)).getLsbD (i % 64) = decide (trits.getD i 0 = 1)
  /-- 每个下标 `i` 的负导轨位恰好等于 `trits[i] = -1`。 -/
  neg_set : ∀ i, i < trits.length →
    (neg (i / 64)).getLsbD (i % 64) = decide (trits.getD i 0 = -1)
  /-- 正导轨任何置 1 的位都来自某个 `+1` trit 的下标。 -/
  pos_closed : ∀ w j, j < 64 → (pos w).getLsbD j = true →
    ∃ k, k < trits.length ∧ k / 64 = w ∧ k % 64 = j ∧ trits.getD k 0 = 1
  /-- 负导轨任何置 1 的位都来自某个 `-1` trit 的下标。 -/
  neg_closed : ∀ w j, j < 64 → (neg w).getLsbD j = true →
    ∃ k, k < trits.length ∧ k / 64 = w ∧ k % 64 = j ∧ trits.getD k 0 = -1

end PackRowSpec
end TritFormal