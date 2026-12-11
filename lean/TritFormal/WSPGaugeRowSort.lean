import TritFormal.WSPCanonicalStateSearch
import TritFormal.WSPGaugeRuleAlg

/-!
# 行序规范形：可执行的行键排序

本文件把 `rowKey` 的字典序比较变成可执行的 `rowKeyLeBool`，并用
`List.mergeSort` 构造一个显式的行排列 `rowOrder`。`sortLayer` 按该排列
重排行权重、偏置与 scale，主定理证明它满足 `SortedRowKeys`。

这一步覆盖“行键字典序 + 一个具体的排序排列”，Rust `normalize_rules` 的
冒泡换位序列仍是另一条实现；两者都按同一 `rowKey` 序排列，等键行在
`rowKey` 单射下是同一行，因此最终层相同（该等键论证见后续文件）。
-/

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace StateSearch

open GaugeDsl

/-- 映射后的列表在界内取 `getD`，等于先取原列表再映射。 -/
theorem getD_map_of_lt {α β : Type} (f : α → β) (l : List α) {i : Nat}
    (h : i < l.length) (a : α) (d : β) :
    (l.map f).getD i d = f (l.getD i a) := by
  rw [List.getD_eq_getElem?_getD, List.getD_eq_getElem?_getD,
    List.getElem?_map, List.getElem?_eq_getElem h]
  simp

/-- 界内 `getD` 等于 `getElem`。 -/
theorem getD_eq_getElem_of_lt {α : Type} {l : List α} {i : Nat} (d : α)
    (h : i < l.length) : l.getD i d = l[i] := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h]
  rfl

theorem rowKeyLeBool_trans (a b c : List Int)
    (hab : rowKeyLeBool a b = true) (hbc : rowKeyLeBool b c = true) :
    rowKeyLeBool a c = true :=
  (rowKeyLeBool_eq_true_iff a c).mpr
    (rowKeyLe_trans ((rowKeyLeBool_eq_true_iff a b).mp hab)
      ((rowKeyLeBool_eq_true_iff b c).mp hbc))

theorem rowKeyLeBool_total (a b : List Int) :
    (rowKeyLeBool a b || rowKeyLeBool b a) = true := by
  rcases rowKeyLe_total a b with h | h
  · exact (Bool.or_eq_true _ _).mpr (Or.inl ((rowKeyLeBool_eq_true_iff a b).mpr h))
  · exact (Bool.or_eq_true _ _).mpr (Or.inr ((rowKeyLeBool_eq_true_iff b a).mpr h))

/-- 按 `rowKey` 排序的行号排列。 -/
def rowOrder (l : Layer) : List Nat :=
  (List.range l.rows).mergeSort
    (fun i j => rowKeyLeBool (rowKey l i) (rowKey l j))

theorem rowOrder_perm (l : Layer) : (rowOrder l).Perm (List.range l.rows) := by
  unfold rowOrder
  exact List.mergeSort_perm _ _

theorem rowOrder_length (l : Layer) : (rowOrder l).length = l.rows := by
  rw [rowOrder_perm l |>.length_eq, List.length_range]

theorem rowOrder_lt (l : Layer) : ∀ i ∈ rowOrder l, i < l.rows := by
  intro i hi
  have hmem : i ∈ List.range l.rows := (rowOrder_perm l).mem_iff.mp hi
  simpa using hmem

/-- `rowOrder` 的相邻两项按 `rowKey` 非降。 -/
theorem rowOrder_pairwise (l : Layer) :
    List.Pairwise (fun i j => RowKeyLe (rowKey l i) (rowKey l j))
      (rowOrder l) := by
  unfold rowOrder
  have hp := List.pairwise_mergeSort
    (le := fun i j => rowKeyLeBool (rowKey l i) (rowKey l j))
    (fun a b c hab hbc => rowKeyLeBool_trans _ _ _ hab hbc)
    (fun a b => rowKeyLeBool_total _ _) (List.range l.rows)
  exact List.Pairwise.imp
    (fun {i j} h => (rowKeyLeBool_eq_true_iff (rowKey l i) (rowKey l j)).mp h) hp

