/-
trit-formal / WSPCanonicalStateSearch.lean

`WSPCanonicalLayerSearch` 的 `levels` 是固定的逐层候选表；真实 `search` 里，上一层
选中的行置换会经 `candidateNextLayer` 改写下一层，所以下一层的 `candidateKeys`
依赖当前分支。本文件把状态转移显式参数化：

- `pathsFrom step finish n s`：从状态 `s` 出发，每步按 `step` 任选一个分支，走
  `n` 步；叶子的键由 `finish` 补齐；
- `minBranches step s`：只保留本步层键达到最小值的分支；
- `layerPathsFrom step finish n s`：每步只走 `minBranches` 的路径；
- `layerPathsFrom_subset_paths`：过滤路径仍是完整路径；
- `minBranches_best`：本步非空时，`minBranches` 至少留下一个分支，且本步没有
  分支的层键严格小于它；
- `layerBranches`：把 `candidateKeys` 与 `candidateNextLayer` 接成真实层表状态
  转移：分支键是 `layerKey (candidateLayer l i)`，子状态是
  `candidateNextLayer L1 l i :: post`，即丢掉已完成的当前层，下一步只处理下一层
  （对齐 Rust `search(layer+1)`）；`layerBranches_child_length` 证每步层数减一；
- `layerBranches_keys`：分支键表恰是 `candidateKeys l`；
- `layerBranches_uniform_of_shape`：本层形状合法时，各分支键等长；
- `Live` / `live_paths` / `live_layerPathsFrom`：每一步都有分支时，两条路径表都
  不会被剪空；
- `exists_layerPath_not_lt`：非最小分支可被某条保留路径严格击败；
- `exists_layerPath_global_min`：并列最小键通向不同子状态时，在保留子树中再取
  一次最小，就得到不被任何完整路径严格击败的保留路径；
- `keyMin?_layerPaths_eq_keyMin?_paths`：过滤搜索算出的最小键等于全路径最小键；
- `LayerShaped` / `StateShaped`：单层与层栈的形状不变量；
- `Layer.swapColsAtAdj_shaped` / `applyColSwaps_shaped` / `applyColNegs_shaped` /
  `candidateLayer_shaped` / `candidateNextLayer_shaped`：候选与原语都保住形状；
- `layerBranches_shaped` / `layerBranches_child_shaped` / `live_layerBranches`：
  `layerBranches` 的每个子状态都保持形状，且层数足够时是活的；
- `layerBranches_exists_global_min` / `layerBranches_min_eq`：真实层栈上“保留子树
  中存在全局最小路径”与“best 值等于全枚举最小键”的实例；
- `removePair` / `dedupBranches`：按 `(分支键, 子状态键)` 的兄弟去重，保留第一次
  出现；`exists_mem_dedupBranches`：被去掉的分支都有同键保留分支；
- `dedupPathsFrom` / `exists_dedupPath_value_eq` /
  `keyMin?_dedupPaths_eq_layerPaths`：同余前提下去重不改变最小键；
- `dedupBranches_ne_nil` / `live_dedupPathsFrom`：去重不会把非空分支表或活状态
  的路径表剪空；
- `dedupBranches_length_le` / `dedupBranches_length_add_dropped`：去重不增长度，
  长度差就是 `stats.deduped` 在该层跳过的分支数；
- `dedupBranches_pairs_nodup` / `mem_pair_dedupBranches`：去重后的
  `(分支键, 子状态键)` 表无重复，且成员集合与输入完全相同；
- `removePair_eq_self_of_not_mem_pair` / `dedupBranches_eq_self_of_pairs_nodup`：
  pair 表已无重复时删除与去重都是恒等；
- `dedupBranches_idem`：兄弟去重幂等；
- `minBranches_length_le`：层内 argmin 过滤不增长度；
- `filteredAt` / `dedupedAt` / `keptAt` / `filtered_add_deduped_add_kept`：
  单节点 `扫描 = 过滤 + 去重 + 展开`，对应 Rust `stats` 的四个计数；
- `scannedTotal` / `filteredTotal` / `dedupedTotal` / `keptTotal` /
  `scannedTotal_eq_sum`：整棵过滤搜索树上的同一守恒；
- `keyCostTree`：把去重过滤搜索树铺成 `BudgetPair.CostTree`，内部节点扫描代价是
  本层候选总数；
- `scanWork_keyCostTree` / `walk_keyCostTree_contract`：`CostTree` 的累计扫描量
  恰是 `scannedTotal`，`BudgetPair.walk` 成功当且仅当扫描预算覆盖它（另需节点
  预算），返回值就是全部叶子键；
- `keyMin?_dedupPaths_eq_layerPaths_of_injective`：`key` 单射时同余前提自动成立。

剩余边界：`key` 只是抽象代表元；`net_key` 去重还需要“键相等 ⇒ 子树相同”的碰撞
自由前提（`hcong`）。`Net` 的 `stats` 与累计预算仍不在这个模型里。
-/

import TritFormal.WSPCanonicalLayerSearch
import TritFormal.WSPGaugeRuleNet
import TritFormal.WSPBudgetPair
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeNet
import TritFormal.WSPGaugeRowNet
import TritFormal.WSPGaugePrefilter

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace StateSearch

open CanonicalKey
open GaugeChoice
open GaugePrefilter
open GaugeCandidate
open GaugeRuleNet
open GaugeDsl

section Generic

variable {σ : Type}

