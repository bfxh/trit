/-
trit-formal / WSPGaugeScan.lean

`choices_at_min_layer_key` 在首行预筛之后，对候选编号做一遍从左到右的扫描：
维护当前最小层键 `best_key` 和达到它的编号表 `kept`。`WSPGaugeChoice` 已把
“算出的最小值”和“集合结果”分别证了；本文件把**这个 best/kept 循环**抬成
定理：

- `scanChoices`：按编号升序扫描，读入一个键表，维护 `best` 与 `kept`；
- `ScanInv` / `scanChoices_inv`：循环不变量——`best` 是已处理前缀的最小键，
  `kept` 恰是前缀中达到 `best` 的编号；
- `range_nodup_choiceFree`：`List.range` 的无重复性，choice-free 版本；库里的
  `List.nodup_range` 会带 `Classical.choice`；
- `scanChoices_kept_iff_key`：扫描结束时 `kept` 恰是键等于 `best` 的候选编号；
- `scanChoices_best_eq_candidateMinKey`：扫描得到的 `best` 就是
  `candidateMinKey`，因此与 `min_layer_key` 的返回值一致；
- `scanChoices_kept_iff_fullKeyMin`：`kept` 恰是 `FullKeyMin` 集合；
- `exists_scanChoices_best_and_kept_fullKeyMin`：存在版——不需要预先给出
  `best`，非空候选表一定算出一个，且 `kept` 仍恰是 `FullKeyMin`。

边界：本文件建模的是**不带首行预筛**的扫描；首行预筛分支由
`WSPGaugeFilterScan` 接上，预筛的集合语义另由 `WSPGaugePrefilter` 覆盖。
`layerKey` 仍不含 `scale` 的 f32 位模式、`bias_f32`、`resid`；`search` 的具体
状态转移与预算截断仍未建模。
-/

import TritFormal.WSPGaugeChoice
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeChoiceNet

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeScan

open CanonicalKey
open GaugeCandidate
open GaugeChoice
open GaugeIndex
open GaugePrefilter

/-- 从左到右一遍收集最小层键：`best` 是已处理前缀的最小键，`kept` 是达到
    `best` 的编号。对应 `choices_at_min_layer_key` 的 `best_key` / `kept` 循环。 -/
def scanChoices (keys : Nat → List Int) :
    List Nat → Option (List Int) → List Nat → Option (List Int) × List Nat
  | [], best, kept => (best, kept)
  | i :: rest, none, _ => scanChoices keys rest (some (keys i)) [i]
  | i :: rest, some b, kept =>
      if keyLtBool (keys i) b then
        scanChoices keys rest (some (keys i)) [i]
      else if keys i = b then
        scanChoices keys rest (some b) (kept ++ [i])
      else
        scanChoices keys rest (some b) kept

/-- 扫描状态不变量：`done` 是已处理前缀，`todo` 是剩余后缀；`best` 是
    `done` 中键的最小值，`kept` 恰是 `done` 中达到 `best` 的编号。 -/
def ScanInv (keys : Nat → List Int) (done todo : List Nat)
    (best : Option (List Int)) (kept : List Nat) : Prop :=
  done.Nodup ∧ todo.Nodup ∧ (∀ i ∈ todo, i ∉ done) ∧
    match best with
    | none => done = [] ∧ kept = []
    | some b =>
        (∀ j, j ∈ kept ↔ j ∈ done ∧ keys j = b) ∧
        (∃ j ∈ done, keys j = b) ∧
        (∀ j ∈ done, ¬ KeyLt (keys j) b)

