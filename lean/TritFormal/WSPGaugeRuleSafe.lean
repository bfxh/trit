/-
trit-formal / WSPGaugeRuleSafe.lean

`WSPGaugeRuleNet` 已把候选编号算成一条真实的 `GaugeRule` 列表，并证明它把目标层
变成 `candidateLayer`。本文件补上这条列表的 **`Safe` 前提**：在目标层与下一层的
形状约束下，序列里每条换位 / 取反规则都满足 `GaugeRule.Safe`，于是整条候选规则
序列可以执行，并且整网前向输出逐位不变。

- `Shape l L1`：目标层 `l` 的 `w` / `b` 与 `rows` 等长，下一层 `L1` 的每个行
  长度都等于 `l.rows`；这是 `Safe` 所需的全部形状信息；
- `shape_swap` / `shape_negate`：`Shape` 在一条换位 / 取反规则后保持；
- `swapRule_safe` / `negateRule_safe`：单条规则在 `Shape` 与下标有界下 `Safe`；
- `RulesSafeL`：按层表折叠的规则列表安全谓词（`r.Safe` 后把层表推进到
  `(r.apply ⟨ls⟩).layers`）；
- `swapRules_safeL` / `negRules_safeL`：整段换位 / 取反序列整体安全；
- `fold_swap_shape`：换位折叠后目标层与下一层仍满足 `Shape`；
- `rulesSafeL_append_intro`：两段安全序列可拼接；
- `candidateRules_safeL`：完整候选规则序列 `candidateRules` 整体安全；
- `rulesSafeL_forward_eq` / `candidateRules_forward_eq`：安全序列执行后整网前向
  输出不变；
- `candidateRules_apply_target_and_forward_eq`：把目标层读数与前向不变合成一条
  结论（另需 `l.s` 与 `rows` 等长）。

边界：`Shape` 只覆盖 `Safe` 需要的行长条件，不覆盖 `scale` 的 f32 位模式、
`bias_f32`、`resid`；端到端 `canonicalize` refinement 仍未证。所有定理无
`Classical.choice`。
-/

import TritFormal.WSPGaugeRuleNet
import TritFormal.WSPGaugeDsl
import TritFormal.WSPCanonicalStateSearch
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeRowNet

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeRuleSafe

open GaugeDsl
open GaugeRuleNet
open GaugeRuleAlg
open GaugeSearch.StateSearch

/-! ## 1. 形状谓词与单条规则的安全 -/

/-- `Shape l L1`：目标层 `l` 的 `w` / `b` 与 `rows` 等长，下一层 `L1` 的每个行
    长度都等于 `l.rows`。 -/
def Shape (l L1 : Layer) : Prop :=
  l.w.length = l.rows ∧ l.b.length = l.rows ∧
    (∀ r ∈ L1.w, r.length = l.rows)

/-- `l.act x` 的长度等于 `l.rows`（当 `w` / `b` 与 `rows` 等长时）。 -/
theorem act_length_eq (l : Layer) (x : List Trit)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows) :
    (l.act x).length = l.rows := by
  simp [Layer.act, List.length_zipWith, hw, hb]

/-- `Shape` 在一条换位规则后保持。 -/
theorem shape_swap (l L1 : Layer) (i : Nat) (h : Shape l L1) :
    Shape (l.swapRowsAtAdj i) (L1.swapColsAtAdj i) := by
  rcases h with ⟨hw, hb, hrows⟩
  refine ⟨?_, ?_, ?_⟩
  · simp [Layer.swapRowsAtAdj, CanonicalKey.swapTwoAt_length, hw]
  · simp [Layer.swapRowsAtAdj, CanonicalKey.swapTwoAt_length, hb]
  · intro r hr
    simp only [Layer.swapColsAtAdj, List.mem_map] at hr
    rcases hr with ⟨r0, hr0, rfl⟩
    rw [CanonicalKey.swapTwoAt_length, hrows r0 hr0]
    simp [Layer.swapRowsAtAdj]

/-- `Shape` 在一条取反规则后保持。 -/
theorem shape_negate (l L1 : Layer) (i : Nat) (h : Shape l L1) :
    Shape (l.negateRowAt i) (L1.negateColAt i) := by
  rcases h with ⟨hw, hb, hrows⟩
  refine ⟨?_, ?_, ?_⟩
  · simp [Layer.negateRowAt, hw]
  · simp [Layer.negateRowAt, hb]
  · intro r hr
    simp only [Layer.negateColAt, List.mem_map] at hr
    rcases hr with ⟨r0, hr0, rfl⟩
    rw [List.length_set, hrows r0 hr0]
    simp [Layer.negateRowAt]

/-- 单条全行换位规则在 `Shape` 下安全（不需要行下标）。 -/
theorem swapAdjacent_safe (pre post : List Layer) (l L1 : Layer)
    (x : List Trit) (hshape : Shape l L1) :
    (GaugeRule.swapAdjacent pre.length).Safe ⟨pre ++ l :: L1 :: post⟩ x := by
  rcases hshape with ⟨hw, hb, hrows⟩
  refine ⟨pre, post, l, L1, rfl, rfl, ?_, ?_⟩
  · rw [hw, hb]
  · intro r hr
    rw [hrows r hr, act_length_eq l (forwardLayers pre x) hw hb]

/-- 单条 `swapAdjacentRow` 规则在 `Shape` 与 `i < l.rows` 下安全。 -/
theorem swapRule_safe (pre post : List Layer) (l L1 : Layer) (i : Nat) (x : List Trit)
    (hshape : Shape l L1) (hi : i < l.rows) :
    (GaugeRule.swapAdjacentRow pre.length i).Safe ⟨pre ++ l :: L1 :: post⟩ x := by
  rcases hshape with ⟨hw, hb, hrows⟩
  refine ⟨pre, post, l, L1, rfl, rfl, ?_, ?_, ?_, ?_⟩
  · rw [hw, hb]
  · rw [hw]; exact hi
  · intro r hr
    rw [hrows r hr, act_length_eq l (forwardLayers pre x) hw hb]
  · rw [act_length_eq l (forwardLayers pre x) hw hb]; exact hi

/-- 单条 `negateRow` 规则在 `Shape` 与 `i < l.rows` 下安全。 -/
theorem negateRule_safe (pre post : List Layer) (l L1 : Layer) (i : Nat) (x : List Trit)
    (hshape : Shape l L1) (hi : i < l.rows) :
    (GaugeRule.negateRow pre.length i).Safe ⟨pre ++ l :: L1 :: post⟩ x := by
  rcases hshape with ⟨hw, hb, hrows⟩
  refine ⟨pre, post, l, L1, rfl, rfl, ?_, ?_, ?_, ?_⟩
  · rw [hw, hb]
  · rw [hw]; exact hi
  · intro r hr
    rw [hrows r hr, act_length_eq l (forwardLayers pre x) hw hb]
  · rw [act_length_eq l (forwardLayers pre x) hw hb]; exact hi

/-! ## 2. 规则列表安全与两段序列 -/

/-- 规则列表作用在层表上的结果。 -/
def ApplyRules (rules : List GaugeRule) (ls : List Layer) : List Layer :=
  (rules.foldl (fun n r => GaugeRule.apply r n) (⟨ls⟩ : Net)).layers

/-- 规则列表的安全谓词：逐条 `Safe`，层表随规则推进。 -/
def RulesSafeL : List GaugeRule → List Layer → List Trit → Prop
  | [], _, _ => True
  | r :: rs, ls, x => r.Safe (⟨ls⟩ : Net) x ∧ RulesSafeL rs (ApplyRules [r] ls) x

