/-
trit-formal / WSPGaugeFilterScan.lean

`choices_at_min_layer_key` 在 best/kept 扫描前还有一次首行预筛：只保留首行键
达到最小值的候选。`WSPGaugeScan` 已把不带预筛的扫描接上；本文件把预筛分支
接进同一套编号：

- `firstRowKey` / `firstRowKeys` / `firstRowMinKey` / `firstRowAllowed`：候选
  首行键表、表上最小值，以及“界内且首行键等于最小值”的 allowed 表；
- `firstRowMin_strict_of_not`：若 `i` 的首行键是全体最小、`j` 不是，则
  `i` 的首行键严格小于 `j`；再用 `candidate_first_row_filter` 得整条层键也
  严格更小——被预筛丢掉的候选不可能击败最小元；
- `filteredIndices`：把预筛写成 `List.filter allowed`，再交给 `scanChoices`；
  Rust 把过滤与扫描合在同一遍循环里，成员结果与这个“先过滤再扫描”一致；
- `scanChoices_filtered_kept_iff_fullKeyMin`：若 `allowed` 恰好刻画
  `FirstRowMin`，过滤后扫描的 `kept` 恰是 `FullKeyMin` 集合；
- `firstRowAllowed_iff_firstRowMin`：具体 `firstRowAllowed` 表与
  `FirstRowMin` 等价；
- `scanChoices_with_firstRowPrefilter_kept_iff_fullKeyMin` /
  `exists_scanChoices_with_firstRowPrefilter_best_and_kept_fullKeyMin`：把具体
  allowed 表接到扫描结果，后者不需要预先给出 `best`。

边界：`firstRowAllowed` 的最小值按 `candidateCount` 个候选首行键枚举，不是
Rust `choices_at_min_layer_key` 的 `rows × 2` 行键表压缩；行键表等价由
`WSPGaugeRowTable` 证明，字面的一遍循环跳过由 `WSPGaugeInlineScan` 接上。
`layerKey` 仍不含 `scale` 的 f32 位模式、`bias_f32`、`resid`；`search` 的具体
状态转移与端到端 `canonicalize` refinement 仍未建模。主定理均为
`[propext, Quot.sound]`，无 `Classical.choice`。
-/

import TritFormal.WSPGaugeScan
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeScanFilter

open CanonicalKey
open GaugeCandidate
open GaugeChoice
open GaugeIndex
open GaugePrefilter
open GaugeScan

/-- 候选 `i` 的带符号首行键（整数值）。 -/
def firstRowKey (l : Layer) (i : Nat) : List Int :=
  (candidateFirstRow l i).map Trit.toInt

/-- 扫描前按 `allowed` 过滤候选编号；先把预筛与扫描分开写，成员结果与
    Rust 在同一遍循环里跳过 `allowed = false` 的候选相同。 -/
def filteredIndices (l : Layer) (allowed : Nat → Bool) : List Nat :=
  (List.range (candidateCount l)).filter allowed

theorem mem_filteredIndices {l : Layer} {allowed : Nat → Bool} {i : Nat} :
    i ∈ filteredIndices l allowed ↔
      i < candidateCount l ∧ allowed i = true := by
  rw [filteredIndices, List.mem_filter, List.mem_range]

/-- **首行预筛的严格排除**：若 `i` 的首行键是全体最小，而 `j` 不是，则
    `i` 的首行键严格小于 `j` 的首行键。 -/
