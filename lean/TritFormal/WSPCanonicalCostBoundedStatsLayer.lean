/-
trit-formal / WSPCanonicalCostBoundedStatsLayer.lean

`WSPCanonicalBoundedStats` 把 `stats.bounded` 计进了单列表（`step`）的统计折叠；
真实的 `search` 是两套列表：`all` 扣扫描、`mid` 是层内过滤后的候选、`kept`
是去重后真正递归的候选，层下界也按 `mid` 的最小键算。本文件承接两列表
**无预算**层下界统计折叠（逐节点预算 DFS 留在 `WSPCanonicalCostBoundedStats`）：

- `searchBestLayerKept`：两列表的层下界早退搜索（五字段，不计数），下界取
  `(mid s).map (·.1)` 的 `keyMin?`，递归仍走 `kept`；
- `searchBestLayerKept_eq_mergeBest`：层下界剪枝不改变结果，仍等于
  `mergeBest best (searchBestPre kept ...)`；剪枝分支里用 `kept ⊆ mid` 的键
  成员关系把 `keyLt_of_layerLower` 逐叶子串起来；
- `searchBestStatsCountsLayer`：与 `searchBestStatsCounts` 同形的统计折叠，
  层下界分支同时给 `pruned` 与 `bounded` 各记 1，展开节点按 `all` / `mid` /
  `kept` 记扫描、`filtered`、`deduped`；
- `searchBestStatsCountsLayer_best_eq`：统计折叠的 `best` 与五字段搜索逐节点
  一致（两条早退条件相同，展开只差旁路计数）；
- `searchBestStatsCountsLayer_nil_best_eq_searchBest`：根调用仍选
  `searchBest kept`；
- `searchBestStatsCountsLayer_bounded_le_pruned` / 根版本：`bounded ≤ pruned`。
-/

import TritFormal.WSPCanonicalBoundedStats
import TritFormal.WSPCanonicalCostSearchBounds
import Init.RCases
import Init.Omega
import Init.NotationExtra

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace CostBoundedStats

open CanonicalKey
open GaugeChoice
open BestSearch
open PrunedSearch
open PrefixSearch
open BoundedSearch
open FuelSearch
open CostSearch
open BoundedStats

/-! ## 1. 两列表层下界搜索（不计数） -/

/-- 两列表的层下界早退搜索：下界取 `mid` 的最小层键，递归走 `kept`。 -/
def searchBestLayerKept {σ : Type} (mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ) → Option (List Int × σ)
  | 0, pre, s, best => mergeBest best (some (pre ++ finish s, s))
  | n + 1, pre, s, best =>
      if pruneNow pre best then best
      else if pruneWithLayer pre ((mid s).map (fun c => c.1)) best then best
      else (kept s).foldl (fun acc c =>
        searchBestLayerKept mid kept finish n (pre ++ c.1) c.2 acc) best

/-- **层下界剪枝不改变结果**：两列表版本仍等于
    `mergeBest best (searchBestPre kept ...)`。剪枝分支里 `kept` 候选的层键都
    不小于 `mid` 的下界，`keyLt_of_layerLower` 逐叶子得到 incumbent 更小。 -/
