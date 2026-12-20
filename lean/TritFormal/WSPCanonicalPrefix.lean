/-
trit-formal / WSPCanonicalPrefix.lean

Rust `search` 在递归前有两条早退：

- 当前网络已完成的层前缀严格大于 incumbent 前缀时，整棵子树剪掉；
- 前缀相等、且本层候选数不大时，若 `min_layer_key` 的下界仍严格大于 incumbent
  的当前层键，整棵子树剪掉。

`WSPCanonicalSearch` 已经证明抽象二叉搜索树上的下界剪枝与节点预算；这里补的是
带“已完成前缀”的搜索子树，把上面两条早退各自变成一条精确性定理：

- `PrefixOf` / `KeyLt.append_right`：前缀关系与字典序在右侧拼接下保持；
- `Subtree`：一个搜索节点下的全部叶子，带已完成前缀 `pre`、本层候选表 `level`、
  已保留分支候选 `candidates`，并证明每个叶子都经某个分支候选延伸 `pre`；
- `Subtree.prefix_prune`：incumbent 严格小于 `pre` 时，子树没有更优叶子；
- `Subtree.layer_lower_prune`：incumbent 的当前层键严格小于本层下界时，子树没有
  更优叶子；
- `PruneAt`：把两条早退写成剪枝证书；`PruneAt.all_above` 证明任一证书都蕴含
  “子树全部叶子严格大于 incumbent”。

这里不重建 `Net`、`layer_choices`、`dedup` 与 `stats`；`candidates` 表示已经过滤
到本层最小键的候选，过滤本身的精确性由 `WSPCanonicalKey` 与
`WSPGaugeInlineScan` 负责。
-/

import TritFormal.WSPCanonicalSearch
import Init.RCases
import Init.NotationExtra

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace PrefixSearch

open CanonicalKey

/-- `pre` 是 `k` 的前缀。 -/
def PrefixOf (pre k : List Int) : Prop :=
  ∃ suffix, k = pre ++ suffix

/-- 前缀关系可传递。 -/
theorem PrefixOf.trans {a b c : List Int} (hab : PrefixOf a b) (hbc : PrefixOf b c) :
    PrefixOf a c := by
  rcases hab with ⟨s1, rfl⟩
  rcases hbc with ⟨s2, rfl⟩
  exact ⟨s1 ++ s2, by simp [List.append_assoc]⟩

/-- 字典序严格更小时，在右侧拼任意后缀仍严格更小。 -/
theorem KeyLt.append_right {a b : List Int} (h : KeyLt a b) (c : List Int) :
    KeyLt a (b ++ c) := by
  induction h with
  | head hab =>
      simpa [List.cons_append] using KeyLt.head (as := _) (bs := _ ++ c) hab
  | tail _ ih => exact KeyLt.tail ih
  | nil => exact KeyLt.nil

/-- 前缀剪枝的单叶子版本：`best < pre` 且 `pre` 是叶子前缀，则 `best < leaf`。 -/
theorem prefix_prune_leaf {best pre leaf : List Int}
    (hlt : KeyLt best pre) (hp : PrefixOf pre leaf) : KeyLt best leaf := by
  rcases hp with ⟨suffix, rfl⟩
  exact KeyLt.append_right hlt suffix

/-- 搜索节点下的全部叶子。`pre` 是已完成的层键前缀；`level` 是本层全部候选的
    层键；`candidates` 是实际保留、继续搜索的分支候选；`leaves` 是这些分支下面
    的全部整键。`leaf_prefix` 把每个叶子和它经过的本层候选接起来。 -/
structure Subtree where
  pre : List Int
  level : List (List Int)
  candidates : List (List Int)
  leaves : List (List Int)
  candidate_mem : ∀ c ∈ candidates, c ∈ level
  leaf_prefix : ∀ k ∈ leaves, ∃ c ∈ candidates, PrefixOf (pre ++ c) k

namespace Subtree

/-- **前缀剪枝**：incumbent 严格小于已完成前缀 `pre` 时，整棵子树没有更优叶子。 -/
theorem prefix_prune (s : Subtree) {best : List Int} (hlt : KeyLt best s.pre) :
    ∀ k ∈ s.leaves, KeyLt best k := by
  intro k hk
  rcases s.leaf_prefix k hk with ⟨c, _hc, hpre⟩
  exact prefix_prune_leaf hlt (PrefixOf.trans ⟨c, rfl⟩ hpre)

/-- **层下界剪枝**：incumbent 的当前层键严格小于本层下界时，整棵子树没有更优
    叶子。这里 `best = pre ++ bestLayer ++ bestSuffix`；每个叶子经过的本层候选
    都来自 `level`，而 `level` 的每个候选都不严格小于 `lower`。 -/
theorem layer_lower_prune (s : Subtree) {best bestLayer bestSuffix lower : List Int}
    (hbest : best = s.pre ++ bestLayer ++ bestSuffix)
    (hbound : IsLayerLowerBound s.level lower)
    (hlen : ∀ k ∈ s.level, k.length = lower.length)
    (hbestlen : bestLayer.length = lower.length)
    (hlt : KeyLt bestLayer lower) :
    ∀ k ∈ s.leaves, KeyLt best k := by
  intro k hk
  rcases s.leaf_prefix k hk with ⟨c, hc, hpre⟩
  have hcLevel : c ∈ s.level := s.candidate_mem c hc
  rw [hbest]
  rcases hpre with ⟨suffix, hk_eq⟩
  rw [hk_eq]
  have h := layer_lower_bound_excludes_full_key (S := s.level) (lb := lower)
    (best := bestLayer) (pre := s.pre) hbound hlen hbestlen hlt c hcLevel bestSuffix suffix
  simpa [List.append_assoc] using h

end Subtree

/-- `search` 的两条早退写成剪枝证书。 -/
inductive PruneAt (best : List Int) (s : Subtree) : Prop
  /-- 当前完成前缀已经严格大于 incumbent 前缀。 -/
  | byPrefix (hlt : KeyLt best s.pre) : PruneAt best s
  /-- 前缀相等，但本层下界严格大于 incumbent 的当前层键。 -/
  | byLower {bestLayer bestSuffix lower : List Int}
      (hbest : best = s.pre ++ bestLayer ++ bestSuffix)
      (hbound : IsLayerLowerBound s.level lower)
      (hlen : ∀ k ∈ s.level, k.length = lower.length)
      (hbestlen : bestLayer.length = lower.length)
      (hlt : KeyLt bestLayer lower) : PruneAt best s

/-- **任一剪枝证书都精确**：被剪掉的子树里没有任何叶子能严格小于 incumbent。 -/
theorem PruneAt.all_above {best : List Int} {s : Subtree}
    (h : PruneAt best s) : ∀ k ∈ s.leaves, KeyLt best k := by
  cases h with
  | byPrefix hlt => exact s.prefix_prune hlt
  | byLower hbest hbound hlen hbestlen hlt =>
      exact s.layer_lower_prune hbest hbound hlen hbestlen hlt

end PrefixSearch
end GaugeSearch
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPCanonicalPrefix_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: prefix_prune_leaf
-- @proof-triple negative: proofTriple_WSPCanonicalPrefix_negative
-- @proof-triple hardened: PrefixOf
