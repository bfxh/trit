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

end DedupSearch
end GaugeSearch
end WSP
end TritFormal