theorem searchBestLayerKept_eq_mergeBest {σ : Type}
    (mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (hshapeMid : ∀ (t : σ) (c₁ : List Int × σ), c₁ ∈ mid t →
      ∀ (c₂ : List Int × σ), c₂ ∈ mid t → c₁.1.length = c₂.1.length)
    (hkept : ∀ (t : σ) (c : List Int × σ), c ∈ kept t →
      c.1 ∈ (mid t).map (fun q => q.1))
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)) :
    searchBestLayerKept mid kept finish n pre s best =
      mergeBest best (searchBestPre kept finish n pre s) := by
  induction n generalizing pre s best with
  | zero => rfl
  | succ n ih =>
      simp only [searchBestLayerKept]
      by_cases hprune : pruneNow pre best = true
      · rw [ite_eq_left hprune]
        have hsome : ∃ b, best = some b := by
          cases best with
          | none => simp [pruneNow] at hprune
          | some b => exact ⟨b, rfl⟩
        obtain ⟨b, rfl⟩ := hsome
        obtain ⟨htake, hlen⟩ := (prefixPruneExact_eq_true_iff.mp (by simpa [pruneNow] using hprune))
        have hlenEq : (b.1.take pre.length).length = pre.length := by
          simp [List.length_take, Nat.min_eq_left hlen]
        have hb : KeyLt b.1 pre := by
          have happ := KeyLt.append_of_length_eq htake hlenEq (b.1.drop pre.length) []
          simpa using happ
        simp only [searchBestPre]
        let L := (kept s).filterMap (fun c =>
          searchBestPre kept finish n (pre ++ c.1) c.2)
        change some b = mergeBest (some b) (foldBest L)
        have hall : ∀ r ∈ L, KeyLt b.1 r.1 := by
          intro r hr
          rcases List.mem_filterMap.mp hr with ⟨c, _hc, hcdef⟩
          have hpre := searchBestPre_eq_map_prefix kept finish n (pre ++ c.1) c.2
          rw [hpre] at hcdef
          cases hchild : searchBest kept finish n c.2 with
          | none => simp [hchild] at hcdef
          | some x =>
              simp [hchild] at hcdef
              subst hcdef
              exact KeyLt.append_right hb (c.1 ++ x.1)
        cases hfold : foldBest L with
        | none => simp [mergeBest]
        | some q =>
            have hqlt : KeyLt b.1 q.1 := foldBest_key_gt_of_all_gt hall q hfold
            have hfalse : keyLtBool q.1 b.1 = false := by
              cases h : keyLtBool q.1 b.1
              · rfl
              · exact absurd ((keyLtBool_eq_true_iff _ _).mp h) (KeyLt.asymm hqlt)
            simp [mergeBest, hfalse]
      · rw [ite_eq_right hprune]
        by_cases hlay : pruneWithLayer pre ((mid s).map (fun c => c.1)) best = true
        · rw [ite_eq_left hlay]
          have hsome : ∃ b, best = some b := by
            cases best with
            | none => simp [pruneWithLayer] at hlay
            | some b => exact ⟨b, rfl⟩
          obtain ⟨b, rfl⟩ := hsome
          cases hmin : keyMin? ((mid s).map (fun c => c.1)) with
          | none => simp [pruneWithLayer, hmin] at hlay
          | some lb =>
              have hpr : layerLowerPruneExact pre lb b.1 = true := by
                simpa [pruneWithLayer, hmin] using hlay
              obtain ⟨htake, hbestlen, hlt⟩ := layerLowerPruneExact_eq_true_iff.mp hpr
              simp only [searchBestPre]
              let L := (kept s).filterMap (fun c =>
                searchBestPre kept finish n (pre ++ c.1) c.2)
              change some b = mergeBest (some b) (foldBest L)
              have hall : ∀ r ∈ L, KeyLt b.1 r.1 := by
                intro r hr
                rcases List.mem_filterMap.mp hr with ⟨c, hc, hcdef⟩
                rw [searchBestPre_eq_map_prefix kept finish n (pre ++ c.1) c.2] at hcdef
                cases hchild : searchBest kept finish n c.2 with
                | none => simp [hchild] at hcdef
                | some x =>
                    simp [hchild] at hcdef
                    subst hcdef
                    have hmem : c.1 ∈ (mid s).map (fun q => q.1) := hkept s c hc
                    have hbound : ¬ KeyLt c.1 lb := keyMin?_isLowerBound hmin c.1 hmem
                    have hmemlb : lb ∈ (mid s).map (fun q => q.1) := keyMin?_mem hmin
                    rcases List.mem_map.mp hmemlb with ⟨c₀, hc₀, hlb⟩
                    rcases List.mem_map.mp hmem with ⟨c₁, hc₁, hc₁eq⟩
                    have hclen : c.1.length = lb.length := by
                      have hs := hshapeMid s c₁ hc₁ c₀ hc₀
                      rw [hc₁eq, hlb] at hs
                      exact hs
                    have hgoal := keyLt_of_layerLower (suffix := x.1)
                      htake hbestlen hlt hclen hbound
                    simpa [List.append_assoc] using hgoal
              cases hfold : foldBest L with
              | none => simp [mergeBest]
              | some q =>
                  have hqlt : KeyLt b.1 q.1 := foldBest_key_gt_of_all_gt hall q hfold
                  have hfalse : keyLtBool q.1 b.1 = false := by
                    cases h : keyLtBool q.1 b.1
                    · rfl
                    · exact absurd ((keyLtBool_eq_true_iff _ _).mp h) (KeyLt.asymm hqlt)
                  simp [mergeBest, hfalse]
        · rw [ite_eq_right hlay]
          simp only [searchBestPre, ih, foldl_mergeBest_eq_mergeBest_foldBest]

