/-
trit-formal / WSPGaugeRuleCandidateCheck.lean

`WSPGaugeRuleCheck.SafeChecked` 已把 Rust `GaugeRule::check` 的行列边界补进
`Safe`，但此前只证了“加强版仍推出 `Safe`”，没有证候选规则序列本身满足加强版。
本文件补这一段：

- `bubbleToFront_swaps_succ_lt` / `permSwapsAux_swaps_succ_lt`：冒泡与置换
  换位序列的每个下标严格小于“上界减一”，即 `i + 1 < rows`；
- `candidateSwaps_succ_lt`：`candidateSwaps rows index` 的每个换位下标都满足
  `i + 1 < rows`；
- `RulesCheckedL`：逐条 `SafeChecked` 的规则列表谓词，层表随规则推进；
- `swapRules_checkedL` / `negRules_checkedL`：在 `StackShaped`、
  `L1.cols = l.rows` 与下标边界下，整段换位 / 取反序列逐条通过
  `SafeChecked`；
- `candidateRules_checkedL`：完整候选规则序列 `candidateRules` 逐条通过
  `SafeChecked`；
- `rulesCheckedL_safeL` / `candidateRules_checked_forward_eq`：加强版逐条通过
  仍是 `RulesSafeL`，因此整网前向逐位不变。

边界：`SafeChecked` 与 Rust `check` 的 f32 有限性、`bias_f32`、`Patch` 事务
执行仍未建模；残差层守卫不在本文件的普通 `SafeChecked` 里，而由
`WSPGaugeRuleCheck.SafeCheckedPlain` 的掩码 `PlainRule` 表达。本文件只覆盖
`candidateRules` 产生的结构规则（`swapAdjacentRow` / `negateRow`），不覆盖
`setScale`。所有定理无 `Classical.choice`。
-/

import TritFormal.WSPGaugeRuleAlg
import TritFormal.WSPGaugeRuleCheck
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeRowNet

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeRuleCandidateCheck

open GaugeDsl
open GaugeRuleSafe
open GaugeRuleCheck
open GaugeRuleNet
open GaugeRuleAlg
open GaugeCandidate

/-! ## 1. 换位下标的上界减一 -/

/-- 冒泡返回的换位下标 `i` 都满足 `i + 1 < order.length`（`wanted` 在表中时）。 -/
theorem bubbleToFront_swaps_succ_lt (wanted : Nat) :
    ∀ {order rest : List Nat} {swaps : List Nat},
      bubbleToFront wanted order = (rest, swaps) →
      wanted ∈ order →
      ∀ i ∈ swaps, i + 1 < order.length := by
  intro order
  induction order with
  | nil =>
      intro rest swaps hpair hmem
      cases hmem
  | cons x xs ih =>
      intro rest swaps hpair hmem
      by_cases hx : x = wanted
      · subst x
        unfold bubbleToFront at hpair
        rw [ite_eq_left rfl] at hpair
        cases hpair
        intro i hi
        cases hi
      · have hw : wanted ∈ xs := by
          rw [List.mem_cons] at hmem
          rcases hmem with h | h
          · exact absurd h.symm hx
          · exact h
        obtain ⟨rest0, swaps0, hb⟩ : ∃ r s, bubbleToFront wanted xs = (r, s) := ⟨_, _, rfl⟩
        unfold bubbleToFront at hpair
        rw [ite_eq_right hx] at hpair
        rw [hb] at hpair
        cases hpair
        intro i hi
        simp only [List.mem_append, List.mem_map, List.mem_singleton] at hi
        rcases hi with ⟨j, hj, hji⟩ | rfl
        · have hjlt : j + 1 < xs.length := ih hb hw j hj
          simp only [List.length_cons]
          omega
        · have hpos : 0 < xs.length := List.length_pos_iff.mpr (List.ne_nil_of_mem hw)
          simp only [List.length_cons]
          omega