theorem scanChoices_inv (keys : Nat → List Int) :
    ∀ (todo done : List Nat) (best : Option (List Int)) (kept : List Nat),
      ScanInv keys done todo best kept →
      ScanInv keys (done ++ todo) []
        (scanChoices keys todo best kept).1 (scanChoices keys todo best kept).2 := by
  intro todo
  induction todo with
  | nil =>
      intro done best kept h
      simpa [scanChoices] using h
  | cons i rest ih =>
      intro done best kept h
      rcases h with ⟨hdone_nodup, htodo_nodup, hdisj, hstate⟩
      rw [List.nodup_cons] at htodo_nodup
      obtain ⟨hi_not_rest, hrest_nodup⟩ := htodo_nodup
      have hi_not_done : i ∉ done := hdisj i (by simp)
      have hdisj_rest : ∀ j ∈ rest, j ∉ done := by
        intro j hj
        exact hdisj j (by simp [hj])
      have hdone'_nodup : (done ++ [i]).Nodup := by
        rw [List.nodup_append]
        refine ⟨hdone_nodup, by simp, ?_⟩
        intro a ha b hb
        simp only [List.mem_singleton] at hb
        subst b
        exact fun hab => hi_not_done (hab ▸ ha)
      have hdisj' : ∀ j ∈ rest, j ∉ done ++ [i] := by
        intro j hj
        rw [List.mem_append]
        rintro (hjd | hji)
        · exact hdisj_rest j hj hjd
        · simp only [List.mem_singleton] at hji
          subst j
          exact hi_not_rest hj
      cases hbest : best with
      | none =>
          simp only [hbest] at hstate
          rcases hstate with ⟨hdone_eq, hkept_eq⟩
          subst done
          subst kept
          simp only [List.nil_append] at hdone'_nodup hdisj' ⊢
          simp only [scanChoices]
          have hrec := ih [i] (some (keys i)) [i] (by
            refine ⟨by simp, hrest_nodup, ?_, ?_⟩
            · intro j hj hji
              rcases List.mem_singleton.mp hji with rfl
              exact hi_not_rest hj
            · refine ⟨?_, ?_, ?_⟩
              · intro j
                simp only [List.mem_cons, List.not_mem_nil, or_false]
                constructor
                · rintro rfl
                  exact ⟨rfl, rfl⟩
                · rintro ⟨rfl, _⟩
                  rfl
              · exact ⟨i, by simp, rfl⟩
              · intro j hj
                simp only [List.mem_singleton] at hj
                subst j
                intro hlt
                exact KeyLt.asymm hlt hlt)
          simpa using hrec
      | some b =>
          simp only [hbest] at hstate
          rcases hstate with ⟨hkept, hex, hlow⟩
          by_cases hlt : keyLtBool (keys i) b = true
          · have hkeylt : KeyLt (keys i) b := (keyLtBool_eq_true_iff _ _).mp hlt
            have hstep : scanChoices keys (i :: rest) (some b) kept =
                scanChoices keys rest (some (keys i)) [i] := by
              simp [scanChoices, hlt]
            rw [hstep]
            have hrec := ih (done ++ [i]) (some (keys i)) [i] (by
              refine ⟨hdone'_nodup, hrest_nodup, hdisj', ?_⟩
              constructor
              · intro j
                rw [List.mem_singleton]
                constructor
                · rintro rfl
                  exact ⟨by simp, rfl⟩
                · rintro ⟨hj, hjk⟩
                  rw [List.mem_append] at hj
                  rcases hj with hjd | hji
                  · exfalso
                    have hlowj := hlow j hjd
                    exact hlowj (by simpa [hjk] using hkeylt)
                  · simpa using hji
              · constructor
                · exact ⟨i, by simp, rfl⟩
                · intro j hj
                  rw [List.mem_append] at hj
                  rcases hj with hjd | hji
                  · exact fun hltj => hlow j hjd (KeyLt.trans hltj hkeylt)
                  · simp only [List.mem_singleton] at hji
                    subst j
                    exact fun hltj => KeyLt.asymm hltj hltj)
            simpa [List.append_assoc] using hrec
          · by_cases heq : keys i = b
            · have hbb : keyLtBool b b = false := by
                rw [← heq] at hlt ⊢
                cases h : keyLtBool (keys i) (keys i) with
                | false => rfl
                | true => exact absurd h hlt
              have hstep : scanChoices keys (i :: rest) (some b) kept =
                  scanChoices keys rest (some b) (kept ++ [i]) := by
                simp [scanChoices, hbb, heq]
              rw [hstep]
              have hrec := ih (done ++ [i]) (some b) (kept ++ [i]) (by
                refine ⟨hdone'_nodup, hrest_nodup, hdisj', ?_⟩
                constructor
                · intro j
                  rw [List.mem_append, List.mem_singleton]
                  constructor
                  · rintro (hjk | rfl)
                    · exact ⟨by simp [(hkept j).mp hjk |>.1], (hkept j).mp hjk |>.2⟩
                    · exact ⟨by simp, heq⟩
                  · rintro ⟨hj, hkey⟩
                    rw [List.mem_append] at hj
                    rcases hj with hjd | hji
                    · exact Or.inl ((hkept j).mpr ⟨hjd, hkey⟩)
                    · exact Or.inr (by simpa using hji)
                · constructor
                  · rcases hex with ⟨j, hjd, hjk⟩
                    exact ⟨j, by simp [hjd], hjk⟩
                  · intro j hj
                    rw [List.mem_append] at hj
                    rcases hj with hjd | hji
                    · exact hlow j hjd
                    · simp only [List.mem_singleton] at hji
                      subst j
                      intro hltj
                      have hbb' : KeyLt b b := by simpa [heq] using hltj
                      exact KeyLt.asymm hbb' hbb')
              simpa [List.append_assoc] using hrec
            · have hnotlt : ¬ KeyLt (keys i) b := by
                intro hkeylt
                exact hlt ((keyLtBool_eq_true_iff _ _).mpr hkeylt)
              have hstep : scanChoices keys (i :: rest) (some b) kept =
                  scanChoices keys rest (some b) kept := by
                simp [scanChoices, hlt, heq]
              rw [hstep]
              have hrec := ih (done ++ [i]) (some b) kept (by
                refine ⟨hdone'_nodup, hrest_nodup, hdisj', ?_⟩
                constructor
                · intro j
                  constructor
                  · intro hjk
                    exact ⟨by simp [(hkept j).mp hjk |>.1], (hkept j).mp hjk |>.2⟩
                  · rintro ⟨hj, hkey⟩
                    rw [List.mem_append] at hj
                    rcases hj with hjd | hji
                    · exact (hkept j).mpr ⟨hjd, hkey⟩
                    · simp only [List.mem_singleton] at hji
                      subst j
                      exact absurd hkey heq
                · constructor
                  · rcases hex with ⟨j, hjd, hjk⟩
                    exact ⟨j, by simp [hjd], hjk⟩
                  · intro j hj
                    rw [List.mem_append] at hj
                    rcases hj with hjd | hji
                    · exact hlow j hjd
                    · simp only [List.mem_singleton] at hji
                      subst j
                      exact hnotlt)
              simpa [List.append_assoc] using hrec

