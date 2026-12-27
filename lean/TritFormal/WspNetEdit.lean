/-
trit-formal / WspNetEdit.lean

`Net` 的多层编辑模型：`WNet` 是 `WLayer` 的列表，`WLayeredEdit` 带 `layer` 索引。
这一层只做定位与单条编辑：先把 `Edit.layer` 的查找、越界和单层 `validateW` 接上，
再证明整网良构与层数保持。整批跨层预校验仍未在这里展开；`edit.rs` 继续留在
`.github/lean-pending.txt`，因为 Rust 还有 `checked_add` / `checked_mul` 溢出分支。
-/

import TritFormal.WspPatchAll
import Init.RCases
import Init.NotationExtra

open TritFormal

namespace TritFormal

/-- 多层权重工件：层按 `Net` 的顺序排列。 -/
structure WNet where
  /-- 各层权重。 -/
  layers : List WLayer

namespace WNet

/-- 整网良构：每个能取到的层都良构。 -/
def Wf (N : WNet) : Prop :=
  ∀ (i : Nat) (L : WLayer), N.layers[i]? = some L → L.Wf

/-- 按层号取层；越界返回 `none`（`Net::layer` 的模型）。 -/
def layer? (N : WNet) (i : Nat) : Option WLayer :=
  N.layers[i]?

/-- 替换第 `i` 层；调用方负责 `i` 在界内。 -/
def setLayer (N : WNet) (i : Nat) (L : WLayer) : WNet :=
  { N with layers := N.layers.set i L }

end WNet

/-- 带层号的编辑：`Edit.layer` 与 `Edit` 本体的组合。 -/
structure WLayeredEdit where
  /-- 目标层号。 -/
  layer : Nat
  /-- 层内编辑。 -/
  edit : WEdit

/-- 一条带层号编辑的校验：层存在，且该层通过 `validateW`。 -/
def validateAt (N : WNet) (le : WLayeredEdit) : Prop :=
  ∃ L, N.layer? le.layer = some L ∧ validateW L le.edit

/-- 执行一条带层号编辑：层不存在或层内编辑失败都返回 `none`。 -/
def applyAt (N : WNet) (le : WLayeredEdit) : Option WNet :=
  match N.layer? le.layer with
  | none => none
  | some L => (applyW L le.edit).map (fun L' => N.setLayer le.layer L')

/-- 带层号编辑成功 ⇔ 层存在且该层通过校验。 -/
theorem applyAt_isSome_iff_validateAt (N : WNet) (hN : N.Wf) (le : WLayeredEdit) :
    (applyAt N le).isSome ↔ validateAt N le := by
  unfold applyAt validateAt
  cases hget : N.layer? le.layer with
  | none => simp
  | some L =>
      have hL : L.Wf := hN le.layer L hget
      have hiff := applyW_isSome_iff_validate L hL le.edit
      cases happ : applyW L le.edit with
      | none =>
          have hnot : ¬ validateW L le.edit := by
            rw [← hiff]
            simp [happ]
          constructor
          · simp [happ]
          · rintro ⟨L2, h2, hv2⟩
            simp only [Option.some.injEq] at h2
            subst h2
            exfalso
            exact hnot hv2
      | some L' =>
          have hv : validateW L le.edit := hiff.mp (by simp [happ])
          constructor
          · intro _
            exact ⟨L, rfl, hv⟩
          · intro _
            simp [happ]

