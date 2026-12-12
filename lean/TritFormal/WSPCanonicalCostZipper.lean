/-
trit-formal / WSPCanonicalCostZipper.lean

把 `WSPCanonicalCostSearch` 的两列表预算解释器实例化到真实 zipper：

- `all`   = `layerZipperStep`（本层全部候选，只计扫描）；
- `kept`  = `dedupBranches zipperFullKey (minBranches layerZipperStep)`（过滤 +
  兄弟去重后的递归子节点）。

本文件先证两层路径表相等：`statePathsFrom zipperKept` 就是
`dedupStatePathsFrom layerZipperStep zipperFullKey`；再把预算成功返回的 `best`
状态接到 `searchBest layerZipperStep` 的选中状态。
-/

import TritFormal.WSPCanonicalCostSearch
import TritFormal.WSPCanonicalDedupSearch

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace CostZipper

open TritFormal.WSP
open TritFormal.WSP.GaugeSearch.BestSearch
open TritFormal.WSP.GaugeSearch.PrunedSearch
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeSearch.NetZipper
open TritFormal.WSP.GaugeSearch.DedupSearch
open TritFormal.WSP.GaugeSearch.CostSearch

/-- Rust `search` 的递归子节点：先 `choices_at_min_layer_key` 过滤，再按 `seen`
    去重。`layerZipperStep` 仍是本层全部候选，只用于扫描计数。 -/
def zipperKept (s : List Layer × List Layer) :
    List (List Int × (List Layer × List Layer)) :=
  dedupBranches zipperFullKey (minBranches layerZipperStep s)

/-- `zipperKept` 的状态路径表就是 `seen` 去重后的状态路径表。 -/
theorem statePathsFrom_zipperKept_eq_dedupStatePathsFrom
    (n : Nat) (s : List Layer × List Layer) :
    statePathsFrom zipperKept layerZipperFinish n s
      = dedupStatePathsFrom layerZipperStep zipperFullKey layerZipperFinish n s := by
  induction n generalizing s with
  | zero => rfl
  | succ n ih =>
      simp only [statePathsFrom, dedupStatePathsFrom, zipperKept, ih]

/-- 预算解释器在 zipper 去重树上的选中状态 = `searchBest` 在原始
    `layerZipperStep` 树上的选中状态。 -/
theorem searchBest_zipperKept_state_eq_searchBest
    (L : List Layer) (hL : 1 ≤ L.length) (hshape : StateShaped L)
    {qK q : List Int × (List Layer × List Layer)}
    (hK : searchBest zipperKept layerZipperFinish
      (L.length - 1) ([], L) = some qK)
    (h : searchBest layerZipperStep layerZipperFinish
      (L.length - 1) ([], L) = some q) :
    qK.2 = q.2 := by
  have hKstate := searchBest_state_eq_chooseFirstMin_statePaths
    zipperKept layerZipperFinish (L.length - 1) ([], L) hK
  rw [statePathsFrom_zipperKept_eq_dedupStatePathsFrom] at hKstate
  cases hD : chooseFirstMinState?
      (dedupStatePathsFrom layerZipperStep zipperFullKey layerZipperFinish
        (L.length - 1) ([], L)) with
  | none => simp [hD] at hKstate
  | some qD =>
      have hKD : qD.2 = qK.2 := by simpa [hD] using hKstate
      have hqD : q.2 = qD.2 :=
        searchBest_state_eq_dedupStatePaths_zipper L hL hshape h hD
      exact hKD.symm.trans hqD.symm

/-- 根预算成功时，若去重树上的 `searchBest` 返回某个具体状态，则预算返回的
    `best` 状态就是原始 `searchBest` 的选中状态。 -/
theorem searchBestBoundedCost_zipper_some_state_eq_searchBest
    (L : List Layer) (hL : 1 ≤ L.length) (hshape : StateShaped L)
    (nodes scans : Nat) {st : SearchStats (List Layer × List Layer)}
    (hcost : searchBestBoundedCost layerZipperStep zipperKept layerZipperFinish
      nodes scans (L.length - 1) ([], L) = some st)
    {qK q : List Int × (List Layer × List Layer)}
    (hK : searchBest zipperKept layerZipperFinish
      (L.length - 1) ([], L) = some qK)
    (hsearch : searchBest layerZipperStep layerZipperFinish
      (L.length - 1) ([], L) = some q) :
    st.best.map (fun p => p.2) = some q.2 := by
  have hbest := searchBestBoundedCost_some_best layerZipperStep zipperKept
    layerZipperFinish nodes scans (L.length - 1) ([], L) hcost
  rw [hbest, hK]
  simp only [Option.map_some]
  exact congrArg some
    (searchBest_zipperKept_state_eq_searchBest L hL hshape hK hsearch)

end CostZipper
end GaugeSearch
end WSP
end TritFormal