/-- 置换规则序列的每个下标 `i` 都满足 `i + 1 < order.length`。 -/
theorem permSwapsAux_swaps_succ_lt (perm order : List Nat) (h : perm.Perm order) :
    ∀ i ∈ permSwapsAux perm order, i + 1 < order.length := by
  induction perm generalizing order with
  | nil =>
      intro i hi
      simp [permSwapsAux] at hi
  | cons w rest ih =>
      have hw : w ∈ order := h.mem_iff.mp (by simp)
      obtain ⟨rest0, swaps0, hb⟩ : ∃ r s, bubbleToFront w order = (r, s) := ⟨_, _, rfl⟩
      obtain ⟨_happly, hperm⟩ := bubbleToFront_spec w hb hw
      have hrest : rest.Perm rest0 := List.Perm.cons_inv (h.trans hperm)
      have hlen : order.length = rest0.length + 1 := by
        have := hperm.length_eq
        simp at this
        omega
      intro i hi
      unfold permSwapsAux at hi
      rw [hb] at hi
      rw [List.mem_append, List.mem_map] at hi
      rcases hi with hi | ⟨j, hj, hji⟩
      · have := bubbleToFront_swaps_succ_lt w hb hw i hi
        omega
      · have hjlt : j + 1 < rest0.length := ih rest0 hrest j hj
        omega

/-- `candidateSwaps` 的每个换位下标都满足 `i + 1 < rows`。 -/
theorem candidateSwaps_succ_lt (n index : Nat) (h : index < fact n * 2 ^ n) :
    ∀ i ∈ candidateSwaps n index, i + 1 < n := by
  intro i hi
  have := permSwapsAux_swaps_succ_lt _ _ (candidatePerm_perm h) i hi
  simpa [candidateSwaps] using this

/-! ## 2. 逐条 `SafeChecked` 的规则列表 -/

/-- 规则列表逐条通过 `SafeChecked`，层表随规则推进。 -/
def RulesCheckedL : List GaugeRule → List Layer → List Trit → Prop
  | [], _, _ => True
  | r :: rs, ls, x => SafeChecked r (⟨ls⟩ : Net) x ∧
      RulesCheckedL rs (ApplyRules [r] ls) x

/-- 单条候选换位规则通过 `SafeChecked`。 -/
theorem swapRule_checked (pre post : List Layer) (l L1 : Layer) (i : Nat)
    (x : List Trit)
    (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hcols : L1.cols = l.rows)
    (hi : i + 1 < l.rows) :
    SafeChecked (GaugeRule.swapAdjacentRow pre.length i)
      (⟨pre ++ l :: L1 :: post⟩ : Net) x := by
  have hshape : Shape l L1 := stackShaped_shape pre hstack
  refine ⟨pre, post, l, L1, rfl, rfl, hshape, hi, ?_⟩
  omega

/-- 单条候选取反规则通过 `SafeChecked`。 -/
theorem negateRule_checked (pre post : List Layer) (l L1 : Layer) (i : Nat)
    (x : List Trit)
    (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hcols : L1.cols = l.rows)
    (hi : i < l.rows) :
    SafeChecked (GaugeRule.negateRow pre.length i)
      (⟨pre ++ l :: L1 :: post⟩ : Net) x := by
  have hshape : Shape l L1 := stackShaped_shape pre hstack
  refine ⟨pre, post, l, L1, rfl, rfl, hshape, hi, ?_⟩
  omega

/-- 整段换位序列逐条通过 `SafeChecked`。 -/
theorem swapRules_checkedL (pre post : List Layer) (l L1 : Layer) (idxs : List Nat)
    (x : List Trit)
    (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hcols : L1.cols = l.rows)
    (hidx : ∀ i ∈ idxs, i + 1 < l.rows) :
    RulesCheckedL (idxs.map (fun i => GaugeRule.swapAdjacentRow pre.length i))
      (pre ++ l :: L1 :: post) x := by
  induction idxs generalizing l L1 post with
  | nil => trivial
  | cons i is ih =>
      rw [List.map_cons]
      unfold RulesCheckedL
      constructor
      · exact swapRule_checked pre post l L1 i x hstack hcols (hidx i (by simp))
      · have hnet : ApplyRules [GaugeRule.swapAdjacentRow pre.length i]
            (pre ++ l :: L1 :: post) =
            pre ++ l.swapRowsAtAdj i :: L1.swapColsAtAdj i :: post := by
          simp [ApplyRules, GaugeRule.apply, swapAdjacentRowAt_prefix]
        rw [hnet]
        exact ih (post := post) (L1 := L1.swapColsAtAdj i) (l := l.swapRowsAtAdj i)
          (stackShaped_swapPair pre post l L1 i hstack)
          (by simpa [Layer.swapRowsAtAdj, Layer.swapColsAtAdj] using hcols)
          (fun j hj => hidx j (List.mem_cons_of_mem i hj))

