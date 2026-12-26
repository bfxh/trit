/-
trit-formal / WSPCanonicalCostSearchExact.lean

`WSPCanonicalCostSearch` 的成功侧预算精确性续篇：成功时剩余预算守恒、整记录
统计量等于无预算统计折叠、选中最优状态与原剪枝搜索一致，以及预算单调性。
基础定义与成功侧统计精确性留在 `TritFormal.WSPCanonicalCostSearch`。
-/

import TritFormal.WSPCanonicalCostSearch

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace CostSearch

open BestSearch
open PrunedSearch
open FuelSearch

/-- 成功时，返回的两个剩余预算恰好是初始预算加已消耗统计量。 -/
theorem searchBestCost_some_used {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      uN = usedN + st.nodes ∧ uS = usedS + st.scanned := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestCost] at h
      split at h
      · cases h
      · simp only [Option.some.injEq, Prod.mk.injEq] at h
        rcases h with ⟨rfl, rfl, rfl⟩
        simp
  | succ n ih =>
      intro pre s usedN usedS best st uN uS h
      cases best with
      | none =>
          simp only [searchBestCost, pruneNow] at h
          by_cases hn : usedN + 1 > nodeCap
          · simp [hn] at h
          · by_cases hs : usedS + (all s).length > scanCap
            · simp [hn, hs] at h
            · have hfold : (kept s).foldl (fun acc c =>
                  match acc with
                  | none => none
                  | some (st, uN, uS) =>
                      match searchBestCost all kept finish nodeCap scanCap n (pre ++ c.1) c.2
                          uN uS st.best with
                      | none => none
                      | some (st', uN', uS') =>
                          some ({ best := st'.best,
                                  nodes := st.nodes + st'.nodes,
                                  scanned := st.scanned + st'.scanned,
                                  pruned := st.pruned + st'.pruned,
                                  leaves := st.leaves + st'.leaves }, uN', uS'))
                  (some ({ best := none, nodes := 1, scanned := (all s).length,
                           pruned := 0, leaves := 0 }, usedN + 1,
                    usedS + (all s).length)) =
                some (st, uN, uS) := by
                simp [hn, hs] at h
                exact h
              let base : SearchStats σ :=
                { best := none, nodes := 1, scanned := (all s).length,
                  pruned := 0, leaves := 0 }
              have hused := fold_some_used_aux all kept finish nodeCap scanCap n pre ih
                (kept s) base (usedN + 1) (usedS + (all s).length) hfold
              dsimp [base] at hused ⊢
              constructor <;> omega
      | some b =>
          simp only [searchBestCost, pruneNow] at h
          by_cases hn : usedN + 1 > nodeCap
          · simp [hn] at h
          · by_cases hp : prefixPruneExact pre b.1 = true
            · simp [hn, hp] at h
              rcases h with ⟨hst, huN, huS⟩
              rw [← hst, ← huN, ← huS]
              simp
            · have hpf : prefixPruneExact pre b.1 = false := by simpa using hp
              by_cases hs : usedS + (all s).length > scanCap
              · simp [hn, hpf, hs] at h
              · have hfold : (kept s).foldl (fun acc c =>
                    match acc with
                    | none => none
                    | some (st, uN, uS) =>
                        match searchBestCost all kept finish nodeCap scanCap n (pre ++ c.1) c.2
                            uN uS st.best with
                        | none => none
                        | some (st', uN', uS') =>
                            some ({ best := st'.best,
                                    nodes := st.nodes + st'.nodes,
                                    scanned := st.scanned + st'.scanned,
                                    pruned := st.pruned + st'.pruned,
                                    leaves := st.leaves + st'.leaves }, uN', uS'))
                    (some ({ best := some b, nodes := 1, scanned := (all s).length,
                             pruned := 0, leaves := 0 }, usedN + 1,
                      usedS + (all s).length)) =
                  some (st, uN, uS) := by
                  simp [hn, hpf, hs] at h
                  exact h
                let base : SearchStats σ :=
                  { best := some b, nodes := 1, scanned := (all s).length,
                    pruned := 0, leaves := 0 }
                have hused := fold_some_used_aux all kept finish nodeCap scanCap n pre ih
                  (kept s) base (usedN + 1) (usedS + (all s).length) hfold
                dsimp [base] at hused ⊢
                constructor <;> omega

/-- 成功时同时给出：统计量精确、剩余节点预算、剩余扫描预算。 -/
theorem searchBestCost_some_stats_used {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat)
    (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
    (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat}
    (h : searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
      = some (st, uN, uS)) :
    st = searchBestStatsCost all kept finish n pre s best ∧
      uN = usedN + st.nodes ∧ uS = usedS + st.scanned :=
  ⟨searchBestCost_some_stats all kept finish nodeCap scanCap n pre s usedN usedS best h,
   (searchBestCost_some_used all kept finish nodeCap scanCap n pre s usedN usedS best h).1,
   (searchBestCost_some_used all kept finish nodeCap scanCap n pre s usedN usedS best h).2⟩

/-- 根调用成功时，返回的统计量就是 `searchBestStatsCost` 的统计量。 -/
theorem searchBestBoundedCost_some_stats {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodes scans n : Nat) (s : σ)
    {st : SearchStats σ}
    (h : searchBestBoundedCost all kept finish nodes scans n s = some st) :
    st = searchBestStatsCost all kept finish n [] s none := by
  unfold searchBestBoundedCost at h
  cases hf : searchBestCost all kept finish nodes scans n [] s 0 0 none with
  | none => simp [hf] at h
  | some r =>
      obtain ⟨st', uN, uS⟩ := r
      simp [hf] at h
      subst h
      exact searchBestCost_some_stats all kept finish nodes scans n [] s 0 0 none hf

/-- `searchBestStatsCost` 的 `best` 分量等于单列表精确剪枝搜索。`all` 只影响
    扫描计数，不影响选中结果。 -/
theorem searchBestStatsCost_best_eq_searchBestPrunedExact {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (n : Nat) (pre : List Int) (s : σ)
    (best : Option (List Int × σ)) :
    (searchBestStatsCost all kept finish n pre s best).best
      = searchBestPrunedExact kept finish n pre s best := by
  induction n generalizing pre s best with
  | zero => rfl
  | succ n ih =>
      cases best with
      | none =>
          simp only [searchBestStatsCost, searchBestPrunedExact]
          simp [pruneNow]
          have hfold := foldl_stats_best_eq (kept s)
            (fun c best => searchBestStatsCost all kept finish n (pre ++ c.1) c.2 best)
            { best := none, nodes := 1, scanned := (all s).length, pruned := 0, leaves := 0 }
          rw [hfold]
          simp only [ih]
      | some b =>
          simp only [searchBestStatsCost, searchBestPrunedExact]
          simp [pruneNow]
          by_cases hp : prefixPruneExact pre b.1 = true
          · simp [hp]
          · have hpf : prefixPruneExact pre b.1 = false := by simpa using hp
            simp [hpf]
            have hfold := foldl_stats_best_eq (kept s)
              (fun c best => searchBestStatsCost all kept finish n (pre ++ c.1) c.2 best)
              { best := some b, nodes := 1, scanned := (all s).length, pruned := 0, leaves := 0 }
            rw [hfold]
            simp only [ih]

/-- 根调用成功时，`best` 分量就是去重后单列表 `searchBest` 的选中结果。 -/
theorem searchBestBoundedCost_some_best {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodes scans n : Nat) (s : σ)
    {st : SearchStats σ}
    (h : searchBestBoundedCost all kept finish nodes scans n s = some st) :
    st.best = searchBest kept finish n s := by
  have hstats := searchBestBoundedCost_some_stats all kept finish nodes scans n s h
  rw [hstats, searchBestStatsCost_best_eq_searchBestPrunedExact,
    searchBestPrunedExact_nil_eq_searchBest]

/-- 根计数搜索成功时，擦掉计数后的统计量就是精确统计折叠。 -/
theorem searchBestBoundedCostCounts_some_stats {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) {st : SearchStats σ}
    (h : searchBestBoundedCostCounts all mid kept finish nodes scans n s = some st) :
    eraseCounts st = searchBestStatsCost all kept finish n [] s none := by
  have hmap := eraseCounts_searchBestBoundedCostCounts all mid kept finish nodes scans n s
  rw [h] at hmap
  have hb : searchBestBoundedCost all kept finish nodes scans n s = some (eraseCounts st) := by
    simpa using hmap.symm
  exact searchBestBoundedCost_some_stats all kept finish nodes scans n s hb

/-- 根计数搜索成功时，整条统计量等于无预算 `searchBestStatsCounts` 的结果；
    `filtered` / `deduped` 不再被擦除。 -/
theorem searchBestBoundedCostCounts_some_statsCounts {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) {st : SearchStats σ}
    (h : searchBestBoundedCostCounts all mid kept finish nodes scans n s = some st) :
    st = searchBestStatsCounts all mid kept finish n [] s none := by
  unfold searchBestBoundedCostCounts at h
  cases hf : searchBestCostCounts all mid kept finish nodes scans n [] s 0 0 none with
  | none => simp [hf] at h
  | some r =>
      obtain ⟨st', uN, uS⟩ := r
      simp [hf] at h
      subst h
      exact searchBestCostCounts_some_stats all mid kept finish nodes scans n [] s 0 0 none hf

/-- 根预算计数搜索成功时，`filtered` / `deduped` 都不越过 `scanned`：
    把无预算解释器的不变式提升到预算入口。 -/
theorem searchBestBoundedCostCounts_some_countsWithin {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) {st : SearchStats σ}
    (hmid : ∀ s, (mid s).length ≤ (all s).length)
    (h : searchBestBoundedCostCounts all mid kept finish nodes scans n s = some st) :
    CountsWithinScanned st := by
  rw [searchBestBoundedCostCounts_some_statsCounts all mid kept finish nodes scans n s h]
  exact searchBestStatsCounts_countsWithin all mid kept finish hmid n [] s none

/-- 根计数搜索成功时，选中的最优状态与原搜索一致。 -/
theorem searchBestBoundedCostCounts_some_best {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) {st : SearchStats σ}
    (h : searchBestBoundedCostCounts all mid kept finish nodes scans n s = some st) :
    st.best = searchBest kept finish n s := by
  have hmap := eraseCounts_searchBestBoundedCostCounts all mid kept finish nodes scans n s
  rw [h] at hmap
  have hb : searchBestBoundedCost all kept finish nodes scans n s = some (eraseCounts st) := by
    simpa using hmap.symm
  simpa using searchBestBoundedCost_some_best all kept finish nodes scans n s hb

/-- `foldStatsCost` 的节点计数不小于初始统计量。 -/
theorem foldStatsCost_nodes_ge {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (n : Nat) (pre : List Int)
    (cs : List (List Int × σ)) (init : SearchStats σ) :
    init.nodes ≤ (foldStatsCost all kept finish n pre cs init).nodes := by
  induction cs generalizing init with
  | nil => simp [foldStatsCost]
  | cons c cs ih =>
      let init' : SearchStats σ :=
        { best := (searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best).best,
          nodes := init.nodes + (searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best).nodes,
          scanned := init.scanned + (searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best).scanned,
          pruned := init.pruned + (searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best).pruned,
          leaves := init.leaves + (searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best).leaves }
      change init.nodes ≤ (foldStatsCost all kept finish n pre cs init').nodes
      have h := ih init'
      simp only [init'] at h ⊢
      omega

/-- `foldStatsCost` 的扫描计数不小于初始统计量。 -/
theorem foldStatsCost_scanned_ge {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (n : Nat) (pre : List Int)
    (cs : List (List Int × σ)) (init : SearchStats σ) :
    init.scanned ≤ (foldStatsCost all kept finish n pre cs init).scanned := by
  induction cs generalizing init with
  | nil => simp [foldStatsCost]
  | cons c cs ih =>
      let init' : SearchStats σ :=
        { best := (searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best).best,
          nodes := init.nodes + (searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best).nodes,
          scanned := init.scanned + (searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best).scanned,
          pruned := init.pruned + (searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best).pruned,
          leaves := init.leaves + (searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best).leaves }
      change init.scanned ≤ (foldStatsCost all kept finish n pre cs init').scanned
      have h := ih init'
      simp only [init'] at h ⊢
      omega

/-- 以 `none` 为初值的子节点折叠恒为 `none`。 -/
theorem fold_none_eq_none {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap n : Nat) (pre : List Int) :
    ∀ cs : List (List Int × σ),
      List.foldl (fun acc c =>
        match acc with
        | none => none
        | some (st, uN, uS) =>
            match searchBestCost all kept finish nodeCap scanCap n (pre ++ c.1) c.2
                uN uS st.best with
            | none => none
            | some (st', uN', uS') =>
                some ({ best := st'.best,
                        nodes := st.nodes + st'.nodes,
                        scanned := st.scanned + st'.scanned,
                        pruned := st.pruned + st'.pruned,
                        leaves := st.leaves + st'.leaves }, uN', uS'))
        (none : Option (SearchStats σ × Nat × Nat)) cs = none := by
  intro cs
  induction cs with
  | nil => rfl
  | cons c cs ih =>
      simp only [List.foldl_cons]
      simpa using ih

/-- 预算单调：两条预算都不减时，子节点折叠的成功结果不变。 -/
theorem fold_some_mono_aux {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int)
    (nodeCap scanCap nodeCap' scanCap' n : Nat) (pre : List Int)
    (_hN : nodeCap ≤ nodeCap') (_hS : scanCap ≤ scanCap')
    (ih : ∀ (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      searchBestCost all kept finish nodeCap' scanCap' n pre s usedN usedS best
        = some (st, uN, uS)) :
    ∀ (cs : List (List Int × σ)) (init : SearchStats σ) (uN uS : Nat)
      {st : SearchStats σ} {uN' uS' : Nat},
      List.foldl (fun acc c =>
        match acc with
        | none => none
        | some (st, uN, uS) =>
            match searchBestCost all kept finish nodeCap scanCap n (pre ++ c.1) c.2
                uN uS st.best with
            | none => none
            | some (st', uN', uS') =>
                some ({ best := st'.best,
                        nodes := st.nodes + st'.nodes,
                        scanned := st.scanned + st'.scanned,
                        pruned := st.pruned + st'.pruned,
                        leaves := st.leaves + st'.leaves }, uN', uS'))
        (some (init, uN, uS)) cs = some (st, uN', uS') →
      List.foldl (fun acc c =>
        match acc with
        | none => none
        | some (st, uN, uS) =>
            match searchBestCost all kept finish nodeCap' scanCap' n (pre ++ c.1) c.2
                uN uS st.best with
            | none => none
            | some (st', uN', uS') =>
                some ({ best := st'.best,
                        nodes := st.nodes + st'.nodes,
                        scanned := st.scanned + st'.scanned,
                        pruned := st.pruned + st'.pruned,
                        leaves := st.leaves + st'.leaves }, uN', uS'))
        (some (init, uN, uS)) cs = some (st, uN', uS') := by
  intro cs
  induction cs with
  | nil =>
      intro init uN uS st uN' uS' h
      simpa using h
  | cons c cs ihcs =>
      intro init uN uS st uN' uS' h
      simp only [List.foldl_cons] at h ⊢
      cases hstep : searchBestCost all kept finish nodeCap scanCap n (pre ++ c.1) c.2
          uN uS init.best with
      | none =>
          simp only [hstep] at h
          simp only [fold_none_eq_none all kept finish nodeCap scanCap n pre cs] at h
          cases h
      | some r =>
          rcases r with ⟨st1, uN1, uS1⟩
          simp only [hstep] at h ⊢
          have hb := ih (pre ++ c.1) c.2 uN uS init.best hstep
          rw [hb]
          exact ihcs _ uN1 uS1 h

/-- 预算单调：两条预算都不减时，成功结果与剩余预算都不变。 -/
theorem searchBestCost_mono {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int)
    {nodeCap scanCap nodeCap' scanCap' : Nat}
    (hN : nodeCap ≤ nodeCap') (hS : scanCap ≤ scanCap') :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      searchBestCost all kept finish nodeCap' scanCap' n pre s usedN usedS best
        = some (st, uN, uS) := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestCost] at h ⊢
      by_cases hn : usedN + 1 > nodeCap
      · simp [hn] at h
      · have hn' : ¬ usedN + 1 > nodeCap' := by omega
        simp only [hn, hn', ↓reduceIte] at h ⊢
        exact h
  | succ n ih =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestCost] at h ⊢
      by_cases hn : usedN + 1 > nodeCap
      · simp [hn] at h
      · have hn' : ¬ usedN + 1 > nodeCap' := by omega
        simp only [hn, hn'] at h ⊢
        by_cases hp : pruneNow pre best
        · simp only [hp, ↓reduceIte] at h ⊢
          exact h
        · simp [hp] at h ⊢
          by_cases hs : usedS + (all s).length > scanCap
          · exfalso; omega
          · rcases h with ⟨hle, hfold0⟩
            constructor
            · omega
            · let base : SearchStats σ :=
                { best := best, nodes := 1, scanned := (all s).length,
                  pruned := 0, leaves := 0 }
              have hfold : List.foldl (fun acc c =>
                  match acc with
                  | none => none
                  | some (st, uN, uS) =>
                      match searchBestCost all kept finish nodeCap scanCap n (pre ++ c.1) c.2
                          uN uS st.best with
                      | none => none
                      | some (st', uN', uS') =>
                          some ({ best := st'.best,
                                  nodes := st.nodes + st'.nodes,
                                  scanned := st.scanned + st'.scanned,
                                  pruned := st.pruned + st'.pruned,
                                  leaves := st.leaves + st'.leaves }, uN', uS'))
                  (some (base, usedN + 1, usedS + (all s).length)) (kept s) =
                some (st, uN, uS) := by
                dsimp only [base]
                exact hfold0
              have hmono := fold_some_mono_aux all kept finish
                nodeCap scanCap nodeCap' scanCap' n pre hN hS ih
                (kept s) base (usedN + 1) (usedS + (all s).length) hfold
              simp [base] at hmono
              exact hmono

/-- 反例锚点：节点预算为 0 时预算搜索必须失败，不能返回任意成功记录。 -/
private theorem searchBestCost_zero_nodes_ne_some
    (x : SearchStats Nat × Nat × Nat) :
    searchBestCost (fun _ : Nat => []) (fun _ => []) (fun _ => [])
      0 0 0 [] 0 0 0 none ≠ some x := by
  simp [searchBestCost]

-- @proof-triple positive: searchBestCost_mono
-- @proof-triple negative: searchBestCost_zero_nodes_ne_some
-- @proof-triple hardened: searchBestBoundedCost_some_stats

end CostSearch
end GaugeSearch
end WSP
end TritFormal
