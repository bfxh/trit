/-
trit-formal / WSPCanonicalBoundedSearch.lean

Rust `search` 的第二条早退（`canonical.rs:256–259`）：

```text
prefix = net_key_layers(net, layer);
if prefix.cmp(best_key[..prefix.len]) == Equal         // 已完成层键相等
    && layer < hidden                                  // 不是叶子层
    && layer_choices <= LOOKAHEAD_MAX_CHOICES:         // 候选不多，算下界划算
  best_layer = layer_key(best_net.layer(layer));
  if min_layer_key(net.layer(layer), rows, choices) > best_layer:
    stats.pruned += 1; stats.bounded += 1; return Ok(());  // 整棵子树剪掉
```

`WSPCanonicalPrefix.PruneAt.byLower` 已把这条早退写成抽象证书
（`Subtree.layer_lower_prune`），但嵌回逐层递归时缺一块：`pruneNow` 只有扁平的
已完成前缀 `pre`，拿不到 incumbent 在当前层的键。Rust 从 `best_net` 里单独取
`best_layer`；而在形状一致（incumbent 与当前节点同深、同层键等长）时，
`best_layer` 就是 incumbent 整键在 `pre.length` 之后等长的一段——不必真的把
`Net` 塞进 incumbent。

本文件把这条观察做成三个定义与一条主定理：

- `incumbentLayer pre len best`：incumbent 整键里 `pre` 之后长度为 `len` 的段；
- `layerLowerPruneExact pre lb best`：Rust 逐字条件的可执行版——`pre` 与 incumbent
  同长前缀相等、incumbent 在该深度够长（保守形状门槛），且 `incumbentLayer` 严格
  小于本层下界 `lb`；
- `pruneWithLayer pre S best`：取本层候选键 `S` 的 `keyMin?` 作为 `lb` 再判定；
  空层不剪（与 Rust 只在非叶节点检查一致）；
- `keyLt_of_layerLower`：`lb` 是层下界、候选与 `lb` 等长、incumbent 的层键更小时，
  incumbent 严格小于任何经过本层候选的完整键——这条剪枝的数学内容；
- `searchBestBoundedLayer` / `searchBestPrefixLayer`：把层下界剪枝、以及与原有前缀
  剪枝合起来的 DFS 嵌回同一个逐层递归，`..._eq_mergeBest` 证它们与不剪枝的
  `searchBestPre` 结果完全相同。

形状前提 `hshape`（同一节点下所有分支的层键等长）来自真实 `Net`：一层的
`layerKey` 由 `rows` / `cols` / 权重 / 偏置拼接，候选只在置换与取反上不同。
`layer_choices <= LOOKAHEAD_MAX_CHOICES` 只是算下界的成本门槛，省略它只会让剪枝
更频繁，不影响精确性；这里也不重建 `Net`、`stats` 与预算门。

主定理公理面为 `[propext, Quot.sound]`，无 `Classical.choice`。
-/

import TritFormal.WSPCanonicalPrunedSearch
import Init.RCases
import Init.Omega
import Init.NotationExtra

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace BoundedSearch

open CanonicalKey
open GaugeChoice
open BestSearch
open PrunedSearch

/-! ## 1. incumbent 整键里的当前层键 -/

/-- incumbent 整键里 `pre` 之后、长度为 `len` 的那一段。Rust 用 `best_net` 单独
    算 `best_layer`；形状一致时它就是整键的这一段。 -/
def incumbentLayer (pre : List Int) (len : Nat) (best : List Int) : List Int :=
  (best.drop pre.length).take len

/-- **层下界剪枝的可执行判定**：`pre` 与 incumbent 的同长前缀相等（Rust 的
    `ordering == Equal`），且 `lb` 长度不超过 incumbent 在该深度剩下的长度时，
    比较 `incumbentLayer` 与本层下界 `lb`。长度门槛只是保守形状检查：键不够长时
    不剪，保证“剪掉的子树确实没有更优叶子”。 -/
def layerLowerPruneExact (pre lb best : List Int) : Bool :=
  if _h : best.take pre.length = pre ∧ lb.length ≤ (best.drop pre.length).length then
    keyLtBool (incumbentLayer pre lb.length best) lb
  else false

