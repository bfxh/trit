/-
trit-formal / WSPCanonicalCostTree.lean

Rust `search` 的逐节点早退：每进一个节点先扣一格节点预算，非叶子再按本层候选
总数扣扫描预算；任一不足立即返回错误。`WSPBudgetPair.walk` 已经把这条显式栈
DFS 建模成 `CostTree → Option (List (List Int))`，并给出成功/失败两侧契约。

本文件把**未剪枝**的候选 DFS 铺成 `CostTree`：

- `searchCostTree n pre s`：叶子键 `pre ++ finish s`，内部节点扫描代价
  `(step s).length`，每个候选一条子树；
- `keys_searchCostTree`：叶子键表恰是 `flatStatePathsFrom` 的键统一前拼 `pre`；
- `walk_searchCostTree_some_iff` / `none_iff`：`walk` 成功 ⇔ 返回全部叶子键且
  节点、扫描两条预算都覆盖整棵树；失败 ⇔ 至少一条预算不足；
- `keyMin?_keys_searchCostTree_nil` / `keyMin?_walk_searchCostTree_nil_some`：
  预算成功时返回键表的最小键就是 `searchBest` 的键。

边界：这棵树是**未剪枝**的完整候选树，因此是 Rust 精确前缀剪枝搜索的保守上界；
精确剪枝后的逐节点早退还需要把 incumbent 依赖的剪枝形状带进预算模型。`walk`
本身已经逐节点扣预算并即时返回 `none`，不是结果级后检查。
-/

import TritFormal.WSPCanonicalPrunedSearch
import TritFormal.WSPBudgetPair
import Init.RCases

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace CostTreeSearch

open CanonicalKey
open GaugeChoice
open BestSearch
open StatePath
open PrunedSearch
open TritFormal.WSP.BudgetPair

/-- 未剪枝候选 DFS 的代价树：内部节点扫描本层全部候选，叶子是完整键。 -/
def searchCostTree {σ : Type} (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → List Int → σ → CostTree
  | 0, pre, s => .leaf (pre ++ finish s)
  | n + 1, pre, s =>
      .node (step s).length
        ((step s).map (fun c => searchCostTree step finish n (pre ++ c.1) c.2))

/-- 代价树的叶子键表 = 全部扁平状态路径的键统一前拼 `pre`。 -/
theorem keys_searchCostTree {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    ∀ (n : Nat) (pre : List Int) (s : σ),
      (searchCostTree step finish n pre s).keys
        = (flatStatePathsFrom step finish n s).map (fun q => pre ++ q.1) := by
  intro n
  induction n with
  | zero =>
      intro pre s
      simp [searchCostTree, CostTree.keys, flatStatePathsFrom]
  | succ n ih =>
      intro pre s
      simp only [searchCostTree, CostTree.keys, flatStatePathsFrom, List.flatMap_map,
        List.map_flatMap, List.map_map]
      induction (step s) with
      | nil => simp
      | cons c cs ihcs =>
          simp only [List.flatMap_cons]
          rw [ih (pre ++ c.1) c.2]
          rw [ihcs]
          simp [List.append_assoc]

/-- 空前缀下，代价树叶子键表的最小键就是 `searchBest` 的键。 -/
theorem keyMin?_keys_searchCostTree_nil {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (s : σ) :
    keyMin? (searchCostTree step finish n [] s).keys
      = (searchBest step finish n s).map (fun q => q.1) := by
  rw [keys_searchCostTree]
  simp only [List.nil_append]
  rw [flatStatePathsFrom_eq_map_concat]
  simp only [List.map_map, Function.comp_def]
  rw [searchBest_key_eq_keyMin]

/-- 逐节点预算下，`walk` 成功 ⇔ 返回全部叶子键且两条预算都覆盖整棵树。 -/
theorem walk_searchCostTree_some_iff {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (pre : List Int) (s : σ) {ks : List (List Int)} :
    walk nodes scans [searchCostTree step finish n pre s] = some ks ↔
      ks = (flatStatePathsFrom step finish n s).map (fun q => pre ++ q.1) ∧
        (searchCostTree step finish n pre s).visitCount ≤ nodes ∧
        (searchCostTree step finish n pre s).scanWork ≤ scans := by
  rw [walk_contract, keys_searchCostTree]

/-- 逐节点预算下，`walk` 返回 `none` ⇔ 至少一条预算不足。 -/
theorem walk_searchCostTree_none_iff {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (pre : List Int) (s : σ) :
    walk nodes scans [searchCostTree step finish n pre s] = none ↔
      ¬ ((searchCostTree step finish n pre s).visitCount ≤ nodes ∧
        (searchCostTree step finish n pre s).scanWork ≤ scans) := by
  constructor
  · intro h hb
    obtain ⟨ks, hsome⟩ := walk_complete nodes
      [searchCostTree step finish n pre s] scans
      (by simpa [stackNodes] using hb.1)
      (by simpa [stackScan] using hb.2)
    rw [h] at hsome
    cases hsome
  · intro h
    cases hw : walk nodes scans [searchCostTree step finish n pre s] with
    | none => rfl
    | some ks =>
        exact absurd ((walk_searchCostTree_some_iff step finish nodes scans n pre s).mp hw).2 h

/-- 预算成功时，返回键表的最小键就是 `searchBest` 的键。 -/
theorem keyMin?_walk_searchCostTree_nil_some {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) {ks : List (List Int)}
    (hwalk : walk nodes scans [searchCostTree step finish n [] s] = some ks) :
    keyMin? ks = (searchBest step finish n s).map (fun q => q.1) := by
  obtain ⟨hks, _⟩ := (walk_searchCostTree_some_iff step finish nodes scans n [] s).mp hwalk
  rw [hks]
  simp only [List.nil_append]
  have h := keyMin?_keys_searchCostTree_nil step finish n s
  rw [keys_searchCostTree] at h
  simpa using h

end CostTreeSearch
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: walk_searchCostTree_some_iff
-- @proof-triple negative: walk_searchCostTree_none_iff
-- @proof-triple hardened: keys_searchCostTree
