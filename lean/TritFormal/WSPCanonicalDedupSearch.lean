import TritFormal.WSPCanonicalBestSearch
import TritFormal.WSPCanonicalStateSearchRules
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace DedupSearch

open TritFormal.WSP
open TritFormal.WSP.CanonicalKey
open TritFormal.WSP.GaugeChoice
open TritFormal.WSP.GaugeCandidate
open TritFormal.WSP.GaugeRuleNet
open TritFormal.WSP.GaugeRuleSafe
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeSearch.BestSearch
open TritFormal.WSP.GaugeSearch.NetZipper
open TritFormal.WSP.GaugeSearch.NormalizeSearch

/-- **`seen` 去重不改变 `searchBest` 的最小键**：在键单射、分支键等长、可达不变量
    与存活前提下，逐层 incumbent 搜索返回的键，等于 `dedupPathsFrom`（只走
    `minBranches` 并按 `key` 做兄弟去重）的最小键。

    这条定理把 Rust `search` 的 `seen` 去重接到 `searchBest` 同一递归的键结果上：
    去重只删除与更早分支具有相同 `(分支键, 子状态键)` 的分支，键单射保证被删分支
    与保留分支是同一个子状态，所以全局最小键不变。 -/
theorem searchBest_key_eq_dedupPaths_min
    {σ : Type} {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {Inv : σ → Prop} {n : Nat} {s : σ}
    (hinj : ∀ t t', key t = key t' → t = t')
    (hinv : Inv s)
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hlive : Live step n s)
    (huni : ∀ t, Inv t → ∀ c ∈ step t, ∀ c' ∈ step t, c.1.length = c'.1.length) :
    (searchBest step finish n s).map (fun q => q.1)
      = keyMin? ((dedupPathsFrom step key finish n s).map concatKeys) := by
  rw [searchBest_key_eq_keyMin]
  have hstate :
      (statePathsFrom step finish n s).map (fun q => concatKeys q.1)
        = (pathsFrom step finish n s).map concatKeys := by
    rw [← statePathsFrom_keys]
    simp only [List.map_map, Function.comp_def]
  rw [hstate]
  exact ((keyMin?_dedupPaths_eq_layerPaths_of_injective hinj hlive).trans
    (keyMin?_layerPaths_eq_keyMin?_paths hinv hpres hlive huni)).symm

/-- **兄弟局部的去重覆盖**：同余前提只需要对同一节点的两个分支成立，不需要对
    任意两个状态成立。这是 zipper 的 `pre ++ cur` 切分问题的正确接口：同一父节点
    的兄弟共享 `pre`，整网键相等就能推出两个子状态相等。 -/
theorem exists_dedupPath_value_eq_local {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int}
    (hcong : ∀ {s : σ} {c c' : List Int × σ}, c ∈ step s → c' ∈ step s →
      key c.2 = key c'.2 →
        ∀ {m : Nat} {p : List (List Int)},
          p ∈ layerPathsFrom step finish m c.2 ↔
            p ∈ layerPathsFrom step finish m c'.2) :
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
      obtain ⟨c', hc', hbr, hkey⟩ :=
        exists_mem_dedupBranches (minBranches step s) hc
      have hq' : q ∈ layerPathsFrom step finish n c'.2 :=
        (hcong (s := s) (c := c) (c' := c') (m := n) (p := q)
          (minBranches_subset hc)
          (minBranches_subset
            (dedupBranches_subset (minBranches step s) hc')) hkey.symm).mp hq
      obtain ⟨q', hq'mem, hq'val⟩ := ih hq'
      refine ⟨c'.1 :: q',
        mem_dedupPathsFrom_succ.mpr ⟨c', hc', q', hq'mem, rfl⟩, ?_⟩
      simp only [concatKeys, hbr, hq'val]

/-- **兄弟局部前提下的最小键不变**：`dedupPathsFrom` 的 `keyMin?` 等于
    `layerPathsFrom` 的 `keyMin?`。 -/
theorem keyMin?_dedupPaths_eq_layerPaths_local {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int}
    (hcong : ∀ {s : σ} {c c' : List Int × σ}, c ∈ step s → c' ∈ step s →
      key c.2 = key c'.2 →
        ∀ {m : Nat} {p : List (List Int)},
          p ∈ layerPathsFrom step finish m c.2 ↔
            p ∈ layerPathsFrom step finish m c'.2)
    {n : Nat} {s : σ} (hlive : Live step n s) :
    keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)
      = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  have hLne : layerPathsFrom step finish n s ≠ [] := live_layerPathsFrom hlive
  obtain ⟨pL0, hpL0⟩ := List.exists_mem_of_ne_nil _ hLne
  obtain ⟨q0, hq0, _⟩ := exists_dedupPath_value_eq_local hcong hpL0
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
  obtain ⟨qD, hqD, hqDval⟩ := exists_dedupPath_value_eq_local hcong hpL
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

/-- 带可达不变量的 sibling-local 去重覆盖：每一步只需 `Inv s`，子状态由 `hpres`
    保持。 -/
theorem exists_dedupPath_value_eq_local_inv {σ : Type} {Inv : σ → Prop}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int}
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hcong : ∀ {s : σ}, Inv s → ∀ {c c' : List Int × σ},
      c ∈ step s → c' ∈ step s → key c.2 = key c'.2 →
        ∀ {m : Nat} {p : List (List Int)},
          p ∈ layerPathsFrom step finish m c.2 ↔
            p ∈ layerPathsFrom step finish m c'.2) :
    ∀ {n : Nat} {s : σ} {p : List (List Int)},
      Inv s → p ∈ layerPathsFrom step finish n s →
        ∃ q ∈ dedupPathsFrom step key finish n s,
          concatKeys q = concatKeys p := by
  intro n
  induction n with
  | zero =>
      intro s p _ hp
      simp [layerPathsFrom] at hp
      subst hp
      exact ⟨[finish s], by simp [dedupPathsFrom], rfl⟩
  | succ n ih =>
      intro s p hinv hp
      rw [mem_layerPathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      obtain ⟨c', hc', hbr, hkey⟩ :=
        exists_mem_dedupBranches (minBranches step s) hc
      have hc'step : c' ∈ step s :=
        minBranches_subset (dedupBranches_subset (minBranches step s) hc')
      have hcstep : c ∈ step s := minBranches_subset hc
      have hc'inv : Inv c'.2 := hpres s hinv c' hc'step
      have hq' : q ∈ layerPathsFrom step finish n c'.2 :=
        (hcong hinv (s := s) (c := c) (c' := c') (m := n) (p := q)
          hcstep hc'step hkey.symm).mp hq
      obtain ⟨q', hq'mem, hq'val⟩ := ih hc'inv hq'
      refine ⟨c'.1 :: q',
        mem_dedupPathsFrom_succ.mpr ⟨c', hc', q', hq'mem, rfl⟩, ?_⟩
      simp only [concatKeys, hbr, hq'val]

/-- 带可达不变量的 sibling-local 最小键不变。 -/
theorem keyMin?_dedupPaths_eq_layerPaths_local_inv {σ : Type} {Inv : σ → Prop}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int}
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hcong : ∀ {s : σ}, Inv s → ∀ {c c' : List Int × σ},
      c ∈ step s → c' ∈ step s → key c.2 = key c'.2 →
        ∀ {m : Nat} {p : List (List Int)},
          p ∈ layerPathsFrom step finish m c.2 ↔
            p ∈ layerPathsFrom step finish m c'.2)
    {n : Nat} {s : σ} (hinv : Inv s) (hlive : Live step n s) :
    keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)
      = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  have hLne : layerPathsFrom step finish n s ≠ [] := live_layerPathsFrom hlive
  obtain ⟨pL0, hpL0⟩ := List.exists_mem_of_ne_nil _ hLne
  obtain ⟨q0, hq0, _⟩ :=
    exists_dedupPath_value_eq_local_inv hpres hcong hinv hpL0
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
  obtain ⟨qD, hqD, hqDval⟩ :=
    exists_dedupPath_value_eq_local_inv hpres hcong hinv hpL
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

/-- zipper 整网键：`pre ++ cur` 的 `netKey`。 -/
def zipperFullKey (s : List Layer × List Layer) : List Int :=
  netKey (s.1 ++ s.2)

/-- **zipper 兄弟的整网键单射**：同一父节点的两个候选分支，若 `pre ++ cur` 的
    整网键相等，则两个子状态相等。兄弟共享 `pre`，所以 `netKey` 在 `pre ++ cur`
    上的单射性足够，不需要它在不同 `pre / cur` 切分间全局单射。 -/
theorem zipper_sibling_fullKey_inj
    {s : List Layer × List Layer} (hs : ZipperInv s)
    {c c' : List Int × (List Layer × List Layer)}
    (hc : c ∈ layerZipperStep s) (hc' : c' ∈ layerZipperStep s)
    (hkey : zipperFullKey c.2 = zipperFullKey c'.2) : c.2 = c'.2 := by
  rcases s with ⟨pre, L⟩
  cases L with
  | nil => simp [layerZipperStep] at hc
  | cons l rest =>
      cases rest with
      | nil => simp [layerZipperStep] at hc
      | cons L1 post =>
          simp only [layerZipperStep, List.mem_map] at hc hc'
          obtain ⟨i, hi, rfl⟩ := hc
          obtain ⟨j, hj, rfl⟩ := hc'
          have hci : ZipperInv
              (pre ++ [candidateLayer l i],
                candidateNextLayer L1 l i :: post) :=
            zipper_step_inv hs
              (fullLayerKey (candidateLayer l i),
                (pre ++ [candidateLayer l i],
                  candidateNextLayer L1 l i :: post))
              (by
                simp only [layerZipperStep, List.mem_map]
                exact ⟨i, hi, rfl⟩)
          have hcj : ZipperInv
              (pre ++ [candidateLayer l j],
                candidateNextLayer L1 l j :: post) :=
            zipper_step_inv hs
              (fullLayerKey (candidateLayer l j),
                (pre ++ [candidateLayer l j],
                  candidateNextLayer L1 l j :: post))
              (by
                simp only [layerZipperStep, List.mem_map]
                exact ⟨j, hj, rfl⟩)
          have hfull :
              (pre ++ [candidateLayer l i]) ++
                  (candidateNextLayer L1 l i :: post)
                = (pre ++ [candidateLayer l j]) ++
                    (candidateNextLayer L1 l j :: post) :=
            netKey_inj_of_state_shaped _ _ hci hcj (by
              simpa [zipperFullKey] using hkey)
          have hlen : (pre ++ [candidateLayer l i]).length
              = (pre ++ [candidateLayer l j]).length := by simp
          obtain ⟨hpre, hcur⟩ := List.append_inj hfull hlen
          exact Prod.ext hpre hcur

/-- zipper 兄弟局部的同余前提：同一父节点的两个分支，整网键相等即子树相同。 -/
theorem zipper_sibling_congr
    {s : List Layer × List Layer} (hs : ZipperInv s)
    {c c' : List Int × (List Layer × List Layer)}
    (hc : c ∈ layerZipperStep s) (hc' : c' ∈ layerZipperStep s)
    (hkey : zipperFullKey c.2 = zipperFullKey c'.2)
    {m : Nat} {p : List (List Int)} :
    p ∈ layerPathsFrom layerZipperStep layerZipperFinish m c.2 ↔
      p ∈ layerPathsFrom layerZipperStep layerZipperFinish m c'.2 := by
  rw [zipper_sibling_fullKey_inj hs hc hc' hkey]

/-- 与 `dedupPathsFrom` 同一条遍历，但每个叶子带回最终状态。 -/
def dedupStatePathsFrom {σ : Type} (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) :
    Nat → σ → List (List (List Int) × σ)
  | 0, s => [([finish s], s)]
  | n + 1, s =>
      (dedupBranches key (minBranches step s)).flatMap (fun c =>
        (dedupStatePathsFrom step key finish n c.2).map
          (fun q => (c.1 :: q.1, q.2)))

/-- `dedupStatePathsFrom` 在 `n+1` 步的成员分解。 -/
theorem mem_dedupStatePathsFrom_succ
    {σ : Type} {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {n : Nat} {s : σ}
    {p : List (List Int) × σ} :
    p ∈ dedupStatePathsFrom step key finish (n + 1) s ↔
      ∃ c ∈ dedupBranches key (minBranches step s),
        ∃ q ∈ dedupStatePathsFrom step key finish n c.2,
          p = (c.1 :: q.1, q.2) := by
  simp only [dedupStatePathsFrom, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩

/-- 带状态去重路径的键投影就是 `dedupPathsFrom`。 -/
theorem dedupStatePathsFrom_keys {σ : Type} (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) (n : Nat) (s : σ) :
    (dedupStatePathsFrom step key finish n s).map (fun q => q.1)
      = dedupPathsFrom step key finish n s := by
  induction n generalizing s with
  | zero => rfl
  | succ n ih =>
      simp only [dedupStatePathsFrom, dedupPathsFrom, List.map_flatMap,
        List.map_map]
      apply flatMap_congr
      intro c _hc
      rw [← ih]
      rw [fst_comp_cons]
      exact map_cons_map_fst (σ := σ) c.1
        (dedupStatePathsFrom step key finish n c.2)

/-- **带状态的代价树**：`keyCostTree` 的叶子键表逐项等于
    `dedupStatePathsFrom` 的拼接键表（统一前拼 `pre`）。这把预算树从“只存键”
    提升到“键表顺序与带状态路径表一致”，从而可以由 `walk` 返回的键定位到
    具体的 first-min 状态。 -/
theorem keys_keyCostTree_state {σ : Type}
    (step : σ → List (List Int × σ)) (key : σ → List Int) (finish : σ → List Int) :
    ∀ (n : Nat) (pre : List Int) (s : σ),
      (keyCostTree pre step key finish n s).keys
        = (dedupStatePathsFrom step key finish n s).map
            (fun q => pre ++ concatKeys q.1) := by
  intro n
  induction n with
  | zero =>
      intro pre s
      simp [keyCostTree, dedupStatePathsFrom,
        TritFormal.WSP.BudgetPair.CostTree.keys, concatKeys]
  | succ n ihn =>
      intro pre s
      simp only [keyCostTree, dedupStatePathsFrom,
        TritFormal.WSP.BudgetPair.CostTree.keys]
      rw [List.flatMap_map, List.map_flatMap]
      induction (dedupBranches key (minBranches step s)) with
      | nil => simp
      | cons c cs ihcs =>
          simp only [List.flatMap_cons]
          have hchild := ihn (pre ++ c.1) c.2
          have hcons : ∀ q : List (List Int),
              (pre ++ c.1) ++ concatKeys q = pre ++ concatKeys (c.1 :: q) := by
            intro q
            rw [concatKeys, List.append_assoc]
          rw [hchild, List.map_congr_left (fun q _ => hcons q.1), ihcs,
            List.map_map]
          rfl

/-- `walk` 成功返回的键表与带状态去重路径表逐项对齐。 -/
theorem walk_keyCostTree_state {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {nodes scans n : Nat} {s : σ} {ks : List (List Int)}
    (hwalk : TritFormal.WSP.BudgetPair.walk nodes scans
      [keyCostTree [] step key finish n s] = some ks) :
    ∃ qs, qs = dedupStatePathsFrom step key finish n s
      ∧ ks = qs.map (fun q => concatKeys q.1) := by
  refine ⟨dedupStatePathsFrom step key finish n s, rfl, ?_⟩
  have hks := (TritFormal.WSP.BudgetPair.walk_contract.mp hwalk).1
  rw [hks, keys_keyCostTree_state]
  simp

/-- **预算成功的 first-min 状态键**：`walk` 返回的键表的最小键，恰是
    `dedupStatePathsFrom` 上 first-min 状态路径的拼接键。 -/
theorem walk_keyCostTree_state_firstMin {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {nodes scans n : Nat} {s : σ} {ks : List (List Int)}
    (hwalk : TritFormal.WSP.BudgetPair.walk nodes scans
      [keyCostTree [] step key finish n s] = some ks)
    {qD : List (List Int) × σ}
    (hD : chooseFirstMinState? (dedupStatePathsFrom step key finish n s) = some qD) :
    some (concatKeys qD.1) = keyMin? ks := by
  obtain ⟨qs, hqs, hks⟩ := walk_keyCostTree_state hwalk
  subst qs
  have hkey := chooseFirstMinState?_key
    (dedupStatePathsFrom step key finish n s)
  rw [hD] at hkey
  simp only [Option.map_some] at hkey
  rw [hks, ← hkey]

/-- 带状态去重路径仍是“只走 argmin 分支”的状态路径。 -/
theorem dedupStatePathsFrom_subset_stateLayerPaths {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} :
    ∀ {n : Nat} {s : σ} {p : List (List Int) × σ},
      p ∈ dedupStatePathsFrom step key finish n s →
        p ∈ stateLayerPathsFrom step finish n s := by
  intro n
  induction n with
  | zero =>
      intro s p hp
      simpa [dedupStatePathsFrom, stateLayerPathsFrom] using hp
  | succ n ih =>
      intro s p hp
      rw [mem_dedupStatePathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      simp only [stateLayerPathsFrom, List.mem_flatMap, List.mem_map]
      exact ⟨c, dedupBranches_subset (minBranches step s) hc, q, ih hq, rfl⟩

/-- **兄弟去重不改变带状态搜索的最小键**：`dedupStatePathsFrom` 的最小键等于
    `stateLayerPathsFrom` 的最小键。 -/
theorem keyMin?_dedupStatePaths_eq_stateLayerPaths {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {n : Nat} {s : σ}
    (hinj : ∀ t t', key t = key t' → t = t')
    (hlive : Live step n s) :
    keyMin? ((dedupStatePathsFrom step key finish n s).map
        (fun q => concatKeys q.1))
      = keyMin? ((stateLayerPathsFrom step finish n s).map
        (fun q => concatKeys q.1)) := by
  have h1 :
      (dedupStatePathsFrom step key finish n s).map (fun q => concatKeys q.1)
        = (dedupPathsFrom step key finish n s).map concatKeys := by
    rw [map_concatKeys_fst, dedupStatePathsFrom_keys]
  have h2 :
      (stateLayerPathsFrom step finish n s).map (fun q => concatKeys q.1)
        = (layerPathsFrom step finish n s).map concatKeys := by
    rw [map_concatKeys_fst, stateLayerPathsFrom_keys]
  rw [h1, h2]
  exact keyMin?_dedupPaths_eq_layerPaths_of_injective hinj hlive

/-- 带可达不变量的 sibling-local 版本：带状态去重的最小键不变。 -/
theorem keyMin?_dedupStatePaths_eq_stateLayerPaths_local_inv {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {Inv : σ → Prop} {n : Nat} {s : σ}
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hcong : ∀ {s : σ}, Inv s → ∀ {c c' : List Int × σ},
      c ∈ step s → c' ∈ step s → key c.2 = key c'.2 →
        ∀ {m : Nat} {p : List (List Int)},
          p ∈ layerPathsFrom step finish m c.2 ↔
            p ∈ layerPathsFrom step finish m c'.2)
    (hinv : Inv s) (hlive : Live step n s) :
    keyMin? ((dedupStatePathsFrom step key finish n s).map
        (fun q => concatKeys q.1))
      = keyMin? ((stateLayerPathsFrom step finish n s).map
        (fun q => concatKeys q.1)) := by
  have h1 :
      (dedupStatePathsFrom step key finish n s).map (fun q => concatKeys q.1)
        = (dedupPathsFrom step key finish n s).map concatKeys := by
    rw [map_concatKeys_fst, dedupStatePathsFrom_keys]
  have h2 :
      (stateLayerPathsFrom step finish n s).map (fun q => concatKeys q.1)
        = (layerPathsFrom step finish n s).map concatKeys := by
    rw [map_concatKeys_fst, stateLayerPathsFrom_keys]
  rw [h1, h2]
  exact keyMin?_dedupPaths_eq_layerPaths_local_inv
    hpres hcong hinv hlive

/-- **`seen` 去重不改变选中的具体状态**：在键单射、存活、且 `fullKey` 把路径键
    与最终状态对齐并单射的前提下，`dedupStatePathsFrom` 上的 first-min 状态等于
    `stateLayerPathsFrom` 上的 first-min 状态。

    `fullKey` 在 zipper 实例中就是 `fun s => netKey (s.1 ++ s.2)`：
    `hfullD` / `hfullL` 由 `zipper_statePaths_fullKey` 提供，`hinjFull` 由
    `netKey_inj_of_state_shaped` 提供。 -/
theorem chooseFirstMinState?_dedupStatePaths_state_eq {σ : Type}
    {step : σ → List (List Int × σ)} {key : σ → List Int}
    {finish : σ → List Int} {fullKey : σ → List Int} {n : Nat} {s : σ}
    (hinj : ∀ t t', key t = key t' → t = t')
    (hlive : Live step n s)
    (hfullD : ∀ p ∈ dedupStatePathsFrom step key finish n s,
      concatKeys p.1 = fullKey p.2)
    (hfullL : ∀ p ∈ stateLayerPathsFrom step finish n s,
      concatKeys p.1 = fullKey p.2)
    (hinjFull : ∀ t t', fullKey t = fullKey t' → t = t')
    {qD qL : List (List Int) × σ}
    (hD : chooseFirstMinState? (dedupStatePathsFrom step key finish n s)
      = some qD)
    (hL : chooseFirstMinState? (stateLayerPathsFrom step finish n s) = some qL) :
    qD.2 = qL.2 := by
  have hDkey := chooseFirstMinState?_key
    (dedupStatePathsFrom step key finish n s)
  have hLkey := chooseFirstMinState?_key
    (stateLayerPathsFrom step finish n s)
  rw [hD] at hDkey
  rw [hL] at hLkey
  have hmin := keyMin?_dedupStatePaths_eq_stateLayerPaths
    (step := step) (key := key) (finish := finish) (n := n) (s := s) hinj hlive
  have hval : concatKeys qD.1 = concatKeys qL.1 := by
    have hD' : some (concatKeys qD.1)
        = keyMin? ((dedupStatePathsFrom step key finish n s).map
            (fun q => concatKeys q.1)) := by
      simpa using hDkey
    have hL' : some (concatKeys qL.1)
        = keyMin? ((stateLayerPathsFrom step finish n s).map
            (fun q => concatKeys q.1)) := by
      simpa using hLkey
    exact Option.some.inj (hD'.trans (hmin.trans hL'.symm))
  exact hinjFull qD.2 qL.2
    ((hfullD qD (chooseFirstMinState?_mem hD)).symm.trans
      (by rw [hval]; exact hfullL qL (chooseFirstMinState?_mem hL)))

/-- **zipper 上 `seen` 去重不改变 first-min 选中状态**：在至少一层、形状合法的
    层栈上，`dedupStatePathsFrom` 与 `stateLayerPathsFrom` 选出的具体状态相同。

    去重键取 `zipperFullKey s = netKey (s.1 ++ s.2)`。同余前提只用
    `zipper_sibling_congr`：同一父节点的兄弟共享 `pre`，整网键相等即子状态相等，
    不需要 `netKey` 在不同 `pre / cur` 切分间全局单射。 -/
theorem chooseFirstMinState?_dedupStatePaths_zipper_state_eq
    (L : List Layer) (hne : L ≠ []) (hshape : StateShaped L)
    {qD qL : List (List Int) × (List Layer × List Layer)}
    (hD : chooseFirstMinState?
      (dedupStatePathsFrom layerZipperStep zipperFullKey layerZipperFinish
        (L.length - 1) ([], L)) = some qD)
    (hL : chooseFirstMinState?
      (stateLayerPathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L)) = some qL) :
    qD.2 = qL.2 := by
  have hinv : ZipperInv ([], L) := by simpa [ZipperInv] using hshape
  have hlive : Live layerZipperStep (L.length - 1) ([], L) :=
    zipper_root_live hne
  have hmin := keyMin?_dedupStatePaths_eq_stateLayerPaths_local_inv
    (Inv := ZipperInv) (step := layerZipperStep) (key := zipperFullKey)
    (finish := layerZipperFinish) (n := L.length - 1) (s := ([], L))
    (fun t ht => zipper_step_inv ht)
    (fun {s} hs {c c'} hc hc' hkey {m} {p} =>
      zipper_sibling_congr hs hc hc' hkey)
    hinv hlive
  have hDkey := chooseFirstMinState?_key
    (dedupStatePathsFrom layerZipperStep zipperFullKey layerZipperFinish
      (L.length - 1) ([], L))
  have hLkey := chooseFirstMinState?_key
    (stateLayerPathsFrom layerZipperStep layerZipperFinish
      (L.length - 1) ([], L))
  rw [hD] at hDkey
  rw [hL] at hLkey
  have hval : concatKeys qD.1 = concatKeys qL.1 := by
    have hD' : some (concatKeys qD.1)
        = keyMin? ((dedupStatePathsFrom layerZipperStep zipperFullKey
            layerZipperFinish (L.length - 1) ([], L)).map
              (fun q => concatKeys q.1)) := by
      simpa using hDkey
    have hL' : some (concatKeys qL.1)
        = keyMin? ((stateLayerPathsFrom layerZipperStep layerZipperFinish
            (L.length - 1) ([], L)).map (fun q => concatKeys q.1)) := by
      simpa using hLkey
    exact Option.some.inj (hD'.trans (hmin.trans hL'.symm))
  have hqDmem := chooseFirstMinState?_mem hD
  have hqLmem := chooseFirstMinState?_mem hL
  have hqDstate : qD ∈ statePathsFrom layerZipperStep layerZipperFinish
      (L.length - 1) ([], L) :=
    mem_statePaths_of_mem_stateLayerPaths
      (dedupStatePathsFrom_subset_stateLayerPaths hqDmem)
  have hqLstate : qL ∈ statePathsFrom layerZipperStep layerZipperFinish
      (L.length - 1) ([], L) :=
    mem_statePaths_of_mem_stateLayerPaths hqLmem
  have hqDfull := zipper_statePaths_fullKey (pre := []) hqDstate
  have hqLfull := zipper_statePaths_fullKey (pre := []) hqLstate
  have hqDkey : concatKeys qD.1 = zipperFullKey qD.2 := by
    simpa [zipperFullKey, netKey_nil] using hqDfull
  have hqLkey : concatKeys qL.1 = zipperFullKey qL.2 := by
    simpa [zipperFullKey, netKey_nil] using hqLfull
  have hfullEq : zipperFullKey qD.2 = zipperFullKey qL.2 := by
    rw [← hqDkey, ← hqLkey]
    exact hval
  have hqDinv : ZipperInv qD.2 :=
    zipper_statePaths_inv (L.length - 1) ([], L) hinv qD hqDstate
  have hqLinv : ZipperInv qL.2 :=
    zipper_statePaths_inv (L.length - 1) ([], L) hinv qL hqLstate
  have hcat : qD.2.1 ++ qD.2.2 = qL.2.1 ++ qL.2.2 :=
    netKey_inj_of_state_shaped _ _ hqDinv hqLinv hfullEq
  have hpreEq : qD.2.1.length = qL.2.1.length := by
    rw [zipper_statePaths_pre_length (pre := []) hqDstate,
      zipper_statePaths_pre_length (pre := []) hqLstate]
  obtain ⟨hpre, hcur⟩ := List.append_inj hcat hpreEq
  exact Prod.ext hpre hcur

/-- **`searchBest` 的选中状态 = `seen` 去重后的 first-min 状态**：在至少一层、
    形状合法的层栈上，`searchBest` 返回的 `(pre, cur)` 与
    `dedupStatePathsFrom` 上的 first-min 状态相同。

    这条定理把 `searchBest` → `stateLayerPathsFrom`（无去重过滤）→
    `dedupStatePathsFrom`（带 `seen` 去重）两段接在一起，是 `seen` 去重对最终
    选中网不改变的端到端状态结论。 -/
theorem searchBest_state_eq_dedupStatePaths_zipper
    (L : List Layer) (hL : 1 ≤ L.length) (hshape : StateShaped L)
    {q : List Int × (List Layer × List Layer)}
    (hsearch : searchBest layerZipperStep layerZipperFinish
      (L.length - 1) ([], L) = some q)
    {qD : List (List Int) × (List Layer × List Layer)}
    (hD : chooseFirstMinState?
      (dedupStatePathsFrom layerZipperStep zipperFullKey layerZipperFinish
        (L.length - 1) ([], L)) = some qD) :
    q.2 = qD.2 := by
  have hne : L ≠ [] := by
    intro hnil
    rw [hnil] at hL
    simp at hL
  obtain ⟨qf, hqf, hq⟩ :=
    searchBest_zipper_state_eq_stateLayerPaths L hL hshape hsearch
  have hdq := chooseFirstMinState?_dedupStatePaths_zipper_state_eq
    L hne hshape hD hqf
  exact hq.trans hdq.symm

/-- **`seen` 去重后的 first-min 选中网 = `searchBest` 选中网**：在栈形输入上，
    对 `normalizeNet L` 的层栈做带 `seen` 去重的 first-min 选择，得到的 `(pre, cur)`
    与 `searchBest` / `canonicalize` 选中的具体网相同。

    这把 `searchBest_normalizeNet_state_eq_selected` 与
    `searchBest_state_eq_dedupStatePaths_zipper` 接在同一条结论上。 -/
theorem searchBest_dedup_normalizeNet_state_eq_selected
    (L : List Layer) (hL : 1 ≤ L.length) (hstack : StackShaped L) :
    ∃ q qD,
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
      chooseFirstMinState?
        (dedupStatePathsFrom layerZipperStep zipperFullKey layerZipperFinish
          ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some qD ∧
      qD.2 = q.2 ∧
      searchBest layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers) =
          some (netKey (q.2.1 ++ q.2.2), q.2) := by
  obtain ⟨q, hq, hsearch⟩ :=
    searchBest_normalizeNet_state_eq_selected L hL hstack
  have hlen : 1 ≤ (normalizeNet L).layers.length := by
    rw [normalizeNet_layers L hstack, normalizeLayers_length]
    exact hL
  have hshape : StateShaped (normalizeNet L).layers :=
    stackShaped_stateShaped _ (normalizeNet_layers_stackShaped L hstack)
  have hne : (normalizeNet L).layers ≠ [] := by
    intro hnil
    rw [hnil] at hlen
    simp at hlen
  have hlive : Live layerZipperStep ((normalizeNet L).layers.length - 1)
      ([], (normalizeNet L).layers) := zipper_root_live hne
  have hliveD : dedupPathsFrom layerZipperStep zipperFullKey layerZipperFinish
      ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers) ≠ [] :=
    live_dedupPathsFrom (step := layerZipperStep) (key := zipperFullKey)
      (finish := layerZipperFinish) hlive
  have hdedupNonempty :
      dedupStatePathsFrom layerZipperStep zipperFullKey layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers) ≠ [] := by
    intro hnil
    have hkeys := dedupStatePathsFrom_keys layerZipperStep zipperFullKey
      layerZipperFinish ((normalizeNet L).layers.length - 1)
      ([], (normalizeNet L).layers)
    rw [hnil] at hkeys
    exact hliveD hkeys.symm
  have hisSome := chooseFirstMinState?_isSome hdedupNonempty
  obtain ⟨qD, hD⟩ := Option.isSome_iff_exists.mp hisSome
  have hstate := searchBest_state_eq_dedupStatePaths_zipper
    (normalizeNet L).layers hlen hshape hsearch hD
  exact ⟨q, qD, hq, hD, hstate.symm, hsearch⟩

/-- **预算成功的 zipper 选中状态 = `searchBest` 的选中状态**：在真实 zipper
    过滤/去重树上，若节点/扫描预算成功，`walk` 返回键表的最小键由
    `dedupStatePathsFrom` 的 first-min 状态实现，且该状态与 `searchBest`
    返回的状态相同。这把预算截断从“键”推进到“具体 `(pre, cur)` 状态”。 -/
theorem walk_zipper_state_eq_searchBest (L : List Layer)
    (hL : 1 ≤ L.length) (hshape : StateShaped L)
    {nodes scans : Nat} {ks : List (List Int)}
    (hwalk : TritFormal.WSP.BudgetPair.walk nodes scans
      [keyCostTree [] layerZipperStep zipperFullKey layerZipperFinish
        (L.length - 1) ([], L)] = some ks)
    {qD : List (List Int) × (List Layer × List Layer)}
    (hD : chooseFirstMinState?
      (dedupStatePathsFrom layerZipperStep zipperFullKey layerZipperFinish
        (L.length - 1) ([], L)) = some qD)
    {q : List Int × (List Layer × List Layer)}
    (hsearch : searchBest layerZipperStep layerZipperFinish
      (L.length - 1) ([], L) = some q) :
    q.2 = qD.2 ∧ some (concatKeys qD.1) = keyMin? ks := by
  refine ⟨?_, ?_⟩
  · exact searchBest_state_eq_dedupStatePaths_zipper L hL hshape hsearch hD
  · exact walk_keyCostTree_state_firstMin hwalk hD

/-- **`normalizeNet` 输出上的预算成功选中状态**：若 zipper 过滤/去重树的
    节点/扫描预算成功，则 `dedupStatePathsFrom` 的 first-min 状态就是
    `normalizeNet` 选中的那个网，且它的拼接键等于 `walk` 返回键表的最小键。
    这把预算截断与真实 `normalizeNet` 的 first-min 选网接到同一个状态上。 -/
theorem normalizeNet_walk_state_eq_selected (L : List Layer)
    (hL : 1 ≤ L.length) (hstack : StackShaped L)
    {nodes scans : Nat} {ks : List (List Int)}
    (hwalk : TritFormal.WSP.BudgetPair.walk nodes scans
      [keyCostTree [] layerZipperStep zipperFullKey layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)] = some ks)
    {qD : List (List Int) × (List Layer × List Layer)}
    (hD : chooseFirstMinState?
      (dedupStatePathsFrom layerZipperStep zipperFullKey layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some qD) :
    ∃ q0 : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q0
        ∧ qD.2 = q0.2
        ∧ some (concatKeys qD.1) = keyMin? ks := by
  obtain ⟨q0, hsel0, hsearch0⟩ :=
    searchBest_normalizeNet_state_eq_selected L hL hstack
  have hlen : 1 ≤ (normalizeNet L).layers.length := by
    rw [normalizeNet_layers L hstack, normalizeLayers_length]
    exact hL
  have hshape : StateShaped (normalizeNet L).layers :=
    stackShaped_stateShaped _ (normalizeNet_layers_stackShaped L hstack)
  have hbridge := walk_zipper_state_eq_searchBest (normalizeNet L).layers
    hlen hshape hwalk hD hsearch0
  refine ⟨q0, hsel0, ?_, hbridge.2⟩
  rw [hbridge.1]

end DedupSearch
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: searchBest_key_eq_dedupPaths_min
-- @proof-triple negative: searchBest_dedup_normalizeNet_state_eq_selected
-- @proof-triple hardened: searchBest_state_eq_dedupStatePaths_zipper
