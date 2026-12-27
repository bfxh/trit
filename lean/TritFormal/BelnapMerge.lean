/-
trit-formal / BelnapMerge.lean

Belnap 多源合并的 Lean 模型（镜像 `trit-belnap` 与 `trit-clean` 的合并实现）：

- 真序：`mergeTruth` 对应 `trit_belnap::merge_truth`：首个来源起 `foldl B4.bor`，
  空输入为 `B4.N`。
- 知识序：`mergeKnowledge` 对应 `trit_belnap::merge_knowledge`：首个来源起
  `foldl B4.consensus`，空输入为 `B4.N`。
- 单元格：`candidateState` 把每个观测映射成命题声明（匹配 `T`、非空不匹配 `F`、
  `NULL` 为 `N`），`mergeCellTruth` / `mergeCellKnowledge` 对应
  `trit_clean::merge::merge_cell` 的 `Truth` / `Knowledge` 决策。
-/

import Init.Data.List.Perm
import TritFormal.B4

namespace B4

/-! ## 补全真序 / 知识序格律 -/

theorem band_idem (a : B4) : band a a = a := by
  cases a <;> rfl

theorem bor_idem (a : B4) : bor a a = a := by
  cases a <;> rfl

theorem consensus_assoc (a b c : B4) :
    consensus (consensus a b) c = consensus a (consensus b c) := by
  cases a <;> cases b <;> cases c <;> rfl

theorem gullibility_assoc (a b c : B4) :
    gullibility (gullibility a b) c = gullibility a (gullibility b c) := by
  cases a <;> cases b <;> cases c <;> rfl

theorem consensus_idem (a : B4) : consensus a a = a := by
  cases a <;> rfl

theorem gullibility_idem (a : B4) : gullibility a a = a := by
  cases a <;> rfl

theorem consensus_absorb_gullibility (a b : B4) :
    consensus a (gullibility a b) = a := by
  cases a <;> cases b <;> rfl

theorem gullibility_absorb_consensus (a b : B4) :
    gullibility a (consensus a b) = a := by
  cases a <;> cases b <;> rfl

theorem consensus_distrib_gullibility (a b c : B4) :
    consensus a (gullibility b c) =
      gullibility (consensus a b) (consensus a c) := by
  cases a <;> cases b <;> cases c <;> rfl

theorem gullibility_distrib_consensus (a b c : B4) :
    gullibility a (consensus b c) =
      consensus (gullibility a b) (gullibility a c) := by
  cases a <;> cases b <;> cases c <;> rfl

theorem consensus_threshold :
    consensus .T .F = .N ∧ consensus .T .N = .N ∧
      consensus .F .N = .N ∧ consensus .T .T = .T ∧
      consensus .F .F = .F := by
  decide

theorem gullibility_threshold :
    gullibility .T .F = .B ∧ gullibility .T .N = .T ∧
      gullibility .F .N = .F ∧ gullibility .T .T = .T ∧
      gullibility .F .F = .F := by
  decide

end B4

namespace BelnapMerge

/-- 多源合并策略：真序 join 或知识序 meet。 -/
inductive MergeStrategy where
  | truth
  | knowledge
  deriving DecidableEq, Repr

/-- 真序合并：与 `trit_belnap::merge_truth` 一样，首个元素起向左折叠 `B4.bor`，
空集合得到 `B4.N`。 -/
def mergeTruth : List B4 → B4
  | [] => B4.N
  | x :: xs => xs.foldl B4.bor x

/-- 知识序合并：与 `trit_belnap::merge_knowledge` 一样，首个元素起向左折叠
`B4.consensus`，空集合得到 `B4.N`。 -/
def mergeKnowledge : List B4 → B4
  | [] => B4.N
  | x :: xs => xs.foldl B4.consensus x

/-- 按策略合并声明序列。 -/
def mergeClaims (strategy : MergeStrategy) (claims : List B4) : B4 :=
  match strategy with
  | .truth => mergeTruth claims
  | .knowledge => mergeKnowledge claims

theorem mergeClaims_truth (claims : List B4) :
    mergeClaims .truth claims = mergeTruth claims := rfl

