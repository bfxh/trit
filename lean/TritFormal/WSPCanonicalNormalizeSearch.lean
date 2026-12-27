/-
trit-formal / WSPCanonicalNormalizeSearch.lean

把 `WSPGaugeRowSort` 的 `normalizeLayers` / `normalizeNet` 与
`WSPCanonicalStateSearch` 的 `layerBranches` 搜索接起来：

- `layerNormalizeTarget_shaped` / `layerNormalizeNext_shaped`：归一化单步保 `LayerShaped`；
- `normalizeLayers_stateShaped`：归一化整栈保 `StateShaped`；
- `normalizeLayers_length`：归一化不改变层数；
- `normalizeLayers_layerBranches_min_eq`：在 `normalizeLayers L` 上，
  `layerPathsFrom` 的整键最小值等于 `pathsFrom` 的整键最小值；
- `normalizeNet_layerBranches_min_eq`：把同一结论落到 `(normalizeNet L).layers`；
- `normalizeNet_zipper_chooseFirstMin_stateLayerPaths_state_eq`：归一化输出上，
  过滤与全候选 zipper 的 first-min 选中状态相同；
- `normalizeNet_zipper_chooseFirstMin_filtered_fullNet`：过滤选中网的完整键就是
  全候选 zipper 的最小键；
- `normalizeNet_single_layer_searchMin_ne`：负结果——`normalize` 前后原始层栈的
  搜索最小键不相同（`netKey` 含 `scaleKeys`，归一化把 scale 变成 1；单层
  `s = [2]` 即可反例）。

边界：这里证的是“归一化后的栈仍满足搜索所需形状、归一化输出上的过滤/全候选
搜索等价，且 first-min 选中状态相同”。“选中网 = Rust `canonicalize` 实际返回的
网”仍需要候选两两不同与 Rust 实现的逐行对拍，不在本文件覆盖范围内；
“原始栈与归一化栈最小键相同”已被负结果否定，不应作为待证目标。
-/

import TritFormal.WSPGaugeRowSortNormalize
import TritFormal.WSPCanonicalStateSearchRules
import TritFormal.WSPCanonicalNetZipperKeys
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeRowNet

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace NormalizeSearch

open TritFormal.WSP
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeSearch.NetZipper
open TritFormal.WSP.GaugeChoice
open TritFormal.WSP.GaugeRuleSafe
open TritFormal.WSP.CanonicalKey

/-! ## 1. 归一化单步保形状 -/

theorem layerNormalizeTarget_shaped (l : Layer) (h : LayerShaped l) :
    LayerShaped (layerNormalizeTarget l) := by
  unfold layerNormalizeTarget
  exact sortLayer_shaped _
    (applyNegs_shaped _ _ (unitScaleLayer_shaped l h))

theorem applyNegs_cols (idxs : List Nat) (l : Layer) :
    (l.applyNegs idxs).cols = l.cols := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyNegs_cons, ih]
      rfl

theorem layerNormalizeTarget_rows (l : Layer) :
    (layerNormalizeTarget l).rows = l.rows := by
  unfold layerNormalizeTarget
  simp [sortLayer, unitScaleLayer, GaugeRuleSafe.applyNegs_rows]

theorem layerNormalizeTarget_cols (l : Layer) :
    (layerNormalizeTarget l).cols = l.cols := by
  unfold layerNormalizeTarget
  simp [sortLayer, unitScaleLayer, applyNegs_cols]

theorem layerNormalizeNext_shaped (l L1 : Layer) (h : LayerShaped L1) :
    LayerShaped (layerNormalizeNext l L1) := by
  unfold layerNormalizeNext
  exact Layer.applyColSwaps_shaped _ _
    (Layer.applyColNegs_shaped _ _ h)

/-- 整列取反保持每一行的长度。 -/
theorem applyColNegs_row_length (idxs : List Nat) (l : Layer) {k : Nat}
    (h : ∀ r ∈ l.w, r.length = k) :
    ∀ r ∈ (l.applyColNegs idxs).w, r.length = k := by
  induction idxs generalizing l with
  | nil => simpa using h
  | cons i is ih =>
      rw [Layer.applyColNegs_cons]
      apply ih
      intro r hr
      simp only [Layer.negateColAt, List.mem_map] at hr
      obtain ⟨r0, hr0, rfl⟩ := hr
      rw [List.length_set]
      exact h r0 hr0

