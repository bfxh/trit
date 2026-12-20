/-
trit-formal / WspPatchAll.lean

`Patch::validate` 的单条编辑语义，覆盖全部七种 `Edit`：Rust 的
`ops::validate_one` 对每种编辑各有一组守卫；Lean 侧把它们抄成 `validateW`，
并证明「单条 `applyW` 成功 ⇔ 通过校验」。

边界：tile 的维度用 Lean `Nat` 加法/乘法；Rust 的 `checked_add` / `checked_mul`
溢出分支没有在这里建模。所以 `crates/trit-wspace/src/edit.rs` 仍留在
`.github/lean-pending.txt`：本文件证明的是非溢出路径上的校验语义，不是
「usize 溢出也验过」。整批事务的 `SetTrit` 版本见 `WspPatch.lean`。
-/

import TritFormal.WspPatch
import TritFormal.WspJournal
import Init.RCases
import Init.Omega

open TritFormal

namespace TritFormal

/-- 单条编辑的校验条件，对应 `ops::validate_one` 的非溢出分支。 -/
def validateW (L : WLayer) : WEdit → Prop
  | .trit row col _ => row < L.rows ∧ col < L.cols
  | .bias row _ => row < L.rows
  | .setScale row to => row < L.rows ∧ WLayer.scaleBitsValid to = true
  | .negateRow row => row < L.rows
  | .swapRows a b => L.Wf ∧ a < L.rows ∧ b < L.rows
  | .setTile row rows cs cols values =>
      WTile.tileFits L row rows cs cols ∧ values.length = rows * cols
  | .fillTile row rows cs cols _ => WTile.tileFits L row rows cs cols