theorem mergeClaims_knowledge (claims : List B4) :
    mergeClaims .knowledge claims = mergeKnowledge claims := rfl

theorem mergeTruth_double (a b : B4) : mergeTruth [a, b] = B4.bor a b := rfl

theorem mergeKnowledge_double (a b : B4) :
    mergeKnowledge [a, b] = B4.consensus a b := rfl

theorem mergeTruth_idem (a : B4) : mergeTruth [a, a] = a := by
  rw [mergeTruth_double, B4.bor_idem]

theorem mergeKnowledge_idem (a : B4) : mergeKnowledge [a, a] = a := by
  rw [mergeKnowledge_double, B4.consensus_idem]

private theorem foldl_bor_shift (acc x : B4) (xs : List B4) :
    xs.foldl B4.bor (B4.bor acc x) = B4.bor acc (xs.foldl B4.bor x) := by
  induction xs generalizing x with
  | nil => rfl
  | cons y ys ih =>
      simp only [List.foldl_cons]
      rw [B4.bor_assoc]
      exact ih (B4.bor x y)

private theorem mergeTruth_cons_cons (x y : B4) (rest : List B4) :
    mergeTruth (x :: y :: rest) = B4.bor x (mergeTruth (y :: rest)) := by
  simp only [mergeTruth]
  rw [List.foldl_cons]
  exact foldl_bor_shift x y rest

private theorem mergeTruth_swap (a b : B4) : ∀ rest : List B4,
    mergeTruth (a :: b :: rest) = mergeTruth (b :: a :: rest)
  | [] => by
      rw [mergeTruth_double, mergeTruth_double, B4.bor_comm]
  | c :: cs => by
      rw [mergeTruth_cons_cons a b (c :: cs),
        mergeTruth_cons_cons b a (c :: cs),
        mergeTruth_cons_cons b c cs,
        mergeTruth_cons_cons a c cs]
      rw [← B4.bor_assoc, B4.bor_comm a b, B4.bor_assoc]

