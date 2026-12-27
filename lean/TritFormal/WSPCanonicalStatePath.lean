/-
trit-formal / WSPCanonicalStatePath.lean

`pathsFrom` / `layerPathsFrom` 只保留逐层键，不保留叶子状态；要谈“搜索最后选中的
网”，必须把状态一起带出来。本文件先补通用状态路径模型：

- `statePathsFrom`：与 `pathsFrom` 同构，但每个叶子同时带回最终状态；
- `stateLayerPathsFrom`：只走 `minBranches` 的状态路径；
- `statePathsFrom_keys` / `stateLayerPathsFrom_keys`：投影回原来的键路径；
- `chooseMinState?`：按整键 `concatKeys` 选最小状态，相等时保留最后一个；
- `chooseMinState?_key` / `_mem` / `_key_isLowerBound`：选中状态的整键等于
  `keyMin?`、状态来自原路径表、且没有更小整键；
- `layerBranches_statePaths_min_eq`：把状态路径套到 `layerBranches` 上，过滤状态
  路径的最小整键等于全状态路径的最小整键。

边界：本文件只把“叶子状态”带出来，还没有把已完成的层累积成完整 `Net`；从
`layerBranches` 的剩余后缀恢复完整网需要 zipper/累积前缀模型，见后续模块。
-/

import TritFormal.WSPCanonicalStateSearchRules
import TritFormal.WSPGaugeChoice
import Init.RCases
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace StatePath

open TritFormal.WSP
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeChoice
open TritFormal.WSP.CanonicalKey

variable {σ : Type}

/-- `flatMap` 的函数外延，核心库没有现成的 `List.flatMap_congr`。 -/
theorem flatMap_congr {α β : Type} {l : List α} {f g : α → List β}
    (h : ∀ a ∈ l, f a = g a) : l.flatMap f = l.flatMap g := by
  induction l with
  | nil => rfl
  | cons a as ih =>
      simp only [List.flatMap_cons]
      rw [h a (by simp)]
      congr 1
      exact ih (fun b hb => h b (by simp [hb]))

