/-
trit-formal / WSPCanonicalCostSearch.lean

Rust `search` 的逐节点预算是两套列表：非剪枝节点按 `layer_all`（全部候选）
扣扫描预算，但递归只进入 `choices_at_min_layer_key` 过滤并 `seen` 去重后的
kept 候选。`WSPCanonicalFuelSearch` 的 `searchBestFuel` 只有一套列表，因此
要么扫描扣 kept 数、要么递归进全部候选；`keyCostTree` 的 `walk` 有过滤/去重
和精确 `layer_all` 扫描，但没有 incumbent 前缀剪枝。

本文件把两套列表拆开：

- `all s`：本层全部候选，只用于扣扫描预算；
- `kept s`：过滤/去重后的候选，用于递归；
- `searchBestCost`：带 incumbent 前缀剪枝的逐节点预算 DFS；
- `searchBestStatsCost` / `foldStatsCost`：与递归同形的统计折叠，节点扫描量
  取 `(all s).length`。

本文件先给成功侧统计精确性：预算成功返回的 `SearchStats` 与
`searchBestStatsCost` 完全相同。失败侧与双向预算契约在后续增量补。
-/

import TritFormal.WSPCanonicalFuelSearch

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace CostSearch

open BestSearch
open PrunedSearch
open FuelSearch

/-- 两列表预算搜索的统计折叠；节点扫描量是本层全部候选数。 -/
def searchBestStatsCost {σ : Type} (all : σ → List (List Int × σ))
    (kept : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ) → SearchStats σ
  | 0, pre, s, best =>
      { best := mergeBest best (some (pre ++ finish s, s)),
        nodes := 1, scanned := 0, pruned := 0, leaves := 1 }
  | n + 1, pre, s, best =>
      if pruneNow pre best then
        { best := best, nodes := 1, scanned := 0, pruned := 1, leaves := 0 }
      else
        (kept s).foldl (fun acc c =>
          let r := searchBestStatsCost all kept finish n (pre ++ c.1) c.2 acc.best
          { best := r.best,
            nodes := acc.nodes + r.nodes,
            scanned := acc.scanned + r.scanned,
            pruned := acc.pruned + r.pruned,
            leaves := acc.leaves + r.leaves })
          { best := best, nodes := 1, scanned := (all s).length,
            pruned := 0, leaves := 0 }

/-- 与 `searchBestStatsCost` 同形的子节点折叠。 -/
def foldStatsCost {σ : Type} (all : σ → List (List Int × σ))
    (kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (cs : List (List Int × σ))
    (init : SearchStats σ) : SearchStats σ :=
  cs.foldl (fun acc c =>
    let r := searchBestStatsCost all kept finish n (pre ++ c.1) c.2 acc.best
    { best := r.best,
      nodes := acc.nodes + r.nodes,
      scanned := acc.scanned + r.scanned,
      pruned := acc.pruned + r.pruned,
      leaves := acc.leaves + r.leaves }) init

/-- 两列表逐节点预算 DFS：扫描扣 `all`，递归走 `kept`。 -/
def searchBestCost {σ : Type} (all : σ → List (List Int × σ))
    (kept : σ → List (List Int × σ)) (finish : σ → List Int)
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
          let cs := kept s
          if usedS + (all s).length > scanCap then none
          else
            let base : SearchStats σ :=
              { best := best, nodes := 1, scanned := (all s).length,
                pruned := 0, leaves := 0 }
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
              (some (base, usedN', usedS + (all s).length))

/-- 根调用版本：只返回统计量。 -/
def searchBestBoundedCost {σ : Type} (all : σ → List (List Int × σ))
    (kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) : Option (SearchStats σ) :=
  (searchBestCost all kept finish nodes scans n [] s 0 0 none).map (fun r => r.1)

/-- 子节点折叠的统计精确性；把 `n` 层的归纳假设显式传入。 -/
theorem fold_some_stats_aux {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int)
    (ih : ∀ (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      st = searchBestStatsCost all kept finish n pre s best) :
    ∀ (cs : List (List Int × σ)) (init : SearchStats σ) (uN uS : Nat)
      {st : SearchStats σ} {uN' uS' : Nat},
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
      st = foldStatsCost all kept finish n pre cs init := by
  intro cs
  induction cs with
  | nil =>
      intro init uN uS st uN' uS' h
      simp only [List.foldl_nil, Option.some.injEq, Prod.mk.injEq] at h
      rcases h with ⟨rfl, rfl, rfl⟩
      simp [foldStatsCost]
  | cons c cs ihcs =>
      intro init uN uS st uN' uS' h
      simp only [List.foldl_cons] at h
      cases hc : searchBestCost all kept finish nodeCap scanCap n (pre ++ c.1) c.2
          uN uS init.best with
      | none =>
          have hnone : ∀ cs : List (List Int × σ),
              List.foldl (fun (acc : Option (SearchStats σ × Nat × Nat)) c =>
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
          have hcst : stc = searchBestStatsCost all kept finish n
              (pre ++ c.1) c.2 init.best :=
            ih (pre ++ c.1) c.2 uN uS init.best hc
          have htail := ihcs
            { best := stc.best,
              nodes := init.nodes + stc.nodes,
              scanned := init.scanned + stc.scanned,
              pruned := init.pruned + stc.pruned,
              leaves := init.leaves + stc.leaves } uNc uSc h
          simp only [foldStatsCost, List.foldl_cons]
          simpa [foldStatsCost, hcst] using htail

/-- 成功侧统计精确性：预算成功返回的统计量与 `searchBestStatsCost` 相同。 -/
theorem searchBestCost_some_stats {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      st = searchBestStatsCost all kept finish n pre s best := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestCost] at h
      split at h
      · cases h
      · simp only [Option.some.injEq, Prod.mk.injEq] at h
        rcases h with ⟨rfl, rfl, rfl⟩
        simp [searchBestStatsCost]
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
                simpa [searchBestCost, pruneNow, hn, hs] using h
              let base : SearchStats σ :=
                { best := none, nodes := 1, scanned := (all s).length,
                  pruned := 0, leaves := 0 }
              have hstats := fold_some_stats_aux all kept finish nodeCap scanCap n pre ih
                (kept s) base (usedN + 1) (usedS + (all s).length) hfold
              simpa [searchBestStatsCost, foldStatsCost, base, pruneNow] using hstats
      | some b =>
          simp only [searchBestCost, pruneNow] at h
          by_cases hn : usedN + 1 > nodeCap
          · simp [hn] at h
          · by_cases hp : prefixPruneExact pre b.1 = true
            · simp [hn, hp] at h
              rcases h with ⟨hst, _⟩
              simpa [searchBestStatsCost, hp, pruneNow] using hst.symm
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
                  simpa [searchBestCost, pruneNow, hn, hpf, hs] using h
                let base : SearchStats σ :=
                  { best := some b, nodes := 1, scanned := (all s).length,
                    pruned := 0, leaves := 0 }
                have hstats := fold_some_stats_aux all kept finish nodeCap scanCap n pre ih
                  (kept s) base (usedN + 1) (usedS + (all s).length) hfold
                simpa [searchBestStatsCost, foldStatsCost, base, hpf, pruneNow] using hstats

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

end CostSearch
end GaugeSearch
end WSP
end TritFormal
