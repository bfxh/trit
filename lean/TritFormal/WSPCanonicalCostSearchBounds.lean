/-
trit-formal / WSPCanonicalCostSearchBounds.lean

`WSPCanonicalCostSearch` 的预算充分性、上界与双向契约续篇：预算足够时搜索成功、
剩余预算不越过上限、根调用成功当且仅当预算覆盖完整统计量，以及失败侧/入口耗尽
见证。基础定义与成功侧统计精确性留在 `TritFormal.WSPCanonicalCostSearch`。
-/

import TritFormal.WSPCanonicalCostSearchExact

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace CostSearch

open BestSearch
open PrunedSearch
open FuelSearch

/-- 子节点折叠的预算充分性：每个子节点在预算内成功，则整个折叠成功。 -/
theorem fold_some_of_within_aux {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap n : Nat) (pre : List Int)
    (ih : ∀ (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)),
      usedN + (searchBestStatsCost all kept finish n pre s best).nodes ≤ nodeCap →
      usedS + (searchBestStatsCost all kept finish n pre s best).scanned ≤ scanCap →
      ∃ st uN uS,
        searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
          = some (st, uN, uS)) :
    ∀ (cs : List (List Int × σ)) (init : SearchStats σ) (uN uS : Nat),
      uN + (foldStatsCost all kept finish n pre cs init).nodes ≤ nodeCap + init.nodes →
      uS + (foldStatsCost all kept finish n pre cs init).scanned ≤ scanCap + init.scanned →
      ∃ st uN' uS', List.foldl (fun acc c =>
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
        (some (init, uN, uS)) cs = some (st, uN', uS') := by
  intro cs
  induction cs with
  | nil =>
      intro init uN uS hN hS
      exact ⟨init, uN, uS, rfl⟩
  | cons c cs ihcs =>
      intro init uN uS hN hS
      simp only [List.foldl_cons]
      let r : SearchStats σ :=
        searchBestStatsCost all kept finish n (pre ++ c.1) c.2 init.best
      let init' : SearchStats σ :=
        { best := r.best,
          nodes := init.nodes + r.nodes,
          scanned := init.scanned + r.scanned,
          pruned := init.pruned + r.pruned,
          leaves := init.leaves + r.leaves }
      have hfoldEq : foldStatsCost all kept finish n pre (c :: cs) init
          = foldStatsCost all kept finish n pre cs init' := by
        simp [foldStatsCost, init', r]
      rw [hfoldEq] at hN hS
      have hnodes : init'.nodes ≤
          (foldStatsCost all kept finish n pre cs init').nodes :=
        foldStatsCost_nodes_ge all kept finish n pre cs init'
      have hscanned : init'.scanned ≤
          (foldStatsCost all kept finish n pre cs init').scanned :=
        foldStatsCost_scanned_ge all kept finish n pre cs init'
      have hchildN : uN + r.nodes ≤ nodeCap := by
        have hnodes' : init.nodes + r.nodes
            ≤ (foldStatsCost all kept finish n pre cs init').nodes := by
          simpa [init'] using hnodes
        omega
      have hchildS : uS + r.scanned ≤ scanCap := by
        have hscanned' : init.scanned + r.scanned
            ≤ (foldStatsCost all kept finish n pre cs init').scanned := by
          simpa [init'] using hscanned
        omega
      obtain ⟨st1, uN1, uS1, hstep⟩ :=
        ih (pre ++ c.1) c.2 uN uS init.best hchildN hchildS
      have hst1 : st1 = r :=
        searchBestCost_some_stats all kept finish nodeCap scanCap n (pre ++ c.1) c.2
          uN uS init.best hstep
      have hused :=
        searchBestCost_some_used all kept finish nodeCap scanCap n (pre ++ c.1) c.2
          uN uS init.best hstep
      have huN1 : uN1 = uN + r.nodes := by
        rw [hused.1, hst1]
      have huS1 : uS1 = uS + r.scanned := by
        rw [hused.2, hst1]
      have htailN : uN1 + (foldStatsCost all kept finish n pre cs init').nodes
          ≤ nodeCap + init'.nodes := by
        have hinitN : init'.nodes = init.nodes + r.nodes := rfl
        omega
      have htailS : uS1 + (foldStatsCost all kept finish n pre cs init').scanned
          ≤ scanCap + init'.scanned := by
        have hinitS : init'.scanned = init.scanned + r.scanned := rfl
        omega
      obtain ⟨st2, uN2, uS2, hfold2⟩ := ihcs init' uN1 uS1 htailN htailS
      have hstep' : (match searchBestCost all kept finish nodeCap scanCap n (pre ++ c.1) c.2
          uN uS init.best with
        | none => none
        | some (st', uN', uS') =>
            some ({ best := st'.best,
                    nodes := init.nodes + st'.nodes,
                    scanned := init.scanned + st'.scanned,
                    pruned := init.pruned + st'.pruned,
                    leaves := init.leaves + st'.leaves }, uN', uS'))
          = some (init', uN1, uS1) := by
        simp [hstep, init', hst1]
      exact ⟨st2, uN2, uS2, by simpa [hstep'] using hfold2⟩

/-- 预算足够 ⇒ 搜索成功：两条预算都不低于 `searchBestStatsCost` 的统计量时，
    `searchBestCost` 一定返回 `some`。 -/
theorem searchBestCost_some_of_within {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)),
      usedN + (searchBestStatsCost all kept finish n pre s best).nodes ≤ nodeCap →
      usedS + (searchBestStatsCost all kept finish n pre s best).scanned ≤ scanCap →
      ∃ st uN uS,
        searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
          = some (st, uN, uS) := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best hN hS
      simp only [searchBestStatsCost, mkStats_nodes, mkStats_scanned,
        mkStats_best, mkStats_pruned, mkStats_leaves] at hN hS
      refine ⟨{ best := mergeBest best (some (pre ++ finish s, s)),
                nodes := 1, scanned := 0, pruned := 0, leaves := 1 },
              usedN + 1, usedS, ?_⟩
      simp only [searchBestCost]
      split
      · omega
      · rfl
  | succ n ih =>
      intro pre s usedN usedS best hN hS
      simp only [searchBestStatsCost] at hN hS
      by_cases hp : pruneNow pre best
      · simp [hp] at hN hS
        refine ⟨{ best := best, nodes := 1, scanned := 0, pruned := 1, leaves := 0 },
          usedN + 1, usedS, ?_⟩
        simp only [searchBestCost]
        by_cases hn : usedN + 1 > nodeCap
        · omega
        · simp [hn, hp]
      · have hpf : pruneNow pre best = false := by simpa using hp
        simp [hpf] at hN hS
        let base : SearchStats σ :=
          { best := best, nodes := 1, scanned := (all s).length,
            pruned := 0, leaves := 0 }
        change usedN +
            (foldStatsCost all kept finish n pre (kept s) base).nodes
            ≤ nodeCap at hN
        change usedS +
            (foldStatsCost all kept finish n pre (kept s) base).scanned
            ≤ scanCap at hS
        have hbaseN : 1 ≤
            (foldStatsCost all kept finish n pre (kept s) base).nodes := by
          simpa [base] using
            foldStatsCost_nodes_ge all kept finish n pre (kept s) base
        have hbaseS : (all s).length ≤
            (foldStatsCost all kept finish n pre (kept s) base).scanned := by
          simpa [base] using
            foldStatsCost_scanned_ge all kept finish n pre (kept s) base
        by_cases hn : usedN + 1 > nodeCap
        · omega
        · have hs : ¬ usedS + (all s).length > scanCap := by omega
          have hfoldN : (usedN + 1) +
              (foldStatsCost all kept finish n pre (kept s) base).nodes
              ≤ nodeCap + 1 := by omega
          have hfoldS : (usedS + (all s).length) +
              (foldStatsCost all kept finish n pre (kept s) base).scanned
              ≤ scanCap + (all s).length := by omega
          obtain ⟨st, uN, uS, hfold⟩ :=
            fold_some_of_within_aux all kept finish nodeCap scanCap n pre ih
              (kept s) base (usedN + 1) (usedS + (all s).length) hfoldN hfoldS
          refine ⟨st, uN, uS, ?_⟩
          simp only [searchBestCost]
          simp [hn, hpf, hs, base]
          exact hfold

/-- 子节点折叠保持剩余预算不超过上限。 -/
theorem fold_some_caps_aux {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int)
    (ih : ∀ (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      usedN ≤ nodeCap → usedS ≤ scanCap →
      searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      uN ≤ nodeCap ∧ uS ≤ scanCap) :
    ∀ (cs : List (List Int × σ)) (init : SearchStats σ) (uN uS : Nat)
      {st : SearchStats σ} {uN' uS' : Nat},
      uN ≤ nodeCap → uS ≤ scanCap →
      cs.foldl (fun acc c =>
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
        (some (init, uN, uS)) = some (st, uN', uS') →
      uN' ≤ nodeCap ∧ uS' ≤ scanCap := by
  intro cs
  induction cs with
  | nil =>
      intro init uN uS st uN' uS' hN hS h
      simp only [List.foldl_nil, Option.some.injEq, Prod.mk.injEq] at h
      rcases h with ⟨rfl, rfl, rfl⟩
      exact ⟨hN, hS⟩
  | cons c cs ihcs =>
      intro init uN uS st uN' uS' hN hS h
      simp only [List.foldl_cons] at h
      cases hc : searchBestCost all kept finish nodeCap scanCap n (pre ++ c.1) c.2
          uN uS init.best with
      | none =>
          simp only [hc] at h
          change List.foldl (fun acc c =>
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
                            leaves := st.leaves + st'.leaves }, uN', uS')) none cs =
              some (st, uN', uS') at h
          rw [foldl_none_of_step _ (by intro c; rfl) cs] at h
          cases h
      | some r =>
          obtain ⟨stc, uNc, uSc⟩ := r
          simp only [hc] at h
          have hcaps := ih (pre ++ c.1) c.2 uN uS init.best hN hS hc
          exact ihcs
            { best := stc.best,
              nodes := init.nodes + stc.nodes,
              scanned := init.scanned + stc.scanned,
              pruned := init.pruned + stc.pruned,
              leaves := init.leaves + stc.leaves }
            uNc uSc hcaps.1 hcaps.2 h

/-- 成功时剩余节点预算不超过节点上限、剩余扫描预算不超过扫描上限
    （要求入口的两个已用预算本来就在上限内）。 -/
theorem searchBestCost_some_le_caps {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      usedN ≤ nodeCap → usedS ≤ scanCap →
      searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      uN ≤ nodeCap ∧ uS ≤ scanCap := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS hN hS h
      by_cases hn : usedN + 1 > nodeCap
      · simp [searchBestCost, hn] at h
      · simp only [searchBestCost, hn] at h
        rcases h with ⟨rfl, rfl, rfl⟩
        omega
  | succ n ih =>
      intro pre s usedN usedS best st uN uS hN hS h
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
              have hcaps := fold_some_caps_aux all kept finish nodeCap scanCap n pre ih
                (kept s) base (usedN + 1) (usedS + (all s).length)
                (by omega) (by omega) hfold
              exact hcaps
      | some b =>
          simp only [searchBestCost, pruneNow] at h
          by_cases hn : usedN + 1 > nodeCap
          · simp [hn] at h
          · by_cases hp : prefixPruneExact pre b.1 = true
            · simp [hn, hp] at h
              rcases h with ⟨rfl, rfl, rfl⟩
              omega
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
                have hcaps := fold_some_caps_aux all kept finish nodeCap scanCap n pre ih
                  (kept s) base (usedN + 1) (usedS + (all s).length)
                  (by omega) (by omega) hfold
                exact hcaps

/-- 根调用成功时，统计量的节点数与扫描数都不超过给定预算。 -/
theorem searchBestBoundedCost_some_within {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodes scans n : Nat) (s : σ)
    {st : SearchStats σ}
    (h : searchBestBoundedCost all kept finish nodes scans n s = some st) :
    st.nodes ≤ nodes ∧ st.scanned ≤ scans := by
  unfold searchBestBoundedCost at h
  cases hf : searchBestCost all kept finish nodes scans n [] s 0 0 none with
  | none => simp [hf] at h
  | some r =>
      obtain ⟨st', uN, uS⟩ := r
      simp [hf] at h
      subst h
      have hused := searchBestCost_some_used all kept finish nodes scans n [] s 0 0 none hf
      have hcaps := searchBestCost_some_le_caps all kept finish nodes scans n [] s 0 0 none
        (by omega) (by omega) hf
      omega

/-- 根调用的双向契约：成功当且仅当两条预算都不低于完整统计量。 -/
theorem searchBestBoundedCost_some_iff_within {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodes scans n : Nat) (s : σ) :
    (searchBestBoundedCost all kept finish nodes scans n s).isSome ↔
      (searchBestStatsCost all kept finish n [] s none).nodes ≤ nodes ∧
      (searchBestStatsCost all kept finish n [] s none).scanned ≤ scans := by
  constructor
  · intro h
    obtain ⟨st, hst⟩ := Option.isSome_iff_exists.mp h
    have hwithin := searchBestBoundedCost_some_within all kept finish nodes scans n s hst
    have hstats := searchBestBoundedCost_some_stats all kept finish nodes scans n s hst
    rwa [hstats] at hwithin
  · intro h
    obtain ⟨st, uN, uS, hcost⟩ :=
      searchBestCost_some_of_within all kept finish nodes scans n [] s 0 0 none
        (by simpa using h.1) (by simpa using h.2)
    exact Option.isSome_iff_exists.mpr
      ⟨st, by unfold searchBestBoundedCost; simp [hcost]⟩

/-- 根调用的失败侧契约：返回 `none` 当且仅当至少一条预算不足。 -/
theorem searchBestBoundedCost_none_iff_not_within {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodes scans n : Nat) (s : σ) :
    searchBestBoundedCost all kept finish nodes scans n s = none ↔
      ¬ ((searchBestStatsCost all kept finish n [] s none).nodes ≤ nodes ∧
        (searchBestStatsCost all kept finish n [] s none).scanned ≤ scans) := by
  constructor
  · intro h hw
    have hs := (searchBestBoundedCost_some_iff_within all kept finish nodes scans
      n s).2 hw
    rw [h] at hs
    simp at hs
  · intro h
    cases hb : searchBestBoundedCost all kept finish nodes scans n s with
    | none => rfl
    | some st =>
        exact absurd
          ((searchBestBoundedCost_some_iff_within all kept finish nodes scans
            n s).1 (by simp [hb])) h

/-- 节点预算在入口已不足时立即显式失败。 -/
theorem searchBestCost_none_of_node_exhausted {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat)
    (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
    (best : Option (List Int × σ)) (h : nodeCap < usedN + 1) :
    searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best = none := by
  cases n <;> simp [searchBestCost, h]

/-- 非剪枝节点的扫描预算不足时立即显式失败。 -/
theorem searchBestCost_succ_none_of_scan_exhausted {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat)
    (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
    (best : Option (List Int × σ))
    (hN : ¬ nodeCap < usedN + 1) (hp : pruneNow pre best = false)
    (hS : scanCap < usedS + (all s).length) :
    searchBestCost all kept finish nodeCap scanCap (n + 1) pre s usedN usedS best = none := by
  simp [searchBestCost, hN, hp, hS]

/-- 根节点预算为零时，`searchBestBoundedCost` 显式返回 `none`。 -/
theorem searchBestBoundedCost_none_of_nodes_zero {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodes scans n : Nat) (s : σ) (h : nodes = 0) :
    searchBestBoundedCost all kept finish nodes scans n s = none := by
  unfold searchBestBoundedCost
  have hf : searchBestCost all kept finish nodes scans n [] s 0 0 none = none :=
    searchBestCost_none_of_node_exhausted all kept finish nodes scans n [] s 0 0 none
      (by omega)
  simp [hf]
-- @proof-triple positive: searchBestCost_some_of_within
-- @proof-triple negative: searchBestBoundedCost_none_iff_not_within
-- @proof-triple hardened: searchBestBoundedCost_some_iff_within

end CostSearch
end GaugeSearch
end WSP
end TritFormal