/-- 从状态 `s` 出发、走 `n` 步的全部路径；叶子的尾部键由 `finish` 给出。 -/
def pathsFrom (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → σ → List (List (List Int))
  | 0, s => [[finish s]]
  | n + 1, s =>
      (step s).flatMap (fun c =>
        (pathsFrom step finish n c.2).map (fun p => c.1 :: p))

/-- 携带“骨架块 + 尾块”的路径；骨架用于搜索最小值，尾用于还原完整层键。 -/
def fullPathsFrom (step : σ → List ((List Int × List Int) × σ))
    (finish : σ → List Int × List Int) :
    Nat → σ → List (List (List Int × List Int))
  | 0, s => [[finish s]]
  | n + 1, s =>
      (step s).flatMap (fun c =>
        (fullPathsFrom step finish n c.2).map (fun p => c.1 :: p))

/-- 只保留本步层键达到最小值的分支。 -/
def minBranches (step : σ → List (List Int × σ)) (s : σ) :
    List (List Int × σ) :=
  let bs := step s
  match keyMin? (bs.map (fun c => c.1)) with
  | none => []
  | some m => bs.filter (fun c => decide (c.1 = m))

/-- 每步只走 `minBranches` 的路径。 -/
def layerPathsFrom (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → σ → List (List (List Int))
  | 0, s => [[finish s]]
  | n + 1, s =>
      (minBranches step s).flatMap (fun c =>
        (layerPathsFrom step finish n c.2).map (fun p => c.1 :: p))

/-- `pathsFrom` 在 `n+1` 步的成员分解。 -/
theorem mem_pathsFrom_succ {step : σ → List (List Int × σ)} {finish : σ → List Int}
    {n : Nat} {s : σ} {p : List (List Int)} :
    p ∈ pathsFrom step finish (n + 1) s ↔
      ∃ c ∈ step s, ∃ q ∈ pathsFrom step finish n c.2, p = c.1 :: q := by
  simp only [pathsFrom, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩

/-- `layerPathsFrom` 在 `n+1` 步的成员分解。 -/
theorem mem_layerPathsFrom_succ {step : σ → List (List Int × σ)}
    {finish : σ → List Int} {n : Nat} {s : σ} {p : List (List Int)} :
    p ∈ layerPathsFrom step finish (n + 1) s ↔
      ∃ c ∈ minBranches step s,
        ∃ q ∈ layerPathsFrom step finish n c.2, p = c.1 :: q := by
  simp only [layerPathsFrom, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩

/-- `minBranches` 的成员刻画。 -/
theorem mem_minBranches_of {step : σ → List (List Int × σ)} {s : σ}
    {m : List Int} (hm : keyMin? ((step s).map (fun c => c.1)) = some m) :
    ∀ {c : List Int × σ}, c ∈ minBranches step s ↔ c ∈ step s ∧ c.1 = m := by
  intro c
  simp [minBranches, hm, List.mem_filter, decide_eq_true_eq]

/-- `minBranches` 只保留 `step` 中原有的分支。 -/
theorem minBranches_subset {step : σ → List (List Int × σ)} {s : σ}
    {c : List Int × σ} (hc : c ∈ minBranches step s) : c ∈ step s := by
  unfold minBranches at hc
  cases hm : keyMin? ((step s).map (fun x => x.1)) with
  | none => simp [hm] at hc
  | some m => exact ((mem_minBranches_of (step := step) hm).mp hc).1

/-- `minBranches` 不长于本步全部分支。 -/
theorem minBranches_length_le {step : σ → List (List Int × σ)} {s : σ} :
    (minBranches step s).length ≤ (step s).length := by
  unfold minBranches
  cases hm : keyMin? ((step s).map (fun x => x.1)) with
  | none => simp [hm]
  | some m =>
      simp only [hm]
      exact List.length_filter_le _ _

/-- `minBranches` 保留的分支键是本步下界。 -/
theorem minBranches_min {step : σ → List (List Int × σ)} {s : σ}
    {c : List Int × σ} (hc : c ∈ minBranches step s) :
    ∀ d ∈ step s, ¬ KeyLt d.1 c.1 := by
  unfold minBranches at hc
  cases hm : keyMin? ((step s).map (fun x => x.1)) with
  | none => simp [hm] at hc
  | some m =>
      have hcm := (mem_minBranches_of (step := step) hm).mp hc
      rw [hcm.2]
      intro d hd hlt
      exact keyMin?_isLowerBound hm d.1
        (List.mem_map.mpr ⟨d, hd, rfl⟩) hlt

/-- 本步非空时，`minBranches` 至少留下一个分支，且它是本步下界。 -/
theorem minBranches_best {step : σ → List (List Int × σ)} {s : σ}
    (hne : step s ≠ []) :
    ∃ b ∈ minBranches step s, ∀ c ∈ step s, ¬ KeyLt c.1 b.1 := by
  have hmap : (step s).map (fun c => c.1) ≠ [] := by
    intro hnil
    apply hne
    cases h : step s with
    | nil => rfl
    | cons c cs => simp [h] at hnil
  obtain ⟨m, hm⟩ := keyMin?_some_of_ne_nil hmap
  have hmem : m ∈ (step s).map (fun c => c.1) := keyMin?_mem hm
  rcases List.mem_map.mp hmem with ⟨b, hb, hbm⟩
  have hbmin : b ∈ minBranches step s :=
    (mem_minBranches_of (step := step) hm).mpr ⟨hb, hbm⟩
  exact ⟨b, hbmin, minBranches_min hbmin⟩

/-- 每步只取最小键的路径仍是完整路径。 -/
theorem layerPathsFrom_subset_paths {step : σ → List (List Int × σ)}
    {finish : σ → List Int} :
    ∀ (n : Nat) (s : σ) (p : List (List Int)),
      p ∈ layerPathsFrom step finish n s → p ∈ pathsFrom step finish n s := by
  intro n
  induction n with
  | zero =>
      intro s p hp
      simpa [layerPathsFrom, pathsFrom] using hp
  | succ n ih =>
      intro s p hp
      rw [mem_layerPathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      exact mem_pathsFrom_succ.mpr
        ⟨c, minBranches_subset hc, q, ih c.2 q hq, rfl⟩

/-- 从状态 `s` 出发再走 `n` 步仍至少有一条路：每一步都有分支，且每个分支的子状态
    在剩余步数里仍活着。 -/
def Live (step : σ → List (List Int × σ)) : Nat → σ → Prop
  | 0, _ => True
  | n + 1, s => step s ≠ [] ∧ ∀ c ∈ step s, Live step n c.2

/-- 活状态上 `pathsFrom` 非空。 -/
theorem live_paths {step : σ → List (List Int × σ)} {finish : σ → List Int} :
    ∀ {n : Nat} {s : σ}, Live step n s → pathsFrom step finish n s ≠ [] := by
  intro n
  induction n with
  | zero =>
      intro s _
      simp [pathsFrom]
  | succ n ih =>
      intro s hlive
      obtain ⟨hne, hrec⟩ := hlive
      have ⟨c, hc⟩ : ∃ c, c ∈ step s := by
        cases h : step s with
        | nil => exact absurd h hne
        | cons c cs => exact ⟨c, by simp⟩
      have hqne : pathsFrom step finish n c.2 ≠ [] := ih (hrec c hc)
      obtain ⟨q, hq⟩ := List.exists_mem_of_ne_nil _ hqne
      have hmem : c.1 :: q ∈ pathsFrom step finish (n + 1) s :=
        mem_pathsFrom_succ.mpr ⟨c, hc, q, hq, rfl⟩
      intro hnil
      rw [hnil] at hmem
      simp at hmem

/-- 活状态上 `layerPathsFrom` 非空：过滤不会把路径表剪空。 -/
theorem live_layerPathsFrom {step : σ → List (List Int × σ)}
    {finish : σ → List Int} :
    ∀ {n : Nat} {s : σ}, Live step n s → layerPathsFrom step finish n s ≠ [] := by
  intro n
  induction n with
  | zero =>
      intro s _
      simp [layerPathsFrom]
  | succ n ih =>
      intro s hlive
      obtain ⟨hne, hrec⟩ := hlive
      obtain ⟨b, hb, _⟩ := minBranches_best (step := step) hne
      have hqne : layerPathsFrom step finish n b.2 ≠ [] :=
        ih (hrec b (minBranches_subset hb))
      obtain ⟨q, hq⟩ := List.exists_mem_of_ne_nil _ hqne
      have hmem : b.1 :: q ∈ layerPathsFrom step finish (n + 1) s :=
        mem_layerPathsFrom_succ.mpr ⟨b, hb, q, hq, rfl⟩
      intro hnil
      rw [hnil] at hmem
      simp at hmem

/-- **非最小分支可被某个保留路径严格击败**：只要当前状态满足不变量 `Inv`、分支
    转移保住 `Inv`、且 `Inv` 状态的分支键等长，`pathsFrom` 中任一条完整路径都被
    某条 `layerPathsFrom` 的路径严格更小，或至少不被它更大。这是“丢弃非 argmin
    分支不丢全局最小”的逐分支根据。 -/
theorem exists_layerPath_not_lt {step : σ → List (List Int × σ)}
    {finish : σ → List Int} {Inv : σ → Prop} :
    ∀ {n : Nat} {s : σ} {alt : List (List Int)},
      Inv s →
      (∀ t, Inv t → ∀ c ∈ step t, Inv c.2) →
      Live step n s →
      (∀ t, Inv t → ∀ c ∈ step t, ∀ c' ∈ step t, c.1.length = c'.1.length) →
      alt ∈ pathsFrom step finish n s →
      ∃ p ∈ layerPathsFrom step finish n s,
        ¬ KeyLt (concatKeys alt) (concatKeys p) := by
  intro n
  induction n with
  | zero =>
      intro s alt _ _ _ _ halt
      simp [pathsFrom] at halt
      subst halt
      exact ⟨[finish s], by simp [layerPathsFrom],
        fun h => KeyLt.asymm h h⟩
  | succ n ih =>
      intro s alt hinv hpres hlive huni halt
      rw [mem_pathsFrom_succ] at halt
      obtain ⟨c, hc, q, hq, rfl⟩ := halt
      obtain ⟨hne, hrec⟩ := hlive
      have hmap : (step s).map (fun x => x.1) ≠ [] := by
        intro hnil
        apply hne
        cases h : step s with
        | nil => rfl
        | cons d ds => simp [h] at hnil
      obtain ⟨m, hm⟩ := keyMin?_some_of_ne_nil hmap
      have hmem : m ∈ (step s).map (fun x => x.1) := keyMin?_mem hm
      rcases List.mem_map.mp hmem with ⟨b, hb, hbm⟩
      have hbmin : b ∈ minBranches step s :=
        (mem_minBranches_of (step := step) hm).mpr ⟨hb, hbm⟩
      by_cases hcmin : c.1 = m
      · have hcmem : c ∈ minBranches step s :=
          (mem_minBranches_of (step := step) hm).mpr ⟨hc, hcmin⟩
        obtain ⟨p, hp, hnot⟩ := ih (hpres s hinv c hc) hpres (hrec c hc) huni hq
        refine ⟨c.1 :: p, mem_layerPathsFrom_succ.mpr ⟨c, hcmem, p, hp, rfl⟩, ?_⟩
        intro hlt
        have htail : KeyLt (concatKeys q) (concatKeys p) := by
          have h' : KeyLt (c.1 ++ concatKeys q) (c.1 ++ concatKeys p) := by
            simpa [concatKeys] using hlt
          exact (KeyLt.append_same_left c.1).mp h'
        exact hnot htail
      · have hbc : b.1 ≠ c.1 := by
          rw [hbm]
          exact fun h => hcmin h.symm
        have hlen : b.1.length = c.1.length := huni s hinv b hb c hc
        have hlt_bc : KeyLt b.1 c.1 := by
          rcases KeyLt.trichotomy (b := c.1) (a := b.1) hlen with h | h | h
          · exact h
          · exact absurd h hbc
          · exact absurd h (minBranches_min hbmin c hc)
        have hqne : layerPathsFrom step finish n b.2 ≠ [] :=
          live_layerPathsFrom (hrec b hb)
        obtain ⟨p, hp⟩ := List.exists_mem_of_ne_nil _ hqne
        refine ⟨b.1 :: p, mem_layerPathsFrom_succ.mpr ⟨b, hbmin, p, hp, rfl⟩, ?_⟩
        have hlt : KeyLt (concatKeys (b.1 :: p)) (concatKeys (c.1 :: q)) := by
          have h' := KeyLt.append_of_length_eq hlt_bc hlen (concatKeys p) (concatKeys q)
          simpa [concatKeys] using h'
        exact fun hcontra => KeyLt.asymm hlt hcontra

/-- **状态依赖并列分支的全局最小**：在“不变量 `Inv` 被分支转移保住、且 `Inv`
    状态的分支键等长”的前提下，`layerPathsFrom` 中存在一条路径，它不被
    `pathsFrom` 中任何完整路径严格击败。并列最小键通向不同子状态时，只需要在
    保留子树中再取一次最小。 -/
theorem exists_layerPath_global_min {step : σ → List (List Int × σ)}
    {finish : σ → List Int} {Inv : σ → Prop} {n : Nat} {s : σ}
    (hinv : Inv s)
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hlive : Live step n s)
    (huni : ∀ t, Inv t → ∀ c ∈ step t, ∀ c' ∈ step t, c.1.length = c'.1.length) :
    ∃ p ∈ layerPathsFrom step finish n s,
      ∀ alt ∈ pathsFrom step finish n s,
        ¬ KeyLt (concatKeys alt) (concatKeys p) := by
  have hkne : layerPathsFrom step finish n s ≠ [] := live_layerPathsFrom hlive
  have hmapne : (layerPathsFrom step finish n s).map concatKeys ≠ [] := by
    intro hnil
    apply hkne
    cases h : layerPathsFrom step finish n s with
    | nil => rfl
    | cons p ps =>
        have hmem : concatKeys p ∈
            (layerPathsFrom step finish n s).map concatKeys := by simp [h]
        rw [hnil] at hmem
        simp at hmem
  obtain ⟨m, hm⟩ := keyMin?_some_of_ne_nil hmapne
  have hmem : m ∈ (layerPathsFrom step finish n s).map concatKeys := keyMin?_mem hm
  rcases List.mem_map.mp hmem with ⟨p0, hp0, hp0m⟩
  refine ⟨p0, hp0, ?_⟩
  intro alt halt hlt
  obtain ⟨p1, hp1, hnot1⟩ := exists_layerPath_not_lt hinv hpres hlive huni halt
  have hmin1 : ¬ KeyLt (concatKeys p1) (concatKeys p0) := by
    have hlow := keyMin?_isLowerBound hm (concatKeys p1)
      (List.mem_map.mpr ⟨p1, hp1, rfl⟩)
    simpa [← hp0m] using hlow
  rcases KeyLt.trichotomy_total (concatKeys p0) (concatKeys p1) with
    h01 | heq | h10
  · exact hnot1 (KeyLt.trans hlt h01)
  · exact hnot1 (by rw [heq] at hlt; exact hlt)
  · exact hmin1 h10

/-- **过滤搜索算出的最小键等于全路径最小键**：在 `Inv` 与存活、等长前提下，
    `layerPathsFrom` 的 `keyMin?` 与 `pathsFrom` 的 `keyMin?` 相等。这把
    “存在一条不被击败的保留路径”升级成“Rust `search` 返回的 best 值就是全局
    最小键”。 -/
theorem keyMin?_layerPaths_eq_keyMin?_paths {step : σ → List (List Int × σ)}
    {finish : σ → List Int} {Inv : σ → Prop} {n : Nat} {s : σ}
    (hinv : Inv s)
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hlive : Live step n s)
    (huni : ∀ t, Inv t → ∀ c ∈ step t, ∀ c' ∈ step t, c.1.length = c'.1.length) :
    keyMin? ((layerPathsFrom step finish n s).map concatKeys)
      = keyMin? ((pathsFrom step finish n s).map concatKeys) := by
  have hkne : layerPathsFrom step finish n s ≠ [] := live_layerPathsFrom hlive
  have hkmap : (layerPathsFrom step finish n s).map concatKeys ≠ [] := by
    cases h : layerPathsFrom step finish n s with
    | nil => exact absurd h hkne
    | cons p ps => simp
  have hamap : (pathsFrom step finish n s).map concatKeys ≠ [] := by
    cases h : pathsFrom step finish n s with
    | nil => exact absurd h (live_paths hlive)
    | cons p ps => simp
  obtain ⟨mK, hmK⟩ := keyMin?_some_of_ne_nil hkmap
  obtain ⟨mA, hmA⟩ := keyMin?_some_of_ne_nil hamap
  obtain ⟨pK, hpK, hpKm⟩ := List.mem_map.mp (keyMin?_mem hmK)
  have hanti1 : ¬ KeyLt mK mA := by
    have hlow := keyMin?_isLowerBound hmA (concatKeys pK)
      (List.mem_map.mpr ⟨pK, layerPathsFrom_subset_paths n s pK hpK, rfl⟩)
    simpa [hpKm] using hlow
  obtain ⟨alt, halt, haltm⟩ := List.mem_map.mp (keyMin?_mem hmA)
  obtain ⟨p1, hp1, hnot1⟩ := exists_layerPath_not_lt hinv hpres hlive huni halt
  have hlow1 : ¬ KeyLt (concatKeys p1) mK :=
    keyMin?_isLowerBound hmK (concatKeys p1) (List.mem_map.mpr ⟨p1, hp1, rfl⟩)
  have hanti2 : ¬ KeyLt mA mK := by
    intro hlt
    have hlt' : KeyLt (concatKeys alt) mK := by simpa [haltm] using hlt
    rcases KeyLt.trichotomy_total (concatKeys alt) (concatKeys p1) with h | h | h
    · exact hnot1 h
    · exact hlow1 (by simpa [h] using hlt')
    · exact hlow1 (KeyLt.trans h hlt')
  have heq : mK = mA := by
    rcases KeyLt.trichotomy_total mK mA with h | h | h
    · exact absurd h hanti1
    · exact h
    · exact absurd h hanti2
  rw [hmK, hmA, heq]

/-! ## 兄弟去重：按 `(分支键, 子状态键)` 保留第一次出现 -/

/-- 从分支表里删掉全部与 `p` 相同的 `(分支键, 子状态键)`。 -/
def removePair (key : σ → List Int) (p : List Int × List Int) :
    List (List Int × σ) → List (List Int × σ)
  | [] => []
  | b :: rest =>
      if (b.1, key b.2) = p then removePair key p rest
      else b :: removePair key p rest

/-- 删除不会增加长度。 -/
theorem removePair_length_le (key : σ → List Int) (p : List Int × List Int) :
    ∀ bs : List (List Int × σ), (removePair key p bs).length ≤ bs.length
  | [] => Nat.le_refl _
  | b :: rest => by
      by_cases h : (b.1, key b.2) = p
      · simp [removePair, h]
        exact Nat.le_succ_of_le (removePair_length_le key p rest)
      · simp [removePair, h]
        exact removePair_length_le key p rest

/-- `removePair` 的成员刻画。 -/
theorem mem_removePair {key : σ → List Int} {p : List Int × List Int} :
    ∀ {bs : List (List Int × σ)} {b},
      b ∈ removePair key p bs ↔ b ∈ bs ∧ (b.1, key b.2) ≠ p
  | [], b => by simp [removePair]
  | b0 :: rest, b => by
      by_cases h : (b0.1, key b0.2) = p
      · simp only [removePair, h, ite_true]
        rw [mem_removePair (bs := rest)]
        constructor
        · intro hb
          exact ⟨List.mem_cons_of_mem _ hb.1, hb.2⟩
        · intro hb
          rcases List.mem_cons.mp hb.1 with heq | hrest
          · subst heq
            exact absurd h hb.2
          · exact ⟨hrest, hb.2⟩
      · simp only [removePair, h, ite_false]
        constructor
        · intro hb
          rcases List.mem_cons.mp hb with heq | hrest
          · exact ⟨List.mem_cons.mpr (Or.inl heq), by rw [heq]; exact h⟩
          · have hrec := mem_removePair.mp hrest
            exact ⟨List.mem_cons.mpr (Or.inr hrec.1), hrec.2⟩
        · intro hb
          rcases hb with ⟨hcons, hp⟩
          rcases List.mem_cons.mp hcons with heq | hrest
          · subst b
            exact List.mem_cons_self
          · exact List.mem_cons_of_mem _ (mem_removePair.mpr ⟨hrest, hp⟩)

/-- 同一节点内的兄弟去重：按 `(分支键, 子状态键)` 保留第一次出现的分支。
    Rust `search` 用 `net_key` 做同样的事；`net_key` 包含本层键，所以这个键比
    Rust 的更粗，丢掉的分支只会更少。 -/
def dedupBranches (key : σ → List Int) (bs : List (List Int × σ)) :
    List (List Int × σ) :=
  match bs with
  | [] => []
  | b :: rest =>
      b :: dedupBranches key (removePair key (b.1, key b.2) rest)
termination_by bs.length
decreasing_by
  simp
  have := removePair_length_le key (b.1, key b.2) rest
  omega

/-- 去重只删分支，不造新分支。 -/
theorem dedupBranches_subset {key : σ → List Int}
    (bs : List (List Int × σ)) :
    ∀ {b}, b ∈ dedupBranches key bs → b ∈ bs := by
  match bs with
  | [] => intro b hb; simp [dedupBranches] at hb
  | b0 :: rest =>
      intro b hb
      rw [dedupBranches] at hb
      simp only [List.mem_cons] at hb
      rcases hb with rfl | hb
      · exact List.mem_cons_self
      · exact List.mem_cons_of_mem _
          ((mem_removePair.mp
            (dedupBranches_subset (removePair key (b0.1, key b0.2) rest) hb)).1)
termination_by bs.length
decreasing_by
  simp
  have := removePair_length_le key (b0.1, key b0.2) rest
  omega

/-- 非空分支表去重后仍非空：去重至少留下第一条分支。 -/
theorem dedupBranches_ne_nil {key : σ → List Int} (bs : List (List Int × σ))
    (h : bs ≠ []) : dedupBranches key bs ≠ [] := by
  cases bs with
  | nil => exact absurd rfl h
  | cons b rest => simp [dedupBranches]

/-- 每个被去掉的分支都有一个保留下来的分支，分支键与子状态键都相同。 -/
theorem exists_mem_dedupBranches {key : σ → List Int}
    (bs : List (List Int × σ)) :
    ∀ {b}, b ∈ bs →
      ∃ b' ∈ dedupBranches key bs, b'.1 = b.1 ∧ key b'.2 = key b.2 := by
  match bs with
  | [] => intro b hb; simp at hb
  | b0 :: rest =>
      intro b hb
      by_cases hsame : (b.1, key b.2) = (b0.1, key b0.2)
      · refine ⟨b0, ?_, (congrArg Prod.fst hsame).symm,
          (congrArg Prod.snd hsame).symm⟩
        rw [dedupBranches]
        exact List.mem_cons_self
      · have hb' : b ∈ removePair key (b0.1, key b0.2) rest := by
          have hmem : b ∈ rest := by
            rcases List.mem_cons.mp hb with rfl | hmem
            · exact absurd rfl hsame
            · exact hmem
          exact mem_removePair.mpr ⟨hmem, hsame⟩
        obtain ⟨b', hb'mem, hbr, hkey⟩ :=
          exists_mem_dedupBranches (removePair key (b0.1, key b0.2) rest) hb'
        refine ⟨b', ?_, hbr, hkey⟩
        rw [dedupBranches]
        exact List.mem_cons_of_mem _ hb'mem
termination_by bs.length
decreasing_by
  simp
  have := removePair_length_le key (b0.1, key b0.2) rest
  omega

/-- 去重不增加长度：`bs.length - dedupBranches.length` 就是 Rust `stats.deduped`
    在这一层跳过的分支数。 -/
theorem dedupBranches_length_le (key : σ → List Int) (bs : List (List Int × σ)) :
    (dedupBranches key bs).length ≤ bs.length := by
  match bs with
  | [] => simp [dedupBranches]
  | b0 :: rest =>
      rw [dedupBranches]
      simp only [List.length_cons]
      have h1 := dedupBranches_length_le key (removePair key (b0.1, key b0.2) rest)
      have h2 := removePair_length_le key (b0.1, key b0.2) rest
      omega
termination_by bs.length
decreasing_by
  simp
  have := removePair_length_le key (b0.1, key b0.2) rest
  omega

/-- 跳过的分支数恰好是长度差。 -/
theorem dedupBranches_length_add_dropped (key : σ → List Int)
    (bs : List (List Int × σ)) :
    (dedupBranches key bs).length
        + (bs.length - (dedupBranches key bs).length) = bs.length :=
  Nat.add_sub_of_le (dedupBranches_length_le key bs)

/-- 单节点被层内 argmin 过滤掉的分支数（Rust `stats.filtered`）。 -/
def filteredAt (step : σ → List (List Int × σ)) (s : σ) : Nat :=
  (step s).length - (minBranches step s).length

/-- 单节点兄弟去重跳过的分支数（Rust `stats.deduped`）。 -/
def dedupedAt (step : σ → List (List Int × σ)) (key : σ → List Int) (s : σ) : Nat :=
  (minBranches step s).length - (dedupBranches key (minBranches step s)).length

/-- 单节点实际递归展开的分支数。 -/
def keptAt (step : σ → List (List Int × σ)) (key : σ → List Int) (s : σ) : Nat :=
  (dedupBranches key (minBranches step s)).length

/-- **单节点计数守恒**：扫描数 = 过滤数 + 去重数 + 实际展开数，对应 Rust
    `stats.scanned` 与 `stats.filtered` / `stats.deduped` / 递归子节点数。 -/
theorem filtered_add_deduped_add_kept (step : σ → List (List Int × σ))
    (key : σ → List Int) (s : σ) :
    filteredAt step s + dedupedAt step key s + keptAt step key s
      = (step s).length := by
  unfold filteredAt dedupedAt keptAt
  have h1 := minBranches_length_le (step := step) (s := s)
  have h2 := dedupBranches_length_le key (minBranches step s)
  omega

/-- 三个逐点相等的计数在 `foldr` 求和下仍相等。 -/
theorem foldr_add_eq_add_of_pointwise {α : Type} (l : List α)
    (f g h k : α → Nat)
    (hpt : ∀ a ∈ l, f a = g a + h a + k a) :
    l.foldr (fun a acc => f a + acc) 0
      = l.foldr (fun a acc => g a + acc) 0
        + l.foldr (fun a acc => h a + acc) 0
        + l.foldr (fun a acc => k a + acc) 0 := by
  induction l with
  | nil => simp
  | cons a rest ih =>
      simp only [List.foldr_cons]
      have ha := hpt a (by simp)
      have hrest : ∀ b ∈ rest, f b = g b + h b + k b :=
        fun b hb => hpt b (by simp [hb])
      have hih := ih hrest
      omega

/-- 过滤搜索树上的累计扫描数（Rust `stats.scanned`）。 -/
def scannedTotal (step : σ → List (List Int × σ)) (key : σ → List Int) :
    Nat → σ → Nat
  | 0, _ => 0
  | n + 1, s =>
      (step s).length
        + (dedupBranches key (minBranches step s)).foldr
            (fun c acc => scannedTotal step key n c.2 + acc) 0

/-- 累计过滤数（Rust `stats.filtered`）。 -/
def filteredTotal (step : σ → List (List Int × σ)) (key : σ → List Int) :
    Nat → σ → Nat
  | 0, _ => 0
  | n + 1, s =>
      filteredAt step s
        + (dedupBranches key (minBranches step s)).foldr
            (fun c acc => filteredTotal step key n c.2 + acc) 0

/-- 累计去重数（Rust `stats.deduped`）。 -/
def dedupedTotal (step : σ → List (List Int × σ)) (key : σ → List Int) :
    Nat → σ → Nat
  | 0, _ => 0
  | n + 1, s =>
      dedupedAt step key s
        + (dedupBranches key (minBranches step s)).foldr
            (fun c acc => dedupedTotal step key n c.2 + acc) 0

/-- 累计实际展开数（Rust `stats.expanded` 的递归边计数）。 -/
def keptTotal (step : σ → List (List Int × σ)) (key : σ → List Int) :
    Nat → σ → Nat
  | 0, _ => 0
  | n + 1, s =>
      keptAt step key s
        + (dedupBranches key (minBranches step s)).foldr
            (fun c acc => keptTotal step key n c.2 + acc) 0

/-- **累计计数守恒**：整棵过滤搜索树的 `扫描 = 过滤 + 去重 + 展开`。 -/
theorem scannedTotal_eq_sum (step : σ → List (List Int × σ)) (key : σ → List Int) :
    ∀ (n : Nat) (s : σ),
      scannedTotal step key n s
        = filteredTotal step key n s + dedupedTotal step key n s
          + keptTotal step key n s
  | 0, s => by simp [scannedTotal, filteredTotal, dedupedTotal, keptTotal]
  | n + 1, s => by
      simp only [scannedTotal, filteredTotal, dedupedTotal, keptTotal]
      have hnode := filtered_add_deduped_add_kept step key s
      have hfold := foldr_add_eq_add_of_pointwise
        (dedupBranches key (minBranches step s))
        (fun c : List Int × σ => scannedTotal step key n c.2)
        (fun c => filteredTotal step key n c.2)
        (fun c => dedupedTotal step key n c.2)
        (fun c => keptTotal step key n c.2)
        (fun c _ => scannedTotal_eq_sum step key n c.2)
      omega

/-- 过滤数与去重数之和不超过扫描数：Rust `stats.filtered + stats.deduped`
    只是 `stats.scanned` 中未进入递归的两部分。 -/
theorem filtered_add_deduped_le_scannedTotal
    (step : σ → List (List Int × σ)) (key : σ → List Int)
    (n : Nat) (s : σ) :
    filteredTotal step key n s + dedupedTotal step key n s
      ≤ scannedTotal step key n s := by
  rw [scannedTotal_eq_sum]
  omega

/-- 把去重过滤搜索树铺成带扫描代价的 `CostTree`：内部节点的扫描代价是本层候选
    总数，子节点是去重后的保留分支。`pre` 是已拼接的前缀键。 -/
def keyCostTree (pre : List Int) (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) :
    Nat → σ → BudgetPair.CostTree
  | 0, s => .leaf (pre ++ finish s)
  | n + 1, s =>
      .node (step s).length
        ((dedupBranches key (minBranches step s)).map
          (fun c => keyCostTree (pre ++ c.1) step key finish n c.2))

/-- `CostTree` 的累计扫描量恰好等于 `scannedTotal`。 -/
theorem scanWork_keyCostTree (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) :
    ∀ (n : Nat) (pre : List Int) (s : σ),
      (keyCostTree pre step key finish n s).scanWork
        = scannedTotal step key n s := by
  intro n
  induction n with
  | zero =>
      intro pre s
      simp [keyCostTree, scannedTotal, BudgetPair.CostTree.scanWork]
  | succ n ihn =>
      intro pre s
      simp only [keyCostTree, BudgetPair.CostTree.scanWork, scannedTotal]
      congr 1
      induction (dedupBranches key (minBranches step s)) with
      | nil => simp
      | cons c cs ihcs =>
          simp only [List.map_cons, List.sum_cons, List.foldr_cons]
          rw [ihn (pre ++ c.1) c.2, ihcs]

/-- **扫描预算契约**：`BudgetPair.walk` 在这棵树上的成功条件恰好是
    `扫描预算 ≥ scannedTotal`（外加上界与节点预算），返回值就是全部叶子键。 -/
theorem walk_keyCostTree_contract (pre : List Int)
    (step : σ → List (List Int × σ)) (key : σ → List Int)
    (finish : σ → List Int) (nodes scans : Nat) (n : Nat) (s : σ)
    (ks : List (List Int)) :
    BudgetPair.walk nodes scans [keyCostTree pre step key finish n s] = some ks ↔
      ks = (keyCostTree pre step key finish n s).keys
        ∧ (keyCostTree pre step key finish n s).visitCount ≤ nodes
        ∧ scannedTotal step key n s ≤ scans := by
  rw [BudgetPair.walk_contract, scanWork_keyCostTree step key finish n pre s]

/-- 去重后的 `(分支键, 子状态键)` 表不含重复项。 -/
theorem dedupBranches_pairs_nodup (key : σ → List Int) (bs : List (List Int × σ)) :
    ((dedupBranches key bs).map (fun b => (b.1, key b.2))).Nodup := by
  match bs with
  | [] => simp [dedupBranches]
  | b0 :: rest =>
      rw [dedupBranches]
      simp only [List.map_cons, List.nodup_cons]
      constructor
      · intro hmem
        obtain ⟨b', hb', hpair⟩ := List.mem_map.mp hmem
        have hb'bs :=
          dedupBranches_subset (removePair key (b0.1, key b0.2) rest) hb'
        exact (mem_removePair.mp hb'bs).2 hpair
      · exact dedupBranches_pairs_nodup key (removePair key (b0.1, key b0.2) rest)
termination_by bs.length
decreasing_by
  simp
  have := removePair_length_le key (b0.1, key b0.2) rest
  omega

/-- 去重恰好保留 `bs` 中出现的 `(分支键, 子状态键)` 集合：成员关系双向保持。 -/
theorem mem_pair_dedupBranches {key : σ → List Int}
    {bs : List (List Int × σ)} {b : List Int × σ} :
    (b.1, key b.2) ∈ (dedupBranches key bs).map (fun x => (x.1, key x.2)) ↔
      (b.1, key b.2) ∈ bs.map (fun x => (x.1, key x.2)) := by
  constructor
  · intro hmem
    obtain ⟨b', hb', hpair⟩ := List.mem_map.mp hmem
    exact List.mem_map.mpr
      ⟨b', dedupBranches_subset bs hb', hpair⟩
  · intro hmem
    obtain ⟨b', hb', hpair⟩ := List.mem_map.mp hmem
    obtain ⟨b'', hb'', hfst, hsnd⟩ := exists_mem_dedupBranches bs hb'
    refine List.mem_map.mpr ⟨b'', hb'', ?_⟩
    rw [← hpair, hfst, hsnd]

/-- 若 `p` 不在分支的 pair 表里，`removePair` 是恒等。 -/
theorem removePair_eq_self_of_not_mem_pair {key : σ → List Int}
    {p : List Int × List Int} :
    ∀ (bs : List (List Int × σ)),
      p ∉ bs.map (fun b => (b.1, key b.2)) → removePair key p bs = bs
  | [], _ => rfl
  | b :: rest, h => by
      have hb : (b.1, key b.2) ≠ p := by
        intro heq
        exact h (List.mem_map.mpr ⟨b, List.mem_cons_self, heq⟩)
      have hrest : p ∉ rest.map (fun x => (x.1, key x.2)) := by
        intro hmem
        obtain ⟨x, hx, hpx⟩ := List.mem_map.mp hmem
        exact h (List.mem_map.mpr ⟨x, List.mem_cons_of_mem _ hx, hpx⟩)
      simp [removePair, hb, removePair_eq_self_of_not_mem_pair rest hrest]

/-- pair 表无重复时，兄弟去重是恒等。 -/
theorem dedupBranches_eq_self_of_pairs_nodup (key : σ → List Int) :
    ∀ (bs : List (List Int × σ)),
      (bs.map (fun b => (b.1, key b.2))).Nodup → dedupBranches key bs = bs
  | [], _ => by simp [dedupBranches]
  | b :: rest, h => by
      rw [dedupBranches]
      simp only [List.map_cons, List.nodup_cons] at h
      rw [removePair_eq_self_of_not_mem_pair rest h.1,
        dedupBranches_eq_self_of_pairs_nodup key rest h.2]

/-- 兄弟去重幂等：重复调用不会继续删分支。 -/
theorem dedupBranches_idem (key : σ → List Int) (bs : List (List Int × σ)) :
    dedupBranches key (dedupBranches key bs) = dedupBranches key bs :=
  dedupBranches_eq_self_of_pairs_nodup key (dedupBranches key bs)
    (dedupBranches_pairs_nodup key bs)

/-- 每步只走去重后的 `minBranches` 的路径。 -/
def dedupPathsFrom (step : σ → List (List Int × σ)) (key : σ → List Int)
    (finish : σ → List Int) : Nat → σ → List (List (List Int))
  | 0, s => [[finish s]]
  | n + 1, s =>
      (dedupBranches key (minBranches step s)).flatMap (fun c =>
        (dedupPathsFrom step key finish n c.2).map (fun p => c.1 :: p))

/-- `keyCostTree` 的叶子键表恰是去重路径表的拼接键（带前缀 `pre`）。 -/
theorem keys_keyCostTree (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) :
    ∀ (n : Nat) (pre : List Int) (s : σ),
      (keyCostTree pre step key finish n s).keys
        = (dedupPathsFrom step key finish n s).map
            (fun p => pre ++ concatKeys p) := by
  intro n
  induction n with
  | zero =>
      intro pre s
      simp [keyCostTree, dedupPathsFrom, BudgetPair.CostTree.keys, concatKeys]
  | succ n ihn =>
      intro pre s
      simp only [keyCostTree, dedupPathsFrom, BudgetPair.CostTree.keys]
      rw [List.flatMap_map, List.map_flatMap]
      induction (dedupBranches key (minBranches step s)) with
      | nil => simp
      | cons c cs ihcs =>
          simp only [List.flatMap_cons]
          have hchild := ihn (pre ++ c.1) c.2
          have hcons : ∀ p : List (List Int),
              (pre ++ c.1) ++ concatKeys p = pre ++ concatKeys (c.1 :: p) := by
            intro p
            rw [show concatKeys (c.1 :: p) = c.1 ++ concatKeys p from rfl,
              List.append_assoc]
          rw [hchild, List.map_congr_left (fun p _ => hcons p), ihcs, List.map_map]
          rfl

/-- 空前缀版：`keyCostTree` 的叶子键表恰是去重路径的拼接键表。 -/
theorem keys_keyCostTree_nil (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) (n : Nat) (s : σ) :
    (keyCostTree [] step key finish n s).keys
      = (dedupPathsFrom step key finish n s).map concatKeys := by
  rw [keys_keyCostTree]
  simp

/-- 有界 `walk` 成功返回的键表就是去重路径的拼接键表。 -/
theorem walk_keyCostTree_keys (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int)
    {nodes scans : Nat} {n : Nat} {s : σ} {ks : List (List Int)}
    (hwalk : BudgetPair.walk nodes scans [keyCostTree [] step key finish n s] = some ks) :
    ks = (dedupPathsFrom step key finish n s).map concatKeys := by
  have hks := (BudgetPair.walk_contract.mp hwalk).1
  rw [hks, keys_keyCostTree_nil]

/-- `dedupPathsFrom` 在 `n+1` 步的成员分解。 -/
theorem mem_dedupPathsFrom_succ {step : σ → List (List Int × σ)}
    {key : σ → List Int} {finish : σ → List Int} {n : Nat} {s : σ}
    {p : List (List Int)} :
    p ∈ dedupPathsFrom step key finish (n + 1) s ↔
      ∃ c ∈ dedupBranches key (minBranches step s),
        ∃ q ∈ dedupPathsFrom step key finish n c.2, p = c.1 :: q := by
  simp only [dedupPathsFrom, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩

/-- 去重路径仍是“只走 argmin 分支”的路径。 -/
theorem dedupPathsFrom_subset_layerPaths {step : σ → List (List Int × σ)}
    {key : σ → List Int} {finish : σ → List Int} :
    ∀ {n : Nat} {s : σ} {p : List (List Int)},
      p ∈ dedupPathsFrom step key finish n s →
        p ∈ layerPathsFrom step finish n s := by
  intro n
  induction n with
  | zero =>
      intro s p hp
      simpa [dedupPathsFrom, layerPathsFrom] using hp
  | succ n ih =>
      intro s p hp
      rw [mem_dedupPathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      exact mem_layerPathsFrom_succ.mpr
        ⟨c, dedupBranches_subset (minBranches step s) hc, q, ih hq, rfl⟩

/-- 活状态上 `dedupPathsFrom` 非空：兄弟去重不会把路径表剪空。 -/
theorem live_dedupPathsFrom {step : σ → List (List Int × σ)}
    {key : σ → List Int} {finish : σ → List Int} :
    ∀ {n : Nat} {s : σ}, Live step n s → dedupPathsFrom step key finish n s ≠ [] := by
  intro n
  induction n with
  | zero =>
      intro s _
      simp [dedupPathsFrom]
  | succ n ih =>
      intro s hlive
      obtain ⟨hne, hrec⟩ := hlive
      obtain ⟨b, hb, _⟩ := minBranches_best (step := step) hne
      have hbne : minBranches step s ≠ [] := by
        intro hnil
        rw [hnil] at hb
        simp at hb
      have hdne : dedupBranches key (minBranches step s) ≠ [] :=
        dedupBranches_ne_nil (minBranches step s) hbne
      obtain ⟨c, hc⟩ := List.exists_mem_of_ne_nil _ hdne
      have hqne : dedupPathsFrom step key finish n c.2 ≠ [] :=
        ih (hrec c (minBranches_subset (dedupBranches_subset (minBranches step s) hc)))
      obtain ⟨q, hq⟩ := List.exists_mem_of_ne_nil _ hqne
      have hmem : c.1 :: q ∈ dedupPathsFrom step key finish (n + 1) s :=
        mem_dedupPathsFrom_succ.mpr ⟨c, hc, q, hq, rfl⟩
      intro hnil
      rw [hnil] at hmem
      simp at hmem

/-- **去重覆盖每条保留路径的值**：若子状态键相等蕴含子树路径集合相同，则每条
    `layerPathsFrom` 路径都有一条 `dedupPathsFrom` 路径与它整键相同。 -/
theorem exists_dedupPath_value_eq {step : σ → List (List Int × σ)}
    {key : σ → List Int} {finish : σ → List Int}
    (hcong : ∀ t t', key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t') :
    ∀ {n : Nat} {s : σ} {p : List (List Int)},
      p ∈ layerPathsFrom step finish n s →
        ∃ q ∈ dedupPathsFrom step key finish n s,
          concatKeys q = concatKeys p := by
  intro n
  induction n with
  | zero =>
      intro s p hp
      simp [layerPathsFrom] at hp
      subst hp
      exact ⟨[finish s], by simp [dedupPathsFrom], rfl⟩
  | succ n ih =>
      intro s p hp
      rw [mem_layerPathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      obtain ⟨c', hc', hbr, hkey⟩ := exists_mem_dedupBranches (minBranches step s) hc
      have hq' : q ∈ layerPathsFrom step finish n c'.2 :=
        (hcong c'.2 c.2 hkey).mpr hq
      obtain ⟨q', hq'mem, hq'val⟩ := ih hq'
      refine ⟨c'.1 :: q',
        mem_dedupPathsFrom_succ.mpr ⟨c', hc', q', hq'mem, rfl⟩, ?_⟩
      simp only [concatKeys, hbr, hq'val]

/-- **兄弟去重不改变最小键**：在子状态键相等蕴含子树相同的同余前提下，
    `dedupPathsFrom` 的 `keyMin?` 等于 `layerPathsFrom` 的 `keyMin?`。 -/
theorem keyMin?_dedupPaths_eq_layerPaths {step : σ → List (List Int × σ)}
    {key : σ → List Int} {finish : σ → List Int}
    (hcong : ∀ t t', key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t')
    {n : Nat} {s : σ} (hlive : Live step n s) :
    keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)
      = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  have hLne : layerPathsFrom step finish n s ≠ [] := live_layerPathsFrom hlive
  obtain ⟨pL0, hpL0⟩ := List.exists_mem_of_ne_nil _ hLne
  obtain ⟨q0, hq0, _⟩ := exists_dedupPath_value_eq hcong hpL0
  have hDne : dedupPathsFrom step key finish n s ≠ [] := by
    intro hnil
    rw [hnil] at hq0
    simp at hq0
  have hDmap : (dedupPathsFrom step key finish n s).map concatKeys ≠ [] := by
    cases h : dedupPathsFrom step key finish n s with
    | nil => exact absurd h hDne
    | cons p ps => simp
  have hLmap : (layerPathsFrom step finish n s).map concatKeys ≠ [] := by
    cases h : layerPathsFrom step finish n s with
    | nil => exact absurd h hLne
    | cons p ps => simp
  obtain ⟨mD, hmD⟩ := keyMin?_some_of_ne_nil hDmap
  obtain ⟨mL, hmL⟩ := keyMin?_some_of_ne_nil hLmap
  obtain ⟨pD, hpD, hpDm⟩ := List.mem_map.mp (keyMin?_mem hmD)
  have hanti1 : ¬ KeyLt mD mL := by
    have hlow := keyMin?_isLowerBound hmL (concatKeys pD)
      (List.mem_map.mpr
        ⟨pD, dedupPathsFrom_subset_layerPaths hpD, rfl⟩)
    simpa [hpDm] using hlow
  obtain ⟨pL, hpL, hpLm⟩ := List.mem_map.mp (keyMin?_mem hmL)
  obtain ⟨qD, hqD, hqDval⟩ := exists_dedupPath_value_eq hcong hpL
  have hanti2 : ¬ KeyLt mL mD := by
    have hlow := keyMin?_isLowerBound hmD (concatKeys qD)
      (List.mem_map.mpr ⟨qD, hqD, rfl⟩)
    simpa [hqDval, hpLm] using hlow
  have heq : mD = mL := by
    rcases KeyLt.trichotomy_total mD mL with h | h | h
    · exact absurd h hanti1
    · exact h
    · exact absurd h hanti2
  rw [hmD, hmL, heq]

/-- **键单射时同余前提自动成立**：若 `key` 在状态上单射，则兄弟去重不改变最小
    键，`hcong` 不再是额外假设。Rust `net_key` 的全字段序列化就是这条单射性的
    预期见证。 -/
theorem keyMin?_dedupPaths_eq_layerPaths_of_injective
    {step : σ → List (List Int × σ)} {key : σ → List Int} {finish : σ → List Int}
    (hinj : ∀ t t', key t = key t' → t = t')
    {n : Nat} {s : σ} (hlive : Live step n s) :
    keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)
      = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  refine keyMin?_dedupPaths_eq_layerPaths (fun t t' h => ?_) hlive
  rw [hinj t t' h]

/-- 带可达不变量的去重覆盖：只需在 `Inv` 状态上假设键相等蕴含子树相同。 -/
theorem exists_dedupPath_value_eq_inv {Inv : σ → Prop}
    {step : σ → List (List Int × σ)} {key : σ → List Int} {finish : σ → List Int}
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hcong : ∀ t, Inv t → ∀ t', Inv t' → key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t') :
    ∀ {n : Nat} {s : σ} {p : List (List Int)},
      Inv s → p ∈ layerPathsFrom step finish n s →
        ∃ q ∈ dedupPathsFrom step key finish n s,
          concatKeys q = concatKeys p := by
  intro n
  induction n with
  | zero =>
      intro s p hinv hp
      simp [layerPathsFrom] at hp
      subst hp
      exact ⟨[finish s], by simp [dedupPathsFrom], rfl⟩
  | succ n ih =>
      intro s p hinv hp
      rw [mem_layerPathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      obtain ⟨c', hc', hbr, hkey⟩ := exists_mem_dedupBranches (minBranches step s) hc
      have hc'inv : Inv c'.2 := hpres s hinv c'
        (minBranches_subset (dedupBranches_subset (minBranches step s) hc'))
      have hcinv : Inv c.2 := hpres s hinv c (minBranches_subset hc)
      have hq' : q ∈ layerPathsFrom step finish n c'.2 :=
        (hcong c'.2 hc'inv c.2 hcinv hkey).mpr hq
      obtain ⟨q', hq'mem, hq'val⟩ := ih hc'inv hq'
      refine ⟨c'.1 :: q',
        mem_dedupPathsFrom_succ.mpr ⟨c', hc', q', hq'mem, rfl⟩, ?_⟩
      simp only [concatKeys, hbr, hq'val]

/-- 带可达不变量的“兄弟去重不改变最小键”。 -/
theorem keyMin?_dedupPaths_eq_layerPaths_inv {Inv : σ → Prop}
    {step : σ → List (List Int × σ)} {key : σ → List Int} {finish : σ → List Int}
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hcong : ∀ t, Inv t → ∀ t', Inv t' → key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t')
    {n : Nat} {s : σ} (hinv : Inv s) (hlive : Live step n s) :
    keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)
      = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  have hLne : layerPathsFrom step finish n s ≠ [] := live_layerPathsFrom hlive
  obtain ⟨pL0, hpL0⟩ := List.exists_mem_of_ne_nil _ hLne
  obtain ⟨q0, hq0, _⟩ := exists_dedupPath_value_eq_inv hpres hcong hinv hpL0
  have hDne : dedupPathsFrom step key finish n s ≠ [] := by
    intro hnil
    rw [hnil] at hq0
    simp at hq0
  have hDmap : (dedupPathsFrom step key finish n s).map concatKeys ≠ [] := by
    cases h : dedupPathsFrom step key finish n s with
    | nil => exact absurd h hDne
    | cons p ps => simp
  have hLmap : (layerPathsFrom step finish n s).map concatKeys ≠ [] := by
    cases h : layerPathsFrom step finish n s with
    | nil => exact absurd h hLne
    | cons p ps => simp
  obtain ⟨mD, hmD⟩ := keyMin?_some_of_ne_nil hDmap
  obtain ⟨mL, hmL⟩ := keyMin?_some_of_ne_nil hLmap
  obtain ⟨pD, hpD, hpDm⟩ := List.mem_map.mp (keyMin?_mem hmD)
  have hanti1 : ¬ KeyLt mD mL := by
    have hlow := keyMin?_isLowerBound hmL (concatKeys pD)
      (List.mem_map.mpr
        ⟨pD, dedupPathsFrom_subset_layerPaths hpD, rfl⟩)
    simpa [hpDm] using hlow
  obtain ⟨pL, hpL, hpLm⟩ := List.mem_map.mp (keyMin?_mem hmL)
  obtain ⟨qD, hqD, hqDval⟩ := exists_dedupPath_value_eq_inv hpres hcong hinv hpL
  have hanti2 : ¬ KeyLt mL mD := by
    have hlow := keyMin?_isLowerBound hmD (concatKeys qD)
      (List.mem_map.mpr ⟨qD, hqD, rfl⟩)
    simpa [hqDval, hpLm] using hlow
  have heq : mD = mL := by
    rcases KeyLt.trichotomy_total mD mL with h | h | h
    · exact absurd h hanti1
    · exact h
    · exact absurd h hanti2
  rw [hmD, hmL, heq]

/-- 带不变量的单射版本：`key` 只需在 `Inv` 状态之间单射。 -/
theorem keyMin?_dedupPaths_eq_layerPaths_of_injective_inv {Inv : σ → Prop}
    {step : σ → List (List Int × σ)} {key : σ → List Int} {finish : σ → List Int}
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hinj : ∀ t, Inv t → ∀ t', Inv t' → key t = key t' → t = t')
    {n : Nat} {s : σ} (hinv : Inv s) (hlive : Live step n s) :
    keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)
      = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  refine keyMin?_dedupPaths_eq_layerPaths_inv hpres (fun t ht t' ht' h => ?_) hinv hlive
  rw [hinj t ht t' ht' h]

/-- **预算不足即报错**：`walk` 返回 `none` 当且仅当至少一条预算没覆盖树的总量。 -/
theorem walk_none_iff {nodes scans : Nat} {t : BudgetPair.CostTree} :
    BudgetPair.walk nodes scans [t] = none ↔
      ¬ (t.visitCount ≤ nodes ∧ t.scanWork ≤ scans) := by
  constructor
  · intro hnone hb
    obtain ⟨ks, hsome⟩ := BudgetPair.walk_complete nodes [t] scans
      (by simpa [BudgetPair.stackNodes] using hb.1)
      (by simpa [BudgetPair.stackScan] using hb.2)
    rw [hnone] at hsome
    simp at hsome
  · intro hbad
    cases hw : BudgetPair.walk nodes scans [t] with
    | none => rfl
    | some ks =>
        have hb := BudgetPair.walk_contract.mp hw
        exact absurd ⟨hb.2.1, hb.2.2⟩ hbad

/-- **扫描树预算不足即报错**：`walk` 在 `keyCostTree` 上返回 `none` 当且仅当
    节点预算没覆盖 `visitCount`，或扫描预算没覆盖 `scannedTotal`。 -/
theorem walk_keyCostTree_none_iff (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int)
    {nodes scans : Nat} {n : Nat} {s : σ} :
    BudgetPair.walk nodes scans [keyCostTree [] step key finish n s] = none ↔
      ¬ ((keyCostTree [] step key finish n s).visitCount ≤ nodes ∧
          scannedTotal step key n s ≤ scans) := by
  rw [walk_none_iff]
  constructor
  · rintro h ⟨hn, hs⟩
    exact h ⟨hn, by rwa [scanWork_keyCostTree]⟩
  · rintro h ⟨hn, hs⟩
    exact h ⟨hn, by rwa [← scanWork_keyCostTree]⟩

/-- **有界搜索的最小键**：扫描/节点预算足够时，`BudgetPair.walk` 返回的键表
    与去重过滤搜索的最小键相同（在同余前提 `hcong` 下）。 -/
theorem walk_keyCostTree_min (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int)
    (hcong : ∀ t t', key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t')
    {nodes scans : Nat} {n : Nat} {s : σ} {ks : List (List Int)}
    (hwalk : BudgetPair.walk nodes scans [keyCostTree [] step key finish n s] = some ks)
    (hlive : Live step n s) :
    keyMin? ks = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  rw [walk_keyCostTree_keys step key finish hwalk,
    keyMin?_dedupPaths_eq_layerPaths hcong hlive]

/-- **预算足够时最小键仍是过滤搜索的最小键**：若节点预算覆盖 `visitCount`、
    扫描预算覆盖 `scannedTotal`，则存在成功返回的 `ks`，且它的 `keyMin?` 等于
    `layerPathsFrom` 的最小键。 -/
theorem exists_walk_keyCostTree_min (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int)
    (hcong : ∀ t t', key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t')
    {nodes scans : Nat} {n : Nat} {s : σ}
    (hn : (keyCostTree [] step key finish n s).visitCount ≤ nodes)
    (hs : scannedTotal step key n s ≤ scans)
    (hlive : Live step n s) :
    ∃ ks, BudgetPair.walk nodes scans [keyCostTree [] step key finish n s] = some ks
      ∧ keyMin? ks = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  refine ⟨(keyCostTree [] step key finish n s).keys, ?_, ?_⟩
  · refine BudgetPair.walk_contract.mpr ⟨rfl, hn, ?_⟩
    rwa [scanWork_keyCostTree step key finish n [] s]
  · rw [keys_keyCostTree_nil, keyMin?_dedupPaths_eq_layerPaths hcong hlive]


end Generic

/-! ## 具体层表状态：`candidateKeys` + `candidateNextLayer` -/

/-- 真实层表状态的分支：当前层 `l` 的每个候选给出层键与子状态；子状态把
    下一层换成 `candidateNextLayer`，并丢掉已完成的当前层。这样递归一步就
    对应 Rust `search` 的 `layer + 1`，已完成层不会被再次变换。 -/
def layerBranches : List Layer → List (List Int × List Layer)
  | l :: L1 :: post =>
      (List.range (candidateCount l)).map (fun i =>
        (layerKey (candidateLayer l i),
         candidateNextLayer L1 l i :: post))
  | _ => []

/-- 层的 scale 尾编码（与 `WSPCanonicalNetKey.scaleKeys` 同序）。 -/
def layerTail (l : Layer) : List Int :=
  l.s.flatMap (fun q => [(q.num : Int), q.den])

/-- 每层 scale 全部相同：`s` 是 `rows` 个同一个有理数。 -/
def LayerUniformScale (q : Rat) (l : Layer) : Prop :=
  l.s = List.replicate l.rows q

def StateUniformScale (q : Rat) (L : List Layer) : Prop :=
  ∀ l ∈ L, LayerUniformScale q l

/-- `normalize_rules` 的 scale 部分：把一层所有行的 scale 统一改成 1。 -/
def unitScaleLayer (l : Layer) : Layer :=
  { l with s := List.replicate l.rows 1 }

/-- 逐行把前 `k` 个 scale 改成 1 的迭代（对应 Rust 的 `for row in 0..rows`）。 -/
def setOnes (s : List Rat) : Nat → List Rat
  | 0 => s
  | k + 1 => (setOnes s k).set k 1

/-- 前 `k` 个位置逐行改 1 后，`s` 是 `k` 个 1 加原列表的剩余段。 -/
theorem setOnes_eq_replicate (s : List Rat) :
    ∀ k, k ≤ s.length →
      setOnes s k = List.replicate k 1 ++ s.drop k := by
  intro k
  induction k with
  | zero =>
      intro _hk
      simp [setOnes]
  | succ k ih =>
      intro hk
      have hk' : k ≤ s.length := by omega
      have hklt : k < s.length := by omega
      change (setOnes s k).set k 1 =
        List.replicate (k + 1) 1 ++ s.drop (k + 1)
      rw [ih hk']
      rw [List.set_append_right k 1 (by simp)]
      simp only [List.length_replicate, Nat.sub_self]
      have hdrop : s.drop k = s[k] :: s.drop (k + 1) :=
        (List.getElem_cons_drop (as := s) hklt).symm
      rw [hdrop, List.set_cons_zero]
      simp [List.replicate_succ', List.append_assoc]

/-- 把一层的前 `k` 个 scale 改成 1，其余字段不动。 -/
def setScalesOneLayer (l : Layer) (k : Nat) : Layer :=
  { l with s := setOnes l.s k }

theorem setScalesOneLayer_s (l : Layer) (k : Nat) :
    (setScalesOneLayer l k).s = setOnes l.s k := rfl

theorem setScalesOneLayer_rows (l : Layer) (k : Nat) :
    (setScalesOneLayer l k).rows = l.rows := rfl

/-- 逐行改 1 到 `rows` 后，与 `unitScaleLayer` 的记录完全相同。 -/
theorem setScalesOneLayer_eq_unitScale (l : Layer) (h : l.s.length = l.rows) :
    setScalesOneLayer l l.rows = unitScaleLayer l := by
  have hs : (setScalesOneLayer l l.rows).s = (unitScaleLayer l).s := by
    change setOnes l.s l.rows = List.replicate l.rows 1
    rw [setOnes_eq_replicate l.s l.rows (by omega)]
    rw [List.drop_eq_nil_of_le (by omega)]
    simp
  cases l
  simpa [setScalesOneLayer, unitScaleLayer] using hs

/-- 逐行改 `scale` 的规则序列：从第 0 行到第 `k-1` 行依次 `setScale ... 1`。 -/
def scaleRulesUpTo (layer : Nat) : Nat → GaugeRule
  | 0 => .nop
  | k + 1 => .seq (scaleRulesUpTo layer k) (.setScale layer k 1)

/-- `setScaleAt` 在任意前后缀中只改目标层。 -/
theorem setScaleAt_prefix (pre post : List Layer) (l : Layer) (k : Nat) (v : Rat) :
    setScaleAt (pre ++ l :: post) pre.length k v =
      pre ++ { l with s := l.s.set k v } :: post := by
  induction pre with
  | nil => rfl
  | cons x xs ih =>
      simp only [List.length_cons, List.cons_append, setScaleAt]
      rw [ih]

/-- 规则序列 `scaleRulesUpTo` 恰好把目标层的前 `k` 个 scale 改成 1。 -/
theorem scaleRulesUpTo_apply_prefix (pre post : List Layer) (l : Layer) (k : Nat) :
    (scaleRulesUpTo pre.length k).apply { layers := pre ++ l :: post } =
      { layers := pre ++ setScalesOneLayer l k :: post } := by
  induction k with
  | zero => rfl
  | succ k ih =>
      simp only [scaleRulesUpTo, GaugeRule.apply, ih, setScaleAt_prefix]
      rfl

/-- 对任意层位置与任意前后缀，逐行规则序列执行后该层正好是 `unitScaleLayer`。 -/
theorem scaleRulesUpTo_eq_unitScale (pre post : List Layer) (l : Layer)
    (h : l.s.length = l.rows) :
    (scaleRulesUpTo pre.length l.rows).apply
        { layers := pre ++ l :: post } =
      { layers := pre ++ unitScaleLayer l :: post } := by
  rw [scaleRulesUpTo_apply_prefix, setScalesOneLayer_eq_unitScale l h]

/-- 行数等于 `s` 长度时，逐行改 1 后整层 scale 均匀为 1。 -/
theorem setScalesOneLayer_uniform (l : Layer) (h : l.s.length = l.rows) :
    LayerUniformScale 1 (setScalesOneLayer l l.rows) := by
  unfold LayerUniformScale
  change setOnes l.s l.rows = List.replicate l.rows 1
  rw [setOnes_eq_replicate l.s l.rows (by omega)]
  rw [List.drop_eq_nil_of_le (by omega)]
  simp


theorem unitScaleLayer_uniform (l : Layer) : LayerUniformScale 1 (unitScaleLayer l) := rfl

/-- 任意层表逐层做 scale 归一后，整栈均匀为 1。 -/
theorem stateUniformScale_unitScale (L : List Layer) :
    StateUniformScale 1 (L.map unitScaleLayer) := by
  intro l hl
  obtain ⟨l0, _hl0, rfl⟩ := List.mem_map.mp hl
  exact unitScaleLayer_uniform l0

/-- 全相同的列表做一次相邻交换仍是原列表。 -/
theorem swapTwo_replicate {α : Type} (n : Nat) (a : α) :
    swapTwo (List.replicate n a) = List.replicate n a := by
  cases n with
  | zero => rfl
  | succ n =>
      cases n with
      | zero => rfl
      | succ n => rfl

/-- 全相同的列表在第 `i` 位做相邻交换仍是原列表。 -/
theorem swapTwoAt_replicate {α : Type} (i n : Nat) (a : α) :
    swapTwoAt i (List.replicate n a) = List.replicate n a := by
  unfold swapTwoAt
  rw [List.take_replicate, List.drop_replicate, swapTwo_replicate]
  by_cases hi : i ≤ n
  · rw [Nat.min_eq_left hi, List.replicate_append_replicate]
    congr 1
    omega
  · have hge : n ≤ i := by omega
    rw [Nat.min_eq_right hge, Nat.sub_eq_zero_of_le hge]
    simp

/-- 第 `i` 位的相邻换位是列表排列。 -/
theorem swapTwoAt_perm {α : Type} (i : Nat) (l : List α) :
    List.Perm (swapTwoAt i l) l := by
  unfold swapTwoAt
  exact (List.Perm.append_left (List.take i l) (swapTwo_perm (List.drop i l))).trans
    (by rw [List.take_append_drop])

theorem Layer.swapRowsAdj_uniform {q : Rat} {l : Layer}
    (h : LayerUniformScale q l) :
    LayerUniformScale q l.swapRowsAdj := by
  unfold LayerUniformScale Layer.swapRowsAdj at *
  rw [h, swapTwo_replicate]

theorem Layer.swapColsAdj_uniform {q : Rat} {l : Layer}
    (h : LayerUniformScale q l) :
    LayerUniformScale q l.swapColsAdj := by
  simpa [LayerUniformScale, Layer.swapColsAdj] using h

theorem Layer.swapRowsAtAdj_uniform {q : Rat} {l : Layer} (i : Nat)
    (h : LayerUniformScale q l) :
    LayerUniformScale q (l.swapRowsAtAdj i) := by
  unfold LayerUniformScale Layer.swapRowsAtAdj at *
  rw [h, swapTwoAt_replicate]

theorem Layer.swapColsAtAdj_uniform {q : Rat} {l : Layer} (i : Nat)
    (h : LayerUniformScale q l) :
    LayerUniformScale q (l.swapColsAtAdj i) := by
  simpa [LayerUniformScale, Layer.swapColsAtAdj] using h

theorem Layer.negateRowAt_uniform {q : Rat} {l : Layer} (i : Nat)
    (h : LayerUniformScale q l) :
    LayerUniformScale q (l.negateRowAt i) := by
  simpa [LayerUniformScale, Layer.negateRowAt] using h

theorem Layer.negateColAt_uniform {q : Rat} {l : Layer} (i : Nat)
    (h : LayerUniformScale q l) :
    LayerUniformScale q (l.negateColAt i) := by
  simpa [LayerUniformScale, Layer.negateColAt] using h

theorem swapAdjacentAt_uniform (k : Nat) {q : Rat} {L : List Layer}
    (h : StateUniformScale q L) :
    StateUniformScale q (swapAdjacentAt k L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [swapAdjacentAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [swapAdjacentAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [swapAdjacentAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.swapRowsAdj_uniform (h l (by simp))
              · exact Layer.swapColsAdj_uniform (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [swapAdjacentAt] using h
      | cons _ rest =>
          intro z hz
          rw [swapAdjacentAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

theorem swapAdjacentRowAt_uniform (k row : Nat) {q : Rat} {L : List Layer}
    (h : StateUniformScale q L) :
    StateUniformScale q (swapAdjacentRowAt k row L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [swapAdjacentRowAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [swapAdjacentRowAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [swapAdjacentRowAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.swapRowsAtAdj_uniform row (h l (by simp))
              · exact Layer.swapColsAtAdj_uniform row (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [swapAdjacentRowAt] using h
      | cons _ rest =>
          intro z hz
          rw [swapAdjacentRowAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

theorem negateRowAt_uniform (k row : Nat) {q : Rat} {L : List Layer}
    (h : StateUniformScale q L) :
    StateUniformScale q (negateRowAt k row L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [negateRowAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [negateRowAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [negateRowAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.negateRowAt_uniform row (h l (by simp))
              · exact Layer.negateColAt_uniform row (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [negateRowAt] using h
      | cons _ rest =>
          intro z hz
          rw [negateRowAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

/-- 全相同列表上用同一个值覆盖任一位置仍是原列表。 -/
theorem list_set_replicate_self {α : Type} (n i : Nat) (a : α) :
    (List.replicate n a).set i a = List.replicate n a := by
  simp

theorem Layer.setScale_uniform {q : Rat} {l : Layer} (row : Nat)
    (h : LayerUniformScale q l) :
    LayerUniformScale q { l with s := l.s.set row q } := by
  unfold LayerUniformScale at *
  rw [h]
  exact list_set_replicate_self l.rows row q

theorem setScaleAt_uniform (ls : List Layer) (layer row : Nat) {q : Rat}
    (h : StateUniformScale q ls) :
    StateUniformScale q (setScaleAt ls layer row q) := by
  induction ls generalizing layer with
  | nil => simpa [setScaleAt] using h
  | cons _ ls ih =>
      cases layer with
      | zero =>
          intro x hx
          simp only [setScaleAt, List.mem_cons] at hx ⊢
          rcases hx with rfl | hx
          · exact Layer.setScale_uniform row (h _ (by simp))
          · exact h x (by simp [hx])
      | succ layer =>
          intro x hx
          simp only [setScaleAt] at hx ⊢
          rcases List.mem_cons.mp hx with rfl | hx
          · exact h _ (by simp)
          · exact ih layer (fun y hy => h y (by simp [hy])) x hx

/-- 层表级换位不改层数。 -/
theorem swapAdjacentAt_length (k : Nat) (L : List Layer) :
    (swapAdjacentAt k L).length = L.length := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [swapAdjacentAt_succ_cons, ih]

/-- 层表级指定行换位不改层数。 -/
theorem swapAdjacentRowAt_length (k row : Nat) (L : List Layer) :
    (swapAdjacentRowAt k row L).length = L.length := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [swapAdjacentRowAt_succ_cons, ih]

/-- 层表级整行取反不改层数。 -/
theorem negateRowAt_length (k row : Nat) (L : List Layer) :
    (negateRowAt k row L).length = L.length := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [negateRowAt_succ_cons, ih]

/-- 改 scale 不改层数。 -/
theorem setScaleAt_length (L : List Layer) (layer row : Nat) (value : Rat) :
    (setScaleAt L layer row value).length = L.length := by
  induction L generalizing layer with
  | nil => rfl
  | cons l ls ih =>
      cases layer with
      | zero => rfl
      | succ layer => simp [setScaleAt, ih]

/-- 一条规则保持“所有层 scale 都等于 `q`”的静态条件。 -/
def RulePreservesUniform (q : Rat) : GaugeRule → Prop
  | .nop => True
  | .swapAdjacent _ => True
  | .swapAdjacentRow _ _ => True
  | .negateRow _ _ => True
  | .setScale _ _ value => value = q
  | .seq first second =>
      RulePreservesUniform q first ∧ RulePreservesUniform q second

/-- 结构规则与 `setScale ... q` 都保持均匀 scale。 -/
theorem gaugeRule_apply_uniform {q : Rat} (r : GaugeRule) {n : Net}
    (hr : RulePreservesUniform q r) (h : StateUniformScale q n.layers) :
    StateUniformScale q (r.apply n).layers := by
  induction r generalizing n with
  | nop => simpa [GaugeRule.apply] using h
  | swapAdjacent k =>
      simpa [GaugeRule.apply] using swapAdjacentAt_uniform k h
  | swapAdjacentRow k row =>
      simpa [GaugeRule.apply] using swapAdjacentRowAt_uniform k row h
  | negateRow k row =>
      simpa [GaugeRule.apply] using negateRowAt_uniform k row h
  | setScale k row value =>
      simp only [RulePreservesUniform] at hr
      subst value
      simpa [GaugeRule.apply] using setScaleAt_uniform n.layers k row h
  | seq first second ihFirst ihSecond =>
      exact ihSecond hr.2 (ihFirst hr.1 h)

/-- 顺序执行规则表。 -/
def applyRules (rules : List GaugeRule) (n : Net) : Net :=
  rules.foldl (fun n r => r.apply n) n

theorem applyRules_append (first second : List GaugeRule) (n : Net) :
    applyRules (first ++ second) n = applyRules second (applyRules first n) := by
  induction first generalizing n with
  | nil => rfl
  | cons r rs ih =>
      simp only [List.cons_append, applyRules, List.foldl_cons]
      exact ih (r.apply n)

/-- 左嵌套 `seq` 折叠的 `apply` 等于按表顺序执行。对应 Rust `normalize_rule`
用 `Seq { first, second }` 逐个包住已生成规则的结构。 -/
theorem foldl_seq_apply (rs : List GaugeRule) (r : GaugeRule) (n : Net) :
    (rs.foldl (fun acc next => GaugeRule.seq acc next) r).apply n =
      applyRules rs (r.apply n) := by
  induction rs generalizing r n with
  | nil => rfl
  | cons s ss ih =>
      simp only [List.foldl_cons, applyRules]
      rw [ih (GaugeRule.seq r s) n]
      rfl

/-- 把规则表折成一条规则；空表为 `nop`，非空表按 Rust `normalize_rule` 的
左嵌套 `seq` 结构。 -/
def foldSeqRules : List GaugeRule → GaugeRule
  | [] => .nop
  | r :: rs => rs.foldl (fun acc next => GaugeRule.seq acc next) r

theorem foldSeqRules_apply (rules : List GaugeRule) (n : Net) :
    (foldSeqRules rules).apply n = applyRules rules n := by
  cases rules with
  | nil => rfl
  | cons r rs =>
      exact foldl_seq_apply rs r n

/-- 任意 `GaugeRule` 不改层数。 -/
theorem GaugeRule.apply_layers_length (r : GaugeRule) (n : Net) :
    (r.apply n).layers.length = n.layers.length := by
  induction r generalizing n with
  | nop => rfl
  | swapAdjacent k =>
      simp [GaugeRule.apply, swapAdjacentAt_length]
  | swapAdjacentRow k row =>
      simp [GaugeRule.apply, swapAdjacentRowAt_length]
  | negateRow k row =>
      simp [GaugeRule.apply, negateRowAt_length]
  | setScale k row value =>
      simp [GaugeRule.apply, setScaleAt_length]
  | seq first second ihFirst ihSecond =>
      simp [GaugeRule.apply, ihFirst, ihSecond]

/-- 任意规则表不改层数。 -/
theorem applyRules_layers_length (rules : List GaugeRule) (n : Net) :
    (applyRules rules n).layers.length = n.layers.length := by
  induction rules generalizing n with
  | nil => rfl
  | cons r rs ih =>
      change (applyRules rs (r.apply n)).layers.length = n.layers.length
      rw [ih, GaugeRule.apply_layers_length]

/-- 层表级换位不改各层的 `rows` 投影。 -/
theorem swapAdjacentAt_rows (k : Nat) (L : List Layer) :
    (swapAdjacentAt k L).map (fun l => l.rows) = L.map (fun l => l.rows) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [swapAdjacentAt_succ_cons, ih]

/-- 层表级指定行换位不改 `rows` 投影。 -/
theorem swapAdjacentRowAt_rows (k row : Nat) (L : List Layer) :
    (swapAdjacentRowAt k row L).map (fun l => l.rows) = L.map (fun l => l.rows) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [swapAdjacentRowAt_succ_cons, ih]

/-- 层表级整行取反不改 `rows` 投影。 -/
theorem negateRowAt_rows (k row : Nat) (L : List Layer) :
    (negateRowAt k row L).map (fun l => l.rows) = L.map (fun l => l.rows) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [negateRowAt_succ_cons, ih]

/-- 改 scale 不改 `rows` 投影。 -/
theorem setScaleAt_rows (L : List Layer) (layer row : Nat) (value : Rat) :
    (setScaleAt L layer row value).map (fun l => l.rows) = L.map (fun l => l.rows) := by
  induction L generalizing layer with
  | nil => rfl
  | cons l ls ih =>
      cases layer with
      | zero => rfl
      | succ layer => simp [setScaleAt, ih]

/-- 任意 gauge 规则都不改各层的 `rows` 投影。 -/
theorem GaugeRule.apply_rows (r : GaugeRule) (n : Net) :
    (r.apply n).layers.map (fun l => l.rows) = n.layers.map (fun l => l.rows) := by
  induction r generalizing n with
  | nop => rfl
  | swapAdjacent k => simp [GaugeRule.apply, swapAdjacentAt_rows]
  | swapAdjacentRow k row => simp [GaugeRule.apply, swapAdjacentRowAt_rows]
  | negateRow k row => simp [GaugeRule.apply, negateRowAt_rows]
  | setScale k row value => simp [GaugeRule.apply, setScaleAt_rows]
  | seq first second ihFirst ihSecond =>
      simp [GaugeRule.apply, ihFirst, ihSecond]

/-- 任意规则表都不改各层的 `rows` 投影。 -/
theorem applyRules_rows (rules : List GaugeRule) (n : Net) :
    (applyRules rules n).layers.map (fun l => l.rows) =
      n.layers.map (fun l => l.rows) := by
  induction rules generalizing n with
  | nil => rfl
  | cons r rs ih =>
      change (applyRules rs (r.apply n)).layers.map (fun l => l.rows) =
        n.layers.map (fun l => l.rows)
      rw [ih, GaugeRule.apply_rows]

theorem applyRules_uniform {q : Rat} :
    ∀ (rules : List GaugeRule) {n : Net},
      (∀ r ∈ rules, RulePreservesUniform q r) →
      StateUniformScale q n.layers →
      StateUniformScale q (applyRules rules n).layers
  | [], _, _, h => h
  | r :: rs, n, hr, h => by
      simp only [applyRules, List.foldl_cons]
      exact applyRules_uniform rs
        (fun x hx => hr x (by simp [hx]))
        (gaugeRule_apply_uniform r (hr r (by simp)) h)

/-- 逐行 scale 规则表保持“均匀为 1”的条件。 -/
theorem scaleRulesUpTo_preserves (layer : Nat) :
    ∀ k, RulePreservesUniform 1 (scaleRulesUpTo layer k)
  | 0 => trivial
  | k + 1 => ⟨scaleRulesUpTo_preserves layer k, rfl⟩

/-- 前 `n` 层 scale 均匀。`normalize_rules` 逐层推进时只需这个前缀不变量。 -/
def PrefixUniform (q : Rat) (L : List Layer) (n : Nat) : Prop :=
  ∀ l ∈ L.take n, LayerUniformScale q l

theorem prefixUniform_append_cons (pre post : List Layer) (l : Layer) {q : Rat} :
    PrefixUniform q (pre ++ l :: post) pre.length ↔
      ∀ x ∈ pre, LayerUniformScale q x := by
  unfold PrefixUniform
  rw [List.take_left]

theorem prefixUniform_succ_of_append (pre post : List Layer) (l : Layer) {q : Rat}
    (hpre : PrefixUniform q (pre ++ l :: post) pre.length)
    (hl : LayerUniformScale q l) :
    PrefixUniform q (pre ++ l :: post) (pre.length + 1) := by
  unfold PrefixUniform at *
  intro x hx
  have htake : (pre ++ l :: post).take (pre.length + 1) = pre ++ [l] := by
    rw [List.take_append, List.take_of_length_le (by omega)]
    simp
  rw [htake] at hx
  rcases List.mem_append.mp hx with hx | hx
  · exact hpre x (by simpa [List.take_left] using hx)
  · simp only [List.mem_singleton] at hx
    subst x
    exact hl

/-- 一条 `swapAdjacent` 只改当前层与下一层列，前缀 `pre ++ [l]` 仍均匀。 -/
theorem prefixUniform_swapAdjacentAt (pre post : List Layer) (l L1 : Layer) {q : Rat}
    (hpre : PrefixUniform q (pre ++ l :: L1 :: post) pre.length)
    (hl : LayerUniformScale q l) :
    PrefixUniform q (swapAdjacentAt pre.length (pre ++ l :: L1 :: post))
      (pre.length + 1) := by
  rw [swapAdjacentAt_prefix]
  have htake : (pre ++ l.swapRowsAdj :: L1.swapColsAdj :: post).take
      (pre.length + 1) = pre ++ [l.swapRowsAdj] := by
    rw [List.take_append, List.take_of_length_le (by omega)]
    simp
  unfold PrefixUniform at *
  intro x hx
  rw [htake] at hx
  rcases List.mem_append.mp hx with hx | hx
  · exact hpre x (by simpa [List.take_left] using hx)
  · simp only [List.mem_singleton] at hx
    subst x
    exact Layer.swapRowsAdj_uniform hl

/-- 一条 `swapAdjacentRow` 只改当前层与下一层列，前缀 `pre ++ [l]` 仍均匀。 -/
theorem prefixUniform_swapAdjacentRowAt (pre post : List Layer) (l L1 : Layer)
    (row : Nat) {q : Rat}
    (hpre : PrefixUniform q (pre ++ l :: L1 :: post) pre.length)
    (hl : LayerUniformScale q l) :
    PrefixUniform q (swapAdjacentRowAt pre.length row (pre ++ l :: L1 :: post))
      (pre.length + 1) := by
  rw [swapAdjacentRowAt_prefix]
  have htake : (pre ++ l.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post).take
      (pre.length + 1) = pre ++ [l.swapRowsAtAdj row] := by
    rw [List.take_append, List.take_of_length_le (by omega)]
    simp
  unfold PrefixUniform at *
  intro x hx
  rw [htake] at hx
  rcases List.mem_append.mp hx with hx | hx
  · exact hpre x (by simpa [List.take_left] using hx)
  · simp only [List.mem_singleton] at hx
    subst x
    exact Layer.swapRowsAtAdj_uniform row hl

/-- 一条 `negateRow` 只改当前层与下一层列，前缀 `pre ++ [l]` 仍均匀。 -/
theorem prefixUniform_negateRowAt (pre post : List Layer) (l L1 : Layer)
    (row : Nat) {q : Rat}
    (hpre : PrefixUniform q (pre ++ l :: L1 :: post) pre.length)
    (hl : LayerUniformScale q l) :
    PrefixUniform q (negateRowAt pre.length row (pre ++ l :: L1 :: post))
      (pre.length + 1) := by
  rw [negateRowAt_prefix]
  have htake : (pre ++ l.negateRowAt row :: L1.negateColAt row :: post).take
      (pre.length + 1) = pre ++ [l.negateRowAt row] := by
    rw [List.take_append, List.take_of_length_le (by omega)]
    simp
  unfold PrefixUniform at *
  intro x hx
  rw [htake] at hx
  rcases List.mem_append.mp hx with hx | hx
  · exact hpre x (by simpa [List.take_left] using hx)
  · simp only [List.mem_singleton] at hx
    subst x
    exact Layer.negateRowAt_uniform row hl

/-- 同层结构规则表保持 `pre ++ [l]` 前缀均匀。 -/
theorem structuralRules_prefixUniform (pre post : List Layer) (l L1 : Layer)
    (rules : List GaugeRule) {q : Rat}
    (hpre : PrefixUniform q (pre ++ l :: L1 :: post) pre.length)
    (hl : LayerUniformScale q l)
    (hrules : ∀ r ∈ rules,
      r = GaugeRule.swapAdjacent pre.length ∨
      (∃ row, r = GaugeRule.swapAdjacentRow pre.length row) ∨
      (∃ row, r = GaugeRule.negateRow pre.length row)) :
    PrefixUniform q
      (applyRules rules (⟨pre ++ l :: L1 :: post⟩ : Net)).layers
      (pre.length + 1) := by
  induction rules generalizing l L1 post with
  | nil =>
      simpa [applyRules] using
        prefixUniform_succ_of_append pre (L1 :: post) l hpre hl
  | cons r rs ih =>
      have hr := hrules r (by simp)
      have hrest : ∀ x ∈ rs,
          x = GaugeRule.swapAdjacent pre.length ∨
          (∃ row, x = GaugeRule.swapAdjacentRow pre.length row) ∨
          (∃ row, x = GaugeRule.negateRow pre.length row) := by
        intro x hx
        exact hrules x (by simp [hx])
      rcases hr with rfl | ⟨row, rfl⟩ | ⟨row, rfl⟩
      · have hnet :
            GaugeRule.apply (GaugeRule.swapAdjacent pre.length)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.swapRowsAdj :: L1.swapColsAdj :: post⟩ : Net) := by
          simp [GaugeRule.apply, swapAdjacentAt_prefix]
        simp only [applyRules, List.foldl_cons, hnet]
        have hpre' :
            PrefixUniform q (pre ++ l.swapRowsAdj :: L1.swapColsAdj :: post)
              pre.length :=
          (prefixUniform_append_cons pre (L1.swapColsAdj :: post)
            l.swapRowsAdj).2
            ((prefixUniform_append_cons pre (L1 :: post) l).1 hpre)
        refine ih (l := l.swapRowsAdj) (L1 := L1.swapColsAdj)
          (post := post) hpre' (Layer.swapRowsAdj_uniform hl) hrest
      · have hnet :
            GaugeRule.apply (GaugeRule.swapAdjacentRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post⟩ : Net) := by
          simp [GaugeRule.apply, swapAdjacentRowAt_prefix]
        simp only [applyRules, List.foldl_cons, hnet]
        have hpre' :
            PrefixUniform q
              (pre ++ l.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post)
              pre.length :=
          (prefixUniform_append_cons pre (L1.swapColsAtAdj row :: post)
            (l.swapRowsAtAdj row)).2
            ((prefixUniform_append_cons pre (L1 :: post) l).1 hpre)
        refine ih (l := l.swapRowsAtAdj row) (L1 := L1.swapColsAtAdj row)
          (post := post) hpre' (Layer.swapRowsAtAdj_uniform row hl) hrest
      · have hnet :
            GaugeRule.apply (GaugeRule.negateRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.negateRowAt row :: L1.negateColAt row :: post⟩ : Net) := by
          simp [GaugeRule.apply, negateRowAt_prefix]
        simp only [applyRules, List.foldl_cons, hnet]
        have hpre' :
            PrefixUniform q
              (pre ++ l.negateRowAt row :: L1.negateColAt row :: post)
              pre.length :=
          (prefixUniform_append_cons pre (L1.negateColAt row :: post)
            (l.negateRowAt row)).2
            ((prefixUniform_append_cons pre (L1 :: post) l).1 hpre)
        refine ih (l := l.negateRowAt row) (L1 := L1.negateColAt row)
          (post := post) hpre' (Layer.negateRowAt_uniform row hl) hrest

/-- 当前层逐行 scale 归一后，再接同层结构规则，前缀 `pre ++ [l]` 均匀为 1。 -/
theorem scaleThenStructural_prefixUniform (pre post : List Layer) (l L1 : Layer)
    (rules : List GaugeRule)
    (hpre : PrefixUniform 1 (pre ++ l :: L1 :: post) pre.length)
    (hshape : l.s.length = l.rows)
    (hrules : ∀ r ∈ rules,
      r = GaugeRule.swapAdjacent pre.length ∨
      (∃ row, r = GaugeRule.swapAdjacentRow pre.length row) ∨
      (∃ row, r = GaugeRule.negateRow pre.length row)) :
    PrefixUniform 1
      (applyRules rules
        ((scaleRulesUpTo pre.length l.rows).apply
          (⟨pre ++ l :: L1 :: post⟩ : Net))).layers
      (pre.length + 1) := by
  have hscale : (scaleRulesUpTo pre.length l.rows).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net) =
      (⟨pre ++ unitScaleLayer l :: L1 :: post⟩ : Net) := by
    simpa using scaleRulesUpTo_eq_unitScale pre (L1 :: post) l hshape
  rw [hscale]
  have hpre' : PrefixUniform 1 (pre ++ unitScaleLayer l :: L1 :: post) pre.length :=
    (prefixUniform_append_cons pre (L1 :: post) (unitScaleLayer l)).2
      ((prefixUniform_append_cons pre (L1 :: post) l).1 hpre)
  exact structuralRules_prefixUniform pre post (unitScaleLayer l) L1 rules
    hpre' (unitScaleLayer_uniform l) hrules

/-- scale 归一不改变任意输入上的前向。 -/
theorem forwardLayers_unitScale : ∀ (L : List Layer) (x : List Trit),
    forwardLayers (L.map unitScaleLayer) x = forwardLayers L x
  | [], _ => rfl
  | l :: ls, x => by
      simp only [List.map_cons, forwardLayers]
      rw [show (unitScaleLayer l).act x = l.act x from
        Layer.act_scale_indep l (List.replicate l.rows 1) x]
      exact forwardLayers_unitScale ls (l.act x)

theorem Net.forward_unitScale (n : Net) (x : List Trit) :
    ({ layers := n.layers.map unitScaleLayer } : Net).forward x = n.forward x :=
  forwardLayers_unitScale n.layers x

/-- 携带骨架块与 scale 尾块的真实分支。子状态同样丢掉已完成的当前层。 -/
def layerFullBranches : List Layer → List ((List Int × List Int) × List Layer)
  | l :: L1 :: post =>
      (List.range (candidateCount l)).map (fun i =>
        ((layerKey (candidateLayer l i), layerTail (candidateLayer l i)),
         candidateNextLayer L1 l i :: post))
  | _ => []

/-- 层表状态的叶子：骨架键与 scale 尾。 -/
def layerFinishFull : List Layer → List Int × List Int
  | [] => ([], [])
  | [l] => (layerKey l, layerTail l)
  | _ :: rest => layerFinishFull rest

/-- 层的维度指纹：`rows × cols`。候选层与列动作只改内容，不改这个指纹。 -/
def layerDims (l : Layer) : Nat × Nat := (l.rows, l.cols)

/-- 两个层栈逐位同维度。 -/
def StateDimsEq (L S : List Layer) : Prop :=
  S.map layerDims = L.map layerDims

theorem StateDimsEq.refl (L : List Layer) : StateDimsEq L L := rfl

theorem StateDimsEq.symm {L S : List Layer} (h : StateDimsEq L S) :
    StateDimsEq S L := Eq.symm h

theorem StateDimsEq.trans {A B C : List Layer}
    (h1 : StateDimsEq A B) (h2 : StateDimsEq B C) : StateDimsEq A C :=
  Eq.trans h2 h1

theorem StateDimsEq.length_eq {L S : List Layer} (h : StateDimsEq L S) :
    S.length = L.length := by
  have := congrArg List.length h
  simpa [StateDimsEq] using this

theorem StateDimsEq.drop {L S : List Layer} (h : StateDimsEq L S) (k : Nat) :
    StateDimsEq (L.drop k) (S.drop k) := by
  unfold StateDimsEq at *
  rw [List.map_drop, List.map_drop, h]

theorem layerDims_unitScale (l : Layer) :
    layerDims (unitScaleLayer l) = layerDims l := rfl

/-- 逐层做 scale 归一不改变层栈的维度指纹。 -/
theorem stateDimsEq_unitScale (L : List Layer) :
    StateDimsEq (L.map unitScaleLayer) L := by
  unfold StateDimsEq
  rw [List.map_map]
  apply List.map_congr_left
  intro l _hl
  rfl

theorem Layer.applyColSwaps_dims (idxs : List Nat) (l : Layer) :
    layerDims (l.applyColSwaps idxs) = layerDims l := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColSwaps_cons, ih]
      rfl

theorem Layer.applyColNegs_dims (idxs : List Nat) (l : Layer) :
    layerDims (l.applyColNegs idxs) = layerDims l := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColNegs_cons, ih]
      rfl

/-- `layerBranches` 的每个子状态比原状态少一层：完成的当前层被丢掉。 -/
theorem layerBranches_child_length {L : List Layer} {c : List Int × List Layer}
    (hc : c ∈ layerBranches L) : c.2.length + 1 = L.length := by
  cases L with
  | nil => simp [layerBranches] at hc
  | cons l L' =>
      cases L' with
      | nil => simp [layerBranches] at hc
      | cons L1 post =>
          simp only [layerBranches, List.mem_map] at hc
          obtain ⟨i, _hi, rfl⟩ := hc
          simp

/-- `layerBranches` 的每个子状态与“丢掉已完成当前层”的原状态逐位同维度。 -/
theorem layerBranches_child_dims {L : List Layer} {c : List Int × List Layer}
    (hc : c ∈ layerBranches L) : StateDimsEq (L.drop 1) c.2 := by
  cases L with
  | nil => simp [layerBranches] at hc
  | cons l L' =>
      cases L' with
      | nil => simp [layerBranches] at hc
      | cons L1 post =>
          simp only [layerBranches, List.mem_map] at hc
          obtain ⟨i, _hi, rfl⟩ := hc
          change layerDims (candidateNextLayer L1 l i) :: List.map layerDims post =
            layerDims L1 :: List.map layerDims post
          rw [show layerDims (candidateNextLayer L1 l i) = layerDims L1 from by
                unfold candidateNextLayer
                rw [Layer.applyColNegs_dims, Layer.applyColSwaps_dims]]

theorem Layer.applyColSwaps_rows (idxs : List Nat) (l : Layer) :
    (l.applyColSwaps idxs).rows = l.rows := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColSwaps_cons, ih]
      rfl

theorem Layer.applyColNegs_rows (idxs : List Nat) (l : Layer) :
    (l.applyColNegs idxs).rows = l.rows := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColNegs_cons, ih]
      rfl

theorem Layer.applyColSwaps_s (idxs : List Nat) (l : Layer) :
    (l.applyColSwaps idxs).s = l.s := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColSwaps_cons, ih]
      rfl

theorem Layer.applyColNegs_s (idxs : List Nat) (l : Layer) :
    (l.applyColNegs idxs).s = l.s := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColNegs_cons, ih]
      rfl

theorem candidateLayer_uniform {l : Layer} {q : Rat} {i : Nat}
    (hi : i < candidateCount l) (h : LayerUniformScale q l) :
    LayerUniformScale q (candidateLayer l i) := by
  unfold LayerUniformScale at *
  rw [candidateLayer]
  simp only [signedLayer]
  rw [h]
  have hpoint : ∀ r : Fin l.rows,
      scaleAt (List.replicate l.rows q)
        ((candidatePerm l.rows i).getD r.val 0) = q := by
    intro r
    have hplt : (candidatePerm l.rows i).getD r.val 0 < l.rows :=
      candidatePerm_lt (by simpa [candidateCount] using hi) r.isLt
    have hplt' : (candidatePerm l.rows i)[r.val]?.getD 0 < l.rows := by
      simpa [List.getD_eq_getElem?_getD] using hplt
    unfold scaleAt
    rw [List.getElem?_replicate]
    simp [hplt']
  calc
    (List.finRange l.rows).map (fun r =>
        scaleAt (List.replicate l.rows q)
          ((candidatePerm l.rows i).getD r.val 0))
        = (List.finRange l.rows).map (Function.const (Fin l.rows) q) := by
          apply List.map_congr_left
          intro r _hr
          exact hpoint r
    _ = List.replicate (List.finRange l.rows).length q := List.map_const
    _ = List.replicate l.rows q := by simp

theorem candidateNextLayer_uniform {L1 : Layer} {q : Rat}
    (h : LayerUniformScale q L1) (l : Layer) (i : Nat) :
    LayerUniformScale q (candidateNextLayer L1 l i) := by
  unfold LayerUniformScale at h ⊢
  unfold candidateNextLayer
  rw [Layer.applyColNegs_s, Layer.applyColSwaps_s,
      Layer.applyColNegs_rows, Layer.applyColSwaps_rows]
  exact h

theorem layerFullBranches_child_uniform {L : List Layer} {q : Rat}
    (h : StateUniformScale q L) {c : (List Int × List Int) × List Layer}
    (hc : c ∈ layerFullBranches L) : StateUniformScale q c.2 := by
  cases L with
  | nil => simp [layerFullBranches] at hc
  | cons l rest =>
      cases rest with
      | nil => simp [layerFullBranches] at hc
      | cons L1 post =>
          simp only [layerFullBranches, List.mem_map] at hc
          obtain ⟨i, _hi, rfl⟩ := hc
          intro x hx
          simp only [List.mem_cons] at hx
          rcases hx with rfl | hx
          · exact candidateNextLayer_uniform (h L1 (by simp)) l i
          · exact h x (by simp [hx])

/-- 同层 scale 全相同时，候选层的尾与候选编号无关。 -/
theorem candidateLayer_tail_eq_of_uniform {l : Layer} {q : Rat}
    (h : LayerUniformScale q l) {i j : Nat}
    (hi : i < candidateCount l) (hj : j < candidateCount l) :
    layerTail (candidateLayer l i) = layerTail (candidateLayer l j) := by
  have hi' := candidateLayer_uniform hi h
  have hj' := candidateLayer_uniform hj h
  unfold layerTail
  rw [hi', hj']
  rw [show (candidateLayer l i).rows = l.rows from rfl,
      show (candidateLayer l j).rows = l.rows from rfl]

/-- 同层 scale 全相同时，层的 scale 尾只由 `rows` 与公共有理数决定。 -/
theorem layerTail_eq_of_uniform_rows {l s : Layer} {q : Rat}
    (hl : LayerUniformScale q l) (hs : LayerUniformScale q s)
    (hr : l.rows = s.rows) :
    layerTail l = layerTail s := by
  unfold layerTail LayerUniformScale at *
  rw [hl, hs, hr]

/-- 层表状态的叶子键：最后一层（输出层）的层键。 -/
def layerFinish : List Layer → List Int
  | [] => []
  | [l] => layerKey l
  | _ :: rest => layerFinish rest

theorem layerFinishFull_fst (L : List Layer) :
    (layerFinishFull L).1 = layerFinish L := by
  induction L with
  | nil => rfl
  | cons l ls ih =>
      cases ls with
      | nil => rfl
      | cons l2 ls2 =>
          simp only [layerFinishFull, layerFinish]
          exact ih

/-- 逐位同维、两边 scale 都均匀时，叶子 scale 尾相同；这是 `fullPathsFrom`
    在零步处的尾相等。 -/
theorem layerFinishFull_snd_eq_of_dims_uniform (L S : List Layer) {q : Rat}
    (hd : StateDimsEq L S) (hL : StateUniformScale q L)
    (hS : StateUniformScale q S) :
    (layerFinishFull L).2 = (layerFinishFull S).2 := by
  induction L generalizing S with
  | nil =>
      cases S with
      | nil => rfl
      | cons s ss =>
          have hlen := StateDimsEq.length_eq hd
          have hlen0 := hlen
          simp only [List.length_cons, List.length_nil] at hlen0
          omega
  | cons l ls ih =>
      cases S with
      | nil =>
          have hlen := StateDimsEq.length_eq hd
          have hlen0 := hlen
          simp only [List.length_cons, List.length_nil] at hlen0
          omega
      | cons s ss =>
          cases ls with
          | nil =>
              cases ss with
              | nil =>
                  simp only [layerFinishFull]
                  have hdhead : layerDims s = layerDims l := by
                    simpa [StateDimsEq] using hd
                  have hr : l.rows = s.rows := by
                    rw [show l.rows = (layerDims l).1 from rfl,
                        show s.rows = (layerDims s).1 from rfl, hdhead]
                  exact layerTail_eq_of_uniform_rows (hL l (by simp))
                    (hS s (by simp)) hr
              | cons s2 ss2 =>
                  have hlen := StateDimsEq.length_eq hd
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
          | cons l2 ls =>
              cases ss with
              | nil =>
                  have hlen := StateDimsEq.length_eq hd
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
              | cons s2 ss2 =>
                  simp only [layerFinishFull]
                  exact ih (s2 :: ss2) (by simpa using StateDimsEq.drop hd 1)
                    (fun x hx => hL x (by simp [hx]))
                    (fun x hx => hS x (by simp [hx]))

theorem mem_layerBranches_of_mem_layerFullBranches {L : List Layer}
    {c : (List Int × List Int) × List Layer}
    (hc : c ∈ layerFullBranches L) : (c.1.1, c.2) ∈ layerBranches L := by
  cases L with
  | nil => simp [layerFullBranches] at hc
  | cons l rest =>
      cases rest with
      | nil => simp [layerFullBranches] at hc
      | cons L1 post =>
          simp only [layerFullBranches, layerBranches, List.mem_map] at hc ⊢
          obtain ⟨i, hi, rfl⟩ := hc
          exact ⟨i, hi, rfl⟩

/-- **逐位尾相等**：两条逐位同维、scale 都均匀的层栈，其固定深度完整路径
    的 scale 尾表逐位相同。 -/
theorem layerFullPaths_tail_eq_of_dims_uniform {n : Nat} {q : Rat} :
    ∀ (L S : List Layer), StateDimsEq L S →
      StateUniformScale q L → StateUniformScale q S →
    ∀ p ∈ fullPathsFrom layerFullBranches layerFinishFull n L,
    ∀ r ∈ fullPathsFrom layerFullBranches layerFinishFull n S,
      p.map (fun b => b.2) = r.map (fun b => b.2) := by
  induction n with
  | zero =>
      intro L S hd hL hS p hp r hr
      simp only [fullPathsFrom, List.mem_singleton] at hp hr
      rw [hp, hr]
      simp only [List.map_cons, List.map_nil]
      rw [layerFinishFull_snd_eq_of_dims_uniform L S hd hL hS]
  | succ n ih =>
      intro L S hd hL hS p hp r hr
      cases L with
      | nil => simp [layerFullBranches, fullPathsFrom] at hp
      | cons l rest =>
          cases rest with
          | nil => simp [layerFullBranches, fullPathsFrom] at hp
          | cons L1 post =>
              cases S with
              | nil =>
                  have hlen := StateDimsEq.length_eq hd
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
              | cons s srest =>
                  cases srest with
                  | nil =>
                      have hlen := StateDimsEq.length_eq hd
                      have hlen0 := hlen
                      simp only [List.length_cons, List.length_nil] at hlen0
                      omega
                  | cons S1 spost =>
                      simp only [fullPathsFrom, List.mem_flatMap, List.mem_map] at hp hr
                      obtain ⟨c, hc, pc, hpc, rfl⟩ := hp
                      obtain ⟨d, hdmem, rc, hrc, rfl⟩ := hr
                      have hcB := mem_layerBranches_of_mem_layerFullBranches hc
                      have hdB := mem_layerBranches_of_mem_layerFullBranches hdmem
                      have hcU := layerFullBranches_child_uniform hL hc
                      have hdU := layerFullBranches_child_uniform hS hdmem
                      have hcd : StateDimsEq c.2 d.2 := by
                        unfold StateDimsEq
                        have hc_eq : c.2.map layerDims =
                            (L1 :: post).map layerDims :=
                          layerBranches_child_dims hcB
                        have hd_eq : d.2.map layerDims =
                            (S1 :: spost).map layerDims :=
                          layerBranches_child_dims hdB
                        have hLS : (S1 :: spost).map layerDims =
                            (L1 :: post).map layerDims := by
                          show StateDimsEq (L1 :: post) (S1 :: spost)
                          exact StateDimsEq.drop hd 1
                        exact hd_eq.trans (hLS.trans hc_eq.symm)
                      have hhead : layerDims l = layerDims s := by
                        have hhead' := congrArg List.head? hd
                        simpa [StateDimsEq] using hhead'.symm
                      have hrows : l.rows = s.rows := by
                        simpa [layerDims] using congrArg Prod.fst hhead
                      have htail : c.1.2 = d.1.2 := by
                        have hc' := hc
                        have hd' := hdmem
                        simp only [layerFullBranches, List.mem_map] at hc' hd'
                        obtain ⟨i, hi, rfl⟩ := hc'
                        obtain ⟨j, hj, rfl⟩ := hd'
                        have hcu := candidateLayer_uniform (List.mem_range.mp hi)
                          (hL l (by simp))
                        have hdu := candidateLayer_uniform (List.mem_range.mp hj)
                          (hS s (by simp))
                        have hcr : (candidateLayer l i).rows =
                            (candidateLayer s j).rows := by
                          rw [show (candidateLayer l i).rows = l.rows from rfl,
                              show (candidateLayer s j).rows = s.rows from rfl,
                              hrows]
                        exact layerTail_eq_of_uniform_rows hcu hdu hcr
                      have hrec := ih c.2 d.2 hcd hcU hdU pc hpc rc hrc
                      simp only [List.map_cons]
                      rw [htail, hrec]

theorem layerFullBranches_skeleton : ∀ L : List Layer,
    (layerFullBranches L).map (fun c => (c.1.1, c.2)) = layerBranches L
  | [] => rfl
  | [_] => rfl
  | _ :: _ :: _ => by simp [layerFullBranches, layerBranches]

theorem mem_pathsFrom_of_mem_fullPathsFrom {n : Nat} {L : List Layer}
    {p : List (List Int × List Int)}
    (hp : p ∈ fullPathsFrom layerFullBranches layerFinishFull n L) :
    p.map (fun b => b.1) ∈ pathsFrom layerBranches layerFinish n L := by
  have h : ∀ (n : Nat) (L : List Layer) (p : List (List Int × List Int)),
      p ∈ fullPathsFrom layerFullBranches layerFinishFull n L →
      p.map (fun b => b.1) ∈ pathsFrom layerBranches layerFinish n L := by
    intro n
    induction n with
    | zero =>
        intro L p hp
        simp only [fullPathsFrom, List.mem_singleton] at hp
        subst p
        simp [pathsFrom, layerFinishFull_fst]
    | succ n ih =>
        intro L p hp
        simp only [fullPathsFrom, List.mem_flatMap, List.mem_map] at hp
        obtain ⟨c, hc, q, hq, rfl⟩ := hp
        rw [mem_pathsFrom_succ]
        exact ⟨(c.1.1, c.2), mem_layerBranches_of_mem_layerFullBranches hc,
          q.map (fun b => b.1), ih c.2 q hq, rfl⟩
  exact h n L p hp

/-- `layerBranches` 的分支键表恰是 `candidateKeys l`。 -/
theorem layerBranches_keys (l L1 : Layer) (post : List Layer) :
    (layerBranches (l :: L1 :: post)).map (fun c => c.1) = candidateKeys l := by
  simp [layerBranches, candidateKeys]

/-- 本层形状合法时，`layerBranches` 的各分支键等长。 -/
theorem layerBranches_uniform_of_shape {l L1 : Layer} {post : List Layer}
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ c ∈ layerBranches (l :: L1 :: post),
      ∀ c' ∈ layerBranches (l :: L1 :: post), c.1.length = c'.1.length := by
  intro c hc c' hc'
  have hc_key : c.1 ∈ candidateKeys l := by
    have hmem : c.1 ∈ (layerBranches (l :: L1 :: post)).map (fun x => x.1) :=
      List.mem_map.mpr ⟨c, hc, rfl⟩
    simpa [layerBranches_keys] using hmem
  have hc'_key : c'.1 ∈ candidateKeys l := by
    have hmem : c'.1 ∈ (layerBranches (l :: L1 :: post)).map (fun x => x.1) :=
      List.mem_map.mpr ⟨c', hc', rfl⟩
    simpa [layerBranches_keys] using hmem
  exact (candidateKeys_equal_length l hw hb hrow c.1 hc_key).trans
    (candidateKeys_equal_length l hw hb hrow c'.1 hc'_key).symm

/-! ## 形状不变量：把 `Live` 与分支键等长从真实层形状推出来 -/

/-- 单层形状：权重行数、偏置行数、`s` 长度都等于 `rows`，每行宽度等于 `cols`。 -/
def LayerShaped (l : Layer) : Prop :=
  l.w.length = l.rows ∧ l.b.length = l.rows ∧
    (∀ row ∈ l.w, row.length = l.cols) ∧ l.s.length = l.rows

/-- 整个层栈的形状：每一层都形状合法。 -/
def StateShaped (L : List Layer) : Prop := ∀ l ∈ L, LayerShaped l

/-- scale 归一保住单层形状：`w` / `b` / 行宽都不动，`s` 长度变成 `rows`。 -/
theorem unitScaleLayer_shaped (l : Layer) :
    LayerShaped l → LayerShaped (unitScaleLayer l) := by
  rintro ⟨hw, hb, hrow, _hs⟩
  exact ⟨hw, hb, hrow, by simp [unitScaleLayer]⟩

/-- 逐层 scale 归一保住整栈形状。 -/
theorem stateShaped_unitScale {L : List Layer} (h : StateShaped L) :
    StateShaped (L.map unitScaleLayer) := by
  intro l hl
  obtain ⟨l0, hl0, rfl⟩ := List.mem_map.mp hl
  exact unitScaleLayer_shaped l0 (h l0 hl0)

/-- 列换位保住层形状。 -/
theorem Layer.swapColsAtAdj_shaped (l : Layer) (i : Nat) :
    LayerShaped l → LayerShaped (l.swapColsAtAdj i) := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · show (l.w.map (fun row => swapTwoAt i row)).length = l.rows
    simp [hw]
  · exact hb
  · intro row hmem
    simp only [Layer.swapColsAtAdj, List.mem_map] at hmem
    obtain ⟨r, hr, rfl⟩ := hmem
    rw [swapTwoAt_length]
    exact hrow r hr
  · simpa [Layer.swapColsAtAdj] using hs

/-- 列取反保住层形状。 -/
theorem Layer.negateColAt_shaped (l : Layer) (i : Nat) :
    LayerShaped l → LayerShaped (l.negateColAt i) := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · show (l.w.map (fun row => row.set i ((row.getD i .Unknown).neg))).length = l.rows
    simp [hw]
  · exact hb
  · intro row hmem
    simp only [Layer.negateColAt, List.mem_map] at hmem
    obtain ⟨r, hr, rfl⟩ := hmem
    rw [List.length_set]
    exact hrow r hr
  · simpa [Layer.negateColAt] using hs

/-- 整行换位保住层形状。 -/
theorem Layer.swapRowsAdj_shaped (l : Layer) :
    LayerShaped l → LayerShaped l.swapRowsAdj := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · simpa [Layer.swapRowsAdj, CanonicalKey.swapTwo_length] using hw
  · simpa [Layer.swapRowsAdj, CanonicalKey.swapTwo_length] using hb
  · intro row hmem
    have hmem' : row ∈ swapTwo l.w := by simpa [Layer.swapRowsAdj] using hmem
    exact hrow row ((swapTwo_perm l.w).mem_iff.mp hmem')
  · simpa [Layer.swapRowsAdj, CanonicalKey.swapTwo_length] using hs

/-- 指定行换位保住层形状。 -/
theorem Layer.swapRowsAtAdj_shaped (l : Layer) (i : Nat) :
    LayerShaped l → LayerShaped (l.swapRowsAtAdj i) := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · simpa [Layer.swapRowsAtAdj, CanonicalKey.swapTwoAt_length] using hw
  · simpa [Layer.swapRowsAtAdj, CanonicalKey.swapTwoAt_length] using hb
  · intro row hmem
    have hmem' : row ∈ swapTwoAt i l.w := by simpa [Layer.swapRowsAtAdj] using hmem
    exact hrow row ((swapTwoAt_perm i l.w).mem_iff.mp hmem')
  · simpa [Layer.swapRowsAtAdj, CanonicalKey.swapTwoAt_length] using hs

/-- 列换位（非指定行版本）保住层形状。 -/
theorem Layer.swapColsAdj_shaped (l : Layer) :
    LayerShaped l → LayerShaped l.swapColsAdj := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · show (l.w.map swapTwo).length = l.rows
    simp [hw]
  · exact hb
  · intro row hmem
    simp only [Layer.swapColsAdj, List.mem_map] at hmem
    obtain ⟨r, hr, rfl⟩ := hmem
    rw [CanonicalKey.swapTwo_length]
    exact hrow r hr
  · simpa [Layer.swapColsAdj] using hs

/-- 整行取反保住层形状。 -/
theorem Layer.negateRowAt_shaped (l : Layer) (i : Nat) :
    LayerShaped l → LayerShaped (l.negateRowAt i) := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · show (l.w.set i (List.map Trit.neg (l.w.getD i []))).length = l.rows
    rw [List.length_set]
    exact hw
  · show (l.b.set i (l.b.getD i Ternary.Unknown).neg).length = l.rows
    rw [List.length_set]
    exact hb
  · intro row hmem
    by_cases hi : i < l.w.length
    · have hmem' :
          row ∈ l.w ∨ row = List.map Trit.neg (l.w.getD i []) :=
        List.mem_or_eq_of_mem_set (by simpa [Layer.negateRowAt] using hmem)
      rcases hmem' with hmem' | rfl
      · exact hrow row hmem'
      · rw [List.length_map]
        have hget : (l.w.getD i []).length = l.cols := by
          rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
          exact hrow _ (List.getElem_mem hi)
        exact hget
    · have hset : l.w.set i (List.map Trit.neg (l.w.getD i [])) = l.w :=
        List.set_eq_of_length_le (by omega)
      have hmem_set : row ∈ l.w.set i (List.map Trit.neg (l.w.getD i [])) := by
        simpa [Layer.negateRowAt] using hmem
      rw [hset] at hmem_set
      exact hrow row hmem_set
  · simpa [Layer.negateRowAt] using hs

/-- 整层换位保住整栈形状。 -/
theorem swapAdjacentAt_shaped (k : Nat) {L : List Layer}
    (h : StateShaped L) : StateShaped (swapAdjacentAt k L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [swapAdjacentAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [swapAdjacentAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [swapAdjacentAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.swapRowsAdj_shaped l (h l (by simp))
              · exact Layer.swapColsAdj_shaped l1 (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [swapAdjacentAt] using h
      | cons _ rest =>
          intro z hz
          rw [swapAdjacentAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

/-- 指定行换位保住整栈形状。 -/
theorem swapAdjacentRowAt_shaped (k row : Nat) {L : List Layer}
    (h : StateShaped L) : StateShaped (swapAdjacentRowAt k row L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [swapAdjacentRowAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [swapAdjacentRowAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [swapAdjacentRowAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.swapRowsAtAdj_shaped l row (h l (by simp))
              · exact Layer.swapColsAtAdj_shaped l1 row (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [swapAdjacentRowAt] using h
      | cons _ rest =>
          intro z hz
          rw [swapAdjacentRowAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

/-- 整行取反保住整栈形状。 -/
theorem negateRowAt_shaped (k row : Nat) {L : List Layer}
    (h : StateShaped L) : StateShaped (negateRowAt k row L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [negateRowAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [negateRowAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [negateRowAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.negateRowAt_shaped l row (h l (by simp))
              · exact Layer.negateColAt_shaped l1 row (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [negateRowAt] using h
      | cons _ rest =>
          intro z hz
          rw [negateRowAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

/-- 同层结构规则表保住整栈形状。 -/
theorem structuralRules_shaped (pre post : List Layer) (l L1 : Layer)
    (rules : List GaugeRule)
    (hstate : StateShaped (pre ++ l :: L1 :: post))
    (hrules : ∀ r ∈ rules,
      r = GaugeRule.swapAdjacent pre.length ∨
      (∃ row, r = GaugeRule.swapAdjacentRow pre.length row) ∨
      (∃ row, r = GaugeRule.negateRow pre.length row)) :
    StateShaped (applyRules rules (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  induction rules generalizing l L1 post with
  | nil => simpa [applyRules] using hstate
  | cons r rs ih =>
      have hr := hrules r (by simp)
      have hrest : ∀ x ∈ rs,
          x = GaugeRule.swapAdjacent pre.length ∨
          (∃ row, x = GaugeRule.swapAdjacentRow pre.length row) ∨
          (∃ row, x = GaugeRule.negateRow pre.length row) := by
        intro x hx
        exact hrules x (by simp [hx])
      rcases hr with rfl | ⟨row, rfl⟩ | ⟨row, rfl⟩
      · have hnet :
            GaugeRule.apply (GaugeRule.swapAdjacent pre.length)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.swapRowsAdj :: L1.swapColsAdj :: post⟩ : Net) := by
          simp [GaugeRule.apply, swapAdjacentAt_prefix]
        have hstate' : StateShaped
            (GaugeRule.apply (GaugeRule.swapAdjacent pre.length)
              (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
          simpa [GaugeRule.apply] using swapAdjacentAt_shaped pre.length hstate
        have hstate'' : StateShaped (pre ++ l.swapRowsAdj :: L1.swapColsAdj :: post) := by
          simpa [hnet] using hstate'
        simp only [applyRules, List.foldl_cons, hnet]
        exact ih (l := l.swapRowsAdj) (L1 := L1.swapColsAdj) (post := post)
          hstate'' hrest
      · have hnet :
            GaugeRule.apply (GaugeRule.swapAdjacentRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post⟩ : Net) := by
          simp [GaugeRule.apply, swapAdjacentRowAt_prefix]
        have hstate' : StateShaped
            (GaugeRule.apply (GaugeRule.swapAdjacentRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
          simpa [GaugeRule.apply] using
            swapAdjacentRowAt_shaped pre.length row hstate
        have hstate'' : StateShaped
            (pre ++ l.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post) := by
          simpa [hnet] using hstate'
        simp only [applyRules, List.foldl_cons, hnet]
        exact ih (l := l.swapRowsAtAdj row) (L1 := L1.swapColsAtAdj row)
          (post := post) hstate'' hrest
      · have hnet :
            GaugeRule.apply (GaugeRule.negateRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.negateRowAt row :: L1.negateColAt row :: post⟩ : Net) := by
          simp [GaugeRule.apply, negateRowAt_prefix]
        have hstate' : StateShaped
            (GaugeRule.apply (GaugeRule.negateRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
          simpa [GaugeRule.apply] using negateRowAt_shaped pre.length row hstate
        have hstate'' : StateShaped
            (pre ++ l.negateRowAt row :: L1.negateColAt row :: post) := by
          simpa [hnet] using hstate'
        simp only [applyRules, List.foldl_cons, hnet]
        exact ih (l := l.negateRowAt row) (L1 := L1.negateColAt row)
          (post := post) hstate'' hrest

/-- 整串列换位保住层形状。 -/
theorem Layer.applyColSwaps_shaped (l : Layer) :
    ∀ idxs : List Nat, LayerShaped l → LayerShaped (l.applyColSwaps idxs)
  | [], h => h
  | i :: is, h =>
      Layer.applyColSwaps_shaped (l.swapColsAtAdj i) is
        (Layer.swapColsAtAdj_shaped l i h)

/-- 整串列取反保住层形状。 -/
theorem Layer.applyColNegs_shaped (l : Layer) :
    ∀ idxs : List Nat, LayerShaped l → LayerShaped (l.applyColNegs idxs)
  | [], h => h
  | i :: is, h =>
      Layer.applyColNegs_shaped (l.negateColAt i) is
        (Layer.negateColAt_shaped l i h)

/-- 候选层保住层形状。 -/
theorem candidateLayer_shaped {l : Layer} {i : Nat}
    (hi : i < candidateCount l) (h : LayerShaped l) :
    LayerShaped (candidateLayer l i) := by
  rcases h with ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · exact signedLayer_w_length l
      (fun r => (candidatePerm l.rows i).getD r 0)
      (fun r => (candidateSigns l.rows i).getD r false)
  · exact signedLayer_b_length l
      (fun r => (candidatePerm l.rows i).getD r 0)
      (fun r => (candidateSigns l.rows i).getD r false)
  · intro row hmem
    have hp : ∀ r < l.rows, (candidatePerm l.rows i).getD r 0 < l.w.length := by
      intro r hr
      have hlt := candidatePerm_lt (by simpa [candidateCount] using hi) hr
      simpa [hw] using hlt
    have hrow' := signedLayer_row_length
      (p := fun r => (candidatePerm l.rows i).getD r 0)
      (signs := fun r => (candidateSigns l.rows i).getD r false) hp hrow row hmem
    exact hrow'
  · simp [candidateLayer, signedLayer]

/-- 下一层的列动作保住层形状。 -/
theorem candidateNextLayer_shaped {l L1 : Layer} {i : Nat}
    (h : LayerShaped L1) : LayerShaped (candidateNextLayer L1 l i) := by
  unfold candidateNextLayer
  exact Layer.applyColNegs_shaped _ _
    (Layer.applyColSwaps_shaped _ _ h)

/-- `layerBranches` 的每个子状态都保住层栈形状。 -/
theorem layerBranches_shaped {l L1 : Layer} {post : List Layer}
    (h : StateShaped (l :: L1 :: post)) {c : List Int × List Layer}
    (hc : c ∈ layerBranches (l :: L1 :: post)) : StateShaped c.2 := by
  obtain ⟨k, s'⟩ := c
  simp only [layerBranches, List.mem_map] at hc
  obtain ⟨i, _hi, hceq⟩ := hc
  cases hceq
  intro x hx
  simp only [List.mem_cons] at hx
  rcases hx with rfl | hx
  · exact candidateNextLayer_shaped (l := l) (L1 := L1) (i := i) (h L1 (by simp))
  · exact h x (by simp [hx])

/-- `layerBranches` 的每个子状态都保住层栈形状（按状态形状分情况）。 -/
theorem layerBranches_child_shaped {t : List Layer} (ht : StateShaped t)
    {c : List Int × List Layer} (hc : c ∈ layerBranches t) : StateShaped c.2 := by
  cases t with
  | nil => simp [layerBranches] at hc
  | cons l rest =>
      cases rest with
      | nil => simp [layerBranches] at hc
      | cons L1 post => exact layerBranches_shaped ht hc

/-- 形状合法的层栈上，`layerBranches` 的分支键等长。 -/
theorem layerBranches_uniform_of_state {t : List Layer} (ht : StateShaped t) :
    ∀ c ∈ layerBranches t, ∀ c' ∈ layerBranches t, c.1.length = c'.1.length := by
  cases t with
  | nil => intro c hc; simp [layerBranches] at hc
  | cons l rest =>
      cases rest with
      | nil => intro c hc; simp [layerBranches] at hc
      | cons L1 post =>
          intro c hc c' hc'
          exact layerBranches_uniform_of_shape (l := l) (L1 := L1) (post := post)
            (ht l (by simp)).1 (ht l (by simp)).2.1 (ht l (by simp)).2.2.1 c hc c' hc'

/-- 各行等长时行长之和等于行数乘行宽（本文件内的局部副本）。 -/
theorem sum_length_eq_length_mul_local : ∀ (w : List (List Trit)) (c : Nat),
    (∀ r ∈ w, r.length = c) → (w.map List.length).sum = w.length * c
  | [], _, _ => by simp
  | r :: rs, c, h => by
      simp only [List.map_cons, List.sum_cons, List.length_cons]
      rw [h r (by simp),
        sum_length_eq_length_mul_local rs c (fun x hx => h x (by simp [hx]))]
      rw [Nat.succ_mul]
      omega

/-- 形状合法层的层键长度只由 `rows` / `cols` 决定。 -/
theorem layerKey_length_of_shaped (l : Layer) (h : LayerShaped l) :
    (layerKey l).length = 2 + l.rows * l.cols + l.rows := by
  rw [layerKey_length, sum_length_eq_length_mul_local l.w l.cols h.2.2.1, h.1, h.2.1]

/-- `layerFinish` 的长度只由最后一层的维度决定：逐位同维度、两边形状合法时，
    叶子键长度相同。 -/
theorem layerFinish_length_eq_of_dims (L S : List Layer)
    (hL : StateShaped L) (hS : StateShaped S) (h : StateDimsEq L S) :
    (layerFinish L).length = (layerFinish S).length := by
  induction L generalizing S with
  | nil =>
      cases S with
      | nil => rfl
      | cons s ss =>
          have hlen := StateDimsEq.length_eq h
          have hlen0 := hlen
          simp only [List.length_cons, List.length_nil] at hlen0
          omega
  | cons l ls ih =>
      cases S with
      | nil =>
          have hlen := StateDimsEq.length_eq h
          have hlen0 := hlen
          simp only [List.length_cons, List.length_nil] at hlen0
          omega
      | cons s ss =>
          cases ls with
          | nil =>
              cases ss with
              | nil =>
                  simp only [layerFinish]
                  rw [layerKey_length_of_shaped l (hL l (by simp)),
                      layerKey_length_of_shaped s (hS s (by simp))]
                  have hd : layerDims s = layerDims l := by
                    simpa [StateDimsEq] using h
                  have hr : s.rows = l.rows := by
                    simpa [layerDims] using congrArg Prod.fst hd
                  have hc : s.cols = l.cols := by
                    simpa [layerDims] using congrArg Prod.snd hd
                  rw [hr, hc]
              | cons s2 ss2 =>
                  have hlen := StateDimsEq.length_eq h
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
          | cons l2 ls =>
              cases ss with
              | nil =>
                  have hlen := StateDimsEq.length_eq h
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
              | cons s2 ss2 =>
                  simp only [layerFinish]
                  exact ih (s2 :: ss2)
                    (fun x hx => hL x (by simp [hx]))
                    (fun x hx => hS x (by simp [hx]))
                    (by simpa using StateDimsEq.drop h 1)

/-- 两个层栈头层同维度、两边形状合法时，`layerBranches` 的分支键等长。 -/
theorem layerBranches_key_length_eq_of_head_dims
    {l L1 : Layer} {post : List Layer} {s S1 : Layer} {spost : List Layer}
    (hl : LayerShaped l) (hs : LayerShaped s) (hd : layerDims l = layerDims s) :
    ∀ c ∈ layerBranches (l :: L1 :: post),
    ∀ d ∈ layerBranches (s :: S1 :: spost), c.1.length = d.1.length := by
  intro c hc d hdmem
  simp only [layerBranches, List.mem_map] at hc hdmem
  obtain ⟨i, hi, rfl⟩ := hc
  obtain ⟨j, hj, rfl⟩ := hdmem
  have hci : i < candidateCount l := List.mem_range.mp hi
  have hcj : j < candidateCount s := List.mem_range.mp hj
  rw [layerKey_length_of_shaped _ (candidateLayer_shaped hci hl),
      layerKey_length_of_shaped _ (candidateLayer_shaped hcj hs)]
  change 2 + l.rows * l.cols + l.rows = 2 + s.rows * s.cols + s.rows
  rw [show l.rows = s.rows from by simpa [layerDims] using congrArg Prod.fst hd,
      show l.cols = s.cols from by simpa [layerDims] using congrArg Prod.snd hd]

/-- **逐位同维的两条层栈，其固定深度路径的块长表相同**：这是“逐位层键
    等长”前提的来源；`layerBranches` 保维度，因此每个分支键与叶子键的长度
    只由起始栈对应位置的维度决定。 -/
theorem layerBranches_blockLengths_eq_of_dims {n : Nat} :
    ∀ (L S : List Layer), StateShaped L → StateShaped S → StateDimsEq L S →
    ∀ p ∈ pathsFrom layerBranches layerFinish n L,
    ∀ q ∈ pathsFrom layerBranches layerFinish n S,
      p.map List.length = q.map List.length := by
  induction n with
  | zero =>
      intro L S hL hS hd p hp q hq
      simp only [pathsFrom, List.mem_singleton] at hp hq
      rw [hp, hq]
      simp only [List.map_cons, List.map_nil]
      rw [layerFinish_length_eq_of_dims L S hL hS hd]
  | succ n ih =>
      intro L S hL hS hd p hp q hq
      cases L with
      | nil => simp [layerBranches, pathsFrom] at hp
      | cons l rest =>
          cases rest with
          | nil => simp [layerBranches, pathsFrom] at hp
          | cons L1 post =>
              cases S with
              | nil =>
                  have hlen := StateDimsEq.length_eq hd
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
              | cons s srest =>
                  cases srest with
                  | nil =>
                      have hlen := StateDimsEq.length_eq hd
                      have hlen0 := hlen
                      simp only [List.length_cons, List.length_nil] at hlen0
                      omega
                  | cons S1 spost =>
                      rw [mem_pathsFrom_succ] at hp hq
                      obtain ⟨c, hc, pc, hpc, rfl⟩ := hp
                      obtain ⟨d, hdmem, qc, hqc, rfl⟩ := hq
                      have hc_shaped : StateShaped c.2 := layerBranches_child_shaped hL hc
                      have hd_shaped : StateShaped d.2 := layerBranches_child_shaped hS hdmem
                      have hcd : StateDimsEq c.2 d.2 := by
                        unfold StateDimsEq
                        have hc_eq : c.2.map layerDims =
                            (L1 :: post).map layerDims :=
                          layerBranches_child_dims hc
                        have hd_eq : d.2.map layerDims =
                            (S1 :: spost).map layerDims :=
                          layerBranches_child_dims hdmem
                        have hLS : (S1 :: spost).map layerDims =
                            (L1 :: post).map layerDims := by
                          show StateDimsEq (L1 :: post) (S1 :: spost)
                          exact StateDimsEq.drop hd 1
                        exact hd_eq.trans (hLS.trans hc_eq.symm)
                      have hhead : layerDims l = layerDims s := by
                        have hhead' := congrArg List.head? hd
                        simpa [StateDimsEq] using hhead'.symm
                      have hkey : c.1.length = d.1.length :=
                        layerBranches_key_length_eq_of_head_dims
                          (L1 := L1) (post := post) (S1 := S1) (spost := spost)
                          (hL l (by simp)) (hS s (by simp)) hhead c hc d hdmem
                      have htail := ih c.2 d.2 hc_shaped hd_shaped hcd pc hpc qc hqc
                      simp only [List.map_cons]
                      rw [hkey, htail]

theorem getD_map_length (p : List (List Int)) (i : Nat) :
    (p.map List.length).getD i 0 = (p.getD i []).length := by
  rw [List.getD_eq_getElem?_getD, List.getD_eq_getElem?_getD]
  cases h : p[i]? with
  | none => simp [List.getElem?_map, h]
  | some b => simp [List.getElem?_map, h]

/-- **逐位块长相等**：同一形状合法层栈的两条固定深度路径，逐位块长相同。 -/
theorem layerBranches_blockLengths_getD {n : Nat} {L : List Layer}
    (hL : StateShaped L) {p q : List (List Int)}
    (hp : p ∈ pathsFrom layerBranches layerFinish n L)
    (hq : q ∈ pathsFrom layerBranches layerFinish n L) :
    ∀ i, i < p.length → (p.getD i []).length = (q.getD i []).length := by
  have hlenmap := layerBranches_blockLengths_eq_of_dims L L hL hL
    (StateDimsEq.refl L) p hp q hq
  intro i _hi
  have hget : (p.map List.length).getD i 0 = (q.map List.length).getD i 0 := by
    rw [hlenmap]
  rwa [getD_map_length, getD_map_length] at hget

/-- **形状合法且有足够层数时，`layerBranches` 是活的**。 -/
theorem live_layerBranches : ∀ (n : Nat) (L : List Layer),
    n + 1 ≤ L.length → StateShaped L → Live layerBranches n L := by
  intro n
  induction n with
  | zero => intro L _ _; exact trivial
  | succ n ih =>
      intro L hlen hshape
      cases L with
      | nil => simp at hlen
      | cons l rest =>
          cases rest with
          | nil => simp at hlen
          | cons L1 post =>
              have hne : layerBranches (l :: L1 :: post) ≠ [] := by
                intro hnil
                have hlen0 : (List.range (candidateCount l)).length = 0 := by
                  simpa [layerBranches] using congrArg List.length hnil
                rw [List.length_range] at hlen0
                have hpos : 0 < candidateCount l := by
                  unfold candidateCount
                  exact Nat.mul_pos (GaugeIndex.fact_pos l.rows) (Nat.two_pow_pos l.rows)
                omega
              refine ⟨hne, ?_⟩
              intro c hc
              obtain ⟨k, s'⟩ := c
              simp only [layerBranches, List.mem_map] at hc
              obtain ⟨i, hi, hceq⟩ := hc
              cases hceq
              apply ih
              · have hpost : n ≤ post.length := by simpa using hlen
                show n + 1 ≤ (candidateNextLayer L1 l i :: post).length
                simp only [List.length_cons]
                omega
              · exact layerBranches_shaped hshape (by
                  simp only [layerBranches, List.mem_map]
                  exact ⟨i, hi, rfl⟩)

/-- **真实层栈的全局最小证书**：层栈形状合法、层数不少于 `n+1` 时，
    `layerPathsFrom` 中存在一条路径，不被 `pathsFrom` 中任何完整路径严格击败。
    这是 `exists_layerPath_global_min` 在 `candidateLayer` / `candidateNextLayer`
    上的实例。 -/
theorem layerBranches_exists_global_min {n : Nat} {L : List Layer}
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    ∃ p ∈ layerPathsFrom layerBranches layerFinish n L,
      ∀ alt ∈ pathsFrom layerBranches layerFinish n L,
        ¬ KeyLt (concatKeys alt) (concatKeys p) := by
  apply exists_layerPath_global_min (Inv := StateShaped)
  · exact hshape
  · intro t ht c hc
    exact layerBranches_child_shaped ht hc
  · exact live_layerBranches n L hlen hshape
  · intro t ht c hc c' hc'
    exact layerBranches_uniform_of_state ht c hc c' hc'

/-- **真实层栈的最小键等式**：`layerPathsFrom` 的 `keyMin?` 等于 `pathsFrom` 的
    `keyMin?`。这是 Rust `search` 返回的 best 值等于全枚举全局最小键的层表模型。 -/
theorem layerBranches_min_eq {n : Nat} {L : List Layer}
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    keyMin? ((layerPathsFrom layerBranches layerFinish n L).map concatKeys)
      = keyMin? ((pathsFrom layerBranches layerFinish n L).map concatKeys) := by
  exact keyMin?_layerPaths_eq_keyMin?_paths hshape
    (fun t ht c hc => layerBranches_child_shaped ht hc)
    (live_layerBranches n L hlen hshape)
    (fun t ht c hc c' hc' => layerBranches_uniform_of_state ht c hc c' hc')


def normalizeRuleListRows (struct : Nat → List GaugeRule) :
    List Nat → Nat → List GaugeRule
  | [], _ => []
  | [rows], k => [scaleRulesUpTo k rows]
  | rows :: rows1 :: rest, k =>
      [scaleRulesUpTo k rows] ++ struct k ++
        normalizeRuleListRows struct (rows1 :: rest) (k + 1)

/-- 把首层单独 scale 成 1 仍保持整栈形状。 -/
theorem stateShaped_unitScaleAt_head (pre restL : List Layer) (l x : Layer) :
    StateShaped (pre ++ l :: x :: restL) →
    StateShaped (pre ++ unitScaleLayer l :: x :: restL) := by
  intro h y hy
  rcases List.mem_append.mp hy with hy | hy
  · exact h y (by simp [hy])
  · simp only [List.mem_cons] at hy
    rcases hy with rfl | rfl | hy
    · exact unitScaleLayer_shaped l (h l (by simp))
    · exact h y (by simp)
    · exact h y (by simp [hy])

theorem normalizeRuleListRows_prefixUniform
    (struct : Nat → List GaugeRule)
    (hstruct : ∀ k r, r ∈ struct k →
      r = GaugeRule.swapAdjacent k ∨
      (∃ row, r = GaugeRule.swapAdjacentRow k row) ∨
      (∃ row, r = GaugeRule.negateRow k row)) :
    ∀ (rowsList : List Nat) (L : List Layer) (pre : List Layer) (k : Nat),
      rowsList = L.map (fun l => l.rows) →
      pre.length = k →
      PrefixUniform 1 (pre ++ L) k →
      StateShaped (pre ++ L) →
      PrefixUniform 1
        (applyRules (normalizeRuleListRows struct rowsList k)
          (⟨pre ++ L⟩ : Net)).layers
        (k + L.length) := by
  intro rowsList
  induction rowsList with
  | nil =>
      intro L pre k hrows hlen hpre hstate
      cases L with
      | nil =>
          simpa [normalizeRuleListRows, applyRules] using hpre
      | cons l rest =>
          simp at hrows
  | cons rows rest ih =>
      cases rest with
      | nil =>
          intro L pre k hrows hlen hpre hstate
          cases L with
          | nil => simp at hrows
          | cons l restL =>
              cases restL with
              | nil =>
                  simp only [List.map_cons, List.map_nil,
                    List.cons.injEq, and_true] at hrows
                  subst rows
                  have hlshape : l.s.length = l.rows :=
                    (hstate l (by simp)).2.2.2
                  have hscale := scaleRulesUpTo_apply_prefix pre [] l l.rows
                  rw [hlen] at hscale
                  change PrefixUniform 1
                    ((scaleRulesUpTo k l.rows).apply
                      (⟨pre ++ [l]⟩ : Net)).layers (k + 1)
                  rw [hscale]
                  have hpre' : PrefixUniform 1
                      (pre ++ [setScalesOneLayer l l.rows]) pre.length :=
                    (prefixUniform_append_cons pre [] (setScalesOneLayer l l.rows)).2
                      ((prefixUniform_append_cons pre [] l).1
                        (by simpa [← hlen] using hpre))
                  have := prefixUniform_succ_of_append pre []
                    (setScalesOneLayer l l.rows) hpre'
                    (setScalesOneLayer_uniform l hlshape)
                  simpa [hlen] using this
              | cons l1 restL => simp at hrows
      | cons rows1 rest =>
          have mainCase : ∀ (l x : Layer) (restL pre : List Layer) (k : Nat),
              rows :: rows1 :: rest = (l :: x :: restL).map (fun l => l.rows) →
              pre.length = k →
              PrefixUniform 1 (pre ++ l :: x :: restL) k →
              StateShaped (pre ++ l :: x :: restL) →
              PrefixUniform 1
                (applyRules (normalizeRuleListRows struct (rows :: rows1 :: rest) k)
                  (⟨pre ++ l :: x :: restL⟩ : Net)).layers
                (k + (l :: x :: restL).length) := by
            intro l x restL pre k hrows hlen hpre hstate
            rw [List.map_cons, List.map_cons] at hrows
            injection hrows with hrow hrowsTail
            injection hrowsTail with hrow1 hrowsRest
            let n0 : Net := ⟨pre ++ l :: x :: restL⟩
            let n2 : Net :=
              applyRules (struct k) ((scaleRulesUpTo k l.rows).apply n0)
            have hlshape : l.s.length = l.rows :=
              (hstate l (by simp)).2.2.2
            have hpre0 : PrefixUniform 1
                (pre ++ l :: x :: restL) pre.length := by
              simpa [← hlen] using hpre
            have hstructAt : ∀ r ∈ struct k,
                r = GaugeRule.swapAdjacent pre.length ∨
                (∃ row, r = GaugeRule.swapAdjacentRow pre.length row) ∨
                (∃ row, r = GaugeRule.negateRow pre.length row) := by
              intro r hr
              simpa [hlen] using hstruct k r hr
            have hblock : PrefixUniform 1 n2.layers (k + 1) := by
              have hb := scaleThenStructural_prefixUniform pre restL l x
                (struct k) hpre0 hlshape hstructAt
              simpa [n2, n0, hlen] using hb
            have hstateScale : StateShaped
                (pre ++ unitScaleLayer l :: x :: restL) :=
              stateShaped_unitScaleAt_head pre restL l x hstate
            have hscaleEq : (scaleRulesUpTo k l.rows).apply n0 =
                (⟨pre ++ unitScaleLayer l :: x :: restL⟩ : Net) := by
              have hb := scaleRulesUpTo_eq_unitScale pre (x :: restL) l hlshape
              simpa [n0, hlen] using hb
            have hstate2 : StateShaped n2.layers := by
              have hb := structuralRules_shaped pre restL
                (unitScaleLayer l) x (struct k) hstateScale hstructAt
              simpa [n2, hscaleEq] using hb
            have hlen2 : n2.layers.length =
                (pre ++ l :: x :: restL).length := by
              change (applyRules (struct k)
                ((scaleRulesUpTo k l.rows).apply n0)).layers.length =
                  (pre ++ l :: x :: restL).length
              rw [applyRules_layers_length, GaugeRule.apply_layers_length]
            let pre' : List Layer := n2.layers.take (k + 1)
            let suf : List Layer := n2.layers.drop (k + 1)
            have htake : pre' ++ suf = n2.layers := by
              simp [pre', suf]
            have hge : k + 1 ≤ n2.layers.length := by
              rw [hlen2]
              simp [hlen]
            have hpreLen : pre'.length = k + 1 := by
              simp only [pre', List.length_take]
              exact Nat.min_eq_left hge
            have hpreSuf : PrefixUniform 1 (pre' ++ suf) (k + 1) := by
              rw [htake]
              exact hblock
            have hstateSuf : StateShaped (pre' ++ suf) := by
              rw [htake]
              exact hstate2
            have hmapN2 : n2.layers.map (fun y => y.rows) =
                pre.map (fun y => y.rows) ++
                  l.rows :: x.rows :: restL.map (fun y => y.rows) := by
              change (applyRules (struct k)
                ((scaleRulesUpTo k l.rows).apply n0)).layers.map
                  (fun y => y.rows) = _
              rw [applyRules_rows, GaugeRule.apply_rows]
              simp [n0]
            have hdropMap : suf.map (fun y => y.rows) =
                (n2.layers.map (fun y => y.rows)).drop (k + 1) := by
              rw [List.map_drop]
            have hdrop : (n2.layers.map (fun y => y.rows)).drop (k + 1) =
                x.rows :: restL.map (fun y => y.rows) := by
              rw [hmapN2, List.drop_append]
              have hpreMapLen : (pre.map (fun y => y.rows)).length = k := by
                simp [hlen]
              rw [List.drop_eq_nil_of_le (by omega)]
              simp [hpreMapLen]
            have hrowsSuf : rows1 :: rest = suf.map (fun y => y.rows) := by
              rw [hdropMap, hdrop, ← hrow1, ← hrowsRest]
            have ihs := ih suf pre' (k + 1) hrowsSuf hpreLen hpreSuf hstateSuf
            have hsufLen : suf.length = (x :: restL).length := by
              simp only [suf, List.length_drop]
              rw [hlen2]
              simp [hlen]
              omega
            have harith : (k + 1) + suf.length =
                k + (l :: x :: restL).length := by
              rw [hsufLen]
              simp
              omega
            change PrefixUniform 1
              (applyRules
                ([scaleRulesUpTo k rows] ++ struct k ++
                  normalizeRuleListRows struct (rows1 :: rest) (k + 1)) n0).layers
              (k + (l :: x :: restL).length)
            have hstep : applyRules
                ([scaleRulesUpTo k rows] ++ struct k ++
                  normalizeRuleListRows struct (rows1 :: rest) (k + 1)) n0 =
                applyRules (normalizeRuleListRows struct (rows1 :: rest) (k + 1)) n2 := by
              rw [applyRules_append, applyRules_append, hrow]
              rfl
            rw [hstep]
            have hrecN2 : PrefixUniform 1
                (applyRules (normalizeRuleListRows struct (rows1 :: rest) (k + 1))
                  n2).layers ((k + 1) + suf.length) := by
              simpa [n2, n0, htake] using ihs
            simpa [harith] using hrecN2
          intro L pre k hrows hlen hpre hstate
          cases L with
          | nil => simp at hrows
          | cons l restL =>
              cases restL with
              | nil => simp at hrows
              | cons _ _ =>
                  exact mainCase l _ _ pre k hrows hlen hpre hstate

/-- 全前缀均匀就是整栈均匀。 -/
theorem prefixUniform_full {q : Rat} {L : List Layer}
    (h : StateUniformScale q L) : PrefixUniform q L L.length := by
  intro l hl
  exact h l (by simpa using hl)

/-- 整栈均匀也可写成全前缀均匀。 -/
theorem stateUniformScale_prefixUniform_full {q : Rat} {L : List Layer}
    (h : PrefixUniform q L L.length) : StateUniformScale q L := by
  intro l hl
  exact h l (by simpa using hl)

/-- 任意形状良好的层表，经任意逐层结构规则表归一后，所有 scale 都是 1。 -/
theorem normalizeRuleListRows_stateUniform
    (struct : Nat → List GaugeRule)
    (hstruct : ∀ k r, r ∈ struct k →
      r = GaugeRule.swapAdjacent k ∨
      (∃ row, r = GaugeRule.swapAdjacentRow k row) ∨
      (∃ row, r = GaugeRule.negateRow k row))
    (L : List Layer) (hstate : StateShaped L) :
    StateUniformScale 1
      (applyRules
        (normalizeRuleListRows struct (L.map (fun l => l.rows)) 0)
        (⟨L⟩ : Net)).layers := by
  apply stateUniformScale_prefixUniform_full
  have h0 : PrefixUniform 1 ([] ++ L) 0 := by simp [PrefixUniform]
  have h := normalizeRuleListRows_prefixUniform struct hstruct
    (L.map (fun l => l.rows)) L [] 0 rfl rfl h0 hstate
  rw [applyRules_layers_length]
  simpa using h

def firstNonzero (l : Layer) (row : Nat) : Option Trit :=
  ((l.w.getD row []) ++ [l.b.getD row .Unknown]).find?
    (fun t => match t with | .Unknown => false | _ => true)

/-- 一行的规范排序键：权重逐位转整数，末尾拼偏置；对应 Rust `row_key`。
    越界行按空权重与 `Unknown` 偏置处理，调用方应带 `row < l.rows`。 -/
def rowKey (l : Layer) (row : Nat) : List Int :=
  (l.w.getD row []).map Trit.toInt ++ [(l.b.getD row .Unknown).toInt]

theorem rowKey_length (l : Layer) (row : Nat) :
    (rowKey l row).length = (l.w.getD row []).length + 1 := by
  simp [rowKey]

/-- 形状良好且行号在界内时，行键长度恰为 `cols + 1`。 -/
theorem rowKey_length_eq (l : Layer) (row : Nat) (hr : row < l.rows)
    (hw : l.w.length = l.rows)
    (hrow : ∀ r ∈ l.w, r.length = l.cols) :
    (rowKey l row).length = l.cols + 1 := by
  rw [rowKey_length]
  have hlen : row < l.w.length := by omega
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hlen]
  simp [hrow (l.w[row]) (List.getElem_mem hlen)]

/-- 行键的字典序非严格序，对应 Rust `Vec<i8>` 的 `<=`（lexicographic）。

直接按列表结构定义，避免核心 `List.le_trans` / `List.le_total` 带来的
`Classical.choice`。 -/
def RowKeyLe : List Int → List Int → Prop
  | [], _ => True
  | _ :: _, [] => False
  | a :: as, b :: bs => a < b ∨ (a = b ∧ RowKeyLe as bs)

/-- 可执行的行键比较器，直接按列表结构递归，保持 choice-free。 -/
def rowKeyLeBool : List Int → List Int → Bool
  | [], _ => true
  | _ :: _, [] => false
  | a :: as, b :: bs =>
      decide (a < b) || (decide (a = b) && rowKeyLeBool as bs)

theorem rowKeyLeBool_eq_true_iff : ∀ (a b : List Int),
    rowKeyLeBool a b = true ↔ RowKeyLe a b
  | [], _ => by simp [rowKeyLeBool, RowKeyLe]
  | _ :: _, [] => by simp [rowKeyLeBool, RowKeyLe]
  | a :: as, b :: bs => by
      simp [rowKeyLeBool, RowKeyLe, rowKeyLeBool_eq_true_iff as bs]

theorem rowKeyLe_refl : ∀ a : List Int, RowKeyLe a a
  | [] => trivial
  | _ :: as => Or.inr ⟨rfl, rowKeyLe_refl as⟩

theorem rowKeyLe_trans : ∀ {a b c : List Int},
    RowKeyLe a b → RowKeyLe b c → RowKeyLe a c
  | [], _, _, _, _ => trivial
  | _ :: _, [], _, h, _ => by simp [RowKeyLe] at h
  | _ :: _, _ :: _, [], _, h => by simp [RowKeyLe] at h
  | a :: as, b :: bs, c :: cs, hab, hbc => by
      rcases hab with h | ⟨rfl, h⟩
      · rcases hbc with h' | ⟨rfl, _⟩
        · exact Or.inl (Int.lt_trans h h')
        · exact Or.inl h
      · rcases hbc with h' | ⟨rfl, h'⟩
        · exact Or.inl h'
        · exact Or.inr ⟨rfl, rowKeyLe_trans h h'⟩

theorem rowKeyLe_total : ∀ a b : List Int, RowKeyLe a b ∨ RowKeyLe b a
  | [], _ => Or.inl trivial
  | _ :: _, [] => Or.inr trivial
  | a :: as, b :: bs => by
      by_cases h : a < b
      · exact Or.inl (Or.inl h)
      · by_cases he : a = b
        · subst b
          rcases rowKeyLe_total as bs with h' | h'
          · exact Or.inl (Or.inr ⟨rfl, h'⟩)
          · exact Or.inr (Or.inr ⟨rfl, h'⟩)
        · exact Or.inr (Or.inl (by omega))

/-- 行键字典序反对称：双向非降意味着两个键相等。 -/
theorem rowKeyLe_antisymm : ∀ {a b : List Int},
    RowKeyLe a b → RowKeyLe b a → a = b
  | [], [], _, _ => rfl
  | [], _ :: _, _, hba => by simp [RowKeyLe] at hba
  | _ :: _, [], hab, _ => by simp [RowKeyLe] at hab
  | a :: as, b :: bs, hab, hba => by
      rcases hab with hlt | ⟨rfl, hle⟩
      · rcases hba with hlt' | ⟨_, _⟩ <;> omega
      · rcases hba with hlt' | ⟨_, hle'⟩
        · omega
        · exact congrArg (List.cons a) (rowKeyLe_antisymm hle hle')

/-- 隐藏层行键按非降序排列；这是 normalize 的行序规范形目标。

用 `List.range l.rows` 上的逐对序表达，强于相邻序，便于把
`mergeSort` 的 `Pairwise` 正确性直接接上。 -/
def SortedRowKeys (l : Layer) : Prop :=
  List.Pairwise (fun i j => RowKeyLe (rowKey l i) (rowKey l j))
    (List.range l.rows)

/-- `SortedRowKeys` 与“相邻行键非降”等价；后者正是 Rust oracle 测试的形状。 -/
theorem sortedRowKeys_iff_adjacent (l : Layer) :
    SortedRowKeys l ↔
      ∀ r, r + 1 < l.rows → RowKeyLe (rowKey l r) (rowKey l (r + 1)) := by
  constructor
  · intro h r hr
    rw [SortedRowKeys] at h
    have hrel := (List.pairwise_iff_getElem.mp h) r (r + 1)
      (by simpa [List.length_range] using (by omega : r < l.rows))
      (by simpa [List.length_range] using (by omega : r + 1 < l.rows))
      (by omega)
    simpa [List.getElem_range] using hrel
  · intro h
    rw [SortedRowKeys]
    apply List.pairwise_iff_getElem.mpr
    intro i j hi hj hij
    have hi' : i < l.rows := by simpa using hi
    have hj' : j < l.rows := by simpa using hj
    have hchain : ∀ d j, j = i + d → j < l.rows →
        RowKeyLe (rowKey l i) (rowKey l j) := by
      intro d
      induction d with
      | zero =>
          intro j hj _
          subst j
          simpa using rowKeyLe_refl (rowKey l i)
      | succ d ih =>
          intro j hj hjlt
          have hprev : RowKeyLe (rowKey l i) (rowKey l (i + d)) :=
            ih (i + d) rfl (by omega)
          have hadj : RowKeyLe (rowKey l (i + d)) (rowKey l (i + d + 1)) :=
            h (i + d) (by omega)
          rw [show j = i + d + 1 by omega]
          exact rowKeyLe_trans hprev hadj
    have hres := hchain (j - i) j (by omega) hj'
    simpa [List.getElem_range] using hres

/-- 需要整行取反的行号表：首个非零为 `False` 的行。 -/
def negateRows (l : Layer) : List Nat :=
  (List.range l.rows).filter (fun row =>
    match firstNonzero l row with
    | some .False => true
    | _ => false)

/-- 当前层的取反规则表。 -/
def negateRulesFor (l : Layer) (k : Nat) : List GaugeRule :=
  (negateRows l).map (fun row => GaugeRule.negateRow k row)

theorem negateRulesFor_mem (l : Layer) (k : Nat) {r : GaugeRule}
    (hr : r ∈ negateRulesFor l k) :
    ∃ row, r = GaugeRule.negateRow k row := by
  unfold negateRulesFor at hr
  rcases List.mem_map.mp hr with ⟨row, _hrow, rfl⟩
  exact ⟨row, rfl⟩

/-- Rust 结构规则表的形状：先逐行取反，再做一串相邻行换位。 -/
def structuralRulesFor (l : Layer) (k : Nat) (swaps : List Nat) : List GaugeRule :=
  negateRulesFor l k ++ swaps.map (fun row => GaugeRule.swapAdjacentRow k row)

theorem structuralRulesFor_allowed (l : Layer) (k : Nat) (swaps : List Nat) :
    ∀ r ∈ structuralRulesFor l k swaps,
      r = GaugeRule.swapAdjacent k ∨
      (∃ row, r = GaugeRule.swapAdjacentRow k row) ∨
      (∃ row, r = GaugeRule.negateRow k row) := by
  intro r hr
  unfold structuralRulesFor at hr
  rcases List.mem_append.mp hr with hr | hr
  · exact Or.inr (Or.inr (negateRulesFor_mem l k hr))
  · rcases List.mem_map.mp hr with ⟨row, _hrow, rfl⟩
    exact Or.inr (Or.inl ⟨row, rfl⟩)

/-- 按层表逐层取结构规则表；`swaps k` 是该层冒泡排序产生的相邻换位序列。 -/
def structuralRuleTable (layers : List Layer) (swaps : Nat → List Nat) :
    Nat → List GaugeRule :=
  fun k =>
    (layers[k]?).elim [] (fun l => structuralRulesFor l k (swaps k))

theorem structuralRuleTable_allowed (layers : List Layer) (swaps : Nat → List Nat) :
    ∀ k r, r ∈ structuralRuleTable layers swaps k →
      r = GaugeRule.swapAdjacent k ∨
      (∃ row, r = GaugeRule.swapAdjacentRow k row) ∨
      (∃ row, r = GaugeRule.negateRow k row) := by
  intro k r hr
  unfold structuralRuleTable at hr
  cases h : layers[k]? with
  | none => simp [h] at hr
  | some l =>
      simp [h] at hr
      exact structuralRulesFor_allowed l k _ r hr

/-- Rust 形状（取反 + 任意相邻换位序列）的结构规则表满足递归归一前提。 -/
theorem normalizeRuleListRows_stateUniform_rustShape
    (L : List Layer) (swaps : Nat → List Nat) (hstate : StateShaped L) :
    StateUniformScale 1
      (applyRules
        (normalizeRuleListRows (structuralRuleTable L swaps)
          (L.map (fun l => l.rows)) 0)
        (⟨L⟩ : Net)).layers :=
  normalizeRuleListRows_stateUniform (structuralRuleTable L swaps)
    (structuralRuleTable_allowed L swaps) L hstate

end StateSearch
end GaugeSearch
end WSP
end TritFormal























-- @proof-triple positive: layerFinish_length_eq_of_dims
-- @proof-triple negative: walk_none_iff
-- @proof-triple hardened: rowKeyLeBool_eq_true_iff
