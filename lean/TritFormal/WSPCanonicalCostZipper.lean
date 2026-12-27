/-
trit-formal / WSPCanonicalCostZipper.lean

把 `WSPCanonicalCostSearch` 的两列表预算解释器实例化到真实 zipper：

- `all`   = `layerZipperStep`（本层全部候选，只计扫描）；
- `kept`  = `dedupBranches zipperFullKey (minBranches layerZipperStep)`（过滤 +
  兄弟去重后的递归子节点）。

本文件先证两层路径表相等：`statePathsFrom zipperKept` 就是
`dedupStatePathsFrom layerZipperStep zipperFullKey`；再把预算成功返回的 `best`
状态接到 `searchBest layerZipperStep` 的选中状态。层下界预算计数版
（`WSPCanonicalCostBoundedStats`）在 zipper 上也走同一条链：整记录统计等于
无预算层下界折叠，选中状态等于原 `searchBest`。
-/

import TritFormal.WSPCanonicalCostSearchBounds
import TritFormal.WSPCanonicalDedupSearch
import TritFormal.WSPCanonicalCostBoundedStats
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace CostZipper

open TritFormal.WSP
open TritFormal.WSP.CanonicalKey
open TritFormal.WSP.GaugeRuleSafe
open TritFormal.WSP.GaugeSearch.BestSearch
open TritFormal.WSP.GaugeSearch.PrunedSearch
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeSearch.NetZipper
open TritFormal.WSP.GaugeSearch.NormalizeSearch
open TritFormal.WSP.GaugeSearch.DedupSearch
open TritFormal.WSP.GaugeSearch.CostSearch
open TritFormal.WSP.GaugeSearch.CostBoundedStats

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

/-- 至少一层的合法 zipper 上，去重树的 `searchBest` 一定返回某个状态。 -/
theorem searchBest_zipperKept_some_of_live
    (L : List Layer) (hL : 1 ≤ L.length) (hshape : StateShaped L) :
    ∃ qK, searchBest zipperKept layerZipperFinish
      (L.length - 1) ([], L) = some qK := by
  have hne : L ≠ [] := by
    intro hnil
    rw [hnil] at hL
    simp at hL
  have hlive : Live layerZipperStep (L.length - 1) ([], L) :=
    zipper_root_live hne
  have hliveD : dedupPathsFrom layerZipperStep zipperFullKey layerZipperFinish
      (L.length - 1) ([], L) ≠ [] :=
    live_dedupPathsFrom (step := layerZipperStep) (key := zipperFullKey)
      (finish := layerZipperFinish) hlive
  have hstateNe : statePathsFrom zipperKept layerZipperFinish
      (L.length - 1) ([], L) ≠ [] := by
    intro hnil
    apply hliveD
    have hkeys := dedupStatePathsFrom_keys layerZipperStep zipperFullKey
      layerZipperFinish (L.length - 1) ([], L)
    rw [← statePathsFrom_zipperKept_eq_dedupStatePathsFrom] at hkeys
    rw [hnil] at hkeys
    exact hkeys.symm
  have hmapNe : ((statePathsFrom zipperKept layerZipperFinish
      (L.length - 1) ([], L)).map
        (fun q => (concatKeys q.1, q.2))) ≠ [] := by
    simpa using hstateNe
  have hfoldNe : foldBest ((statePathsFrom zipperKept layerZipperFinish
      (L.length - 1) ([], L)).map
        (fun q => (concatKeys q.1, q.2))) ≠ none := by
    intro hnone
    exact hmapNe ((foldBest_eq_none_iff _).mp hnone)
  have hsearchNe : searchBest zipperKept layerZipperFinish
      (L.length - 1) ([], L) ≠ none := by
    rwa [searchBest_eq_foldBest_statePaths]
  cases h : searchBest zipperKept layerZipperFinish (L.length - 1) ([], L) with
  | none => exact absurd h hsearchNe
  | some qK => exact ⟨qK, rfl⟩

/-- 根预算成功时，返回 `best` 的状态就是原始 `searchBest` 的选中状态。 -/
theorem searchBestBoundedCost_zipper_some_state_eq_searchBest
    (L : List Layer) (hL : 1 ≤ L.length) (hshape : StateShaped L)
    (nodes scans : Nat) {st : SearchStats (List Layer × List Layer)}
    (hcost : searchBestBoundedCost layerZipperStep zipperKept layerZipperFinish
      nodes scans (L.length - 1) ([], L) = some st)
    {q : List Int × (List Layer × List Layer)}
    (hsearch : searchBest layerZipperStep layerZipperFinish
      (L.length - 1) ([], L) = some q) :
    st.best.map (fun p => p.2) = some q.2 := by
  obtain ⟨qK, hK⟩ := searchBest_zipperKept_some_of_live L hL hshape
  have hbest := searchBestBoundedCost_some_best layerZipperStep zipperKept
    layerZipperFinish nodes scans (L.length - 1) ([], L) hcost
  rw [hbest, hK]
  simp only [Option.map_some]
  exact congrArg some
    (searchBest_zipperKept_state_eq_searchBest L hL hshape hK hsearch)