/-- 列换位保持每一行的长度。 -/
theorem applyColSwaps_row_length (idxs : List Nat) (l : Layer) {k : Nat}
    (h : ∀ r ∈ l.w, r.length = k) :
    ∀ r ∈ (l.applyColSwaps idxs).w, r.length = k := by
  induction idxs generalizing l with
  | nil => simpa using h
  | cons i is ih =>
      rw [Layer.applyColSwaps_cons]
      apply ih
      intro r hr
      simp only [Layer.swapColsAtAdj, List.mem_map] at hr
      obtain ⟨r0, hr0, rfl⟩ := hr
      rw [CanonicalKey.swapTwoAt_length]
      exact h r0 hr0

theorem Layer.applyColNegs_cols (idxs : List Nat) (l : Layer) :
    (l.applyColNegs idxs).cols = l.cols := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColNegs_cons, ih]
      rfl

theorem Layer.applyColSwaps_cols (idxs : List Nat) (l : Layer) :
    (l.applyColSwaps idxs).cols = l.cols := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColSwaps_cons, ih]
      rfl

/-- 单步归一化产生的左右两层：左层 `target`，右层是列动作后的 `next`。 -/
theorem shape_normalize_next (l L1 : Layer) (hl : LayerShaped l) (_hl1 : LayerShaped L1)
    (h : Shape l L1) :
    Shape (layerNormalizeTarget l) (layerNormalizeNext l L1) := by
  have htarget := layerNormalizeTarget_shaped l hl
  refine ⟨htarget.1, htarget.2.1, ?_⟩
  intro r hr
  have hrows : (layerNormalizeTarget l).rows = l.rows :=
    layerNormalizeTarget_rows l
  rw [hrows]
  have hnext : layerNormalizeNext l L1
      = (L1.applyColNegs (negateRows (unitScaleLayer l))).applyColSwaps
          (layerNormalizeSwaps l) := rfl
  rw [hnext] at hr
  exact applyColSwaps_row_length _ _
    (applyColNegs_row_length _ _ h.2.2) r hr

/-- 递归后右层也会先出 `target`，故 `StackShaped` 需要这一版：
`Shape target_l (target next)`。 -/
theorem shape_normalize_target (l L1 : Layer) (hl : LayerShaped l) (hl1 : LayerShaped L1)
    (h : Shape l L1) :
    Shape (layerNormalizeTarget l)
      (layerNormalizeTarget (layerNormalizeNext l L1)) := by
  have htarget := layerNormalizeTarget_shaped l hl
  refine ⟨htarget.1, htarget.2.1, ?_⟩
  intro r hr
  cases hw : L1.w with
  | nil =>
      have hL1rows : L1.rows = 0 := by
        rw [← hl1.1, hw]
        rfl
      have hnextRows : (layerNormalizeNext l L1).rows = 0 := by
        unfold layerNormalizeNext
        rw [Layer.applyColSwaps_rows, Layer.applyColNegs_rows, hL1rows]
      have htargetRows :
          (layerNormalizeTarget (layerNormalizeNext l L1)).rows = 0 := by
        rw [layerNormalizeTarget_rows, hnextRows]
      have hnt := layerNormalizeTarget_shaped (layerNormalizeNext l L1)
        (layerNormalizeNext_shaped l L1 hl1)
      have hwlen :
          (layerNormalizeTarget (layerNormalizeNext l L1)).w.length = 0 := by
        rw [hnt.1, htargetRows]
      have hwempty :
          (layerNormalizeTarget (layerNormalizeNext l L1)).w = [] :=
        List.eq_nil_of_length_eq_zero hwlen
      simp [hwempty] at hr
  | cons r0 rs =>
      have hk1 : r0.length = l.rows := h.2.2 r0 (by simp [hw])
      have hk2 : r0.length = L1.cols := hl1.2.2.1 r0 (by simp [hw])
      have hcols : (layerNormalizeNext l L1).cols = l.rows := by
        unfold layerNormalizeNext
        rw [Layer.applyColSwaps_cols, Layer.applyColNegs_cols]
        omega
      have hnt := layerNormalizeTarget_shaped (layerNormalizeNext l L1)
        (layerNormalizeNext_shaped l L1 hl1)
      have hrow := hnt.2.2.1 r hr
      rw [layerNormalizeTarget_cols, hcols] at hrow
      rwa [layerNormalizeTarget_rows]