/-- `layerLowerPruneExact` 为真恰好给出三个条件：前缀相等、长度够、层键更小。 -/
theorem layerLowerPruneExact_eq_true_iff {pre lb best : List Int} :
    layerLowerPruneExact pre lb best = true ↔
      best.take pre.length = pre ∧ lb.length ≤ (best.drop pre.length).length ∧
        KeyLt (incumbentLayer pre lb.length best) lb := by
  unfold layerLowerPruneExact
  by_cases h : best.take pre.length = pre ∧ lb.length ≤ (best.drop pre.length).length
  · rw [dite_eq_left h, keyLtBool_eq_true_iff]
    exact ⟨fun hk => ⟨h.1, h.2, hk⟩, fun hc => hc.2.2⟩
  · rw [dite_eq_right h]
    constructor
    · intro hf
      simp at hf
    · intro hc
      exact absurd ⟨hc.1, hc.2.1⟩ h

/-! ## 2. 剪枝的数学内容 -/

/-- 键与自身的可执行比较恒为假：`keyLtBool a a = false`。前缀剪枝在“前缀相等”
    时必须为假，这条给它一个可复用的形式。 -/
theorem keyLtBool_irrefl (a : List Int) : keyLtBool a a = false := by
  cases hb : keyLtBool a a with
  | false => rfl
  | true =>
      have hk : KeyLt a a := (keyLtBool_eq_true_iff a a).mp hb
      exact absurd hk (KeyLt.asymm hk)

/-- 单元素键的字典序就是整数序。 -/
theorem keyLt_singleton {a b : Int} : KeyLt [a] [b] ↔ a < b := by
  constructor
  · intro h
    cases h with
    | head hlt => exact hlt
    | tail htail => cases htail
  · intro h
    exact KeyLt.head h

/-- **层下界剪枝的单叶子版本**：incumbent 的当前层键严格小于本层下界，而本层
    候选都不小于下界（`hbound`）且与下界等长（`hclen`），则 incumbent 严格小于
    任何“已完成前缀 + 本层候选 + 任意后缀”的完整键。

    证明把 incumbent 拆成 `pre ++ incumbentLayer ++ rest`，用
    `KeyLt.trichotomy` 把 `hlt : incumbentLayer < lb` 与 `¬ c < lb` 串成
    `incumbentLayer < c`，再按等长拼后缀。 -/
theorem keyLt_of_layerLower {pre lb best c suffix : List Int}
    (htake : best.take pre.length = pre)
    (hbestlen : lb.length ≤ (best.drop pre.length).length)
    (hlt : KeyLt (incumbentLayer pre lb.length best) lb)
    (hclen : c.length = lb.length)
    (hbound : ¬ KeyLt c lb) :
    KeyLt best (pre ++ c ++ suffix) := by
  have hsplit : best = pre ++ best.drop pre.length := by
    calc best = best.take pre.length ++ best.drop pre.length :=
          (List.take_append_drop pre.length best).symm
      _ = pre ++ best.drop pre.length := by rw [htake]
  have hsplit2 : best.drop pre.length
      = incumbentLayer pre lb.length best
        ++ (best.drop pre.length).drop lb.length := by
    unfold incumbentLayer
    exact (List.take_append_drop lb.length (best.drop pre.length)).symm
  have hbestEq : (pre ++ incumbentLayer pre lb.length best)
      ++ (best.drop pre.length).drop lb.length = best := by
    rw [List.append_assoc, ← hsplit2, ← hsplit]
  have hbllen : (incumbentLayer pre lb.length best).length = lb.length := by
    unfold incumbentLayer
    rw [List.length_take, Nat.min_eq_left hbestlen]
  have hblc : KeyLt (incumbentLayer pre lb.length best) c := by
    rcases KeyLt.trichotomy (b := lb) (a := c) hclen with h | h | h
    · exact absurd h hbound
    · rw [h]
      exact hlt
    · exact KeyLt.trans hlt h
  have hpre : KeyLt (pre ++ incumbentLayer pre lb.length best) (pre ++ c) :=
    (KeyLt.append_same_left pre).mpr hblc
  have hlenEq : (pre ++ incumbentLayer pre lb.length best).length = (pre ++ c).length := by
    simp [hbllen, hclen]
  have hfinal := KeyLt.append_of_length_eq hpre hlenEq
    ((best.drop pre.length).drop lb.length) suffix
  rw [hbestEq] at hfinal
  exact hfinal

/-- **层下界剪枝严格强于前缀剪枝**：层键更小要求前缀相等，所以这条命中时前缀
    剪枝必然为假——两条早退不会重复计数。 -/
theorem prefixPruneExact_false_of_layerLowerPruneExact {pre lb best : List Int}
    (h : layerLowerPruneExact pre lb best = true) : prefixPruneExact pre best = false := by
  obtain ⟨htake, _hlen, _hlt⟩ := layerLowerPruneExact_eq_true_iff.mp h
  have hlen : pre.length ≤ best.length := by
    have := List.length_take (l := best) (i := pre.length)
    rw [htake] at this
    omega
  have hself : keyLtBool pre pre = false := keyLtBool_irrefl pre
  rw [prefixPruneExact_eq_keyLt hlen, htake]
  exact hself