/-- **预算成功选中 `normalizeNet` 的规范网**：在栈形输入上，若 zipper 去重树上的
    两列表预算搜索成功，则返回 `best` 的具体 `(pre, cur)` 就是 `normalizeNet`
    选中的那个网（由 `searchBest_normalizeNet_state_eq_selected` 给出）。 -/
theorem searchBestBoundedCost_normalizeNet_some_state_eq_selected
    (L : List Layer) (hL : 1 ≤ L.length) (hstack : StackShaped L)
    (nodes scans : Nat) {st : SearchStats (List Layer × List Layer)}
    (hcost : searchBestBoundedCost layerZipperStep zipperKept layerZipperFinish
      nodes scans ((normalizeNet L).layers.length - 1)
        ([], (normalizeNet L).layers) = some st) :
    ∃ q, chooseFirstMinState?
        (stateLayerPathsFrom layerZipperStep layerZipperFinish
          ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
      st.best.map (fun p => p.2) = some q.2 := by
  obtain ⟨q, hq, hsearch⟩ :=
    searchBest_normalizeNet_state_eq_selected L hL hstack
  have hlen : 1 ≤ (normalizeNet L).layers.length := by
    rw [normalizeNet_layers L hstack, normalizeLayers_length]
    exact hL
  have hshape : StateShaped (normalizeNet L).layers :=
    stackShaped_stateShaped _ (normalizeNet_layers_stackShaped L hstack)
  have hstate := searchBestBoundedCost_zipper_some_state_eq_searchBest
    (normalizeNet L).layers hlen hshape nodes scans hcost hsearch
  exact ⟨q, hq, by simpa using hstate⟩

/-- 计数版根预算搜索成功时，返回 `best` 的状态仍是原始 `searchBest` 的选中状态。 -/
theorem searchBestBoundedCostCounts_zipper_some_state_eq_searchBest
    (L : List Layer) (hL : 1 ≤ L.length) (hshape : StateShaped L)
    (nodes scans : Nat) {st : SearchStats (List Layer × List Layer)}
    (hcost : searchBestBoundedCostCounts layerZipperStep (minBranches layerZipperStep)
      zipperKept layerZipperFinish nodes scans (L.length - 1) ([], L) = some st)
    {q : List Int × (List Layer × List Layer)}
    (hsearch : searchBest layerZipperStep layerZipperFinish
      (L.length - 1) ([], L) = some q) :
    st.best.map (fun p => p.2) = some q.2 := by
  obtain ⟨qK, hK⟩ := searchBest_zipperKept_some_of_live L hL hshape
  have hbest := searchBestBoundedCostCounts_some_best layerZipperStep
    (minBranches layerZipperStep) zipperKept layerZipperFinish nodes scans
    (L.length - 1) ([], L) hcost
  rw [hbest, hK]
  simp only [Option.map_some]
  exact congrArg some
    (searchBest_zipperKept_state_eq_searchBest L hL hshape hK hsearch)

/-- **计数版预算成功选中 `normalizeNet` 的规范网**：在栈形输入上，计数感知的
    两列表预算搜索成功时，返回 `best` 的具体 `(pre, cur)` 就是 `normalizeNet`
    选中的那个网。 -/
theorem searchBestBoundedCostCounts_normalizeNet_some_state_eq_selected
    (L : List Layer) (hL : 1 ≤ L.length) (hstack : StackShaped L)
    (nodes scans : Nat) {st : SearchStats (List Layer × List Layer)}
    (hcost : searchBestBoundedCostCounts layerZipperStep (minBranches layerZipperStep)
      zipperKept layerZipperFinish nodes scans
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers) = some st) :
    ∃ q, chooseFirstMinState?
        (stateLayerPathsFrom layerZipperStep layerZipperFinish
          ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
      st.best.map (fun p => p.2) = some q.2 := by
  obtain ⟨q, hq, hsearch⟩ :=
    searchBest_normalizeNet_state_eq_selected L hL hstack
  have hlen : 1 ≤ (normalizeNet L).layers.length := by
    rw [normalizeNet_layers L hstack, normalizeLayers_length]
    exact hL
  have hshape : StateShaped (normalizeNet L).layers :=
    stackShaped_stateShaped _ (normalizeNet_layers_stackShaped L hstack)
  have hstate := searchBestBoundedCostCounts_zipper_some_state_eq_searchBest
    (normalizeNet L).layers hlen hshape nodes scans hcost hsearch
  exact ⟨q, hq, by simpa using hstate⟩

/-- zipper 实例上，计数感知解释器的 `filtered` / `deduped` 都不超过 `scanned`。 -/
theorem searchBestStatsCounts_zipper_countsWithin
    (n : Nat) (pre : List Int)
    (s : List Layer × List Layer) (best : Option (List Int × (List Layer × List Layer))) :
    CountsWithinScanned
      (searchBestStatsCounts layerZipperStep (minBranches layerZipperStep)
        zipperKept layerZipperFinish n pre s best) :=
  searchBestStatsCounts_countsWithin layerZipperStep (minBranches layerZipperStep)
    zipperKept layerZipperFinish (fun _ => minBranches_length_le) n pre s best

/-- 计数版根预算搜索在真实 zipper 上成功时，整条统计量（含 `filtered` /
    `deduped`）等于无预算计数解释器的结果。 -/
theorem searchBestBoundedCostCounts_zipper_some_statsCounts
    (L : List Layer) (nodes scans : Nat) {st : SearchStats (List Layer × List Layer)}
    (hcost : searchBestBoundedCostCounts layerZipperStep (minBranches layerZipperStep)
      zipperKept layerZipperFinish nodes scans (L.length - 1) ([], L) = some st) :
    st = searchBestStatsCounts layerZipperStep (minBranches layerZipperStep)
      zipperKept layerZipperFinish (L.length - 1) ([] : List Int) ([], L) none :=
  searchBestBoundedCostCounts_some_statsCounts layerZipperStep (minBranches layerZipperStep)
    zipperKept layerZipperFinish nodes scans (L.length - 1) ([], L) hcost

/-- zipper 上根预算计数搜索成功时，`filtered` / `deduped` 都不越过 `scanned`。 -/
theorem searchBestBoundedCostCounts_zipper_some_countsWithin
    (L : List Layer) (nodes scans : Nat) {st : SearchStats (List Layer × List Layer)}
    (hcost : searchBestBoundedCostCounts layerZipperStep (minBranches layerZipperStep)
      zipperKept layerZipperFinish nodes scans (L.length - 1) ([], L) = some st) :
    CountsWithinScanned st :=
  searchBestBoundedCostCounts_some_countsWithin layerZipperStep (minBranches layerZipperStep)
    zipperKept layerZipperFinish nodes scans (L.length - 1) ([], L)
    (fun _ => minBranches_length_le) hcost

/-- zipper 的 `minBranches` 只保留同一层的候选；在 `ZipperInv` 状态上这些分支
    键等长。 -/
theorem zipperLayerMid_uniform {t : List Layer × List Layer} (ht : ZipperInv t) :
    ∀ c ∈ minBranches layerZipperStep t,
      ∀ c' ∈ minBranches layerZipperStep t, c.1.length = c'.1.length := by
  intro c hc c' hc'
  exact zipper_step_key_lengths ht c (minBranches_subset hc)
    c' (minBranches_subset hc')