/-- 从 `some` 出发的扫描，其 `best` 永远不会回到 `none`。 -/
theorem scanChoices_fst_some (keys : Nat → List Int) :
    ∀ (xs : List Nat) (b : List Int) (kept : List Nat),
      ∃ c, (scanChoices keys xs (some b) kept).1 = some c := by
  intro xs
  induction xs with
  | nil => intro b kept; exact ⟨b, rfl⟩
  | cons i rest ih =>
      intro b kept
      simp only [scanChoices]
      split
      · exact ih (keys i) [i]
      · split
        · exact ih b (kept ++ [i])
        · exact ih b kept

/-- 非空扫描从 `none` 出发，最终一定得到一个 `best`。 -/
theorem scanChoices_fst_some_of_ne_nil (keys : Nat → List Int) :
    ∀ {xs : List Nat}, xs ≠ [] →
      ∃ b, (scanChoices keys xs none []).1 = some b
  | [], h => by simp at h
  | i :: rest, _ => by
      simp only [scanChoices]
      exact scanChoices_fst_some keys rest (keys i) [i]

/-- `List.range` 的无重复性，choice-free 版本；库里的 `List.nodup_range` 会
    通过 `Classical.choice` 证明。 -/
theorem range_nodup_choiceFree : ∀ n : Nat, (List.range n).Nodup
  | 0 => by simp
  | n + 1 => by
      rw [List.range_succ, List.nodup_append]
      refine ⟨range_nodup_choiceFree n, by simp, ?_⟩
      intro a ha b hb
      simp only [List.mem_singleton] at hb
      subst b
      intro hab
      subst a
      exact List.not_mem_range_self ha

