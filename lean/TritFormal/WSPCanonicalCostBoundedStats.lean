/-
trit-formal / WSPCanonicalCostBoundedStats.lean

两列表层下界统计折叠的无预算部分已拆到 `WSPCanonicalCostBoundedStatsLayer`；
本文件把 `bounded` / 层下界接进**逐节点预算** DFS：

- 逐节点预算版 `searchBestCostCountsLayer` / `searchBestBoundedCostCountsLayer`：
  层下界早退只扣 1 个节点、不扣扫描；成功侧整记录统计等于无预算折叠，
  且剩余预算 = 初始预算 + 已消耗统计（`searchBestCostCountsLayer_some_stats` /
  `_some_used`），根入口有 `searchBestBoundedCostCountsLayer_some_stats`；
- zipper 实例在 `WSPCanonicalCostZipper`：用 `ZipperInv` 不变量把“只在可达形状
  状态上成立”的层键等长条件接进根调用。
-/

import TritFormal.WSPCanonicalCostBoundedStatsLayer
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

-- @proof-triple positive: searchBestCostCountsLayer_some_stats
-- @proof-triple negative: searchBestCostCountsLayer_succ_of_prefix
-- @proof-triple hardened: searchBestCostCountsLayer_some_used
