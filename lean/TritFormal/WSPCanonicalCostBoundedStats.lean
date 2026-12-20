/-
trit-formal / WSPCanonicalCostBoundedStats.lean

`WSPCanonicalBoundedStats` 把 `stats.bounded` 计进了单列表（`step`）的统计折叠；
真实的 `search` 是两套列表：`all` 扣扫描、`mid` 是层内过滤后的候选、`kept`
是去重后真正递归的候选，层下界也按 `mid` 的最小键算。本文件把 `bounded`
接到这条两列表的**无预算**统计折叠：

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
  `searchBest kept`;
- `searchBestStatsCountsLayer_bounded_le_pruned` / 根版本：`bounded ≤ pruned`；
- 逐节点预算版 `searchBestCostCountsLayer` / `searchBestBoundedCostCountsLayer`：
  层下界早退只扣 1 个节点、不扣扫描；成功侧整记录统计等于无预算折叠，
  且剩余预算 = 初始预算 + 已消耗统计（`searchBestCostCountsLayer_some_stats` /
  `_some_used`），根入口有 `searchBestBoundedCostCountsLayer_some_stats`；
- zipper 实例在 `WSPCanonicalCostZipper`：用 `ZipperInv` 不变量把“只在可达形状
  状态上成立”的层键等长条件接进根调用。
-/

import TritFormal.WSPCanonicalBoundedStats
import TritFormal.WSPCanonicalCostSearch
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

/-! ## 4. 层下界接进逐节点预算 DFS -/

/-- 两列表的逐节点预算计数 DFS，带层下界早退：层下界分支只扣 1 个节点，
    不扣扫描（Rust 在 `stats.scanned += layer_all` 之前就返回）；展开节点才扣
    `(all s).length`。 -/