/-- 对 `List.range count` 从 `none` 出发的完整扫描满足状态不变量。 -/
theorem scanChoices_inv_range (keys : Nat → List Int) (count : Nat) :
    ScanInv keys (List.range count) []
      (scanChoices keys (List.range count) none []).1
      (scanChoices keys (List.range count) none []).2 := by
  have hinit : ScanInv keys [] (List.range count) none [] := by
    refine ⟨by simp, range_nodup_choiceFree count, ?_, ?_⟩
    · intro i hi
      simp
    · exact ⟨rfl, rfl⟩
  have h := scanChoices_inv keys (List.range count) [] none [] hinit
  simpa using h

/-- 扫描结束时 `kept` 的成员恰好是达到 `best` 的候选编号。 -/
theorem scanChoices_kept_iff_key {l : Layer} {b : List Int}
    (hbest : (scanChoices (fun i => layerKey (candidateLayer l i))
      (List.range (candidateCount l)) none []).1 = some b) :
    ∀ i, i ∈ (scanChoices (fun i => layerKey (candidateLayer l i))
      (List.range (candidateCount l)) none []).2 ↔
      i < candidateCount l ∧ layerKey (candidateLayer l i) = b := by
  intro i
  have h := scanChoices_inv_range
    (fun i => layerKey (candidateLayer l i)) (candidateCount l)
  rw [hbest] at h
  rcases h with ⟨_, _, _, hkept, _, _⟩
  rw [hkept]
  simp [List.mem_range]

/-- 扫描得到的 `best` 确实是一个候选键。 -/
theorem scanChoices_best_mem {l : Layer} {b : List Int}
    (hbest : (scanChoices (fun i => layerKey (candidateLayer l i))
      (List.range (candidateCount l)) none []).1 = some b) :
    b ∈ candidateKeys l := by
  have h := scanChoices_inv_range
    (fun i => layerKey (candidateLayer l i)) (candidateCount l)
  rw [hbest] at h
  rcases h with ⟨_, _, _, _, ⟨j, hj, hjk⟩, _⟩
  rw [List.mem_range] at hj
  exact List.mem_map.mpr ⟨j, List.mem_range.mpr hj, hjk⟩

/-- 扫描得到的 `best` 是候选键表的层内下界。 -/
theorem scanChoices_best_isLayerLowerBound {l : Layer} {b : List Int}
    (hbest : (scanChoices (fun i => layerKey (candidateLayer l i))
      (List.range (candidateCount l)) none []).1 = some b) :
    IsLayerLowerBound (candidateKeys l) b := by
  intro k hk
  rcases List.mem_map.mp hk with ⟨j, hj, hjk⟩
  have h := scanChoices_inv_range
    (fun i => layerKey (candidateLayer l i)) (candidateCount l)
  rw [hbest] at h
  rcases h with ⟨_, _, _, _, _, hlow⟩
  rw [List.mem_range] at hj
  have hnot := hlow j (by simpa [List.mem_range] using hj)
  simpa [hjk] using hnot