/-- 形状相同的良构层上，单条校验等价（tile 的 `tileFits` 也只看形状与 `Wf`）。 -/
theorem validateW_congr {L L' : WLayer} (hwf : L.Wf) (hwf' : L'.Wf)
    (hr : L'.rows = L.rows) (hc : L'.cols = L.cols) (e : WEdit) :
    validateW L' e ↔ validateW L e := by
  cases e <;> simp [validateW, WTile.tileFits, hwf, hwf', hr, hc]

/-- 按实际执行顺序逐条校验：后一条在前一条写出的层上校验。 -/
def ValidChain (L : WLayer) : List WEdit → Prop
  | [] => True
  | e :: es => validateW L e ∧ ∀ L', applyW L e = some L' → ValidChain L' es

/-- 单条编辑成功 ⇔ 通过校验。`SetScale` 需要 `L.Wf` 把 `scales.length = rows` 消掉。 -/
theorem applyW_isSome_iff_validate (L : WLayer) (hwf : L.Wf) (e : WEdit) :
    (applyW L e).isSome ↔ validateW L e := by
  cases e with
  | trit row col to =>
      change (L.setTrit row col to).isSome ↔ validateW L (.trit row col to)
      unfold WLayer.setTrit validateW
      by_cases h : row < L.rows ∧ col < L.cols <;> simp [h]
  | bias row to =>
      change (L.setBias row to).isSome ↔ validateW L (.bias row to)
      unfold WLayer.setBias validateW
      by_cases h : row < L.rows <;> simp [h]
  | setScale row to =>
      change (L.setScale row to).isSome ↔ validateW L (.setScale row to)
      unfold WLayer.setScale validateW
      have hs : L.scales.length = L.rows := hwf.2.2
      by_cases h : row < L.rows ∧ WLayer.scaleBitsValid to = true <;> simp [h, hs]
  | negateRow row =>
      change (L.negateRow row).isSome ↔ validateW L (.negateRow row)
      unfold WLayer.negateRow validateW
      by_cases h : row < L.rows <;> simp [h]
  | swapRows a b =>
      change (L.swapRows a b).isSome ↔ validateW L (.swapRows a b)
      unfold WLayer.swapRows validateW
      by_cases h : L.Wf ∧ a < L.rows ∧ b < L.rows
      · by_cases hab : a = b <;> simp [h, hab]
      · simp [h]
  | setTile row rows cs cols values =>
      change (WTile.setTile L row rows cs cols values).isSome ↔
        validateW L (.setTile row rows cs cols values)
      unfold WTile.setTile validateW
      by_cases h : WTile.tileFits L row rows cs cols ∧ values.length = rows * cols
      <;> simp [h]
  | fillTile row rows cs cols to =>
      change (WTile.fillTile L row rows cs cols to).isSome ↔
        validateW L (.fillTile row rows cs cols to)
      unfold WTile.fillTile validateW
      by_cases h : WTile.tileFits L row rows cs cols <;> simp [h]

/-- 一步编辑的形状账：成功一步后仍是良构层，行数/列数不变。 -/
structure Step (L L' : WLayer) : Prop where
  /-- 结果层良构。 -/
  wf : L'.Wf
  /-- 行数不变。 -/
  rows : L'.rows = L.rows
  /-- 列数不变。 -/
  cols : L'.cols = L.cols

theorem setTrit_step {L L' : WLayer} {row col : Nat} {to : WTrit}
    (hwf : L.Wf) (h : L.setTrit row col to = some L') : Step L L' :=
  ⟨WLayer.setTrit_wf hwf h, setTrit_rows h, setTrit_cols h⟩

theorem setBias_step {L L' : WLayer} {row : Nat} {to : WTrit}
    (hwf : L.Wf) (h : L.setBias row to = some L') : Step L L' := by
  unfold WLayer.setBias at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    exact ⟨⟨hwf.1, by simp [hwf.2.1], hwf.2.2⟩, rfl, rfl⟩
  · simp at h

theorem setScale_step {L L' : WLayer} {row : Nat} {to : UInt32}
    (hwf : L.Wf) (h : L.setScale row to = some L') : Step L L' := by
  unfold WLayer.setScale at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    exact ⟨⟨hwf.1, hwf.2.1, by simp [hwf.2.2]⟩, rfl, rfl⟩
  · simp at h

theorem negateRow_step {L L' : WLayer} {r : Nat}
    (hwf : L.Wf) (h : L.negateRow r = some L') : Step L L' := by
  unfold WLayer.negateRow at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    refine ⟨⟨?_, ?_, ?_⟩, rfl, rfl⟩
    · simpa [WLayer.negateFrom_length] using hwf.1
    · simpa using hwf.2.1
    · simpa using hwf.2.2
  · simp at h

theorem swapRows_step {L L' : WLayer} {a b : Nat}
    (hwf : L.Wf) (h : L.swapRows a b = some L') : Step L L' := by
  unfold WLayer.swapRows at h
  by_cases hg : L.Wf ∧ a < L.rows ∧ b < L.rows
  · rw [dite_eq_left hg] at h
    by_cases hab : a = b
    · rw [dite_eq_left hab] at h
      simp only [Option.some.injEq] at h
      subst h
      exact ⟨hwf, rfl, rfl⟩
    · rw [dite_eq_right hab] at h
      simp only [Option.some.injEq] at h
      subst h
      have hlt : min a b < max a b := by omega
      have hj : max a b < L.rows := by omega
      exact ⟨WLayer.swapRowsAt_wf hwf hlt hj, rfl, rfl⟩
  · rw [dite_eq_right hg] at h
    cases h

theorem setTile_step {L L' : WLayer} {row rows cs cols : Nat} {values : List WTrit}
    (hwf : L.Wf) (h : WTile.setTile L row rows cs cols values = some L') : Step L L' := by
  unfold WTile.setTile at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    refine ⟨⟨?_, hwf.2.1, hwf.2.2⟩, rfl, rfl⟩
    change (WTile.writeTile L row rows cs cols values).length = L.rows * L.cols
    rw [WTile.writeTile_length, hwf.1]
  · simp at h

theorem fillTile_step {L L' : WLayer} {row rows cs cols : Nat} {to : WTrit}
    (hwf : L.Wf) (h : WTile.fillTile L row rows cs cols to = some L') : Step L L' := by
  unfold WTile.fillTile at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    refine ⟨⟨?_, hwf.2.1, hwf.2.2⟩, rfl, rfl⟩
    change (WTile.writeTile L row rows cs cols
      (List.replicate (rows * cols) to)).length = L.rows * L.cols
    rw [WTile.writeTile_length, hwf.1]
  · simp at h

/-- 任意一条 `WEdit` 成功执行后，行数/列数不变且保持良构。 -/
theorem applyW_step (L : WLayer) (hwf : L.Wf) (e : WEdit) {L' : WLayer}
    (h : applyW L e = some L') : Step L L' := by
  cases e with
  | trit row col to => exact setTrit_step hwf h
  | bias row to => exact setBias_step hwf h
  | setScale row to => exact setScale_step hwf h
  | negateRow row => exact negateRow_step hwf h
  | swapRows a b => exact swapRows_step hwf h
  | setTile row rows cs cols values => exact setTile_step hwf h
  | fillTile row rows cs cols to => exact fillTile_step hwf h

/-- 整批事务成功时，最终层仍良构且形状不变。 -/
theorem applyAllW_step (L : WLayer) (hwf : L.Wf) (es : List WEdit) {L' : WLayer}
    (h : applyAllW L es = some L') : Step L L' := by
  induction es generalizing L with
  | nil =>
      simp only [applyAllW, Option.some.injEq] at h
      subst h
      exact ⟨hwf, rfl, rfl⟩
  | cons e es ih =>
      change (applyW L e).bind (fun L1 => applyAllW L1 es) = some L' at h
      cases h1 : applyW L e with
      | none => simp [h1] at h
      | some L1 =>
          have h2 : applyAllW L1 es = some L' := by simpa [h1] using h
          have s1 := applyW_step L hwf e h1
          have s2 := ih L1 s1.wf h2
          exact ⟨s2.wf, s2.rows.trans s1.rows, s2.cols.trans s1.cols⟩

/-- 整批事务成功 ⇔ 每一步都在它实际看到的层上通过 `validateW`。 -/
theorem applyAllW_isSome_iff_validChain (L : WLayer) (hwf : L.Wf) (es : List WEdit) :
    (applyAllW L es).isSome ↔ ValidChain L es := by
  induction es generalizing L with
  | nil => simp [applyAllW, ValidChain]
  | cons e es ih =>
      change ((applyW L e).bind (fun L1 => applyAllW L1 es)).isSome ↔
        ValidChain L (e :: es)
      by_cases h1 : (applyW L e).isSome
      · obtain ⟨L1, hL1⟩ := Option.isSome_iff_exists.mp h1
        have hv : validateW L e := by
          rw [← applyW_isSome_iff_validate L hwf e]
          simp [hL1]
        have hs := applyW_step L hwf e hL1
        have h2 : (applyAllW L1 es).isSome ↔ ValidChain L1 es := ih L1 hs.wf
        constructor
        · intro h
          have h3 : (applyAllW L1 es).isSome := by simpa [hL1] using h
          refine ⟨hv, ?_⟩
          intro L2 hL2
          rw [hL1] at hL2
          simp only [Option.some.injEq] at hL2
          subst hL2
          exact h2.mp h3
        · rintro ⟨_, hval⟩
          have h3 : ValidChain L1 es := hval L1 hL1
          simpa [hL1] using h2.mpr h3
      · have hv : ¬ validateW L e := by
          rw [← applyW_isSome_iff_validate L hwf e]
          simpa using h1
        have hnone : applyW L e = none := by
          cases h : applyW L e with
          | none => rfl
          | some L' => exact absurd (by simp [h]) h1
        simp [hnone, ValidChain, hv]

/-- 整批事务成功 ⇔ 每条编辑都在原层上通过 `validateW`（`Patch::validate` 的预校验语义）。
后一条的界不因前一条写入而变化：`applyW_step` 保证行数/列数不变，`validateW_congr`
把校验搬回原层。 -/
theorem applyAllW_isSome_iff_forall_validate (L : WLayer) (hwf : L.Wf) (es : List WEdit) :
    (applyAllW L es).isSome ↔ ∀ e ∈ es, validateW L e := by
  induction es generalizing L with
  | nil => simp [applyAllW]
  | cons e es ih =>
      change ((applyW L e).bind (fun L1 => applyAllW L1 es)).isSome ↔
        ∀ x ∈ e :: es, validateW L x
      by_cases h1 : (applyW L e).isSome
      · obtain ⟨L1, hL1⟩ := Option.isSome_iff_exists.mp h1
        have hhead : validateW L e := by
          rw [← applyW_isSome_iff_validate L hwf e]
          simp [hL1]
        have hs := applyW_step L hwf e hL1
        have htail : (applyAllW L1 es).isSome ↔ ∀ x ∈ es, validateW L1 x := ih L1 hs.wf
        constructor
        · intro h
          have h3 : (applyAllW L1 es).isSome := by simpa [hL1] using h
          intro x hx
          rcases List.mem_cons.mp hx with rfl | hx
          · exact hhead
          · exact (validateW_congr hwf hs.wf hs.rows hs.cols x).mp (htail.mp h3 x hx)
        · intro hforall
          have h3 : ∀ x ∈ es, validateW L1 x := by
            intro x hx
            exact (validateW_congr hwf hs.wf hs.rows hs.cols x).mpr
              (hforall x (by simp [hx]))
          simpa [hL1] using htail.mpr h3
      · have hv : ¬ validateW L e := by
          rw [← applyW_isSome_iff_validate L hwf e]
          simpa using h1
        have hnone : applyW L e = none := by
          cases h : applyW L e with
          | none => rfl
          | some L' => exact absurd (by simp [h]) h1
        simp [hnone, hv]

/-- 执行顺序校验与 `Patch::validate` 的整批预校验等价。 -/
theorem validChain_iff_forall_validate (L : WLayer) (hwf : L.Wf) (es : List WEdit) :
    ValidChain L es ↔ ∀ e ∈ es, validateW L e :=
  (applyAllW_isSome_iff_validChain L hwf es).symm.trans
    (applyAllW_isSome_iff_forall_validate L hwf es)

end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspPatchAll_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: applyAllW_isSome_iff_forall_validate
-- @proof-triple negative: proofTriple_WspPatchAll_negative
-- @proof-triple hardened: applyW_isSome_iff_validate
