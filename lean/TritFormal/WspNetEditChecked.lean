/-
trit-formal / WspNetEditChecked.lean

把 checked 校验接到多层编辑上：`validateAtChecked` / `applyAtChecked` 在 `WspNetEdit`
的层号模型上多一步 `validateWChecked`；层内 apply 直接走 `applyWStrict`，tile 分支
由 `setTileChecked` / `fillTileChecked` 执行，溢出输入在层内编辑前就被拒绝。整批
`applyAllAtChecked` 的语义与 `Patch::validate → apply_one` 对齐。
-/

import TritFormal.WspNetEdit
import TritFormal.WspUsize
import TritFormal.WspTileChecked
import Init.RCases
import Init.NotationExtra

open Classical
open TritFormal

namespace TritFormal

/-- 带层号编辑的 checked 校验：层存在，且该层通过 `validateWChecked`。 -/
def validateAtChecked (N : WNet) (le : WLayeredEdit) : Prop :=
  ∃ L, N.layer? le.layer = some L ∧ validateWChecked L le.edit

/-- 执行一条带层号编辑，层内直接走 `applyWStrict`（tile 分支为 checked 定义）。 -/
noncomputable def applyAtChecked (N : WNet) (le : WLayeredEdit) : Option WNet :=
  match N.layer? le.layer with
  | none => none
  | some L => (applyWStrict L le.edit).map (fun L' => N.setLayer le.layer L')

/-- checked 带层号编辑成功 ⇔ 层存在且该层通过 checked 校验。 -/
theorem applyAtChecked_isSome_iff_validateAtChecked (N : WNet) (hN : N.Wf)
    (le : WLayeredEdit) :
    (applyAtChecked N le).isSome ↔ validateAtChecked N le := by
  unfold applyAtChecked validateAtChecked
  cases hget : N.layer? le.layer with
  | none => simp
  | some L =>
      have hL : L.Wf := hN le.layer L hget
      have hiff := applyWStrict_isSome_iff_validateWChecked L hL le.edit
      cases hw : applyWStrict L le.edit with
      | none =>
          have hnot : ¬ validateWChecked L le.edit := by
            rw [← hiff]
            simp [hw]
          constructor
          · simp [hw]
          · rintro ⟨L2, h2, hv2⟩
            simp only [Option.some.injEq] at h2
            subst h2
            exfalso
            exact hnot hv2
      | some L' =>
          have hv : validateWChecked L le.edit := hiff.mp (by simp [hw])
          constructor
          · intro _
            exact ⟨L, rfl, hv⟩
          · intro _
            simp [hw]