/-- 整段取反序列逐条通过 `SafeChecked`。 -/
theorem negRules_checkedL (pre post : List Layer) (l L1 : Layer) (idxs : List Nat)
    (x : List Trit)
    (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hcols : L1.cols = l.rows)
    (hidx : ∀ i ∈ idxs, i < l.rows) :
    RulesCheckedL (idxs.map (fun i => GaugeRule.negateRow pre.length i))
      (pre ++ l :: L1 :: post) x := by
  induction idxs generalizing l L1 post with
  | nil => trivial
  | cons i is ih =>
      rw [List.map_cons]
      unfold RulesCheckedL
      constructor
      · exact negateRule_checked pre post l L1 i x hstack hcols (hidx i (by simp))
      · have hnet : ApplyRules [GaugeRule.negateRow pre.length i]
            (pre ++ l :: L1 :: post) =
            pre ++ l.negateRowAt i :: L1.negateColAt i :: post := by
          simp [ApplyRules, GaugeRule.apply, negateRowAt_prefix]
        rw [hnet]
        exact ih (post := post) (L1 := L1.negateColAt i) (l := l.negateRowAt i)
          (stackShaped_negatePair pre post l L1 i hstack)
          (by simpa [Layer.negateRowAt, Layer.negateColAt] using hcols)
          (fun j hj => hidx j (List.mem_cons_of_mem i hj))

/-- 换位折叠后，后层的 `cols` 仍等于目标层的 `rows`。 -/
theorem fold_swap_cols (pre post : List Layer) (l L1 : Layer) (idxs : List Nat)
    (hcols : L1.cols = l.rows) :
    ∃ L1' post',
      idxs.foldl (fun ls i => swapAdjacentRowAt pre.length i ls)
        (pre ++ l :: L1 :: post) = pre ++ l.applySwaps idxs :: L1' :: post' ∧
      L1'.cols = (l.applySwaps idxs).rows := by
  induction idxs generalizing l L1 post with
  | nil => exact ⟨L1, post, rfl, hcols⟩
  | cons i is ih =>
      rw [List.foldl_cons, swapAdjacentRowAt_prefix]
      exact ih (l := l.swapRowsAtAdj i) (L1 := L1.swapColsAtAdj i) (post := post)
        (by simpa [Layer.swapRowsAtAdj, Layer.swapColsAtAdj] using hcols)

/-- 两段逐条 `SafeChecked` 的规则序列可以拼接。 -/
theorem rulesCheckedL_append_intro (a b : List GaugeRule) :
    ∀ (ls : List Layer) (x : List Trit),
      RulesCheckedL a ls x →
      RulesCheckedL b (ApplyRules a ls) x →
      RulesCheckedL (a ++ b) ls x := by
  induction a with
  | nil =>
      intro ls x _ hb
      simpa [RulesCheckedL, ApplyRules] using hb
  | cons r rs ih =>
      intro ls x ha hb
      rcases ha with ⟨hr, hrs⟩
      refine ⟨hr, ?_⟩
      exact ih (ApplyRules [r] ls) x hrs
        (by simpa [RulesCheckedL, ApplyRules, List.foldl_cons] using hb)

/-- 完整候选规则序列在 `StackShaped`、列数对齐与候选编号有界下逐条
    通过 `SafeChecked`。 -/
