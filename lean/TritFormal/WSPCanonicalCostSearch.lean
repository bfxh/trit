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
import Init.RCases
import Init.Omega
import Init.NotationExtra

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
      mkStats (mergeBest best (some (pre ++ finish s, s))) 1 0 0 1
  | n + 1, pre, s, best =>
      if pruneNow pre best then
        mkStats best 1 0 1 0
      else
        (kept s).foldl (fun acc c =>
          let r := searchBestStatsCost all kept finish n (pre ++ c.1) c.2 acc.best
          addStats acc r)
          (mkStats best 1 (all s).length 0 0)

/-- 与 `searchBestStatsCost` 同形的子节点折叠。 -/
def foldStatsCost {σ : Type} (all : σ → List (List Int × σ))
    (kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) (cs : List (List Int × σ))
    (init : SearchStats σ) : SearchStats σ :=
  cs.foldl (fun acc c =>
    let r := searchBestStatsCost all kept finish n (pre ++ c.1) c.2 acc.best
    addStats acc r) init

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
              mkStats best 1 (all s).length 0 0
            cs.foldl (fun acc c =>
              match acc with
              | none => none
              | some (st, uN, uS) =>
                  match searchBestCost all kept finish nodeCap scanCap n (pre ++ c.1) c.2
                      uN uS st.best with
                  | none => none
                  | some (st', uN', uS') =>
                      some (addStats st st', uN', uS'))
              (some (base, usedN', usedS + (all s).length))

/-- 根调用版本：只返回统计量。 -/
def searchBestBoundedCost {σ : Type} (all : σ → List (List Int × σ))
    (kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) : Option (SearchStats σ) :=
  (searchBestCost all kept finish nodes scans n [] s 0 0 none).map (fun r => r.1)

/-- 计数感知的逐节点预算 DFS：与 `searchBestCost` 同形，但在展开节点把
    `filtered` / `deduped` 累加进统计量。`mid` 是层内过滤后的候选。 -/
def searchBestCostCounts {σ : Type} (all mid kept : σ → List (List Int × σ))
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
                  match searchBestCostCounts all mid kept finish nodeCap scanCap n
                      (pre ++ c.1) c.2 uN uS st.best with
                  | none => none
                  | some (st', uN', uS') =>
                      some (addStatsCounts st st', uN', uS'))
              (some (base, usedN', usedS + (all s).length))

/-- 只擦掉结果里的计数，保留预算用量。 -/
def eraseResult {σ : Type} :
    Option (SearchStats σ × Nat × Nat) → Option (SearchStats σ × Nat × Nat)
  | none => none
  | some (st, uN, uS) => some (eraseCounts st, uN, uS)

/-- 根调用的计数版预算搜索：只返回统计量。 -/
def searchBestBoundedCostCounts {σ : Type} (all mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodes scans n : Nat) (s : σ) : Option (SearchStats σ) :=
  (searchBestCostCounts all mid kept finish nodes scans n [] s 0 0 none).map
    (fun r => r.1)

/-- 与 `searchBestStatsCost` 同形，但在每个展开节点把 `filtered` / `deduped`
    真正填进 `SearchStats`；`all` 扣扫描，`mid` 是层内过滤后的候选，`kept`
    是去重后实际递归的候选。 -/
def searchBestStatsCounts {σ : Type} (all mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) :
    Nat → List Int → σ → Option (List Int × σ) → SearchStats σ
  | 0, pre, s, best =>
      mkStats (mergeBest best (some (pre ++ finish s, s))) 1 0 0 1
  | n + 1, pre, s, best =>
      if pruneNow pre best then
        mkStats best 1 0 1 0
      else
        (kept s).foldl (fun acc c =>
          let r := searchBestStatsCounts all mid kept finish n (pre ++ c.1) c.2 acc.best
          addStatsCounts acc r)
          (mkStatsCounts best 1 (all s).length 0 0
            ((all s).length - (mid s).length)
            ((mid s).length - (kept s).length))

/-- `addStatsCounts` 折叠擦掉计数后，等于逐项 `addStats` 折叠。 -/
theorem eraseCounts_foldl_addStatsCounts {α σ : Type} (l : List α)
    (f : Option (List Int × σ) → α → SearchStats σ) (init : SearchStats σ) :
    eraseCounts (l.foldl (fun acc a => addStatsCounts acc (f acc.best a)) init)
      = l.foldl (fun acc a => addStats acc (eraseCounts (f acc.best a))) (eraseCounts init) := by
  induction l generalizing init with
  | nil => rfl
  | cons a rest ih =>
      simp only [List.foldl_cons]
      rw [ih]
      rfl

/-- 计数感知折叠擦掉计数后，与原五字段统计折叠完全一致。 -/
theorem eraseCounts_searchBestStatsCounts {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)),
      eraseCounts (searchBestStatsCounts all mid kept finish n pre s best)
        = searchBestStatsCost all kept finish n pre s best := by
  intro n
  induction n with
  | zero =>
      intro pre s best
      rfl
  | succ n ih =>
      intro pre s best
      simp only [searchBestStatsCounts, searchBestStatsCost]
      split
      · rfl
      · simpa only [eraseCounts_mkStatsCounts, ih] using
          (eraseCounts_foldl_addStatsCounts (kept s)
            (fun best c => searchBestStatsCounts all mid kept finish n (pre ++ c.1) c.2 best)
            (mkStatsCounts best 1 (all s).length 0 0
              ((all s).length - (mid s).length)
              ((mid s).length - (kept s).length)))

/-- 结果擦除对折叠的逐点提升。 -/
theorem eraseResult_foldl {α σ : Type} (l : List α)
    (stepC stepP : Option (SearchStats σ × Nat × Nat) → α →
      Option (SearchStats σ × Nat × Nat))
    (initC initP : Option (SearchStats σ × Nat × Nat))
    (hinit : eraseResult initC = initP)
    (hstep : ∀ accC accP a, eraseResult accC = accP →
      eraseResult (stepC accC a) = stepP accP a) :
    eraseResult (l.foldl stepC initC) = l.foldl stepP initP := by
  induction l generalizing initC initP with
  | nil => exact hinit
  | cons a rest ih =>
      simp only [List.foldl_cons]
      exact ih (stepC initC a) (stepP initP a) (hstep initC initP a hinit)

/-- 计数感知预算 DFS 擦掉计数后，与原预算 DFS 的统计、剩余预算完全一致。 -/
theorem eraseResult_searchBestCostCounts {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)),
      eraseResult (searchBestCostCounts all mid kept finish nodeCap scanCap
        n pre s usedN usedS best)
        = searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best
      simp only [searchBestCostCounts, searchBestCost]
      split <;> rfl
  | succ n ih =>
      intro pre s usedN usedS best
      simp only [searchBestCostCounts, searchBestCost]
      split
      · rfl
      · split
        · rfl
        · split
          · rfl
          · apply eraseResult_foldl
            · rfl
            · intro accC accP c h
              cases accC with
              | none =>
                  simp [eraseResult] at h
                  subst h
                  simp [eraseResult]
              | some r =>
                  obtain ⟨st, uN, uS⟩ := r
                  simp [eraseResult] at h
                  subst h
                  have hrec := ih (pre ++ c.1) c.2 uN uS st.best
                  cases hc : searchBestCostCounts all mid kept finish nodeCap scanCap
                      n (pre ++ c.1) c.2 uN uS st.best with
                  | none =>
                      rw [hc] at hrec
                      have hp : searchBestCost all kept finish nodeCap scanCap
                          n (pre ++ c.1) c.2 uN uS st.best = none := by
                        simpa [eraseResult] using hrec.symm
                      simp [hc, hp, eraseResult]
                  | some r2 =>
                      obtain ⟨st2, uN2, uS2⟩ := r2
                      rw [hc] at hrec
                      have hp : searchBestCost all kept finish nodeCap scanCap
                          n (pre ++ c.1) c.2 uN uS st.best
                          = some (eraseCounts st2, uN2, uS2) := by
                        simpa [eraseResult] using hrec.symm
                      simp [hc, hp, eraseResult]
                      rfl

/-- 根计数搜索擦掉计数后，等于原根预算搜索（成功/失败与预算用量都一致）。 -/
theorem eraseCounts_searchBestBoundedCostCounts {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (nodes scans n : Nat) (s : σ) :
    (searchBestBoundedCostCounts all mid kept finish nodes scans n s).map eraseCounts
      = searchBestBoundedCost all kept finish nodes scans n s := by
  unfold searchBestBoundedCostCounts searchBestBoundedCost
  rw [← eraseResult_searchBestCostCounts]
  cases searchBestCostCounts all mid kept finish nodes scans n [] s 0 0 none <;> rfl

/-- 计数不越过扫描数：`filtered`、`deduped` 各自不超过 `scanned`。 -/
def CountsWithinScanned {σ : Type} (st : SearchStats σ) : Prop :=
  st.filtered ≤ st.scanned ∧ st.deduped ≤ st.scanned

theorem countsWithin_addStatsCounts {σ : Type} {a b : SearchStats σ}
    (ha : CountsWithinScanned a) (hb : CountsWithinScanned b) :
    CountsWithinScanned (addStatsCounts a b) := by
  unfold CountsWithinScanned at *
  simp only [addStatsCounts]
  constructor <;> omega

/-- 单节点计数不越过本层扫描数。 -/
theorem countsWithin_mkStatsCounts {σ : Type}
    (best : Option (List Int × σ)) (s : σ)
    (all mid kept : σ → List (List Int × σ))
    (hmid : (mid s).length ≤ (all s).length) :
    CountsWithinScanned
      (mkStatsCounts best 1 (all s).length 0 0
        ((all s).length - (mid s).length)
        ((mid s).length - (kept s).length)) := by
  unfold CountsWithinScanned
  simp only [mkStatsCounts]
  constructor <;> omega

/-- 计数感知解释器的子节点折叠。 -/
def foldStatsCounts {σ : Type} (all mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) (n : Nat) (pre : List Int)
    (cs : List (List Int × σ)) (init : SearchStats σ) : SearchStats σ :=
  cs.foldl (fun acc c =>
    let r := searchBestStatsCounts all mid kept finish n (pre ++ c.1) c.2 acc.best
    addStatsCounts acc r) init

theorem foldStatsCounts_countsWithin {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (n : Nat) (pre : List Int) :
    ∀ (cs : List (List Int × σ)) (init : SearchStats σ),
      CountsWithinScanned init →
      (∀ (acc : SearchStats σ) (c : List Int × σ), CountsWithinScanned acc →
        CountsWithinScanned (addStatsCounts acc
          (searchBestStatsCounts all mid kept finish n (pre ++ c.1) c.2 acc.best))) →
      CountsWithinScanned (foldStatsCounts all mid kept finish n pre cs init) := by
  intro cs
  induction cs with
  | nil => intro init hinit _; simpa [foldStatsCounts] using hinit
  | cons c cs ih =>
      intro init hinit hstep
      simp only [foldStatsCounts, List.foldl_cons]
      exact ih (addStatsCounts init
        (searchBestStatsCounts all mid kept finish n (pre ++ c.1) c.2 init.best))
        (hstep init c hinit) hstep

/-- 计数感知解释器的 `filtered` / `deduped` 都不超过 `scanned`。 -/
theorem searchBestStatsCounts_countsWithin {σ : Type}
    (all mid kept : σ → List (List Int × σ)) (finish : σ → List Int)
    (hmid : ∀ s, (mid s).length ≤ (all s).length) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (best : Option (List Int × σ)),
      CountsWithinScanned (searchBestStatsCounts all mid kept finish n pre s best) := by
  intro n
  induction n with
  | zero =>
      intro pre s best
      simp [searchBestStatsCounts, CountsWithinScanned]
  | succ n ih =>
      intro pre s best
      rw [searchBestStatsCounts]
      by_cases hp : pruneNow pre best
      · simp [hp, CountsWithinScanned]
      · have hpf : pruneNow pre best = false := by simpa using hp
        simp only [hpf]
        change CountsWithinScanned
          (foldStatsCounts all mid kept finish n pre (kept s)
            (mkStatsCounts best 1 (all s).length 0 0
              ((all s).length - (mid s).length)
              ((mid s).length - (kept s).length)))
        apply foldStatsCounts_countsWithin
        · exact countsWithin_mkStatsCounts best s all mid kept (hmid s)
        · intro acc c hacc
          exact countsWithin_addStatsCounts hacc (ih (pre ++ c.1) c.2 acc.best)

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

/-- 若折叠函数在 `none` 累加器上恒返回 `none`，则从 `none` 出发的折叠恒为 `none`。 -/
theorem foldl_none_of_step {α β : Type} (f : Option β → α → Option β)
    (hf : ∀ c, f none c = none) :
    ∀ cs : List α, List.foldl f none cs = none
  | [] => rfl
  | c :: cs => by
      simp only [List.foldl_cons]
      rw [hf c]
      exact foldl_none_of_step f hf cs

/-- 折叠不变量：若每一步都在累加器统计量上 `addStatsCounts` 加上同形的子节点
    统计量 `G`，则折叠终点的统计量等于同形的 `foldl`。步函数作为存在量词里的
    变量传入，调用点由实际步函数统一，避免 `match` 辅助声明名字不同导致的失配。 -/
theorem fold_addStatsCounts_inv {α σ : Type}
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
            = some (addStatsCounts st (G st.best c), uN', uS'))) →
      st = cs.foldl (fun acc c => addStatsCounts acc (G acc.best c)) init := by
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
        have htail := ih (addStatsCounts init (G init.best a)) uN1 uS1
          ⟨f, hfold, hnone, hsome⟩
        simpa only [List.foldl_cons] using htail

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

/-- 成功侧整记录统计精确性（计数版）：预算成功返回的 `SearchStats` 与无预算的
    `searchBestStatsCounts` 逐字段相等，`filtered` / `deduped` 也在内。 -/
theorem searchBestCostCounts_some_stats {σ : Type}
    (all mid kept : σ → List (List Int × σ))
    (finish : σ → List Int) (nodeCap scanCap : Nat) :
    ∀ (n : Nat) (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestCostCounts all mid kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      st = searchBestStatsCounts all mid kept finish n pre s best := by
  intro n
  induction n with
  | zero =>
      intro pre s usedN usedS best st uN uS h
      simp only [searchBestCostCounts] at h
      split at h
      · cases h
      · simp only [Option.some.injEq, Prod.mk.injEq] at h
        rcases h with ⟨rfl, rfl, rfl⟩
        simp [searchBestStatsCounts]
  | succ n ih =>
      intro pre s usedN usedS best st uN uS h
      cases best with
      | none =>
          simp only [searchBestCostCounts, pruneNow] at h
          by_cases hn : usedN + 1 > nodeCap
          · simp [hn] at h
          · by_cases hs : usedS + (all s).length > scanCap
            · simp [hn, hs] at h
            · simp [hn, hs] at h
              have hstats : st = foldStatsCounts all mid kept finish n pre (kept s)
                  (mkStatsCounts none 1 (all s).length 0 0
                    ((all s).length - (mid s).length)
                    ((mid s).length - (kept s).length)) := by
                refine fold_addStatsCounts_inv (G := fun (best : Option (List Int × σ))
                  (c : List Int × σ) =>
                  searchBestStatsCounts all mid kept finish n (pre ++ c.1) c.2 best)
                  (cs := kept s)
                  (init := mkStatsCounts none 1 (all s).length 0 0
                    ((all s).length - (mid s).length)
                    ((mid s).length - (kept s).length))
                  (uN := usedN + 1) (uS := usedS + (all s).length) (uN' := uN) (uS' := uS) ?_
                refine ⟨_, h, ?_, ?_⟩
                · intro c
                  rfl
                · intro st uN uS c hne
                  cases hc : searchBestCostCounts all mid kept finish nodeCap scanCap n
                      (pre ++ c.1) c.2 uN uS st.best with
                  | none => exact absurd (by simp [hc]) hne
                  | some r =>
                      obtain ⟨st', uN', uS'⟩ := r
                      have hst := ih (pre ++ c.1) c.2 uN uS st.best hc
                      exact ⟨uN', uS', by simp [hc, addStatsCounts, hst]⟩
              simpa [searchBestStatsCounts, foldStatsCounts, pruneNow] using hstats
      | some b =>
          simp only [searchBestCostCounts, pruneNow] at h
          by_cases hn : usedN + 1 > nodeCap
          · simp [hn] at h
          · by_cases hp : prefixPruneExact pre b.1 = true
            · simp [hn, hp] at h
              rcases h with ⟨hst, _⟩
              simpa [searchBestStatsCounts, mkStatsCounts, hp, pruneNow] using hst.symm
            · have hpf : prefixPruneExact pre b.1 = false := by simpa using hp
              by_cases hs : usedS + (all s).length > scanCap
              · simp [hn, hpf, hs] at h
              · simp [hn, hpf, hs] at h
                have hstats : st = foldStatsCounts all mid kept finish n pre (kept s)
                    (mkStatsCounts (some b) 1 (all s).length 0 0
                      ((all s).length - (mid s).length)
                      ((mid s).length - (kept s).length)) := by
                  refine fold_addStatsCounts_inv (G := fun (best : Option (List Int × σ))
                    (c : List Int × σ) =>
                    searchBestStatsCounts all mid kept finish n (pre ++ c.1) c.2 best)
                    (cs := kept s)
                    (init := mkStatsCounts (some b) 1 (all s).length 0 0
                      ((all s).length - (mid s).length)
                      ((mid s).length - (kept s).length))
                    (uN := usedN + 1) (uS := usedS + (all s).length) (uN' := uN) (uS' := uS) ?_
                  refine ⟨_, h, ?_, ?_⟩
                  · intro c
                    rfl
                  · intro st uN uS c hne
                    cases hc : searchBestCostCounts all mid kept finish nodeCap scanCap n
                        (pre ++ c.1) c.2 uN uS st.best with
                    | none => exact absurd (by simp [hc]) hne
                    | some r =>
                        obtain ⟨st', uN', uS'⟩ := r
                        have hst := ih (pre ++ c.1) c.2 uN uS st.best hc
                        exact ⟨uN', uS', by simp [hc, addStatsCounts, hst]⟩
                simpa [searchBestStatsCounts, foldStatsCounts, hpf, pruneNow] using hstats

/-- 子节点折叠的预算守恒：成功时剩余预算等于初始预算加已消耗统计量。 -/
theorem fold_some_used_aux {σ : Type}
    (all : σ → List (List Int × σ)) (kept : σ → List (List Int × σ))
    (finish : σ → List Int)
    (nodeCap scanCap n : Nat) (pre : List Int)
    (ih : ∀ (pre : List Int) (s : σ) (usedN usedS : Nat)
      (best : Option (List Int × σ)) {st : SearchStats σ} {uN uS : Nat},
      searchBestCost all kept finish nodeCap scanCap n pre s usedN usedS best
        = some (st, uN, uS) →
      uN = usedN + st.nodes ∧ uS = usedS + st.scanned) :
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
                simpa [searchBestCost, pruneNow, hn, hs] using h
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
                  simpa [searchBestCost, pruneNow, hn, hpf, hs] using h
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
                simpa [base] using hfold0
              have hmono := fold_some_mono_aux all kept finish
                nodeCap scanCap nodeCap' scanCap' n pre hN hS ih
                (kept s) base (usedN + 1) (usedS + (all s).length) hfold
              simpa [base] using hmono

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
          simp [hn, hpf, hs, base, hfold]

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
                simpa [searchBestCost, pruneNow, hn, hs] using h
              let base : SearchStats σ :=
                { best := none, nodes := 1, scanned := (all s).length,
                  pruned := 0, leaves := 0 }
              have hcaps := fold_some_caps_aux all kept finish nodeCap scanCap n pre ih
                (kept s) base (usedN + 1) (usedS + (all s).length)
                (by omega) (by omega) hfold
              simpa [base] using hcaps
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
                  simpa [searchBestCost, pruneNow, hn, hpf, hs] using h
                let base : SearchStats σ :=
                  { best := some b, nodes := 1, scanned := (all s).length,
                    pruned := 0, leaves := 0 }
                have hcaps := fold_some_caps_aux all kept finish nodeCap scanCap n pre ih
                  (kept s) base (usedN + 1) (usedS + (all s).length)
                  (by omega) (by omega) hfold
                simpa [base] using hcaps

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

end CostSearch
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: searchBestStatsCost_best_eq_searchBestPrunedExact
-- @proof-triple negative: searchBestBoundedCost_none_iff_not_within
-- @proof-triple hardened: searchBestBoundedCost_some_iff_within