/-- 映射成行键后仍逐对非降。 -/
theorem rowOrder_keys_pairwise (l : Layer) :
    List.Pairwise RowKeyLe ((rowOrder l).map (rowKey l)) := by
  exact (rowOrder_pairwise l).map (rowKey l) (fun _ _ h => h)

/-- 按 `rowOrder` 重排一层：权重、偏置、scale 同步换行。 -/
def sortLayer (l : Layer) : Layer where
  rows := l.rows
  cols := l.cols
  w := (rowOrder l).map (fun i => l.w.getD i [])
  b := (rowOrder l).map (fun i => l.b.getD i .Unknown)
  s := (rowOrder l).map (fun i => l.s.getD i 1)

/-- 排序后第 `k` 行的行键就是原层按 `rowOrder` 取到的行键。 -/
theorem sortLayer_rowKey (l : Layer) (k : Nat) (hk : k < l.rows) :
    rowKey (sortLayer l) k =
      rowKey l ((rowOrder l).getD k 0) := by
  have hk' : k < (rowOrder l).length := by simpa [rowOrder_length l] using hk
  unfold rowKey sortLayer
  simp only
  rw [getD_map_of_lt (fun i => l.w.getD i []) (rowOrder l) hk' 0 [],
    getD_map_of_lt (fun i => l.b.getD i .Unknown) (rowOrder l) hk' 0 .Unknown]

/-- **行序规范形**：按 `rowOrder` 重排后的层满足 `SortedRowKeys`。 -/
theorem sortLayer_sorted (l : Layer) : SortedRowKeys (sortLayer l) := by
  intro r hr
  have hr0 : r + 1 < l.rows := by simpa [sortLayer] using hr
  have hr' : r + 1 < (rowOrder l).length := by
    simpa [rowOrder_length l] using hr0
  have hlenMap : r + 1 < ((rowOrder l).map (rowKey l)).length := by
    simpa [List.length_map] using hr'
  have hrel := (List.pairwise_iff_getElem.mp (rowOrder_keys_pairwise l))
    r (r + 1) (by omega) hlenMap (by omega)
  simp only [List.getElem_map] at hrel
  rw [sortLayer_rowKey l r (by omega), sortLayer_rowKey l (r + 1) hr0]
  rw [getD_eq_getElem_of_lt (l := rowOrder l) 0 (by omega),
    getD_eq_getElem_of_lt (l := rowOrder l) 0 hr']
  exact hrel

/-- 把 `range rows` 排成 `rowOrder` 的具体相邻换位序列。 -/
def sortSwaps (l : Layer) : List Nat :=
  GaugeRuleAlg.permSwapsAux (rowOrder l) (List.range l.rows)

/-- `sortLayer` 恰好由 `sortSwaps` 的整行相邻换位得到。 -/
theorem sortLayer_eq_applySwaps (l : Layer) (h : LayerShaped l) :
    sortLayer l = l.applySwaps (sortSwaps l) := by
  have hperm : (rowOrder l).Perm (List.range l.rows) := rowOrder_perm l
  have happly : WSP.applySwaps (sortSwaps l) (List.range l.rows) = rowOrder l := by
    unfold sortSwaps
    exact GaugeRuleAlg.permSwapsAux_eq _ _ hperm
  rcases h with ⟨hw, hb, _hrows, hs⟩
  rw [Layer.mk.injEq]
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · simp [sortLayer]
  · simp [sortLayer]
  · simp only [sortLayer, Layer.applySwaps_w]
    rw [GaugeRuleBridge.applySwaps_eq_map_getD_w, hw, happly]
  · simp only [sortLayer, Layer.applySwaps_b]
    rw [GaugeRuleBridge.applySwaps_eq_map_getD_b, hb, happly]
  · simp only [sortLayer, Layer.applySwaps_s]
    rw [GaugeRuleBridge.applySwaps_eq_map_getD_s, hs, happly]

/-- 整段取反保持层形状。 -/
theorem applyNegs_shaped (idxs : List Nat) (l : Layer) (h : LayerShaped l) :
    LayerShaped (l.applyNegs idxs) := by
  induction idxs generalizing l with
  | nil => simpa using h
  | cons i is ih =>
      rw [Layer.applyNegs_cons]
      exact ih (l.negateRowAt i) (Layer.negateRowAt_shaped l i h)

/-- 存在一条具体的相邻换位序列，把该层行序排成 `SortedRowKeys`。 -/
theorem exists_applySwaps_sorted (l : Layer) (h : LayerShaped l) :
    ∃ swaps : List Nat, SortedRowKeys (l.applySwaps swaps) := by
  refine ⟨sortSwaps l, ?_⟩
  rw [← sortLayer_eq_applySwaps l h]
  exact sortLayer_sorted l

/-- 一层取反规则表执行后，层表的精确形状。 -/
theorem applyRules_negateRulesFor_layers
    (pre post : List Layer) (l L1 : Layer) (k : Nat)
    (hlen : pre.length = k) :
    (applyRules (negateRulesFor l k)
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers =
      pre ++ l.applyNegs (negateRows l) ::
        L1.applyColNegs (negateRows l) :: post := by
  unfold negateRulesFor applyRules
  rw [GaugeRuleNet.foldl_negateRules_layers]
  simpa [hlen] using
    GaugeRuleNet.fold_negateRowAt_prefix_exact pre post l L1 (negateRows l)

/-- 一层完整结构规则表（先取反、再按 `swaps` 换位）执行后，目标层就是
    `(l.applyNegs (negateRows l)).applySwaps swaps`。 -/
theorem applyRules_structuralRulesFor_target
    (pre post : List Layer) (l L1 : Layer) (k : Nat) (swaps : List Nat)
    (hlen : pre.length = k) :
    (applyRules (structuralRulesFor l k swaps)
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers[pre.length]? =
      some ((l.applyNegs (negateRows l)).applySwaps swaps) := by
  have hneg := applyRules_negateRulesFor_layers pre post l L1 k hlen
  have hswap : (applyRules
      (swaps.map (fun row => GaugeRule.swapAdjacentRow k row))
      (applyRules (negateRulesFor l k) (⟨pre ++ l :: L1 :: post⟩ : Net))).layers =
      pre ++ (l.applyNegs (negateRows l)).applySwaps swaps ::
        (L1.applyColNegs (negateRows l)).applyColSwaps swaps :: post := by
    unfold applyRules at hneg ⊢
    rw [GaugeRuleNet.foldl_swapRules_layers]
    rw [hneg]
    simpa [hlen] using GaugeRuleNet.fold_swapAdjacentRowAt_prefix_exact
      pre post (l.applyNegs (negateRows l)) (L1.applyColNegs (negateRows l)) swaps
  unfold structuralRulesFor
  rw [applyRules_append]
  rw [hswap]
  rw [GaugeRuleNet.getElem?_append_cons]

/-- **带取反的行序规范形**：先取反、再按 `sortSwaps` 换位后的层满足
    `SortedRowKeys`。 -/
theorem sorted_applyNegs_sortSwaps
    (l : Layer) (h : LayerShaped l) :
    SortedRowKeys
      ((l.applyNegs (negateRows l)).applySwaps
        (sortSwaps (l.applyNegs (negateRows l)))) := by
  rw [← sortLayer_eq_applySwaps (l.applyNegs (negateRows l))
    (applyNegs_shaped (negateRows l) l h)]
  exact sortLayer_sorted _

/-- **单层结构块的规范形**：取反 + `sortSwaps` 后，目标层就是 `sortLayer`，
    且满足 `SortedRowKeys`。 -/
theorem structuralRulesFor_target_sorted
    (pre post : List Layer) (l L1 : Layer) (k : Nat)
    (hlen : pre.length = k) (h : LayerShaped l) :
    (applyRules
      (structuralRulesFor l k (sortSwaps (l.applyNegs (negateRows l))))
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers[pre.length]? =
        some (sortLayer (l.applyNegs (negateRows l))) ∧
      SortedRowKeys (sortLayer (l.applyNegs (negateRows l))) := by
  constructor
  · rw [applyRules_structuralRulesFor_target pre post l L1 k
      (sortSwaps (l.applyNegs (negateRows l))) hlen]
    rw [sortLayer_eq_applySwaps (l.applyNegs (negateRows l))
      (applyNegs_shaped (negateRows l) l h)]
  · exact sortLayer_sorted _

end StateSearch
end GaugeSearch
end WSP
end TritFormal
