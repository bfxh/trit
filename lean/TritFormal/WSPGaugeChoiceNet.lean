/-
trit-formal / WSPGaugeChoiceNet.lean

`WSPGaugeChoice` 中依赖 `Layer`/`WSPGaugePrefilter` 的候选最小层键收集与剪枝证明。
-/
import TritFormal.WSPGaugeChoice
import TritFormal.WSPGaugePrefilter

namespace TritFormal
namespace WSP
namespace GaugeChoice

open CanonicalKey
open GaugeCandidate
open GaugeIndex
open GaugePrefilter

/-- 候选层键表上的最小值，对应 Rust `min_layer_key` 的返回值。 -/
def candidateMinKey (l : Layer) : Option (List Int) :=
  keyMin? (candidateKeys l)

/-- 算出的最小值属于候选键表。 -/
theorem candidateMinKey_mem {l : Layer} {m : List Int}
    (h : candidateMinKey l = some m) : m ∈ candidateKeys l :=
  keyMin?_mem h

/-- **`min_layer_key` 是层内下界**：没有候选层键严格小于算出的最小值。 -/
theorem candidateMinKey_isLayerLowerBound {l : Layer} {m : List Int}
    (h : candidateMinKey l = some m) :
    IsLayerLowerBound (candidateKeys l) m :=
  keyMin?_isLowerBound h

/-- 候选键表非空时 `min_layer_key` 一定返回某个键。 -/
theorem candidateMinKey_exists (l : Layer) :
    ∃ m, candidateMinKey l = some m := by
  have hcount : 0 < candidateCount l := by
    unfold candidateCount
    exact Nat.mul_pos (fact_pos l.rows) (Nat.two_pow_pos l.rows)
  exact keyMin?_some_of_ne_nil (candidateKeys_ne_nil hcount)

/-- 计算出的最小值确实是一个候选键，并且是层内下界。 -/
theorem exists_candidateMinKey_lowerBound (l : Layer) :
    ∃ m, candidateMinKey l = some m ∧ IsLayerLowerBound (candidateKeys l) m := by
  obtain ⟨m, hm⟩ := candidateMinKey_exists l
  exact ⟨m, hm, candidateMinKey_isLayerLowerBound hm⟩

/-- **`min_layer_key` 剪枝**：若当前最优层键 `best` 严格小于算出的下界 `m`，
    则本层任何候选拼接任意后缀都不可能追上 `best`。 -/
theorem candidateMinKey_prunes {l : Layer} {m : List Int}
    (hm : candidateMinKey l = some m)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols)
    {best pre bestSuffix candSuffix : List Int}
    (hbestlen : best.length = m.length)
    (hlt : KeyLt best m) :
    ∀ k ∈ candidateKeys l,
      KeyLt (pre ++ best ++ bestSuffix) (pre ++ k ++ candSuffix) := by
  have hm_len : m.length = (layerKey l).length :=
    candidateKeys_equal_length l hw hb hrow m (candidateMinKey_mem hm)
  intro k hk
  exact layer_lower_bound_excludes_full_key (S := candidateKeys l) (lb := m)
    (best := best) (pre := pre)
    (candidateMinKey_isLayerLowerBound hm) (by
      intro k hk
      rw [candidateKeys_equal_length l hw hb hrow k hk, ← hm_len]) hbestlen hlt
    k hk bestSuffix candSuffix

/-! ## 3. `choices_at_min_layer_key` 的 `kept` 结果 -/

/-- 按“层键等于算出的最小值”收集候选编号，保持编号升序。 -/
def keptByMinKey (l : Layer) (m : List Int) : List Nat :=
  (List.range (candidateCount l)).filter
    (fun i => decide (layerKey (candidateLayer l i) = m))

/-- `keptByMinKey` 的成员刻画。 -/
theorem mem_keptByMinKey {l : Layer} {m : List Int} {i : Nat} :
    i ∈ keptByMinKey l m ↔
      i < candidateCount l ∧ layerKey (candidateLayer l i) = m := by
  rw [keptByMinKey, List.mem_filter, List.mem_range]
  constructor
  · rintro ⟨hi, hdec⟩
    exact ⟨hi, of_decide_eq_true hdec⟩
  · rintro ⟨hi, heq⟩
    exact ⟨hi, decide_eq_true heq⟩

