/-
trit-formal / WSPCanonicalStateSearchShaped.lean

真实层栈的形状不变量续篇：`LayerShaped` / `StateShaped`，层操作与结构规则保形状，
`candidateLayer_shaped` / `candidateNextLayer_shaped`、`layerBranches_shaped` 与
活状态的 `live_layerBranches`，以及 `layerBranches_exists_global_min` /
`layerBranches_min_eq`。
-/

import TritFormal.WSPCanonicalStateSearchLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace StateSearch

open CanonicalKey
open GaugeChoice
open GaugePrefilter
open GaugeCandidate
open GaugeRuleNet
open GaugeDsl
/-! ## 形状不变量：把 `Live` 与分支键等长从真实层形状推出来 -/

/-- 单层形状：权重行数、偏置行数、`s` 长度都等于 `rows`，每行宽度等于 `cols`。 -/
def LayerShaped (l : Layer) : Prop :=
  l.w.length = l.rows ∧ l.b.length = l.rows ∧
    (∀ row ∈ l.w, row.length = l.cols) ∧ l.s.length = l.rows

/-- 整个层栈的形状：每一层都形状合法。 -/
def StateShaped (L : List Layer) : Prop := ∀ l ∈ L, LayerShaped l

/-- scale 归一保住单层形状：`w` / `b` / 行宽都不动，`s` 长度变成 `rows`。 -/
theorem unitScaleLayer_shaped (l : Layer) :
    LayerShaped l → LayerShaped (unitScaleLayer l) := by
  rintro ⟨hw, hb, hrow, _hs⟩
  exact ⟨hw, hb, hrow, by simp [unitScaleLayer]⟩

/-- 逐层 scale 归一保住整栈形状。 -/
theorem stateShaped_unitScale {L : List Layer} (h : StateShaped L) :
    StateShaped (L.map unitScaleLayer) := by
  intro l hl
  obtain ⟨l0, hl0, rfl⟩ := List.mem_map.mp hl
  exact unitScaleLayer_shaped l0 (h l0 hl0)

/-- 列换位保住层形状。 -/
theorem Layer.swapColsAtAdj_shaped (l : Layer) (i : Nat) :
    LayerShaped l → LayerShaped (l.swapColsAtAdj i) := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · show (l.w.map (fun row => swapTwoAt i row)).length = l.rows
    simp [hw]
  · exact hb
  · intro row hmem
    simp only [Layer.swapColsAtAdj, List.mem_map] at hmem
    obtain ⟨r, hr, rfl⟩ := hmem
    rw [swapTwoAt_length]
    exact hrow r hr
  · simpa [Layer.swapColsAtAdj] using hs

/-- 列取反保住层形状。 -/
theorem Layer.negateColAt_shaped (l : Layer) (i : Nat) :
    LayerShaped l → LayerShaped (l.negateColAt i) := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · show (l.w.map (fun row => row.set i ((row.getD i .Unknown).neg))).length = l.rows
    simp [hw]
  · exact hb
  · intro row hmem
    simp only [Layer.negateColAt, List.mem_map] at hmem
    obtain ⟨r, hr, rfl⟩ := hmem
    rw [List.length_set]
    exact hrow r hr
  · simpa [Layer.negateColAt] using hs

