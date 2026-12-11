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

import TritFormal.WspJournal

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

end TritFormal
