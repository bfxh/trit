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
  不需要预先给出 `best`；
- `choicesAtMinLayerKey`：按 Rust 返回 `(kept, skipped)`，`skipped` 精确取
  `candidateCount - kept.length`；`rows = 0` 时直接返回全部候选，对齐 Rust
  `rows == 0 || count == 0` 的早退；`candidateCount` 恒正，`count == 0` 不可达；
- `scanChoicesAllowedBounded`：逐层预算包装，扫描量超预算返回 `none`，不静默回退。

边界：`choicesAtMinLayerKey` 的 `skipped` 与 Rust 末尾的
`count - kept.len()` 同式，包含“通过预筛但键不是最小”的候选，不只是预筛丢弃数；
零行早退已由 `choicesAtMinLayerKey_zero_rows` 对齐。`scanChoicesAllowedBounded`
只建模单层 `scanned > max_scan_work` 的拒绝；`search` 的累计扫描预算、节点预算与
剪枝状态转移仍未建模。`rowAllowed` 仍按候选编号查
`firstRowKey`，没有单独建模 `perm[0] * 2 + sign[0]` 的行表下标算术。`layerKey`
仍不含 `scale` 的 f32 位模式、`bias_f32`、`resid`。主定理为
`[propext, Quot.sound]`，无 `Classical.choice`。
-/

import TritFormal.WSPGaugeRowTable
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers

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

/-- Rust `choices_at_min_layer_key` 的返回值：达到最小层键的候选编号，以及
    `skipped = count - kept.length`。注意 `skipped` 包含所有未留在 `kept` 的
    候选，不只是首行预筛丢弃的候选。

    `rows == 0 || count == 0` 时 Rust 直接返回全部候选；`candidateCount` 对任意
    `rows` 都为正（`fact rows * 2^rows`），所以这里只需单独对齐 `rows = 0`。 -/
def choicesAtMinLayerKey (l : Layer) : List Nat × Nat :=
  if l.rows = 0 then
    (List.range (candidateCount l), 0)
  else
    let kept := (scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
      (rowAllowed l) (List.range (candidateCount l)) none []).2
    (kept, candidateCount l - kept.length)

/-- `rows = 0` 时 `choicesAtMinLayerKey` 直接返回全部候选，与 Rust 的早退一致。 -/
theorem choicesAtMinLayerKey_zero_rows (l : Layer) (hrows : l.rows = 0) :
    choicesAtMinLayerKey l = (List.range (candidateCount l), 0) := by
  simp [choicesAtMinLayerKey, hrows]

/-- `skipped` 与 Rust 的 `count - kept.len()` 同式。 -/
theorem choicesAtMinLayerKey_skipped (l : Layer) :
    (choicesAtMinLayerKey l).2 =
      candidateCount l - (choicesAtMinLayerKey l).1.length := by
  unfold choicesAtMinLayerKey
  split
  · simp
  · rfl

/-- `choicesAtMinLayerKey` 的 `kept` 精确性，由内联扫描主定理直接得到。 -/
theorem choicesAtMinLayerKey_kept_iff_fullKeyMin {l : Layer} {b : List Int}
    (hbest : (scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
      (rowAllowed l) (List.range (candidateCount l)) none []).1 = some b)
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ i, i ∈ (choicesAtMinLayerKey l).1 ↔ FullKeyMin l i := by
  have hne : l.rows ≠ 0 := Nat.pos_iff_ne_zero.mp hrows
  simp only [choicesAtMinLayerKey, hne, ite_false]
  exact scanChoicesAllowed_with_rowPrefilter_kept_iff_fullKeyMin hbest hrows hw hb hrow

/-- 单层扫描预算包装：扫描量 `xs.length` 超过 `budget` 时返回 `none`，
    否则返回内联扫描结果。对应 Rust 在进入候选循环前比较
    `stats.scanned > max_scan_work` 并报错，而不是静默回退。 -/
def scanChoicesAllowedBounded (keys : Nat → List Int) (allowed : Nat → Bool)
    (budget : Nat) (xs : List Nat) (best : Option (List Int)) (kept : List Nat) :
    Option (Option (List Int) × List Nat) :=
  if xs.length ≤ budget then some (scanChoicesAllowed keys allowed xs best kept) else none

/-- 预算足够时，包装器恰好返回内联扫描结果。 -/
theorem scanChoicesAllowedBounded_eq_some_iff (keys : Nat → List Int)
    (allowed : Nat → Bool) (budget : Nat) (xs : List Nat)
    (best : Option (List Int)) (kept : List Nat)
    (r : Option (List Int) × List Nat) :
    scanChoicesAllowedBounded keys allowed budget xs best kept = some r ↔
      xs.length ≤ budget ∧ r = scanChoicesAllowed keys allowed xs best kept := by
  rw [scanChoicesAllowedBounded]
  by_cases h : xs.length ≤ budget
  · simp [h, eq_comm]
  · simp [h]

/-- 预算不足时包装器返回 `none`，没有可用的部分结果。 -/
theorem scanChoicesAllowedBounded_eq_none_iff (keys : Nat → List Int)
    (allowed : Nat → Bool) (budget : Nat) (xs : List Nat)
    (best : Option (List Int)) (kept : List Nat) :
    scanChoicesAllowedBounded keys allowed budget xs best kept = none ↔
      budget < xs.length := by
  rw [scanChoicesAllowedBounded]
  by_cases h : xs.length ≤ budget
  · simp [h]
  · simp [h]
    omega

end GaugeInline
end WSP
end TritFormal

-- @proof-triple positive: scanChoicesAllowedBounded_eq_some_iff
-- @proof-triple negative: exists_scanChoicesAllowed_with_rowPrefilter_best_and_kept_fullKeyMin
-- @proof-triple hardened: scanChoicesAllowedBounded_eq_none_iff