/-- 整段换位序列在 `Shape` 与下标有界下整体安全。 -/
theorem swapRules_safeL (pre post : List Layer) (l L1 : Layer) (idxs : List Nat) (x : List Trit)
    (hshape : Shape l L1) (hidx : ∀ i ∈ idxs, i < l.rows) :
    RulesSafeL (idxs.map (fun i => GaugeRule.swapAdjacentRow pre.length i))
      (pre ++ l :: L1 :: post) x := by
  induction idxs generalizing l L1 post with
  | nil => trivial
  | cons i is ih =>
      rw [List.map_cons]
      unfold RulesSafeL
      constructor
      · exact swapRule_safe pre post l L1 i x hshape (hidx i (by simp))
      · have hnet : ApplyRules [GaugeRule.swapAdjacentRow pre.length i]
            (pre ++ l :: L1 :: post) =
            pre ++ l.swapRowsAtAdj i :: L1.swapColsAtAdj i :: post := by
          simp [ApplyRules, GaugeRule.apply, swapAdjacentRowAt_prefix]
        rw [hnet]
        exact ih (post := post) (L1 := L1.swapColsAtAdj i) (l := l.swapRowsAtAdj i)
          (shape_swap l L1 i hshape)
          (fun j hj => by
            simpa [Layer.swapRowsAtAdj] using hidx j (List.mem_cons_of_mem i hj))

/-- 整段取反序列在 `Shape` 与下标有界下整体安全。 -/
theorem negRules_safeL (pre post : List Layer) (l L1 : Layer) (idxs : List Nat) (x : List Trit)
    (hshape : Shape l L1) (hidx : ∀ i ∈ idxs, i < l.rows) :
    RulesSafeL (idxs.map (fun i => GaugeRule.negateRow pre.length i))
      (pre ++ l :: L1 :: post) x := by
  induction idxs generalizing l L1 post with
  | nil => trivial
  | cons i is ih =>
      rw [List.map_cons]
      unfold RulesSafeL
      constructor
      · exact negateRule_safe pre post l L1 i x hshape (hidx i (by simp))
      · have hnet : ApplyRules [GaugeRule.negateRow pre.length i]
            (pre ++ l :: L1 :: post) =
            pre ++ l.negateRowAt i :: L1.negateColAt i :: post := by
          simp [ApplyRules, GaugeRule.apply, negateRowAt_prefix]
        rw [hnet]
        exact ih (post := post) (L1 := L1.negateColAt i) (l := l.negateRowAt i)
          (shape_negate l L1 i hshape)
          (fun j hj => by
            simpa [Layer.negateRowAt] using hidx j (List.mem_cons_of_mem i hj))

/-- 换位折叠后目标层与下一层仍满足 `Shape`。 -/
theorem fold_swap_shape (pre post : List Layer) (l L1 : Layer) (idxs : List Nat)
    (hshape : Shape l L1) :
    ∃ L1' post',
      idxs.foldl (fun ls i => swapAdjacentRowAt pre.length i ls)
        (pre ++ l :: L1 :: post) = pre ++ l.applySwaps idxs :: L1' :: post' ∧
      Shape (l.applySwaps idxs) L1' := by
  induction idxs generalizing l L1 post with
  | nil => exact ⟨L1, post, rfl, hshape⟩
  | cons i is ih =>
      rw [List.foldl_cons, swapAdjacentRowAt_prefix]
      obtain ⟨L1', post', hfold, hshape'⟩ := ih (post := post)
        (L1 := L1.swapColsAtAdj i) (l := l.swapRowsAtAdj i) (shape_swap l L1 i hshape)
      refine ⟨L1', post', ?_, ?_⟩
      · rw [hfold, ← Layer.applySwaps_cons]
      · simpa [Layer.applySwaps_cons] using hshape'

/-- 两段安全序列可以拼接。 -/
theorem rulesSafeL_append_intro (a b : List GaugeRule) :
    ∀ (ls : List Layer) (x : List Trit),
      RulesSafeL a ls x →
      RulesSafeL b (ApplyRules a ls) x →
      RulesSafeL (a ++ b) ls x := by
  induction a with
  | nil =>
      intro ls x _ hb
      simpa [RulesSafeL, ApplyRules] using hb
  | cons r rs ih =>
      intro ls x ha hb
      rcases ha with ⟨hr, hrs⟩
      refine ⟨hr, ?_⟩
      exact ih (ApplyRules [r] ls) x hrs
        (by simpa [RulesSafeL, ApplyRules, List.foldl_cons] using hb)

/-! ## 3. 候选规则序列整体安全与前向不变 -/

/-- 完整候选规则序列 `candidateRules` 在 `Shape` 与候选编号有界下整体安全。 -/
theorem candidateRules_safeL (pre post : List Layer) (l L1 : Layer)
    (index : Nat) (x : List Trit)
    (hindex : index < fact l.rows * 2 ^ l.rows)
    (hshape : Shape l L1) :
    RulesSafeL (candidateRules pre.length l.rows index) (pre ++ l :: L1 :: post) x := by
  obtain ⟨L1s, posts, hfold, hshape'⟩ :=
    fold_swap_shape pre post l L1 (candidateSwaps l.rows index) hshape
  have hswap : RulesSafeL
      ((candidateSwaps l.rows index).map (fun i => GaugeRule.swapAdjacentRow pre.length i))
      (pre ++ l :: L1 :: post) x :=
    swapRules_safeL pre post l L1 (candidateSwaps l.rows index) x hshape
      (fun i hi => candidateSwaps_lt l.rows index hindex i hi)
  have hswapApply : ApplyRules
      ((candidateSwaps l.rows index).map (fun i => GaugeRule.swapAdjacentRow pre.length i))
      (pre ++ l :: L1 :: post) =
      pre ++ l.applySwaps (candidateSwaps l.rows index) :: L1s :: posts := by
    simp [ApplyRules, foldl_swapRules_layers, hfold]
  have hneg : RulesSafeL
      ((candidateNegs l.rows index).map (fun i => GaugeRule.negateRow pre.length i))
      (ApplyRules
        ((candidateSwaps l.rows index).map (fun i => GaugeRule.swapAdjacentRow pre.length i))
        (pre ++ l :: L1 :: post)) x := by
    rw [hswapApply]
    exact negRules_safeL pre posts (l.applySwaps (candidateSwaps l.rows index)) L1s
      (candidateNegs l.rows index) x hshape'
      (fun i hi => by simpa using candidateNegs_lt l.rows index i hi)
  simpa [candidateRules] using
    rulesSafeL_append_intro
      ((candidateSwaps l.rows index).map (fun i => GaugeRule.swapAdjacentRow pre.length i))
      ((candidateNegs l.rows index).map (fun i => GaugeRule.negateRow pre.length i))
      (pre ++ l :: L1 :: post) x hswap hneg

/-- 安全规则序列执行后，整网前向输出逐位不变。 -/
theorem rulesSafeL_forward_eq (rules : List GaugeRule) :
    ∀ (net : Net) (x : List Trit),
      RulesSafeL rules net.layers x →
      (rules.foldl (fun n r => r.apply n) net).forward x = net.forward x := by
  induction rules with
  | nil => intro net x _; rfl
  | cons r rs ih =>
      intro net x h
      cases net with
      | mk ls =>
          rw [List.foldl_cons]
          rw [ih (r.apply ⟨ls⟩) x h.2]
          exact GaugeRule.forward_eq r ⟨ls⟩ x h.1

/-- 完整候选规则序列在 `Shape` 与候选编号有界下保持整网前向输出。 -/
theorem candidateRules_forward_eq (net : Net) (pre post : List Layer) (l L1 : Layer)
    (index : Nat) (x : List Trit)
    (hlayers : net.layers = pre ++ l :: L1 :: post)
    (hindex : index < fact l.rows * 2 ^ l.rows)
    (hshape : Shape l L1) :
    ((candidateRules pre.length l.rows index).foldl (fun n r => r.apply n) net).forward x =
      net.forward x := by
  apply rulesSafeL_forward_eq
  rw [hlayers]
  exact candidateRules_safeL pre post l L1 index x hindex hshape

/-- **候选规则序列的合成结论**：在 `Shape`、`s` 行长与候选编号有界下，执行完整
    `candidateRules` 后，目标层恰好是 `candidateLayer`，且整网前向输出逐位不变。 -/
