/-
trit-formal / WSPCanonicalLayerSearch.lean

Rust `search` 的状态转移是：在当前层用 `choices_at_min_layer_key` 只保留达到本层
最小层键的候选，再对每个保留候选递归下一层。`WSPCanonicalKey` 已证“逐层 argmin
的拼接不被任何完整路径严格击败”，但那里只给出一条选定的 argmin 路径；这里把它
变成可执行的分支枚举：

- `keysAtMin xs`：用 `keyMin?` 算出最小值，再按“等于最小值”过滤，保留全部并列
  最小元；
- `allPaths levels`：每层任取一个候选的全部完整路径；
- `layerPaths levels`：每层只从 `keysAtMin` 取候选的全部完整路径；
- `keysAtMin_subset` / `keysAtMin_min`：保留的键属于本层，且本层没有键严格更小；
- `layerPaths_pathArgmin`：`layerPaths` 中每条路径逐层都是 argmin；
- `layerPaths_mem_global_min`：`layerPaths` 中任一路径的拼接不被 `allPaths` 中
  任何路径严格击败；
- `exists_layerPaths_global_min`：各层非空时 `layerPaths` 非空，因此存在一条
  逐层 argmin 路径，它同时是全局最小元。

这里仍不复刻 `Net`、规则应用、`dedup` 和 `stats`；`levels` 是抽象的逐层候选层键
表，下一层候选会随上一层选择变化这一点尚未进入模型。
-/

import TritFormal.WSPCanonicalPrefix
import Init.RCases
import Init.NotationExtra

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace LayerSearch

open CanonicalKey
open GaugeChoice

/-- 可执行的层内 argmin 集合：先算 `keyMin?`，再保留全部等于该最小值的候选。 -/
def keysAtMin (xs : List (List Int)) : List (List Int) :=
  match keyMin? xs with
  | none => []
  | some m => xs.filter (fun k => decide (k = m))

/-- `keysAtMin` 的成员刻画。 -/
theorem mem_keysAtMin_of {xs : List (List Int)} {m k : List Int}
    (hm : keyMin? xs = some m) :
    k ∈ keysAtMin xs ↔ k ∈ xs ∧ k = m := by
  simp [keysAtMin, hm, List.mem_filter, decide_eq_true_eq]

/-- `keysAtMin` 保留的键属于原表。 -/
theorem keysAtMin_subset {xs : List (List Int)} {k : List Int}
    (hk : k ∈ keysAtMin xs) : k ∈ xs := by
  unfold keysAtMin at hk
  cases h : keyMin? xs with
  | none => simp [h] at hk
  | some m => exact ((mem_keysAtMin_of h).mp hk).1

/-- `keysAtMin` 保留的键是本层下界：本层没有键严格小于它。 -/
theorem keysAtMin_min {xs : List (List Int)} {k : List Int}
    (hk : k ∈ keysAtMin xs) : ∀ x ∈ xs, ¬ KeyLt x k := by
  unfold keysAtMin at hk
  cases h : keyMin? xs with
  | none => simp [h] at hk
  | some m =>
      have hkm := (mem_keysAtMin_of h).mp hk
      rw [hkm.2]
      exact keyMin?_isLowerBound h

/-- 原表非空时 `keysAtMin` 非空。 -/
theorem keysAtMin_ne_nil {xs : List (List Int)} (hne : xs ≠ []) :
    keysAtMin xs ≠ [] := by
  obtain ⟨m, hm⟩ := keyMin?_some_of_ne_nil hne
  have hmem : m ∈ keysAtMin xs :=
    (mem_keysAtMin_of hm).mpr ⟨keyMin?_mem hm, rfl⟩
  intro hnil
  rw [hnil] at hmem
  simp at hmem

/-- 每层任取一个候选的全部完整路径。 -/
def allPaths : List (List (List Int)) → List (List (List Int))
  | [] => [[]]
  | level :: levels =>
      level.flatMap (fun k => (allPaths levels).map (fun ks => k :: ks))

/-- 每层只从 `keysAtMin` 取候选的全部完整路径。 -/
def layerPaths : List (List (List Int)) → List (List (List Int))
  | [] => [[]]
  | level :: levels =>
      (keysAtMin level).flatMap
        (fun k => (layerPaths levels).map (fun ks => k :: ks))

