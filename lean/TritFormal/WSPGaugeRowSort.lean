import Init.Data.List.Sort.Impl
import TritFormal.WSPCanonicalStateSearch
import TritFormal.WSPCanonicalNetKey
import TritFormal.WSPGaugeRuleAlg
import TritFormal.WSPGaugeRuleSafeNormalize
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeRowNet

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
  rw [SortedRowKeys]
  apply List.pairwise_iff_getElem.mpr
  intro i j hi hj hij
  simp only [sortLayer, List.length_range] at hi hj
  have hi0 : i < l.rows := hi
  have hj0 : j < l.rows := hj
  have hi' : i < (rowOrder l).length := by
    simpa [rowOrder_length l] using hi0
  have hj' : j < (rowOrder l).length := by
    simpa [rowOrder_length l] using hj0
  have hlenMap : j < ((rowOrder l).map (rowKey l)).length := by
    simpa [List.length_map] using hj'
  have hrel := (List.pairwise_iff_getElem.mp (rowOrder_keys_pairwise l))
    i j (by omega) hlenMap hij
  simp only [List.getElem_map] at hrel
  rw [List.getElem_range (by simpa [sortLayer] using hi),
    List.getElem_range (by simpa [sortLayer] using hj)]
  rw [sortLayer_rowKey l i hi0, sortLayer_rowKey l j hj0]
  rw [getD_eq_getElem_of_lt (l := rowOrder l) 0 (by omega),
    getD_eq_getElem_of_lt (l := rowOrder l) 0 hj']
  exact hrel

/-- 把 `range rows` 排成 `rowOrder` 的具体相邻换位序列。 -/
def sortSwaps (l : Layer) : List Nat :=
  GaugeRuleAlg.permSwapsAux (rowOrder l) (List.range l.rows)

/-- `sortSwaps` 的每个换位下标都在行范围内。 -/
theorem sortSwaps_lt (l : Layer) : ∀ i ∈ sortSwaps l, i < l.rows := by
  intro i hi
  have := GaugeRuleAlg.permSwapsAux_swaps_lt (rowOrder l) (List.range l.rows)
    (rowOrder_perm l) i hi
  simpa using this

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

/-- 一层完整结构规则表执行后的**整张层表**：目标层与下一层都被精确改写，
    其余层原样保留。 -/
theorem applyRules_structuralRulesFor_layers
    (pre post : List Layer) (l L1 : Layer) (k : Nat) (swaps : List Nat)
    (hlen : pre.length = k) :
    (applyRules (structuralRulesFor l k swaps)
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers =
      pre ++ (l.applyNegs (negateRows l)).applySwaps swaps ::
        (L1.applyColNegs (negateRows l)).applyColSwaps swaps :: post := by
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
  exact hswap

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

/-- 下标表驱动的整行换位是列表排列。 -/
theorem applySwaps_perm {α : Type} (idxs : List Nat) (l : List α) :
    (WSP.applySwaps idxs l).Perm l := by
  induction idxs generalizing l with
  | nil => exact List.Perm.refl l
  | cons i is ih =>
      rw [WSP.applySwaps_cons]
      exact (ih (swapTwoAt i l)).trans (swapTwoAt_perm i l)

/-- 跨层的等行键 ⇒ 权重与偏置逐位相同。 -/
theorem rowKey_eq_w_b_cross {l l' : Layer} {i j : Nat}
    (h : rowKey l i = rowKey l' j) :
    l.w.getD i [] = l'.w.getD j [] ∧
      l.b.getD i .Unknown = l'.b.getD j .Unknown := by
  unfold rowKey at h
  have hlen : ((l.w.getD i []).map Trit.toInt).length =
      ((l'.w.getD j []).map Trit.toInt).length := by
    have hlen' : ((l.w.getD i []).map Trit.toInt).length + 1 =
        ((l'.w.getD j []).map Trit.toInt).length + 1 := by
      simpa [List.length_append] using congrArg List.length h
    omega
  obtain ⟨hprefix, htail⟩ := List.append_inj h hlen
  constructor
  · exact CanonicalKey.map_toInt_inj hprefix
  · have hb : (l.b.getD i .Unknown).toInt = (l'.b.getD j .Unknown).toInt := by
      simpa using htail
    exact Trit.toInt_inj _ _ hb

/-- 一层的行键表（按行号升序）。 -/
def rowKeys (l : Layer) : List (List Int) :=
  (List.range l.rows).map (rowKey l)

/-- 只含权重行与偏置的行表；行键由它逐行编码而来。 -/
def wbRows (l : Layer) : List (List Trit × Trit) :=
  (List.range l.rows).map (fun i => (l.w.getD i [], l.b.getD i .Unknown))

theorem rowKeys_eq_map_wbRows (l : Layer) :
    rowKeys l = (wbRows l).map
      (fun p => p.1.map Trit.toInt ++ [p.2.toInt]) := by
  simp [rowKeys, wbRows, rowKey, List.map_map, Function.comp_def]

/-- `SortedRowKeys` 等价于行键表逐对非降。 -/
theorem rowKeys_sorted {l : Layer} (h : SortedRowKeys l) :
    List.Pairwise RowKeyLe (rowKeys l) := by
  exact (List.pairwise_map (f := rowKey l) (R := RowKeyLe)).mpr h

/-- 整行换位保持 `s` 的均匀性。 -/
theorem applySwaps_uniform (l : Layer) (idxs : List Nat)
    (h : LayerUniformScale 1 l) :
    LayerUniformScale 1 (l.applySwaps idxs) := by
  induction idxs generalizing l with
  | nil => exact h
  | cons i is ih =>
      rw [Layer.applySwaps_cons]
      exact ih (l.swapRowsAtAdj i) (Layer.swapRowsAtAdj_uniform i h)

/-- 整行换位保持层形状。 -/
theorem applySwaps_shaped (l : Layer) (idxs : List Nat)
    (h : LayerShaped l) :
    LayerShaped (l.applySwaps idxs) := by
  induction idxs generalizing l with
  | nil => exact h
  | cons i is ih =>
      rw [Layer.applySwaps_cons]
      exact ih (l.swapRowsAtAdj i) (Layer.swapRowsAtAdj_shaped l i h)

theorem rowKey_eq_w_b (l : Layer) {i j : Nat}
    (h : rowKey l i = rowKey l j) :
    l.w.getD i [] = l.w.getD j [] ∧
      l.b.getD i .Unknown = l.b.getD j .Unknown := by
  unfold rowKey at h
  have hlen : ((l.w.getD i []).map Trit.toInt).length =
      ((l.w.getD j []).map Trit.toInt).length := by
    have hlen' : ((l.w.getD i []).map Trit.toInt).length + 1 =
        ((l.w.getD j []).map Trit.toInt).length + 1 := by
      simpa [List.length_append] using congrArg List.length h
    omega
  obtain ⟨hprefix, htail⟩ := List.append_inj h hlen
  constructor
  · exact CanonicalKey.map_toInt_inj hprefix
  · have hb : (l.b.getD i .Unknown).toInt = (l.b.getD j .Unknown).toInt := by
      simpa using htail
    exact Trit.toInt_inj _ _ hb

/-- `replicate` 的界内/界外 `getD` 都返回默认值。 -/
theorem getD_replicate (n i : Nat) (a : Rat) :
    (List.replicate n a).getD i a = a := by
  rw [List.getD_eq_getElem?_getD]
  by_cases h : i < n
  · rw [List.getElem?_eq_getElem (by simpa using h), List.getElem_replicate]
    rfl
  · rw [List.getElem?_eq_none (by simpa using Nat.le_of_not_lt h)]
    rfl

/-- 均匀 scale 下，跨层的等行键也给出 `s` 同一。 -/
theorem rowKey_eq_row_cross {l l' : Layer}
    (hscale : LayerUniformScale 1 l)
    (hscale' : LayerUniformScale 1 l')
    {i j : Nat} (h : rowKey l i = rowKey l' j) :
    l.w.getD i [] = l'.w.getD j [] ∧
      l.b.getD i .Unknown = l'.b.getD j .Unknown ∧
      l.s.getD i 1 = l'.s.getD j 1 := by
  have hwb := rowKey_eq_w_b_cross h
  refine ⟨hwb.1, hwb.2, ?_⟩
  unfold LayerUniformScale at hscale hscale'
  rw [hscale, hscale', getD_replicate, getD_replicate]

/-- 均匀 scale 下，等行键的两行在 `w` / `b` / `s` 上完全同一。 -/
theorem rowKey_eq_row (l : Layer) (hscale : LayerUniformScale 1 l)
    {i j : Nat} (h : rowKey l i = rowKey l j) :
    l.w.getD i [] = l.w.getD j [] ∧
      l.b.getD i .Unknown = l.b.getD j .Unknown ∧
      l.s.getD i 1 = l.s.getD j 1 := by
  rcases rowKey_eq_w_b l h with ⟨hw, hb⟩
  refine ⟨hw, hb, ?_⟩
  unfold LayerUniformScale at hscale
  rw [hscale, getD_replicate, getD_replicate]

/-- `wbRows` 的逐行 `(w,b)` 在整行换位下按同一排列重排。 -/
theorem map_getD_applySwaps_pair (w : List (List Trit)) (b : List Trit)
    (idxs : List Nat) {n : Nat} (hw : w.length = n) (hb : b.length = n) :
    (List.range n).map (fun i =>
      ((WSP.applySwaps idxs w).getD i [], (WSP.applySwaps idxs b).getD i .Unknown))
    = (WSP.applySwaps idxs (List.range n)).map
        (fun i => (w.getD i [], b.getD i .Unknown)) := by
  rw [GaugeRuleBridge.applySwaps_eq_map_getD_w,
    GaugeRuleBridge.applySwaps_eq_map_getD_b, hw, hb]
  apply List.ext_getElem
  · simp [GaugeRuleBridge.applySwaps_length]
  · intro i hi1 hi2
    have hi : i < (WSP.applySwaps idxs (List.range n)).length := by
      simpa [GaugeRuleBridge.applySwaps_length] using hi1
    simp only [List.getElem_map, List.getElem_range]
    rw [getD_map_of_lt (fun i => w.getD i []) _ hi 0 [],
      getD_map_of_lt (fun i => b.getD i .Unknown) _ hi 0 .Unknown]
    simp [List.getElem?_eq_getElem hi]

/-- 整行换位后的 `wbRows` 正是原 `wbRows` 的同一换位排列。 -/
theorem wbRows_applySwaps (l : Layer) (idxs : List Nat)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows) :
    wbRows (l.applySwaps idxs) = WSP.applySwaps idxs (wbRows l) := by
  unfold wbRows
  rw [Layer.applySwaps_rows, Layer.applySwaps_w, Layer.applySwaps_b,
    GaugeRuleBridge.applySwaps_map]
  exact map_getD_applySwaps_pair l.w l.b idxs hw hb

/-- 整行换位后的行键表是原行键表的排列。 -/
theorem rowKeys_applySwaps_perm (l : Layer) (idxs : List Nat)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows) :
    (rowKeys (l.applySwaps idxs)).Perm (rowKeys l) := by
  rw [rowKeys_eq_map_wbRows, rowKeys_eq_map_wbRows,
    wbRows_applySwaps l idxs hw hb]
  exact (applySwaps_perm idxs (wbRows l)).map _

/-- `sortLayer` 的行键表就是 `rowOrder` 取出的原行键表。 -/
theorem rowKeys_sortLayer (l : Layer) :
    rowKeys (sortLayer l) = (rowOrder l).map (rowKey l) := by
  unfold rowKeys
  rw [show (sortLayer l).rows = l.rows by rfl]
  apply List.ext_getElem
  · simp [rowOrder_length]
  · intro i hi1 hi2
    rw [List.getElem_map, List.getElem_map]
    simp only [List.getElem_range]
    rw [sortLayer_rowKey l i (by simpa using hi1)]
    congr 1
    exact getD_eq_getElem_of_lt (l := rowOrder l) 0
      (by simpa [rowOrder_length] using hi1)

/-- `sortLayer` 的行键表是原行键表的排列。 -/
theorem rowKeys_sortLayer_perm (l : Layer) :
    (rowKeys (sortLayer l)).Perm (rowKeys l) := by
  rw [rowKeys_sortLayer]
  have h := (rowOrder_perm l).map (rowKey l)
  simpa [rowKeys] using h

/-- 行键表相同、形状一致且 scale 均匀时，两层相等。 -/
theorem layer_eq_of_rowKeys_eq {l l' : Layer}
    (hshape : LayerShaped l) (hshape' : LayerShaped l')
    (hrows : l'.rows = l.rows) (hcols : l'.cols = l.cols)
    (huniform : LayerUniformScale 1 l)
    (huniform' : LayerUniformScale 1 l')
    (hkeys : rowKeys l' = rowKeys l) : l' = l := by
  have hwlen : l'.w.length = l.w.length := by
    rw [hshape'.1, hshape.1, hrows]
  have hblen : l'.b.length = l.b.length := by
    rw [hshape'.2.1, hshape.2.1, hrows]
  have hk (i : Nat) (hi : i < l'.rows) : rowKey l' i = rowKey l i := by
    have hi' : i < (rowKeys l').length := by simpa [rowKeys] using hi
    have := List.getElem_of_eq hkeys hi'
    simpa [rowKeys, List.getElem_map, List.getElem_range] using this
  have hw : l'.w = l.w := by
    apply List.ext_getElem hwlen
    intro i hi1 hi2
    have hi : i < l'.rows := by simpa [hshape'.1] using hi1
    have hrow := rowKey_eq_row_cross huniform' huniform (hk i hi)
    rw [← getD_eq_getElem_of_lt _ hi1, ← getD_eq_getElem_of_lt _ hi2]
    exact hrow.1
  have hb : l'.b = l.b := by
    apply List.ext_getElem hblen
    intro i hi1 hi2
    have hi : i < l'.rows := by simpa [hshape'.2.1] using hi1
    have hrow := rowKey_eq_row_cross huniform' huniform (hk i hi)
    rw [← getD_eq_getElem_of_lt _ hi1, ← getD_eq_getElem_of_lt _ hi2]
    exact hrow.2.1
  have hs : l'.s = l.s := by
    rw [huniform', huniform, hrows]
  rw [TritFormal.WSP.Layer.mk.injEq]
  exact ⟨hrows, hcols, hw, hb, hs⟩

/-- `range length` 上的 `getD` 还原整个列表。 -/
theorem range_map_getD {α : Type} (l : List α) (d : α) :
    (List.range l.length).map (fun i => l.getD i d) = l := by
  induction l with
  | nil => rfl
  | cons a t ih =>
      rw [List.length_cons, List.range_succ_eq_map]
      simp only [List.map_cons, List.getD_cons_zero]
      rw [List.map_map]
      have hcomp : ((fun i => (a :: t).getD i d) ∘ Nat.succ) =
          fun i => t.getD i d := by
        funext i
        simp [Function.comp]
      rw [hcomp, ih]

/-- 长度已知时，用 `range` 上的 `getD` 还原列表。 -/
theorem map_getD_range_of_length {α : Type} {l : List α} {n : Nat}
    (h : l.length = n) (d : α) :
    (List.range n).map (fun i => l.getD i d) = l := by
  rw [← h]
  exact range_map_getD l d

/-- 已排序的层再排序，`rowOrder` 就是恒等排列。 -/
theorem rowOrder_sortLayer (l : Layer) :
    rowOrder (sortLayer l) = List.range l.rows := by
  unfold rowOrder
  apply List.mergeSort_of_pairwise
  have hs : List.Pairwise (fun i j => RowKeyLe (rowKey (sortLayer l) i)
      (rowKey (sortLayer l) j)) (List.range (sortLayer l).rows) := by
    simpa [SortedRowKeys] using sortLayer_sorted l
  simpa [sortLayer] using
    (List.Pairwise.imp (fun {a b} hab =>
      (rowKeyLeBool_eq_true_iff (rowKey (sortLayer l) a)
        (rowKey (sortLayer l) b)).mpr hab) hs)

/-- 排序保持层形状。 -/
theorem sortLayer_shaped (l : Layer) (h : LayerShaped l) :
    LayerShaped (sortLayer l) := by
  rcases h with ⟨hw, hb, hrows, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · simp [sortLayer, rowOrder_length]
  · simp [sortLayer, rowOrder_length]
  · intro row hrow
    simp only [sortLayer, List.mem_map] at hrow
    rcases hrow with ⟨i, hi, rfl⟩
    have hi' : i < l.rows := rowOrder_lt l i hi
    rw [getD_eq_getElem_of_lt (l := l.w) [] (by omega)]
    exact hrows _ (List.getElem_mem (by omega))
  · simp [sortLayer, rowOrder_length]

/-- 已排序层的 `rowOrder` 就是恒等排列。 -/
theorem rowOrder_eq_range_of_sorted (l : Layer) (h : SortedRowKeys l) :
    rowOrder l = List.range l.rows := by
  unfold rowOrder
  apply List.mergeSort_of_pairwise
  exact List.Pairwise.imp (fun {a b} hab =>
    (rowKeyLeBool_eq_true_iff (rowKey l a) (rowKey l b)).mpr hab) h

/-- 形状良好且已排序的层就是自己的行序规范形。 -/
theorem sortLayer_eq_self_of_sorted (l : Layer) (hshape : LayerShaped l)
    (hsort : SortedRowKeys l) : sortLayer l = l := by
  have hord := rowOrder_eq_range_of_sorted l hsort
  rcases l with ⟨rows, cols, w, b, s⟩
  rcases hshape with ⟨hw, hb, _hrows, hs⟩
  simp only [sortLayer] at hord ⊢
  rw [hord, TritFormal.WSP.Layer.mk.injEq]
  refine ⟨rfl, rfl, ?_, ?_, ?_⟩
  · rw [map_getD_range_of_length hw]
  · rw [map_getD_range_of_length hb]
  · rw [map_getD_range_of_length hs]

/-- 整行取反不改行数。 -/
theorem applyNegs_rows (idxs : List Nat) (l : Layer) :
    (l.applyNegs idxs).rows = l.rows := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih => rw [Layer.applyNegs_cons, ih]; rfl

/-- 整行取反不改 `s`。 -/
theorem applyNegs_s (idxs : List Nat) (l : Layer) :
    (l.applyNegs idxs).s = l.s := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih => rw [Layer.applyNegs_cons, ih]; rfl

/-- 均匀 scale 经排序后仍是均匀 scale。 -/
theorem sortLayer_uniform (l : Layer) (h : LayerUniformScale 1 l) :
    LayerUniformScale 1 (sortLayer l) := by
  unfold LayerUniformScale at h ⊢
  simp only [sortLayer]
  rw [h]
  have hmap : (fun (i : Nat) => (List.replicate l.rows (1 : Rat)).getD i 1) =
      fun _ => (1 : Rat) := by
    funext i
    rw [getD_replicate]
  rw [hmap, List.map_const', rowOrder_length]

/-- **排序唯一性**：均匀 scale 下，任何把行排成 `SortedRowKeys` 的整行换位
结果都等于 `sortLayer`。这正对应 Rust `normalize_rules` 的冒泡结果与 Lean
`mergeSort` 排序结果的一致性。 -/
theorem applySwaps_eq_sortLayer_of_sorted (l : Layer) (sw : List Nat)
    (hshape : LayerShaped l) (huniform : LayerUniformScale 1 l)
    (hsorted : SortedRowKeys (l.applySwaps sw)) :
    l.applySwaps sw = sortLayer l := by
  have hshape' := applySwaps_shaped l sw hshape
  have huniform' := applySwaps_uniform l sw huniform
  have hkeysperm : (rowKeys (l.applySwaps sw)).Perm (rowKeys (sortLayer l)) :=
    (rowKeys_applySwaps_perm l sw hshape.1 hshape.2.1).trans
      (rowKeys_sortLayer_perm l).symm
  have hkeys : rowKeys (l.applySwaps sw) = rowKeys (sortLayer l) :=
    List.Perm.eq_of_pairwise
      (fun a b _ _ hab hba => rowKeyLe_antisymm hab hba)
      (rowKeys_sorted hsorted) (rowKeys_sorted (sortLayer_sorted l)) hkeysperm
  refine layer_eq_of_rowKeys_eq (l := sortLayer l) (l' := l.applySwaps sw)
    (sortLayer_shaped l hshape) hshape' ?_ ?_
    (sortLayer_uniform l huniform) huniform' hkeys
  · simp [Layer.applySwaps_rows, sortLayer]
  · simp [Layer.applySwaps_cols, sortLayer]

/-- 整行取反不改 `s`，所以保持均匀 scale。 -/
theorem applyNegs_uniform (l : Layer) (rows : List Nat)
    (h : LayerUniformScale 1 l) :
    LayerUniformScale 1 (l.applyNegs rows) := by
  unfold LayerUniformScale at h ⊢
  rw [applyNegs_s, applyNegs_rows, h]

/-- **整层规范化块的精确目标**：先把该层所有 scale 置 1，再取反、按
`sortSwaps` 换位，目标层正好是 `sortLayer (unitScaleLayer l).applyNegs ...`，
且满足行序规范形与均匀 scale。 -/
theorem normalizeLayer_target_sorted (pre post : List Layer) (l L1 : Layer)
    (h : LayerShaped l) :
    (applyRules
      ([scaleRulesUpTo pre.length l.rows] ++
        structuralRulesFor (unitScaleLayer l) pre.length
          (sortSwaps ((unitScaleLayer l).applyNegs
            (negateRows (unitScaleLayer l)))))
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers[pre.length]? =
        some (sortLayer ((unitScaleLayer l).applyNegs
          (negateRows (unitScaleLayer l)))) ∧
      SortedRowKeys (sortLayer ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l)))) ∧
      LayerUniformScale 1 (sortLayer ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l)))) := by
  have hs : l.s.length = l.rows := h.2.2.2
  have hshape0 : LayerShaped (unitScaleLayer l) := by
    rw [← setScalesOneLayer_eq_unitScale l hs]
    exact GaugeRuleSafe.setScalesOneLayer_shaped l l.rows h
  have hscale : (applyRules [scaleRulesUpTo pre.length l.rows]
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers =
      pre ++ unitScaleLayer l :: L1 :: post := by
    simpa [applyRules] using congrArg (fun n : Net => n.layers)
      (scaleRulesUpTo_eq_unitScale pre (L1 :: post) l hs)
  have hscaleNet : applyRules [scaleRulesUpTo pre.length l.rows]
      (⟨pre ++ l :: L1 :: post⟩ : Net) =
      (⟨pre ++ unitScaleLayer l :: L1 :: post⟩ : Net) := by
    rw [TritFormal.WSP.Net.mk.injEq]
    exact hscale
  have hstruct := structuralRulesFor_target_sorted pre post (unitScaleLayer l) L1
    pre.length rfl hshape0
  refine ⟨?_, hstruct.2, ?_⟩
  · rw [applyRules_append, hscaleNet]
    exact hstruct.1
  · apply sortLayer_uniform
    apply applyNegs_uniform
    exact unitScaleLayer_uniform l

/-- 先置 1 再生成结构规则表，与直接按原层生成相同（行键不看 `s`）。 -/
theorem structuralRulesFor_unitScale (l : Layer) (h : l.s.length = l.rows)
    (k : Nat) (swaps : List Nat) :
    structuralRulesFor (unitScaleLayer l) k swaps = structuralRulesFor l k swaps := by
  rw [← setScalesOneLayer_eq_unitScale l h]
  exact GaugeRuleSafe.structuralRulesFor_setScalesOneLayer l l.rows k swaps

/-- **一层 normalize 步骤**：整层规则表（scale 到 1 + 取反 + `sortSwaps`）
既 `RulesSafeL`，又保持整网前向输出。 -/
theorem normalizeLayerStep_safe_forward (pre post : List Layer) (l L1 : Layer)
    (x : List Trit) (hstack : GaugeRuleSafe.StackShaped (pre ++ l :: L1 :: post)) :
    GaugeRuleSafe.RulesSafeL
      ([scaleRulesUpTo pre.length l.rows] ++
        structuralRulesFor (unitScaleLayer l) pre.length
          (sortSwaps ((unitScaleLayer l).applyNegs
            (negateRows (unitScaleLayer l)))))
      (pre ++ l :: L1 :: post) x ∧
      (applyRules
        ([scaleRulesUpTo pre.length l.rows] ++
          structuralRulesFor (unitScaleLayer l) pre.length
            (sortSwaps ((unitScaleLayer l).applyNegs
              (negateRows (unitScaleLayer l)))))
        (⟨pre ++ l :: L1 :: post⟩ : Net)).forward x =
        (⟨pre ++ l :: L1 :: post⟩ : Net).forward x := by
  have hstate := GaugeRuleSafe.stackShaped_stateShaped _ hstack
  have hl : LayerShaped l := hstate l (by simp)
  have hs : l.s.length = l.rows := hl.2.2.2
  have hbound : ∀ i ∈ sortSwaps ((unitScaleLayer l).applyNegs
      (negateRows (unitScaleLayer l))), i < l.rows := by
    intro i hi
    simpa [unitScaleLayer, applyNegs_rows] using
      sortSwaps_lt ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l))) i hi
  have hsafe := (GaugeRuleSafe.normalizeLayer_safeL_stackShaped pre post l L1
    pre.length (sortSwaps ((unitScaleLayer l).applyNegs
      (negateRows (unitScaleLayer l)))) x rfl hstack hbound).1
  have hEq : structuralRulesFor (unitScaleLayer l) pre.length
      (sortSwaps ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l)))) =
      structuralRulesFor l pre.length
        (sortSwaps ((unitScaleLayer l).applyNegs
          (negateRows (unitScaleLayer l)))) :=
    structuralRulesFor_unitScale l hs pre.length _
  rw [hEq]
  refine ⟨hsafe, ?_⟩
  simpa [applyRules] using
    (GaugeRuleSafe.rulesSafeL_forward_eq
      ([scaleRulesUpTo pre.length l.rows] ++
        structuralRulesFor l pre.length
          (sortSwaps ((unitScaleLayer l).applyNegs
            (negateRows (unitScaleLayer l)))))
      (⟨pre ++ l :: L1 :: post⟩ : Net) x hsafe)

/-- 整层规范化块执行后的**整张层表**。 -/
theorem normalizeLayerBlock_layers (pre post : List Layer) (l L1 : Layer)
    (h : LayerShaped l) :
    (applyRules
      ([scaleRulesUpTo pre.length l.rows] ++
        structuralRulesFor (unitScaleLayer l) pre.length
          (sortSwaps ((unitScaleLayer l).applyNegs
            (negateRows (unitScaleLayer l)))))
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers =
      pre ++ sortLayer ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l))) ::
        (L1.applyColNegs (negateRows (unitScaleLayer l))).applyColSwaps
          (sortSwaps ((unitScaleLayer l).applyNegs
            (negateRows (unitScaleLayer l)))) :: post := by
  have hs : l.s.length = l.rows := h.2.2.2
  have hshape0 : LayerShaped (unitScaleLayer l) := by
    rw [← setScalesOneLayer_eq_unitScale l hs]
    exact GaugeRuleSafe.setScalesOneLayer_shaped l l.rows h
  have hscaleNet : applyRules [scaleRulesUpTo pre.length l.rows]
      (⟨pre ++ l :: L1 :: post⟩ : Net) =
      (⟨pre ++ unitScaleLayer l :: L1 :: post⟩ : Net) := by
    rw [TritFormal.WSP.Net.mk.injEq]
    simpa [applyRules] using congrArg (fun n : Net => n.layers)
      (scaleRulesUpTo_eq_unitScale pre (L1 :: post) l hs)
  rw [applyRules_append, hscaleNet]
  rw [applyRules_structuralRulesFor_layers pre post (unitScaleLayer l) L1
    pre.length _ rfl]
  rw [← sortLayer_eq_applySwaps ((unitScaleLayer l).applyNegs
    (negateRows (unitScaleLayer l)))
    (applyNegs_shaped (negateRows (unitScaleLayer l)) (unitScaleLayer l) hshape0)]

/-- **排序幂等**：行序规范形是排序的不动点。 -/
theorem sortLayer_idem (l : Layer) :
    sortLayer (sortLayer l) = sortLayer l := by
  have hord := rowOrder_sortLayer l
  rcases l with ⟨rows, cols, w, b, s⟩
  simp only [sortLayer] at hord
  have hwlen : (List.map (fun i => w.getD i [])
      (rowOrder { rows := rows, cols := cols, w := w, b := b, s := s })).length = rows := by
    simp [rowOrder_length]
  have hblen : (List.map (fun i => b.getD i Ternary.Unknown)
      (rowOrder { rows := rows, cols := cols, w := w, b := b, s := s })).length = rows := by
    simp [rowOrder_length]
  have hslen' : (List.map (fun i => s.getD i 1)
      (rowOrder { rows := rows, cols := cols, w := w, b := b, s := s })).length = rows := by
    simp [rowOrder_length]
  rw [TritFormal.WSP.Layer.mk.injEq]
  refine ⟨rfl, rfl, ?_, ?_, ?_⟩
  · simp only [sortLayer]
    rw [hord, map_getD_range_of_length hwlen]
  · simp only [sortLayer]
    rw [hord, map_getD_range_of_length hblen]
  · simp only [sortLayer]
    rw [hord, map_getD_range_of_length hslen']

/-- 一层 normalize 的冒泡换位序列（基于置 1 后、取反后的当前层）。 -/
def layerNormalizeSwaps (l : Layer) : List Nat :=
  sortSwaps ((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l)))

/-- 一层 normalize 后的目标层。 -/
def layerNormalizeTarget (l : Layer) : Layer :=
  sortLayer ((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l)))

/-- 把排序唯一性接到真实单层 normalize：置 1 + 取反后的层，任意把它排成
`SortedRowKeys` 的整行换位序列，结果都等于 `layerNormalizeTarget`。这覆盖
Rust `normalize_rules` 的冒泡换位结果。 -/
theorem layerNormalize_swaps_eq_target (l : Layer) (sw : List Nat)
    (h : LayerShaped l)
    (hsorted : SortedRowKeys
      (((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l))).applySwaps sw)) :
    (((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l))).applySwaps sw) =
      layerNormalizeTarget l := by
  unfold layerNormalizeTarget
  apply applySwaps_eq_sortLayer_of_sorted
  · exact applyNegs_shaped (negateRows (unitScaleLayer l)) (unitScaleLayer l)
      (unitScaleLayer_shaped l h)
  · exact applyNegs_uniform (unitScaleLayer l)
      (negateRows (unitScaleLayer l)) (unitScaleLayer_uniform l)
  · exact hsorted

