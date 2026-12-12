import TritFormal.WSPCanonicalBestSearch
import TritFormal.WSPCanonicalStateSearch

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace DedupSearch

open TritFormal.WSP
open TritFormal.WSP.CanonicalKey
open TritFormal.WSP.GaugeChoice
open TritFormal.WSP.GaugeRuleSafe
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeSearch.BestSearch

/-- **`seen` 去重不改变 `searchBest` 的最小键**：在键单射、分支键等长、可达不变量
    与存活前提下，逐层 incumbent 搜索返回的键，等于 `dedupPathsFrom`（只走
    `minBranches` 并按 `key` 做兄弟去重）的最小键。

    这条定理把 Rust `search` 的 `seen` 去重接到 `searchBest` 同一递归的键结果上：
    去重只删除与更早分支具有相同 `(分支键, 子状态键)` 的分支，键单射保证被删分支
    与保留分支是同一个子状态，所以全局最小键不变。 -/
theorem searchBest_key_eq_dedupPaths_min
    {σ : Type} {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {Inv : σ → Prop} {n : Nat} {s : σ}
    (hinj : ∀ t t', key t = key t' → t = t')
    (hinv : Inv s)
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hlive : Live step n s)
    (huni : ∀ t, Inv t → ∀ c ∈ step t, ∀ c' ∈ step t, c.1.length = c'.1.length) :
    (searchBest step finish n s).map (fun q => q.1)
      = keyMin? ((dedupPathsFrom step key finish n s).map concatKeys) := by
  rw [searchBest_key_eq_keyMin]
  have hstate :
      (statePathsFrom step finish n s).map (fun q => concatKeys q.1)
        = (pathsFrom step finish n s).map concatKeys := by
    rw [← statePathsFrom_keys]
    simp only [List.map_map, Function.comp_def]
  rw [hstate]
  exact ((keyMin?_dedupPaths_eq_layerPaths_of_injective hinj hlive).trans
    (keyMin?_layerPaths_eq_keyMin?_paths hinv hpres hlive huni)).symm

/-- 与 `dedupPathsFrom` 同一条遍历，但每个叶子带回最终状态。 -/
def dedupStatePathsFrom {σ : Type} (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) :
    Nat → σ → List (List (List Int) × σ)
  | 0, s => [([finish s], s)]
  | n + 1, s =>
      (dedupBranches key (minBranches step s)).flatMap (fun c =>
        (dedupStatePathsFrom step key finish n c.2).map
          (fun q => (c.1 :: q.1, q.2)))

/-- `dedupStatePathsFrom` 在 `n+1` 步的成员分解。 -/
theorem mem_dedupStatePathsFrom_succ
    {σ : Type} {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {n : Nat} {s : σ}
    {p : List (List Int) × σ} :
    p ∈ dedupStatePathsFrom step key finish (n + 1) s ↔
      ∃ c ∈ dedupBranches key (minBranches step s),
        ∃ q ∈ dedupStatePathsFrom step key finish n c.2,
          p = (c.1 :: q.1, q.2) := by
  simp only [dedupStatePathsFrom, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩

/-- 带状态去重路径的键投影就是 `dedupPathsFrom`。 -/
theorem dedupStatePathsFrom_keys {σ : Type} (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) (n : Nat) (s : σ) :
    (dedupStatePathsFrom step key finish n s).map (fun q => q.1)
      = dedupPathsFrom step key finish n s := by
  induction n generalizing s with
  | zero => rfl
  | succ n ih =>
      simp only [dedupStatePathsFrom, dedupPathsFrom, List.map_flatMap,
        List.map_map]
      apply flatMap_congr
      intro c _hc
      rw [← ih]
      rw [fst_comp_cons]
      exact map_cons_map_fst (σ := σ) c.1
        (dedupStatePathsFrom step key finish n c.2)

/-- 带状态去重路径仍是“只走 argmin 分支”的状态路径。 -/
theorem dedupStatePathsFrom_subset_stateLayerPaths {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} :
    ∀ {n : Nat} {s : σ} {p : List (List Int) × σ},
      p ∈ dedupStatePathsFrom step key finish n s →
        p ∈ stateLayerPathsFrom step finish n s := by
  intro n
  induction n with
  | zero =>
      intro s p hp
      simpa [dedupStatePathsFrom, stateLayerPathsFrom] using hp
  | succ n ih =>
      intro s p hp
      rw [mem_dedupStatePathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      simp only [stateLayerPathsFrom, List.mem_flatMap, List.mem_map]
      exact ⟨c, dedupBranches_subset (minBranches step s) hc, q, ih hq, rfl⟩

/-- **兄弟去重不改变带状态搜索的最小键**：`dedupStatePathsFrom` 的最小键等于
    `stateLayerPathsFrom` 的最小键。 -/
theorem keyMin?_dedupStatePaths_eq_stateLayerPaths {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {n : Nat} {s : σ}
    (hinj : ∀ t t', key t = key t' → t = t')
    (hlive : Live step n s) :
    keyMin? ((dedupStatePathsFrom step key finish n s).map
        (fun q => concatKeys q.1))
      = keyMin? ((stateLayerPathsFrom step finish n s).map
        (fun q => concatKeys q.1)) := by
  have h1 :
      (dedupStatePathsFrom step key finish n s).map (fun q => concatKeys q.1)
        = (dedupPathsFrom step key finish n s).map concatKeys := by
    rw [map_concatKeys_fst, dedupStatePathsFrom_keys]
  have h2 :
      (stateLayerPathsFrom step finish n s).map (fun q => concatKeys q.1)
        = (layerPathsFrom step finish n s).map concatKeys := by
    rw [map_concatKeys_fst, stateLayerPathsFrom_keys]
  rw [h1, h2]
  exact keyMin?_dedupPaths_eq_layerPaths_of_injective hinj hlive

/-- **`seen` 去重不改变选中的具体状态**：在键单射、存活、且 `fullKey` 把路径键
    与最终状态对齐并单射的前提下，`dedupStatePathsFrom` 上的 first-min 状态等于
    `stateLayerPathsFrom` 上的 first-min 状态。

    `fullKey` 在 zipper 实例中就是 `fun s => netKey (s.1 ++ s.2)`：
    `hfullD` / `hfullL` 由 `zipper_statePaths_fullKey` 提供，`hinjFull` 由
    `netKey_inj_of_state_shaped` 提供。 -/
theorem chooseFirstMinState?_dedupStatePaths_state_eq {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {fullKey : σ → List Int} {n : Nat} {s : σ}
    (hinj : ∀ t t', key t = key t' → t = t')
    (hlive : Live step n s)
    (hfullD : ∀ p ∈ dedupStatePathsFrom step key finish n s,
      concatKeys p.1 = fullKey p.2)
    (hfullL : ∀ p ∈ stateLayerPathsFrom step finish n s,
      concatKeys p.1 = fullKey p.2)
    (hinjFull : ∀ t t', fullKey t = fullKey t' → t = t')
    {qD qL : List (List Int) × σ}
    (hD : chooseFirstMinState? (dedupStatePathsFrom step key finish n s)
      = some qD)
    (hL : chooseFirstMinState? (stateLayerPathsFrom step finish n s) = some qL) :
    qD.2 = qL.2 := by
  have hDkey := chooseFirstMinState?_key
    (dedupStatePathsFrom step key finish n s)
  have hLkey := chooseFirstMinState?_key
    (stateLayerPathsFrom step finish n s)
  rw [hD] at hDkey
  rw [hL] at hLkey
  have hmin := keyMin?_dedupStatePaths_eq_stateLayerPaths
    (step := step) (key := key) (finish := finish) (n := n) (s := s) hinj hlive
  have hval : concatKeys qD.1 = concatKeys qL.1 := by
    have hD' : some (concatKeys qD.1)
        = keyMin? ((dedupStatePathsFrom step key finish n s).map
            (fun q => concatKeys q.1)) := by
      simpa using hDkey
    have hL' : some (concatKeys qL.1)
        = keyMin? ((stateLayerPathsFrom step finish n s).map
            (fun q => concatKeys q.1)) := by
      simpa using hLkey
    exact Option.some.inj (hD'.trans (hmin.trans hL'.symm))
  exact hinjFull qD.2 qL.2
    ((hfullD qD (chooseFirstMinState?_mem hD)).symm.trans
      (by rw [hval]; exact hfullL qL (chooseFirstMinState?_mem hL)))

end DedupSearch
end GaugeSearch
end WSP
end TritFormal
