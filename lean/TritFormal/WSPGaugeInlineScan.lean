/-
trit-formal / WSPGaugeInlineScan.lean

Rust `choices_at_min_layer_key` 的预筛与 best/kept 收集在同一遍循环里：
`allowed == false` 就 `skipped += 1; continue`，否则再比较键。`WSPGaugeFilterScan`
把预筛写成“先过滤再扫描”，成员结果相同但循环形态不同；本文件补上与 Rust
同形的一遍内联跳过：

- `scanChoicesAllowed`：每个编号先查 `allowed`，false 直接跳过，true 再走
  `best` / `kept` 分支；
- `scanChoicesAllowed_eq_filter`：对任意键表、任意初始 `best` / `kept`，内联
  扫描等于对 `List.filter allowed xs` 调 `scanChoices`；
- `scanChoicesAllowed_rowAllowed_eq_filtered`：把 `rowAllowed` 接上
  `WSPGaugeRowTable` 的行表最小值，内联结果等于 `filteredIndices` 版结果；
- `scanChoicesAllowed_with_rowPrefilter_kept_iff_fullKeyMin`：内联扫描的 `kept`
  恰是 `FullKeyMin` 集合；
- `exists_scanChoicesAllowed_with_rowPrefilter_best_and_kept_fullKeyMin`：存在版，
  不需要预先给出 `best`。

边界：内联扫描仍是 Lean 的纯函数递归，没有建模 Rust 的 `skipped` 计数、迭代器
和预算截断；`rowAllowed` 仍按候选编号查 `firstRowKey`，没有单独建模
`perm[0] * 2 + sign[0]` 的行表下标算术。`layerKey` 仍不含 `scale` 的 f32 位模式、
`bias_f32`、`resid`。主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。
-/

import TritFormal.WSPGaugeRowTable

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeInline

open CanonicalKey
open GaugeCandidate
open GaugeChoice
open GaugeIndex
open GaugePrefilter
open GaugeScan
open GaugeScanFilter
open GaugeRowTable

def scanChoicesAllowed (keys : Nat → List Int) (allowed : Nat → Bool) :
    List Nat → Option (List Int) → List Nat → Option (List Int) × List Nat
  | [], best, kept => (best, kept)
  | i :: rest, best, kept =>
      if allowed i then
        match best with
        | none => scanChoicesAllowed keys allowed rest (some (keys i)) [i]
        | some b =>
            if keyLtBool (keys i) b then
              scanChoicesAllowed keys allowed rest (some (keys i)) [i]
            else if keys i = b then
              scanChoicesAllowed keys allowed rest (some b) (kept ++ [i])
            else
              scanChoicesAllowed keys allowed rest (some b) kept
      else
        scanChoicesAllowed keys allowed rest best kept

theorem scanChoicesAllowed_eq_filter (keys : Nat → List Int) (allowed : Nat → Bool) :
    ∀ (xs : List Nat) (best : Option (List Int)) (kept : List Nat),
      scanChoicesAllowed keys allowed xs best kept =
        scanChoices keys (xs.filter allowed) best kept := by
  intro xs
  induction xs with
  | nil => intro best kept; rfl
  | cons i rest ih =>
      intro best kept
      by_cases h : allowed i = true
      · rw [List.filter_cons_of_pos h]
        cases best with
        | none =>
            simpa [scanChoicesAllowed, scanChoices, h] using ih (some (keys i)) [i]
        | some b =>
            by_cases hlt : keyLtBool (keys i) b = true
            · simpa [scanChoicesAllowed, scanChoices, h, hlt] using ih (some (keys i)) [i]
            · by_cases heq : keys i = b
              · have hlt' : ¬ keyLtBool b b = true := by simpa [heq] using hlt
                simpa [scanChoicesAllowed, scanChoices, h, hlt', heq] using ih (some b) (kept ++ [i])
              · simpa [scanChoicesAllowed, scanChoices, h, hlt, heq] using ih (some b) kept
      · have hf : ¬ allowed i = true := by simp [h]
        rw [List.filter_cons_of_neg hf]
        simpa [scanChoicesAllowed, h] using ih best kept




/-- 行表 allowed 的内联扫描与 `WSPGaugeFilterScan` 的“先过滤再扫描”结果相同。 -/
theorem scanChoicesAllowed_rowAllowed_eq_filtered {l : Layer}
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    scanChoicesAllowed (fun i => layerKey (candidateLayer l i)) (rowAllowed l)
        (List.range (candidateCount l)) none [] =
      scanChoices (fun i => layerKey (candidateLayer l i))
        (filteredIndices l (firstRowAllowed l)) none [] := by
  rw [scanChoicesAllowed_eq_filter]
  congr 1
  rw [filteredIndices]
  apply List.filter_congr
  intro i _
  exact rowAllowed_eq_firstRowAllowed hrows hw hrow

/-- **内联预筛扫描的 kept 精确性**：与 Rust 同形的一遍循环内跳过
    `rowAllowed = false`，`kept` 恰是 `FullKeyMin` 集合。 -/
theorem scanChoicesAllowed_with_rowPrefilter_kept_iff_fullKeyMin {l : Layer}
    {b : List Int}
    (hbest : (scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
      (rowAllowed l) (List.range (candidateCount l)) none []).1 = some b)
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ i, i ∈ (scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
      (rowAllowed l) (List.range (candidateCount l)) none []).2 ↔ FullKeyMin l i := by
  have hpair := scanChoicesAllowed_rowAllowed_eq_filtered (l := l) hrows hw hrow
  have hbest' : (scanChoices (fun i => layerKey (candidateLayer l i))
      (filteredIndices l (firstRowAllowed l)) none []).1 = some b := by
    rw [← hpair]
    exact hbest
  intro i
  rw [show (scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
      (rowAllowed l) (List.range (candidateCount l)) none []).2 =
      (scanChoices (fun i => layerKey (candidateLayer l i))
        (filteredIndices l (firstRowAllowed l)) none []).2 from
    congrArg Prod.snd hpair]
  exact scanChoices_with_firstRowPrefilter_kept_iff_fullKeyMin hbest' hrows hw hb hrow i

/-- **内联预筛扫描的存在版**：不需要预先给出 `best`。 -/
theorem exists_scanChoicesAllowed_with_rowPrefilter_best_and_kept_fullKeyMin
    {l : Layer} (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∃ b, (scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
        (rowAllowed l) (List.range (candidateCount l)) none []).1 = some b ∧
      ∀ i, i ∈ (scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
        (rowAllowed l) (List.range (candidateCount l)) none []).2 ↔ FullKeyMin l i := by
  have hpair := scanChoicesAllowed_rowAllowed_eq_filtered (l := l) hrows hw hrow
  obtain ⟨b, hbest', hkept'⟩ :=
    exists_scanChoices_with_firstRowPrefilter_best_and_kept_fullKeyMin hrows hw hb hrow
  refine ⟨b, ?_, ?_⟩
  · rw [hpair]
    exact hbest'
  · intro i
    rw [show (scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
        (rowAllowed l) (List.range (candidateCount l)) none []).2 =
        (scanChoices (fun i => layerKey (candidateLayer l i))
          (filteredIndices l (firstRowAllowed l)) none []).2 from
      congrArg Prod.snd hpair]
    exact hkept' i
end GaugeInline
end WSP
end TritFormal