/-- 左层做列动作后仍满足 `Shape`。 -/
theorem shape_applyColNegs_left (idxs : List Nat) {l L1 : Layer}
    (h : Shape l L1) : Shape (l.applyColNegs idxs) L1 := by
  induction idxs generalizing l with
  | nil => simpa using h
  | cons i is ih =>
      rw [Layer.applyColNegs_cons]
      exact ih (shape_negateColAt_right h i)

/-- 左层做列换位后仍满足 `Shape`。 -/
theorem shape_applyColSwaps_left (idxs : List Nat) {l L1 : Layer}
    (h : Shape l L1) : Shape (l.applyColSwaps idxs) L1 := by
  induction idxs generalizing l with
  | nil => simpa using h
  | cons i is ih =>
      rw [Layer.applyColSwaps_cons]
      exact ih (shape_swapColsAtAdj_right h i)

/-! ## 2. 归一化整栈保形状与层数 -/

theorem normalizeLayersStateful_stateShaped (l : Layer) (rest : List Layer)
    (h : StateShaped (l :: rest)) :
    StateShaped (normalizeLayersStateful l rest) := by
  induction rest generalizing l with
  | nil =>
      intro x hx
      simp only [normalizeLayersStateful, List.mem_singleton] at hx
      subst x
      exact unitScaleLayer_shaped l (h l (by simp))
  | cons L1 rest ih =>
      intro x hx
      simp only [normalizeLayersStateful, List.mem_cons] at hx
      rcases hx with rfl | hx
      · exact layerNormalizeTarget_shaped l (h l (by simp))
      · exact ih (l := layerNormalizeNext l L1)
          (fun y hy => by
            simp only [List.mem_cons] at hy
            rcases hy with rfl | hy
            · exact layerNormalizeNext_shaped l L1 (h L1 (by simp))
            · exact h y (by simp [hy]))
          x hx

theorem normalizeLayers_stateShaped (L : List Layer) (h : StateShaped L) :
    StateShaped (normalizeLayers L) := by
  cases L with
  | nil => intro x hx; cases hx
  | cons l rest => exact normalizeLayersStateful_stateShaped l rest h

theorem normalizeLayersStateful_stackShaped (l : Layer) (rest : List Layer)
    (h : StackShaped (l :: rest)) :
    StackShaped (normalizeLayersStateful l rest) := by
  induction rest generalizing l with
  | nil =>
      rw [show normalizeLayersStateful l [] = [unitScaleLayer l] from rfl]
      simpa [StackShaped] using unitScaleLayer_shaped l h
  | cons L1 tail ih =>
      rcases h with ⟨hl, hshape, htail⟩
      cases tail with
      | nil =>
          rw [show normalizeLayersStateful l [L1] =
            layerNormalizeTarget l ::
              [unitScaleLayer (layerNormalizeNext l L1)] by
                simp [normalizeLayersStateful]]
          change LayerShaped (layerNormalizeTarget l) ∧
            Shape (layerNormalizeTarget l)
              (unitScaleLayer (layerNormalizeNext l L1)) ∧
            StackShaped [unitScaleLayer (layerNormalizeNext l L1)]
          refine ⟨layerNormalizeTarget_shaped l hl, ?_, ?_⟩
          · change Shape (layerNormalizeTarget l) (layerNormalizeNext l L1)
            exact shape_normalize_next l L1 hl htail hshape
          · simpa [StackShaped] using
              unitScaleLayer_shaped (layerNormalizeNext l L1)
                (layerNormalizeNext_shaped l L1 htail)
      | cons L2 rest =>
          rw [show normalizeLayersStateful l (L1 :: L2 :: rest) =
            layerNormalizeTarget l ::
              normalizeLayersStateful (layerNormalizeNext l L1) (L2 :: rest) by
                simp [normalizeLayersStateful]]
          change LayerShaped (layerNormalizeTarget l) ∧
            Shape (layerNormalizeTarget l)
              (layerNormalizeTarget (layerNormalizeNext l L1)) ∧
            StackShaped
              (normalizeLayersStateful (layerNormalizeNext l L1) (L2 :: rest))
          rcases htail with ⟨hl1, hshape12, htail2⟩
          refine ⟨layerNormalizeTarget_shaped l hl,
            shape_normalize_target l L1 hl hl1 hshape, ?_⟩
          have hnextShape : Shape (layerNormalizeNext l L1) L2 := by
            unfold layerNormalizeNext
            exact shape_applyColSwaps_left _
              (shape_applyColNegs_left _ hshape12)
          exact ih (l := layerNormalizeNext l L1)
            ⟨layerNormalizeNext_shaped l L1 hl1, hnextShape, htail2⟩

