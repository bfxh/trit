/-
trit-formal / WSPGaugePrefilter.lean

`gauge::canonicalize` 的 `choices_at_min_layer_key` 先按首行键预筛，再在剩余候选里
取整条层键的最小值。本文件把这两步的**集合语义**抬成定理：

- `FullKeyMin l i`：候选 `i` 的整条层键不被任何候选严格击败；
- `FirstRowMin l i`：候选 `i` 的带符号首行键不被任何候选严格击败；
- `fullKeyMin_implies_firstRowMin`：整条层键的最小元一定通过首行预筛——首行键更大
  的候选整条层键也更大（`candidate_first_row_filter`），所以预筛不会丢掉任何
  全键最小元；
- `keptByLayerFilter_iff_fullKeyMin`：把“首行预筛通过”与“整键最小”合起来，恰好
  就是全键最小元集合——过滤器既不丢最小元，也不把非最小元留下。

边界：这里证的是过滤器的谓词语义，不是 Rust `choices_at_min_layer_key` 的逐行
实现；`WSPGaugeChoice` 另行覆盖计算出的最小键与 `kept` 集合，`WSPGaugeScan`
覆盖不带预筛的 best/kept 一遍循环，`WSPGaugeFilterScan` 再把预筛分支接进扫描
（候选首行键表版本；Rust 的 `rows × 2` 行键表压缩尚未证明等价）。`layerKey`
仍不含 `scale` 的 f32 位模式、`bias_f32`、`resid`。
-/

import TritFormal.WSPGaugeCandidate
import TritFormal.WSPCanonicalKey
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugePrefilter

open CanonicalKey
open GaugeCandidate
open GaugeIndex

/-- 单层候选总数 `rows! · 2^rows`。 -/
def candidateCount (l : Layer) : Nat :=
  fact l.rows * 2 ^ l.rows

/-- 候选 `i` 的整条层键是本层候选的最小元：不被任何候选严格击败。 -/
def FullKeyMin (l : Layer) (i : Nat) : Prop :=
  i < candidateCount l ∧
    ∀ j, j < candidateCount l →
      ¬ KeyLt (layerKey (candidateLayer l j)) (layerKey (candidateLayer l i))

/-- 候选 `i` 的带符号首行键是本层候选的最小元。 -/
def FirstRowMin (l : Layer) (i : Nat) : Prop :=
  i < candidateCount l ∧
    ∀ j, j < candidateCount l →
      ¬ KeyLt ((candidateFirstRow l j).map Trit.toInt)
        ((candidateFirstRow l i).map Trit.toInt)

/-- **首行预筛不丢全键最小元**：若候选 `i` 的整条层键不被任何候选严格击败，
    那么它的带符号首行键也不被任何候选严格击败。 -/
theorem fullKeyMin_implies_firstRowMin {l : Layer} {i : Nat}
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols)
    (h : FullKeyMin l i) : FirstRowMin l i := by
  rcases h with ⟨hi, hmin⟩
  refine ⟨hi, ?_⟩
  intro j hj hlt
  exact hmin j hj
    (candidate_first_row_filter hrows hj hi hw hrow hlt)

/-- 两段过滤的精确集合：通过首行预筛且整键最小的候选，恰好是全键最小元。 -/
theorem keptByLayerFilter_iff_fullKeyMin {l : Layer} {i : Nat}
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    (FirstRowMin l i ∧ FullKeyMin l i) ↔ FullKeyMin l i := by
  constructor
  · intro h
    exact h.2
  · intro h
    exact ⟨fullKeyMin_implies_firstRowMin hrows hw hrow h, h⟩

/-- 候选层键表：按候选编号顺序列出每层的整条层键。 -/
def candidateKeys (l : Layer) : List (List Int) :=
  (List.range (candidateCount l)).map (fun i => layerKey (candidateLayer l i))

theorem candidateKeys_length (l : Layer) :
    (candidateKeys l).length = candidateCount l := by
  simp [candidateKeys]

/-- 候选总数为正时，候选层键表非空。 -/
theorem candidateKeys_ne_nil {l : Layer} (h : 0 < candidateCount l) :
    candidateKeys l ≠ [] := by
  intro hnil
  have hlen : (candidateKeys l).length = 0 := by simp [hnil]
  rw [candidateKeys_length] at hlen
  omega

/-- 所有候选层键与本层代表等长（`candidateLayer_keyShape` 的实例）。 -/
theorem candidateKeys_equal_length (l : Layer)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ k ∈ candidateKeys l, k.length = (layerKey l).length := by
  intro k hk
  rcases List.mem_map.mp hk with ⟨i, hi, rfl⟩
  exact (layerKey_length_eq
    (candidateLayer_keyShape l i (List.mem_range.mp hi) hw hb hrow)).symm

/-- **过滤不会剪空**：任意层上一定存在一个全键最小元候选。 -/
theorem exists_fullKeyMin (l : Layer)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∃ i, FullKeyMin l i := by
  have hcount : 0 < candidateCount l := by
    unfold candidateCount
    exact Nat.mul_pos (fact_pos l.rows) (Nat.two_pow_pos l.rows)
  have hne : candidateKeys l ≠ [] := candidateKeys_ne_nil hcount
  have hlen : ∀ k ∈ candidateKeys l, ∀ k' ∈ candidateKeys l, k.length = k'.length := by
    intro k hk k' hk'
    rw [candidateKeys_equal_length l hw hb hrow k hk,
      candidateKeys_equal_length l hw hb hrow k' hk']
  obtain ⟨m, hm, hmin⟩ := exists_argmin (candidateKeys l) hne hlen
  rcases List.mem_map.mp hm with ⟨i, hi, hkey⟩
  refine ⟨i, List.mem_range.mp hi, ?_⟩
  intro j hj
  have hmem : layerKey (candidateLayer l j) ∈ candidateKeys l :=
    List.mem_map.mpr ⟨j, List.mem_range.mpr hj, rfl⟩
  have hnot : ¬ KeyLt (layerKey (candidateLayer l j)) m := hmin _ hmem
  rw [← hkey] at hnot
  exact hnot

/-- 首行预筛也不会剪空：存在一个首行键最小元候选。 -/
theorem exists_firstRowMin (l : Layer) (hrows : 0 < l.rows)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∃ i, FirstRowMin l i := by
  obtain ⟨i, hi⟩ := exists_fullKeyMin l hw hb hrow
  exact ⟨i, fullKeyMin_implies_firstRowMin hrows hw hrow hi⟩

end GaugePrefilter
end WSP
end TritFormal

-- @proof-triple positive: candidateKeys_equal_length
-- @proof-triple negative: candidateKeys_ne_nil
-- @proof-triple hardened: keptByLayerFilter_iff_fullKeyMin