/-- **根调用 = `searchBest kept`**：从空 incumbent、空前缀出发，两列表的层下界
    剪枝不改变选中网。 -/
theorem searchBestLayerKept_nil_eq_searchBest {σ : Type}
    (mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (hshapeMid : ∀ (t : σ) (c₁ : List Int × σ), c₁ ∈ mid t →
      ∀ (c₂ : List Int × σ), c₂ ∈ mid t → c₁.1.length = c₂.1.length)
    (hkept : ∀ (t : σ) (c : List Int × σ), c ∈ kept t →
      c.1 ∈ (mid t).map (fun q => q.1))
    (n : Nat) (s : σ) :
    searchBestLayerKept mid kept finish n [] s none = searchBest kept finish n s := by
  rw [searchBestLayerKept_eq_mergeBest mid kept finish hshapeMid hkept,
    searchBestPre_nil]
  cases searchBest kept finish n s <;> simp [mergeBest]

/-- 带状态不变量的折叠同余：只在 `cs` 的成员上要求逐点相等。 -/
theorem foldl_best_congr_mem {σ α : Type} (cs : List α)
    (f g : Option (List Int × σ) → α → Option (List Int × σ))
    (h : ∀ (b : Option (List Int × σ)) (c : α), c ∈ cs → f b c = g b c)
    (init : Option (List Int × σ)) :
    cs.foldl (fun acc c => f acc c) init = cs.foldl (fun acc c => g acc c) init := by
  induction cs generalizing init with
  | nil => rfl
  | cons c cs ih =>
      simp only [List.foldl_cons]
      rw [h init c List.mem_cons_self]
      exact ih (init := g init c)
        (fun b c' hc' => h b c' (List.mem_cons_of_mem _ hc'))

/-- **带状态不变量的层下界剪枝不改变结果**：只要求在不变式 `P` 成立的状态上
    分支键等长、`kept` 落在 `mid` 中；`kept` 递归保持 `P`。zipper 用它把
    “只在可达形状状态上成立”的条件接进根调用。 -/
