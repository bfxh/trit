/-
trit-formal / WSPGaugeRuleNet.lean

`WSPGaugeRuleAlg` 把候选编号算成 `Layer` 级的换位 / 取反序列。本文件把这段序列
抬到事务层：把它包成真实的 `GaugeRule` 列表，作用在 `Net` 上，并证明目标层的
第 `layer` 层恰好变成 `candidateLayer`。

- `fold_swapAdjacentRowAt_prefix`：在任意前缀后，连续 `swapAdjacentRowAt` 只把
  目标层换成 `Layer.applySwaps` 的结果，后缀仍可分解为「下一层 + 余层」；
- `fold_negateRowAt_prefix`：取反序列同理，只把目标层换成 `Layer.applyNegs`；
- `candidateRules`：候选编号对应的 `GaugeRule` 列表（swap 段 + negate 段）；
- `candidateRules_apply_target`：把该列表作用在 `Net` 上，目标层就是
  `candidateLayer`。

边界：这里只证目标层的读数，下一层的列换位 / 列取反仍由规则自身完成；`Safe`
前提见 `WSPGaugeRuleSafe`，端到端 `canonicalize` refinement 仍未证。所有定理无
`Classical.choice`。
-/

import TritFormal.WSPGaugeRuleAlg
import TritFormal.WSPGaugeDsl
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeRuleNet

open GaugeDsl
open GaugeRuleAlg

/-! ## 1. 层表上的折叠 -/

/-- 连续 `swapAdjacentRowAt` 在目标层上的作用就是 `Layer.applySwaps`；后缀仍可
    分解成「下一层 + 余层」。 -/
theorem fold_swapAdjacentRowAt_prefix (pre post : List Layer) (l L1 : Layer)
    (idxs : List Nat) :
    ∃ L1' post',
      idxs.foldl (fun ls i => swapAdjacentRowAt pre.length i ls)
        (pre ++ l :: L1 :: post) = pre ++ l.applySwaps idxs :: L1' :: post' := by
  induction idxs generalizing l L1 post with
  | nil => exact ⟨L1, post, rfl⟩
  | cons i is ih =>
      rw [List.foldl_cons, swapAdjacentRowAt_prefix]
      obtain ⟨L1', post', h⟩ := ih (post := post) (L1 := L1.swapColsAtAdj i) (l := l.swapRowsAtAdj i)
      refine ⟨L1', post', ?_⟩
      rw [h, ← Layer.applySwaps_cons]

/-- 连续 `negateRowAt` 在目标层上的作用就是 `Layer.applyNegs`。 -/
theorem fold_negateRowAt_prefix (pre post : List Layer) (l L1 : Layer)
    (idxs : List Nat) :
    ∃ L1' post',
      idxs.foldl (fun ls i => negateRowAt pre.length i ls)
        (pre ++ l :: L1 :: post) = pre ++ l.applyNegs idxs :: L1' :: post' := by
  induction idxs generalizing l L1 post with
  | nil => exact ⟨L1, post, rfl⟩
  | cons i is ih =>
      rw [List.foldl_cons, negateRowAt_prefix]
      obtain ⟨L1', post', h⟩ := ih (post := post) (L1 := L1.negateColAt i) (l := l.negateRowAt i)
      refine ⟨L1', post', ?_⟩
      rw [h, ← Layer.applyNegs_cons]

/-- 连续 `swapAdjacentRowAt` 的精确层表：目标层做行换位，下一层做同序列列换位，
    余层完全不变。 -/
theorem fold_swapAdjacentRowAt_prefix_exact (pre post : List Layer) (l L1 : Layer)
    (idxs : List Nat) :
    idxs.foldl (fun ls i => swapAdjacentRowAt pre.length i ls)
      (pre ++ l :: L1 :: post) =
      pre ++ l.applySwaps idxs :: L1.applyColSwaps idxs :: post := by
  induction idxs generalizing l L1 with
  | nil => rfl
  | cons i is ih =>
      rw [List.foldl_cons, swapAdjacentRowAt_prefix]
      rw [Layer.applySwaps_cons, Layer.applyColSwaps_cons]
      exact ih (l.swapRowsAtAdj i) (L1.swapColsAtAdj i)

/-- 连续 `negateRowAt` 的精确层表：目标层做行取反，下一层做同序列列取反，余层
    完全不变。 -/
theorem fold_negateRowAt_prefix_exact (pre post : List Layer) (l L1 : Layer)
    (idxs : List Nat) :
    idxs.foldl (fun ls i => negateRowAt pre.length i ls)
      (pre ++ l :: L1 :: post) =
      pre ++ l.applyNegs idxs :: L1.applyColNegs idxs :: post := by
  induction idxs generalizing l L1 with
  | nil => rfl
  | cons i is ih =>
      rw [List.foldl_cons, negateRowAt_prefix]
      rw [Layer.applyNegs_cons, Layer.applyColNegs_cons]
      exact ih (l.negateRowAt i) (L1.negateColAt i)

/-- 在前缀之后取第 `pre.length` 个元素，就是被前缀挡住的那个元素。 -/
theorem getElem?_append_cons (pre : List Layer) (x : Layer) (tail : List Layer) :
    (pre ++ x :: tail)[pre.length]? = some x := by
  induction pre with
  | nil => rfl
  | cons a pre ih =>
      simp only [List.cons_append, List.length_cons]
      rw [List.getElem?_cons_succ]
      exact ih