/-- 扫描得到的 `best` 就是 `candidateMinKey`。 -/
theorem scanChoices_best_eq_candidateMinKey {l : Layer} {b : List Int}
    (hbest : (scanChoices (fun i => layerKey (candidateLayer l i))
      (List.range (candidateCount l)) none []).1 = some b)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    candidateMinKey l = some b := by
  obtain ⟨m, hm⟩ := candidateMinKey_exists l
  have hb_mem : b ∈ candidateKeys l := scanChoices_best_mem hbest
  have hm_mem : m ∈ candidateKeys l := candidateMinKey_mem hm
  have hlen : b.length = m.length :=
    candidateKeys_equal_length l hw hb hrow b hb_mem
      |> fun h => h.trans (candidateKeys_equal_length l hw hb hrow m hm_mem).symm
  have hnot_bm : ¬ KeyLt b m :=
    candidateMinKey_isLayerLowerBound hm b hb_mem
  have hnot_mb : ¬ KeyLt m b :=
    scanChoices_best_isLayerLowerBound hbest m hm_mem
  rcases KeyLt.trichotomy (b := m) (a := b) hlen with hlt | heq | hgt
  · exact absurd hlt hnot_bm
  · rwa [← heq] at hm
  · exact absurd hgt hnot_mb

/-- **`choices_at_min_layer_key` 的 `kept` 精确性**：从左到右一遍扫描得到的
    `kept` 恰好是 `FullKeyMin` 集合。 -/
theorem scanChoices_kept_iff_fullKeyMin {l : Layer} {b : List Int}
    (hbest : (scanChoices (fun i => layerKey (candidateLayer l i))
      (List.range (candidateCount l)) none []).1 = some b)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ i, i ∈ (scanChoices (fun i => layerKey (candidateLayer l i))
      (List.range (candidateCount l)) none []).2 ↔ FullKeyMin l i := by
  intro i
  have hmin : candidateMinKey l = some b :=
    scanChoices_best_eq_candidateMinKey hbest hw hb hrow
  rw [scanChoices_kept_iff_key hbest i]
  constructor
  · rintro ⟨hcount, hkey⟩
    exact (keptByMinKey_iff_fullKeyMin hmin hw hb hrow i).mp
      (mem_keptByMinKey.mpr ⟨hcount, hkey⟩)
  · intro hfull
    have hi := (keptByMinKey_iff_fullKeyMin hmin hw hb hrow i).mpr hfull
    exact mem_keptByMinKey.mp hi

/-- 每层候选数恒为正，调用方不需要再传预算前提。 -/
theorem candidateCount_pos (l : Layer) : 0 < candidateCount l := by
  unfold candidateCount
  exact Nat.mul_pos (fact_pos l.rows) (Nat.two_pow_pos l.rows)

/-- **一遍扫描的存在版**：候选表非空时，扫描一定算出一个 `best`，且 `kept`
    恰是 `FullKeyMin` 集合。调用方不需要预先给出 `best`。 -/
theorem exists_scanChoices_best_and_kept_fullKeyMin {l : Layer}
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∃ b, (scanChoices (fun i => layerKey (candidateLayer l i))
        (List.range (candidateCount l)) none []).1 = some b ∧
      ∀ i, i ∈ (scanChoices (fun i => layerKey (candidateLayer l i))
        (List.range (candidateCount l)) none []).2 ↔ FullKeyMin l i := by
  have hne : List.range (candidateCount l) ≠ [] := by
    cases h : candidateCount l with
    | zero => exact absurd h (Nat.ne_of_gt (candidateCount_pos l))
    | succ n =>
        simp [List.range_succ]
  obtain ⟨b, hbest⟩ :=
    scanChoices_fst_some_of_ne_nil
      (fun i => layerKey (candidateLayer l i)) hne
  exact ⟨b, hbest, scanChoices_kept_iff_fullKeyMin hbest hw hb hrow⟩

end GaugeScan
end WSP
end TritFormal

-- @proof-triple positive: scanChoices_best_eq_candidateMinKey
-- @proof-triple negative: scanChoices_fst_some_of_ne_nil
-- @proof-triple hardened: scanChoices_kept_iff_key