theorem normalizeLayers_stackShaped (L : List Layer) (h : StackShaped L) :
    StackShaped (normalizeLayers L) := by
  cases L with
  | nil => trivial
  | cons l rest => exact normalizeLayersStateful_stackShaped l rest h

/-- 真实 `normalizeNet` 的层表也保 `StackShaped`，可直接作为后续搜索的输入。 -/
theorem normalizeNet_layers_stackShaped (L : List Layer) (h : StackShaped L) :
    StackShaped (normalizeNet L).layers := by
  rw [normalizeNet_layers L h]
  exact normalizeLayers_stackShaped L h

/-- 真实 `normalizeNet` 输出的每层 scale 都是 1，可直接套
`layerFullPaths_lt_iff_unitScale` 的均匀性前提。 -/
theorem normalizeNet_layers_uniform (L : List Layer) (h : StackShaped L) :
    StateUniformScale 1 (normalizeNet L).layers := by
  intro l hl
  rw [normalizeNet_layers L h] at hl
  exact normalizeLayers_uniform L l hl

theorem normalizeLayersStateful_length (l : Layer) (rest : List Layer) :
    (normalizeLayersStateful l rest).length = rest.length + 1 := by
  induction rest generalizing l with
  | nil => rfl
  | cons L1 rest ih =>
      simp [normalizeLayersStateful, ih]

theorem normalizeLayers_length (L : List Layer) :
    (normalizeLayers L).length = L.length := by
  cases L with
  | nil => rfl
  | cons l rest => simp [normalizeLayers, normalizeLayersStateful_length]

/-- 端到端的第一段：真实 `normalizeNet` 输出层表上，first-min zipper 选中的
状态给出完整最小网。这是 `normalizeNet_layers_stackShaped` 与
`zipper_chooseFirstMin_fullNet` 的直接组合。 -/
theorem normalizeNet_zipper_chooseFirstMin_fullNet (L : List Layer)
    (hL : 1 ≤ L.length) (hstack : StackShaped L) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (statePathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
      some (netKey (q.2.1 ++ q.2.2))
        = keyMin? ((statePathsFrom layerZipperStep layerZipperFinish
            ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)).map
              (fun r => concatKeys r.1)) ∧
      q.2.2.length = 1 ∧
      (q.2.1 ++ q.2.2).length = (normalizeNet L).layers.length := by
  have hlen : 1 ≤ (normalizeNet L).layers.length := by
    rw [normalizeNet_layers L hstack, normalizeLayers_length]
    exact hL
  obtain ⟨q, hsel, hkey, _hpre, hcur, hfull⟩ :=
    zipper_chooseFirstMin_fullNet (L := (normalizeNet L).layers) hlen
  exact ⟨q, hsel, hkey, hcur, hfull⟩

/-- 端到端的第二段：真实 `normalizeNet` 输出上 first-min zipper 选中的网，
其完整键对应某条完整路径；该路径的骨架键同时是 `pathsFrom layerBranches`
的过滤搜索最小键。均匀 scale 前提由 `normalizeNet_layers_uniform` 自动提供。 -/
theorem normalizeNet_zipper_skeletonKey_eq_pathsFromMin (L : List Layer)
    (hL : 1 ≤ L.length) (hstack : StackShaped L) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      ∃ p : List (List Int × List Int),
        chooseFirstMinState? (statePathsFrom layerZipperStep layerZipperFinish
          ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
        p ∈ fullPathsFrom layerFullBranches layerFinishFull
          ((normalizeNet L).layers.length - 1) (normalizeNet L).layers ∧
        netKey (q.2.1 ++ q.2.2)
          = concatKeys (p.map (fun b => b.1 ++ b.2)) ∧
        keyMin? ((pathsFrom layerBranches layerFinish
          ((normalizeNet L).layers.length - 1) (normalizeNet L).layers).map concatKeys)
          = some (concatKeys (p.map (fun b => b.1))) ∧
        q.2.1.length = (normalizeNet L).layers.length - 1 ∧
        q.2.2.length = 1 ∧
        (q.2.1 ++ q.2.2).length = (normalizeNet L).layers.length := by
  have hlen : 1 ≤ (normalizeNet L).layers.length := by
    rw [normalizeNet_layers L hstack, normalizeLayers_length]
    exact hL
  have hshape : StateShaped (normalizeNet L).layers :=
    stackShaped_stateShaped _ (normalizeNet_layers_stackShaped L hstack)
  have huni : StateUniformScale 1 (normalizeNet L).layers :=
    normalizeNet_layers_uniform L hstack
  exact zipper_chooseFirstMin_skeletonKey_eq_pathsFromMin
    (L := (normalizeNet L).layers) hlen hshape huni

/-- 端到端第三段：`normalizeNet` 输出上，逐层 kept 的 zipper 搜索与全候选
    zipper 搜索选中同一个状态。这样“Rust `choices_at_min_layer_key` 过滤后的
    first-min 网”和“全候选 first-min 网”在状态层面闭合。 -/
theorem normalizeNet_zipper_chooseFirstMin_stateLayerPaths_state_eq
    (L : List Layer) (hL : 1 ≤ L.length) (hstack : StackShaped L) :
    (chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers))).map
        (fun q => q.2)
      = (chooseFirstMinState? (statePathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers))).map
        (fun q => q.2) := by
  have hlen : 1 ≤ (normalizeNet L).layers.length := by
    rw [normalizeNet_layers L hstack, normalizeLayers_length]
    exact hL
  have hshape : StateShaped (normalizeNet L).layers :=
    stackShaped_stateShaped _ (normalizeNet_layers_stackShaped L hstack)
  exact zipper_chooseFirstMin_stateLayerPaths_state_eq hlen hshape