/-! ## 2. 候选规则列表 -/

/-- 候选编号对应的真实结构规则：先换位、再按行号升序取反。 -/
def candidateRules (layer rows index : Nat) : List GaugeRule :=
  (candidateSwaps rows index).map (fun i => GaugeRule.swapAdjacentRow layer i) ++
    (candidateNegs rows index).map (fun i => GaugeRule.negateRow layer i)

/-- 只含 `swapAdjacentRow` 的规则列表，层表折叠就是 `swapAdjacentRowAt` 折叠。 -/
theorem foldl_swapRules_layers (layer : Nat) (idxs : List Nat) (n : Net) :
    ((idxs.map (fun i => GaugeRule.swapAdjacentRow layer i)).foldl
        (fun n r => r.apply n) n).layers =
      idxs.foldl (fun ls i => swapAdjacentRowAt layer i ls) n.layers := by
  induction idxs generalizing n with
  | nil => rfl
  | cons i is ih =>
      simp only [List.map_cons, List.foldl_cons]
      rw [ih]
      rfl

/-- 只含 `negateRow` 的规则列表，层表折叠就是 `negateRowAt` 折叠。 -/
theorem foldl_negateRules_layers (layer : Nat) (idxs : List Nat) (n : Net) :
    ((idxs.map (fun i => GaugeRule.negateRow layer i)).foldl
        (fun n r => r.apply n) n).layers =
      idxs.foldl (fun ls i => negateRowAt layer i ls) n.layers := by
  induction idxs generalizing n with
  | nil => rfl
  | cons i is ih =>
      simp only [List.map_cons, List.foldl_cons]
      rw [ih]
      rfl

/-- **候选规则作用在 `Net` 上，目标层就是 `candidateLayer`**：若 `net.layers`
    在 `pre` 之后是目标层 `l` 和下一层 `L1`，则执行 `candidateRules` 后第
    `pre.length` 层恰好是 `candidateLayer l index`。 -/
theorem candidateRules_apply_target (net : Net) (pre post : List Layer)
    (l L1 : Layer) (index : Nat)
    (hindex : index < fact l.rows * 2 ^ l.rows)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hs : l.s.length = l.rows)
    (hlayers : net.layers = pre ++ l :: L1 :: post) :
    ((candidateRules pre.length l.rows index).foldl (fun n r => r.apply n) net).layers[pre.length]? =
        some (GaugeCandidate.candidateLayer l index) := by
  obtain ⟨L1s, posts, hswapFold⟩ := fold_swapAdjacentRowAt_prefix pre post l L1
    (candidateSwaps l.rows index)
  obtain ⟨L1n, postn, hn⟩ := fold_negateRowAt_prefix pre posts
    (l.applySwaps (candidateSwaps l.rows index)) L1s (candidateNegs l.rows index)
  have hswap_layers :
      (((candidateSwaps l.rows index).map
        (fun i => GaugeRule.swapAdjacentRow pre.length i)).foldl
          (fun n r => r.apply n) net).layers =
        pre ++ l.applySwaps (candidateSwaps l.rows index) :: L1s :: posts := by
    rw [foldl_swapRules_layers, hlayers, hswapFold]
  rw [candidateRules, List.foldl_append]
  rw [foldl_negateRules_layers, hswap_layers, hn]
  rw [candidateSwaps_applyNegs_eq_candidateLayer l index hindex hw hb hs]
  exact getElem?_append_cons _ _ _

/-- 候选编号作用后，下一层的列动作：先按 `candidateSwaps` 换列，再按
    `candidateNegs` 取反。 -/
def candidateNextLayer (L1 l : Layer) (index : Nat) : Layer :=
  (L1.applyColSwaps (candidateSwaps l.rows index)).applyColNegs
    (candidateNegs l.rows index)

/-- **候选规则同时给出下一层的精确列变换**：执行候选规则后，目标层是
    `candidateLayer`，下一层恰好是 `candidateNextLayer`，余层不变。 -/
theorem candidateRules_apply_next (net : Net) (pre post : List Layer)
    (l L1 : Layer) (index : Nat)
    (hindex : index < fact l.rows * 2 ^ l.rows)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hs : l.s.length = l.rows)
    (hlayers : net.layers = pre ++ l :: L1 :: post) :
    ((candidateRules pre.length l.rows index).foldl (fun n r => r.apply n) net).layers =
      pre ++ GaugeCandidate.candidateLayer l index ::
        candidateNextLayer L1 l index :: post := by
  have hswap_layers :
      (((candidateSwaps l.rows index).map
        (fun i => GaugeRule.swapAdjacentRow pre.length i)).foldl
          (fun n r => r.apply n) net).layers =
        pre ++ l.applySwaps (candidateSwaps l.rows index) ::
          L1.applyColSwaps (candidateSwaps l.rows index) :: post := by
    rw [foldl_swapRules_layers, hlayers, fold_swapAdjacentRowAt_prefix_exact]
  rw [candidateRules, List.foldl_append]
  rw [foldl_negateRules_layers, hswap_layers, fold_negateRowAt_prefix_exact]
  rw [candidateSwaps_applyNegs_eq_candidateLayer l index hindex hw hb hs]
  rfl

end GaugeRuleNet
end WSP
end TritFormal




-- @proof-triple positive: candidateRules_apply_target
-- @proof-triple negative: fold_negateRowAt_prefix
-- @proof-triple hardened: fold_swapAdjacentRowAt_prefix_exact