theorem candidateRules_apply_target_and_forward_eq
    (net : Net) (pre post : List Layer) (l L1 : Layer)
    (index : Nat) (x : List Trit)
    (hindex : index < fact l.rows * 2 ^ l.rows)
    (hs : l.s.length = l.rows)
    (hlayers : net.layers = pre ++ l :: L1 :: post)
    (hshape : Shape l L1) :
    ((candidateRules pre.length l.rows index).foldl (fun n r => r.apply n) net).layers[pre.length]? =
        some (GaugeCandidate.candidateLayer l index) ∧
      ((candidateRules pre.length l.rows index).foldl (fun n r => r.apply n) net).forward x =
        net.forward x := by
  constructor
  · exact candidateRules_apply_target net pre post l L1 index hindex
      hshape.1 hshape.2.1 hs hlayers
  · exact candidateRules_forward_eq net pre post l L1 index x hlayers hindex hshape

/-! ## 4. normalize 规则表的安全：scale 块与结构块 -/

/-- 整栈的相邻层形状：每层自身形状良好，且每一对相邻层满足 `Shape`。
    这是递归 `normalizeRuleListRows` 安全证明需要的形状不变量。 -/
def StackShaped : List Layer → Prop
  | [] => True
  | [l] => LayerShaped l
  | l :: L1 :: rest => LayerShaped l ∧ Shape l L1 ∧ StackShaped (L1 :: rest)

/-- `StackShaped` 推出逐层形状。 -/
theorem stackShaped_stateShaped : ∀ (L : List Layer), StackShaped L → StateShaped L
  | [], _ => by intro l hl; cases hl
  | [l], h => by
      intro x hx
      simp only [List.mem_singleton] at hx
      subst x
      exact h
  | l :: L1 :: rest, h => by
      intro x hx
      rcases List.mem_cons.mp hx with rfl | hx
      · exact h.1
      · exact stackShaped_stateShaped (L1 :: rest) h.2.2 x hx

/-- 在任意前缀后，`StackShaped` 给出当前相邻两层 `Shape`。 -/
theorem stackShaped_shape (pre : List Layer) {l L1 : Layer} {post : List Layer}
    (h : StackShaped (pre ++ l :: L1 :: post)) : Shape l L1 := by
  induction pre with
  | nil => exact h.2.1
  | cons p ps ih =>
      cases ps with
      | nil => exact h.2.2.2.1
      | cons q qs => exact ih h.2.2