/-- 一层 normalize 对下一层的列动作。 -/
def layerNormalizeNext (l L1 : Layer) : Layer :=
  (L1.applyColNegs (negateRows (unitScaleLayer l))).applyColSwaps
    (layerNormalizeSwaps l)

/-- 语义上的逐层 normalize 结果：隐藏层做 scale→取反→排序，输出层只做
scale；下一层同步做列取反与列换位。用“当前层 + 剩余层”递归，剩余列表严格变小。 -/
def normalizeLayersStateful : Layer → List Layer → List Layer
  | l, [] => [unitScaleLayer l]
  | l, L1 :: rest =>
      layerNormalizeTarget l :: normalizeLayersStateful (layerNormalizeNext l L1) rest

/-- 整条层表的语义 normalize。 -/
def normalizeLayers : List Layer → List Layer
  | [] => []
  | l :: rest => normalizeLayersStateful l rest

/-- 状态依赖的规则表：每层的 swaps 由**当前**层（前一层列动作之后）算出，
不再像 `normalizeRuleListRows` 那样使用固定 `struct`。`pre` 是已经处理完的
前缀，规则下标始终是 `pre.length`。 -/
def normalizeRuleListStateful :
    List Layer → Layer → List Layer → List GaugeRule
  | _pre, l, [] => [scaleRulesUpTo _pre.length l.rows]
  | pre, l, L1 :: rest =>
      [scaleRulesUpTo pre.length l.rows] ++
        structuralRulesFor (unitScaleLayer l) pre.length (layerNormalizeSwaps l) ++
        normalizeRuleListStateful (pre ++ [layerNormalizeTarget l])
          (layerNormalizeNext l L1) rest

