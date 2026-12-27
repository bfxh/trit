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
-- @proof-triple positive: eraseResult_searchBestCostCounts
-- @proof-triple negative: fold_addStatsCounts_inv
-- @proof-triple hardened: searchBestCost_some_stats

end CostSearch
end GaugeSearch
end WSP
end TritFormal
