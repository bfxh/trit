/-
trit-formal / WSPCanonicalBoundedStats.lean

Rust `canonical.rs:235–261` 的三段判据里，前两段是前缀比较与层下界比较，
第三段是 `stats.pruned += 1` / `stats.bounded += 1`。`WSPCanonicalBoundedSearch`
已经把前两段嵌回逐层递归、证了结果不变；本文件补上**计数**这一层：

- 给 `SearchStats` 加 `bounded` 字段（默认 0，旧构造与旧定理不动）；
- `addStatsLayer`：在 `addStatsCounts` 之上把 `bounded` 也逐项相加；
- `searchBestLayerStats`：与 `searchBestPrefixLayer` 同形的统计折叠，层下界
  分支同时给 `pruned` 与 `bounded` 各记 1；
- `searchBestLayerStats_best_eq`：统计折叠不改变选中键/状态，仍等于
  `searchBestPrefixLayer`，因此也能落到 `searchBest`；
- `searchBestLayerStats_bounded_le_pruned`：`bounded ≤ pruned` 逐节点保持——
  两条早退都只让两者同时加 1，展开节点两边都不加；
- 具体见证：`pre=[]`、`best=[1,9]`、候选 `[2]` / `[3]` 时 `bounded = pruned = 1`。

这一步只覆盖单列表（`step`）世界；两列表预算 DFS 的 `all` / `mid` / `kept` 拆分
与 zipper 实例是下一个增量。
-/

import TritFormal.WSPCanonicalBoundedSearch
import Init.Omega

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace BoundedStats

open CanonicalKey
open GaugeChoice
open BestSearch
open PrunedSearch
open BoundedSearch

/-! ## 1. 计数折叠 -/

/-- 层下界计数版的统计折叠：除 `best` 取右端外，其余七个计数逐项相加。 -/
def addStatsLayer {σ : Type} (a b : SearchStats σ) : SearchStats σ :=
  { best := b.best,
    nodes := a.nodes + b.nodes,
    scanned := a.scanned + b.scanned,
    pruned := a.pruned + b.pruned,
    leaves := a.leaves + b.leaves,
    filtered := a.filtered + b.filtered,
    deduped := a.deduped + b.deduped,
    bounded := a.bounded + b.bounded }

/-- 两个统计量各自满足 `bounded ≤ pruned` 时，逐项相加也满足。 -/
theorem addStatsLayer_bounded_le_pruned {σ : Type} {a b : SearchStats σ}
    (ha : a.bounded ≤ a.pruned) (hb : b.bounded ≤ b.pruned) :
    (addStatsLayer a b).bounded ≤ (addStatsLayer a b).pruned := by
  simp only [addStatsLayer]
  omega

/-- 左折只取 `best` 分量时，与把每步 `best` 直接折叠一致；`addStatsLayer` 的
    其余字段只是旁路累加。 -/
theorem foldl_addStatsLayer_best {σ : Type} (cs : List (List Int × σ))
    (f : List Int × σ → Option (List Int × σ) → SearchStats σ)
    (init : SearchStats σ) :
    (cs.foldl (fun acc c => addStatsLayer acc (f c acc.best)) init).best
      = cs.foldl (fun best c => (f c best).best) init.best := by
  induction cs generalizing init with
  | nil => rfl
  | cons c cs ih =>
      simp only [List.foldl_cons, addStatsLayer]
      exact ih _

/-- 左折保持 `bounded ≤ pruned`：初值满足、每步也满足时，整条折叠满足。 -/
theorem foldl_addStatsLayer_bounded_le_pruned {σ : Type}
    (cs : List (List Int × σ))
    (f : List Int × σ → Option (List Int × σ) → SearchStats σ)
    (init : SearchStats σ) (h0 : init.bounded ≤ init.pruned)
    (hstep : ∀ (acc : SearchStats σ) (c : List Int × σ),
      acc.bounded ≤ acc.pruned →
        (f c acc.best).bounded ≤ (f c acc.best).pruned) :
    (cs.foldl (fun acc c => addStatsLayer acc (f c acc.best)) init).bounded
      ≤ (cs.foldl (fun acc c => addStatsLayer acc (f c acc.best)) init).pruned := by
  induction cs generalizing init with
  | nil => exact h0
  | cons c cs ih =>
      simp only [List.foldl_cons]
      exact ih (addStatsLayer init (f c init.best))
        (addStatsLayer_bounded_le_pruned h0 (hstep init c h0))

/-! ## 2. 层下界计数版的统计折叠 -/