/-- `zipperKept` 的每个分支都来自 `minBranches`，因此其层键落在 `mid` 的键表里。 -/
theorem zipperKept_key_mem_mid {t : List Layer × List Layer}
    {c : List Int × (List Layer × List Layer)} (hc : c ∈ zipperKept t) :
    c.1 ∈ (minBranches layerZipperStep t).map (fun q => q.1) := by
  have hmin : c ∈ minBranches layerZipperStep t :=
    dedupBranches_subset (key := zipperFullKey)
      (bs := minBranches layerZipperStep t) hc
  exact List.mem_map.mpr ⟨c, hmin, rfl⟩

/-- `zipperKept` 的子状态仍满足 `ZipperInv`。 -/
theorem zipperKept_inv {t : List Layer × List Layer} (ht : ZipperInv t)
    {c : List Int × (List Layer × List Layer)} (hc : c ∈ zipperKept t) :
    ZipperInv c.2 := by
  apply zipper_step_inv ht c
  exact minBranches_subset
    (dedupBranches_subset (key := zipperFullKey)
      (bs := minBranches layerZipperStep t) hc)

/-- **层下界预算计数版在 zipper 根上成功时，整记录统计等于无预算层下界折叠**。 -/
theorem searchBestBoundedCostCountsLayer_zipper_some_stats
    (L : List Layer) (nodes scans : Nat) {st : SearchStats (List Layer × List Layer)}
    (hcost : searchBestBoundedCostCountsLayer layerZipperStep
      (minBranches layerZipperStep) zipperKept layerZipperFinish nodes scans
      (L.length - 1) ([], L) = some st) :
    st = searchBestStatsCountsLayer layerZipperStep (minBranches layerZipperStep)
      zipperKept layerZipperFinish (L.length - 1) ([] : List Int) ([], L) none :=
  searchBestBoundedCostCountsLayer_some_stats layerZipperStep
    (minBranches layerZipperStep) zipperKept layerZipperFinish nodes scans
    (L.length - 1) ([], L) hcost

