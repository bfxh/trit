/-
trit-formal / WSPCanonicalPrunedSearch.lean

Rust `canonicalize::search` 在递归入口先比较“已完成层键前缀”与 incumbent 的
同长前缀：当前前缀更大就整棵子树剪掉。`WSPCanonicalPrefix` 已把这条早退写成
`Subtree.prefix_prune` / `PruneAt.byPrefix`；这里把它嵌回**同一个**逐层递归。

模型选择：

- `searchBestPre n pre s`：与 `searchBest` 相同的逐层 incumbent 搜索，只是把
  已经完成的层键前缀 `pre` 显式带在参数里，叶子键为 `pre ++ finish s`；
- `searchBestPruned n pre s best`：带 incumbent 参数、按 Rust DFS 顺序从左到右
  折叠子树的版本；进入节点时若 `best` 已经严格小于 `pre`，直接返回 `best`。

`best < pre` 是 Rust `prefix > best_key[..prefix.len()]` 的保守版本：后者（在
同长前缀比较下）必推出前者，而任何叶子都以 `pre` 为前缀，所以剪掉的子树确实
没有更优叶子。这个保守版本可能比 Rust 多剪一些（例如 incumbent 恰是 `pre` 的
真前缀），但**返回的键与状态完全不变**；精确复刻 Rust 的 `stats.pruned` 计数
是后续 `stats` 模型的事。

主定理：

- `searchBestPruned_eq_mergeBest`：对任意 incumbent，剪枝递归的结果等于
  `mergeBest best (searchBestPre n pre s)`；
- `searchBestPruned_nil_eq_searchBest`：从空 incumbent、空前缀出发，剪枝递归
  与 `searchBest` 完全一致。

公理面为 `[propext, Quot.sound]`，无 `Classical.choice`。
-/

import TritFormal.WSPCanonicalBestSearch
import TritFormal.WSPCanonicalPrefix

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace PrunedSearch

open CanonicalKey
open GaugeChoice
open BestSearch
open PrefixSearch

/-- 带显式已完成前缀的逐层 incumbent 搜索；叶子键为 `pre ++ finish s`。 -/
def searchBestPre {σ : Type} (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ)
  | 0, pre, s => some (pre ++ finish s, s)
  | n + 1, pre, s =>
      foldBest ((step s).filterMap (fun c =>
        searchBestPre step finish n (pre ++ c.1) c.2))

/-- 显式前缀版本与 `searchBest` 只差一个统一前缀：把 `searchBest` 的结果键前拼
`pre`，就是 `searchBestPre`。 -/
theorem searchBestPre_eq_map_prefix {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) :
    searchBestPre step finish n pre s =
      (searchBest step finish n s).map (fun b => (pre ++ b.1, b.2)) := by
  induction n generalizing pre s with
  | zero => simp [searchBestPre, searchBest]
  | succ n ih =>
      simp only [searchBestPre, searchBest, ih, List.append_assoc]
      rw [foldBest_map_prefix]
      rw [List.map_filterMap]
      simp only [Option.map_map, Function.comp_def]

/-- 空前缀时，显式前缀版本退化为 `searchBest`。 -/
theorem searchBestPre_nil {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (s : σ) :
    searchBestPre step finish n [] s = searchBest step finish n s := by
  rw [searchBestPre_eq_map_prefix]
  simp

/-- 从左到右的 incumbent 折叠等于“先整体折叠，再与初始 incumbent 合并”。 -/
theorem foldl_mergeBest_eq_mergeBest_foldBest {σ α : Type} (cs : List α)
    (sub : α → Option (List Int × σ)) (init : Option (List Int × σ)) :
    cs.foldl (fun acc c => mergeBest acc (sub c)) init =
      mergeBest init (foldBest (cs.filterMap sub)) := by
  induction cs generalizing init with
  | nil =>
      cases init with
      | none => rfl
      | some q => simp [foldBest, mergeBest]
  | cons c cs ih =>
      simp only [List.foldl_cons, List.filterMap_cons]
      rw [ih]
      cases h : sub c with
      | none => simp [mergeBest]
      | some q => simp [foldBest_cons, mergeBest_assoc]

/-- 若 `b` 严格小于分支表里每个键，则它也严格小于 `foldBest` 选出的键。 -/
theorem foldBest_key_gt_of_all_gt {σ : Type} {bs : List (List Int × σ)} {b : List Int}
    (h : ∀ q ∈ bs, KeyLt b q.1) :
    ∀ q, foldBest bs = some q → KeyLt b q.1 := by
  intro q hq
  exact h q (foldBest_mem hq)

/-- **带前缀剪枝的逐层 incumbent DFS**：进入节点时，若 incumbent 已严格小于
已完成前缀 `pre`，整棵子树剪掉；否则按候选顺序从左到右递归。 -/
def searchBestPruned {σ : Type} (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ) → Option (List Int × σ)
  | 0, pre, s, best => mergeBest best (some (pre ++ finish s, s))
  | n + 1, pre, s, best =>
      if (match best with | some b => keyLtBool b.1 pre | none => false) then best
      else (step s).foldl (fun acc c =>
        searchBestPruned step finish n (pre ++ c.1) c.2 acc) best

/-- **前缀剪枝不改变结果**：对任意 incumbent，剪枝 DFS 的结果等于
`mergeBest best (searchBestPre n pre s)`。剪枝分支里 `best < pre`，而子树每个
叶子都以 `pre` 为前缀，所以 `best` 严格小于子树全部叶子。 -/
theorem searchBestPruned_eq_mergeBest {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)) :
    searchBestPruned step finish n pre s best =
      mergeBest best (searchBestPre step finish n pre s) := by
  induction n generalizing pre s best with
  | zero => rfl
  | succ n ih =>
      simp only [searchBestPruned]
      by_cases hprune : (match best with
          | some b => keyLtBool b.1 pre
          | none => false) = true
      · rw [ite_eq_left hprune]
        have hsome : ∃ b, best = some b := by
          cases best with
          | none => simp at hprune
          | some b => exact ⟨b, rfl⟩
        obtain ⟨b, rfl⟩ := hsome
        have hb : KeyLt b.1 pre := by
          simpa using (keyLtBool_eq_true_iff b.1 pre).mp hprune
        simp only [searchBestPre]
        let L := (step s).filterMap (fun c =>
          searchBestPre step finish n (pre ++ c.1) c.2)
        change some b = mergeBest (some b) (foldBest L)
        have hall : ∀ r ∈ L, KeyLt b.1 r.1 := by
          intro r hr
          rcases List.mem_filterMap.mp hr with ⟨c, _hc, hcdef⟩
          have hpre := searchBestPre_eq_map_prefix step finish n (pre ++ c.1) c.2
          rw [hpre] at hcdef
          cases hchild : searchBest step finish n c.2 with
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
        simp only [searchBestPre, ih, foldl_mergeBest_eq_mergeBest_foldBest]

