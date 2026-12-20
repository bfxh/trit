import TritFormal.WSPCanonicalPrunedSearch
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

def pruneNow {σ : Type} (pre : List Int) : Option (List Int × σ) → Bool
  | some b => prefixPruneExact pre b.1
  | none => false

def searchBestFuel {σ : Type} (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) :
    Nat → List Int → σ → Nat → Nat → Option (List Int × σ) →
      Option (SearchStats σ × Nat × Nat)
  | 0, pre, s, usedN, usedS, best =>
      if usedN + 1 > nodeCap then none
      else
        some ({ best := mergeBest best (some (pre ++ finish s, s)),
                nodes := 1, scanned := 0, pruned := 0, leaves := 1 },
              usedN + 1, usedS)
  | n + 1, pre, s, usedN, usedS, best =>
      if usedN + 1 > nodeCap then none
      else
        let usedN' := usedN + 1
        if pruneNow pre best then
          some ({ best := best, nodes := 1, scanned := 0, pruned := 1, leaves := 0 },
                usedN', usedS)
        else
          let cs := step s
          if usedS + cs.length > scanCap then none
          else
            let base : SearchStats σ :=
              { best := best, nodes := 1, scanned := cs.length, pruned := 0, leaves := 0 }
            cs.foldl (fun acc c =>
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
              (some (base, usedN', usedS + cs.length))

def searchBestBounded {σ : Type} (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) : Option (SearchStats σ) :=
  (searchBestFuel step finish nodes scans n [] s 0 0 none).map (fun r => r.1)

/-- 统计折叠：与 `searchBestStats` 内部对子节点的左折完全一致。 -/
def foldStats {σ : Type} (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (cs : List (List Int × σ)) (init : SearchStats σ) :
    SearchStats σ :=
  cs.foldl (fun acc c =>
    let r := searchBestStats step finish n (pre ++ c.1) c.2 acc.best
    { best := r.best,
      nodes := acc.nodes + r.nodes,
      scanned := acc.scanned + r.scanned,
      pruned := acc.pruned + r.pruned,
      leaves := acc.leaves + r.leaves }) init

/-- 子节点折叠的统计精确性；把 `n` 层的归纳假设显式传入，避免相互递归。 -/
theorem fold_some_stats_aux {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int)
    (ih : ∀ (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      st = searchBestStats step finish n pre s best) :
    ∀ (cs : List (List Int × σ)) (init : SearchStats σ) (uN uS : Nat)
      {st : SearchStats σ} {uN' uS' : Nat},
      cs.foldl (fun acc c =>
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
        (some (init, uN, uS)) = some (st, uN', uS') →
      st = foldStats step finish n pre cs init := by
  intro cs
  induction cs with
  | nil =>
      intro init uN uS st uN' uS' h
      simp only [List.foldl_nil, Option.some.injEq, Prod.mk.injEq] at h
      rcases h with ⟨rfl, rfl, rfl⟩
      simp [foldStats]
  | cons c cs ihcs =>
      intro init uN uS st uN' uS' h
      simp only [List.foldl_cons] at h
      cases hc : searchBestFuel step finish nodeCap scanCap n (pre ++ c.1) c.2
          uN uS init.best with
      | none =>
          have hnone : ∀ cs : List (List Int × σ),
              List.foldl (fun (acc : Option (SearchStats σ × Nat × Nat)) c =>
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
                none cs = none := by
            intro cs
            induction cs with
            | nil => rfl
            | cons c cs ih => simp [ih]
          simp only [hc] at h
          rw [hnone] at h
          cases h
      | some r =>
          obtain ⟨stc, uNc, uSc⟩ := r
          simp only [hc] at h
          have hcst : stc = searchBestStats step finish n
              (pre ++ c.1) c.2 init.best :=
            ih (pre ++ c.1) c.2 uN uS init.best hc
          have htail := ihcs
            { best := stc.best,
              nodes := init.nodes + stc.nodes,
              scanned := init.scanned + stc.scanned,
              pruned := init.pruned + stc.pruned,
              leaves := init.leaves + stc.leaves } uNc uSc h
          simp only [foldStats, List.foldl_cons]
          simpa [foldStats, hcst] using htail

theorem searchBestFuel_some_stats {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      st = searchBestStats step finish n pre s best := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestFuel] at h
      split at h
      · cases h
      · simp only [Option.some.injEq, Prod.mk.injEq] at h
        rcases h with ⟨rfl, rfl, rfl⟩
        simp [searchBestStats]
  | succ n ih =>
      intro pre s usedN usedS best st uN uS h
      cases best with
      | none =>
          simp only [searchBestFuel, pruneNow] at h
          by_cases hn : usedN + 1 > nodeCap
          · simp [hn] at h
          · by_cases hs : usedS + (step s).length > scanCap
            · simp [hn, hs] at h
            · have hfold : (step s).foldl (fun acc c =>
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
                  (some ({ best := none, nodes := 1, scanned := (step s).length,
                           pruned := 0, leaves := 0 }, usedN + 1, usedS + (step s).length)) =
                some (st, uN, uS) := by
                simpa [searchBestFuel, pruneNow, hn, hs] using h
              let base : SearchStats σ :=
                { best := none, nodes := 1, scanned := (step s).length,
                  pruned := 0, leaves := 0 }
              have hstats := fold_some_stats_aux step finish nodeCap scanCap n pre ih
                (step s) base (usedN + 1) (usedS + (step s).length) hfold
              simpa [searchBestStats, foldStats, base] using hstats
      | some b =>
          simp only [searchBestFuel, pruneNow] at h
          by_cases hn : usedN + 1 > nodeCap
          · simp [hn] at h
          · by_cases hp : prefixPruneExact pre b.1 = true
            · simp [hn, hp] at h
              rcases h with ⟨hst, _⟩
              simpa [searchBestStats, hp] using hst.symm
            · have hpf : prefixPruneExact pre b.1 = false := by simpa using hp
              by_cases hs : usedS + (step s).length > scanCap
              · simp [hn, hpf, hs] at h
              · have hfold : (step s).foldl (fun acc c =>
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
                    (some ({ best := some b, nodes := 1, scanned := (step s).length,
                             pruned := 0, leaves := 0 }, usedN + 1, usedS + (step s).length)) =
                  some (st, uN, uS) := by
                  simpa [searchBestFuel, pruneNow, hn, hpf, hs] using h
                let base : SearchStats σ :=
                  { best := some b, nodes := 1, scanned := (step s).length,
                    pruned := 0, leaves := 0 }
                have hstats := fold_some_stats_aux step finish nodeCap scanCap n pre ih
                  (step s) base (usedN + 1) (usedS + (step s).length) hfold
                simpa [searchBestStats, foldStats, base, hpf] using hstats

/-- `foldStats` 的节点计数不小于初始统计量。 -/
theorem foldStats_nodes_ge {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (cs : List (List Int × σ)) (init : SearchStats σ) :
    init.nodes ≤ (foldStats step finish n pre cs init).nodes := by
  induction cs generalizing init with
  | nil => simp [foldStats]
  | cons c cs ih =>
      let init' : SearchStats σ :=
        { best := (searchBestStats step finish n (pre ++ c.1) c.2 init.best).best,
          nodes := init.nodes + (searchBestStats step finish n (pre ++ c.1) c.2 init.best).nodes,
          scanned := init.scanned + (searchBestStats step finish n (pre ++ c.1) c.2 init.best).scanned,
          pruned := init.pruned + (searchBestStats step finish n (pre ++ c.1) c.2 init.best).pruned,
          leaves := init.leaves + (searchBestStats step finish n (pre ++ c.1) c.2 init.best).leaves }
      change init.nodes ≤ (foldStats step finish n pre cs init').nodes
      have h := ih init'
      simp only [init'] at h ⊢
      omega

/-- `foldStats` 的扫描计数不小于初始统计量。 -/
theorem foldStats_scanned_ge {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (cs : List (List Int × σ)) (init : SearchStats σ) :
    init.scanned ≤ (foldStats step finish n pre cs init).scanned := by
  induction cs generalizing init with
  | nil => simp [foldStats]
  | cons c cs ih =>
      let init' : SearchStats σ :=
        { best := (searchBestStats step finish n (pre ++ c.1) c.2 init.best).best,
          nodes := init.nodes + (searchBestStats step finish n (pre ++ c.1) c.2 init.best).nodes,
          scanned := init.scanned + (searchBestStats step finish n (pre ++ c.1) c.2 init.best).scanned,
          pruned := init.pruned + (searchBestStats step finish n (pre ++ c.1) c.2 init.best).pruned,
          leaves := init.leaves + (searchBestStats step finish n (pre ++ c.1) c.2 init.best).leaves }
      change init.scanned ≤ (foldStats step finish n pre cs init').scanned
      have h := ih init'
      simp only [init'] at h ⊢
      omega

/-- 子节点折叠的预算精确性：成功时，剩余节点/扫描预算恰好等于初始预算减去
    已累计统计量。 -/
theorem fold_some_used_aux {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int)
    (ih : ∀ (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      uN = usedN + st.nodes ∧ uS = usedS + st.scanned) :
    ∀ (cs : List (List Int × σ)) (init : SearchStats σ) (uN uS : Nat)
      {st : SearchStats σ} {uN' uS' : Nat},
      cs.foldl (fun acc c =>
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
        (some (init, uN, uS)) = some (st, uN', uS') →
      uN' + init.nodes = uN + st.nodes ∧
        uS' + init.scanned = uS + st.scanned := by
  intro cs
  induction cs with
  | nil =>
      intro init uN uS st uN' uS' h
      simp only [List.foldl_nil, Option.some.injEq, Prod.mk.injEq] at h
      rcases h with ⟨rfl, rfl, rfl⟩
      simp
  | cons c cs ihcs =>
      intro init uN uS st uN' uS' h
      simp only [List.foldl_cons] at h
      cases hc : searchBestFuel step finish nodeCap scanCap n (pre ++ c.1) c.2
          uN uS init.best with
      | none =>
          have hnone : ∀ cs : List (List Int × σ),
              List.foldl (fun (acc : Option (SearchStats σ × Nat × Nat)) c =>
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
                none cs = none := by
            intro cs
            induction cs with
            | nil => rfl
            | cons c cs ih => simp [ih]
          simp only [hc] at h
          rw [hnone] at h
          cases h
      | some r =>
          obtain ⟨stc, uNc, uSc⟩ := r
          simp only [hc] at h
          have hcused := ih (pre ++ c.1) c.2 uN uS init.best hc
          have htail := ihcs
            { best := stc.best,
              nodes := init.nodes + stc.nodes,
              scanned := init.scanned + stc.scanned,
              pruned := init.pruned + stc.pruned,
              leaves := init.leaves + stc.leaves } uNc uSc h
          let init' : SearchStats σ :=
            { best := stc.best,
              nodes := init.nodes + stc.nodes,
              scanned := init.scanned + stc.scanned,
              pruned := init.pruned + stc.pruned,
              leaves := init.leaves + stc.leaves }
          dsimp [init'] at hcused htail ⊢
          constructor <;> omega

/-- 成功时，返回的两个剩余预算恰好是初始预算减去已消耗统计量。 -/
theorem searchBestFuel_some_used {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      uN = usedN + st.nodes ∧ uS = usedS + st.scanned := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestFuel] at h
      split at h
      · cases h
      · simp only [Option.some.injEq, Prod.mk.injEq] at h
        rcases h with ⟨rfl, rfl, rfl⟩
        simp
  | succ n ih =>
      intro pre s usedN usedS best st uN uS h
      cases best with
      | none =>
          simp only [searchBestFuel, pruneNow] at h
          by_cases hn : usedN + 1 > nodeCap
          · simp [hn] at h
          · by_cases hs : usedS + (step s).length > scanCap
            · simp [hn, hs] at h
            · have hfold : (step s).foldl (fun acc c =>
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
                  (some ({ best := none, nodes := 1, scanned := (step s).length,
                           pruned := 0, leaves := 0 }, usedN + 1, usedS + (step s).length)) =
                some (st, uN, uS) := by
                simpa [searchBestFuel, pruneNow, hn, hs] using h
              let base : SearchStats σ :=
                { best := none, nodes := 1, scanned := (step s).length,
                  pruned := 0, leaves := 0 }
              have hused := fold_some_used_aux step finish nodeCap scanCap n pre ih
                (step s) base (usedN + 1) (usedS + (step s).length) hfold
              dsimp [base] at hused ⊢
              constructor <;> omega
      | some b =>
          simp only [searchBestFuel, pruneNow] at h
          by_cases hn : usedN + 1 > nodeCap
          · simp [hn] at h
          · by_cases hp : prefixPruneExact pre b.1 = true
            · simp [hn, hp] at h
              rcases h with ⟨hst, huN, huS⟩
              rw [← hst, ← huN, ← huS]
              simp
            · have hpf : prefixPruneExact pre b.1 = false := by simpa using hp
              by_cases hs : usedS + (step s).length > scanCap
              · simp [hn, hpf, hs] at h
              · have hfold : (step s).foldl (fun acc c =>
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
                    (some ({ best := some b, nodes := 1, scanned := (step s).length,
                             pruned := 0, leaves := 0 }, usedN + 1, usedS + (step s).length)) =
                  some (st, uN, uS) := by
                  simpa [searchBestFuel, pruneNow, hn, hpf, hs] using h
                let base : SearchStats σ :=
                  { best := some b, nodes := 1, scanned := (step s).length,
                    pruned := 0, leaves := 0 }
                have hused := fold_some_used_aux step finish nodeCap scanCap n pre ih
                  (step s) base (usedN + 1) (usedS + (step s).length) hfold
                dsimp [base] at hused ⊢
                constructor <;> omega

/-- 成功时同时给出：统计量精确、剩余节点预算、剩余扫描预算。 -/
theorem searchBestFuel_some_stats_used {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) (n : Nat) (pre : List Int) (s : σ)
    (usedN usedS : Nat) (best : Option (List Int × σ))
    {st : SearchStats σ} {uN uS : Nat}
    (h : searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best
      = some (st, uN, uS)) :
    st = searchBestStats step finish n pre s best ∧
      uN = usedN + st.nodes ∧ uS = usedS + st.scanned :=
  ⟨searchBestFuel_some_stats step finish nodeCap scanCap n pre s usedN usedS best h,
   (searchBestFuel_some_used step finish nodeCap scanCap n pre s usedN usedS best h).1,
   (searchBestFuel_some_used step finish nodeCap scanCap n pre s usedN usedS best h).2⟩

/-- 根调用成功时，返回的统计量就是 `searchBestStats` 的统计量。 -/
theorem searchBestBounded_some_stats {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) {st : SearchStats σ}
    (h : searchBestBounded step finish nodes scans n s = some st) :
    st = searchBestStats step finish n [] s none := by
  unfold searchBestBounded at h
  cases hf : searchBestFuel step finish nodes scans n [] s 0 0 none with
  | none => simp [hf] at h
  | some r =>
      obtain ⟨st', uN, uS⟩ := r
      simp [hf] at h
      subst h
      exact searchBestFuel_some_stats step finish nodes scans n [] s 0 0 none hf

/-- 预算搜索成功时，选中的键/状态就是 `searchBest` 的结果。 -/
theorem searchBestBounded_some_best {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) {st : SearchStats σ}
    (h : searchBestBounded step finish nodes scans n s = some st) :
    st.best = searchBest step finish n s := by
  rw [searchBestBounded_some_stats step finish nodes scans n s h,
    searchBestStats_best_eq_searchBest]

/-- 进入节点时节点预算已耗尽，搜索立即显式失败。 -/
theorem searchBestFuel_none_of_node_exhausted {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) (n : Nat) (pre : List Int) (s : σ)
    (usedN usedS : Nat) (best : Option (List Int × σ))
    (h : nodeCap < usedN + 1) :
    searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best = none := by
  cases n <;> simp [searchBestFuel, h]

/-- 非剪枝节点的扫描预算不足时，搜索在该节点立即显式失败。 -/
theorem searchBestFuel_succ_none_of_scan_exhausted {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) (n : Nat) (pre : List Int) (s : σ)
    (usedN usedS : Nat) (best : Option (List Int × σ))
    (hN : ¬ nodeCap < usedN + 1)
    (hp : pruneNow pre best = false)
    (hS : scanCap < usedS + (step s).length) :
    searchBestFuel step finish nodeCap scanCap (n + 1) pre s usedN usedS best = none := by
  simp [searchBestFuel, hN, hp, hS]

/-- 根节点预算为零时，`searchBestBounded` 显式返回 `none`。 -/
theorem searchBestBounded_none_of_nodes_zero {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) (h : nodes = 0) :
    searchBestBounded step finish nodes scans n s = none := by
  unfold searchBestBounded
  have hf : searchBestFuel step finish nodes scans n [] s 0 0 none = none :=
    searchBestFuel_none_of_node_exhausted step finish nodes scans n [] s 0 0 none (by omega)
  simp [hf]

/-- 以 `none` 为初值的子节点折叠恒为 `none`。 -/
theorem fold_none_eq_none {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int) :
    ∀ cs : List (List Int × σ),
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
        (none : Option (SearchStats σ × Nat × Nat)) cs = none := by
  intro cs
  induction cs with
  | nil => rfl
  | cons c cs ih =>
      simp only [List.foldl_cons]
      simpa using ih

/-- 预算单调：两条预算都不减时，子节点折叠的成功结果不变。 -/
theorem fold_some_mono_aux {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap nodeCap' scanCap' n : Nat) (pre : List Int)
    (_hN : nodeCap ≤ nodeCap') (_hS : scanCap ≤ scanCap')
    (ih : ∀ (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      searchBestFuel step finish nodeCap' scanCap' n pre s usedN usedS best
        = some (st, uN, uS)) :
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
      List.foldl (fun acc c =>
        match acc with
        | none => none
        | some (st, uN, uS) =>
            match searchBestFuel step finish nodeCap' scanCap' n (pre ++ c.1) c.2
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
      cases hstep : searchBestFuel step finish nodeCap scanCap n (pre ++ c.1) c.2
          uN uS init.best with
      | none =>
          simp only [hstep] at h
          simp only [fold_none_eq_none step finish nodeCap scanCap n pre cs] at h
          cases h
      | some r =>
          rcases r with ⟨st1, uN1, uS1⟩
          simp only [hstep] at h ⊢
          have hb := ih (pre ++ c.1) c.2 uN uS init.best hstep
          rw [hb]
          exact ihcs _ uN1 uS1 h

/-- 预算单调：两条预算都不减时，成功结果与剩余预算都不变。 -/
theorem searchBestFuel_mono {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    {nodeCap scanCap nodeCap' scanCap' : Nat}
    (hN : nodeCap ≤ nodeCap') (hS : scanCap ≤ scanCap') :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestFuel step finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      searchBestFuel step finish nodeCap' scanCap' n pre s usedN usedS best
        = some (st, uN, uS) := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestFuel] at h ⊢
      by_cases hn : usedN + 1 > nodeCap
      · simp [hn] at h
      · have hn' : ¬ usedN + 1 > nodeCap' := by omega
        simp only [hn, hn', ↓reduceIte] at h ⊢
        exact h
  | succ n ih =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestFuel] at h ⊢
      by_cases hn : usedN + 1 > nodeCap
      · simp [hn] at h
      · have hn' : ¬ usedN + 1 > nodeCap' := by omega
        simp only [hn, hn'] at h ⊢
        by_cases hp : pruneNow pre best
        · simp only [hp, ↓reduceIte] at h ⊢
          exact h
        · simp [hp] at h ⊢
          by_cases hs : usedS + (step s).length > scanCap
          · exfalso; omega
          · rcases h with ⟨hle, hfold0⟩
            constructor
            · omega
            · let base : SearchStats σ :=
                { best := best, nodes := 1, scanned := (step s).length,
                  pruned := 0, leaves := 0 }
              have hfold : List.foldl (fun acc c =>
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
                  (some (base, usedN + 1, usedS + (step s).length)) (step s) =
                some (st, uN, uS) := by
                simpa [base] using hfold0
              have hmono := fold_some_mono_aux step finish nodeCap scanCap nodeCap' scanCap'
                n pre hN hS ih (step s) base (usedN + 1) (usedS + (step s).length) hfold
              simpa [base] using hmono

/-- `searchBestBounded` 的预算单调性。 -/
theorem searchBestBounded_mono {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int)
    {nodes scans nodes' scans' n : Nat} {s : σ} {st : SearchStats σ}
    (h : searchBestBounded step finish nodes scans n s = some st)
    (hN : nodes ≤ nodes') (hS : scans ≤ scans') :
    searchBestBounded step finish nodes' scans' n s = some st := by
  simp only [searchBestBounded, Option.map_eq_some_iff] at h ⊢
  rcases h with ⟨r, hr, rfl⟩
  exact ⟨r, searchBestFuel_mono step finish hN hS n [] s 0 0 none hr, rfl⟩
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

-- @proof-triple positive: fold_none_eq_none
-- @proof-triple negative: searchBestBounded_none_iff_within
-- @proof-triple hardened: searchBestBounded_some_stats