/-- 过滤搜索的 first-min 选中状态，其整网完整键也是全候选 zipper 的最小键：
    这是“逐层 kept 过滤不改变选中网”的直接存在形式。 -/
theorem normalizeNet_zipper_chooseFirstMin_filtered_fullNet
    (L : List Layer) (hL : 1 ≤ L.length) (hstack : StackShaped L) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
      some (netKey (q.2.1 ++ q.2.2))
        = keyMin? ((statePathsFrom layerZipperStep layerZipperFinish
            ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)).map
              (fun r => concatKeys r.1)) ∧
      (q.2.1 ++ q.2.2).length = (normalizeNet L).layers.length := by
  obtain ⟨qf, hsel, hkey, _hcur, hfull⟩ :=
    normalizeNet_zipper_chooseFirstMin_fullNet L hL hstack
  have heq := normalizeNet_zipper_chooseFirstMin_stateLayerPaths_state_eq L hL hstack
  rw [hsel] at heq
  cases hf : chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) with
  | none => simp [hf] at heq
  | some q =>
      have hstate : q.2 = qf.2 := by simpa [hf] using heq
      refine ⟨q, rfl, ?_, ?_⟩
      · rw [hstate]
        exact hkey
      · rw [hstate]
        exact hfull

/-! ## 3. 负结果：`normalize` 前后的最小键不相同 -/

/-- 单层反例：`1×1`、权重 `+1`、偏置 `0`、scale `2`。 -/
def nonUnitScaleLayer : Layer where
  rows := 1
  cols := 1
  w := [[.True]]
  b := [.Unknown]
  s := [2]

theorem nonUnitScaleLayer_shaped : LayerShaped nonUnitScaleLayer := by
  simp [LayerShaped, nonUnitScaleLayer]

/-- `normalize` 把 scale 归一为 1，`netKey` 包含 `scaleKeys`，因此单层反例的
    原始键与归一化键不同。 -/
theorem normalizeNet_single_layer_fullKey_ne :
    netKey [nonUnitScaleLayer] ≠ netKey (normalizeNet [nonUnitScaleLayer]).layers := by
  rw [normalizeNet_layers [nonUnitScaleLayer]
    (by simpa [GaugeRuleSafe.StackShaped] using nonUnitScaleLayer_shaped)]
  decide

/-- **负结果**：`normalize` 前后的搜索最小键不相同。单层时搜索零步，最小键就是
    整网键；`normalizeNet_single_layer_fullKey_ne` 给出反例。因此 `#10` 的边界
    不是待证命题：只能比较归一化输出上的过滤/全候选搜索，不能要求原始层栈与
    归一化层栈的最小键相等。 -/
theorem normalizeNet_single_layer_searchMin_ne :
    keyMin? ((statePathsFrom layerZipperStep layerZipperFinish 0
      ([], [nonUnitScaleLayer])).map (fun r => concatKeys r.1))
      ≠ keyMin? ((statePathsFrom layerZipperStep layerZipperFinish 0
        ([], (normalizeNet [nonUnitScaleLayer]).layers)).map (fun r => concatKeys r.1)) := by
  rw [normalizeNet_layers [nonUnitScaleLayer]
    (by simpa [GaugeRuleSafe.StackShaped] using nonUnitScaleLayer_shaped)]
  simp only [statePathsFrom, layerZipperFinish, List.map_cons, List.map_nil,
    concatKeys, List.append_nil, keyMin?]
  decide