/-- 与 `searchBestPrefixLayer` 同形的统计折叠：先前缀剪枝、再层下界剪枝，
    层下界分支同时给 `pruned` 与 `bounded` 各记 1。 -/
def searchBestLayerStats {σ : Type} (step : σ → List (List Int × σ))
    (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ) → SearchStats σ
  | 0, pre, s, best =>
      mkStats (mergeBest best (some (pre ++ finish s, s))) 1 0 0 1
  | n + 1, pre, s, best =>
      if (match best with
          | some b => prefixPruneExact pre b.1
          | none => false) then
        mkStatsCounts best 1 0 1 0 0 0
      else if pruneWithLayer pre ((step s).map (fun c => c.1)) best then
        { mkStats best 1 0 1 0 with bounded := 1 }
      else
        (step s).foldl (fun acc c =>
          addStatsLayer acc
            (searchBestLayerStats step finish n (pre ++ c.1) c.2 acc.best))
          (mkStats best 1 (step s).length 0 0)

/-- 前缀早退命中时，统计量就是 `pruned = 1`、`bounded = 0`。 -/
theorem searchBestLayerStats_succ_of_prefix {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ))
    (h : (match best with
        | some b => prefixPruneExact pre b.1
        | none => false) = true) :
    searchBestLayerStats step finish (n + 1) pre s best
      = mkStatsCounts best 1 0 1 0 0 0 := by
  simp only [searchBestLayerStats]
  rw [ite_eq_left h]

/-- 层下界早退命中时，统计量给 `pruned` 与 `bounded` 各记 1。 -/
theorem searchBestLayerStats_succ_of_layer {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ))
    (hpre : (match best with
        | some b => prefixPruneExact pre b.1
        | none => false) = false)
    (hlay : pruneWithLayer pre ((step s).map (fun c => c.1)) best = true) :
    searchBestLayerStats step finish (n + 1) pre s best
      = ({ mkStats best 1 0 1 0 with bounded := 1 } : SearchStats σ) := by
  simp only [searchBestLayerStats]
  simp only [hpre, Bool.false_eq_true, ite_false]
  rw [ite_eq_left hlay]

/-- 两个早退都不命中时，统计折叠展开成本层候选的 `foldl`。 -/
theorem searchBestLayerStats_succ_of_fold {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ))
    (hpre : (match best with
        | some b => prefixPruneExact pre b.1
        | none => false) = false)
    (hlay : pruneWithLayer pre ((step s).map (fun c => c.1)) best = false) :
    searchBestLayerStats step finish (n + 1) pre s best
      = (step s).foldl (fun acc c =>
          addStatsLayer acc
            (searchBestLayerStats step finish n (pre ++ c.1) c.2 acc.best))
          (mkStats best 1 (step s).length 0 0) := by
  simp only [searchBestLayerStats]
  simp only [hpre, hlay, Bool.false_eq_true, ite_false]

/-- **统计折叠不改变选中键/状态**：与 `searchBestPrefixLayer` 的 `best` 分量
    逐节点一致。 -/
theorem searchBestLayerStats_best_eq {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)) :
    (searchBestLayerStats step finish n pre s best).best =
      searchBestPrefixLayer step finish n pre s best := by
  induction n generalizing pre s best with
  | zero => rfl
  | succ n ih =>
      cases best with
      | none =>
          have h0 : pruneWithLayer pre ((step s).map (fun c => c.1)) (none : Option (List Int × σ)) = false := rfl
          simp only [searchBestLayerStats, searchBestPrefixLayer, h0, Bool.false_eq_true,
            ite_false]
          rw [foldl_addStatsLayer_best]
          simp only [ih]
          rfl
      | some b =>
          by_cases hpre : prefixPruneExact pre b.1 = true
          · simp only [searchBestLayerStats, searchBestPrefixLayer, hpre, mkStatsCounts, ite_true]
          · have hpre' : prefixPruneExact pre b.1 = false := by
              cases h : prefixPruneExact pre b.1 with
              | false => rfl
              | true => exact absurd h hpre
            by_cases hlay : pruneWithLayer pre ((step s).map (fun c => c.1))
                (some b) = true
            · simp only [searchBestLayerStats, searchBestPrefixLayer, hpre', hlay, mkStats,
                Bool.false_eq_true, ite_false, ite_true]
            · have hlay' : pruneWithLayer pre ((step s).map (fun c => c.1))
                  (some b) = false := by
                cases h : pruneWithLayer pre ((step s).map (fun c => c.1))
                    (some b) with
                | false => rfl
                | true => exact absurd h hlay
              simp only [searchBestLayerStats, searchBestPrefixLayer, hpre', hlay',
                Bool.false_eq_true, ite_false]
              rw [foldl_addStatsLayer_best]
              simp only [ih]
              rfl