theorem searchBestLayerKept_eq_mergeBest_of_inv {σ : Type}
    (P : σ → Prop) (mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ))
    (hP : P s) (hPkept : ∀ (t : σ), P t → ∀ (c : List Int × σ), c ∈ kept t → P c.2)
    (hshapeMid : ∀ (t : σ), P t → ∀ (c₁ : List Int × σ), c₁ ∈ mid t →
      ∀ (c₂ : List Int × σ), c₂ ∈ mid t → c₁.1.length = c₂.1.length)
    (hkept : ∀ (t : σ), P t → ∀ (c : List Int × σ), c ∈ kept t →
      c.1 ∈ (mid t).map (fun q => q.1)) :
    searchBestLayerKept mid kept finish n pre s best =
      mergeBest best (searchBestPre kept finish n pre s) := by
  induction n generalizing pre s best with
  | zero => rfl
  | succ n ih =>
      simp only [searchBestLayerKept]
      by_cases hprune : pruneNow pre best = true
      · rw [ite_eq_left hprune]
        have hsome : ∃ b, best = some b := by
          cases best with
          | none => simp [pruneNow] at hprune
          | some b => exact ⟨b, rfl⟩
        obtain ⟨b, rfl⟩ := hsome
        obtain ⟨htake, hlen⟩ := (prefixPruneExact_eq_true_iff.mp (by simpa [pruneNow] using hprune))
        have hlenEq : (b.1.take pre.length).length = pre.length := by
          simp [List.length_take, Nat.min_eq_left hlen]
        have hb : KeyLt b.1 pre := by
          have happ := KeyLt.append_of_length_eq htake hlenEq (b.1.drop pre.length) []
          simpa using happ
        simp only [searchBestPre]
        let L := (kept s).filterMap (fun c =>
          searchBestPre kept finish n (pre ++ c.1) c.2)
        change some b = mergeBest (some b) (foldBest L)
        have hall : ∀ r ∈ L, KeyLt b.1 r.1 := by
          intro r hr
          rcases List.mem_filterMap.mp hr with ⟨c, _hc, hcdef⟩
          have hpre := searchBestPre_eq_map_prefix kept finish n (pre ++ c.1) c.2
          rw [hpre] at hcdef
          cases hchild : searchBest kept finish n c.2 with
          | none => simp [hchild] at hcdef
          | some x =>
              simp [hchild] at hcdef
              subst hcdef
              exact KeyLt.append_right hb (c.1 ++ x.1)
        cases hfold : foldBest L with
        | none => simp [mergeBest]
        | some q =>
            have hqlt : KeyLt b.1 q.1 := foldBest_key_gt_of_all_gt hall q hfold
            have hfalse : keyLtBool q.1 b.1 = false := by
              cases h : keyLtBool q.1 b.1
              · rfl
              · exact absurd ((keyLtBool_eq_true_iff _ _).mp h) (KeyLt.asymm hqlt)
            simp [mergeBest, hfalse]
      · rw [ite_eq_right hprune]
        by_cases hlay : pruneWithLayer pre ((mid s).map (fun c => c.1)) best = true
        · rw [ite_eq_left hlay]
          have hsome : ∃ b, best = some b := by
            cases best with
            | none => simp [pruneWithLayer] at hlay
            | some b => exact ⟨b, rfl⟩
          obtain ⟨b, rfl⟩ := hsome
          cases hmin : keyMin? ((mid s).map (fun c => c.1)) with
          | none => simp [pruneWithLayer, hmin] at hlay
          | some lb =>
              have hpr : layerLowerPruneExact pre lb b.1 = true := by
                simpa [pruneWithLayer, hmin] using hlay
              obtain ⟨htake, hbestlen, hlt⟩ := layerLowerPruneExact_eq_true_iff.mp hpr
              simp only [searchBestPre]
              let L := (kept s).filterMap (fun c =>
                searchBestPre kept finish n (pre ++ c.1) c.2)
              change some b = mergeBest (some b) (foldBest L)
              have hall : ∀ r ∈ L, KeyLt b.1 r.1 := by
                intro r hr
                rcases List.mem_filterMap.mp hr with ⟨c, hc, hcdef⟩
                rw [searchBestPre_eq_map_prefix kept finish n (pre ++ c.1) c.2] at hcdef
                cases hchild : searchBest kept finish n c.2 with
                | none => simp [hchild] at hcdef
                | some x =>
                    simp [hchild] at hcdef
                    subst hcdef
                    have hmem : c.1 ∈ (mid s).map (fun q => q.1) := hkept s hP c hc
                    have hbound : ¬ KeyLt c.1 lb := keyMin?_isLowerBound hmin c.1 hmem
                    have hmemlb : lb ∈ (mid s).map (fun q => q.1) := keyMin?_mem hmin
                    rcases List.mem_map.mp hmemlb with ⟨c₀, hc₀, hlb⟩
                    rcases List.mem_map.mp hmem with ⟨c₁, hc₁, hc₁eq⟩
                    have hclen : c.1.length = lb.length := by
                      have hs := hshapeMid s hP c₁ hc₁ c₀ hc₀
                      rw [hc₁eq, hlb] at hs
                      exact hs
                    have hgoal := keyLt_of_layerLower (suffix := x.1)
                      htake hbestlen hlt hclen hbound
                    simpa [List.append_assoc] using hgoal
              cases hfold : foldBest L with
              | none => simp [mergeBest]
              | some q =>
                  have hqlt : KeyLt b.1 q.1 := foldBest_key_gt_of_all_gt hall q hfold
                  have hfalse : keyLtBool q.1 b.1 = false := by
                    cases h : keyLtBool q.1 b.1
                    · rfl
                    · exact absurd ((keyLtBool_eq_true_iff _ _).mp h) (KeyLt.asymm hqlt)
                  simp [mergeBest, hfalse]
        · rw [ite_eq_right hlay]
          simp only [searchBestPre]
          rw [← foldl_mergeBest_eq_mergeBest_foldBest]
          exact foldl_best_congr_mem (kept s)
            (fun b c => searchBestLayerKept mid kept finish n (pre ++ c.1) c.2 b)
            (fun b c => mergeBest b (searchBestPre kept finish n (pre ++ c.1) c.2))
            (fun b c hc => ih (pre ++ c.1) c.2 b (hPkept s hP c hc)) best