/-! ## 4. 归一化后的搜索最小键 -/

theorem normalizeLayers_layerBranches_min_eq {n : Nat} {L : List Layer}
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    keyMin? ((layerPathsFrom layerBranches layerFinish n (normalizeLayers L)).map concatKeys)
      = keyMin? ((pathsFrom layerBranches layerFinish n (normalizeLayers L)).map concatKeys) := by
  have hlen' : n + 1 ≤ (normalizeLayers L).length := by
    rwa [normalizeLayers_length]
  exact layerBranches_min_eq hlen' (normalizeLayers_stateShaped L hshape)

theorem normalizeNet_layerBranches_min_eq {n : Nat} {L : List Layer}
    (hlen : n + 1 ≤ L.length) (hstack : StackShaped L) :
    keyMin? ((layerPathsFrom layerBranches layerFinish n (normalizeNet L).layers).map concatKeys)
      = keyMin? ((pathsFrom layerBranches layerFinish n (normalizeNet L).layers).map concatKeys) := by
  rw [normalizeNet_layers L hstack]
  exact normalizeLayers_layerBranches_min_eq hlen (stackShaped_stateShaped L hstack)

/-- **`normalize` 输出上的选中网骨架键 = 过滤搜索最小键**：由
`zipper_chooseFirstMin_skeleton_min_filtered` 直接套归一化输出的形状与单位 scale。 -/
theorem normalizeNet_zipper_chooseFirstMin_skeleton_min (L : List Layer)
    (hstack : StackShaped L) (hL : 1 ≤ L.length) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
      keyMin? ((stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)).map
          (fun r => concatKeys ((r.2.1 ++ r.2.2).map layerKey)))
        = some (concatKeys ((q.2.1 ++ q.2.2).map layerKey)) := by
  have hlen : 1 ≤ (normalizeNet L).layers.length := by
    rw [normalizeNet_layers L hstack, normalizeLayers_length]
    exact hL
  have hshape : StateShaped (normalizeNet L).layers :=
    stackShaped_stateShaped _ (normalizeNet_layers_stackShaped L hstack)
  exact zipper_chooseFirstMin_skeleton_min_filtered hlen hshape
    (normalizeNet_layers_uniform L hstack)

/-- **`normalize` 输出上的端到端选中网**：过滤 zipper 的 first-min 选中状态同时满足
（1）整网完整键等于全候选 zipper 的最小键；（2）骨架键等于过滤状态路径的最小键。
两条最小性落在同一个 `(pre, cur)` 状态上，整网长度等于归一化层数。 -/
theorem normalizeNet_zipper_chooseFirstMin_full_and_skeleton_min (L : List Layer)
    (hL : 1 ≤ L.length) (hstack : StackShaped L) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
      some (netKey (q.2.1 ++ q.2.2))
        = keyMin? ((statePathsFrom layerZipperStep layerZipperFinish
            ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)).map
              (fun r => concatKeys r.1)) ∧
      keyMin? ((stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)).map
          (fun r => concatKeys ((r.2.1 ++ r.2.2).map layerKey)))
        = some (concatKeys ((q.2.1 ++ q.2.2).map layerKey)) ∧
      (q.2.1 ++ q.2.2).length = (normalizeNet L).layers.length := by
  obtain ⟨qf, hselFull, hkeyFull, _hcur, hlenFull⟩ :=
    normalizeNet_zipper_chooseFirstMin_fullNet L hL hstack
  obtain ⟨qs, hselFiltered, hskel⟩ :=
    normalizeNet_zipper_chooseFirstMin_skeleton_min L hstack hL
  have heq := normalizeNet_zipper_chooseFirstMin_stateLayerPaths_state_eq L hL hstack
  rw [hselFiltered] at heq
  rw [hselFull] at heq
  have hstate : qs.2 = qf.2 := by simpa using heq
  refine ⟨qs, hselFiltered, ?_, hskel, ?_⟩
  · rw [hstate]
    exact hkeyFull
  · rw [hstate]
    exact hlenFull

end NormalizeSearch
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: applyColNegs_row_length
-- @proof-triple negative: normalizeNet_zipper_skeletonKey_eq_pathsFromMin
-- @proof-triple hardened: normalizeNet_zipper_chooseFirstMin_stateLayerPaths_state_eq