/-- 真序合并对来源顺序不变（`B4.bor` 的交换、结合、幂等律）。 -/
theorem mergeTruth_perm {xs ys : List B4} (h : xs.Perm ys) :
    mergeTruth xs = mergeTruth ys := by
  induction h with
  | nil => rfl
  | cons x hr ih =>
      rename_i l₁ l₂
      cases l₁ with
      | nil =>
          have hl₂ : l₂ = [] := by simpa using hr
          subst hl₂
          rfl
      | cons a rest =>
          cases l₂ with
          | nil => exact (List.not_perm_cons_nil hr).elim
          | cons b rest' =>
              rw [mergeTruth_cons_cons x a rest,
                mergeTruth_cons_cons x b rest', ih]
  | swap x y l => exact mergeTruth_swap y x l
  | trans _ _ ih₁ ih₂ => exact ih₁.trans ih₂

private theorem foldl_consensus_shift (acc x : B4) (xs : List B4) :
    xs.foldl B4.consensus (B4.consensus acc x) =
      B4.consensus acc (xs.foldl B4.consensus x) := by
  induction xs generalizing x with
  | nil => rfl
  | cons y ys ih =>
      simp only [List.foldl_cons]
      rw [B4.consensus_assoc]
      exact ih (B4.consensus x y)

private theorem mergeKnowledge_cons_cons (x y : B4) (rest : List B4) :
    mergeKnowledge (x :: y :: rest) = B4.consensus x (mergeKnowledge (y :: rest)) := by
  simp only [mergeKnowledge]
  rw [List.foldl_cons]
  exact foldl_consensus_shift x y rest

private theorem mergeKnowledge_swap (a b : B4) : ∀ rest : List B4,
    mergeKnowledge (a :: b :: rest) = mergeKnowledge (b :: a :: rest)
  | [] => by
      rw [mergeKnowledge_double, mergeKnowledge_double, B4.consensus_comm]
  | c :: cs => by
      rw [mergeKnowledge_cons_cons a b (c :: cs),
        mergeKnowledge_cons_cons b a (c :: cs),
        mergeKnowledge_cons_cons b c cs,
        mergeKnowledge_cons_cons a c cs]
      rw [← B4.consensus_assoc, B4.consensus_comm a b, B4.consensus_assoc]

/-- 知识序合并对来源顺序不变（`B4.consensus` 的交换、结合、幂等律）。 -/
theorem mergeKnowledge_perm {xs ys : List B4} (h : xs.Perm ys) :
    mergeKnowledge xs = mergeKnowledge ys := by
  induction h with
  | nil => rfl
  | cons x hr ih =>
      rename_i l₁ l₂
      cases l₁ with
      | nil =>
          have hl₂ : l₂ = [] := by simpa using hr
          subst hl₂
          rfl
      | cons a rest =>
          cases l₂ with
          | nil => exact (List.not_perm_cons_nil hr).elim
          | cons b rest' =>
              rw [mergeKnowledge_cons_cons x a rest,
                mergeKnowledge_cons_cons x b rest', ih]
  | swap x y l => exact mergeKnowledge_swap y x l
  | trans _ _ ih₁ ih₂ => exact ih₁.trans ih₂

/-! ## 四值声明的折叠刻画（来源只可能是 T / F / N） -/

private theorem bor_mem_claim (a b : B4)
    (ha : a = .N ∨ a = .F ∨ a = .T) (hb : b = .N ∨ b = .F ∨ b = .T) :
    B4.bor a b = .N ∨ B4.bor a b = .F ∨ B4.bor a b = .T := by
  rcases ha with rfl | rfl | rfl <;> rcases hb with rfl | rfl | rfl <;> decide

private theorem bor_eq_T_iff (a b : B4)
    (ha : a = .N ∨ a = .F ∨ a = .T) (hb : b = .N ∨ b = .F ∨ b = .T) :
    B4.bor a b = .T ↔ a = .T ∨ b = .T := by
  rcases ha with rfl | rfl | rfl <;> rcases hb with rfl | rfl | rfl <;> decide

private theorem foldl_bor_mem_claim (init : B4) (xs : List B4)
    (hi : init = .N ∨ init = .F ∨ init = .T)
    (hxs : ∀ x ∈ xs, x = .N ∨ x = .F ∨ x = .T) :
    xs.foldl B4.bor init = .N ∨ xs.foldl B4.bor init = .F ∨
      xs.foldl B4.bor init = .T := by
  induction xs generalizing init with
  | nil => simpa using hi
  | cons y ys ih =>
      simp only [List.foldl_cons]
      exact ih (B4.bor init y)
        (bor_mem_claim init y hi (hxs y (by simp)))
        (fun z hz => hxs z (by simp [hz]))

private theorem foldl_bor_T_iff (init : B4) (xs : List B4)
    (hi : init = .N ∨ init = .F ∨ init = .T)
    (hxs : ∀ x ∈ xs, x = .N ∨ x = .F ∨ x = .T) :
    xs.foldl B4.bor init = .T ↔ init = .T ∨ .T ∈ xs := by
  induction xs generalizing init with
  | nil => simp [List.foldl]
  | cons y ys ih =>
      simp only [List.foldl_cons]
      rw [ih (B4.bor init y)
        (bor_mem_claim init y hi (hxs y (by simp)))
        (fun z hz => hxs z (by simp [hz]))]
      rw [bor_eq_T_iff init y hi (hxs y (by simp))]
      simp [or_assoc, eq_comm]

/-- 真序合并一个只含 `T/F/N` 的声明序列，结果为 `T` 当且仅当其中出现 `T`。 -/
theorem mergeTruth_eq_T_iff (claims : List B4)
    (h : ∀ x ∈ claims, x = .N ∨ x = .F ∨ x = .T) :
    mergeTruth claims = .T ↔ .T ∈ claims := by
  cases claims with
  | nil => simp [mergeTruth]
  | cons x xs =>
      simp only [mergeTruth]
      rw [foldl_bor_T_iff x xs (h x (by simp)) (fun z hz => h z (by simp [hz]))]
      simp [eq_comm]

private theorem consensus_mem_claim (a b : B4)
    (ha : a = .N ∨ a = .F ∨ a = .T) (hb : b = .N ∨ b = .F ∨ b = .T) :
    B4.consensus a b = .N ∨ B4.consensus a b = .F ∨ B4.consensus a b = .T := by
  rcases ha with rfl | rfl | rfl <;> rcases hb with rfl | rfl | rfl <;> decide

private theorem consensus_eq_T_iff (a b : B4)
    (ha : a = .N ∨ a = .F ∨ a = .T) (hb : b = .N ∨ b = .F ∨ b = .T) :
    B4.consensus a b = .T ↔ a = .T ∧ b = .T := by
  rcases ha with rfl | rfl | rfl <;> rcases hb with rfl | rfl | rfl <;> decide

private theorem foldl_consensus_T_iff (init : B4) (xs : List B4)
    (hi : init = .N ∨ init = .F ∨ init = .T)
    (hxs : ∀ x ∈ xs, x = .N ∨ x = .F ∨ x = .T) :
    xs.foldl B4.consensus init = .T ↔
      init = .T ∧ ∀ x ∈ xs, x = .T := by
  induction xs generalizing init with
  | nil => simp [List.foldl]
  | cons y ys ih =>
      simp only [List.foldl_cons]
      rw [ih (B4.consensus init y)
        (consensus_mem_claim init y hi (hxs y (by simp)))
        (fun z hz => hxs z (by simp [hz]))]
      rw [consensus_eq_T_iff init y hi (hxs y (by simp))]
      simp [and_assoc]

/-- 知识序合并一个只含 `T/F/N` 的声明序列，结果为 `T` 当且仅当非空且全为 `T`。 -/
theorem mergeKnowledge_eq_T_iff (claims : List B4)
    (h : ∀ x ∈ claims, x = .N ∨ x = .F ∨ x = .T) :
    mergeKnowledge claims = .T ↔ claims ≠ [] ∧ ∀ x ∈ claims, x = .T := by
  cases claims with
  | nil => simp [mergeKnowledge]
  | cons x xs =>
      simp only [mergeKnowledge]
      rw [foldl_consensus_T_iff x xs (h x (by simp)) (fun z hz => h z (by simp [hz]))]
      simp

/-! ## 单元格声明与 trit-clean 合并模型 -/

/-- 单个观测对命题“该格取值 = candidate”的声明：匹配给 `T`，非空不匹配给 `F`，
`NULL` 给 `N`。对应 `trit_clean::merge::merge_cell` 内部的 claim 构造。 -/
def claimFor {α : Type} [DecidableEq α] (candidate : α) : Option α → B4
  | none => B4.N
  | some observed => if observed = candidate then B4.T else B4.F

/-- 候选值在若干观测下的合并状态。 -/
def candidateState {α : Type} [DecidableEq α] (strategy : MergeStrategy)
    (candidate : α) (observations : List (Option α)) : B4 :=
  mergeClaims strategy (observations.map (claimFor candidate))

private theorem claimFor_mem_claim {α : Type} [DecidableEq α] (c : α) (o : Option α) :
    claimFor c o = B4.N ∨ claimFor c o = B4.F ∨ claimFor c o = B4.T := by
  cases o with
  | none => simp [claimFor]
  | some x =>
      by_cases h : x = c <;> simp [claimFor, h]

private theorem claimFor_eq_T_iff {α : Type} [DecidableEq α] (c : α) (o : Option α) :
    claimFor c o = B4.T ↔ o = some c := by
  cases o with
  | none => simp [claimFor]
  | some x =>
      by_cases h : x = c <;> simp [claimFor, h]

private theorem T_mem_map_claimFor_iff {α : Type} [DecidableEq α]
    (c : α) (obs : List (Option α)) :
    B4.T ∈ obs.map (claimFor c) ↔ some c ∈ obs := by
  rw [List.mem_map]
  constructor
  · rintro ⟨o, ho, hT⟩
    exact (claimFor_eq_T_iff c o).mp hT ▸ ho
  · intro h
    exact ⟨some c, h, (claimFor_eq_T_iff c (some c)).mpr rfl⟩

/-- 真序下候选 `c` 的状态为 `T` 当且仅当确有来源观测到 `c`。 -/
theorem candidateState_truth_eq_T_iff {α : Type} [DecidableEq α]
    (c : α) (obs : List (Option α)) :
    candidateState .truth c obs = B4.T ↔ some c ∈ obs := by
  unfold candidateState mergeClaims
  rw [mergeTruth_eq_T_iff _ (by
    intro x hx
    rw [List.mem_map] at hx
    rcases hx with ⟨o, _, rfl⟩
    exact claimFor_mem_claim c o)]
  exact T_mem_map_claimFor_iff c obs

private theorem forall_mem_map_claimFor_eq_T_iff {α : Type} [DecidableEq α]
    (c : α) (obs : List (Option α)) :
    (∀ x ∈ obs.map (claimFor c), x = B4.T) ↔ ∀ o ∈ obs, o = some c := by
  constructor
  · intro h o ho
    exact (claimFor_eq_T_iff c o).mp
      (h (claimFor c o) (List.mem_map.mpr ⟨o, ho, rfl⟩))
  · intro h x hx
    rw [List.mem_map] at hx
    rcases hx with ⟨o, ho, rfl⟩
    exact (claimFor_eq_T_iff c o).mpr (h o ho)

/-- 知识序下候选 `c` 的状态为 `T` 当且仅当非空观测全部等于 `some c`。 -/
theorem candidateState_knowledge_eq_T_iff {α : Type} [DecidableEq α]
    (c : α) (obs : List (Option α)) :
    candidateState .knowledge c obs = B4.T ↔
      some c ∈ obs ∧ ∀ o ∈ obs, o = some c := by
  unfold candidateState mergeClaims
  rw [mergeKnowledge_eq_T_iff _ (by
    intro x hx
    rw [List.mem_map] at hx
    rcases hx with ⟨o, _, rfl⟩
    exact claimFor_mem_claim c o)]
  rw [forall_mem_map_claimFor_eq_T_iff]
  constructor
  · rintro ⟨hne, hall⟩
    cases obs with
    | nil => exact (hne rfl).elim
    | cons o rest =>
        have ho : o = some c := hall o (by simp)
        exact ⟨by simp [ho], hall⟩
  · rintro ⟨hmem, hall⟩
    refine ⟨?_, hall⟩
    intro hnil
    have hob : obs = [] := List.map_eq_nil_iff.mp hnil
    rw [hob] at hmem
    simp at hmem

/-- 合并后的单元格结论（与 `trit_clean::MergeDecision` 同构；冲突值列表由 Rust
侧排序后保留，这里只区分三类结论）。 -/
inductive CellDecision (α : Type) where
  | agreed (value : α)
  | conflicted
  | undetermined
  deriving DecidableEq, Repr

/-- 观测中的非空值序列（保序，不去重；对应 `merge_cell` 的 distinct 集合语义）。 -/
def observedValues {α : Type} : List (Option α) → List α
  | [] => []
  | none :: rest => observedValues rest
  | some v :: rest => v :: observedValues rest

private theorem observedValues_mem_iff {α : Type} (obs : List (Option α)) (v : α) :
    v ∈ observedValues obs ↔ some v ∈ obs := by
  induction obs with
  | nil => simp [observedValues]
  | cons o rest ih =>
      cases o <;> simp [observedValues, ih]

private theorem observedValues_eq_nil_iff {α : Type} (obs : List (Option α)) :
    observedValues obs = [] ↔ ∀ o ∈ obs, o = none := by
  induction obs with
  | nil => simp [observedValues]
  | cons o rest ih =>
      cases o with
      | none =>
          simpa [observedValues] using ih
      | some v =>
          simp [observedValues]

/-! ### 真序单元格决策 -/

/-- 真序合并一个单元格：忽略 `NULL`；恰有一个不同非空值则一致，多个则冲突，
全为 `NULL` 则未定。与 `trit_clean::merge_cell(..., MergeStrategy::Truth)` 同口径。 -/
def mergeCellTruth {α : Type} [DecidableEq α] (obs : List (Option α)) : CellDecision α :=
  match observedValues obs with
  | [] => .undetermined
  | v :: rest =>
      if rest.all (fun w => decide (w = v)) then .agreed v else .conflicted

/-- 真序：所有观测都是 `NULL`。 -/
theorem mergeCellTruth_undetermined_iff {α : Type} [DecidableEq α]
    (obs : List (Option α)) :
    mergeCellTruth obs = .undetermined ↔ ∀ o ∈ obs, o = none := by
  by_cases hnil : observedValues obs = []
  · have hall : ∀ o ∈ obs, o = none := (observedValues_eq_nil_iff obs).mp hnil
    have hout : mergeCellTruth obs = .undetermined := by
      simp [mergeCellTruth, hnil]
    rw [hout]
    exact ⟨fun _ => hall, fun _ => rfl⟩
  · cases hv : observedValues obs with
    | nil => exact (hnil hv).elim
    | cons v rest =>
        have hmem : some v ∈ obs :=
          (observedValues_mem_iff obs v).mp (by simp [hv])
        have hnot : ¬ ∀ o ∈ obs, o = none := by
          intro h
          have hvnone : some v = none := h (some v) hmem
          simp at hvnone
        rw [mergeCellTruth, hv]
        have hneq : (if rest.all (fun w => decide (w = v)) then
            CellDecision.agreed v else CellDecision.conflicted) ≠ CellDecision.undetermined := by
          split <;> simp
        constructor
        · intro hout
          exact (hneq hout).elim
        · intro hall
          exact (hnot hall).elim

/-- 真序：存在一个一致值 `v` 当且仅当所有非空观测都等于 `v` 且 `v` 确实出现。 -/
theorem mergeCellTruth_agreed_iff {α : Type} [DecidableEq α]
    (obs : List (Option α)) (v : α) :
    mergeCellTruth obs = .agreed v ↔
      some v ∈ obs ∧ ∀ o ∈ obs, o = none ∨ o = some v := by
  by_cases hnil : observedValues obs = []
  · have hout : mergeCellTruth obs = .undetermined := by
      simp [mergeCellTruth, hnil]
    rw [hout]
    constructor
    · intro h; cases h
    · rintro ⟨hmem, _⟩
      have hmemv : v ∈ observedValues obs := (observedValues_mem_iff obs v).mpr hmem
      rw [hnil] at hmemv
      simp at hmemv
  · cases hv : observedValues obs with
    | nil => exact (hnil hv).elim
    | cons w rest =>
        have hout : mergeCellTruth obs =
            if rest.all (fun x => decide (x = w)) then
              CellDecision.agreed w else CellDecision.conflicted := by
          simp [mergeCellTruth, hv]
        rw [hout]
        by_cases hall : rest.all (fun x => decide (x = w)) = true
        · rw [if_pos hall]
          have hrestall : ∀ x ∈ rest, x = w := by
            simpa [List.all_eq_true] using hall
          have hvals : ∀ x ∈ observedValues obs, x = w := by
            intro x hx
            rw [hv] at hx
            cases hx with
            | head => rfl
            | tail _ hx => exact hrestall x hx
          constructor
          · intro heq
            have hwv : w = v := by
              injection heq with hwv
            have hmemw : some w ∈ obs :=
              (observedValues_mem_iff obs w).mp (by simp [hv])
            refine ⟨?_, ?_⟩
            · simpa [hwv] using hmemw
            · intro o ho
              cases o with
              | none => exact Or.inl rfl
              | some x =>
                  have hxobs : x ∈ observedValues obs :=
                    (observedValues_mem_iff obs x).mpr ho
                  have hxw : x = w := hvals x hxobs
                  exact Or.inr (congrArg some (hxw.trans hwv))
          · rintro ⟨_hmem, hallv⟩
            have hmemw : some w ∈ obs :=
              (observedValues_mem_iff obs w).mp (by simp [hv])
            have hwv : w = v := by
              rcases hallv (some w) hmemw with hnone | hsome
              · cases hnone
              · exact Option.some.inj hsome
            exact congrArg CellDecision.agreed hwv
        · rw [if_neg hall]
          constructor
          · intro h; cases h
          · rintro ⟨_hmem, hallv⟩
            have hmemw : some w ∈ obs :=
              (observedValues_mem_iff obs w).mp (by simp [hv])
            have hwv : w = v := by
              rcases hallv (some w) hmemw with hnone | hsome
              · cases hnone
              · exact Option.some.inj hsome
            refine (hall ?_).elim
            rw [List.all_eq_true]
            intro x hx
            have hxobs : x ∈ observedValues obs := by
              rw [hv]
              simp [hx]
            have hxmem : some x ∈ obs := (observedValues_mem_iff obs x).mp hxobs
            have hxw : x = w := by
              rcases hallv (some x) hxmem with hnone | hsome
              · cases hnone
              · exact (Option.some.inj hsome).trans hwv.symm
            simp [hxw]

/-- 真序：出现两个不同非空值即冲突。 -/
theorem mergeCellTruth_conflicted_iff {α : Type} [DecidableEq α]
    (obs : List (Option α)) :
    mergeCellTruth obs = .conflicted ↔
      ∃ a b, a ≠ b ∧ some a ∈ obs ∧ some b ∈ obs := by
  by_cases hnil : observedValues obs = []
  · have hout : mergeCellTruth obs = .undetermined := by
      simp [mergeCellTruth, hnil]
    rw [hout]
    constructor
    · intro h; cases h
    · rintro ⟨a, _b, _hne, ha, _hb⟩
      have haobs : a ∈ observedValues obs := (observedValues_mem_iff obs a).mpr ha
      rw [hnil] at haobs
      simp at haobs
  · cases hv : observedValues obs with
    | nil => exact (hnil hv).elim
    | cons w rest =>
        have hout : mergeCellTruth obs =
            if rest.all (fun x => decide (x = w)) then
              CellDecision.agreed w else CellDecision.conflicted := by
          simp [mergeCellTruth, hv]
        rw [hout]
        by_cases hall : rest.all (fun x => decide (x = w)) = true
        · rw [if_pos hall]
          have hrestall : ∀ x ∈ rest, x = w := by
            simpa [List.all_eq_true] using hall
          constructor
          · intro h; cases h
          · rintro ⟨a, b, hne, ha, hb⟩
            have ha' : a = w := by
              have hmem : a ∈ observedValues obs := (observedValues_mem_iff obs a).mpr ha
              rw [hv] at hmem
              cases hmem with
              | head => rfl
              | tail _ hx => exact hrestall a hx
            have hb' : b = w := by
              have hmem : b ∈ observedValues obs := (observedValues_mem_iff obs b).mpr hb
              rw [hv] at hmem
              cases hmem with
              | head => rfl
              | tail _ hx => exact hrestall b hx
            exact (hne (ha'.trans hb'.symm)).elim
        · have hfalse : rest.all (fun x => decide (x = w)) = false := by
            cases hb : rest.all (fun x => decide (x = w)) <;> simp_all
          rw [if_neg hall]
          rw [List.all_eq_false] at hfalse
          rcases hfalse with ⟨x, hx, hxw⟩
          have hxw' : x ≠ w := by
            intro h
            exact hxw (by simp [h])
          constructor
          · intro _
            refine ⟨w, x, fun h => hxw' h.symm, ?_, ?_⟩
            · exact (observedValues_mem_iff obs w).mp (by simp [hv])
            · exact (observedValues_mem_iff obs x).mp (by simp [hv, hx])
          · intro _
            rfl

/-! ### 知识序单元格决策 -/

private def allSomeValue {α : Type} [DecidableEq α] (v : α) :
    List (Option α) → Bool
  | [] => true
  | none :: _ => false
  | some w :: rest => decide (w = v) && allSomeValue v rest

/-- 知识序合并一个单元格：全部来源都非空且一致才保留，否则未定。与
`trit_clean::merge_cell(..., MergeStrategy::Knowledge)` 同口径。 -/
def mergeCellKnowledge {α : Type} [DecidableEq α] : List (Option α) → CellDecision α
  | [] => .undetermined
  | none :: _ => .undetermined
  | some v :: rest =>
      if allSomeValue v rest then .agreed v else .undetermined

private theorem allSomeValue_eq_true_iff {α : Type} [DecidableEq α]
    (v : α) (rest : List (Option α)) :
    allSomeValue v rest = true ↔ ∀ o ∈ rest, o = some v := by
  induction rest with
  | nil => simp [allSomeValue]
  | cons o rest ih =>
      cases o with
      | none => simp [allSomeValue]
      | some w =>
          by_cases hw : w = v <;> simp [allSomeValue, ih, hw]

/-- 知识序：只有非空观测全部为同一个 `v` 才得到 `Agreed v`。 -/
theorem mergeCellKnowledge_agreed_iff {α : Type} [DecidableEq α]
    (obs : List (Option α)) (v : α) :
    mergeCellKnowledge obs = .agreed v ↔
      some v ∈ obs ∧ ∀ o ∈ obs, o = some v := by
  cases obs with
  | nil => simp [mergeCellKnowledge]
  | cons o rest =>
      cases o with
      | none => simp [mergeCellKnowledge]
      | some w =>
          by_cases h : allSomeValue w rest = true
          · have hall : ∀ o ∈ rest, o = some w := (allSomeValue_eq_true_iff w rest).mp h
            have hout : mergeCellKnowledge (some w :: rest) = .agreed w := by
              simp [mergeCellKnowledge, h]
            rw [hout]
            constructor
            · intro heq
              have hwv : w = v := by
                injection heq with hwv
              refine ⟨?_, ?_⟩
              · simp [hwv]
              · intro x hx
                rcases List.mem_cons.mp hx with rfl | hx
                · simp [hwv]
                · rw [hall x hx, hwv]
            · rintro ⟨_hmem, hallv⟩
              have hwv : w = v := Option.some.inj (hallv (some w) (by simp))
              exact congrArg CellDecision.agreed hwv
          · have hfalse : allSomeValue w rest = false := by
              cases hb : allSomeValue w rest <;> simp_all
            have hout : mergeCellKnowledge (some w :: rest) = .undetermined := by
              simp [mergeCellKnowledge, hfalse]
            rw [hout]
            constructor
            · intro hbad
              cases hbad
            · rintro ⟨_hmem, hallv⟩
              have hwv : w = v := Option.some.inj (hallv (some w) (by simp))
              have hallw : ∀ o ∈ rest, o = some w := by
                intro o ho
                have ho' : o = some v := hallv o (by simp [ho])
                simpa [hwv] using ho'
              exact (h ((allSomeValue_eq_true_iff w rest).mpr hallw)).elim

/-- 知识序不会产生 `Conflicted`：冲突退化为未定 `N`。 -/
theorem mergeCellKnowledge_not_conflicted {α : Type} [DecidableEq α]
    (obs : List (Option α)) :
    mergeCellKnowledge obs ≠ .conflicted := by
  unfold mergeCellKnowledge
  cases obs with
  | nil => simp
  | cons o rest =>
      cases o with
      | none => simp
      | some v =>
          by_cases h : allSomeValue v rest = true <;> simp [h]

/-- 按策略分派到单元格决策。 -/
def mergeCellDecision {α : Type} [DecidableEq α] (strategy : MergeStrategy)
    (obs : List (Option α)) : CellDecision α :=
  match strategy with
  | .truth => mergeCellTruth obs
  | .knowledge => mergeCellKnowledge obs

/-- 反证锚点：同样两个来源在真序下保留 `T`，知识序下冲突退化为 `N`。 -/
theorem proofTriple_BelnapMerge_negative :
    mergeTruth [B4.T, B4.F] ≠ mergeKnowledge [B4.T, B4.F] := by
  decide

end BelnapMerge

-- @proof-triple positive: mergeTruth_perm
-- @proof-triple negative: proofTriple_BelnapMerge_negative
-- @proof-triple hardened: mergeCellTruth_agreed_iff