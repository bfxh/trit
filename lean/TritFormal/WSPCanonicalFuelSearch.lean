import TritFormal.WSPCanonicalPrunedSearch
import TritFormal.WSPCanonicalFuelSearchCore
import Init.RCases
import Init.Omega
import Init.NotationExtra

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace FuelSearch

open BestSearch
open PrunedSearch

theorem fold_some_of_within_aux {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int)
    (ih : ∀ (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)),
      usedN + (searchBestStats step finish n pre s best).nodes ≤ nodeCap →
      usedS + (searchBestStats step finish n pre s best).scanned ≤ scanCap →
      ∃ st uN uS, searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS)) :
    ∀ (cs : List (List Int × σ)) (init : SearchStats σ) (uN uS : Nat),
      uN + (foldStats step finish n pre cs init).nodes ≤ nodeCap + init.nodes →
      uS + (foldStats step finish n pre cs init).scanned ≤ scanCap + init.scanned →
      ∃ st uN' uS', List.foldl (fun acc c =>
        match acc with
        | none => none
        | some (st, uN, uS) =>
            match searchBestFuel step finish nodeCap scanCap n (pre ++ c.1) c.2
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
      let r : SearchStats σ := searchBestStats step finish n (pre ++ c.1) c.2 init.best
      let init' : SearchStats σ :=
        { best := r.best,
          nodes := init.nodes + r.nodes,
          scanned := init.scanned + r.scanned,
          pruned := init.pruned + r.pruned,
          leaves := init.leaves + r.leaves }
      have hfoldEq : foldStats step finish n pre (c :: cs) init
          = foldStats step finish n pre cs init' := by
        simp [foldStats, init', r]
      rw [hfoldEq] at hN hS
      have hnodes : init'.nodes ≤ (foldStats step finish n pre cs init').nodes :=
        foldStats_nodes_ge step finish n pre cs init'
      have hscanned : init'.scanned ≤ (foldStats step finish n pre cs init').scanned :=
        foldStats_scanned_ge step finish n pre cs init'
      have hchildN : uN + r.nodes ≤ nodeCap := by
        have hnodes' : init.nodes + r.nodes
            ≤ (foldStats step finish n pre cs init').nodes := by
          simpa [init'] using hnodes
        omega
      have hchildS : uS + r.scanned ≤ scanCap := by
        have hscanned' : init.scanned + r.scanned
            ≤ (foldStats step finish n pre cs init').scanned := by
          simpa [init'] using hscanned
        omega
      obtain ⟨st1, uN1, uS1, hstep⟩ :=
        ih (pre ++ c.1) c.2 uN uS init.best hchildN hchildS
      have hst1 : st1 = r :=
        searchBestFuel_some_stats step finish nodeCap scanCap n (pre ++ c.1) c.2 uN uS init.best hstep
      have hused :=
        searchBestFuel_some_used step finish nodeCap scanCap n (pre ++ c.1) c.2 uN uS init.best hstep
      have huN1 : uN1 = uN + r.nodes := by
        rw [hused.1, hst1]
      have huS1 : uS1 = uS + r.scanned := by
        rw [hused.2, hst1]
      have htailN : uN1 + (foldStats step finish n pre cs init').nodes
          ≤ nodeCap + init'.nodes := by
        have hinitN : init'.nodes = init.nodes + r.nodes := rfl
        omega
      have htailS : uS1 + (foldStats step finish n pre cs init').scanned
          ≤ scanCap + init'.scanned := by
        have hinitS : init'.scanned = init.scanned + r.scanned := rfl
        omega
      obtain ⟨st2, uN2, uS2, hfold2⟩ := ihcs init' uN1 uS1 htailN htailS
      have hstep' : (match searchBestFuel step finish nodeCap scanCap n (pre ++ c.1) c.2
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

/-- 预算足够 ⇒ 搜索成功：两条预算都不低于 `searchBestStats` 的统计量时，
    `searchBestFuel` 一定返回 `some`。 -/
theorem searchBestFuel_some_of_within {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)),
      usedN + (searchBestStats step finish n pre s best).nodes ≤ nodeCap →
      usedS + (searchBestStats step finish n pre s best).scanned ≤ scanCap →
      ∃ st uN uS,
        searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best = some (st, uN, uS) := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best hN hS
      simp only [searchBestStats] at hN hS
      refine ⟨{ best := mergeBest best (some (pre ++ finish s, s)),
                nodes := 1, scanned := 0, pruned := 0, leaves := 1 },
              usedN + 1, usedS, ?_⟩
      simp [searchBestFuel, show ¬ usedN + 1 > nodeCap by omega]
  | succ n ih =>
      intro pre s usedN usedS best hN hS
      cases best with
      | none =>
          let base : SearchStats σ :=
            { best := none, nodes := 1, scanned := (step s).length,
              pruned := 0, leaves := 0 }
          have hEq : searchBestStats step finish (n + 1) pre s none
              = foldStats step finish n pre (step s) base := by
            simp only [searchBestStats]
            rfl
          have hN' : usedN + (foldStats step finish n pre (step s) base).nodes ≤ nodeCap := by
            rw [← hEq]; exact hN
          have hS' : usedS + (foldStats step finish n pre (step s) base).scanned ≤ scanCap := by
            rw [← hEq]; exact hS
          have hgeN : base.nodes ≤ (foldStats step finish n pre (step s) base).nodes :=
            foldStats_nodes_ge step finish n pre (step s) base
          have hgeS : base.scanned ≤ (foldStats step finish n pre (step s) base).scanned :=
            foldStats_scanned_ge step finish n pre (step s) base
          have hn : ¬ usedN + 1 > nodeCap := by
            have h1 : 1 ≤ (foldStats step finish n pre (step s) base).nodes := by
              simpa [base] using hgeN
            omega
          have hsc : ¬ usedS + (step s).length > scanCap := by
            have hlen : (step s).length
                ≤ (foldStats step finish n pre (step s) base).scanned := by
              simpa [base] using hgeS
            omega
          obtain ⟨st, uN, uS, hfuel⟩ :=
            fold_some_of_within_aux step finish nodeCap scanCap n pre
              (fun pre s usedN usedS best => ih pre s usedN usedS best)
              (step s) base (usedN + 1) (usedS + (step s).length)
              (by
                have hb : base.nodes = 1 := rfl
                omega)
              (by
                have hb : base.scanned = (step s).length := rfl
                omega)
          refine ⟨st, uN, uS, ?_⟩
          simp only [searchBestFuel]
          simp only [hn, pruneNow, hsc, ↓reduceIte]
          exact hfuel
      | some b =>
          by_cases hp : prefixPruneExact pre b.1 = true
          · have hn : ¬ usedN + 1 > nodeCap := by
              simp [searchBestStats, hp] at hN
              omega
            refine ⟨{ best := some b, nodes := 1, scanned := 0,
                      pruned := 1, leaves := 0 }, usedN + 1, usedS, ?_⟩
            simp [searchBestFuel, pruneNow, hn, hp]
          · have hpf : prefixPruneExact pre b.1 = false := by simpa using hp
            let base : SearchStats σ :=
              { best := some b, nodes := 1, scanned := (step s).length,
                pruned := 0, leaves := 0 }
            have hEq : searchBestStats step finish (n + 1) pre s (some b)
                = foldStats step finish n pre (step s) base := by
              simp only [searchBestStats, hpf]
              rfl
            have hN' : usedN + (foldStats step finish n pre (step s) base).nodes ≤ nodeCap := by
              rw [← hEq]; exact hN
            have hS' : usedS + (foldStats step finish n pre (step s) base).scanned ≤ scanCap := by
              rw [← hEq]; exact hS
            have hgeN : base.nodes ≤ (foldStats step finish n pre (step s) base).nodes :=
              foldStats_nodes_ge step finish n pre (step s) base
            have hgeS : base.scanned ≤ (foldStats step finish n pre (step s) base).scanned :=
              foldStats_scanned_ge step finish n pre (step s) base
            have hn : ¬ usedN + 1 > nodeCap := by
              have h1 : 1 ≤ (foldStats step finish n pre (step s) base).nodes := by
                simpa [base] using hgeN
              omega
            have hsc : ¬ usedS + (step s).length > scanCap := by
              have hlen : (step s).length
                  ≤ (foldStats step finish n pre (step s) base).scanned := by
                simpa [base] using hgeS
              omega
            obtain ⟨st, uN, uS, hfuel⟩ :=
              fold_some_of_within_aux step finish nodeCap scanCap n pre
                (fun pre s usedN usedS best => ih pre s usedN usedS best)
                (step s) base (usedN + 1) (usedS + (step s).length)
                (by
                have hb : base.nodes = 1 := rfl
                omega)
              (by
                have hb : base.scanned = (step s).length := rfl
                omega)
            refine ⟨st, uN, uS, ?_⟩
            simp only [searchBestFuel]
            simp only [hn, pruneNow, hpf, hsc, ↓reduceIte]
            exact hfuel

/-- 根预算不低于无界统计量时，`searchBestBounded` 必成功。 -/
theorem searchBestBounded_some_of_within {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ)
    (hN : (searchBestStats step finish n [] s none).nodes ≤ nodes)
    (hS : (searchBestStats step finish n [] s none).scanned ≤ scans) :
    ∃ st, searchBestBounded step finish nodes scans n s = some st := by
  obtain ⟨st, uN, uS, h⟩ :=
    searchBestFuel_some_of_within step finish nodes scans n [] s 0 0 none
      (by simpa using hN) (by simpa using hS)
  exact ⟨st, by simp [searchBestBounded, h]⟩
theorem fold_some_within_aux {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int)
    (ih : ∀ (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      usedN ≤ nodeCap → usedS ≤ scanCap →
      uN ≤ nodeCap ∧ uS ≤ scanCap) :
    ∀ (cs : List (List Int × σ)) (init : SearchStats σ) (uN uS : Nat)
      {st : SearchStats σ} {uN' uS' : Nat},
      List.foldl (fun acc c =>
        match acc with
        | none => none
        | some (st, uN, uS) =>
            match searchBestFuel step finish nodeCap scanCap n (pre ++ c.1) c.2
                uN uS st.best with
            | none => none
            | some (st', uN', uS') =>
                some ({ best := st'.best,
                        nodes := st.nodes + st'.nodes,
                        scanned := st.scanned + st'.scanned,
                        pruned := st.pruned + st'.pruned,
                        leaves := st.leaves + st'.leaves }, uN', uS'))
        (some (init, uN, uS)) cs = some (st, uN', uS') →
      uN ≤ nodeCap → uS ≤ scanCap →
      uN' ≤ nodeCap ∧ uS' ≤ scanCap := by
  let F : Option (SearchStats σ × Nat × Nat) → (List Int × σ) →
      Option (SearchStats σ × Nat × Nat) :=
    fun acc c =>
      match acc with
      | none => none
      | some (st, uN, uS) =>
          match searchBestFuel step finish nodeCap scanCap n (pre ++ c.1) c.2
              uN uS st.best with
          | none => none
          | some (st', uN', uS') =>
              some ({ best := st'.best,
                      nodes := st.nodes + st'.nodes,
                      scanned := st.scanned + st'.scanned,
                      pruned := st.pruned + st'.pruned,
                      leaves := st.leaves + st'.leaves }, uN', uS')
  change ∀ (cs : List (List Int × σ)) (init : SearchStats σ) (uN uS : Nat)
      {st : SearchStats σ} {uN' uS' : Nat},
      List.foldl F (some (init, uN, uS)) cs = some (st, uN', uS') →
      uN ≤ nodeCap → uS ≤ scanCap →
      uN' ≤ nodeCap ∧ uS' ≤ scanCap
  have hFnone : ∀ c, F none c = none := by intro c; rfl
  have hfoldNone : ∀ cs, List.foldl F none cs = none := by
    intro cs
    induction cs with
    | nil => rfl
    | cons c cs ih' =>
        rw [List.foldl_cons, hFnone c]
        exact ih'
  intro cs
  induction cs with
  | nil =>
      intro init uN uS st uN' uS' h hN hS
      simp only [List.foldl_nil, Option.some.injEq, Prod.mk.injEq] at h
      rcases h with ⟨rfl, rfl, rfl⟩
      exact ⟨hN, hS⟩
  | cons c cs ihcs =>
      intro init uN uS st uN' uS' h hN hS
      simp only [List.foldl_cons] at h
      dsimp [F] at h
      cases hstep : searchBestFuel step finish nodeCap scanCap n (pre ++ c.1) c.2
          uN uS init.best with
      | none =>
          simp only [hstep] at h
          rw [hfoldNone cs] at h
          cases h
      | some r =>
          rcases r with ⟨st1, uN1, uS1⟩
          simp only [hstep] at h
          have hb := ih (pre ++ c.1) c.2 uN uS init.best hstep hN hS
          exact ihcs _ uN1 uS1 h hb.1 hb.2

/-- 成功返回的已用预算不超过进入时的上限。 -/
theorem searchBestFuel_some_within {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      usedN ≤ nodeCap → usedS ≤ scanCap →
      uN ≤ nodeCap ∧ uS ≤ scanCap := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS h hN hS
      simp only [searchBestFuel] at h
      by_cases hn : usedN + 1 > nodeCap
      · simp [hn] at h
      · simp only [hn, ↓reduceIte, Option.some.injEq, Prod.mk.injEq] at h
        rcases h with ⟨rfl, rfl, rfl⟩
        exact ⟨by omega, hS⟩
  | succ n ih =>
      intro pre s usedN usedS best st uN uS h hN hS
      simp only [searchBestFuel] at h
      by_cases hn : usedN + 1 > nodeCap
      · simp [hn] at h
      · by_cases hp : pruneNow pre best
        · simp only [hn, hp, ↓reduceIte, Option.some.injEq, Prod.mk.injEq] at h
          rcases h with ⟨rfl, rfl, rfl⟩
          exact ⟨by omega, hS⟩
        · by_cases hs : usedS + (step s).length > scanCap
          · simp [hn, hp, hs] at h
          · let base : SearchStats σ :=
              { best := best, nodes := 1, scanned := (step s).length,
                pruned := 0, leaves := 0 }
            have hfold : (step s).foldl (fun acc c =>
                match acc with
                | none => none
                | some (st, uN, uS) =>
                    match searchBestFuel step finish nodeCap scanCap n (pre ++ c.1) c.2
                        uN uS st.best with
                    | none => none
                    | some (st', uN', uS') =>
                        some ({ best := st'.best,
                                nodes := st.nodes + st'.nodes,
                                scanned := st.scanned + st'.scanned,
                                pruned := st.pruned + st'.pruned,
                                leaves := st.leaves + st'.leaves }, uN', uS'))
                (some (base, usedN + 1, usedS + (step s).length)) =
              some (st, uN, uS) := by
              simp [hn, hp, hs] at h
              exact h
            exact fold_some_within_aux step finish nodeCap scanCap n pre ih
              (step s) base (usedN + 1) (usedS + (step s).length) hfold
              (by omega) (by omega)

/-- 根调用成功时，返回统计量不超过两条预算。 -/
theorem searchBestBounded_some_within {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) {st : SearchStats σ}
    (h : searchBestBounded step finish nodes scans n s = some st) :
    st.nodes ≤ nodes ∧ st.scanned ≤ scans := by
  simp only [searchBestBounded, Option.map_eq_some_iff] at h
  rcases h with ⟨r, hr, rfl⟩
  rcases r with ⟨st', uN, uS⟩
  change st'.nodes ≤ nodes ∧ st'.scanned ≤ scans
  have hw := searchBestFuel_some_within step finish nodes scans n [] s 0 0 none hr
    (by omega) (by omega)
  have hs := searchBestFuel_some_stats step finish nodes scans n [] s 0 0 none hr
  have hu := searchBestFuel_some_used step finish nodes scans n [] s 0 0 none hr
  rw [hu.1, hu.2, hs] at hw
  simpa [hs] using hw

/-- `searchBestBounded` 成功当且仅当两条预算覆盖无界统计量。 -/
theorem searchBestBounded_some_iff_within {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) :
    (∃ st, searchBestBounded step finish nodes scans n s = some st) ↔
      (searchBestStats step finish n [] s none).nodes ≤ nodes ∧
      (searchBestStats step finish n [] s none).scanned ≤ scans := by
  constructor
  · rintro ⟨st, h⟩
    have hw := searchBestBounded_some_within step finish nodes scans n s h
    have hs := searchBestBounded_some_stats step finish nodes scans n s h
    rw [hs] at hw
    exact hw
  · rintro ⟨hN, hS⟩
    exact searchBestBounded_some_of_within step finish nodes scans n s hN hS

/-- `searchBestBounded` 返回 `none` 当且仅当至少一条预算不足。 -/
theorem searchBestBounded_none_iff_within {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) :
    searchBestBounded step finish nodes scans n s = none ↔
      ¬ ((searchBestStats step finish n [] s none).nodes ≤ nodes ∧
         (searchBestStats step finish n [] s none).scanned ≤ scans) := by
  constructor
  · intro h hcov
    obtain ⟨st, hs⟩ :=
      searchBestBounded_some_of_within step finish nodes scans n s hcov.1 hcov.2
    rw [h] at hs
    cases hs
  · intro h
    cases hb : searchBestBounded step finish nodes scans n s with
    | none => rfl
    | some st =>
        exact absurd
          ((searchBestBounded_some_iff_within step finish nodes scans n s).1 ⟨st, hb⟩) h

end FuelSearch
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: searchBestBounded_some_of_within
-- @proof-triple negative: searchBestBounded_none_iff_within
-- @proof-triple hardened: searchBestBounded_some_within
