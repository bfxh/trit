/-
# 权重程序语义步骤的实际权重效果

`WSPWeightProgram` 的续篇：`ReadoutEdit` 写最后一层单权重、`LowRankGate` 对指定层
行集合 × 列集合逐点写 `to` 的原子写与补丁事务证明，包括越界/空集合不改网、成功时
形状不变、目标格写入且其余格不变。协议模型与证书校验留在
`TritFormal.WSPWeightProgram`。
-/

import TritFormal.WSPWeightProgram

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace WeightProgram

/-! ## 语义步骤的实际权重效果

`ReadoutEdit` 写最后一层单权重；`LowRankGate` 对指定层行集合 × 列集合逐点写
`to`。这里复用 `WspCore` / `WspPatch` 的原子写与补丁事务，证明越界/空集合不改网、
成功时形状不变、目标格写入且其余格不变。 -/

/-- 对层表最后一层做变换；空层表没有输出层。 -/
def mapLast (f : WLayer → Option WLayer) (net : WLayers) : Option WLayers :=
  match net.reverse with
  | [] => none
  | L :: revFront => (f L).map (fun L' => (L' :: revFront).reverse)

theorem mapLast_nil (f : WLayer → Option WLayer) : mapLast f [] = none := rfl

theorem mapLast_append_single (front : List WLayer) (L : WLayer)
    (f : WLayer → Option WLayer) :
    mapLast f (front ++ [L]) = (f L).map (fun L' => front ++ [L']) := by
  unfold mapLast
  simp [List.reverse_append]