/-! ## 3. 节点上的层下界剪枝判定 -/

/-- 用本层全部候选键 `S` 的最小值作下界：`keyMin? S = some lb` 时交给
    `layerLowerPruneExact`，空层或 incumbent 为空时不剪。 -/
def pruneWithLayer {σ : Type} (pre : List Int) (S : List (List Int))
    (best : Option (List Int × σ)) : Bool :=
  match best, keyMin? S with
  | some b, some lb => layerLowerPruneExact pre lb b.1
  | _, _ => false

/-! ## 4. 层下界剪枝嵌回逐层递归 -/

/-- **带层下界剪枝的逐层 incumbent DFS**：进入非叶节点时，若 incumbent 的当前层
    键严格小于本层下界，整棵子树剪掉（Rust `stats.bounded` 那条早退）。 -/
def searchBestBoundedLayer {σ : Type} (step : σ → List (List Int × σ))
    (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ) → Option (List Int × σ)
  | 0, pre, s, best => mergeBest best (some (pre ++ finish s, s))
  | n + 1, pre, s, best =>
      if pruneWithLayer pre ((step s).map (fun c => c.1)) best then best
      else (step s).foldl (fun acc c =>
        searchBestBoundedLayer step finish n (pre ++ c.1) c.2 acc) best

/-- **层下界剪枝不改变结果**：对任意 incumbent，结果仍等于
    `mergeBest best (searchBestPre n pre s)`。剪枝分支里 `keyLt_of_layerLower`
    证子树每个叶子都严格大于 incumbent，所以 `mergeBest` 保留原 incumbent。 -/
theorem searchBestBoundedLayer_eq_mergeBest {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (hshape : ∀ (t : σ) (c₁ : List Int × σ), c₁ ∈ step t →
      ∀ (c₂ : List Int × σ), c₂ ∈ step t → c₁.1.length = c₂.1.length)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)) :
    searchBestBoundedLayer step finish n pre s best =
      mergeBest best (searchBestPre step finish n pre s) := by
  induction n generalizing pre s best with
  | zero => rfl
  | succ n ih =>
      simp only [searchBestBoundedLayer]
      by_cases hprune : pruneWithLayer pre ((step s).map (fun c => c.1)) best = true
      · rw [ite_eq_left hprune]
        have hsome : ∃ b, best = some b := by
          cases best with
          | none => simp [pruneWithLayer] at hprune
          | some b => exact ⟨b, rfl⟩
        obtain ⟨b, rfl⟩ := hsome
        cases hmin : keyMin? ((step s).map (fun c => c.1)) with
        | none => simp [pruneWithLayer, hmin] at hprune
        | some lb =>
            have hpr : layerLowerPruneExact pre lb b.1 = true := by
              simpa [pruneWithLayer, hmin] using hprune
            obtain ⟨htake, hbestlen, hlt⟩ := layerLowerPruneExact_eq_true_iff.mp hpr
            simp only [searchBestPre]
            let L := (step s).filterMap (fun c =>
              searchBestPre step finish n (pre ++ c.1) c.2)
            change some b = mergeBest (some b) (foldBest L)
            have hall : ∀ r ∈ L, KeyLt b.1 r.1 := by
              intro r hr
              rcases List.mem_filterMap.mp hr with ⟨c, hc, hcdef⟩
              rw [searchBestPre_eq_map_prefix step finish n (pre ++ c.1) c.2] at hcdef
              cases hchild : searchBest step finish n c.2 with
              | none => simp [hchild] at hcdef
              | some x =>
                  simp [hchild] at hcdef
                  subst hcdef
                  have hmem : c.1 ∈ (step s).map (fun q => q.1) :=
                    List.mem_map.mpr ⟨c, hc, rfl⟩
                  have hbound : ¬ KeyLt c.1 lb := keyMin?_isLowerBound hmin c.1 hmem
                  have hmemlb : lb ∈ (step s).map (fun q => q.1) := keyMin?_mem hmin
                  rcases List.mem_map.mp hmemlb with ⟨c₀, hc₀, hlb⟩
                  have hclen : c.1.length = lb.length := by
                    have hs := hshape s c₀ hc₀ c hc
                    rw [hlb] at hs
                    exact hs.symm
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
      · rw [ite_eq_right hprune]
        simp only [searchBestPre, ih, foldl_mergeBest_eq_mergeBest_foldBest]

/-- **层下界剪枝版搜索 = `searchBest`**：从空 incumbent、空前缀出发，结果与不剪枝
    的 `searchBest` 完全一致。 -/