/-- `kept` 的编号保持严格升序，和 Rust 的 `Vec<usize>` 展开顺序一致。 -/
theorem keptByMinKey_pairwise_lt (l : Layer) (m : List Int) :
    List.Pairwise (fun a b => a < b) (keptByMinKey l m) := by
  unfold keptByMinKey
  exact List.Pairwise.filter _ List.pairwise_lt_range

/-- `kept` 是候选编号区间 `0..candidateCount l` 的子序列。 -/
theorem keptByMinKey_sublist_range (l : Layer) (m : List Int) :
    (keptByMinKey l m).Sublist (List.range (candidateCount l)) := by
  unfold keptByMinKey
  exact List.filter_sublist

/-- **`kept` 恰好是全键最小元集合**：按算出的最小值收集的候选编号，正是
    `FullKeyMin` 定义的那些编号。 -/
theorem keptByMinKey_iff_fullKeyMin {l : Layer} {m : List Int}
    (hm : candidateMinKey l = some m)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ i, i ∈ keptByMinKey l m ↔ FullKeyMin l i := by
  intro i
  constructor
  · intro hi
    rcases mem_keptByMinKey.mp hi with ⟨hcount, hkey⟩
    refine ⟨hcount, ?_⟩
    intro j hj hlt
    have hmem : layerKey (candidateLayer l j) ∈ candidateKeys l :=
      List.mem_map.mpr ⟨j, List.mem_range.mpr hj, rfl⟩
    have hnot := candidateMinKey_isLayerLowerBound hm _ hmem
    rw [← hkey] at hnot
    exact hnot hlt
  · intro hfull
    rcases hfull with ⟨hcount, hmin⟩
    have hi_mem : layerKey (candidateLayer l i) ∈ candidateKeys l :=
      List.mem_map.mpr ⟨i, List.mem_range.mpr hcount, rfl⟩
    have hm_mem : m ∈ candidateKeys l := candidateMinKey_mem hm
    rcases List.mem_map.mp hm_mem with ⟨j, hj, hkeyj⟩
    have hnot_mi : ¬ KeyLt m (layerKey (candidateLayer l i)) := by
      rw [← hkeyj]
      exact hmin j (List.mem_range.mp hj)
    have hnot_im : ¬ KeyLt (layerKey (candidateLayer l i)) m :=
      candidateMinKey_isLayerLowerBound hm _ hi_mem
    have hlen : m.length = (layerKey (candidateLayer l i)).length := by
      rw [candidateKeys_equal_length l hw hb hrow m hm_mem,
        candidateKeys_equal_length l hw hb hrow _ hi_mem]
    rcases KeyLt.trichotomy (b := layerKey (candidateLayer l i)) (a := m) hlen with
      hlt | heq | hgt
    · exact absurd hlt hnot_mi
    · exact mem_keptByMinKey.mpr ⟨hcount, heq.symm⟩
    · exact absurd hgt hnot_im

/-- `kept` 里的候选全部通过首行预筛。 -/
theorem keptByMinKey_subset_firstRowMin {l : Layer} {m : List Int} {i : Nat}
    (hm : candidateMinKey l = some m)
    (hrows : 0 < l.rows)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols)
    (hi : i ∈ keptByMinKey l m) : FirstRowMin l i := by
  have hfull : FullKeyMin l i :=
    (keptByMinKey_iff_fullKeyMin hm hw hb hrow i).mp hi
  exact fullKeyMin_implies_firstRowMin hrows hw hrow hfull

end GaugeChoice
end WSP
end TritFormal

-- @proof-triple positive: candidateMinKey_prunes
-- @proof-triple negative: exists_candidateMinKey_lowerBound
-- @proof-triple hardened: keptByMinKey_iff_fullKeyMin