/-- 从空前缀开始的状态依赖规则表。 -/
def normalizeRulesStateful (pre : List Layer) : List Layer → List GaugeRule
  | [] => []
  | l :: rest => normalizeRuleListStateful pre l rest

/-- 一层规范化目标层满足行序规范形（无形状前提）。 -/
theorem layerNormalizeTarget_sorted (l : Layer) :
    SortedRowKeys (layerNormalizeTarget l) := by
  unfold layerNormalizeTarget
  exact sortLayer_sorted _

/-- 一层规范化目标层的 scale 全为 1（无形状前提）。 -/
theorem layerNormalizeTarget_uniform (l : Layer) :
    LayerUniformScale 1 (layerNormalizeTarget l) := by
  unfold layerNormalizeTarget
  exact sortLayer_uniform _ (applyNegs_uniform _ _ (unitScaleLayer_uniform l))

/-- “除最后一层外都满足行序规范形”。 -/
def SortedExceptLast : List Layer → Prop
  | [] => True
  | [_] => True
  | x :: rest => SortedRowKeys x ∧ SortedExceptLast rest

/-- 语义逐层 normalize 的所有隐藏层都满足行序规范形。 -/
theorem normalizeLayersStateful_sortedExceptLast (l : Layer) (rest : List Layer) :
    SortedExceptLast (normalizeLayersStateful l rest) := by
  induction rest generalizing l with
  | nil => trivial
  | cons L1 rest ih =>
      cases rest with
      | nil =>
          simp only [normalizeLayersStateful, SortedExceptLast]
          exact ⟨layerNormalizeTarget_sorted l, trivial⟩
      | cons L2 rest2 =>
          simp only [normalizeLayersStateful, SortedExceptLast]
          exact ⟨layerNormalizeTarget_sorted l, ih (layerNormalizeNext l L1)⟩

