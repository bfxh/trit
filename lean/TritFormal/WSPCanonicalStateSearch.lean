/-
trit-formal / WSPCanonicalStateSearch.lean

`WSPCanonicalLayerSearch` 的 `levels` 是固定的逐层候选表；真实 `search` 里，上一层
选中的行置换会经 `candidateNextLayer` 改写下一层，所以下一层的 `candidateKeys`
依赖当前分支。本文件把状态转移显式参数化，给出通用路径枚举、每步 argmin 过滤、
存活路径与全局最小键结论：

- `pathsFrom step finish n s` / `fullPathsFrom`：从状态 `s` 出发按 `step` 任选分支
  走 `n` 步，叶子由 `finish` 补齐；
- `minBranches step s`：只保留本步层键达到最小值的分支；`minBranches_best` /
  `minBranches_length_le`；
- `layerPathsFrom step finish n s`：每步只走 `minBranches` 的路径；
  `layerPathsFrom_subset_paths`；
- `Live` / `live_paths` / `live_layerPathsFrom`：每一步都有分支时路径表不空；
- `exists_layerPath_not_lt` / `exists_layerPath_global_min`：保留子树中的全局最小
  路径；
- `keyMin?_layerPaths_eq_keyMin?_paths`：过滤搜索算出的最小键等于全路径最小键。

兄弟去重与扫描成本树在 `WSPCanonicalStateSearchDedup`；具体层栈状态在
`WSPCanonicalStateSearchScale` / `WSPCanonicalStateSearchLayers`；形状不变量在
`WSPCanonicalStateSearchShaped`；归一规则、行键排序与结构规则表在
`WSPCanonicalStateSearchRules`。`key` 只是抽象代表元；`net_key` 去重还需要
“键相等 ⇒ 子树相同”的碰撞自由前提（`hcong`），`Net` 的 `stats` 与累计预算仍不在
这个模型里。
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

/-- 反例锚点：空分支表做 argmin 后不会是带占位分支的单元素表。 -/
private theorem minBranches_empty_ne_singleton :
    minBranches (fun _ : Unit => []) () ≠ ([([], ())] : List (List Int × Unit)) := by
  simp [minBranches, keyMin?]

-- @proof-triple positive: live_paths
-- @proof-triple negative: minBranches_empty_ne_singleton
-- @proof-triple hardened: exists_layerPath_global_min

end Generic

end StateSearch
end GaugeSearch
end WSP
end TritFormal