def searchBestCostCountsLayer {σ : Type} (all mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat) :
    Nat → List Int → σ → Nat → Nat → Option (List Int × σ) →
      Option (SearchStats σ × Nat × Nat)
  | 0, pre, s, usedN, usedS, best =>
      if usedN + 1 > nodeCap then none
      else
        some (mkStats (mergeBest best (some (pre ++ finish s, s))) 1 0 0 1,
              usedN + 1, usedS)
  | n + 1, pre, s, usedN, usedS, best =>
      if usedN + 1 > nodeCap then none
      else
        let usedN' := usedN + 1
        if pruneNow pre best then
          some (mkStatsCounts best 1 0 1 0 0 0, usedN', usedS)
        else if pruneWithLayer pre ((mid s).map (fun c => c.1)) best then
          some ({ mkStatsCounts best 1 0 1 0 0 0 with bounded := 1 }, usedN', usedS)
        else
          let cs := kept s
          if usedS + (all s).length > scanCap then none
          else
            let base : SearchStats σ :=
              mkStatsCounts best 1 (all s).length 0 0
                ((all s).length - (mid s).length)
                ((mid s).length - (kept s).length)
            cs.foldl (fun acc c =>
              match acc with
              | none => none
              | some (st, uN, uS) =>
                  match searchBestCostCountsLayer all mid kept finish nodeCap scanCap n
                      (pre ++ c.1) c.2 uN uS st.best with
                  | none => none
                  | some (st', uN', uS') =>
                      some (addStatsLayer st st', uN', uS'))
              (some (base, usedN', usedS + (all s).length))

/-- 五字段兼容视图：把计数版的 `filtered` / `deduped` / `bounded` 擦掉，
    保留节点/扫描预算用量。 -/
def searchBestCostLayer {σ : Type} (all mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat) :
    Nat → List Int → σ → Nat → Nat → Option (List Int × σ) →
      Option (SearchStats σ × Nat × Nat) :=
  fun n pre s usedN usedS best =>
    eraseResult (searchBestCostCountsLayer all mid kept finish nodeCap scanCap
      n pre s usedN usedS best)

/-- 根调用的预算层下界计数搜索：只返回统计量（含 `bounded`）。 -/
def searchBestBoundedCostCountsLayer {σ : Type} (all mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodes scans n : Nat) (s : σ) : Option (SearchStats σ) :=
  (searchBestCostCountsLayer all mid kept finish nodes scans n [] s 0 0 none).map
    (fun r => r.1)

/-- 根调用的五字段预算层下界搜索。 -/
def searchBestBoundedCostLayer {σ : Type} (all mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodes scans n : Nat) (s : σ) : Option (SearchStats σ) :=
  (searchBestCostLayer all mid kept finish nodes scans n [] s 0 0 none).map
    (fun r => r.1)

/-- `eraseCounts` 幂等：五字段视图再擦一次计数不变。 -/
@[simp] theorem eraseCounts_idem {σ : Type} (st : SearchStats σ) :
    eraseCounts (eraseCounts st) = eraseCounts st := by
  cases st
  rfl

/-- `eraseResult` 幂等：五字段视图再擦一次计数不变。 -/
@[simp] theorem eraseResult_eraseResult {σ : Type} :
    ∀ (o : Option (SearchStats σ × Nat × Nat)),
      eraseResult (eraseResult o) = eraseResult o
  | none => rfl
  | some (st, uN, uS) => by simp [eraseResult]

/-- 计数版预算搜索擦掉计数后，就是五字段预算层下界搜索。 -/
theorem eraseResult_searchBestCostCountsLayer {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) (n : Nat) (pre : List Int) (s : σ)
    (usedN usedS : Nat) (best : Option (List Int × σ)) :
    eraseResult (searchBestCostCountsLayer all mid kept finish nodeCap scanCap
      n pre s usedN usedS best)
      = searchBestCostLayer all mid kept finish nodeCap scanCap
        n pre s usedN usedS best := rfl

/-- 节点预算已超时，预算版返回 `none`。 -/
theorem searchBestCostCountsLayer_succ_of_nodeCap {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int) (s : σ)
    (usedN usedS : Nat) (best : Option (List Int × σ))
    (hn : usedN + 1 > nodeCap) :
    searchBestCostCountsLayer all mid kept finish nodeCap scanCap
      (n + 1) pre s usedN usedS best = none := by
  simp [searchBestCostCountsLayer, hn]

/-- 前缀早退：只扣 1 个节点，不扣扫描。 -/
theorem searchBestCostCountsLayer_succ_of_prefix {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int) (s : σ)
    (usedN usedS : Nat) (best : Option (List Int × σ))
    (hn : ¬ usedN + 1 > nodeCap)
    (hpre : pruneNow pre best = true) :
    searchBestCostCountsLayer all mid kept finish nodeCap scanCap
      (n + 1) pre s usedN usedS best
      = some (mkStatsCounts best 1 0 1 0 0 0, usedN + 1, usedS) := by
  simp [searchBestCostCountsLayer, hn, hpre]

/-- 层下界早退：与 Rust 一致，`pruned` / `bounded` 各加 1，**只扣节点、不扣扫描**。 -/
theorem searchBestCostCountsLayer_succ_of_layer {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int) (s : σ)
    (usedN usedS : Nat) (best : Option (List Int × σ))
    (hn : ¬ usedN + 1 > nodeCap)
    (hpre : pruneNow pre best = false)
    (hlay : pruneWithLayer pre ((mid s).map (fun c => c.1)) best = true) :
    searchBestCostCountsLayer all mid kept finish nodeCap scanCap
      (n + 1) pre s usedN usedS best
      = some ({ mkStatsCounts best 1 0 1 0 0 0 with bounded := 1 },
          usedN + 1, usedS) := by
  simp [searchBestCostCountsLayer, hn, hpre, hlay]

/-- 两条早退都不命中、扫描预算够：展开成本层 `kept` 的折叠。 -/
theorem searchBestCostCountsLayer_succ_of_fold {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int) (s : σ)
    (usedN usedS : Nat) (best : Option (List Int × σ))
    (hn : ¬ usedN + 1 > nodeCap)
    (hpre : pruneNow pre best = false)
    (hlay : pruneWithLayer pre ((mid s).map (fun c => c.1)) best = false)
    (hs : ¬ usedS + (all s).length > scanCap) :
    searchBestCostCountsLayer all mid kept finish nodeCap scanCap
      (n + 1) pre s usedN usedS best
      = let base : SearchStats σ :=
          mkStatsCounts best 1 (all s).length 0 0
            ((all s).length - (mid s).length)
            ((mid s).length - (kept s).length)
        (kept s).foldl (fun acc c =>
          match acc with
          | none => none
          | some (st, uN, uS) =>
              match searchBestCostCountsLayer all mid kept finish nodeCap scanCap n
                  (pre ++ c.1) c.2 uN uS st.best with
              | none => none
              | some (st', uN', uS') =>
                  some (addStatsLayer st st', uN', uS'))
          (some (base, usedN + 1, usedS + (all s).length)) := by
  simp [searchBestCostCountsLayer, hn, hpre, hlay, hs]

/-- `addStatsLayer` 版本的折叠不变量：每步在累加器上加上同形子节点统计量。 -/
theorem fold_addStatsLayer_inv {α σ : Type}
    (G : Option (List Int × σ) → α → SearchStats σ) :
    ∀ (cs : List α) (init : SearchStats σ) (uN uS : Nat)
      {st : SearchStats σ} {uN' uS' : Nat},
      (∃ f : Option (SearchStats σ × Nat × Nat) → α →
          Option (SearchStats σ × Nat × Nat),
        cs.foldl f (some (init, uN, uS)) = some (st, uN', uS') ∧
        (∀ c, f none c = none) ∧
        (∀ (st : SearchStats σ) (uN uS : Nat) (c : α),
          f (some (st, uN, uS)) c ≠ none →
          ∃ uN' uS', f (some (st, uN, uS)) c
            = some (addStatsLayer st (G st.best c), uN', uS'))) →
      st = cs.foldl (fun acc c => addStatsLayer acc (G acc.best c)) init := by
  intro cs
  induction cs with
  | nil =>
      intro init uN uS st uN' uS' h
      obtain ⟨f, hfold, -, -⟩ := h
      simp only [List.foldl_nil, Option.some.injEq, Prod.mk.injEq] at hfold
      rcases hfold with ⟨rfl, rfl, rfl⟩
      rfl
  | cons a cs ih =>
      intro init uN uS st uN' uS' h
      obtain ⟨f, hfold, hnone, hsome⟩ := h
      simp only [List.foldl_cons] at hfold
      by_cases hstep : f (some (init, uN, uS)) a = none
      · rw [hstep] at hfold
        rw [foldl_none_of_step f hnone cs] at hfold
        cases hfold
      · obtain ⟨uN1, uS1, hstep'⟩ := hsome init uN uS a hstep
        rw [hstep'] at hfold
        have htail := ih (addStatsLayer init (G init.best a)) uN1 uS1
          ⟨f, hfold, hnone, hsome⟩
        simpa only [List.foldl_cons] using htail

/-- **成功侧统计精确性**：预算版层下界搜索返回的整条 `SearchStats`（含
    `filtered` / `deduped` / `bounded`）等于无预算 `searchBestStatsCountsLayer`。 -/
theorem searchBestCostCountsLayer_some_stats {σ : Type}
    (all mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestCostCountsLayer all mid kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      st = searchBestStatsCountsLayer all mid kept finish n pre s best := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestCostCountsLayer] at h
      split at h
      · cases h
      · simp only [Option.some.injEq, Prod.mk.injEq] at h
        rcases h with ⟨rfl, rfl, rfl⟩
        simp [searchBestStatsCountsLayer]
  | succ n ih =>
      intro pre s usedN usedS best st uN uS h
      by_cases hn : usedN + 1 > nodeCap
      · rw [searchBestCostCountsLayer_succ_of_nodeCap all mid kept finish nodeCap
          scanCap n pre s usedN usedS best hn] at h
        cases h
      · by_cases hpre : pruneNow pre best = true
        · rw [searchBestCostCountsLayer_succ_of_prefix all mid kept finish nodeCap
            scanCap n pre s usedN usedS best hn hpre] at h
          simp only [Option.some.injEq, Prod.mk.injEq] at h
          rcases h with ⟨rfl, rfl, rfl⟩
          simp [searchBestStatsCountsLayer, hpre, mkStats, mkStatsCounts]
        · have hpf : pruneNow pre best = false := by simpa using hpre
          by_cases hlay : pruneWithLayer pre ((mid s).map (fun c => c.1)) best = true
          · rw [searchBestCostCountsLayer_succ_of_layer all mid kept finish nodeCap
              scanCap n pre s usedN usedS best hn hpf hlay] at h
            simp only [Option.some.injEq, Prod.mk.injEq] at h
            rcases h with ⟨rfl, rfl, rfl⟩
            simp [searchBestStatsCountsLayer, hpf, hlay, mkStats, mkStatsCounts]
          · have hlf : pruneWithLayer pre ((mid s).map (fun c => c.1)) best = false := by
              simpa using hlay
            by_cases hs : usedS + (all s).length > scanCap
            · simp [searchBestCostCountsLayer, hn, hpf, hlf, hs] at h
            · have hsf : ¬ usedS + (all s).length > scanCap := hs
              rw [searchBestCostCountsLayer_succ_of_fold all mid kept finish nodeCap
                scanCap n pre s usedN usedS best hn hpf hlf hsf] at h
              let base : SearchStats σ :=
                mkStatsCounts best 1 (all s).length 0 0
                  ((all s).length - (mid s).length)
                  ((mid s).length - (kept s).length)
              have hfold : (kept s).foldl (fun acc c =>
                    match acc with
                    | none => none
                    | some (st, uN, uS) =>
                        match searchBestCostCountsLayer all mid kept finish nodeCap scanCap n
                            (pre ++ c.1) c.2 uN uS st.best with
                        | none => none
                        | some (st', uN', uS') =>
                            some (addStatsLayer st st', uN', uS'))
                    (some (base, usedN + 1, usedS + (all s).length)) =
                  some (st, uN, uS) := by
                simpa [base] using h
              have hstats : st = (kept s).foldl (fun acc c =>
                    addStatsLayer acc
                      (searchBestStatsCountsLayer all mid kept finish n
                        (pre ++ c.1) c.2 acc.best)) base := by
                refine fold_addStatsLayer_inv (G := fun (best : Option (List Int × σ))
                  (c : List Int × σ) =>
                  searchBestStatsCountsLayer all mid kept finish n (pre ++ c.1) c.2 best)
                  (cs := kept s) (init := base)
                  (uN := usedN + 1) (uS := usedS + (all s).length)
                  (uN' := uN) (uS' := uS) ?_
                refine ⟨_, hfold, ?_, ?_⟩
                · intro c
                  rfl
                · intro st uN uS c hne
                  cases hc : searchBestCostCountsLayer all mid kept finish nodeCap scanCap n
                      (pre ++ c.1) c.2 uN uS st.best with
                  | none => exact absurd (by simp [hc]) hne
                  | some r =>
                      obtain ⟨st', uN', uS'⟩ := r
                      have hst := ih (pre ++ c.1) c.2 uN uS st.best hc
                      exact ⟨uN', uS', by simp [hc, addStatsLayer, hst]⟩
              simpa [searchBestStatsCountsLayer, hpf, hlf, base] using hstats

/-- **根预算层下界搜索成功时的整记录统计**：返回的 `SearchStats` 等于无预算
    层下界计数折叠；因此 `bounded` / `filtered` / `deduped` 都保留。 -/
theorem searchBestBoundedCostCountsLayer_some_stats {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) {st : SearchStats σ}
    (h : searchBestBoundedCostCountsLayer all mid kept finish nodes scans n s = some st) :
    st = searchBestStatsCountsLayer all mid kept finish n [] s none := by
  unfold searchBestBoundedCostCountsLayer at h
  cases hf : searchBestCostCountsLayer all mid kept finish nodes scans n [] s 0 0 none with
  | none => simp [hf] at h
  | some r =>
      obtain ⟨st', uN, uS⟩ := r
      simp [hf] at h
      subst h
      exact searchBestCostCountsLayer_some_stats all mid kept finish nodes scans
        n [] s 0 0 none hf

/-- 通用折叠的预算守恒：每步只把子节点的 `nodes` / `scanned` 加进统计量，
    且返回值里的剩余预算按同一差额递减。 -/
theorem fold_some_used_of_step {α σ : Type}
    (step : Option (SearchStats σ × Nat × Nat) → α →
      Option (SearchStats σ × Nat × Nat))
    (hnone : ∀ c, step none c = none)
    (hstep : ∀ (st : SearchStats σ) (uN uS : Nat) (c : α)
      {st' : SearchStats σ} {uN' uS' : Nat},
      step (some (st, uN, uS)) c = some (st', uN', uS') →
      uN' + st.nodes = uN + st'.nodes ∧
        uS' + st.scanned = uS + st'.scanned) :
    ∀ (cs : List α) (init : SearchStats σ) (uN uS : Nat)
      {st : SearchStats σ} {uN' uS' : Nat},
      cs.foldl step (some (init, uN, uS)) = some (st, uN', uS') →
      uN' + init.nodes = uN + st.nodes ∧
        uS' + init.scanned = uS + st.scanned := by
  intro cs
  induction cs with
  | nil =>
      intro init uN uS st uN' uS' h
      simp only [List.foldl_nil, Option.some.injEq, Prod.mk.injEq] at h
      rcases h with ⟨rfl, rfl, rfl⟩
      simp
  | cons c cs ih =>
      intro init uN uS st uN' uS' h
      simp only [List.foldl_cons] at h
      cases hc : step (some (init, uN, uS)) c with
      | none =>
          rw [hc] at h
          rw [foldl_none_of_step step hnone cs] at h
          cases h
      | some r =>
          obtain ⟨st1, uN1, uS1⟩ := r
          rw [hc] at h
          have h1 := hstep init uN uS c hc
          have htail := ih st1 uN1 uS1 h
          constructor <;> omega

/-- **预算守恒**：预算版层下界搜索成功时，返回的剩余节点/扫描预算等于初始
    预算加已消耗统计量。层下界分支只消耗 1 个节点，扫描不变。 -/
theorem searchBestCostCountsLayer_some_used {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestCostCountsLayer all mid kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      uN = usedN + st.nodes ∧ uS = usedS + st.scanned := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestCostCountsLayer] at h
      split at h
      · cases h
      · simp only [Option.some.injEq, Prod.mk.injEq] at h
        rcases h with ⟨rfl, rfl, rfl⟩
        simp
  | succ n ih =>
      intro pre s usedN usedS best st uN uS h
      by_cases hn : usedN + 1 > nodeCap
      · rw [searchBestCostCountsLayer_succ_of_nodeCap all mid kept finish nodeCap
          scanCap n pre s usedN usedS best hn] at h
        cases h
      · by_cases hpre : pruneNow pre best = true
        · rw [searchBestCostCountsLayer_succ_of_prefix all mid kept finish nodeCap
            scanCap n pre s usedN usedS best hn hpre] at h
          simp only [Option.some.injEq, Prod.mk.injEq] at h
          rcases h with ⟨rfl, rfl, rfl⟩
          simp [mkStatsCounts]
        · have hpf : pruneNow pre best = false := by simpa using hpre
          by_cases hlay : pruneWithLayer pre ((mid s).map (fun c => c.1)) best = true
          · rw [searchBestCostCountsLayer_succ_of_layer all mid kept finish nodeCap
              scanCap n pre s usedN usedS best hn hpf hlay] at h
            simp only [Option.some.injEq, Prod.mk.injEq] at h
            rcases h with ⟨rfl, rfl, rfl⟩
            simp [mkStatsCounts]
          · have hlf : pruneWithLayer pre ((mid s).map (fun c => c.1)) best = false := by
              simpa using hlay
            by_cases hs : usedS + (all s).length > scanCap
            · simp [searchBestCostCountsLayer, hn, hpf, hlf, hs] at h
            · have hsf : ¬ usedS + (all s).length > scanCap := hs
              rw [searchBestCostCountsLayer_succ_of_fold all mid kept finish nodeCap
                scanCap n pre s usedN usedS best hn hpf hlf hsf] at h
              let base : SearchStats σ :=
                mkStatsCounts best 1 (all s).length 0 0
                  ((all s).length - (mid s).length)
                  ((mid s).length - (kept s).length)
              let step : Option (SearchStats σ × Nat × Nat) → List Int × σ →
                  Option (SearchStats σ × Nat × Nat) :=
                fun acc c =>
                  match acc with
                  | none => none
                  | some (st, uN, uS) =>
                      match searchBestCostCountsLayer all mid kept finish nodeCap scanCap n
                          (pre ++ c.1) c.2 uN uS st.best with
                      | none => none
                      | some (st', uN', uS') =>
                          some (addStatsLayer st st', uN', uS')
              have hfold : (kept s).foldl step
                    (some (base, usedN + 1, usedS + (all s).length)) =
                  some (st, uN, uS) := by
                simpa [step, base] using h
              have hused : uN = usedN + st.nodes ∧ uS = usedS + st.scanned := by
                have hstepAux : ∀ (st : SearchStats σ) (uN uS : Nat) (c : List Int × σ)
                    {st' : SearchStats σ} {uN' uS' : Nat},
                    step (some (st, uN, uS)) c = some (st', uN', uS') →
                    uN' + st.nodes = uN + st'.nodes ∧
                      uS' + st.scanned = uS + st'.scanned := by
                  intro st uN uS c st' uN' uS' hstep
                  dsimp only [step] at hstep
                  split at hstep
                  · cases hstep
                  · rename_i stc uNc uSc hchild
                    simp only [Option.some.injEq, Prod.mk.injEq] at hstep
                    rcases hstep with ⟨rfl, rfl, rfl⟩
                    have hrec := ih (pre ++ c.1) c.2 uN uS st.best hchild
                    obtain ⟨hrecN, hrecS⟩ := hrec
                    simp only [addStatsLayer]
                    constructor <;> omega
                have hgen := fold_some_used_of_step step (by intro c; rfl) hstepAux
                  (cs := kept s) (init := base) (uN := usedN + 1)
                  (uS := usedS + (all s).length) (uN' := uN) (uS' := uS) hfold
                obtain ⟨hgenN, hgenS⟩ := hgen
                simp only [base, mkStatsCounts] at hgenN hgenS
                constructor <;> omega
              exact hused

end CostBoundedStats
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: searchBestLayerKept_eq_mergeBest_of_inv
-- @proof-triple negative: searchBestCostCountsLayer_succ_of_prefix
-- @proof-triple hardened: searchBestStatsCountsLayer_bounded_le_pruned