/-- **带状态不变量的根调用 = `searchBest kept`**。 -/
theorem searchBestLayerKept_nil_eq_searchBest_of_inv {σ : Type}
    (P : σ → Prop) (mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (s : σ) (hP : P s)
    (hPkept : ∀ (t : σ), P t → ∀ (c : List Int × σ), c ∈ kept t → P c.2)
    (hshapeMid : ∀ (t : σ), P t → ∀ (c₁ : List Int × σ), c₁ ∈ mid t →
      ∀ (c₂ : List Int × σ), c₂ ∈ mid t → c₁.1.length = c₂.1.length)
    (hkept : ∀ (t : σ), P t → ∀ (c : List Int × σ), c ∈ kept t →
      c.1 ∈ (mid t).map (fun q => q.1)) :
    searchBestLayerKept mid kept finish n [] s none = searchBest kept finish n s := by
  rw [searchBestLayerKept_eq_mergeBest_of_inv P mid kept finish n [] s none hP hPkept
    hshapeMid hkept,
    searchBestPre_nil]
  cases searchBest kept finish n s <;> simp [mergeBest]

/-! ## 2. 两列表层下界计数折叠 -/

/-- 与 `searchBestStatsCounts` 同形的统计折叠，加层下界早退：下界取 `mid` 的
    最小层键，分支同时给 `pruned` 与 `bounded` 各记 1。 -/
def searchBestStatsCountsLayer {σ : Type} (all mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ) → SearchStats σ
  | 0, pre, s, best =>
      mkStats (mergeBest best (some (pre ++ finish s, s))) 1 0 0 1
  | n + 1, pre, s, best =>
      if pruneNow pre best then
        mkStats best 1 0 1 0
      else if pruneWithLayer pre ((mid s).map (fun c => c.1)) best then
        { mkStats best 1 0 1 0 with bounded := 1 }
      else
        (kept s).foldl (fun acc c =>
          addStatsLayer acc
            (searchBestStatsCountsLayer all mid kept finish n (pre ++ c.1) c.2 acc.best))
          (mkStatsCounts best 1 (all s).length 0 0
            ((all s).length - (mid s).length)
            ((mid s).length - (kept s).length))

/-- 前缀早退命中时，统计量就是 `pruned = 1`、`bounded = 0`。 -/
theorem searchBestStatsCountsLayer_succ_of_prefix {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ))
    (h : pruneNow pre best = true) :
    searchBestStatsCountsLayer all mid kept finish (n + 1) pre s best
      = mkStatsCounts best 1 0 1 0 0 0 := by
  simp only [searchBestStatsCountsLayer]
  rw [ite_eq_left h]
  simp [mkStats, mkStatsCounts]

/-- 层下界早退命中时，`pruned` 与 `bounded` 各记 1。 -/
theorem searchBestStatsCountsLayer_succ_of_layer {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ))
    (hpre : pruneNow pre best = false)
    (hlay : pruneWithLayer pre ((mid s).map (fun c => c.1)) best = true) :
    searchBestStatsCountsLayer all mid kept finish (n + 1) pre s best
      = ({ mkStats best 1 0 1 0 with bounded := 1 } : SearchStats σ) := by
  simp only [searchBestStatsCountsLayer, hpre, Bool.false_eq_true, ite_false]
  rw [ite_eq_left hlay]

/-- 两条早退都不命中时，统计折叠展开成本层 `kept` 候选的 `foldl`。 -/
theorem searchBestStatsCountsLayer_succ_of_fold {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ))
    (hpre : pruneNow pre best = false)
    (hlay : pruneWithLayer pre ((mid s).map (fun c => c.1)) best = false) :
    searchBestStatsCountsLayer all mid kept finish (n + 1) pre s best
      = (kept s).foldl (fun acc c =>
          addStatsLayer acc
            (searchBestStatsCountsLayer all mid kept finish n (pre ++ c.1) c.2 acc.best))
          (mkStatsCounts best 1 (all s).length 0 0
            ((all s).length - (mid s).length)
            ((mid s).length - (kept s).length)) := by
  simp only [searchBestStatsCountsLayer, hpre, hlay, Bool.false_eq_true, ite_false]