/-- **前缀剪枝版搜索 = `searchBest`**：从空 incumbent、空前缀出发，带前缀剪枝的
DFS 返回与 `searchBest` 完全相同的键与状态。 -/
theorem searchBestPruned_nil_eq_searchBest {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (s : σ) :
    searchBestPruned step finish n [] s none = searchBest step finish n s := by
  rw [searchBestPruned_eq_mergeBest, searchBestPre_nil]
  cases searchBest step finish n s <;> simp [mergeBest]

/-- **同长前缀比较桥**：若 `best` 不短于 `pre`，且 `best` 的同长前缀严格小于
`pre`，则 `best` 严格小于任何以 `pre` 为前缀的完整键。这正是 Rust
`prefix.as_slice().cmp(&best_key[..prefix.len()]) == Greater` 的语义。 -/
theorem keyLt_of_take_lt_of_length_le {best pre suffix : List Int}
    (hlen : pre.length ≤ best.length)
    (h : KeyLt (best.take pre.length) pre) :
    KeyLt best (pre ++ suffix) := by
  induction pre generalizing best with
  | nil => cases h
  | cons p ps ih =>
      cases best with
      | nil => simp at hlen
      | cons b bs =>
          have hlen' : ps.length ≤ bs.length := by simpa using hlen
          have htake : (b :: bs).take (p :: ps).length = b :: bs.take ps.length := by simp
          rw [htake] at h
          cases h with
          | head hlt => exact KeyLt.head hlt
          | tail htail => exact KeyLt.tail (ih hlen' htail)

/-- Rust 原版前缀早退条件：`pre` 比 incumbent 的同长前缀严格大。
`pre.length ≤ best.length` 是“incumbent 键不短于已完成前缀”的形状不变量；不满足
时保守地不剪。 -/
def prefixPruneExact (pre best : List Int) : Bool :=
  if pre.length ≤ best.length then keyLtBool (best.take pre.length) pre else false

/-- `prefixPruneExact` 为真恰好给出“同长前缀更小”与长度不短于 `pre`。 -/
theorem prefixPruneExact_eq_true_iff {pre best : List Int} :
    prefixPruneExact pre best = true ↔
      KeyLt (best.take pre.length) pre ∧ pre.length ≤ best.length := by
  unfold prefixPruneExact
  by_cases hlen : pre.length ≤ best.length
  · simp [hlen, keyLtBool_eq_true_iff]
  · simp [hlen]

/-- 长度不短于 `pre` 时，`prefixPruneExact` 就是 Rust 的同长前缀比较。 -/
theorem prefixPruneExact_eq_keyLt {pre best : List Int}
    (hlen : pre.length ≤ best.length) :
    prefixPruneExact pre best = keyLtBool (best.take pre.length) pre := by
  simp [prefixPruneExact, hlen]

/-- **精确复刻 Rust 同长前缀比较的剪枝 DFS**：进入节点时若 `pre` 大于 incumbent
的同长前缀，整棵子树剪掉；否则按候选顺序从左到右递归。 -/
def searchBestPrunedExact {σ : Type} (step : σ → List (List Int × σ))
    (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ) → Option (List Int × σ)
  | 0, pre, s, best => mergeBest best (some (pre ++ finish s, s))
  | n + 1, pre, s, best =>
      if (match best with | some b => prefixPruneExact pre b.1 | none => false) then best
      else (step s).foldl (fun acc c =>
        searchBestPrunedExact step finish n (pre ++ c.1) c.2 acc) best

/-- **精确前缀剪枝不改变结果**：剪枝分支里 `pre` 大于 incumbent 的同长前缀，
`keyLt_of_take_lt_of_length_le` 给出 incumbent 严格小于子树全部叶子。 -/
theorem searchBestPrunedExact_eq_mergeBest {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)) :
    searchBestPrunedExact step finish n pre s best =
      mergeBest best (searchBestPre step finish n pre s) := by
  induction n generalizing pre s best with
  | zero => rfl
  | succ n ih =>
      simp only [searchBestPrunedExact]
      by_cases hprune : (match best with
          | some b => prefixPruneExact pre b.1
          | none => false) = true
      · rw [ite_eq_left hprune]
        have hsome : ∃ b, best = some b := by
          cases best with
          | none => simp at hprune
          | some b => exact ⟨b, rfl⟩
        obtain ⟨b, rfl⟩ := hsome
        obtain ⟨hb, hlen⟩ := prefixPruneExact_eq_true_iff.mp hprune
        simp only [searchBestPre]
        let L := (step s).filterMap (fun c =>
          searchBestPre step finish n (pre ++ c.1) c.2)
        change some b = mergeBest (some b) (foldBest L)
        have hall : ∀ r ∈ L, KeyLt b.1 r.1 := by
          intro r hr
          rcases List.mem_filterMap.mp hr with ⟨c, _hc, hcdef⟩
          have hpre := searchBestPre_eq_map_prefix step finish n (pre ++ c.1) c.2
          rw [hpre] at hcdef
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
      · rw [ite_eq_right hprune]
        simp only [searchBestPre, ih, foldl_mergeBest_eq_mergeBest_foldBest]

/-- **精确剪枝版搜索 = `searchBest`**：从空 incumbent、空前缀出发，返回的键与
状态完全一致。 -/
theorem searchBestPrunedExact_nil_eq_searchBest {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (s : σ) :
    searchBestPrunedExact step finish n [] s none = searchBest step finish n s := by
  rw [searchBestPrunedExact_eq_mergeBest, searchBestPre_nil]
  cases searchBest step finish n s <;> simp [mergeBest]

/-- **带 `stats.pruned` 计数的精确前缀剪枝 DFS**：第二分量只在该子树真正执行
前缀早退时累加，对应 Rust `stats.pruned += 1`。 -/
def searchBestPrunedExactCount {σ : Type} (step : σ → List (List Int × σ))
    (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ) → Option (List Int × σ) × Nat
  | 0, pre, s, best => (mergeBest best (some (pre ++ finish s, s)), 0)
  | n + 1, pre, s, best =>
      if (match best with | some b => prefixPruneExact pre b.1 | none => false) then (best, 1)
      else (step s).foldl (fun acc c =>
        let r := searchBestPrunedExactCount step finish n (pre ++ c.1) c.2 acc.1
        (r.1, acc.2 + r.2)) (best, 0)

/-- 左折只取第一分量时，与把每步第一分量直接折叠一致。 -/
theorem foldl_pair_fst_eq {α β : Type} (cs : List β) (f : β → α → α × Nat)
    (init : α) (k : Nat) :
    (cs.foldl (fun (acc : α × Nat) c =>
      let r := f c acc.1
      (r.1, acc.2 + r.2)) (init, k)).1
      = cs.foldl (fun acc c => (f c acc).1) init := by
  induction cs generalizing init k with
  | nil => rfl
  | cons c cs ih =>
      simp only [List.foldl_cons]
      exact ih (f c init).1 (k + (f c init).2)

/-- 计数版的第一分量就是不带计数的精确剪枝搜索结果；`stats.pruned` 只是旁路
累加，不改变选中键与状态。 -/
theorem searchBestPrunedExactCount_fst_eq {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)) :
    (searchBestPrunedExactCount step finish n pre s best).1 =
      searchBestPrunedExact step finish n pre s best := by
  induction n generalizing pre s best with
  | zero => rfl
  | succ n ih =>
      simp only [searchBestPrunedExactCount, searchBestPrunedExact]
      by_cases hprune : (match best with
          | some b => prefixPruneExact pre b.1
          | none => false) = true
      · simp [hprune]
      · simp [hprune]
        have hfold := foldl_pair_fst_eq (step s)
          (fun c acc => searchBestPrunedExactCount step finish n (pre ++ c.1) c.2 acc) best 0
        rw [hfold]
        simp only [ih]

/-- 计数版从空 incumbent、空前缀出发，第一分量等于 `searchBest`。 -/
theorem searchBestPrunedExactCount_nil_fst_eq_searchBest {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (s : σ) :
    (searchBestPrunedExactCount step finish n [] s none).1 =
      searchBest step finish n s := by
  rw [searchBestPrunedExactCount_fst_eq, searchBestPrunedExact_nil_eq_searchBest]

end PrunedSearch
end GaugeSearch
end WSP
end TritFormal