/-- 左层换行后仍满足 `Shape`：行数不变，行只是换位。 -/
theorem shape_swapRowsAtAdj_left {p l : Layer} (h : Shape p l) (i : Nat) :
    Shape p (l.swapRowsAtAdj i) := by
  rcases h with ⟨hw, hb, hrows⟩
  refine ⟨hw, hb, ?_⟩
  intro row hmem
  have hmem' : row ∈ swapTwoAt i l.w := by
    simpa [Layer.swapRowsAtAdj] using hmem
  exact hrows row ((swapTwoAt_perm i l.w).mem_iff.mp hmem')

/-- 左层整行取反后仍满足 `Shape`。 -/
theorem shape_negateRowAt_left {p l : Layer} (h : Shape p l) (i : Nat) :
    Shape p (l.negateRowAt i) := by
  rcases h with ⟨hw, hb, hrows⟩
  refine ⟨hw, hb, ?_⟩
  intro row hmem
  by_cases hi : i < l.w.length
  · have hmem' : row ∈ l.w ∨ row = List.map Trit.neg (l.w.getD i []) :=
      List.mem_or_eq_of_mem_set (by simpa [Layer.negateRowAt] using hmem)
    rcases hmem' with hmem' | rfl
    · exact hrows row hmem'
    · rw [List.length_map]
      have hget : (l.w.getD i []).length = p.rows := by
        rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
        exact hrows _ (List.getElem_mem hi)
      exact hget
  · have hset : l.w.set i (List.map Trit.neg (l.w.getD i [])) = l.w :=
      List.set_eq_of_length_le (by omega)
    have hmem_set : row ∈ l.w.set i (List.map Trit.neg (l.w.getD i [])) := by
      simpa [Layer.negateRowAt] using hmem
    rw [hset] at hmem_set
    exact hrows row hmem_set

/-- 右层列换位后仍满足 `Shape`：行长与行数都不变。 -/
theorem shape_swapColsAtAdj_right {L1 L2 : Layer} (h : Shape L1 L2) (i : Nat) :
    Shape (L1.swapColsAtAdj i) L2 := by
  rcases h with ⟨hw, hb, hrows⟩
  refine ⟨?_, ?_, ?_⟩
  · simpa [Layer.swapColsAtAdj, CanonicalKey.swapTwoAt_length] using hw
  · exact hb
  · intro r hr
    simpa [Layer.swapColsAtAdj] using hrows r hr

/-- 右层列取反后仍满足 `Shape`：行长与行数都不变。 -/
theorem shape_negateColAt_right {L1 L2 : Layer} (h : Shape L1 L2) (i : Nat) :
    Shape (L1.negateColAt i) L2 := by
  rcases h with ⟨hw, hb, hrows⟩
  refine ⟨?_, ?_, ?_⟩
  · simpa [Layer.negateColAt] using hw
  · exact hb
  · intro r hr
    simpa [Layer.negateColAt] using hrows r hr

/-- 当前对的后层做列换位，整栈仍 `StackShaped`。 -/
theorem stackShaped_swapCols_head (L1 : Layer) (post : List Layer) (i : Nat)
    (h : StackShaped (L1 :: post)) :
    StackShaped (L1.swapColsAtAdj i :: post) := by
  cases post with
  | nil => exact Layer.swapColsAtAdj_shaped L1 i h
  | cons L2 rest =>
      exact ⟨Layer.swapColsAtAdj_shaped L1 i h.1,
        shape_swapColsAtAdj_right h.2.1 i, h.2.2⟩

/-- 当前对的后层做列取反，整栈仍 `StackShaped`。 -/
theorem stackShaped_negateCols_head (L1 : Layer) (post : List Layer) (i : Nat)
    (h : StackShaped (L1 :: post)) :
    StackShaped (L1.negateColAt i :: post) := by
  cases post with
  | nil => exact Layer.negateColAt_shaped L1 i h
  | cons L2 rest =>
      exact ⟨Layer.negateColAt_shaped L1 i h.1,
        shape_negateColAt_right h.2.1 i, h.2.2⟩

/-- 当前对做行换位 + 列换位，整栈仍 `StackShaped`。 -/
theorem stackShaped_swapHead (l L1 : Layer) (post : List Layer) (i : Nat)
    (h : StackShaped (l :: L1 :: post)) :
    StackShaped (l.swapRowsAtAdj i :: L1.swapColsAtAdj i :: post) :=
  ⟨Layer.swapRowsAtAdj_shaped l i h.1, shape_swap l L1 i h.2.1,
    stackShaped_swapCols_head L1 post i h.2.2⟩

/-- 当前对做行取反 + 列取反，整栈仍 `StackShaped`。 -/
theorem stackShaped_negateHead (l L1 : Layer) (post : List Layer) (i : Nat)
    (h : StackShaped (l :: L1 :: post)) :
    StackShaped (l.negateRowAt i :: L1.negateColAt i :: post) :=
  ⟨Layer.negateRowAt_shaped l i h.1, shape_negate l L1 i h.2.1,
    stackShaped_negateCols_head L1 post i h.2.2⟩

/-- 在任意前缀处做一行换位，整栈仍 `StackShaped`。 -/
theorem stackShaped_swapPair (pre post : List Layer) (l L1 : Layer) (i : Nat)
    (h : StackShaped (pre ++ l :: L1 :: post)) :
    StackShaped (pre ++ l.swapRowsAtAdj i :: L1.swapColsAtAdj i :: post) := by
  induction pre with
  | nil => exact stackShaped_swapHead l L1 post i h
  | cons p ps ih =>
      cases ps with
      | nil =>
          exact ⟨h.1, shape_swapRowsAtAdj_left h.2.1 i,
            stackShaped_swapHead l L1 post i h.2.2⟩
      | cons q qs =>
          exact ⟨h.1, h.2.1, ih h.2.2⟩

/-- 在任意前缀处做一行取反，整栈仍 `StackShaped`。 -/
theorem stackShaped_negatePair (pre post : List Layer) (l L1 : Layer) (i : Nat)
    (h : StackShaped (pre ++ l :: L1 :: post)) :
    StackShaped (pre ++ l.negateRowAt i :: L1.negateColAt i :: post) := by
  induction pre with
  | nil => exact stackShaped_negateHead l L1 post i h
  | cons p ps ih =>
      cases ps with
      | nil =>
          exact ⟨h.1, shape_negateRowAt_left h.2.1 i,
            stackShaped_negateHead l L1 post i h.2.2⟩
      | cons q qs =>
          exact ⟨h.1, h.2.1, ih h.2.2⟩

/-- 一整段行换位保持 `StackShaped`。 -/
theorem swapRules_stackShaped (pre post : List Layer) (l L1 : Layer) (idxs : List Nat)
    (h : StackShaped (pre ++ l :: L1 :: post)) :
    StackShaped (idxs.foldl (fun ls i => swapAdjacentRowAt pre.length i ls)
      (pre ++ l :: L1 :: post)) := by
  induction idxs generalizing l L1 post with
  | nil => exact h
  | cons i is ih =>
      rw [List.foldl_cons, swapAdjacentRowAt_prefix]
      exact ih (l := l.swapRowsAtAdj i) (L1 := L1.swapColsAtAdj i) (post := post)
        (stackShaped_swapPair pre post l L1 i h)

/-- 一整段行取反保持 `StackShaped`。 -/
theorem negRules_stackShaped (pre post : List Layer) (l L1 : Layer) (idxs : List Nat)
    (h : StackShaped (pre ++ l :: L1 :: post)) :
    StackShaped (idxs.foldl (fun ls i => negateRowAt pre.length i ls)
      (pre ++ l :: L1 :: post)) := by
  induction idxs generalizing l L1 post with
  | nil => exact h
  | cons i is ih =>
      rw [List.foldl_cons, negateRowAt_prefix]
      exact ih (l := l.negateRowAt i) (L1 := L1.negateColAt i) (post := post)
        (stackShaped_negatePair pre post l L1 i h)

/-- `setScale 1` 在任何网上都安全（`Safe` 对 scale 只要求值为正）。 -/
theorem setScaleOne_safe (n : Net) (x : List Trit) (layer row : Nat) :
    (GaugeRule.setScale layer row 1).Safe n x := by
  change (0 : Rat) < 1
  decide

/-- 逐行 scale 归一规则序列整体安全；`Safe` 不依赖层表状态。 -/
theorem scaleRulesUpTo_safe (n : Net) (x : List Trit) (layer k : Nat) :
    (scaleRulesUpTo layer k).Safe n x := by
  induction k with
  | zero => trivial
  | succ k ih => exact ⟨ih, setScaleOne_safe n x layer k⟩

/-- `negateRows` 的每个行号都在层内。 -/
theorem negateRows_lt {l : Layer} {row : Nat} (h : row ∈ negateRows l) :
    row < l.rows := by
  unfold negateRows at h
  have := (List.mem_filter.mp h).1
  simpa using this

/-- 一层的取反规则表整体安全。 -/
theorem negateRulesFor_safeL (pre post : List Layer) (l L1 : Layer) (k : Nat)
    (x : List Trit) (hlen : pre.length = k) (hshape : Shape l L1) :
    RulesSafeL (negateRulesFor l k) (pre ++ l :: L1 :: post) x := by
  unfold negateRulesFor
  have h := negRules_safeL pre post l L1 (negateRows l) x hshape
    (fun row hrow => negateRows_lt hrow)
  simpa [hlen] using h

/-- 取反折叠后目标层与下一层仍满足 `Shape`。 -/
theorem fold_negate_shape (pre post : List Layer) (l L1 : Layer) (idxs : List Nat)
    (hshape : Shape l L1) :
    ∃ L1' post',
      idxs.foldl (fun ls i => negateRowAt pre.length i ls)
        (pre ++ l :: L1 :: post) = pre ++ l.applyNegs idxs :: L1' :: post' ∧
      Shape (l.applyNegs idxs) L1' := by
  induction idxs generalizing l L1 post with
  | nil => exact ⟨L1, post, rfl, hshape⟩
  | cons i is ih =>
      rw [List.foldl_cons, negateRowAt_prefix]
      obtain ⟨L1', post', hfold, hshape'⟩ := ih (post := post)
        (L1 := L1.negateColAt i) (l := l.negateRowAt i) (shape_negate l L1 i hshape)
      refine ⟨L1', post', ?_, ?_⟩
      · rw [hfold, ← Layer.applyNegs_cons]
      · simpa [Layer.applyNegs_cons] using hshape'

/-- `applyNegs` 不改层行数。 -/
theorem applyNegs_rows (idxs : List Nat) (l : Layer) :
    (l.applyNegs idxs).rows = l.rows := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih => rw [Layer.applyNegs_cons, ih]; rfl

/-- 一层完整结构规则表（取反 + 相邻换位）整体安全。 -/
theorem structuralRulesFor_safeL (pre post : List Layer) (l L1 : Layer)
    (k : Nat) (swaps : List Nat) (x : List Trit)
    (hlen : pre.length = k) (hshape : Shape l L1)
    (hbound : ∀ i ∈ swaps, i < l.rows) :
    RulesSafeL (structuralRulesFor l k swaps) (pre ++ l :: L1 :: post) x := by
  unfold structuralRulesFor
  have hneg : RulesSafeL (negateRulesFor l k) (pre ++ l :: L1 :: post) x :=
    negateRulesFor_safeL pre post l L1 k x hlen hshape
  obtain ⟨L1', post', hfold, hshape'⟩ :=
    fold_negate_shape pre post l L1 (negateRows l) hshape
  have hswap : RulesSafeL
      (swaps.map (fun row => GaugeRule.swapAdjacentRow k row))
      (ApplyRules (negateRulesFor l k) (pre ++ l :: L1 :: post)) x := by
    have hfold' : List.foldl (fun ls i => negateRowAt k i ls)
        (pre ++ l :: L1 :: post) (negateRows l) =
        pre ++ l.applyNegs (negateRows l) :: L1' :: post' := by
      simpa [hlen] using hfold
    have hlayers : ApplyRules (negateRulesFor l k) (pre ++ l :: L1 :: post) =
        pre ++ l.applyNegs (negateRows l) :: L1' :: post' := by
      simp [ApplyRules, negateRulesFor, foldl_negateRules_layers, hfold']
    rw [hlayers]
    have h := swapRules_safeL pre post' (l.applyNegs (negateRows l)) L1' swaps x hshape'
      (fun i hi => by
        rw [applyNegs_rows]
        exact hbound i hi)
    simpa [hlen] using h
  exact rulesSafeL_append_intro (negateRulesFor l k)
    (swaps.map (fun row => GaugeRule.swapAdjacentRow k row))
    (pre ++ l :: L1 :: post) x hneg hswap

/-- 结构规则的行下标上界（同时给出规则形状）。 -/
def StructRuleSafeAt (rows k : Nat) (r : GaugeRule) : Prop :=
  (∃ i, r = GaugeRule.swapAdjacentRow k i ∧ i < rows) ∨
    (∃ i, r = GaugeRule.negateRow k i ∧ i < rows)

/-- 任意只含行换位 / 行取反且有界下标的结构规则表，既整体安全又保持 `StackShaped`。 -/
theorem structRules_safeL_stackShaped (rules : List GaugeRule)
    (pre post : List Layer) (l L1 : Layer) (k rows : Nat) (x : List Trit)
    (hlen : pre.length = k) (hrows : l.rows = rows)
    (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hsafeAt : ∀ r ∈ rules, StructRuleSafeAt rows k r) :
    RulesSafeL rules (pre ++ l :: L1 :: post) x ∧
      StackShaped (applyRules rules
        (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  induction rules generalizing l L1 post with
  | nil => exact ⟨trivial, by simpa [applyRules] using hstack⟩
  | cons r rs ih =>
      have htailSafe : ∀ q ∈ rs, StructRuleSafeAt rows k q :=
        fun q hq => hsafeAt q (by simp [hq])
      rcases hsafeAt r (by simp) with ⟨i, rfl, hi⟩ | ⟨i, rfl, hi⟩
      · have hshape : Shape l L1 := stackShaped_shape pre hstack
        have hi' : i < l.rows := by rw [hrows]; exact hi
        have hsafe : (GaugeRule.swapAdjacentRow k i).Safe
            (⟨pre ++ l :: L1 :: post⟩ : Net) x := by
          simpa [hlen] using swapRule_safe pre post l L1 i x hshape hi'
        have hstack' : StackShaped
            (pre ++ l.swapRowsAtAdj i :: L1.swapColsAtAdj i :: post) :=
          stackShaped_swapPair pre post l L1 i hstack
        have hrows' : (l.swapRowsAtAdj i).rows = rows := by
          simpa [Layer.swapRowsAtAdj] using hrows
        have htail := ih (l := l.swapRowsAtAdj i) (L1 := L1.swapColsAtAdj i)
          (post := post) hrows' hstack' htailSafe
        have hstate : swapAdjacentRowAt k i (pre ++ l :: L1 :: post) =
            pre ++ l.swapRowsAtAdj i :: L1.swapColsAtAdj i :: post := by
          rw [← hlen, swapAdjacentRowAt_prefix]
        refine ⟨⟨hsafe, ?_⟩, ?_⟩
        · change RulesSafeL rs
            (swapAdjacentRowAt k i (pre ++ l :: L1 :: post)) x
          rw [hstate]
          exact htail.1
        · change StackShaped (List.foldl (fun n r => r.apply n)
            (⟨swapAdjacentRowAt k i (pre ++ l :: L1 :: post)⟩ : Net) rs).layers
          rw [hstate]
          exact htail.2
      · have hshape : Shape l L1 := stackShaped_shape pre hstack
        have hi' : i < l.rows := by rw [hrows]; exact hi
        have hsafe : (GaugeRule.negateRow k i).Safe
            (⟨pre ++ l :: L1 :: post⟩ : Net) x := by
          simpa [hlen] using negateRule_safe pre post l L1 i x hshape hi'
        have hstack' : StackShaped
            (pre ++ l.negateRowAt i :: L1.negateColAt i :: post) :=
          stackShaped_negatePair pre post l L1 i hstack
        have hrows' : (l.negateRowAt i).rows = rows := by
          simpa [Layer.negateRowAt] using hrows
        have htail := ih (l := l.negateRowAt i) (L1 := L1.negateColAt i)
          (post := post) hrows' hstack' htailSafe
        have hstate : negateRowAt k i (pre ++ l :: L1 :: post) =
            pre ++ l.negateRowAt i :: L1.negateColAt i :: post := by
          rw [← hlen, negateRowAt_prefix]
        refine ⟨⟨hsafe, ?_⟩, ?_⟩
        · change RulesSafeL rs
            (negateRowAt k i (pre ++ l :: L1 :: post)) x
          rw [hstate]
          exact htail.1
        · change StackShaped (List.foldl (fun n r => r.apply n)
            (⟨negateRowAt k i (pre ++ l :: L1 :: post)⟩ : Net) rs).layers
          rw [hstate]
          exact htail.2
/-- 任意有界结构规则表只改当前两层，前缀与尾部 `rest` 原样保留。 -/
theorem applyRules_struct_prefix (rules : List GaugeRule)
    (pre rest : List Layer) (l L1 : Layer)
    (hsafe : ∀ r ∈ rules, StructRuleSafeAt l.rows pre.length r) :
    ∃ l' L1',
      applyRules rules (⟨pre ++ l :: L1 :: rest⟩ : Net) =
        ⟨pre ++ l' :: L1' :: rest⟩ ∧
      l'.rows = l.rows ∧ L1'.rows = L1.rows := by
  induction rules generalizing l L1 rest with
  | nil => exact ⟨l, L1, rfl, rfl, rfl⟩
  | cons r rs ih =>
      have htail : ∀ q ∈ rs, StructRuleSafeAt l.rows pre.length q :=
        fun q hq => hsafe q (by simp [hq])
      rcases hsafe r (by simp) with ⟨i, rfl, _hi⟩ | ⟨i, rfl, _hi⟩
      · have hstep : (GaugeRule.swapAdjacentRow pre.length i).apply
            (⟨pre ++ l :: L1 :: rest⟩ : Net) =
            ⟨pre ++ l.swapRowsAtAdj i :: L1.swapColsAtAdj i :: rest⟩ := by
          simp [GaugeRule.apply, swapAdjacentRowAt_prefix]
        obtain ⟨l', L1', hrun, hrowsl, hrowsL⟩ :=
          ih (l := l.swapRowsAtAdj i) (L1 := L1.swapColsAtAdj i) (rest := rest)
            (by
              intro q hq
              have hq' := htail q hq
              simpa [Layer.swapRowsAtAdj] using hq')
        refine ⟨l', L1', ?_, ?_, ?_⟩
        · rw [applyRules, List.foldl_cons, hstep]
          exact hrun
        · rw [hrowsl]
          rfl
        · rw [hrowsL]
          rfl
      · have hstep : (GaugeRule.negateRow pre.length i).apply
            (⟨pre ++ l :: L1 :: rest⟩ : Net) =
            ⟨pre ++ l.negateRowAt i :: L1.negateColAt i :: rest⟩ := by
          simp [GaugeRule.apply, negateRowAt_prefix]
        obtain ⟨l', L1', hrun, hrowsl, hrowsL⟩ :=
          ih (l := l.negateRowAt i) (L1 := L1.negateColAt i) (rest := rest)
            (by
              intro q hq
              have hq' := htail q hq
              simpa [Layer.negateRowAt] using hq')
        refine ⟨l', L1', ?_, ?_, ?_⟩
        · rw [applyRules, List.foldl_cons, hstep]
          exact hrun
        · rw [hrowsl]
          rfl
        · rw [hrowsL]
          rfl
theorem setOnes_length (s : List Rat) (k : Nat) : (setOnes s k).length = s.length := by
  induction k with
  | zero => rfl
  | succ k ih => simp [setOnes, ih, List.length_set]

/-- 逐行把前 `k` 个 scale 改 1 保持单层形状。 -/
theorem setScalesOneLayer_shaped (l : Layer) (k : Nat) :
    LayerShaped l → LayerShaped (setScalesOneLayer l k) := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨hw, hb, hrow, ?_⟩
  change (setOnes l.s k).length = l.rows
  rw [setOnes_length, hs]

/-- 左层逐行改 scale 后仍满足 `Shape`。 -/
theorem shape_setScalesOneLayer_left {p l : Layer} (h : Shape p l) (k : Nat) :
    Shape p (setScalesOneLayer l k) := by
  rcases h with ⟨hw, hb, hrows⟩
  exact ⟨hw, hb, fun r hr => by simpa [setScalesOneLayer] using hrows r hr⟩

/-- 当前对的前层逐行改 scale，整栈仍 `StackShaped`。 -/
theorem stackShaped_setScalesOneLayer_head (l L1 : Layer) (post : List Layer) (k : Nat)
    (h : StackShaped (l :: L1 :: post)) :
    StackShaped (setScalesOneLayer l k :: L1 :: post) := by
  cases post with
  | nil =>
      exact ⟨setScalesOneLayer_shaped l k h.1,
        shape_setScalesOneLayer_left h.2.1 k, h.2.2⟩
  | cons L2 rest =>
      exact ⟨setScalesOneLayer_shaped l k h.1,
        shape_setScalesOneLayer_left h.2.1 k, h.2.2⟩

/-- 在任意前缀处逐行改 scale，整栈仍 `StackShaped`。 -/
theorem stackShaped_setScalesOneLayer (pre post : List Layer) (l L1 : Layer) (k : Nat)
    (h : StackShaped (pre ++ l :: L1 :: post)) :
    StackShaped (pre ++ setScalesOneLayer l k :: L1 :: post) := by
  induction pre with
  | nil => exact stackShaped_setScalesOneLayer_head l L1 post k h
  | cons p ps ih =>
      cases ps with
      | nil =>
          exact ⟨h.1, shape_setScalesOneLayer_left h.2.1 k,
            stackShaped_setScalesOneLayer_head l L1 post k h.2.2⟩
      | cons q qs =>
          exact ⟨h.1, h.2.1, ih h.2.2⟩

/-- 逐行 scale 归一规则序列保持 `StackShaped`。 -/
theorem scaleRulesUpTo_stackShaped (pre post : List Layer) (l L1 : Layer) (k : Nat)
    (h : StackShaped (pre ++ l :: L1 :: post)) :
    StackShaped ((scaleRulesUpTo pre.length k).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  rw [scaleRulesUpTo_apply_prefix]
  exact stackShaped_setScalesOneLayer pre post l L1 k h

/-- 最后一层（没有下一层）逐行改 scale 仍保持 `StackShaped`。 -/
theorem stackShaped_setScalesOneLayer_single (pre : List Layer) (l : Layer) (k : Nat)
    (h : StackShaped (pre ++ [l])) :
    StackShaped (pre ++ [setScalesOneLayer l k]) := by
  induction pre with
  | nil => exact setScalesOneLayer_shaped l k h
  | cons p ps ih =>
      cases ps with
      | nil =>
          exact ⟨h.1, shape_setScalesOneLayer_left h.2.1 k,
            setScalesOneLayer_shaped l k h.2.2⟩
      | cons q qs =>
          exact ⟨h.1, h.2.1, ih h.2.2⟩

/-- 最后一层的 scale 规则序列保持 `StackShaped`。 -/
theorem scaleRulesUpTo_stackShaped_single (pre : List Layer) (l : Layer) (k : Nat)
    (h : StackShaped (pre ++ [l])) :
    StackShaped ((scaleRulesUpTo pre.length k).apply
      (⟨pre ++ [l]⟩ : Net)).layers := by
  rw [scaleRulesUpTo_apply_prefix]
  exact stackShaped_setScalesOneLayer_single pre l k h

/-- 规则序列执行后的层栈是逐行 scale 改 1 的结果。 -/
theorem scaleRulesUpTo_apply_stack (pre post : List Layer) (l L1 : Layer)
    (layer rows : Nat) (hlen : pre.length = layer) :
    ((scaleRulesUpTo layer rows).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers =
      pre ++ setScalesOneLayer l rows :: L1 :: post := by
  rw [← hlen, scaleRulesUpTo_apply_prefix]

/-- 规则序列执行后的整网是逐行 scale 改 1 的结果。 -/
theorem scaleRulesUpTo_apply_net (pre post : List Layer) (l L1 : Layer)
    (layer rows : Nat) (hlen : pre.length = layer) :
    (scaleRulesUpTo layer rows).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net) =
      ⟨pre ++ setScalesOneLayer l rows :: L1 :: post⟩ := by
  rw [← hlen, scaleRulesUpTo_apply_prefix]

/-- 一层完整结构规则表（取反 + 相邻换位）保持 `StackShaped`。 -/
theorem structuralRulesFor_stackShaped (pre post : List Layer) (l L1 : Layer)
    (k : Nat) (swaps : List Nat)
    (hlen : pre.length = k) (hstack : StackShaped (pre ++ l :: L1 :: post)) :
    StackShaped (applyRules (structuralRulesFor l k swaps)
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  have hshape : Shape l L1 := stackShaped_shape pre hstack
  have hneg : StackShaped
      (applyRules (negateRulesFor l k) (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
    unfold negateRulesFor applyRules
    rw [foldl_negateRules_layers]
    simpa [hlen] using
      negRules_stackShaped pre post l L1 (negateRows l) hstack
  obtain ⟨L1', post', hfold, _hshape'⟩ :=
    fold_negate_shape pre post l L1 (negateRows l) hshape
  have hfold' : List.foldl (fun ls i => negateRowAt k i ls)
      (pre ++ l :: L1 :: post) (negateRows l) =
      pre ++ l.applyNegs (negateRows l) :: L1' :: post' := by
    simpa [hlen] using hfold
  have hlayers : (applyRules (negateRulesFor l k)
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers =
      pre ++ l.applyNegs (negateRows l) :: L1' :: post' := by
    simp [applyRules, negateRulesFor, foldl_negateRules_layers, hfold']
  have hlayers' : (List.foldl (fun n r => r.apply n)
      (⟨pre ++ l :: L1 :: post⟩ : Net) (negateRulesFor l k)).layers =
      pre ++ l.applyNegs (negateRows l) :: L1' :: post' := by
    simpa [applyRules] using hlayers
  have hnegStack : StackShaped
      (pre ++ l.applyNegs (negateRows l) :: L1' :: post') := by
    simpa [applyRules, negateRulesFor, foldl_negateRules_layers, hfold'] using hneg
  have hswap : StackShaped
      (applyRules (swaps.map (fun row => GaugeRule.swapAdjacentRow k row))
        (applyRules (negateRulesFor l k)
          (⟨pre ++ l :: L1 :: post⟩ : Net))).layers := by
    unfold applyRules
    rw [foldl_swapRules_layers, hlayers']
    simpa [hlen] using
      swapRules_stackShaped pre post' (l.applyNegs (negateRows l)) L1' swaps hnegStack
  rw [structuralRulesFor, applyRules_append]
  exact hswap

/-- 单条规则列表的安全谓词。 -/
theorem rulesSafeL_singleton (r : GaugeRule) (ls : List Layer) (x : List Trit)
    (h : r.Safe (⟨ls⟩ : Net) x) : RulesSafeL [r] ls x :=
  ⟨h, trivial⟩

/-- 逐行改 scale 不影响该层的结构规则表。 -/
theorem structuralRulesFor_setScalesOneLayer (l : Layer) (cut k : Nat) (swaps : List Nat) :
    structuralRulesFor (setScalesOneLayer l cut) k swaps =
      structuralRulesFor l k swaps := rfl

/-- 一层归一化（先 scale，再取反 + 换位）既整体安全，又保持 `StackShaped`。 -/
theorem normalizeLayer_safeL_stackShaped (pre post : List Layer) (l L1 : Layer)
    (k : Nat) (swaps : List Nat) (x : List Trit)
    (hlen : pre.length = k) (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hbound : ∀ i ∈ swaps, i < l.rows) :
    RulesSafeL ([scaleRulesUpTo k l.rows] ++ structuralRulesFor l k swaps)
        (pre ++ l :: L1 :: post) x ∧
      StackShaped (applyRules ([scaleRulesUpTo k l.rows] ++ structuralRulesFor l k swaps)
        (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  have hshape : Shape l L1 := stackShaped_shape pre hstack
  have hscale : RulesSafeL [scaleRulesUpTo k l.rows] (pre ++ l :: L1 :: post) x :=
    rulesSafeL_singleton _ _ x
      (by
        have h := scaleRulesUpTo_safe (⟨pre ++ l :: L1 :: post⟩ : Net) x k l.rows
        simpa [hlen] using h)
  have hscaleStack : StackShaped
      (ApplyRules [scaleRulesUpTo k l.rows] (pre ++ l :: L1 :: post)) := by
    change StackShaped ((scaleRulesUpTo k l.rows).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers
    simpa [hlen] using scaleRulesUpTo_stackShaped pre post l L1 l.rows hstack
  have hscaleStack' : StackShaped
      (pre ++ setScalesOneLayer l l.rows :: L1 :: post) := by
    change StackShaped ((scaleRulesUpTo k l.rows).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers at hscaleStack
    rw [scaleRulesUpTo_apply_stack pre post l L1 k l.rows hlen] at hscaleStack
    exact hscaleStack
  have hshape' : Shape (setScalesOneLayer l l.rows) L1 :=
    shape_setScalesOneLayer_left hshape l.rows
  have hbound' : ∀ i ∈ swaps, i < (setScalesOneLayer l l.rows).rows := by
    simpa [setScalesOneLayer] using hbound
  have hstruct : RulesSafeL (structuralRulesFor l k swaps)
      (ApplyRules [scaleRulesUpTo k l.rows] (pre ++ l :: L1 :: post)) x := by
    have h := structuralRulesFor_safeL pre post (setScalesOneLayer l l.rows) L1
      k swaps x hlen hshape' hbound'
    rw [structuralRulesFor_setScalesOneLayer] at h
    change RulesSafeL (structuralRulesFor l k swaps)
      ((scaleRulesUpTo k l.rows).apply
        (⟨pre ++ l :: L1 :: post⟩ : Net)).layers x
    rw [scaleRulesUpTo_apply_net pre post l L1 k l.rows hlen]
    exact h
  have hstructStack : StackShaped
      (applyRules (structuralRulesFor l k swaps)
        (applyRules [scaleRulesUpTo k l.rows]
          (⟨pre ++ l :: L1 :: post⟩ : Net))).layers := by
    have h := structuralRulesFor_stackShaped pre post (setScalesOneLayer l l.rows) L1
      k swaps hlen hscaleStack'
    rw [structuralRulesFor_setScalesOneLayer] at h
    change StackShaped
      ((structuralRulesFor l k swaps).foldl (fun n r => r.apply n)
        ((scaleRulesUpTo k l.rows).apply
          (⟨pre ++ l :: L1 :: post⟩ : Net))).layers
    rw [scaleRulesUpTo_apply_net pre post l L1 k l.rows hlen]
    exact h
  constructor
  · exact rulesSafeL_append_intro [scaleRulesUpTo k l.rows]
      (structuralRulesFor l k swaps) (pre ++ l :: L1 :: post) x hscale hstruct
  · simpa [applyRules, List.foldl_cons] using hstructStack

/-- 一层“先 scale、再任意有界结构规则表”既整体安全，又保持 `StackShaped`。 -/
theorem scaleThenStruct_safeL_stackShaped (pre post : List Layer) (l L1 : Layer)
    (k rows : Nat) (rules : List GaugeRule) (x : List Trit)
    (hlen : pre.length = k) (hrows : l.rows = rows)
    (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hrules : ∀ r ∈ rules, StructRuleSafeAt rows k r) :
    RulesSafeL ([scaleRulesUpTo k rows] ++ rules)
        (pre ++ l :: L1 :: post) x ∧
      StackShaped (applyRules ([scaleRulesUpTo k rows] ++ rules)
        (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  have hscale : RulesSafeL [scaleRulesUpTo k rows] (pre ++ l :: L1 :: post) x :=
    rulesSafeL_singleton _ _ x
      (by
        have h := scaleRulesUpTo_safe (⟨pre ++ l :: L1 :: post⟩ : Net) x k rows
        exact h)
  have hscaleStack : StackShaped
      (pre ++ setScalesOneLayer l rows :: L1 :: post) := by
    have h := scaleRulesUpTo_stackShaped pre post l L1 rows hstack
    change StackShaped ((scaleRulesUpTo pre.length rows).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers at h
    rw [scaleRulesUpTo_apply_stack pre post l L1 pre.length rows rfl] at h
    exact h
  have hrowsScale : (setScalesOneLayer l rows).rows = rows := by
    simpa [setScalesOneLayer] using hrows
  have hstruct := structRules_safeL_stackShaped rules pre post
    (setScalesOneLayer l rows) L1 k rows x hlen hrowsScale hscaleStack hrules
  constructor
  · exact rulesSafeL_append_intro [scaleRulesUpTo k rows] rules
      (pre ++ l :: L1 :: post) x hscale (by
        change RulesSafeL rules
          (ApplyRules [scaleRulesUpTo k rows] (pre ++ l :: L1 :: post)) x
        have hstate : (ApplyRules [scaleRulesUpTo k rows]
            (pre ++ l :: L1 :: post)) =
            pre ++ setScalesOneLayer l rows :: L1 :: post := by
          simpa [ApplyRules] using scaleRulesUpTo_apply_stack pre post l L1 k rows hlen
        rw [hstate]
        exact hstruct.1)
  · rw [applyRules_append]
    change StackShaped (applyRules rules
      (applyRules [scaleRulesUpTo k rows]
        (⟨pre ++ l :: L1 :: post⟩ : Net))).layers
    have hstate : (applyRules [scaleRulesUpTo k rows]
        (⟨pre ++ l :: L1 :: post⟩ : Net)) =
        (⟨pre ++ setScalesOneLayer l rows :: L1 :: post⟩ : Net) := by
      simpa [applyRules, ApplyRules] using
        scaleRulesUpTo_apply_net pre post l L1 k rows hlen
    rw [hstate]
    exact hstruct.2
theorem scaleRulesUpTo_forward_eq (n : Net) (x : List Trit) (layer k : Nat) :
    ((scaleRulesUpTo layer k).apply n).forward x = n.forward x :=
  GaugeRule.forward_eq (scaleRulesUpTo layer k) n x
    (scaleRulesUpTo_safe n x layer k)

/-- 一层结构块（取反 + 相邻换位）在 `Shape` 与下标有界下保持前向输出。 -/
theorem structuralRulesFor_forward_eq (net : Net) (pre post : List Layer)
    (l L1 : Layer) (k : Nat) (swaps : List Nat) (x : List Trit)
    (hlayers : net.layers = pre ++ l :: L1 :: post)
    (hlen : pre.length = k) (hshape : Shape l L1)
    (hbound : ∀ i ∈ swaps, i < l.rows) :
    ((structuralRulesFor l k swaps).foldl (fun n r => r.apply n) net).forward x =
      net.forward x := by
  apply rulesSafeL_forward_eq
  rw [hlayers]
  exact structuralRulesFor_safeL pre post l L1 k swaps x hlen hshape hbound


/-- 递归规则表的安全：`orig` 提供各层 `rows` 与规则表的界，`cur` 是当前层栈；
两者逐层 `rows` 相同。证明同时带回 `StackShaped`。 -/
theorem normalizeRuleListRows_safeL_stackShaped
    (struct : Nat → List GaugeRule) : ∀ (orig cur : List Layer) (pre : List Layer)
      (k : Nat) (x : List Trit),
      cur.map (fun l => l.rows) = orig.map (fun l => l.rows) →
      pre.length = k →
      StackShaped (pre ++ cur) →
      (∀ (j : Nat) (r : GaugeRule), r ∈ struct (k + j) →
        StructRuleSafeAt ((orig.map (fun l => l.rows)).getD j 0) (k + j) r) →
      RulesSafeL (normalizeRuleListRows struct (orig.map (fun l => l.rows)) k)
          (pre ++ cur) x ∧
        StackShaped (applyRules (normalizeRuleListRows struct
          (orig.map (fun l => l.rows)) k) (⟨pre ++ cur⟩ : Net)).layers := by
  intro orig
  induction orig with
  | nil =>
      intro cur pre k x hrows hlen hstack hstruct
      have hcur : cur = [] := by
        cases cur with
        | nil => rfl
        | cons l ls => simp at hrows
      subst hcur
      exact ⟨trivial, by simpa [normalizeRuleListRows, applyRules] using hstack⟩
  | cons row restOrig ih =>
      intro cur pre k x hrows hlen hstack hstruct
      cases cur with
      | nil => simp at hrows
      | cons lcur restCur =>
          cases restOrig with
          | nil =>
              cases restCur with
              | nil =>
                  have hlrow : lcur.rows = row.rows := by simpa using hrows
                  have hsafe : RulesSafeL [scaleRulesUpTo k row.rows] (pre ++ [lcur]) x :=
                    rulesSafeL_singleton _ _ x
                      (by
                        have h := scaleRulesUpTo_safe
                          (⟨pre ++ [lcur]⟩ : Net) x k row.rows
                        exact h)
                  have hstack' : StackShaped
                      ((scaleRulesUpTo pre.length row.rows).apply
                        (⟨pre ++ [lcur]⟩ : Net)).layers := by
                    have h := scaleRulesUpTo_stackShaped_single pre lcur row.rows hstack
                    change StackShaped ((scaleRulesUpTo pre.length row.rows).apply
                      (⟨pre ++ [lcur]⟩ : Net)).layers at h
                    exact h
                  refine ⟨?_, ?_⟩
                  · simpa [normalizeRuleListRows] using hsafe
                  · simpa [normalizeRuleListRows, applyRules, ← hlen] using hstack'
              | cons L1cur restCurTail =>
                  simp at hrows
          | cons row1 restRows =>
              cases restCur with
              | nil => simp at hrows
              | cons L1cur restCurTail =>
                  simp only [List.map_cons, List.cons.injEq] at hrows
                  rcases hrows with ⟨hlrow, hL1row, hrestRows⟩
                  have hstruct0 : ∀ r ∈ struct k, StructRuleSafeAt lcur.rows k r := by
                    intro r hr
                    have h := hstruct 0 r (by simpa using hr)
                    simpa [hlrow] using h
                  have hhead := scaleThenStruct_safeL_stackShaped pre restCurTail
                    lcur L1cur k lcur.rows (struct k) x hlen rfl hstack hstruct0
                  have hscaleNet : (applyRules [scaleRulesUpTo k lcur.rows]
                      (⟨pre ++ lcur :: L1cur :: restCurTail⟩ : Net)) =
                      (⟨pre ++ setScalesOneLayer lcur lcur.rows ::
                        L1cur :: restCurTail⟩ : Net) := by
                    simpa [applyRules, ApplyRules] using
                      scaleRulesUpTo_apply_net pre restCurTail lcur L1cur
                        k lcur.rows hlen
                  have hstruct0' : ∀ r ∈ struct k,
                      StructRuleSafeAt (setScalesOneLayer lcur lcur.rows).rows
                        pre.length r := by
                    intro r hr
                    have h := hstruct0 r hr
                    simpa [setScalesOneLayer, ← hlen] using h
                  obtain ⟨l', L1', hrun, hrowsl, hrowsL⟩ :=
                    applyRules_struct_prefix (struct k) pre restCurTail
                      (setScalesOneLayer lcur lcur.rows) L1cur hstruct0'
                  have hheadNet : (applyRules ([scaleRulesUpTo k lcur.rows] ++
                      struct k) (⟨pre ++ lcur :: L1cur :: restCurTail⟩ : Net)) =
                      (⟨pre ++ l' :: L1' :: restCurTail⟩ : Net) := by
                    rw [applyRules_append, hscaleNet, hrun]
                  have hheadStack : StackShaped
                      (pre ++ l' :: L1' :: restCurTail) := by
                    have h := hhead.2
                    rw [hheadNet] at h
                    exact h
                  have hrowsTail : (L1' :: restCurTail).map (fun l => l.rows) =
                      (row1 :: restRows).map (fun l => l.rows) := by
                    simp [hrowsL, hL1row, hrestRows]
                  have hstructTail : ∀ (j : Nat) (r : GaugeRule),
                      r ∈ struct (k + 1 + j) →
                        StructRuleSafeAt
                          (((row1 :: restRows).map (fun l => l.rows)).getD j 0)
                          (k + 1 + j) r := by
                    intro j r hr
                    have hmem : r ∈ struct (k + (j + 1)) := by
                      simpa [Nat.add_assoc, Nat.add_comm, Nat.add_left_comm] using hr
                    have h := hstruct (j + 1) r hmem
                    simpa [List.getD_cons_succ, Nat.add_assoc, Nat.add_comm,
                      Nat.add_left_comm] using h
                  have hstackTail : StackShaped
                      ((pre ++ [l']) ++ L1' :: restCurTail) := by
                    simpa [List.append_assoc] using hheadStack
                  have htail := ih (L1' :: restCurTail) (pre ++ [l']) (k + 1) x
                    hrowsTail (by simp [hlen]) hstackTail hstructTail
                  refine ⟨?_, ?_⟩
                  · have hhead' : RulesSafeL ([scaleRulesUpTo k lcur.rows] ++ struct k)
                        (pre ++ lcur :: L1cur :: restCurTail) x := hhead.1
                    have htail' : RulesSafeL
                        (normalizeRuleListRows struct
                          ((row1 :: restRows).map (fun l => l.rows)) (k + 1))
                        (ApplyRules ([scaleRulesUpTo k lcur.rows] ++ struct k)
                          (pre ++ lcur :: L1cur :: restCurTail)) x := by
                      have hstate : ApplyRules ([scaleRulesUpTo k lcur.rows] ++ struct k)
                          (pre ++ lcur :: L1cur :: restCurTail) =
                          pre ++ l' :: L1' :: restCurTail := by
                        have h := congrArg Net.layers hheadNet
                        simpa [ApplyRules, applyRules] using h
                      rw [hstate]
                      simpa [List.append_assoc] using htail.1
                    have hcomb := rulesSafeL_append_intro
                      ([scaleRulesUpTo k lcur.rows] ++ struct k)
                      (normalizeRuleListRows struct
                        ((row1 :: restRows).map (fun l => l.rows)) (k + 1))
                      (pre ++ lcur :: L1cur :: restCurTail) x hhead' htail'
                    simpa [hlrow, normalizeRuleListRows, List.append_assoc] using hcomb
                  · have htail' : StackShaped
                        (applyRules (normalizeRuleListRows struct
                          ((row1 :: restRows).map (fun l => l.rows)) (k + 1))
                          (applyRules ([scaleRulesUpTo k lcur.rows] ++ struct k)
                            (⟨pre ++ lcur :: L1cur :: restCurTail⟩ : Net))).layers := by
                      have hstate : applyRules ([scaleRulesUpTo k lcur.rows] ++ struct k)
                          (⟨pre ++ lcur :: L1cur :: restCurTail⟩ : Net) =
                          (⟨pre ++ l' :: L1' :: restCurTail⟩ : Net) := hheadNet
                      rw [hstate]
                      simpa [List.append_assoc] using htail.2
                    have hgoal : normalizeRuleListRows struct
                        (List.map (fun l => l.rows) (row :: row1 :: restRows)) k =
                        ([scaleRulesUpTo k row.rows] ++ struct k) ++
                          normalizeRuleListRows struct
                            (List.map (fun l => l.rows) (row1 :: restRows)) (k + 1) := by
                      simp [normalizeRuleListRows]
                    rw [hgoal, applyRules_append]
                    simpa [hlrow] using htail'
/-- Rust 形状的逐层结构规则表直接代入递归安全定理。 -/
theorem normalizeRuleListRows_structuralRuleTable_safeL_stackShaped
    (layers : List Layer) (swaps : Nat → List Nat) (x : List Trit)
    (hbound : ∀ (j : Nat) (l : Layer), layers[j]? = some l →
      ∀ i ∈ swaps j, i < l.rows)
    (hstack : StackShaped layers) :
    RulesSafeL (normalizeRuleListRows (structuralRuleTable layers swaps)
        (layers.map (fun l => l.rows)) 0) layers x ∧
      StackShaped (applyRules (normalizeRuleListRows (structuralRuleTable layers swaps)
        (layers.map (fun l => l.rows)) 0) (⟨layers⟩ : Net)).layers := by
  have hstruct : ∀ (j : Nat) (r : GaugeRule),
      r ∈ structuralRuleTable layers swaps (0 + j) →
        StructRuleSafeAt ((layers.map (fun l => l.rows)).getD j 0) (0 + j) r := by
    intro j r hr
    unfold structuralRuleTable at hr
    cases h : layers[j]? with
    | none => simp [h] at hr
    | some l =>
        have hrowsj : (layers.map (fun l => l.rows)).getD j 0 = l.rows := by
          rw [List.getD_eq_getElem?_getD]
          simp [h]
        rw [hrowsj]
        simp [h] at hr
        rcases List.mem_append.mp hr with hneg | hswap
        · rcases List.mem_map.mp hneg with ⟨row, hrow, rfl⟩
          exact Or.inr ⟨row, by simp, negateRows_lt hrow⟩
        · rcases List.mem_map.mp hswap with ⟨i, hi, rfl⟩
          exact Or.inl ⟨i, by simp, hbound j l h i hi⟩
  have hmain := normalizeRuleListRows_safeL_stackShaped
    (structuralRuleTable layers swaps) layers layers [] 0 x
    (by simp) (by simp) hstack hstruct
  simpa using hmain

end GaugeRuleSafe
end WSP
end TritFormal

-- @proof-triple positive: candidateRules_apply_target_and_forward_eq
-- @proof-triple negative: fold_negate_shape
-- @proof-triple hardened: rulesSafeL_forward_eq