/-- 语义逐层 normalize 的所有层 scale 全为 1（输出层只做 scale）。 -/
theorem normalizeLayersStateful_uniform (l : Layer) (rest : List Layer) :
    ∀ y ∈ normalizeLayersStateful l rest, LayerUniformScale 1 y := by
  induction rest generalizing l with
  | nil =>
      intro y hy
      simp only [normalizeLayersStateful, List.mem_singleton] at hy
      subst y
      exact unitScaleLayer_uniform l
  | cons L1 rest ih =>
      intro y hy
      simp only [normalizeLayersStateful, List.mem_cons] at hy
      rcases hy with rfl | hy
      · exact layerNormalizeTarget_uniform l
      · exact ih (layerNormalizeNext l L1) y hy

/-- 整条层表的语义 normalize：隐藏层有序，所有层 scale 全为 1。 -/
theorem normalizeLayers_sortedExceptLast (L : List Layer) :
    SortedExceptLast (normalizeLayers L) := by
  cases L with
  | nil => trivial
  | cons l rest => exact normalizeLayersStateful_sortedExceptLast l rest

theorem normalizeLayers_uniform (L : List Layer) :
    ∀ y ∈ normalizeLayers L, LayerUniformScale 1 y := by
  cases L with
  | nil => intro y hy; simp [normalizeLayers] at hy
  | cons l rest => exact normalizeLayersStateful_uniform l rest