/-- 与 `pathsFrom` 同构，但每个叶子同时带回最终状态。 -/
def statePathsFrom (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → σ → List (List (List Int) × σ)
  | 0, s => [([finish s], s)]
  | n + 1, s =>
      (step s).flatMap (fun c =>
        (statePathsFrom step finish n c.2).map (fun q => (c.1 :: q.1, q.2)))

/-- 只走 `minBranches` 的状态路径。 -/
def stateLayerPathsFrom (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → σ → List (List (List Int) × σ)
  | 0, s => [([finish s], s)]
  | n + 1, s =>
      (minBranches step s).flatMap (fun c =>
        (stateLayerPathsFrom step finish n c.2).map (fun q => (c.1 :: q.1, q.2)))

theorem map_cons_map_fst (a : List Int)
    (xs : List (List (List Int) × σ)) :
    List.map (fun q => a :: q.1) xs
      = List.map (fun p => a :: p) (List.map (fun q => q.1) xs) := by
  rw [List.map_map]
  rfl

theorem fst_comp_cons (a : List Int) :
    ((fun q : List (List Int) × σ => q.1) ∘
      (fun q : List (List Int) × σ => (a :: q.1, q.2)))
      = (fun q : List (List Int) × σ => a :: q.1) := rfl

theorem map_concatKeys_fst (xs : List (List (List Int) × σ)) :
    List.map (fun q => concatKeys q.1) xs
      = List.map concatKeys (List.map (fun q => q.1) xs) := by
  rw [List.map_map]
  rfl

theorem statePathsFrom_keys (step : σ → List (List Int × σ))
    (finish : σ → List Int) (n : Nat) (s : σ) :
    (statePathsFrom step finish n s).map (fun q => q.1)
      = pathsFrom step finish n s := by
  induction n generalizing s with
  | zero => rfl
  | succ n ih =>
      simp only [statePathsFrom, pathsFrom, List.map_flatMap, List.map_map]
      apply flatMap_congr
      intro c _hc
      rw [← ih]
      rw [fst_comp_cons]
      exact map_cons_map_fst (σ := σ) c.1 (statePathsFrom step finish n c.2)

theorem stateLayerPathsFrom_keys (step : σ → List (List Int × σ))
    (finish : σ → List Int) (n : Nat) (s : σ) :
    (stateLayerPathsFrom step finish n s).map (fun q => q.1)
      = layerPathsFrom step finish n s := by
  induction n generalizing s with
  | zero => rfl
  | succ n ih =>
      simp only [stateLayerPathsFrom, layerPathsFrom, List.map_flatMap, List.map_map]
      apply flatMap_congr
      intro c _hc
      rw [← ih]
      rw [fst_comp_cons]
      exact map_cons_map_fst (σ := σ) c.1 (stateLayerPathsFrom step finish n c.2)

/-- 从路径表里选一个达到最小整键的状态；相等时保留列表中最后一个。 -/
def chooseMinState? : List (List (List Int) × σ) → Option (List (List Int) × σ)
  | [] => none
  | q :: qs =>
      match chooseMinState? qs with
      | none => some q
      | some best => if keyLtBool (concatKeys q.1) (concatKeys best.1) then some q else some best

theorem chooseMinState?_key (ps : List (List (List Int) × σ)) :
    (chooseMinState? ps).map (fun q => concatKeys q.1)
      = keyMin? (ps.map (fun q => concatKeys q.1)) := by
  induction ps with
  | nil => rfl
  | cons q qs ih =>
      cases hrec : chooseMinState? qs with
      | none =>
          simp only [chooseMinState?, hrec, List.map_cons, keyMin?]
          rw [← ih, hrec]
          rfl
      | some best =>
          by_cases hlt : keyLtBool (concatKeys q.1) (concatKeys best.1) = true
          · simp only [chooseMinState?, hrec, hlt, List.map_cons, keyMin?]
            rw [← ih, hrec]
            simp [hlt]
          · simp only [chooseMinState?, hrec, hlt, List.map_cons, keyMin?]
            rw [← ih, hrec]
            simp [hlt]

theorem chooseMinState?_mem {ps : List (List (List Int) × σ)}
    {q : List (List Int) × σ} (h : chooseMinState? ps = some q) : q ∈ ps := by
  induction ps with
  | nil => simp [chooseMinState?] at h
  | cons r rs ih =>
      cases hrec : chooseMinState? rs with
      | none =>
          simp only [chooseMinState?, hrec] at h
          cases h
          exact List.mem_cons_self
      | some best =>
          by_cases hlt : keyLtBool (concatKeys r.1) (concatKeys best.1) = true
          · simp only [chooseMinState?, hrec, hlt] at h
            cases h
            exact List.mem_cons_self
          · have hltf : keyLtBool (concatKeys r.1) (concatKeys best.1) = false := by
              simpa using hlt
            simp only [chooseMinState?, hrec, hltf] at h
            cases h
            exact List.mem_cons_of_mem r (ih hrec)

theorem chooseMinState?_isSome {ps : List (List (List Int) × σ)}
    (h : ps ≠ []) : (chooseMinState? ps).isSome := by
  cases ps with
  | nil => contradiction
  | cons q qs =>
      cases hrec : chooseMinState? qs with
      | none => simp [chooseMinState?, hrec]
      | some best =>
          by_cases hlt : keyLtBool (concatKeys q.1) (concatKeys best.1) = true <;>
            simp [chooseMinState?, hrec, hlt]

/-- 从路径表里选一个达到最小整键的状态；相等时保留列表中第一个。
这是 Rust `search` 的 `if key < best_key` 语义：只有严格更小才替换。 -/
def chooseFirstMinState? : List (List (List Int) × σ) → Option (List (List Int) × σ)
  | [] => none
  | q :: qs =>
      match chooseFirstMinState? qs with
      | none => some q
      | some best =>
          if keyLtBool (concatKeys best.1) (concatKeys q.1) then some best else some q

theorem chooseFirstMinState?_key (ps : List (List (List Int) × σ)) :
    (chooseFirstMinState? ps).map (fun q => concatKeys q.1)
      = keyMin? (ps.map (fun q => concatKeys q.1)) := by
  induction ps with
  | nil => rfl
  | cons q qs ih =>
      cases hrec : chooseFirstMinState? qs with
      | none =>
          simp only [chooseFirstMinState?, hrec, List.map_cons, keyMin?]
          rw [← ih, hrec]
          rfl
      | some best =>
          have hbest : some (concatKeys best.1)
              = keyMin? (qs.map (fun q => concatKeys q.1)) := by
            have h := ih
            rw [hrec] at h
            simpa using h
          by_cases hlt : keyLtBool (concatKeys best.1) (concatKeys q.1) = true
          · have hqbest : keyLtBool (concatKeys q.1) (concatKeys best.1) = false := by
              have hlt' : KeyLt (concatKeys best.1) (concatKeys q.1) :=
                (keyLtBool_eq_true_iff _ _).mp hlt
              have hnot : ¬ KeyLt (concatKeys q.1) (concatKeys best.1) :=
                KeyLt.asymm hlt'
              have hnot' : ¬ keyLtBool (concatKeys q.1) (concatKeys best.1) = true := by
                intro h
                exact hnot ((keyLtBool_eq_true_iff _ _).mp h)
              simpa using hnot'
            simp [chooseFirstMinState?, hrec, hlt, List.map_cons]
            simp only [keyMin?]
            rw [← hbest]
            simp [hqbest]
          · have hqbest : keyLtBool (concatKeys q.1) (concatKeys best.1) = true ∨
                concatKeys q.1 = concatKeys best.1 := by
              rcases KeyLt.trichotomy_total (concatKeys q.1) (concatKeys best.1) with
                h | h | h
              · exact Or.inl ((keyLtBool_eq_true_iff _ _).mpr h)
              · exact Or.inr h
              · have hbestq : keyLtBool (concatKeys best.1) (concatKeys q.1) = true :=
                  (keyLtBool_eq_true_iff _ _).mpr h
                exact absurd hbestq hlt
            simp [chooseFirstMinState?, hrec, hlt, List.map_cons]
            simp only [keyMin?]
            rw [← hbest]
            rcases hqbest with hq | heq
            · simp [hq]
            · simp [heq]

theorem chooseFirstMinState?_mem {ps : List (List (List Int) × σ)}
    {q : List (List Int) × σ} (h : chooseFirstMinState? ps = some q) : q ∈ ps := by
  induction ps with
  | nil => simp [chooseFirstMinState?] at h
  | cons r rs ih =>
      cases hrec : chooseFirstMinState? rs with
      | none =>
          simp only [chooseFirstMinState?, hrec] at h
          cases h
          exact List.mem_cons_self
      | some best =>
          by_cases hlt : keyLtBool (concatKeys best.1) (concatKeys r.1) = true
          · simp only [chooseFirstMinState?, hrec, hlt] at h
            cases h
            exact List.mem_cons_of_mem r (ih hrec)
          · simp only [chooseFirstMinState?, hrec, hlt] at h
            cases h
            exact List.mem_cons_self

theorem chooseFirstMinState?_isSome {ps : List (List (List Int) × σ)}
    (h : ps ≠ []) : (chooseFirstMinState? ps).isSome := by
  cases ps with
  | nil => contradiction
  | cons q qs =>
      cases hrec : chooseFirstMinState? qs with
      | none => simp [chooseFirstMinState?, hrec]
      | some best =>
          by_cases hlt : keyLtBool (concatKeys best.1) (concatKeys q.1) = true <;>
            simp [chooseFirstMinState?, hrec, hlt]

theorem chooseMinState?_key_mem {ps : List (List (List Int) × σ)}
    {q : List (List Int) × σ} (h : chooseMinState? ps = some q) :
    concatKeys q.1 ∈ ps.map (fun r => concatKeys r.1) := by
  exact List.mem_map_of_mem (f := fun r => concatKeys r.1) (chooseMinState?_mem h)

theorem chooseMinState?_key_isLowerBound {ps : List (List (List Int) × σ)}
    {q : List (List Int) × σ} (h : chooseMinState? ps = some q) :
    ∀ r ∈ ps, ¬ KeyLt (concatKeys r.1) (concatKeys q.1) := by
  have hkey := chooseMinState?_key ps
  rw [h] at hkey
  have hm : keyMin? (ps.map (fun r => concatKeys r.1)) = some (concatKeys q.1) := by
    simpa using hkey.symm
  intro r hr
  exact keyMin?_isLowerBound hm (concatKeys r.1)
    (List.mem_map_of_mem (f := fun r => concatKeys r.1) hr)

/-- 把状态路径套到 `layerBranches`：过滤状态路径的最小整键等于全状态路径的最小整键。 -/
theorem layerBranches_statePaths_min_eq {n : Nat} {L : List Layer}
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    keyMin? ((stateLayerPathsFrom layerBranches layerFinish n L).map
        (fun q => concatKeys q.1))
      = keyMin? ((statePathsFrom layerBranches layerFinish n L).map
        (fun q => concatKeys q.1)) := by
  have h1 : (stateLayerPathsFrom layerBranches layerFinish n L).map
        (fun q => concatKeys q.1)
      = (layerPathsFrom layerBranches layerFinish n L).map concatKeys := by
    rw [map_concatKeys_fst, stateLayerPathsFrom_keys]
  have h2 : (statePathsFrom layerBranches layerFinish n L).map
        (fun q => concatKeys q.1)
      = (pathsFrom layerBranches layerFinish n L).map concatKeys := by
    rw [map_concatKeys_fst, statePathsFrom_keys]
  rw [h1, h2]
  exact layerBranches_min_eq hlen hshape

end StatePath
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: layerBranches_statePaths_min_eq
-- @proof-triple negative: chooseMinState
-- @proof-triple hardened: flatMap_congr