theorem searchBestBoundedLayer_nil_eq_searchBest {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (hshape : ∀ (t : σ) (c₁ : List Int × σ), c₁ ∈ step t →
      ∀ (c₂ : List Int × σ), c₂ ∈ step t → c₁.1.length = c₂.1.length)
    (n : Nat) (s : σ) :
    searchBestBoundedLayer step finish n [] s none = searchBest step finish n s := by
  rw [searchBestBoundedLayer_eq_mergeBest step finish hshape, searchBestPre_nil]
  cases searchBest step finish n s <;> simp [mergeBest]

/-- **Rust `search` 的两条早退合在一起**：先按同长前缀比较剪枝，前缀相等时再按
    层下界剪枝，然后才展开本层。 -/
def searchBestPrefixLayer {σ : Type} (step : σ → List (List Int × σ))
    (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ) → Option (List Int × σ)
  | 0, pre, s, best => mergeBest best (some (pre ++ finish s, s))
  | n + 1, pre, s, best =>
      if (match best with | some b => prefixPruneExact pre b.1 | none => false) then best
      else if pruneWithLayer pre ((step s).map (fun c => c.1)) best then best
      else (step s).foldl (fun acc c =>
        searchBestPrefixLayer step finish n (pre ++ c.1) c.2 acc) best

/-- **两条早退合一仍不改变结果**：前缀剪枝与层下界剪枝各自精确，叠在同一个递归里
    结果仍等于 `mergeBest best (searchBestPre n pre s)`。 -/
theorem searchBestPrefixLayer_eq_mergeBest {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (hshape : ∀ (t : σ) (c₁ : List Int × σ), c₁ ∈ step t →
      ∀ (c₂ : List Int × σ), c₂ ∈ step t → c₁.1.length = c₂.1.length)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)) :
    searchBestPrefixLayer step finish n pre s best =
      mergeBest best (searchBestPre step finish n pre s) := by
  induction n generalizing pre s best with
  | zero => rfl
  | succ n ih =>
      simp only [searchBestPrefixLayer]
      by_cases hpre : (match best with
          | some b => prefixPruneExact pre b.1
          | none => false) = true
      · rw [ite_eq_left hpre]
        have hsome : ∃ b, best = some b := by
          cases best with
          | none => simp at hpre
          | some b => exact ⟨b, rfl⟩
        obtain ⟨b, rfl⟩ := hsome
        obtain ⟨hb, hlen⟩ := prefixPruneExact_eq_true_iff.mp hpre
        simp only [searchBestPre]
        let L := (step s).filterMap (fun c =>
          searchBestPre step finish n (pre ++ c.1) c.2)
        change some b = mergeBest (some b) (foldBest L)
        have hall : ∀ r ∈ L, KeyLt b.1 r.1 := by
          intro r hr
          rcases List.mem_filterMap.mp hr with ⟨c, _hc, hcdef⟩
          rw [searchBestPre_eq_map_prefix step finish n (pre ++ c.1) c.2] at hcdef
          cases hchild : searchBest step finish n c.2 with
          | none => simp [hchild] at hcdef
          | some x =>
              simp [hchild] at hcdef
              subst hcdef
              exact keyLt_of_take_lt_of_length_le hlen hb
        cases hfold : foldBest L with
        | none => simp [mergeBest]
        | some q =>
            have hqlt : KeyLt b.1 q.1 := foldBest_key_gt_of_all_gt hall q hfold
            have hfalse : keyLtBool q.1 b.1 = false := by
              cases h : keyLtBool q.1 b.1
              · rfl
              · exact absurd ((keyLtBool_eq_true_iff _ _).mp h) (KeyLt.asymm hqlt)
            simp [mergeBest, hfalse]
      · rw [ite_eq_right hpre]
        by_cases hlay : pruneWithLayer pre ((step s).map (fun c => c.1)) best = true
        · rw [ite_eq_left hlay]
          have hsome : ∃ b, best = some b := by
            cases best with
            | none => simp [pruneWithLayer] at hlay
            | some b => exact ⟨b, rfl⟩
          obtain ⟨b, rfl⟩ := hsome
          cases hmin : keyMin? ((step s).map (fun c => c.1)) with
          | none => simp [pruneWithLayer, hmin] at hlay
          | some lb =>
              have hpr : layerLowerPruneExact pre lb b.1 = true := by
                simpa [pruneWithLayer, hmin] using hlay
              obtain ⟨htake, hbestlen, hlt⟩ := layerLowerPruneExact_eq_true_iff.mp hpr
              simp only [searchBestPre]
              let L := (step s).filterMap (fun c =>
                searchBestPre step finish n (pre ++ c.1) c.2)
              change some b = mergeBest (some b) (foldBest L)
              have hall : ∀ r ∈ L, KeyLt b.1 r.1 := by
                intro r hr
                rcases List.mem_filterMap.mp hr with ⟨c, hc, hcdef⟩
                rw [searchBestPre_eq_map_prefix step finish n (pre ++ c.1) c.2] at hcdef
                cases hchild : searchBest step finish n c.2 with
                | none => simp [hchild] at hcdef
                | some x =>
                    simp [hchild] at hcdef
                    subst hcdef
                    have hmem : c.1 ∈ (step s).map (fun q => q.1) :=
                      List.mem_map.mpr ⟨c, hc, rfl⟩
                    have hbound : ¬ KeyLt c.1 lb := keyMin?_isLowerBound hmin c.1 hmem
                    have hmemlb : lb ∈ (step s).map (fun q => q.1) := keyMin?_mem hmin
                    rcases List.mem_map.mp hmemlb with ⟨c₀, hc₀, hlb⟩
                    have hclen : c.1.length = lb.length := by
                      have hs := hshape s c₀ hc₀ c hc
                      rw [hlb] at hs
                      exact hs.symm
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