/-- 整层规范化块执行后仍保持层栈形状（状态依赖规则表递归需要）。 -/
theorem normalizeLayerBlock_stackShaped (pre post : List Layer) (l L1 : Layer)
    (h : GaugeRuleSafe.StackShaped (pre ++ l :: L1 :: post)) :
    GaugeRuleSafe.StackShaped
      (applyRules
        ([scaleRulesUpTo pre.length l.rows] ++
          structuralRulesFor (unitScaleLayer l) pre.length (layerNormalizeSwaps l))
        (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  have hstate := GaugeRuleSafe.stackShaped_stateShaped _ h
  have hl : LayerShaped l := hstate l (by simp)
  have hs : l.s.length = l.rows := hl.2.2.2
  have hbound : ∀ i ∈ layerNormalizeSwaps l, i < l.rows := by
    intro i hi
    simp only [layerNormalizeSwaps] at hi
    simpa [unitScaleLayer, applyNegs_rows] using
      sortSwaps_lt ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l))) i hi
  have hsafe := (GaugeRuleSafe.normalizeLayer_safeL_stackShaped pre post l L1
    pre.length (layerNormalizeSwaps l) [] rfl h hbound).2
  have hEq : structuralRulesFor (unitScaleLayer l) pre.length
      (layerNormalizeSwaps l) =
      structuralRulesFor l pre.length (layerNormalizeSwaps l) :=
    structuralRulesFor_unitScale l hs pre.length _
  simpa [hEq] using hsafe