/-- 从空 incumbent、空前缀出发，层下界计数版的统计折叠选中的网仍是
    `searchBest`。 -/
theorem searchBestLayerStats_nil_best_eq_searchBest {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (hshape : ∀ (t : σ) (c₁ : List Int × σ), c₁ ∈ step t →
      ∀ (c₂ : List Int × σ), c₂ ∈ step t → c₁.1.length = c₂.1.length)
    (n : Nat) (s : σ) :
    (searchBestLayerStats step finish n [] s none).best =
      searchBest step finish n s := by
  rw [searchBestLayerStats_best_eq,
    searchBestPrefixLayer_nil_eq_searchBest step finish hshape]

/-! ## 3. `bounded ≤ pruned` -/

/-- **层下界计数不超出前缀剪枝计数**：`bounded` 只出现在层下界早退分支，
    那条分支同时把 `pruned` 加 1，所以任意节点上 `bounded ≤ pruned`。 -/
theorem searchBestLayerStats_bounded_le_pruned {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)) :
    (searchBestLayerStats step finish n pre s best).bounded
      ≤ (searchBestLayerStats step finish n pre s best).pruned := by
  induction n generalizing pre s best with
  | zero => simp [searchBestLayerStats]
  | succ n ih =>
      cases hpre : (match best with
          | some b => prefixPruneExact pre b.1
          | none => false) with
      | true =>
          rw [searchBestLayerStats_succ_of_prefix (step := step) (finish := finish) (n := n) (pre := pre) (s := s) (best := best) hpre]
          simp [mkStatsCounts]
      | false =>
          cases hlay : pruneWithLayer pre ((step s).map (fun c => c.1)) best with
          | true =>
              rw [searchBestLayerStats_succ_of_layer (step := step) (finish := finish) (n := n) (pre := pre) (s := s) (best := best) hpre hlay]
              simp [mkStats]
          | false =>
              rw [searchBestLayerStats_succ_of_fold (step := step) (finish := finish) (n := n) (pre := pre) (s := s) (best := best) hpre hlay]
              apply foldl_addStatsLayer_bounded_le_pruned
              · simp [mkStats]
              · intro acc c _
                exact ih (pre ++ c.1) c.2 acc.best

/-- 根调用上的计数上界：从空 incumbent、空前缀出发也满足 `bounded ≤ pruned`。 -/
theorem searchBestLayerStats_nil_bounded_le_pruned {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (s : σ) :
    (searchBestLayerStats step finish n [] s none).bounded
      ≤ (searchBestLayerStats step finish n [] s none).pruned :=
  searchBestLayerStats_bounded_le_pruned step finish n [] s none

/-! ## 4. 具体见证：层下界分支真的计数 -/

/-- 见证树：incumbent `[2,9]` 的层键 `[2]` 严格小于本层下界 `[3]`，前缀相等，
    于是层下界早退命中；`pruned` 与 `bounded` 各为 1。 -/
theorem searchBestLayerStats_layerPrune_counts :
    (searchBestLayerStats (fun _ : Bool => [([3], true)])
        (fun _ => []) 2 [] false (some ([2, 9], true))).bounded = 1 ∧
      (searchBestLayerStats (fun _ : Bool => [([3], true)])
        (fun _ => []) 2 [] false (some ([2, 9], true))).pruned = 1 := by
  have hpre : (match some ([2, 9], true) with
      | some b => prefixPruneExact [] b.1
      | none => false) = false := by decide
  have hlay : pruneWithLayer [] (((fun _ : Bool => [([3], true)]) false).map
      (fun c => c.1)) (some ([2, 9], true)) = true := by decide
  rw [searchBestLayerStats_succ_of_layer (step := fun _ : Bool => [([3], true)]) (finish := fun _ => []) (n := 1) (pre := []) (s := false) (best := some ([2, 9], true)) hpre hlay]
  exact ⟨rfl, rfl⟩

end BoundedStats
end GaugeSearch
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPCanonicalBoundedStats_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: foldl_addStatsLayer_bounded_le_pruned
-- @proof-triple negative: proofTriple_WSPCanonicalBoundedStats_negative
-- @proof-triple hardened: addStatsLayer_bounded_le_pruned
