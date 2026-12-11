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

/-- 逐行 scale 归一不改变任意输入上的前向输出。 -/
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

end GaugeRuleSafe
end WSP
end TritFormal