/-- 两条 `best` 折叠逐点相等时，整条左折相等。 -/
theorem foldl_best_congr {σ α : Type} (cs : List α)
    (f g : Option (List Int × σ) → α → Option (List Int × σ))
    (h : ∀ (b : Option (List Int × σ)) (c : α), f b c = g b c)
    (init : Option (List Int × σ)) :
    cs.foldl (fun acc c => f acc c) init = cs.foldl (fun acc c => g acc c) init := by
  induction cs generalizing init with
  | nil => rfl
  | cons c cs ih =>
      simp only [List.foldl_cons, h]

/-- **统计折叠不改变选中键/状态**：与五字段两列表搜索的 `best` 逐节点一致。 -/
theorem searchBestStatsCountsLayer_best_eq {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)) :
    (searchBestStatsCountsLayer all mid kept finish n pre s best).best =
      searchBestLayerKept mid kept finish n pre s best := by
  induction n generalizing pre s best with
  | zero => rfl
  | succ n ih =>
      cases hpre : pruneNow pre best with
      | true =>
          rw [searchBestStatsCountsLayer_succ_of_prefix all mid kept finish n pre s best hpre]
          simp [searchBestLayerKept, hpre, mkStatsCounts]
      | false =>
          cases hlay : pruneWithLayer pre ((mid s).map (fun c => c.1)) best with
          | true =>
              rw [searchBestStatsCountsLayer_succ_of_layer all mid kept finish n pre s best
                hpre hlay]
              simp [searchBestLayerKept, hpre, hlay, mkStats]
          | false =>
              rw [searchBestStatsCountsLayer_succ_of_fold all mid kept finish n pre s best
                hpre hlay]
              simp only [searchBestLayerKept, hpre, hlay, Bool.false_eq_true, ite_false]
              rw [foldl_addStatsLayer_best]
              exact foldl_best_congr (kept s)
                (fun b c => (searchBestStatsCountsLayer all mid kept finish n
                  (pre ++ c.1) c.2 b).best)
                (fun b c => searchBestLayerKept mid kept finish n (pre ++ c.1) c.2 b)
                (fun b c => ih (pre ++ c.1) c.2 b) best

/-- 根调用上，统计折叠仍选 `searchBest kept`。 -/
theorem searchBestStatsCountsLayer_nil_best_eq_searchBest {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (hshapeMid : ∀ (t : σ) (c₁ : List Int × σ), c₁ ∈ mid t →
      ∀ (c₂ : List Int × σ), c₂ ∈ mid t → c₁.1.length = c₂.1.length)
    (hkept : ∀ (t : σ) (c : List Int × σ), c ∈ kept t →
      c.1 ∈ (mid t).map (fun q => q.1))
    (n : Nat) (s : σ) :
    (searchBestStatsCountsLayer all mid kept finish n [] s none).best =
      searchBest kept finish n s := by
  rw [searchBestStatsCountsLayer_best_eq,
    searchBestLayerKept_nil_eq_searchBest mid kept finish hshapeMid hkept]

/-! ## 3. `bounded ≤ pruned` -/

/-- **两列表层下界计数不超出前缀剪枝计数**：`bounded` 只在层下界早退分支加 1，
    同分支 `pruned` 也加 1，展开节点两边都不加。 -/
theorem searchBestStatsCountsLayer_bounded_le_pruned {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)) :
    (searchBestStatsCountsLayer all mid kept finish n pre s best).bounded
      ≤ (searchBestStatsCountsLayer all mid kept finish n pre s best).pruned := by
  induction n generalizing pre s best with
  | zero => simp [searchBestStatsCountsLayer]
  | succ n ih =>
      cases hpre : pruneNow pre best with
      | true =>
          rw [searchBestStatsCountsLayer_succ_of_prefix all mid kept finish n pre s best hpre]
          simp [mkStatsCounts]
      | false =>
          cases hlay : pruneWithLayer pre ((mid s).map (fun c => c.1)) best with
          | true =>
              rw [searchBestStatsCountsLayer_succ_of_layer all mid kept finish n pre s best
                hpre hlay]
              simp [mkStats]
          | false =>
              rw [searchBestStatsCountsLayer_succ_of_fold all mid kept finish n pre s best
                hpre hlay]
              apply foldl_addStatsLayer_bounded_le_pruned
              · simp [mkStatsCounts]
              · intro acc c _
                exact ih (pre ++ c.1) c.2 acc.best