/-- **两条早退合一版搜索 = `searchBest`**：从空 incumbent、空前缀出发，结果与
    不剪枝的 `searchBest` 完全一致。 -/
theorem searchBestPrefixLayer_nil_eq_searchBest {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (hshape : ∀ (t : σ) (c₁ : List Int × σ), c₁ ∈ step t →
      ∀ (c₂ : List Int × σ), c₂ ∈ step t → c₁.1.length = c₂.1.length)
    (n : Nat) (s : σ) :
    searchBestPrefixLayer step finish n [] s none = searchBest step finish n s := by
  rw [searchBestPrefixLayer_eq_mergeBest step finish hshape, searchBestPre_nil]
  cases searchBest step finish n s <;> simp [mergeBest]

/-! ## 5. 非平凡性：层下界剪枝确实多剪了 -/

/-- **层下界剪枝不是空条件**：存在具体节点，前缀剪枝为假、层下界剪枝为真，且被剪
    子树里每个叶子都严格大于 incumbent。`pre = []`、`lb = [2]`、`best = [1, 9]`、
    本层候选 `[[2], [3]]`：前缀相等时前缀剪枝必为假，但 `[1] < [2]` 让层下界剪枝
    命中。 -/
theorem layerLowerPruneExact_fires_not_prefix :
    ∃ (pre lb best : List Int) (S : List (List Int)),
      prefixPruneExact pre best = false ∧
      IsLayerLowerBound S lb ∧
      (∀ c ∈ S, c.length = lb.length) ∧
      layerLowerPruneExact pre lb best = true ∧
      ∀ c ∈ S, ∀ suffix : List Int, KeyLt best (pre ++ c ++ suffix) := by
  refine ⟨[], [2], [1, 9], [[2], [3]], ?_, ?_, ?_, ?_, ?_⟩
  · have h0 : prefixPruneExact ([] : List Int) [1, 9] = keyLtBool [] [] := by
      rw [prefixPruneExact_eq_keyLt (by simp)]
      simp
    rw [h0, keyLtBool_irrefl]
  · intro k hk hlt
    rcases List.mem_cons.mp hk with rfl | hk
    · exact KeyLt.asymm hlt hlt
    · rcases List.mem_cons.mp hk with rfl | hk
      · have := keyLt_singleton.mp hlt
        omega
      · simp at hk
  · intro c hc
    rcases List.mem_cons.mp hc with rfl | hc
    · rfl
    · rcases List.mem_cons.mp hc with rfl | hc
      · rfl
      · simp at hc
  · rw [layerLowerPruneExact_eq_true_iff]
    refine ⟨by simp, by simp, ?_⟩
    have h1 : incumbentLayer ([] : List Int) ([2] : List Int).length ([1, 9] : List Int) = [1] := by
      simp [incumbentLayer]
    rw [h1]
    exact KeyLt.head (by omega)
  · intro c hc suffix
    rcases List.mem_cons.mp hc with rfl | hc
    · exact KeyLt.head (by omega)
    · rcases List.mem_cons.mp hc with rfl | hc
      · exact KeyLt.head (by omega)
      · simp at hc

end BoundedSearch
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: layerLowerPruneExact_eq_true_iff
-- @proof-triple negative: layerLowerPruneExact_fires_not_prefix
-- @proof-triple hardened: searchBestBoundedLayer_eq_mergeBest
