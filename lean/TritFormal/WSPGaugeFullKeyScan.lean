/-
trit-formal / WSPGaugeFullKeyScan.lean

`WSPGaugeFullKey` 只证明完整层键的字典序可分解，`WSPGaugeInlineScan` 只证明三值
前缀上的 `kept` 精确性。本文件把两者接起来：当同一层的全部候选共享同一个 f32
尾部时，完整层键的 argmin 与三值前缀的 argmin 是同一个集合，于是 Rust
`normalize` 之后的普通网（scale 全 1.0、`bias_f32` 为空、`resid` 假）可以在
完整键语义下复用 `choices_at_min_layer_key` 的前缀 `kept` 结果。

- `FullKeyMinWithTail`：完整键 `fullLayerKey (candidateLayer l i) (tailOf i)` 不被
  任何同层候选严格击败；
- `candidateLayer_key_length_eq`：同层任意两个候选的三值前缀层键等长；
- `fullKeyMinWithTail_iff_fullKeyMin`：尾部逐位相同时，完整键 argmin ⇔ 前缀 argmin；
- `choicesAtMinLayerKey_kept_iff_fullKeyMinWithTail`：`kept` 在完整键语义下仍精确；
- 存在版不需要预先给出 `best`。

边界：这里要求 `tailOf` 对同层所有候选逐位相同；非归一化网里 `scales` 会随行置换
移动，尾部不再恒定，必须直接用 `WSPGaugeFullKey.fullLayerKey_lt_iff` 的完整分解，
本文件不覆盖那一种情形。主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。
-/

import TritFormal.WSPGaugeFullKey
import TritFormal.WSPGaugeInlineScan
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeFullKeyScan

open CanonicalKey
open GaugeCandidate
open GaugeChoice
open GaugeFullKey
open GaugeInline
open GaugePrefilter
open GaugeRowTable

/-- 完整层键意义下的层内最小元：`i` 不被任何同层候选的完整键严格击败。 -/
def FullKeyMinWithTail (l : Layer) (tailOf : Nat → LayerKeyTail) (i : Nat) : Prop :=
  i < candidateCount l ∧
    ∀ j, j < candidateCount l →
      ¬ KeyLt (fullLayerKey (candidateLayer l j) (tailOf j))
        (fullLayerKey (candidateLayer l i) (tailOf i))

/-- 同层任意两个候选的三值前缀层键等长。 -/
theorem candidateLayer_key_length_eq {l : Layer} {i j : Nat}
    (hi : i < candidateCount l) (hj : j < candidateCount l)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    (layerKey (candidateLayer l i)).length =
      (layerKey (candidateLayer l j)).length := by
  have hiShape := candidateLayer_keyShape l i hi hw hb hrow
  have hjShape := candidateLayer_keyShape l j hj hw hb hrow
  exact (layerKey_length_eq hiShape).symm.trans (layerKey_length_eq hjShape)

/-- **尾部恒定时完整键 argmin = 前缀 argmin**：同层所有候选共享同一个 f32 尾部，
    完整键的严格序完全退化到三值前缀。 -/
theorem fullKeyMinWithTail_iff_fullKeyMin {l : Layer}
    {tailOf : Nat → LayerKeyTail}
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols)
    (htail : ∀ i j, (tailOf i).toKey = (tailOf j).toKey)
    (i : Nat) :
    FullKeyMinWithTail l tailOf i ↔ FullKeyMin l i := by
  constructor
  · intro h
    refine ⟨h.1, ?_⟩
    intro j hj hlt
    have hlen := candidateLayer_key_length_eq (l := l) hj h.1 hw hb hrow
    have ht := htail j i
    have hfull : KeyLt (fullLayerKey (candidateLayer l j) (tailOf j))
        (fullLayerKey (candidateLayer l i) (tailOf i)) :=
      (fullLayerKey_lt_iff_of_tail_eq hlen ht).mpr hlt
    exact h.2 j hj hfull
  · intro h
    refine ⟨h.1, ?_⟩
    intro j hj hfull
    have hlen := candidateLayer_key_length_eq (l := l) hj h.1 hw hb hrow
    have ht := htail j i
    exact h.2 j hj ((fullLayerKey_lt_iff_of_tail_eq hlen ht).mp hfull)

/-- **尾部恒定时 `kept` 的完整键精确性**：`choicesAtMinLayerKey` 返回的编号恰是
    完整层键的层内最小元集合。 -/
theorem choicesAtMinLayerKey_kept_iff_fullKeyMinWithTail {l : Layer}
    {b : List Int} {tailOf : Nat → LayerKeyTail}
    (hbest : (scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
      (rowAllowed l) (List.range (candidateCount l)) none []).1 = some b)
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols)
    (htail : ∀ i j, (tailOf i).toKey = (tailOf j).toKey) :
    ∀ i, i ∈ (choicesAtMinLayerKey l).1 ↔ FullKeyMinWithTail l tailOf i := by
  intro i
  rw [choicesAtMinLayerKey_kept_iff_fullKeyMin hbest hrows hw hb hrow i]
  exact (fullKeyMinWithTail_iff_fullKeyMin hw hb hrow htail i).symm

/-- 存在版：不需要预先给出 `best`。 -/
theorem exists_choicesAtMinLayerKey_best_and_kept_fullKeyMinWithTail
    {l : Layer} {tailOf : Nat → LayerKeyTail}
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols)
    (htail : ∀ i j, (tailOf i).toKey = (tailOf j).toKey) :
    ∃ b, (scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
        (rowAllowed l) (List.range (candidateCount l)) none []).1 = some b ∧
      ∀ i, i ∈ (choicesAtMinLayerKey l).1 ↔ FullKeyMinWithTail l tailOf i := by
  obtain ⟨b, hbest, hkept⟩ :=
    exists_scanChoicesAllowed_with_rowPrefilter_best_and_kept_fullKeyMin
      hrows hw hb hrow
  refine ⟨b, hbest, ?_⟩
  intro i
  rw [choicesAtMinLayerKey_kept_iff_fullKeyMin hbest hrows hw hb hrow i]
  exact (fullKeyMinWithTail_iff_fullKeyMin hw hb hrow htail i).symm

end GaugeFullKeyScan
end WSP
end TritFormal

-- @proof-triple positive: candidateLayer_key_length_eq
-- @proof-triple negative: exists_choicesAtMinLayerKey_best_and_kept_fullKeyMinWithTail
-- @proof-triple hardened: fullKeyMinWithTail_iff_fullKeyMin
