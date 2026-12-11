/-
trit-formal / WSPCanonicalStateSearch.lean

`WSPCanonicalLayerSearch` 的 `levels` 是固定的逐层候选表；真实 `search` 里，上一层
选中的行置换会经 `candidateNextLayer` 改写下一层，所以下一层的 `candidateKeys`
依赖当前分支。本文件把状态转移显式参数化：

- `pathsFrom step finish n s`：从状态 `s` 出发，每步按 `step` 任选一个分支，走
  `n` 步；叶子的键由 `finish` 补齐；
- `minBranches step s`：只保留本步层键达到最小值的分支；
- `layerPathsFrom step finish n s`：每步只走 `minBranches` 的路径；
- `layerPathsFrom_subset_paths`：过滤路径仍是完整路径；
- `minBranches_best`：本步非空时，`minBranches` 至少留下一个分支，且本步没有
  分支的层键严格小于它；
- `layerBranches`：把 `candidateKeys` 与 `candidateNextLayer` 接成真实层表状态
  转移：分支键是 `layerKey (candidateLayer l i)`，子状态是
  `candidateLayer l i :: candidateNextLayer L1 l i :: post`；
- `layerBranches_keys`：分支键表恰是 `candidateKeys l`；
- `layerBranches_uniform_of_shape`：本层形状合法时，各分支键等长。

这里只证“单步保留 argmin 分支”的精确性；状态依赖的并列最小键可能通向不同子
状态，要得到全局最小路径还需要在并列分支的子树之间再取最小，这一步尚未形式化。
`Net` 的 `dedup`、`stats`、累计预算也不在这个模型内。
-/

import TritFormal.WSPCanonicalLayerSearch
import TritFormal.WSPGaugeRuleNet

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace StateSearch

open CanonicalKey
open GaugeChoice
open GaugePrefilter
open GaugeCandidate
open GaugeRuleNet

section Generic

variable {σ : Type}