theorem firstRowMin_strict_of_not {l : Layer} {i j : Nat}
    (hrows : 0 < l.rows) (hi : i < candidateCount l) (hj : j < candidateCount l)
    (hw : l.w.length = l.rows) (hrow : ∀ row ∈ l.w, row.length = l.cols)
    (hmini : FirstRowMin l i) (hnotj : ¬ FirstRowMin l j) :
    KeyLt (firstRowKey l i) (firstRowKey l j) := by
  have hlen : (firstRowKey l i).length = (firstRowKey l j).length := by
    rw [firstRowKey, firstRowKey, List.length_map, List.length_map,
      candidateFirstRow_length l i hrows (by simpa [candidateCount] using hi) hw hrow,
      candidateFirstRow_length l j hrows (by simpa [candidateCount] using hj) hw hrow]
  rcases KeyLt.trichotomy (b := firstRowKey l j) (a := firstRowKey l i) hlen with
    hlt | heq | hgt
  · exact hlt
  · exfalso
    have heq' : (candidateFirstRow l i).map Trit.toInt =
        (candidateFirstRow l j).map Trit.toInt := by
      simpa [firstRowKey] using heq
    have hfirst_j : FirstRowMin l j := by
      refine ⟨hj, ?_⟩
      intro k hk hklt
      exact hmini.2 k hk (by rw [heq']; exact hklt)
    exact hnotj hfirst_j
  · exfalso
    exact hmini.2 j hj hgt

/-- 过滤后的扫描仍然满足 `WSPGaugeScan.ScanInv`。 -/
theorem scanChoices_filtered_inv (l : Layer) (allowed : Nat → Bool) :
    ScanInv (fun i => layerKey (candidateLayer l i))
      (filteredIndices l allowed) []
      (scanChoices (fun i => layerKey (candidateLayer l i))
        (filteredIndices l allowed) none []).1
      (scanChoices (fun i => layerKey (candidateLayer l i))
        (filteredIndices l allowed) none []).2 := by
  have hnodup : (filteredIndices l allowed).Nodup :=
    List.Sublist.nodup List.filter_sublist (range_nodup_choiceFree (candidateCount l))
  have hinit : ScanInv (fun i => layerKey (candidateLayer l i))
      [] (filteredIndices l allowed) none [] := by
    refine ⟨by simp, hnodup, ?_, ?_⟩
    · intro i hi
      simp
    · exact ⟨rfl, rfl⟩
  have h := scanChoices_inv (fun i => layerKey (candidateLayer l i))
    (filteredIndices l allowed) [] none [] hinit
  simpa using h

/-- 过滤后扫描结束时，`kept` 恰是 allowed 且键等于 `best` 的候选编号。 -/
theorem scanChoices_filtered_kept_iff_key {l : Layer} {allowed : Nat → Bool}
    {b : List Int}
    (hbest : (scanChoices (fun i => layerKey (candidateLayer l i))
      (filteredIndices l allowed) none []).1 = some b) :
    ∀ i, i ∈ (scanChoices (fun i => layerKey (candidateLayer l i))
      (filteredIndices l allowed) none []).2 ↔
      i < candidateCount l ∧ allowed i = true ∧
        layerKey (candidateLayer l i) = b := by
  intro i
  have h := scanChoices_filtered_inv l allowed
  rw [hbest] at h
  rcases h with ⟨_, _, _, hkept, _, _⟩
  rw [hkept]
  rw [mem_filteredIndices]
  constructor
  · rintro ⟨⟨hi, hallow⟩, hkey⟩
    exact ⟨hi, hallow, hkey⟩
  · rintro ⟨hi, hallow, hkey⟩
    exact ⟨⟨hi, hallow⟩, hkey⟩

/-- **预筛后的 kept 精确性**：若 `allowed` 恰好刻画 `FirstRowMin`，则过滤后
    扫描得到的 `kept` 恰是 `FullKeyMin` 集合。 -/
theorem scanChoices_filtered_kept_iff_fullKeyMin {l : Layer}
    {allowed : Nat → Bool} {b : List Int}
    (hallowed : ∀ i, allowed i = true ↔ FirstRowMin l i)
    (hbest : (scanChoices (fun i => layerKey (candidateLayer l i))
      (filteredIndices l allowed) none []).1 = some b)
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ i, i ∈ (scanChoices (fun i => layerKey (candidateLayer l i))
      (filteredIndices l allowed) none []).2 ↔ FullKeyMin l i := by
  intro i
  constructor
  · intro hi
    rcases (scanChoices_filtered_kept_iff_key hbest i).mp hi with
      ⟨hcount, hallow_i, hkey⟩
    have hfirst_i : FirstRowMin l i := (hallowed i).mp hallow_i
    refine ⟨hcount, ?_⟩
    intro j hj hlt
    by_cases hallow_j : allowed j = true
    · have hj_mem : j ∈ filteredIndices l allowed :=
        mem_filteredIndices.mpr ⟨hj, hallow_j⟩
      have h := scanChoices_filtered_inv l allowed
      rw [hbest] at h
      rcases h with ⟨_, _, _, _, _, hlow⟩
      exact hlow j hj_mem (by simpa [hkey] using hlt)
    · have hnot_first_j : ¬ FirstRowMin l j := by
        intro hfj
        have htrue : allowed j = true := (hallowed j).mpr hfj
        simp [hallow_j] at htrue
      have hfirst_lt : KeyLt (firstRowKey l i) (firstRowKey l j) :=
        firstRowMin_strict_of_not hrows hcount hj hw hrow hfirst_i hnot_first_j
      have hkey_lt : KeyLt (layerKey (candidateLayer l i))
          (layerKey (candidateLayer l j)) :=
        candidate_first_row_filter hrows
          (by simpa [candidateCount] using hcount)
          (by simpa [candidateCount] using hj) hw hrow hfirst_lt
      exact KeyLt.asymm hkey_lt hlt
  · intro hfull
    rcases hfull with ⟨hcount, hmin⟩
    have hfirst_i : FirstRowMin l i :=
      fullKeyMin_implies_firstRowMin hrows hw hrow ⟨hcount, hmin⟩
    have hallow_i : allowed i = true := (hallowed i).mpr hfirst_i
    have hi_mem : i ∈ filteredIndices l allowed :=
      mem_filteredIndices.mpr ⟨hcount, hallow_i⟩
    have h := scanChoices_filtered_inv l allowed
    rw [hbest] at h
    rcases h with ⟨_, _, _, _, hex, hlow⟩
    have hnot_i_b : ¬ KeyLt (layerKey (candidateLayer l i)) b :=
      hlow i hi_mem
    rcases hex with ⟨j, hj_mem, hkeyj⟩
    have hj_count : j < candidateCount l := (mem_filteredIndices.mp hj_mem).1
    have hnot_j_i : ¬ KeyLt (layerKey (candidateLayer l j))
        (layerKey (candidateLayer l i)) := hmin j hj_count
    have hnot_b_i : ¬ KeyLt b (layerKey (candidateLayer l i)) := by
      simpa [hkeyj] using hnot_j_i
    have hi_keys : layerKey (candidateLayer l i) ∈ candidateKeys l :=
      List.mem_map.mpr ⟨i, List.mem_range.mpr hcount, rfl⟩
    have hb_keys : b ∈ candidateKeys l := by
      rw [← hkeyj]
      exact List.mem_map.mpr ⟨j, List.mem_range.mpr hj_count, rfl⟩
    have hlen : (layerKey (candidateLayer l i)).length = b.length := by
      rw [candidateKeys_equal_length l hw hb hrow _ hi_keys,
        candidateKeys_equal_length l hw hb hrow b hb_keys]
    rcases KeyLt.trichotomy (b := b) (a := layerKey (candidateLayer l i)) hlen with
      hlt | heq | hgt
    · exact absurd hlt hnot_i_b
    · exact (scanChoices_filtered_kept_iff_key hbest i).mpr
        ⟨hcount, hallow_i, heq⟩
    · exact absurd hgt hnot_b_i

/-- **预筛后扫描的存在版**：只要 `allowed` 刻画 `FirstRowMin`，过滤表就非空，
    扫描一定算出 `best`，且 `kept` 恰是 `FullKeyMin`。 -/
theorem exists_scanChoices_filtered_best_and_kept_fullKeyMin {l : Layer}
    {allowed : Nat → Bool}
    (hallowed : ∀ i, allowed i = true ↔ FirstRowMin l i)
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∃ b, (scanChoices (fun i => layerKey (candidateLayer l i))
        (filteredIndices l allowed) none []).1 = some b ∧
      ∀ i, i ∈ (scanChoices (fun i => layerKey (candidateLayer l i))
        (filteredIndices l allowed) none []).2 ↔ FullKeyMin l i := by
  obtain ⟨i, hi_first⟩ := exists_firstRowMin l hrows hw hb hrow
  have hi_allowed : allowed i = true := (hallowed i).mpr hi_first
  have hi_mem : i ∈ filteredIndices l allowed := by
    rw [mem_filteredIndices]
    exact ⟨hi_first.1, hi_allowed⟩
  have hne : filteredIndices l allowed ≠ [] := by
    intro hnil
    have : i ∈ ([] : List Nat) := hnil ▸ hi_mem
    simp at this
  obtain ⟨b, hbest⟩ :=
    scanChoices_fst_some_of_ne_nil
      (fun i => layerKey (candidateLayer l i)) hne
  exact ⟨b, hbest,
    scanChoices_filtered_kept_iff_fullKeyMin hallowed hbest hrows hw hb hrow⟩

/-- 所有候选的首行键表。 -/
def firstRowKeys (l : Layer) : List (List Int) :=
  (List.range (candidateCount l)).map (firstRowKey l)

/-- 首行键表的最小值，对应 Rust `choices_at_min_layer_key` 的 `best_row`。 -/
def firstRowMinKey (l : Layer) : Option (List Int) :=
  keyMin? (firstRowKeys l)

/-- 首行预筛：编号在界内，且其首行键等于首行键表的最小值。 -/
def firstRowAllowed (l : Layer) (i : Nat) : Bool :=
  if i < candidateCount l then
    match firstRowMinKey l with
    | none => false
    | some m => decide (firstRowKey l i = m)
  else false

theorem firstRowKeys_ne_nil (l : Layer) : firstRowKeys l ≠ [] := by
  have hrange_ne : List.range (candidateCount l) ≠ [] := by
    cases h : candidateCount l with
    | zero => exact absurd h (Nat.ne_of_gt (candidateCount_pos l))
    | succ n => simp [List.range_succ]
  intro h
  have hmap : firstRowKeys l = [] := h
  rw [firstRowKeys, List.map_eq_nil_iff] at hmap
  exact hrange_ne hmap

theorem firstRowMinKey_exists (l : Layer) :
    ∃ m, firstRowMinKey l = some m := by
  exact keyMin?_some_of_ne_nil (firstRowKeys_ne_nil l)

/-- 候选首行键的长度等于列数。 -/
theorem firstRowKey_length (l : Layer) (i : Nat)
    (hrows : 0 < l.rows) (hi : i < candidateCount l)
    (hw : l.w.length = l.rows) (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    (firstRowKey l i).length = l.cols := by
  unfold firstRowKey
  rw [List.length_map]
  exact candidateFirstRow_length l i hrows
    (by simpa [candidateCount] using hi) hw hrow

/-- **具体 `allowed` 表与 `FirstRowMin` 等价**：首行键等于首行键表最小值的
    界内候选，恰好是带符号首行键不被任何候选严格击败的候选。 -/
theorem firstRowAllowed_iff_firstRowMin {l : Layer} {i : Nat}
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    firstRowAllowed l i = true ↔ FirstRowMin l i := by
  obtain ⟨m, hm⟩ := firstRowMinKey_exists l
  have hm_mem : m ∈ firstRowKeys l := keyMin?_mem hm
  have hm_lb : IsLayerLowerBound (firstRowKeys l) m := keyMin?_isLowerBound hm
  constructor
  · intro hallow
    by_cases hi : i < candidateCount l
    · simp only [firstRowAllowed, hi, ite_true, hm] at hallow
      have hkey : firstRowKey l i = m := of_decide_eq_true hallow
      refine ⟨hi, ?_⟩
      intro j hj hlt
      have hmem : firstRowKey l j ∈ firstRowKeys l :=
        List.mem_map.mpr ⟨j, List.mem_range.mpr hj, rfl⟩
      have hnot := hm_lb _ hmem
      have hkey_raw : (candidateFirstRow l i).map Trit.toInt = m := by
        simpa [firstRowKey] using hkey
      rw [hkey_raw] at hlt
      exact hnot (by simpa [firstRowKey] using hlt)
    · simp [firstRowAllowed, hi] at hallow
  · intro hfirst
    rcases hfirst with ⟨hi, hmin⟩
    have hmem : firstRowKey l i ∈ firstRowKeys l :=
      List.mem_map.mpr ⟨i, List.mem_range.mpr hi, rfl⟩
    have hnot_i_m : ¬ KeyLt (firstRowKey l i) m := hm_lb _ hmem
    rcases List.mem_map.mp hm_mem with ⟨k, hk_range, hkeyk⟩
    have hk : k < candidateCount l := List.mem_range.mp hk_range
    have hnot_m_i : ¬ KeyLt m (firstRowKey l i) := by
      rw [← hkeyk]
      exact hmin k hk
    have hlen : (firstRowKey l i).length = m.length := by
      rw [firstRowKey_length l i hrows hi hw hrow,
        ← hkeyk, firstRowKey_length l k hrows hk hw hrow]
    have heq : firstRowKey l i = m := by
      rcases KeyLt.trichotomy (b := m) (a := firstRowKey l i) hlen with
        hlt | heq | hgt
      · exact absurd hlt hnot_i_m
      · exact heq
      · exact absurd hgt hnot_m_i
    simp only [firstRowAllowed, hi, ite_true, hm]
    exact decide_eq_true heq

/-- **`choices_at_min_layer_key` 的预筛 kept 精确性（具体 allowed 表）**：
    用 `firstRowAllowed` 过滤后扫描，`kept` 恰是 `FullKeyMin` 集合。 -/
theorem scanChoices_with_firstRowPrefilter_kept_iff_fullKeyMin {l : Layer}
    {b : List Int}
    (hbest : (scanChoices (fun i => layerKey (candidateLayer l i))
      (filteredIndices l (firstRowAllowed l)) none []).1 = some b)
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ i, i ∈ (scanChoices (fun i => layerKey (candidateLayer l i))
      (filteredIndices l (firstRowAllowed l)) none []).2 ↔ FullKeyMin l i :=
  scanChoices_filtered_kept_iff_fullKeyMin
    (fun i => firstRowAllowed_iff_firstRowMin (l := l) (i := i) hrows hw hrow)
    hbest hrows hw hb hrow

/-- **具体预筛扫描的存在版**：不需要预先给出 `best`。 -/
theorem exists_scanChoices_with_firstRowPrefilter_best_and_kept_fullKeyMin
    {l : Layer} (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∃ b, (scanChoices (fun i => layerKey (candidateLayer l i))
        (filteredIndices l (firstRowAllowed l)) none []).1 = some b ∧
      ∀ i, i ∈ (scanChoices (fun i => layerKey (candidateLayer l i))
        (filteredIndices l (firstRowAllowed l)) none []).2 ↔ FullKeyMin l i :=
  exists_scanChoices_filtered_best_and_kept_fullKeyMin
    (fun i => firstRowAllowed_iff_firstRowMin (l := l) (i := i) hrows hw hrow)
    hrows hw hb hrow

end GaugeScanFilter
end WSP
end TritFormal

-- @proof-triple positive: scanChoices_filtered_kept_iff_key
-- @proof-triple negative: firstRowMin_strict_of_not
-- @proof-triple hardened: scanChoices_filtered_kept_iff_fullKeyMin