theorem candidateRules_checkedL (pre post : List Layer) (l L1 : Layer)
    (index : Nat) (x : List Trit)
    (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hcols : L1.cols = l.rows)
    (hindex : index < fact l.rows * 2 ^ l.rows) :
    RulesCheckedL (candidateRules pre.length l.rows index)
      (pre ++ l :: L1 :: post) x := by
  have hswap : RulesCheckedL
      ((candidateSwaps l.rows index).map (fun i => GaugeRule.swapAdjacentRow pre.length i))
      (pre ++ l :: L1 :: post) x :=
    swapRules_checkedL pre post l L1 (candidateSwaps l.rows index) x hstack hcols
      (fun i hi => candidateSwaps_succ_lt l.rows index hindex i hi)
  have hneg : RulesCheckedL
      ((candidateNegs l.rows index).map (fun i => GaugeRule.negateRow pre.length i))
      (ApplyRules
        ((candidateSwaps l.rows index).map (fun i => GaugeRule.swapAdjacentRow pre.length i))
        (pre ++ l :: L1 :: post)) x := by
    obtain ⟨L1s, posts, hfold, hcolsFold⟩ :=
      fold_swap_cols pre post l L1 (candidateSwaps l.rows index) hcols
    have hstack' : StackShaped
        (ApplyRules
          ((candidateSwaps l.rows index).map (fun i => GaugeRule.swapAdjacentRow pre.length i))
          (pre ++ l :: L1 :: post)) := by
      have := swapRules_stackShaped pre post l L1 (candidateSwaps l.rows index) hstack
      simpa [ApplyRules, foldl_swapRules_layers, hfold] using this
    have hnegState : RulesCheckedL
        ((candidateNegs l.rows index).map (fun i => GaugeRule.negateRow pre.length i))
        (pre ++ l.applySwaps (candidateSwaps l.rows index) :: L1s :: posts) x :=
      negRules_checkedL pre posts (l.applySwaps (candidateSwaps l.rows index)) L1s
        (candidateNegs l.rows index) x
        (by simpa [ApplyRules, foldl_swapRules_layers, hfold] using hstack')
        hcolsFold
        (fun i hi => by simpa using candidateNegs_lt l.rows index i hi)
    simpa [ApplyRules, foldl_swapRules_layers, hfold] using hnegState
  simpa [candidateRules] using
    rulesCheckedL_append_intro
      ((candidateSwaps l.rows index).map (fun i => GaugeRule.swapAdjacentRow pre.length i))
      ((candidateNegs l.rows index).map (fun i => GaugeRule.negateRow pre.length i))
      (pre ++ l :: L1 :: post) x hswap hneg

/-- 逐条 `SafeChecked` 仍是 `RulesSafeL`。 -/
theorem rulesCheckedL_safeL (rules : List GaugeRule) :
    ∀ (ls : List Layer) (x : List Trit),
      RulesCheckedL rules ls x → RulesSafeL rules ls x := by
  induction rules with
  | nil => intro ls x _; trivial
  | cons r rs ih =>
      intro ls x h
      rcases h with ⟨hr, hrs⟩
      exact ⟨safeChecked_safe r (⟨ls⟩ : Net) x hr, ih (ApplyRules [r] ls) x hrs⟩

/-- 候选规则序列逐条通过 `SafeChecked`，因此执行后整网前向逐位不变。 -/
theorem candidateRules_checked_forward_eq (pre post : List Layer) (l L1 : Layer)
    (index : Nat) (x : List Trit)
    (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hcols : L1.cols = l.rows)
    (hindex : index < fact l.rows * 2 ^ l.rows) :
    ((candidateRules pre.length l.rows index).foldl
        (fun n r => r.apply n) (⟨pre ++ l :: L1 :: post⟩ : Net)).forward x =
      (⟨pre ++ l :: L1 :: post⟩ : Net).forward x := by
  have hchecked := candidateRules_checkedL pre post l L1 index x hstack hcols hindex
  exact rulesSafeL_forward_eq _ _ _ (rulesCheckedL_safeL _ _ _ hchecked)

end GaugeRuleCandidateCheck
end WSP
end TritFormal

-- @proof-triple positive: candidateRules_checked_forward_eq
-- @proof-triple negative: fold_swap_cols
-- @proof-triple hardened: rulesCheckedL_safeL