/-- 从状态 `s` 出发、走 `n` 步的全部路径；叶子的尾部键由 `finish` 给出。 -/
def pathsFrom (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → σ → List (List (List Int))
  | 0, s => [[finish s]]
  | n + 1, s =>
      (step s).flatMap (fun c =>
        (pathsFrom step finish n c.2).map (fun p => c.1 :: p))

/-- 只保留本步层键达到最小值的分支。 -/
def minBranches (step : σ → List (List Int × σ)) (s : σ) :
    List (List Int × σ) :=
  let bs := step s
  match keyMin? (bs.map (fun c => c.1)) with
  | none => []
  | some m => bs.filter (fun c => decide (c.1 = m))

/-- 每步只走 `minBranches` 的路径。 -/
def layerPathsFrom (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → σ → List (List (List Int))
  | 0, s => [[finish s]]
  | n + 1, s =>
      (minBranches step s).flatMap (fun c =>
        (layerPathsFrom step finish n c.2).map (fun p => c.1 :: p))

/-- `pathsFrom` 在 `n+1` 步的成员分解。 -/
theorem mem_pathsFrom_succ {step : σ → List (List Int × σ)} {finish : σ → List Int}
    {n : Nat} {s : σ} {p : List (List Int)} :
    p ∈ pathsFrom step finish (n + 1) s ↔
      ∃ c ∈ step s, ∃ q ∈ pathsFrom step finish n c.2, p = c.1 :: q := by
  simp only [pathsFrom, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩

/-- `layerPathsFrom` 在 `n+1` 步的成员分解。 -/
theorem mem_layerPathsFrom_succ {step : σ → List (List Int × σ)}
    {finish : σ → List Int} {n : Nat} {s : σ} {p : List (List Int)} :
    p ∈ layerPathsFrom step finish (n + 1) s ↔
      ∃ c ∈ minBranches step s,
        ∃ q ∈ layerPathsFrom step finish n c.2, p = c.1 :: q := by
  simp only [layerPathsFrom, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩

/-- `minBranches` 的成员刻画。 -/
theorem mem_minBranches_of {step : σ → List (List Int × σ)} {s : σ}
    {m : List Int} (hm : keyMin? ((step s).map (fun c => c.1)) = some m) :
    ∀ {c : List Int × σ}, c ∈ minBranches step s ↔ c ∈ step s ∧ c.1 = m := by
  intro c
  simp [minBranches, hm, List.mem_filter, decide_eq_true_eq]

/-- `minBranches` 只保留 `step` 中原有的分支。 -/
theorem minBranches_subset {step : σ → List (List Int × σ)} {s : σ}
    {c : List Int × σ} (hc : c ∈ minBranches step s) : c ∈ step s := by
  unfold minBranches at hc
  cases hm : keyMin? ((step s).map (fun x => x.1)) with
  | none => simp [hm] at hc
  | some m => exact ((mem_minBranches_of (step := step) hm).mp hc).1

/-- `minBranches` 保留的分支键是本步下界。 -/
theorem minBranches_min {step : σ → List (List Int × σ)} {s : σ}
    {c : List Int × σ} (hc : c ∈ minBranches step s) :
    ∀ d ∈ step s, ¬ KeyLt d.1 c.1 := by
  unfold minBranches at hc
  cases hm : keyMin? ((step s).map (fun x => x.1)) with
  | none => simp [hm] at hc
  | some m =>
      have hcm := (mem_minBranches_of (step := step) hm).mp hc
      rw [hcm.2]
      intro d hd hlt
      exact keyMin?_isLowerBound hm d.1
        (List.mem_map.mpr ⟨d, hd, rfl⟩) hlt

/-- 本步非空时，`minBranches` 至少留下一个分支，且它是本步下界。 -/
theorem minBranches_best {step : σ → List (List Int × σ)} {s : σ}
    (hne : step s ≠ []) :
    ∃ b ∈ minBranches step s, ∀ c ∈ step s, ¬ KeyLt c.1 b.1 := by
  have hmap : (step s).map (fun c => c.1) ≠ [] := by
    intro hnil
    apply hne
    cases h : step s with
    | nil => rfl
    | cons c cs => simp [h] at hnil
  obtain ⟨m, hm⟩ := keyMin?_some_of_ne_nil hmap
  have hmem : m ∈ (step s).map (fun c => c.1) := keyMin?_mem hm
  rcases List.mem_map.mp hmem with ⟨b, hb, hbm⟩
  have hbmin : b ∈ minBranches step s :=
    (mem_minBranches_of (step := step) hm).mpr ⟨hb, hbm⟩
  exact ⟨b, hbmin, minBranches_min hbmin⟩

/-- 每步只取最小键的路径仍是完整路径。 -/
theorem layerPathsFrom_subset_paths {step : σ → List (List Int × σ)}
    {finish : σ → List Int} :
    ∀ (n : Nat) (s : σ) (p : List (List Int)),
      p ∈ layerPathsFrom step finish n s → p ∈ pathsFrom step finish n s := by
  intro n
  induction n with
  | zero =>
      intro s p hp
      simpa [layerPathsFrom, pathsFrom] using hp
  | succ n ih =>
      intro s p hp
      rw [mem_layerPathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      exact mem_pathsFrom_succ.mpr
        ⟨c, minBranches_subset hc, q, ih c.2 q hq, rfl⟩

end Generic

/-! ## 具体层表状态：`candidateKeys` + `candidateNextLayer` -/

/-- 真实层表状态的分支：当前层 `l` 的每个候选给出层键与子状态；子状态把目标层
    换成 `candidateLayer`，下一层换成 `candidateNextLayer`。 -/
def layerBranches : List Layer → List (List Int × List Layer)
  | l :: L1 :: post =>
      (List.range (candidateCount l)).map (fun i =>
        (layerKey (candidateLayer l i),
         candidateLayer l i :: candidateNextLayer L1 l i :: post))
  | _ => []

/-- 层表状态的叶子键：最后一层（输出层）的层键。 -/
def layerFinish : List Layer → List Int
  | [] => []
  | [l] => layerKey l
  | _ :: rest => layerFinish rest

/-- `layerBranches` 的分支键表恰是 `candidateKeys l`。 -/
theorem layerBranches_keys (l L1 : Layer) (post : List Layer) :
    (layerBranches (l :: L1 :: post)).map (fun c => c.1) = candidateKeys l := by
  simp [layerBranches, candidateKeys]

/-- 本层形状合法时，`layerBranches` 的各分支键等长。 -/
theorem layerBranches_uniform_of_shape {l L1 : Layer} {post : List Layer}
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ c ∈ layerBranches (l :: L1 :: post),
      ∀ c' ∈ layerBranches (l :: L1 :: post), c.1.length = c'.1.length := by
  intro c hc c' hc'
  have hc_key : c.1 ∈ candidateKeys l := by
    have hmem : c.1 ∈ (layerBranches (l :: L1 :: post)).map (fun x => x.1) :=
      List.mem_map.mpr ⟨c, hc, rfl⟩
    simpa [layerBranches_keys] using hmem
  have hc'_key : c'.1 ∈ candidateKeys l := by
    have hmem : c'.1 ∈ (layerBranches (l :: L1 :: post)).map (fun x => x.1) :=
      List.mem_map.mpr ⟨c', hc', rfl⟩
    simpa [layerBranches_keys] using hmem
  exact (candidateKeys_equal_length l hw hb hrow c.1 hc_key).trans
    (candidateKeys_equal_length l hw hb hrow c'.1 hc'_key).symm

end StateSearch
end GaugeSearch
end WSP
end TritFormal