/-- 整行换位保住层形状。 -/
theorem Layer.swapRowsAdj_shaped (l : Layer) :
    LayerShaped l → LayerShaped l.swapRowsAdj := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · simpa [Layer.swapRowsAdj, CanonicalKey.swapTwo_length] using hw
  · simpa [Layer.swapRowsAdj, CanonicalKey.swapTwo_length] using hb
  · intro row hmem
    have hmem' : row ∈ swapTwo l.w := by simpa [Layer.swapRowsAdj] using hmem
    exact hrow row ((swapTwo_perm l.w).mem_iff.mp hmem')
  · simpa [Layer.swapRowsAdj, CanonicalKey.swapTwo_length] using hs

/-- 指定行换位保住层形状。 -/
theorem Layer.swapRowsAtAdj_shaped (l : Layer) (i : Nat) :
    LayerShaped l → LayerShaped (l.swapRowsAtAdj i) := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · simpa [Layer.swapRowsAtAdj, CanonicalKey.swapTwoAt_length] using hw
  · simpa [Layer.swapRowsAtAdj, CanonicalKey.swapTwoAt_length] using hb
  · intro row hmem
    have hmem' : row ∈ swapTwoAt i l.w := by simpa [Layer.swapRowsAtAdj] using hmem
    exact hrow row ((swapTwoAt_perm i l.w).mem_iff.mp hmem')
  · simpa [Layer.swapRowsAtAdj, CanonicalKey.swapTwoAt_length] using hs

/-- 列换位（非指定行版本）保住层形状。 -/
theorem Layer.swapColsAdj_shaped (l : Layer) :
    LayerShaped l → LayerShaped l.swapColsAdj := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · show (l.w.map swapTwo).length = l.rows
    simp [hw]
  · exact hb
  · intro row hmem
    simp only [Layer.swapColsAdj, List.mem_map] at hmem
    obtain ⟨r, hr, rfl⟩ := hmem
    rw [CanonicalKey.swapTwo_length]
    exact hrow r hr
  · simpa [Layer.swapColsAdj] using hs

/-- 整行取反保住层形状。 -/
theorem Layer.negateRowAt_shaped (l : Layer) (i : Nat) :
    LayerShaped l → LayerShaped (l.negateRowAt i) := by
  rintro ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · show (l.w.set i (List.map Trit.neg (l.w.getD i []))).length = l.rows
    rw [List.length_set]
    exact hw
  · show (l.b.set i (l.b.getD i Ternary.Unknown).neg).length = l.rows
    rw [List.length_set]
    exact hb
  · intro row hmem
    by_cases hi : i < l.w.length
    · have hmem' :
          row ∈ l.w ∨ row = List.map Trit.neg (l.w.getD i []) :=
        List.mem_or_eq_of_mem_set (by simpa [Layer.negateRowAt] using hmem)
      rcases hmem' with hmem' | rfl
      · exact hrow row hmem'
      · rw [List.length_map]
        have hget : (l.w.getD i []).length = l.cols := by
          rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
          exact hrow _ (List.getElem_mem hi)
        exact hget
    · have hset : l.w.set i (List.map Trit.neg (l.w.getD i [])) = l.w :=
        List.set_eq_of_length_le (by omega)
      have hmem_set : row ∈ l.w.set i (List.map Trit.neg (l.w.getD i [])) := by
        simpa [Layer.negateRowAt] using hmem
      rw [hset] at hmem_set
      exact hrow row hmem_set
  · simpa [Layer.negateRowAt] using hs

/-- 整层换位保住整栈形状。 -/
theorem swapAdjacentAt_shaped (k : Nat) {L : List Layer}
    (h : StateShaped L) : StateShaped (swapAdjacentAt k L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [swapAdjacentAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [swapAdjacentAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [swapAdjacentAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.swapRowsAdj_shaped l (h l (by simp))
              · exact Layer.swapColsAdj_shaped l1 (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [swapAdjacentAt] using h
      | cons _ rest =>
          intro z hz
          rw [swapAdjacentAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

/-- 指定行换位保住整栈形状。 -/
theorem swapAdjacentRowAt_shaped (k row : Nat) {L : List Layer}
    (h : StateShaped L) : StateShaped (swapAdjacentRowAt k row L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [swapAdjacentRowAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [swapAdjacentRowAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [swapAdjacentRowAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.swapRowsAtAdj_shaped l row (h l (by simp))
              · exact Layer.swapColsAtAdj_shaped l1 row (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [swapAdjacentRowAt] using h
      | cons _ rest =>
          intro z hz
          rw [swapAdjacentRowAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

/-- 整行取反保住整栈形状。 -/
theorem negateRowAt_shaped (k row : Nat) {L : List Layer}
    (h : StateShaped L) : StateShaped (negateRowAt k row L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [negateRowAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [negateRowAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [negateRowAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.negateRowAt_shaped l row (h l (by simp))
              · exact Layer.negateColAt_shaped l1 row (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [negateRowAt] using h
      | cons _ rest =>
          intro z hz
          rw [negateRowAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

/-- 同层结构规则表保住整栈形状。 -/
theorem structuralRules_shaped (pre post : List Layer) (l L1 : Layer)
    (rules : List GaugeRule)
    (hstate : StateShaped (pre ++ l :: L1 :: post))
    (hrules : ∀ r ∈ rules,
      r = GaugeRule.swapAdjacent pre.length ∨
      (∃ row, r = GaugeRule.swapAdjacentRow pre.length row) ∨
      (∃ row, r = GaugeRule.negateRow pre.length row)) :
    StateShaped (applyRules rules (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  induction rules generalizing l L1 post with
  | nil => simpa [applyRules] using hstate
  | cons r rs ih =>
      have hr := hrules r (by simp)
      have hrest : ∀ x ∈ rs,
          x = GaugeRule.swapAdjacent pre.length ∨
          (∃ row, x = GaugeRule.swapAdjacentRow pre.length row) ∨
          (∃ row, x = GaugeRule.negateRow pre.length row) := by
        intro x hx
        exact hrules x (by simp [hx])
      rcases hr with rfl | ⟨row, rfl⟩ | ⟨row, rfl⟩
      · have hnet :
            GaugeRule.apply (GaugeRule.swapAdjacent pre.length)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.swapRowsAdj :: L1.swapColsAdj :: post⟩ : Net) := by
          simp [GaugeRule.apply, swapAdjacentAt_prefix]
        have hstate' : StateShaped
            (GaugeRule.apply (GaugeRule.swapAdjacent pre.length)
              (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
          simpa [GaugeRule.apply] using swapAdjacentAt_shaped pre.length hstate
        have hstate'' : StateShaped (pre ++ l.swapRowsAdj :: L1.swapColsAdj :: post) := by
          simpa [hnet] using hstate'
        simp only [applyRules, List.foldl_cons, hnet]
        exact ih (l := l.swapRowsAdj) (L1 := L1.swapColsAdj) (post := post)
          hstate'' hrest
      · have hnet :
            GaugeRule.apply (GaugeRule.swapAdjacentRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post⟩ : Net) := by
          simp [GaugeRule.apply, swapAdjacentRowAt_prefix]
        have hstate' : StateShaped
            (GaugeRule.apply (GaugeRule.swapAdjacentRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
          simpa [GaugeRule.apply] using
            swapAdjacentRowAt_shaped pre.length row hstate
        have hstate'' : StateShaped
            (pre ++ l.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post) := by
          simpa [hnet] using hstate'
        simp only [applyRules, List.foldl_cons, hnet]
        exact ih (l := l.swapRowsAtAdj row) (L1 := L1.swapColsAtAdj row)
          (post := post) hstate'' hrest
      · have hnet :
            GaugeRule.apply (GaugeRule.negateRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.negateRowAt row :: L1.negateColAt row :: post⟩ : Net) := by
          simp [GaugeRule.apply, negateRowAt_prefix]
        have hstate' : StateShaped
            (GaugeRule.apply (GaugeRule.negateRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
          simpa [GaugeRule.apply] using negateRowAt_shaped pre.length row hstate
        have hstate'' : StateShaped
            (pre ++ l.negateRowAt row :: L1.negateColAt row :: post) := by
          simpa [hnet] using hstate'
        simp only [applyRules, List.foldl_cons, hnet]
        exact ih (l := l.negateRowAt row) (L1 := L1.negateColAt row)
          (post := post) hstate'' hrest

/-- 整串列换位保住层形状。 -/
theorem Layer.applyColSwaps_shaped (l : Layer) :
    ∀ idxs : List Nat, LayerShaped l → LayerShaped (l.applyColSwaps idxs)
  | [], h => h
  | i :: is, h =>
      Layer.applyColSwaps_shaped (l.swapColsAtAdj i) is
        (Layer.swapColsAtAdj_shaped l i h)

/-- 整串列取反保住层形状。 -/
theorem Layer.applyColNegs_shaped (l : Layer) :
    ∀ idxs : List Nat, LayerShaped l → LayerShaped (l.applyColNegs idxs)
  | [], h => h
  | i :: is, h =>
      Layer.applyColNegs_shaped (l.negateColAt i) is
        (Layer.negateColAt_shaped l i h)

/-- 候选层保住层形状。 -/
theorem candidateLayer_shaped {l : Layer} {i : Nat}
    (hi : i < candidateCount l) (h : LayerShaped l) :
    LayerShaped (candidateLayer l i) := by
  rcases h with ⟨hw, hb, hrow, hs⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · exact signedLayer_w_length l
      (fun r => (candidatePerm l.rows i).getD r 0)
      (fun r => (candidateSigns l.rows i).getD r false)
  · exact signedLayer_b_length l
      (fun r => (candidatePerm l.rows i).getD r 0)
      (fun r => (candidateSigns l.rows i).getD r false)
  · intro row hmem
    have hp : ∀ r < l.rows, (candidatePerm l.rows i).getD r 0 < l.w.length := by
      intro r hr
      have hlt := candidatePerm_lt (by simpa [candidateCount] using hi) hr
      simpa [hw] using hlt
    have hrow' := signedLayer_row_length
      (p := fun r => (candidatePerm l.rows i).getD r 0)
      (signs := fun r => (candidateSigns l.rows i).getD r false) hp hrow row hmem
    exact hrow'
  · simp [candidateLayer, signedLayer]

/-- 下一层的列动作保住层形状。 -/
theorem candidateNextLayer_shaped {l L1 : Layer} {i : Nat}
    (h : LayerShaped L1) : LayerShaped (candidateNextLayer L1 l i) := by
  unfold candidateNextLayer
  exact Layer.applyColNegs_shaped _ _
    (Layer.applyColSwaps_shaped _ _ h)

/-- `layerBranches` 的每个子状态都保住层栈形状。 -/
theorem layerBranches_shaped {l L1 : Layer} {post : List Layer}
    (h : StateShaped (l :: L1 :: post)) {c : List Int × List Layer}
    (hc : c ∈ layerBranches (l :: L1 :: post)) : StateShaped c.2 := by
  obtain ⟨k, s'⟩ := c
  simp only [layerBranches, List.mem_map] at hc
  obtain ⟨i, _hi, hceq⟩ := hc
  cases hceq
  intro x hx
  simp only [List.mem_cons] at hx
  rcases hx with rfl | hx
  · exact candidateNextLayer_shaped (l := l) (L1 := L1) (i := i) (h L1 (by simp))
  · exact h x (by simp [hx])

/-- `layerBranches` 的每个子状态都保住层栈形状（按状态形状分情况）。 -/
theorem layerBranches_child_shaped {t : List Layer} (ht : StateShaped t)
    {c : List Int × List Layer} (hc : c ∈ layerBranches t) : StateShaped c.2 := by
  cases t with
  | nil => simp [layerBranches] at hc
  | cons l rest =>
      cases rest with
      | nil => simp [layerBranches] at hc
      | cons L1 post => exact layerBranches_shaped ht hc

/-- 形状合法的层栈上，`layerBranches` 的分支键等长。 -/
theorem layerBranches_uniform_of_state {t : List Layer} (ht : StateShaped t) :
    ∀ c ∈ layerBranches t, ∀ c' ∈ layerBranches t, c.1.length = c'.1.length := by
  cases t with
  | nil => intro c hc; simp [layerBranches] at hc
  | cons l rest =>
      cases rest with
      | nil => intro c hc; simp [layerBranches] at hc
      | cons L1 post =>
          intro c hc c' hc'
          exact layerBranches_uniform_of_shape (l := l) (L1 := L1) (post := post)
            (ht l (by simp)).1 (ht l (by simp)).2.1 (ht l (by simp)).2.2.1 c hc c' hc'

/-- 各行等长时行长之和等于行数乘行宽（本文件内的局部副本）。 -/
theorem sum_length_eq_length_mul_local : ∀ (w : List (List Trit)) (c : Nat),
    (∀ r ∈ w, r.length = c) → (w.map List.length).sum = w.length * c
  | [], _, _ => by simp
  | r :: rs, c, h => by
      simp only [List.map_cons, List.sum_cons, List.length_cons]
      rw [h r (by simp),
        sum_length_eq_length_mul_local rs c (fun x hx => h x (by simp [hx]))]
      rw [Nat.succ_mul]
      omega

/-- 形状合法层的层键长度只由 `rows` / `cols` 决定。 -/
theorem layerKey_length_of_shaped (l : Layer) (h : LayerShaped l) :
    (layerKey l).length = 2 + l.rows * l.cols + l.rows := by
  rw [layerKey_length, sum_length_eq_length_mul_local l.w l.cols h.2.2.1, h.1, h.2.1]

/-- `layerFinish` 的长度只由最后一层的维度决定：逐位同维度、两边形状合法时，
    叶子键长度相同。 -/
theorem layerFinish_length_eq_of_dims (L S : List Layer)
    (hL : StateShaped L) (hS : StateShaped S) (h : StateDimsEq L S) :
    (layerFinish L).length = (layerFinish S).length := by
  induction L generalizing S with
  | nil =>
      cases S with
      | nil => rfl
      | cons s ss =>
          have hlen := StateDimsEq.length_eq h
          have hlen0 := hlen
          simp only [List.length_cons, List.length_nil] at hlen0
          omega
  | cons l ls ih =>
      cases S with
      | nil =>
          have hlen := StateDimsEq.length_eq h
          have hlen0 := hlen
          simp only [List.length_cons, List.length_nil] at hlen0
          omega
      | cons s ss =>
          cases ls with
          | nil =>
              cases ss with
              | nil =>
                  simp only [layerFinish]
                  rw [layerKey_length_of_shaped l (hL l (by simp)),
                      layerKey_length_of_shaped s (hS s (by simp))]
                  have hd : layerDims s = layerDims l := by
                    simpa [StateDimsEq] using h
                  have hr : s.rows = l.rows := by
                    simpa [layerDims] using congrArg Prod.fst hd
                  have hc : s.cols = l.cols := by
                    simpa [layerDims] using congrArg Prod.snd hd
                  rw [hr, hc]
              | cons s2 ss2 =>
                  have hlen := StateDimsEq.length_eq h
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
          | cons l2 ls =>
              cases ss with
              | nil =>
                  have hlen := StateDimsEq.length_eq h
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
              | cons s2 ss2 =>
                  simp only [layerFinish]
                  exact ih (s2 :: ss2)
                    (fun x hx => hL x (by simp [hx]))
                    (fun x hx => hS x (by simp [hx]))
                    (by simpa using StateDimsEq.drop h 1)

/-- 两个层栈头层同维度、两边形状合法时，`layerBranches` 的分支键等长。 -/
theorem layerBranches_key_length_eq_of_head_dims
    {l L1 : Layer} {post : List Layer} {s S1 : Layer} {spost : List Layer}
    (hl : LayerShaped l) (hs : LayerShaped s) (hd : layerDims l = layerDims s) :
    ∀ c ∈ layerBranches (l :: L1 :: post),
    ∀ d ∈ layerBranches (s :: S1 :: spost), c.1.length = d.1.length := by
  intro c hc d hdmem
  simp only [layerBranches, List.mem_map] at hc hdmem
  obtain ⟨i, hi, rfl⟩ := hc
  obtain ⟨j, hj, rfl⟩ := hdmem
  have hci : i < candidateCount l := List.mem_range.mp hi
  have hcj : j < candidateCount s := List.mem_range.mp hj
  rw [layerKey_length_of_shaped _ (candidateLayer_shaped hci hl),
      layerKey_length_of_shaped _ (candidateLayer_shaped hcj hs)]
  change 2 + l.rows * l.cols + l.rows = 2 + s.rows * s.cols + s.rows
  rw [show l.rows = s.rows from by simpa [layerDims] using congrArg Prod.fst hd,
      show l.cols = s.cols from by simpa [layerDims] using congrArg Prod.snd hd]

/-- **逐位同维的两条层栈，其固定深度路径的块长表相同**：这是“逐位层键
    等长”前提的来源；`layerBranches` 保维度，因此每个分支键与叶子键的长度
    只由起始栈对应位置的维度决定。 -/
theorem layerBranches_blockLengths_eq_of_dims {n : Nat} :
    ∀ (L S : List Layer), StateShaped L → StateShaped S → StateDimsEq L S →
    ∀ p ∈ pathsFrom layerBranches layerFinish n L,
    ∀ q ∈ pathsFrom layerBranches layerFinish n S,
      p.map List.length = q.map List.length := by
  induction n with
  | zero =>
      intro L S hL hS hd p hp q hq
      simp only [pathsFrom, List.mem_singleton] at hp hq
      rw [hp, hq]
      simp only [List.map_cons, List.map_nil]
      rw [layerFinish_length_eq_of_dims L S hL hS hd]
  | succ n ih =>
      intro L S hL hS hd p hp q hq
      cases L with
      | nil => simp [layerBranches, pathsFrom] at hp
      | cons l rest =>
          cases rest with
          | nil => simp [layerBranches, pathsFrom] at hp
          | cons L1 post =>
              cases S with
              | nil =>
                  have hlen := StateDimsEq.length_eq hd
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
              | cons s srest =>
                  cases srest with
                  | nil =>
                      have hlen := StateDimsEq.length_eq hd
                      have hlen0 := hlen
                      simp only [List.length_cons, List.length_nil] at hlen0
                      omega
                  | cons S1 spost =>
                      rw [mem_pathsFrom_succ] at hp hq
                      obtain ⟨c, hc, pc, hpc, rfl⟩ := hp
                      obtain ⟨d, hdmem, qc, hqc, rfl⟩ := hq
                      have hc_shaped : StateShaped c.2 := layerBranches_child_shaped hL hc
                      have hd_shaped : StateShaped d.2 := layerBranches_child_shaped hS hdmem
                      have hcd : StateDimsEq c.2 d.2 := by
                        unfold StateDimsEq
                        have hc_eq : c.2.map layerDims =
                            (L1 :: post).map layerDims :=
                          layerBranches_child_dims hc
                        have hd_eq : d.2.map layerDims =
                            (S1 :: spost).map layerDims :=
                          layerBranches_child_dims hdmem
                        have hLS : (S1 :: spost).map layerDims =
                            (L1 :: post).map layerDims := by
                          show StateDimsEq (L1 :: post) (S1 :: spost)
                          exact StateDimsEq.drop hd 1
                        exact hd_eq.trans (hLS.trans hc_eq.symm)
                      have hhead : layerDims l = layerDims s := by
                        have hhead' := congrArg List.head? hd
                        simpa [StateDimsEq] using hhead'.symm
                      have hkey : c.1.length = d.1.length :=
                        layerBranches_key_length_eq_of_head_dims
                          (L1 := L1) (post := post) (S1 := S1) (spost := spost)
                          (hL l (by simp)) (hS s (by simp)) hhead c hc d hdmem
                      have htail := ih c.2 d.2 hc_shaped hd_shaped hcd pc hpc qc hqc
                      simp only [List.map_cons]
                      rw [hkey, htail]

theorem getD_map_length (p : List (List Int)) (i : Nat) :
    (p.map List.length).getD i 0 = (p.getD i []).length := by
  rw [List.getD_eq_getElem?_getD, List.getD_eq_getElem?_getD]
  cases h : p[i]? with
  | none => simp [List.getElem?_map, h]
  | some b => simp [List.getElem?_map, h]

/-- **逐位块长相等**：同一形状合法层栈的两条固定深度路径，逐位块长相同。 -/
theorem layerBranches_blockLengths_getD {n : Nat} {L : List Layer}
    (hL : StateShaped L) {p q : List (List Int)}
    (hp : p ∈ pathsFrom layerBranches layerFinish n L)
    (hq : q ∈ pathsFrom layerBranches layerFinish n L) :
    ∀ i, i < p.length → (p.getD i []).length = (q.getD i []).length := by
  have hlenmap := layerBranches_blockLengths_eq_of_dims L L hL hL
    (StateDimsEq.refl L) p hp q hq
  intro i _hi
  have hget : (p.map List.length).getD i 0 = (q.map List.length).getD i 0 := by
    rw [hlenmap]
  rwa [getD_map_length, getD_map_length] at hget

/-- **形状合法且有足够层数时，`layerBranches` 是活的**。 -/
theorem live_layerBranches : ∀ (n : Nat) (L : List Layer),
    n + 1 ≤ L.length → StateShaped L → Live layerBranches n L := by
  intro n
  induction n with
  | zero => intro L _ _; exact trivial
  | succ n ih =>
      intro L hlen hshape
      cases L with
      | nil => simp at hlen
      | cons l rest =>
          cases rest with
          | nil => simp at hlen
          | cons L1 post =>
              have hne : layerBranches (l :: L1 :: post) ≠ [] := by
                intro hnil
                have hlen0 : (List.range (candidateCount l)).length = 0 := by
                  simpa [layerBranches] using congrArg List.length hnil
                rw [List.length_range] at hlen0
                have hpos : 0 < candidateCount l := by
                  unfold candidateCount
                  exact Nat.mul_pos (GaugeIndex.fact_pos l.rows) (Nat.two_pow_pos l.rows)
                omega
              refine ⟨hne, ?_⟩
              intro c hc
              obtain ⟨k, s'⟩ := c
              simp only [layerBranches, List.mem_map] at hc
              obtain ⟨i, hi, hceq⟩ := hc
              cases hceq
              apply ih
              · have hpost : n ≤ post.length := by simpa using hlen
                show n + 1 ≤ (candidateNextLayer L1 l i :: post).length
                simp only [List.length_cons]
                omega
              · exact layerBranches_shaped hshape (by
                  simp only [layerBranches, List.mem_map]
                  exact ⟨i, hi, rfl⟩)

/-- **真实层栈的全局最小证书**：层栈形状合法、层数不少于 `n+1` 时，
    `layerPathsFrom` 中存在一条路径，不被 `pathsFrom` 中任何完整路径严格击败。
    这是 `exists_layerPath_global_min` 在 `candidateLayer` / `candidateNextLayer`
    上的实例。 -/
theorem layerBranches_exists_global_min {n : Nat} {L : List Layer}
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    ∃ p ∈ layerPathsFrom layerBranches layerFinish n L,
      ∀ alt ∈ pathsFrom layerBranches layerFinish n L,
        ¬ KeyLt (concatKeys alt) (concatKeys p) := by
  apply exists_layerPath_global_min (Inv := StateShaped)
  · exact hshape
  · intro t ht c hc
    exact layerBranches_child_shaped ht hc
  · exact live_layerBranches n L hlen hshape
  · intro t ht c hc c' hc'
    exact layerBranches_uniform_of_state ht c hc c' hc'

/-- **真实层栈的最小键等式**：`layerPathsFrom` 的 `keyMin?` 等于 `pathsFrom` 的
    `keyMin?`。这是 Rust `search` 返回的 best 值等于全枚举全局最小键的层表模型。 -/
theorem layerBranches_min_eq {n : Nat} {L : List Layer}
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    keyMin? ((layerPathsFrom layerBranches layerFinish n L).map concatKeys)
      = keyMin? ((pathsFrom layerBranches layerFinish n L).map concatKeys) := by
  exact keyMin?_layerPaths_eq_keyMin?_paths hshape
    (fun t ht c hc => layerBranches_child_shaped ht hc)
    (live_layerBranches n L hlen hshape)
    (fun t ht c hc c' hc' => layerBranches_uniform_of_state ht c hc c' hc')

/-- 反例锚点：权重行表为空时，行数声称是 1 的层不满足 `LayerShaped`。 -/
private theorem emptyLayer_not_shaped :
    ¬ LayerShaped { rows := 1, cols := 1, w := [], b := [], s := [] } := by
  simp [LayerShaped]

-- @proof-triple positive: candidateLayer_shaped
-- @proof-triple negative: emptyLayer_not_shaped
-- @proof-triple hardened: live_layerBranches

end StateSearch
end GaugeSearch
end WSP
end TritFormal