theorem mapLast_length {net net' : List WLayer} {f : WLayer → Option WLayer}
    (h : mapLast f net = some net') : net'.length = net.length := by
  unfold mapLast at h
  cases hr : net.reverse with
  | nil => simp [hr] at h
  | cons L revFront =>
      simp only [hr, Option.map_eq_some_iff] at h
      obtain ⟨L', _, rfl⟩ := h
      have hlen := congrArg List.length hr
      simp only [List.length_reverse, List.length_cons] at hlen ⊢
      omega

theorem setTrit_bounds_of_some {L L' : WLayer} {row col : Nat} {to : WTrit}
    (h : L.setTrit row col to = some L') : row < L.rows ∧ col < L.cols := by
  unfold WLayer.setTrit at h
  split at h
  · assumption
  · simp at h

theorem setTrit_some_shape {L L' : WLayer} {row col : Nat} {to : WTrit}
    (h : L.setTrit row col to = some L') :
    L'.rows = L.rows ∧ L'.cols = L.cols ∧ L'.w = L.w.set (row * L.cols + col) to := by
  unfold WLayer.setTrit at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    simp
  · simp at h

theorem setTrit_target {L L' : WLayer} (hwf : L.Wf) {row col : Nat} {to : WTrit}
    (h : L.setTrit row col to = some L') :
    L'.w[row * L.cols + col]? = some to := by
  obtain ⟨hrow, hcol⟩ := setTrit_bounds_of_some h
  obtain ⟨_, _, hw⟩ := setTrit_some_shape h
  have hle : (row + 1) * L.cols ≤ L.rows * L.cols :=
    Nat.mul_le_mul_right L.cols (Nat.succ_le_of_lt hrow)
  have hlt : row * L.cols + col < (row + 1) * L.cols := by
    rw [Nat.succ_mul]
    exact Nat.add_lt_add_left hcol (row * L.cols)
  have hidx : row * L.cols + col < L.w.length := by
    rw [hwf.1]
    exact Nat.lt_of_lt_of_le hlt hle
  rw [hw]
  exact List.getElem?_set_self hidx

theorem setTrit_other {L L' : WLayer} {row col idx : Nat} {to : WTrit}
    (h : L.setTrit row col to = some L') (hne : idx ≠ row * L.cols + col) :
    L'.w[idx]? = L.w[idx]? := by
  obtain ⟨_, _, hw⟩ := setTrit_some_shape h
  rw [hw, List.getElem?_set]
  have hne' : row * L.cols + col ≠ idx := Ne.symm hne
  simp [hne']

/-- `ReadoutEdit`：写输出层（最后一层）的单个权重；空层表或越界即 `none`。 -/
def applyReadout (net : WLayers) (cls feat : Nat) (to : WTrit) : Option WLayers :=
  mapLast (fun L => L.setTrit cls feat to) net

theorem readout_append (front : List WLayer) (L : WLayer) (cls feat : Nat)
    (to : WTrit) :
    applyReadout (front ++ [L]) cls feat to =
      (L.setTrit cls feat to).map (fun L' => front ++ [L']) := by
  simp [applyReadout, mapLast_append_single]

theorem readout_none_iff (front : List WLayer) (L : WLayer) (cls feat : Nat)
    (to : WTrit) :
    applyReadout (front ++ [L]) cls feat to = none ↔ ¬ (cls < L.rows ∧ feat < L.cols) := by
  rw [readout_append]
  unfold WLayer.setTrit
  split <;> simp at * <;> assumption

theorem readout_isSome_iff (front : List WLayer) (L : WLayer) (cls feat : Nat)
    (to : WTrit) :
    (applyReadout (front ++ [L]) cls feat to).isSome ↔
      cls < L.rows ∧ feat < L.cols := by
  rw [readout_append]
  simp [WLayer.setTrit]

theorem readout_length {front : List WLayer} {L : WLayer} {net' : List WLayer}
    {cls feat : Nat} {to : WTrit}
    (h : applyReadout (front ++ [L]) cls feat to = some net') :
    net'.length = (front ++ [L]).length := by
  exact mapLast_length h

theorem readout_target {front : List WLayer} {L : WLayer} {net' : List WLayer}
    (hwf : L.Wf) {cls feat : Nat} {to : WTrit}
    (h : applyReadout (front ++ [L]) cls feat to = some net')
    (hbounds : cls < L.rows ∧ feat < L.cols) :
    ∃ L', net' = front ++ [L'] ∧ L'.w[cls * L.cols + feat]? = some to := by
  rw [readout_append] at h
  obtain ⟨L', hset⟩ : ∃ L', L.setTrit cls feat to = some L' := by
    refine Option.isSome_iff_exists.mp ?_
    rw [setTrit_isSome_iff]
    exact hbounds
  rw [hset] at h
  have hnet : front ++ [L'] = net' := by simpa [hset] using h
  exact ⟨L', hnet.symm, setTrit_target hwf hset⟩

theorem readout_other {front : List WLayer} {L : WLayer} {net' : List WLayer}
    {cls feat idx : Nat} {to : WTrit}
    (h : applyReadout (front ++ [L]) cls feat to = some net')
    (hne : idx ≠ cls * L.cols + feat) :
    ∃ L', net' = front ++ [L'] ∧ L'.w[idx]? = L.w[idx]? := by
  rw [readout_append] at h
  cases hset : L.setTrit cls feat to with
  | none => simp [hset] at h
  | some L0 =>
      have hnet : front ++ [L0] = net' := by simpa [hset] using h
      exact ⟨L0, hnet.symm, setTrit_other hset hne⟩

/-- 一层上的门控编辑：行集合 × 列集合的笛卡尔积，按行优先展开。 -/
def gateTritEdits (rows cols : List Nat) (to : WTrit) : List TritEdit :=
  rows.flatMap (fun r => cols.map (fun c => { row := r, col := c, to := to }))

/-- 门控前置条件：行、列集合非空且都在层内。 -/
def gateBounds (L : WLayer) (rows cols : List Nat) : Prop :=
  rows ≠ [] ∧ cols ≠ [] ∧ (∀ r ∈ rows, r < L.rows) ∧ (∀ c ∈ cols, c < L.cols)

instance instDecidableGateBounds (L : WLayer) (rows cols : List Nat) :
    Decidable (gateBounds L rows cols) := by
  unfold gateBounds
  infer_instance

theorem mem_gateTritEdits {rows cols : List Nat} {to : WTrit} {e : TritEdit} :
    e ∈ gateTritEdits rows cols to ↔
      ∃ r ∈ rows, ∃ c ∈ cols, e = { row := r, col := c, to := to } := by
  constructor
  · intro he
    simp only [gateTritEdits, List.mem_flatMap, List.mem_map] at he
    obtain ⟨r, hr, c, hc, rfl⟩ := he
    exact ⟨r, hr, c, hc, rfl⟩
  · rintro ⟨r, hr, c, hc, rfl⟩
    simp only [gateTritEdits, List.mem_flatMap, List.mem_map]
    exact ⟨r, hr, c, hc, rfl⟩

theorem gateTritEdits_valid {L : WLayer} {rows cols : List Nat} {to : WTrit}
    (hb : gateBounds L rows cols) :
    ∀ e ∈ gateTritEdits rows cols to, TritEdit.InBounds L e := by
  intro e he
  rw [mem_gateTritEdits] at he
  obtain ⟨r, hr, c, hc, rfl⟩ := he
  exact ⟨hb.2.2.1 r hr, hb.2.2.2 c hc⟩

theorem gateTritEdits_to {rows cols : List Nat} {to : WTrit} :
    ∀ e ∈ gateTritEdits rows cols to, e.to = to := by
  intro e he
  rw [mem_gateTritEdits] at he
  obtain ⟨_, _, _, _, rfl⟩ := he
  rfl

/-- `LowRankGate` 在一层上的效果：条件不满足返回 `none`，否则顺序应用整批 tedit。 -/
def applyGateLayer (L : WLayer) (rows cols : List Nat) (to : WTrit) : Option WLayer :=
  if gateBounds L rows cols then applyAll L (gateTritEdits rows cols to) else none

theorem applyGateLayer_eq {L : WLayer} {rows cols : List Nat} {to : WTrit}
    (hb : gateBounds L rows cols) :
    applyGateLayer L rows cols to = applyAll L (gateTritEdits rows cols to) := by
  simp [applyGateLayer, hb]

theorem applyGateLayer_isSome_iff (L : WLayer) (rows cols : List Nat) (to : WTrit) :
    (applyGateLayer L rows cols to).isSome ↔ gateBounds L rows cols := by
  unfold applyGateLayer
  by_cases hb : gateBounds L rows cols
  · simp only [hb, ↓reduceIte]
    obtain ⟨L', hL'⟩ := applyAll_some_of_valid L (gateTritEdits rows cols to)
      (gateTritEdits_valid hb)
    simp [hL']
  · simp [hb]

theorem applyAll_some_shape {L L' : WLayer} {es : List TritEdit}
    (h : applyAll L es = some L') : L'.rows = L.rows ∧ L'.cols = L.cols := by
  induction es generalizing L with
  | nil =>
      simp only [applyAll, Option.some.injEq] at h
      subst h
      exact ⟨rfl, rfl⟩
  | cons e es ih =>
      simp only [applyAll] at h
      cases hset : applyOne L e with
      | none => simp [hset] at h
      | some L1 =>
          simp only [hset] at h
          have h1 := setTrit_some_shape hset
          obtain ⟨h2r, h2c⟩ := ih (L := L1) h
          exact ⟨h2r.trans h1.1, h2c.trans h1.2.1⟩

theorem applyAll_wf {L L' : WLayer} {es : List TritEdit}
    (hwf : L.Wf) (h : applyAll L es = some L') : L'.Wf := by
  induction es generalizing L with
  | nil =>
      simp only [applyAll, Option.some.injEq] at h
      subst h
      exact hwf
  | cons e es ih =>
      simp only [applyAll] at h
      cases hset : applyOne L e with
      | none => simp [hset] at h
      | some L1 =>
          simp only [hset] at h
          exact ih (L := L1) (WLayer.setTrit_wf hwf hset) h

theorem applyAll_pointwise_aux (L : WLayer) (es : List TritEdit) (to : WTrit)
    (hwf : L.Wf) (hto : ∀ e ∈ es, e.to = to)
    (hbounds : ∀ e ∈ es, TritEdit.InBounds L e) :
    ∀ (L' : WLayer), applyAll L es = some L' → ∀ idx : Nat,
      ((∃ e ∈ es, e.row * L.cols + e.col = idx) → L'.w[idx]? = some to) ∧
      (¬ (∃ e ∈ es, e.row * L.cols + e.col = idx) → L'.w[idx]? = L.w[idx]?) := by
  induction es generalizing L with
  | nil =>
      intro L' h idx
      simp only [applyAll, Option.some.injEq] at h
      subst h
      constructor
      · intro hmem
        rcases hmem with ⟨e, he, _⟩
        simp at he
      · intro _
        rfl
  | cons e es ih =>
      intro L' h idx
      simp only [applyAll] at h
      cases hset0 : applyOne L e with
      | none => simp [hset0] at h
      | some L1 =>
          simp only [hset0] at h
          have hset : L.setTrit e.row e.col e.to = some L1 := by
            simpa [applyOne] using hset0
          have hwf1 : L1.Wf := WLayer.setTrit_wf hwf hset
          have hshape := setTrit_some_shape hset
          have hrows1 : L1.rows = L.rows := hshape.1
          have hcols1 : L1.cols = L.cols := hshape.2.1
          have hto_e : e.to = to := hto e (by simp)
          have hto_rest : ∀ e' ∈ es, e'.to = to := by
            intro e' he'
            exact hto e' (by simp [he'])
          have hbounds_rest : ∀ e' ∈ es, TritEdit.InBounds L1 e' := by
            intro e' he'
            have hb' := hbounds e' (by simp [he'])
            unfold TritEdit.InBounds at hb' ⊢
            rw [hrows1, hcols1]
            exact hb'
          have ihL1 := ih L1 hwf1 hto_rest hbounds_rest L' h
          constructor
          · intro hmem
            rcases hmem with ⟨e', he', hidx⟩
            rw [List.mem_cons] at he'
            rcases he' with rfl | he'tail
            · have hL1 : L1.w[idx]? = some to := by
                have ht := setTrit_target hwf hset
                rw [hidx, hto_e] at ht
                exact ht
              by_cases htail : ∃ e'' ∈ es, e''.row * L1.cols + e''.col = idx
              · exact (ihL1 idx).1 htail
              · have hsame := (ihL1 idx).2 htail
                rwa [hsame]
            · have htailL1 : ∃ e'' ∈ es, e''.row * L1.cols + e''.col = idx := by
                refine ⟨e', he'tail, ?_⟩
                rw [hcols1]
                exact hidx
              exact (ihL1 idx).1 htailL1
          · intro hno
            have hhead_ne : e.row * L.cols + e.col ≠ idx := by
              intro heq
              exact hno ⟨e, by simp, heq⟩
            have htailNo : ¬ (∃ e' ∈ es, e'.row * L.cols + e'.col = idx) := by
              intro hmem
              rcases hmem with ⟨e', he', hidx⟩
              exact hno ⟨e', by simp [he'], hidx⟩
            have htailNoL1 : ¬ (∃ e' ∈ es, e'.row * L1.cols + e'.col = idx) := by
              intro hmem
              apply htailNo
              rcases hmem with ⟨e', he', hidx⟩
              refine ⟨e', he', ?_⟩
              rw [hcols1] at hidx
              exact hidx
            have hsame := (ihL1 idx).2 htailNoL1
            have hother := setTrit_other hset (Ne.symm hhead_ne)
            exact hsame.trans hother

theorem gateLayer_sets_target {L L' : WLayer} (hwf : L.Wf)
    {rows cols : List Nat} {to : WTrit} {r c : Nat}
    (h : applyGateLayer L rows cols to = some L')
    (hr : r ∈ rows) (hc : c ∈ cols) :
    L'.w[r * L.cols + c]? = some to := by
  have hb : gateBounds L rows cols := by
    have hs : (applyGateLayer L rows cols to).isSome := by simp [h]
    exact (applyGateLayer_isSome_iff L rows cols to).mp hs
  have h' : applyAll L (gateTritEdits rows cols to) = some L' := by
    simpa [applyGateLayer_eq hb] using h
  have hp := applyAll_pointwise_aux L (gateTritEdits rows cols to) to hwf
    gateTritEdits_to (gateTritEdits_valid hb) L' h' (r * L.cols + c)
  apply hp.1
  refine ⟨{ row := r, col := c, to := to }, ?_, rfl⟩
  rw [mem_gateTritEdits]
  exact ⟨r, hr, c, hc, rfl⟩

theorem index_eq_of_mul_add_eq {cols r r' c c' : Nat}
    (hc : c < cols) (hc' : c' < cols)
    (h : r' * cols + c' = r * cols + c) : r' = r ∧ c' = c := by
  have hr : r' = r := by
    by_cases hlt : r' < r
    · exfalso
      have h1 : (r' + 1) * cols ≤ r * cols :=
        Nat.mul_le_mul_right cols (Nat.succ_le_of_lt hlt)
      have h2 : r' * cols + c' < (r' + 1) * cols := by
        rw [Nat.succ_mul]
        exact Nat.add_lt_add_left hc' _
      have h3 : r * cols ≤ r * cols + c := Nat.le_add_right _ _
      omega
    · by_cases hgt : r < r'
      · exfalso
        have h1 : (r + 1) * cols ≤ r' * cols :=
          Nat.mul_le_mul_right cols (Nat.succ_le_of_lt hgt)
        have h2 : r * cols + c < (r + 1) * cols := by
          rw [Nat.succ_mul]
          exact Nat.add_lt_add_left hc _
        omega
      · omega
  subst hr
  omega

theorem gateLayer_outside {L L' : WLayer} (hwf : L.Wf)
    {rows cols : List Nat} {to : WTrit} {r c : Nat}
    (h : applyGateLayer L rows cols to = some L')
    (hrow : r < L.rows) (hcol : c < L.cols)
    (hnot : r ∉ rows ∨ c ∉ cols) :
    L'.w[r * L.cols + c]? = L.w[r * L.cols + c]? := by
  have hb : gateBounds L rows cols := by
    have hs : (applyGateLayer L rows cols to).isSome := by simp [h]
    exact (applyGateLayer_isSome_iff L rows cols to).mp hs
  have h' : applyAll L (gateTritEdits rows cols to) = some L' := by
    simpa [applyGateLayer_eq hb] using h
  have hp := applyAll_pointwise_aux L (gateTritEdits rows cols to) to hwf
    gateTritEdits_to (gateTritEdits_valid hb) L' h' (r * L.cols + c)
  apply hp.2
  intro hex
  rcases hex with ⟨e, he, hidx⟩
  rw [mem_gateTritEdits] at he
  rcases he with ⟨r', hr', c', hc', rfl⟩
  have hrbound := hb.2.2.1 r' hr'
  have hcbound := hb.2.2.2 c' hc'
  rcases index_eq_of_mul_add_eq hcol hcbound hidx with ⟨rfl, rfl⟩
  rcases hnot with hr | hc
  · exact hr hr'
  · exact hc hc'

theorem gateLayer_shape {L L' : WLayer} {rows cols : List Nat} {to : WTrit}
    (h : applyGateLayer L rows cols to = some L') :
    L'.rows = L.rows ∧ L'.cols = L.cols := by
  have hb : gateBounds L rows cols := by
    have hs : (applyGateLayer L rows cols to).isSome := by simp [h]
    exact (applyGateLayer_isSome_iff L rows cols to).mp hs
  have h' : applyAll L (gateTritEdits rows cols to) = some L' := by
    simpa [applyGateLayer_eq hb] using h
  exact applyAll_some_shape h'

theorem gateLayer_wf {L L' : WLayer} (hwf : L.Wf) {rows cols : List Nat} {to : WTrit}
    (h : applyGateLayer L rows cols to = some L') : L'.Wf := by
  have hb : gateBounds L rows cols := by
    have hs : (applyGateLayer L rows cols to).isSome := by simp [h]
    exact (applyGateLayer_isSome_iff L rows cols to).mp hs
  have h' : applyAll L (gateTritEdits rows cols to) = some L' := by
    simpa [applyGateLayer_eq hb] using h
  exact applyAll_wf hwf h'

/-- `LowRankGate` 在网络层表上的效果：替换指定层，其他层不动。 -/
def applyGate (net : WLayers) (layer : Nat) (rows cols : List Nat) (to : WTrit) :
    Option WLayers :=
  match net[layer]? with
  | none => none
  | some L => (applyGateLayer L rows cols to).map (fun L' => net.set layer L')

theorem applyGate_isSome_iff (net : WLayers) (layer : Nat) (rows cols : List Nat)
    (to : WTrit) :
    (applyGate net layer rows cols to).isSome ↔
      ∃ L, net[layer]? = some L ∧ gateBounds L rows cols := by
  unfold applyGate
  cases hget : net[layer]? with
  | none => simp
  | some L => simp [applyGateLayer_isSome_iff]

theorem applyGate_eq_some {net net' : WLayers} {layer : Nat} {rows cols : List Nat}
    {to : WTrit} (h : applyGate net layer rows cols to = some net') :
    ∃ L L', net[layer]? = some L ∧ applyGateLayer L rows cols to = some L' ∧
      net' = net.set layer L' := by
  unfold applyGate at h
  cases hget : net[layer]? with
  | none => simp [hget] at h
  | some L =>
      simp only [hget, Option.map_eq_some_iff] at h
      obtain ⟨L', hgate, hset⟩ := h
      exact ⟨L, L', rfl, hgate, hset.symm⟩

theorem applyGate_length {net net' : WLayers} {layer : Nat} {rows cols : List Nat}
    {to : WTrit} (h : applyGate net layer rows cols to = some net') :
    net'.length = net.length := by
  obtain ⟨_, _, _, _, rfl⟩ := applyGate_eq_some h
  simp [List.length_set]

theorem applyGate_getElem?_other {net net' : WLayers} {layer i : Nat}
    {rows cols : List Nat} {to : WTrit}
    (h : applyGate net layer rows cols to = some net') (hne : i ≠ layer) :
    net'[i]? = net[i]? := by
  obtain ⟨_, _, _, _, rfl⟩ := applyGate_eq_some h
  simp [Ne.symm hne]

theorem applyGate_target {net net' : WLayers} {layer : Nat} {rows cols : List Nat}
    {to : WTrit} (h : applyGate net layer rows cols to = some net') :
    ∃ L L', net[layer]? = some L ∧ net'[layer]? = some L' ∧
      applyGateLayer L rows cols to = some L' := by
  obtain ⟨L, L', hget, hgate, rfl⟩ := applyGate_eq_some h
  have hlen : layer < net.length := by
    rcases List.getElem?_eq_some_iff.mp hget with ⟨hlen, _⟩
    exact hlen
  refine ⟨L, L', hget, ?_, hgate⟩
  simp [List.getElem?_set_self hlen]

-- @proof-triple positive: gateLayer_sets_target
-- @proof-triple negative: readout_none_iff
-- @proof-triple hardened: applyGate_target

end WeightProgram
end WSP

end TritFormal