/-- **层下界预算计数版在 zipper 根上成功时，选中状态与原 `searchBest` 一致**。
    证明走“预算记录 = 无预算层下界折叠 → 折叠 best = `searchBestLayerKept` →
    带 `ZipperInv` 不变量的根等式 → `searchBest zipperKept` → 原树”这条链。 -/
theorem searchBestBoundedCostCountsLayer_zipper_some_state_eq_searchBest
    (L : List Layer) (hL : 1 ≤ L.length) (hshape : StateShaped L)
    (nodes scans : Nat) {st : SearchStats (List Layer × List Layer)}
    (hcost : searchBestBoundedCostCountsLayer layerZipperStep
      (minBranches layerZipperStep) zipperKept layerZipperFinish nodes scans
      (L.length - 1) ([], L) = some st)
    {q : List Int × (List Layer × List Layer)}
    (hsearch : searchBest layerZipperStep layerZipperFinish
      (L.length - 1) ([], L) = some q) :
    st.best.map (fun p => p.2) = some q.2 := by
  have hroot : ZipperInv ([], L) := by simpa [ZipperInv] using hshape
  have hstats := searchBestBoundedCostCountsLayer_zipper_some_stats L nodes scans hcost
  rw [hstats, searchBestStatsCountsLayer_best_eq]
  rw [searchBestLayerKept_nil_eq_searchBest_of_inv (P := ZipperInv)
    (mid := minBranches layerZipperStep) (kept := zipperKept)
    (finish := layerZipperFinish) (n := L.length - 1) (s := ([], L)) hroot
    (by intro t ht c hc; exact zipperKept_inv ht hc)
    (by intro t ht c₁ hc₁ c₂ hc₂; exact zipperLayerMid_uniform ht c₁ hc₁ c₂ hc₂)
    (by intro t _ht c hc; exact zipperKept_key_mem_mid hc)]
  obtain ⟨qK, hK⟩ := searchBest_zipperKept_some_of_live L hL hshape
  rw [hK]
  simp only [Option.map_some]
  exact congrArg some
    (searchBest_zipperKept_state_eq_searchBest L hL hshape hK hsearch)

/-- **层下界预算计数版成功选中 `normalizeNet` 的规范网**：在栈形输入上，
    返回 `best` 的具体 `(pre, cur)` 落到 `normalizeNet L` 的 first-min 选中网。 -/
theorem searchBestBoundedCostCountsLayer_normalizeNet_some_state_eq_selected
    (L : List Layer) (hL : 1 ≤ L.length) (hstack : StackShaped L)
    (nodes scans : Nat) {st : SearchStats (List Layer × List Layer)}
    (hcost : searchBestBoundedCostCountsLayer layerZipperStep
      (minBranches layerZipperStep) zipperKept layerZipperFinish nodes scans
      ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers) = some st) :
    ∃ q, chooseFirstMinState?
        (stateLayerPathsFrom layerZipperStep layerZipperFinish
          ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
      st.best.map (fun p => p.2) = some q.2 := by
  obtain ⟨q, hq, hsearch⟩ :=
    searchBest_normalizeNet_state_eq_selected L hL hstack
  have hlen : 1 ≤ (normalizeNet L).layers.length := by
    rw [normalizeNet_layers L hstack, normalizeLayers_length]
    exact hL
  have hshape : StateShaped (normalizeNet L).layers :=
    stackShaped_stateShaped _ (normalizeNet_layers_stackShaped L hstack)
  have hstate := searchBestBoundedCostCountsLayer_zipper_some_state_eq_searchBest
    (normalizeNet L).layers hlen hshape nodes scans hcost hsearch
  exact ⟨q, hq, by simpa using hstate⟩

end CostZipper
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: searchBestBoundedCostCounts_zipper_some_state_eq_searchBest
-- @proof-triple negative: searchBestBoundedCost_normalizeNet_some_state_eq_selected
-- @proof-triple hardened: searchBestBoundedCost_zipper_some_state_eq_searchBest