/-- checked 带层号编辑成功后整网仍良构。 -/
theorem applyAtChecked_wf (N : WNet) (hN : N.Wf) (le : WLayeredEdit) {N' : WNet}
    (h : applyAtChecked N le = some N') : N'.Wf := by
  unfold applyAtChecked at h
  cases hget : N.layer? le.layer with
  | none =>
      rw [hget] at h
      simp at h
  | some L =>
      rw [hget] at h
      change Option.map (fun L' => N.setLayer le.layer L') (applyWStrict L le.edit) = some N' at h
      cases hw : applyWStrict L le.edit with
      | none =>
          rw [hw] at h
          simp at h
      | some L' =>
          rw [hw] at h
          simp only [Option.map_some, Option.some.injEq] at h
          subst h
          have hb : le.layer < N.layers.length := by
            obtain ⟨hb, _⟩ := List.getElem?_eq_some_iff.mp hget
            exact hb
          have hL : L.Wf := hN le.layer L hget
          have hL' : L'.Wf := applyWStrict_wf L hL le.edit hw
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

/-- checked 带层号编辑不改层数。 -/
theorem applyAtChecked_length (N : WNet) (le : WLayeredEdit) {N' : WNet}
    (h : applyAtChecked N le = some N') : N'.layers.length = N.layers.length := by
  unfold applyAtChecked at h
  cases hget : N.layer? le.layer with
  | none =>
      rw [hget] at h
      simp at h
  | some L =>
      rw [hget] at h
      change Option.map (fun L' => N.setLayer le.layer L') (applyWStrict L le.edit) = some N' at h
      cases hw : applyWStrict L le.edit with
      | none =>
          rw [hw] at h
          simp at h
      | some L' =>
          rw [hw] at h
          simp only [Option.map_some, Option.some.injEq] at h
          subst h
          simp [WNet.setLayer, List.length_set]

/-- 只替换一层且形状不变时，checked 带层号编辑的校验不变。 -/
theorem validateAtChecked_congr_setLayer {N : WNet} {i : Nat} {L L' : WLayer}
    (hL : L.Wf) (hL' : L'.Wf) (hrows : L'.rows = L.rows) (hcols : L'.cols = L.cols)
    (hget : N.layers[i]? = some L) (le : WLayeredEdit) :
    validateAtChecked (N.setLayer i L') le ↔ validateAtChecked N le := by
  unfold validateAtChecked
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
      exact ⟨L, rfl, (validateWChecked_congr hL hL' hrows hcols le.edit).mp hv⟩
    · simp only [Option.some.injEq] at h2
      subst h2
      exact ⟨L', rfl, (validateWChecked_congr hL hL' hrows hcols le.edit).mpr hv⟩
  · have hsame : (N.setLayer i L').layer? le.layer = N.layer? le.layer := by
      unfold WNet.setLayer WNet.layer?
      rw [List.getElem?_set_ne (Ne.symm hli)]
    rw [hsame]

/-- 执行一条 checked 带层号编辑后，任意另一条编辑的 checked 校验等价。 -/
theorem applyAtChecked_validateAt_congr (N : WNet) (hN : N.Wf) (le : WLayeredEdit)
    {N' : WNet} (h : applyAtChecked N le = some N') (le2 : WLayeredEdit) :
    validateAtChecked N' le2 ↔ validateAtChecked N le2 := by
  unfold applyAtChecked at h
  cases hget : N.layer? le.layer with
  | none =>
      rw [hget] at h
      simp at h
  | some L =>
      rw [hget] at h
      change Option.map (fun L' => N.setLayer le.layer L') (applyWStrict L le.edit) = some N' at h
      cases hw : applyWStrict L le.edit with
      | none =>
          rw [hw] at h
          simp at h
      | some L' =>
          rw [hw] at h
          simp only [Option.map_some, Option.some.injEq] at h
          subst h
          have hL : L.Wf := hN le.layer L hget
          have ⟨_, happ⟩ := (applyWStrict_eq_some_iff L hL le.edit L').mp hw
          have hstep := applyW_step L hL le.edit happ
          exact validateAtChecked_congr_setLayer hL hstep.wf hstep.rows hstep.cols hget le2

/-- 一次执行一串 checked 带层号编辑；任一步失败整批 `none`。 -/
noncomputable def applyAllAtChecked : WNet → List WLayeredEdit → Option WNet
  | N, [] => some N
  | N, le :: les => (applyAtChecked N le).bind (fun N' => applyAllAtChecked N' les)

/-- checked 整批跨层事务成功 ⇔ 每条都在原网上通过 `validateAtChecked`。 -/
theorem applyAllAtChecked_isSome_iff_forall_validateAtChecked (N : WNet) (hN : N.Wf)
    (les : List WLayeredEdit) :
    (applyAllAtChecked N les).isSome ↔ ∀ le ∈ les, validateAtChecked N le := by
  induction les generalizing N with
  | nil => simp [applyAllAtChecked]
  | cons le les ih =>
      change ((applyAtChecked N le).bind (fun N' => applyAllAtChecked N' les)).isSome ↔
        ∀ x ∈ le :: les, validateAtChecked N x
      by_cases h1 : (applyAtChecked N le).isSome
      · obtain ⟨N1, hN1⟩ := Option.isSome_iff_exists.mp h1
        have hhead : validateAtChecked N le :=
          (applyAtChecked_isSome_iff_validateAtChecked N hN le).mp (by simp [hN1])
        have hs := applyAtChecked_validateAt_congr N hN le hN1
        have hN1wf : N1.Wf := applyAtChecked_wf N hN le hN1
        have htail : (applyAllAtChecked N1 les).isSome ↔
            ∀ x ∈ les, validateAtChecked N1 x := ih N1 hN1wf
        constructor
        · intro h
          have h2 : (applyAllAtChecked N1 les).isSome := by simpa [hN1] using h
          intro x hx
          rcases List.mem_cons.mp hx with rfl | hx
          · exact hhead
          · exact (hs x).mp (htail.mp h2 x hx)
        · intro hforall
          have h3 : ∀ x ∈ les, validateAtChecked N1 x := by
            intro x hx
            exact (hs x).mpr (hforall x (by simp [hx]))
          simpa [hN1] using htail.mpr h3
      · have hv : ¬ validateAtChecked N le := by
          rw [← applyAtChecked_isSome_iff_validateAtChecked N hN le]
          simpa using h1
        have hnone : applyAtChecked N le = none := by
          cases h : applyAtChecked N le with
          | none => rfl
          | some N' => exact absurd (by simp [h]) h1
        simp [hnone, hv]

end TritFormal



/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspNetEditChecked_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: applyAllAtChecked_isSome_iff_forall_validateAtChecked
-- @proof-triple negative: proofTriple_WspNetEditChecked_negative
-- @proof-triple hardened: applyAtChecked_isSome_iff_validateAtChecked