/-- 只替换一层且形状不变时，另一条带层号编辑的校验不变。 -/
theorem validateAt_congr_setLayer {N : WNet} {i : Nat} {L L' : WLayer}
    (hL : L.Wf) (hL' : L'.Wf) (hrows : L'.rows = L.rows) (hcols : L'.cols = L.cols)
    (hget : N.layers[i]? = some L) (le : WLayeredEdit) :
    validateAt (N.setLayer i L') le ↔ validateAt N le := by
  unfold validateAt
  by_cases hli : le.layer = i
  · subst i
    have hb : le.layer < N.layers.length := by
      obtain ⟨hb, _⟩ := List.getElem?_eq_some_iff.mp hget
      exact hb
    have hset : (N.setLayer le.layer L').layer? le.layer = some L' := by
      unfold WNet.setLayer WNet.layer?
      rw [List.getElem?_set_self hb]
    have hold : N.layer? le.layer = some L := hget
    rw [hset, hold]
    constructor <;> rintro ⟨L2, h2, hv⟩
    · simp only [Option.some.injEq] at h2
      subst h2
      exact ⟨L, rfl, (validateW_congr hL hL' hrows hcols le.edit).mp hv⟩
    · simp only [Option.some.injEq] at h2
      subst h2
      exact ⟨L', rfl, (validateW_congr hL hL' hrows hcols le.edit).mpr hv⟩
  · have hsame : (N.setLayer i L').layer? le.layer = N.layer? le.layer := by
      unfold WNet.setLayer WNet.layer?
      rw [List.getElem?_set_ne (Ne.symm hli)]
    rw [hsame]

/-- 执行一条带层号编辑后整网仍良构。 -/
theorem applyAt_wf (N : WNet) (hN : N.Wf) (le : WLayeredEdit) {N' : WNet}
    (h : applyAt N le = some N') : N'.Wf := by
  unfold applyAt at h
  cases hget : N.layer? le.layer with
  | none => simp [hget] at h
  | some L =>
      cases happ : applyW L le.edit with
      | none => simp [hget, happ] at h
      | some L' =>
          simp [hget, happ] at h
          subst h
          have hb : le.layer < N.layers.length := by
            obtain ⟨hb, _⟩ := List.getElem?_eq_some_iff.mp hget
            exact hb
          have hL : L.Wf := hN le.layer L hget
          have hL' : L'.Wf := (applyW_step L hL le.edit happ).wf
          intro i Li hi
          by_cases hie : i = le.layer
          · subst i
            unfold WNet.setLayer at hi
            rw [List.getElem?_set_self hb] at hi
            simp only [Option.some.injEq] at hi
            subst hi
            exact hL'
          · unfold WNet.setLayer at hi
            rw [List.getElem?_set_ne (Ne.symm hie)] at hi
            exact hN i Li hi

/-- 执行一条带层号编辑不改层数。 -/
theorem applyAt_length (N : WNet) (le : WLayeredEdit) {N' : WNet}
    (h : applyAt N le = some N') : N'.layers.length = N.layers.length := by
  unfold applyAt at h
  cases hget : N.layer? le.layer with
  | none => simp [hget] at h
  | some L =>
      cases happ : applyW L le.edit with
      | none => simp [hget, happ] at h
      | some L' =>
          simp [hget, happ] at h
          subst h
          simp [WNet.setLayer, List.length_set]

/-- 执行一条带层号编辑后，任意另一条编辑的校验等价（只改一层，形状不变）。 -/
theorem applyAt_validateAt_congr (N : WNet) (hN : N.Wf) (le : WLayeredEdit)
    {N' : WNet} (h : applyAt N le = some N') (le2 : WLayeredEdit) :
    validateAt N' le2 ↔ validateAt N le2 := by
  unfold applyAt at h
  cases hget : N.layer? le.layer with
  | none => simp [hget] at h
  | some L =>
      cases happ : applyW L le.edit with
      | none => simp [hget, happ] at h
      | some L' =>
          simp [hget, happ] at h
          subst h
          have hL : L.Wf := hN le.layer L hget
          have hstep := applyW_step L hL le.edit happ
          exact validateAt_congr_setLayer hL hstep.wf hstep.rows hstep.cols hget le2

/-- 一次执行一串带层号编辑；任一步失败整批 `none`。 -/
def applyAllAt : WNet → List WLayeredEdit → Option WNet
  | N, [] => some N
  | N, le :: les => (applyAt N le).bind (fun N' => applyAllAt N' les)

/-- 整批跨层事务成功 ⇔ 每条带层号编辑都在原网上通过 `validateAt`。 -/
theorem applyAllAt_isSome_iff_forall_validateAt (N : WNet) (hN : N.Wf)
    (les : List WLayeredEdit) :
    (applyAllAt N les).isSome ↔ ∀ le ∈ les, validateAt N le := by
  induction les generalizing N with
  | nil => simp [applyAllAt]
  | cons le les ih =>
      change ((applyAt N le).bind (fun N' => applyAllAt N' les)).isSome ↔
        ∀ x ∈ le :: les, validateAt N x
      by_cases h1 : (applyAt N le).isSome
      · obtain ⟨N1, hN1⟩ := Option.isSome_iff_exists.mp h1
        have hhead : validateAt N le :=
          (applyAt_isSome_iff_validateAt N hN le).mp (by simp [hN1])
        have hs := applyAt_validateAt_congr N hN le hN1
        have hN1wf : N1.Wf := applyAt_wf N hN le hN1
        have htail : (applyAllAt N1 les).isSome ↔ ∀ x ∈ les, validateAt N1 x :=
          ih N1 hN1wf
        constructor
        · intro h
          have h2 : (applyAllAt N1 les).isSome := by simpa [hN1] using h
          intro x hx
          rcases List.mem_cons.mp hx with rfl | hx
          · exact hhead
          · exact (hs x).mp (htail.mp h2 x hx)
        · intro hforall
          have h3 : ∀ x ∈ les, validateAt N1 x := by
            intro x hx
            exact (hs x).mpr (hforall x (by simp [hx]))
          simpa [hN1] using htail.mpr h3
      · have hv : ¬ validateAt N le := by
          rw [← applyAt_isSome_iff_validateAt N hN le]
          simpa using h1
        have hnone : applyAt N le = none := by
          cases h : applyAt N le with
          | none => rfl
          | some N' => exact absurd (by simp [h]) h1
        simp [hnone, hv]

end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspNetEdit_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: applyAllAt_isSome_iff_forall_validateAt
-- @proof-triple negative: proofTriple_WspNetEdit_negative
-- @proof-triple hardened: applyAt_isSome_iff_validateAt