/-- 根调用上的计数上界。 -/
theorem searchBestStatsCountsLayer_nil_bounded_le_pruned {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (s : σ) :
    (searchBestStatsCountsLayer all mid kept finish n [] s none).bounded
      ≤ (searchBestStatsCountsLayer all mid kept finish n [] s none).pruned :=
  searchBestStatsCountsLayer_bounded_le_pruned all mid kept finish n [] s none

/-- 见证一：`all` 两个候选、`mid` / `kept` 各一个，incumbent `[2,9]` 的层键
    `[2]` 小于层下界 `[3]`，层下界早退命中；`bounded = pruned = 1`。 -/
theorem searchBestStatsCountsLayer_midLayerPrune_counts :
    (searchBestStatsCountsLayer (fun _ : Bool => [([8], true), ([9], true)])
        (fun _ : Bool => [([3], true)]) (fun _ : Bool => [([3], true)])
        (fun _ => []) 2 [] false (some ([2, 9], true))).bounded = 1 ∧
      (searchBestStatsCountsLayer (fun _ : Bool => [([8], true), ([9], true)])
        (fun _ : Bool => [([3], true)]) (fun _ : Bool => [([3], true)])
        (fun _ => []) 2 [] false (some ([2, 9], true))).pruned = 1 := by
  have hpre : pruneNow [] (some ([2, 9], true)) = false := by decide
  have hlay : pruneWithLayer [] (((fun _ : Bool => [([3], true)]) false).map
      (fun c => c.1)) (some ([2, 9], true)) = true := by decide
  rw [searchBestStatsCountsLayer_succ_of_layer (all := fun _ : Bool => [([8], true), ([9], true)])
    (mid := fun _ : Bool => [([3], true)]) (kept := fun _ : Bool => [([3], true)])
    (finish := fun _ => []) (n := 1) (pre := []) (s := false)
    (best := some ([2, 9], true)) hpre hlay]
  refine ⟨?_, ?_⟩ <;> simp [mkStats]

/-- 见证二：没有 incumbent 时两条早退都不命中，本层 `filtered` / `deduped` /
    `scanned` 按 `all` / `mid` / `kept` 的差记账；`kept = []` 所以不递归。 -/
theorem searchBestStatsCountsLayer_split_counts :
    (searchBestStatsCountsLayer (fun _ : Bool => [([8], true), ([9], true)])
        (fun _ : Bool => [([3], true)]) (fun _ : Bool => [])
        (fun _ => []) 1 [] false none).filtered = 1 ∧
      (searchBestStatsCountsLayer (fun _ : Bool => [([8], true), ([9], true)])
        (fun _ : Bool => [([3], true)]) (fun _ : Bool => [])
        (fun _ => []) 1 [] false none).deduped = 1 ∧
      (searchBestStatsCountsLayer (fun _ : Bool => [([8], true), ([9], true)])
        (fun _ : Bool => [([3], true)]) (fun _ : Bool => [])
        (fun _ => []) 1 [] false none).scanned = 2 ∧
      (searchBestStatsCountsLayer (fun _ : Bool => [([8], true), ([9], true)])
        (fun _ : Bool => [([3], true)]) (fun _ : Bool => [])
        (fun _ => []) 1 [] false none).bounded = 0 := by
  refine ⟨?_, ?_, ?_, ?_⟩ <;> simp [searchBestStatsCountsLayer, pruneNow, pruneWithLayer, mkStatsCounts]

/-- 反例锚点：分裂见证里 `bounded` 计数为 0，不是层下界早退账的 1。 -/
theorem searchBestStatsCountsLayer_split_bounded_ne_one :
    (searchBestStatsCountsLayer (fun _ : Bool => [([8], true), ([9], true)])
        (fun _ : Bool => [([3], true)]) (fun _ : Bool => [])
        (fun _ => []) 1 [] false none).bounded ≠ 1 := by
  simp [searchBestStatsCountsLayer, pruneNow, pruneWithLayer, mkStatsCounts]

end CostBoundedStats
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: searchBestStatsCountsLayer_best_eq
-- @proof-triple negative: searchBestStatsCountsLayer_split_bounded_ne_one
-- @proof-triple hardened: searchBestStatsCountsLayer_bounded_le_pruned