/-- **状态依赖规则表的精确层结果**：逐层块执行后，层表正好是语义
`normalizeLayersStateful`。 -/
theorem normalizeRuleListStateful_layers (pre : List Layer) (l : Layer)
    (rest : List Layer)
    (h : GaugeRuleSafe.StackShaped (pre ++ l :: rest)) :
    (applyRules (normalizeRuleListStateful pre l rest)
      (⟨pre ++ l :: rest⟩ : Net)).layers =
      pre ++ normalizeLayersStateful l rest := by
  induction rest generalizing pre l with
  | nil =>
      have hstate := GaugeRuleSafe.stackShaped_stateShaped _ h
      have hl : LayerShaped l := hstate l (by simp)
      have hs : l.s.length = l.rows := hl.2.2.2
      simpa [normalizeRuleListStateful, normalizeLayersStateful, applyRules]
        using congrArg (fun n : Net => n.layers)
          (scaleRulesUpTo_eq_unitScale pre [] l hs)
  | cons L1 rest ih =>
      have hstate := GaugeRuleSafe.stackShaped_stateShaped _ h
      have hl : LayerShaped l := hstate l (by simp)
      have hblock := normalizeLayerBlock_layers pre rest l L1 hl
      have hblockNet :
          applyRules
            ([scaleRulesUpTo pre.length l.rows] ++
              structuralRulesFor (unitScaleLayer l) pre.length
                (layerNormalizeSwaps l))
            (⟨pre ++ l :: L1 :: rest⟩ : Net) =
          (⟨pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest⟩ : Net) := by
        rw [TritFormal.WSP.Net.mk.injEq]
        simpa [layerNormalizeTarget, layerNormalizeNext, layerNormalizeSwaps] using hblock
      have hblock' : (applyRules
            ([scaleRulesUpTo pre.length l.rows] ++
              structuralRulesFor (unitScaleLayer l) pre.length
                (layerNormalizeSwaps l))
            (⟨pre ++ l :: L1 :: rest⟩ : Net)).layers =
          pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest := by
        simpa [layerNormalizeTarget, layerNormalizeNext, layerNormalizeSwaps] using hblock
      have hstackBlock : GaugeRuleSafe.StackShaped
          (pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest) := by
        rw [← hblock']
        exact normalizeLayerBlock_stackShaped pre rest l L1 h
      have hassoc : pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest =
          (pre ++ [layerNormalizeTarget l]) ++ layerNormalizeNext l L1 :: rest := by
        simp [List.append_assoc]
      rw [show normalizeRuleListStateful pre l (L1 :: rest) =
          ([scaleRulesUpTo pre.length l.rows] ++
            structuralRulesFor (unitScaleLayer l) pre.length (layerNormalizeSwaps l)) ++
            normalizeRuleListStateful (pre ++ [layerNormalizeTarget l])
              (layerNormalizeNext l L1) rest by rfl]
      rw [applyRules_append, hblockNet, hassoc]
      have hstackBlock' : GaugeRuleSafe.StackShaped
          ((pre ++ [layerNormalizeTarget l]) ++
            layerNormalizeNext l L1 :: rest) := by
        simpa [List.append_assoc] using hstackBlock
      rw [ih (pre ++ [layerNormalizeTarget l]) (layerNormalizeNext l L1) hstackBlock']
      simp [normalizeLayersStateful]

/-- **状态依赖规则表整体安全**：每层块安全，且块后层栈仍形状良好，因此
可以递归接下去。 -/
theorem normalizeRuleListStateful_safeL (pre : List Layer) (l : Layer)
    (rest : List Layer) (x : List Trit)
    (h : GaugeRuleSafe.StackShaped (pre ++ l :: rest)) :
    GaugeRuleSafe.RulesSafeL (normalizeRuleListStateful pre l rest)
      (pre ++ l :: rest) x := by
  induction rest generalizing pre l with
  | nil =>
      have hstate := GaugeRuleSafe.stackShaped_stateShaped _ h
      have hl : LayerShaped l := hstate l (by simp)
      have hs : l.s.length = l.rows := hl.2.2.2
      simp only [normalizeRuleListStateful]
      refine GaugeRuleSafe.rulesSafeL_singleton _ _ x ?_
      simpa using GaugeRuleSafe.scaleRulesUpTo_safe
        (⟨pre ++ [l]⟩ : Net) x pre.length l.rows
  | cons L1 rest ih =>
      have hstate := GaugeRuleSafe.stackShaped_stateShaped _ h
      have hl : LayerShaped l := hstate l (by simp)
      have hblock := normalizeLayerBlock_layers pre rest l L1 hl
      have hblock' : (applyRules
            ([scaleRulesUpTo pre.length l.rows] ++
              structuralRulesFor (unitScaleLayer l) pre.length
                (layerNormalizeSwaps l))
            (⟨pre ++ l :: L1 :: rest⟩ : Net)).layers =
          pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest := by
        simpa [layerNormalizeTarget, layerNormalizeNext, layerNormalizeSwaps] using hblock
      have hstackBlock : GaugeRuleSafe.StackShaped
          (pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest) := by
        rw [← hblock']
        exact normalizeLayerBlock_stackShaped pre rest l L1 h
      have hstackBlock' : GaugeRuleSafe.StackShaped
          ((pre ++ [layerNormalizeTarget l]) ++
            layerNormalizeNext l L1 :: rest) := by
        simpa [List.append_assoc] using hstackBlock
      have hblockSafe : GaugeRuleSafe.RulesSafeL
          ([scaleRulesUpTo pre.length l.rows] ++
            structuralRulesFor (unitScaleLayer l) pre.length
              (layerNormalizeSwaps l))
          (pre ++ l :: L1 :: rest) x := by
        simpa [layerNormalizeSwaps] using
          (normalizeLayerStep_safe_forward pre rest l L1 x h).1
      have htail : GaugeRuleSafe.RulesSafeL
          (normalizeRuleListStateful (pre ++ [layerNormalizeTarget l])
            (layerNormalizeNext l L1) rest)
          (GaugeRuleSafe.ApplyRules
            ([scaleRulesUpTo pre.length l.rows] ++
              structuralRulesFor (unitScaleLayer l) pre.length
                (layerNormalizeSwaps l))
            (pre ++ l :: L1 :: rest)) x := by
        rw [show GaugeRuleSafe.ApplyRules
              ([scaleRulesUpTo pre.length l.rows] ++
                structuralRulesFor (unitScaleLayer l) pre.length
                  (layerNormalizeSwaps l))
              (pre ++ l :: L1 :: rest) =
            pre ++ layerNormalizeTarget l ::
              layerNormalizeNext l L1 :: rest from hblock']
        simpa [List.append_assoc] using
          ih (pre ++ [layerNormalizeTarget l]) (layerNormalizeNext l L1) hstackBlock'
      rw [show normalizeRuleListStateful pre l (L1 :: rest) =
          ([scaleRulesUpTo pre.length l.rows] ++
            structuralRulesFor (unitScaleLayer l) pre.length
              (layerNormalizeSwaps l)) ++
            normalizeRuleListStateful (pre ++ [layerNormalizeTarget l])
              (layerNormalizeNext l L1) rest by rfl]
      exact GaugeRuleSafe.rulesSafeL_append_intro _ _ _ _ hblockSafe htail

/-- 从空前缀开始的整表精确结果。 -/
theorem normalizeRulesStateful_layers (pre : List Layer) (L : List Layer)
    (h : GaugeRuleSafe.StackShaped (pre ++ L)) :
    (applyRules (normalizeRulesStateful pre L)
      (⟨pre ++ L⟩ : Net)).layers = pre ++ normalizeLayers L := by
  cases L with
  | nil => rfl
  | cons l rest =>
      simpa [normalizeRulesStateful, normalizeLayers] using
        normalizeRuleListStateful_layers pre l rest h

/-- 从空前缀开始的整表安全。 -/
theorem normalizeRulesStateful_safeL (pre : List Layer) (L : List Layer)
    (x : List Trit) (h : GaugeRuleSafe.StackShaped (pre ++ L)) :
    GaugeRuleSafe.RulesSafeL (normalizeRulesStateful pre L) (pre ++ L) x := by
  cases L with
  | nil => trivial
  | cons l rest =>
      simpa [normalizeRulesStateful] using
        normalizeRuleListStateful_safeL pre l rest x h

/-- 从空前缀开始的整表保持前向输出。 -/
theorem normalizeRulesStateful_forward_eq (pre : List Layer) (L : List Layer)
    (x : List Trit) (h : GaugeRuleSafe.StackShaped (pre ++ L)) :
    (applyRules (normalizeRulesStateful pre L)
      (⟨pre ++ L⟩ : Net)).forward x = (⟨pre ++ L⟩ : Net).forward x := by
  simpa [applyRules] using
    GaugeRuleSafe.rulesSafeL_forward_eq (normalizeRulesStateful pre L)
      (⟨pre ++ L⟩ : Net) x (normalizeRulesStateful_safeL pre L x h)

/-- Rust `normalize` 的模型：生成状态依赖规则表，按 `normalize_rule` 的左嵌套
`seq` 折成一条规则，再作用到原网。 -/
def normalizeNet (L : List Layer) : Net :=
  (foldSeqRules (normalizeRulesStateful [] L)).apply (⟨L⟩ : Net)

/-- 模型 `normalize` 的层表精确等于语义逐层规范化结果。 -/
theorem normalizeNet_layers (L : List Layer)
    (h : GaugeRuleSafe.StackShaped L) :
    (normalizeNet L).layers = normalizeLayers L := by
  unfold normalizeNet
  rw [foldSeqRules_apply]
  exact normalizeRulesStateful_layers [] L (by simpa using h)

/-- 模型 `normalize` 保持整网前向输出逐位不变。 -/
theorem normalizeNet_forward (L : List Layer) (x : List Trit)
    (h : GaugeRuleSafe.StackShaped L) :
    (normalizeNet L).forward x = (⟨L⟩ : Net).forward x := by
  unfold normalizeNet
  rw [foldSeqRules_apply]
  exact normalizeRulesStateful_forward_eq [] L x (by simpa using h)

/-- 模型 `normalize` 的隐藏层行序规范形与全层 scale 均匀性。 -/
theorem normalizeNet_target_sorted (L : List Layer)
    (h : GaugeRuleSafe.StackShaped L) :
    SortedExceptLast (normalizeNet L).layers ∧
      (∀ y ∈ (normalizeNet L).layers, LayerUniformScale 1 y) := by
  rw [normalizeNet_layers L h]
  exact ⟨normalizeLayers_sortedExceptLast L, normalizeLayers_uniform L⟩

/-- 规则表逐条 `Safe` 时，左嵌套 `seq` 折叠成的单条规则也 `Safe`。这是
`RulesSafeL` 与 Rust `GaugeRule::check` 作用对象之间的桥。 -/
theorem foldl_seq_safe {rs : List GaugeRule} {r : GaugeRule} {L : List Layer}
    {x : List Trit}
    (hr : r.Safe (⟨L⟩ : Net) x)
    (hs : GaugeRuleSafe.RulesSafeL rs (GaugeRuleSafe.ApplyRules [r] L) x) :
    (rs.foldl (fun acc next => GaugeRule.seq acc next) r).Safe
      (⟨L⟩ : Net) x := by
  induction rs generalizing r L with
  | nil => exact hr
  | cons s ss ih =>
      rw [List.foldl_cons]
      rcases hs with ⟨hsSafe, hsTail⟩
      have hseq : (GaugeRule.seq r s).Safe (⟨L⟩ : Net) x := by
        refine ⟨hr, ?_⟩
        simpa [GaugeRuleSafe.ApplyRules, applyRules] using hsSafe
      have htail' : GaugeRuleSafe.RulesSafeL ss
          (GaugeRuleSafe.ApplyRules [GaugeRule.seq r s] L) x := by
        simpa [GaugeRuleSafe.ApplyRules, applyRules, GaugeRule.apply_seq] using hsTail
      exact ih hseq htail'

/-- 整段 `RulesSafeL` ⇒ 折叠后的单条规则 `Safe`。 -/
theorem rulesSafeL_foldSeqRules_safe (rules : List GaugeRule) (L : List Layer)
    (x : List Trit) (h : GaugeRuleSafe.RulesSafeL rules L x) :
    (foldSeqRules rules).Safe (⟨L⟩ : Net) x := by
  cases rules with
  | nil => trivial
  | cons r rs =>
      simp only [foldSeqRules]
      rcases h with ⟨hr, hrs⟩
      exact foldl_seq_safe hr hrs

/-- 模型 `normalize` 折出的单条规则在初始层栈上 `Safe`；对应 Rust
`normalize_rule` 返回规则的 `check`。 -/
theorem normalizeNet_rule_safe (L : List Layer) (x : List Trit)
    (h : GaugeRuleSafe.StackShaped L) :
    (foldSeqRules (normalizeRulesStateful [] L)).Safe (⟨L⟩ : Net) x :=
  rulesSafeL_foldSeqRules_safe _ _ _
    (normalizeRulesStateful_safeL [] L x (by simpa using h))

/-- 状态依赖规则表执行后，输出层表正好是语义 normalize 的结果；因此隐藏层
有序、所有层 scale 全为 1 都可直接继承。 -/
theorem normalizeRulesStateful_target_sorted (L : List Layer)
    (h : GaugeRuleSafe.StackShaped L) :
    SortedExceptLast
        (applyRules (normalizeRulesStateful [] L) (⟨L⟩ : Net)).layers ∧
      (∀ y ∈ (applyRules (normalizeRulesStateful [] L)
        (⟨L⟩ : Net)).layers, LayerUniformScale 1 y) := by
  have hlay : (applyRules (normalizeRulesStateful [] L)
      (⟨L⟩ : Net)).layers = normalizeLayers L := by
    simpa using normalizeRulesStateful_layers [] L (by simpa using h)
  constructor
  · rw [hlay]
    exact normalizeLayers_sortedExceptLast L
  · intro y hy
    rw [hlay] at hy
    exact normalizeLayers_uniform L y hy

end StateSearch
end GaugeSearch
end WSP
end TritFormal


-- @proof-triple positive: applySwaps_eq_sortLayer_of_sorted
-- @proof-triple negative: exists_applySwaps_sorted
-- @proof-triple hardened: normalizeLayerStep_safe_forward