/-- `allPaths` 在 cons 层的成员分解。 -/
theorem mem_allPaths_cons {level : List (List Int)} {levels : List (List (List Int))}
    {path : List (List Int)} :
    path ∈ allPaths (level :: levels) ↔
      ∃ k ∈ level, ∃ ks ∈ allPaths levels, path = k :: ks := by
  simp only [allPaths, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨k, hk, ks, hks, hpath⟩
    exact ⟨k, hk, ks, hks, hpath.symm⟩
  · rintro ⟨k, hk, ks, hks, hpath⟩
    exact ⟨k, hk, ks, hks, hpath.symm⟩

/-- `layerPaths` 在 cons 层的成员分解。 -/
theorem mem_layerPaths_cons {level : List (List Int)} {levels : List (List (List Int))}
    {path : List (List Int)} :
    path ∈ layerPaths (level :: levels) ↔
      ∃ k ∈ keysAtMin level, ∃ ks ∈ layerPaths levels, path = k :: ks := by
  simp only [layerPaths, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨k, hk, ks, hks, hpath⟩
    exact ⟨k, hk, ks, hks, hpath.symm⟩
  · rintro ⟨k, hk, ks, hks, hpath⟩
    exact ⟨k, hk, ks, hks, hpath.symm⟩

/-- 逐层 argmin 的路径：每层选中的键属于本层，且本层没有键严格小于它。 -/
inductive PathArgmin : List (List (List Int)) → List (List Int) → Prop
  | nil : PathArgmin [] []
  | cons {level : List (List Int)} {levels : List (List (List Int))}
      {k : List Int} {ks : List (List Int)} :
      k ∈ level →
      (∀ x ∈ level, ¬ KeyLt x k) →
      PathArgmin levels ks →
      PathArgmin (level :: levels) (k :: ks)

/-- `layerPaths` 中的每条路径都逐层取到了 argmin。 -/
theorem layerPaths_pathArgmin : ∀ {levels : List (List (List Int))}
    {chosen : List (List Int)}, chosen ∈ layerPaths levels →
    PathArgmin levels chosen := by
  intro levels
  induction levels with
  | nil =>
      intro chosen h
      simp [layerPaths] at h
      subst h
      exact PathArgmin.nil
  | cons level levels ih =>
      intro chosen h
      rw [mem_layerPaths_cons] at h
      obtain ⟨k, hk, ks, hks, rfl⟩ := h
      exact PathArgmin.cons (keysAtMin_subset hk) (keysAtMin_min hk) (ih hks)

/-- `allPaths` 中的每条路径都是 `ChoicesOf` 的一条完整选择链。 -/
theorem allPaths_choicesOf : ∀ {levels : List (List (List Int))}
    {path : List (List Int)}, path ∈ allPaths levels → ChoicesOf levels path := by
  intro levels
  induction levels with
  | nil =>
      intro path h
      simp [allPaths] at h
      subst h
      exact ChoicesOf.nil
  | cons level levels ih =>
      intro path h
      rw [mem_allPaths_cons] at h
      obtain ⟨k, hk, ks, hks, rfl⟩ := h
      exact ChoicesOf.cons level levels k ks hk (ih hks)

/-- 逐层 argmin 路径可升格为 `LayerwiseArgmin`，前提是每层候选等长。 -/
theorem PathArgmin.toLayerwiseArgmin {levels : List (List (List Int))}
    {chosen : List (List Int)} (h : PathArgmin levels chosen)
    (hlen : ∀ level ∈ levels, ∀ k ∈ level, ∀ k' ∈ level, k.length = k'.length) :
    LayerwiseArgmin levels chosen := by
  induction h with
  | nil => exact LayerwiseArgmin.nil
  | cons hk hmin _ ih =>
      exact LayerwiseArgmin.cons _ _ _ _
        (hlen _ List.mem_cons_self) hk hmin
        (ih (by
          intro level' hlevel' k hk' k' hk''
          exact hlen level' (List.mem_cons_of_mem _ hlevel') k hk' k' hk''))

/-- **逐层保留 argmin 是全局精确的**：`layerPaths` 中任一路径的整键拼接，不会被
    `allPaths` 中任何一条完整路径严格击败。 -/
theorem layerPaths_mem_global_min {levels : List (List (List Int))}
    {chosen : List (List Int)}
    (hlen : ∀ level ∈ levels, ∀ k ∈ level, ∀ k' ∈ level, k.length = k'.length)
    (hc : chosen ∈ layerPaths levels) :
    ∀ alt ∈ allPaths levels, ¬ KeyLt (concatKeys alt) (concatKeys chosen) := by
  have harg : PathArgmin levels chosen := layerPaths_pathArgmin hc
  have hlw : LayerwiseArgmin levels chosen := harg.toLayerwiseArgmin hlen
  intro alt halt
  exact layerwise_argmin_is_global_min hlw alt (allPaths_choicesOf halt)

/-- 各层非空时 `layerPaths` 非空：逐层过滤不会把路径表剪空。 -/
theorem exists_layerPaths {levels : List (List (List Int))}
    (hne : ∀ level ∈ levels, level ≠ []) : ∃ chosen, chosen ∈ layerPaths levels := by
  induction levels with
  | nil => exact ⟨[], by simp [layerPaths]⟩
  | cons level levels ih =>
      have hkne : keysAtMin level ≠ [] :=
        keysAtMin_ne_nil (hne level List.mem_cons_self)
      cases hk : keysAtMin level with
      | nil => exact absurd hk hkne
      | cons k ks =>
          have hk_mem : k ∈ keysAtMin level := by simp [hk]
          obtain ⟨chosen, hchosen⟩ := ih (by
            intro level' hlevel'
            exact hne level' (List.mem_cons_of_mem _ hlevel'))
          refine ⟨k :: chosen, ?_⟩
          rw [mem_layerPaths_cons]
          exact ⟨k, hk_mem, chosen, hchosen, rfl⟩

/-- **存在一条逐层 argmin 且全局最小的路径**：各层非空、候选等长时，`layerPaths`
    至少给出一条路径，它不会被任何完整路径严格击败。 -/
theorem exists_layerPaths_global_min {levels : List (List (List Int))}
    (hlen : ∀ level ∈ levels, ∀ k ∈ level, ∀ k' ∈ level, k.length = k'.length)
    (hne : ∀ level ∈ levels, level ≠ []) :
    ∃ chosen ∈ layerPaths levels,
      ∀ alt ∈ allPaths levels, ¬ KeyLt (concatKeys alt) (concatKeys chosen) := by
  obtain ⟨chosen, hchosen⟩ := exists_layerPaths hne
  exact ⟨chosen, hchosen, layerPaths_mem_global_min hlen hchosen⟩

end LayerSearch
end GaugeSearch
end WSP
end TritFormal



-- @proof-triple positive: mem_keysAtMin_of
-- @proof-triple negative: keysAtMin_ne_nil
-- @proof-triple hardened: keysAtMin_subset
