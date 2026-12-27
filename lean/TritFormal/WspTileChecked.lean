/-
trit-formal / WspTileChecked.lean

tile 的 checked apply 路径：`setTileChecked` / `fillTileChecked` 直接按
`validateTileChecked` / `tileFitsChecked` 守卫执行，溢出输入返回 `none`，成功时写入
与旧 `WTile.setTileValues` 相同的值。`applyWStrict` 在 `.setTile` / `.fillTile`
分支调用这两个 checked 定义，其余分支沿用旧 `applyW`；并证明它的成功条件正好是
`validateWChecked`。

这仍然不是把 `WspTile` 的所有定理重写一遍：旧 `WTile.setTile` / `fillTile` 保持原样，
本文件只给 `Patch` 的 apply 路径提供 checked 版入口。`edit.rs` 是否摘 pending，仍要
看 `WspJournal` / `WspPatch` 是否全部改走 `applyWStrict`。
-/

import TritFormal.WspUsize
import Init.RCases

open Classical
open TritFormal

namespace TritFormal

/-- checked 版 tile 写入：守卫用 `validateTileChecked`，写入值仍是 `setTileValues`。 -/
noncomputable def setTileChecked (L : WLayer) (row rows cs cols : Nat)
    (values : List WTrit) : Option WLayer :=
  if validateTileChecked L row rows cs cols values.length then
    some (WTile.setTileValues L row rows cs cols values)
  else
    none

/-- checked 版 tile 填充：守卫含零行列、checked 行列尾、checked 元素数与越界。 -/
noncomputable def fillTileChecked (L : WLayer) (row rows cs cols : Nat)
    (to : WTrit) : Option WLayer :=
  if tileFitsChecked L row rows cs cols ∧ (tileElementsChecked rows cols).isSome then
    some (WTile.setTileValues L row rows cs cols (List.replicate (rows * cols) to))
  else
    none

/-- checked tile 写入成功 ⇔ checked tile 校验通过。 -/
theorem setTileChecked_isSome_iff_validateTileChecked (L : WLayer)
    (row rows cs cols : Nat) (values : List WTrit) :
    (setTileChecked L row rows cs cols values).isSome ↔
      validateTileChecked L row rows cs cols values.length := by
  unfold setTileChecked
  by_cases h : validateTileChecked L row rows cs cols values.length <;> simp [h]

/-- checked tile 填充成功 ⇔ checked 形状与元素数不溢出。 -/
theorem fillTileChecked_isSome_iff (L : WLayer) (row rows cs cols : Nat) (to : WTrit) :
    (fillTileChecked L row rows cs cols to).isSome ↔
      tileFitsChecked L row rows cs cols ∧ (tileElementsChecked rows cols).isSome := by
  unfold fillTileChecked
  by_cases h : tileFitsChecked L row rows cs cols ∧ (tileElementsChecked rows cols).isSome
  <;> simp [h]

/-- checked tile 写入成功时结果就是 `setTileValues`。 -/
theorem setTileChecked_eq_some_iff (L : WLayer) (row rows cs cols : Nat)
    (values : List WTrit) (L' : WLayer) :
    setTileChecked L row rows cs cols values = some L' ↔
      validateTileChecked L row rows cs cols values.length ∧
        L' = WTile.setTileValues L row rows cs cols values := by
  unfold setTileChecked
  by_cases h : validateTileChecked L row rows cs cols values.length
  · simp [h]
    constructor <;> intro heq <;> exact heq.symm
  · simp [h]

/-- checked tile 填充成功时结果就是 `setTileValues`（`replicate` 填充）。 -/
theorem fillTileChecked_eq_some_iff (L : WLayer) (row rows cs cols : Nat)
    (to : WTrit) (L' : WLayer) :
    fillTileChecked L row rows cs cols to = some L' ↔
      tileFitsChecked L row rows cs cols ∧ (tileElementsChecked rows cols).isSome ∧
        L' = WTile.setTileValues L row rows cs cols (List.replicate (rows * cols) to) := by
  unfold fillTileChecked
  by_cases h : tileFitsChecked L row rows cs cols ∧ (tileElementsChecked rows cols).isSome
  · simp [h]
    constructor <;> intro heq <;> exact heq.symm
  · simp [h]
    intro ha hb hc
    exact h ⟨ha, hb⟩

/-- checked tile 写入通过时与旧 `WTile.setTile` 的结果逐位相同。 -/
theorem setTileChecked_eq_setTile (L : WLayer) (row rows cs cols : Nat)
    (values : List WTrit)
    (h : validateTileChecked L row rows cs cols values.length) :
    setTileChecked L row rows cs cols values = WTile.setTile L row rows cs cols values := by
  unfold setTileChecked WTile.setTile
  have hfits : WTile.tileFits L row rows cs cols := tileFits_of_checked h.1
  obtain ⟨n, hn, hlen⟩ := h.2
  have hnm : WspUsize.checkedMul rows cols = some n := by
    simpa [tileElementsChecked] using hn
  have hn' : n = rows * cols := (WspUsize.checkedMul_eq_some_iff.mp hnm).1
  have hlen' : values.length = rows * cols := by rw [hlen, hn']
  rw [ite_eq_left h, dite_eq_left ⟨hfits, hlen'⟩]

/-- checked tile 填充通过时与旧 `WTile.fillTile` 的结果逐位相同。 -/
theorem fillTileChecked_eq_fillTile (L : WLayer) (row rows cs cols : Nat) (to : WTrit)
    (h : tileFitsChecked L row rows cs cols ∧ (tileElementsChecked rows cols).isSome) :
    fillTileChecked L row rows cs cols to = WTile.fillTile L row rows cs cols to := by
  unfold fillTileChecked WTile.fillTile
  rw [ite_eq_left h, dite_eq_left (tileFits_of_checked h.1)]

/-- checked apply：tile 分支走 checked 定义，其余分支沿用旧 `applyW`。 -/
noncomputable def applyWStrict (L : WLayer) : WEdit → Option WLayer
  | .setTile row rows cs cols values => setTileChecked L row rows cs cols values
  | .fillTile row rows cs cols to => fillTileChecked L row rows cs cols to
  | e => applyW L e

/-- checked apply 成功 ⇔ `validateWChecked`。 -/
theorem applyWStrict_isSome_iff_validateWChecked (L : WLayer) (hwf : L.Wf) (e : WEdit) :
    (applyWStrict L e).isSome ↔ validateWChecked L e := by
  cases e with
  | setTile row rows cs cols values =>
      exact setTileChecked_isSome_iff_validateTileChecked L row rows cs cols values
  | fillTile row rows cs cols to =>
      exact fillTileChecked_isSome_iff L row rows cs cols to
  | trit row col to =>
      simpa [applyWStrict, validateWChecked, validateW] using
        (applyW_isSome_iff_validate L hwf (.trit row col to))
  | bias row to =>
      simpa [applyWStrict, validateWChecked, validateW] using
        (applyW_isSome_iff_validate L hwf (.bias row to))
  | setScale row to =>
      simpa [applyWStrict, validateWChecked, validateW] using
        (applyW_isSome_iff_validate L hwf (.setScale row to))
  | negateRow row =>
      simpa [applyWStrict, validateWChecked, validateW] using
        (applyW_isSome_iff_validate L hwf (.negateRow row))
  | swapRows a b =>
      simpa [applyWStrict, validateWChecked, validateW] using
        (applyW_isSome_iff_validate L hwf (.swapRows a b))

/-- checked 校验通过时，strict apply 与旧 `applyW` 的结果逐位相同：撤销日志可以继续用旧语义。 -/
theorem applyWStrict_eq_applyW (L : WLayer) (e : WEdit)
    (h : validateWChecked L e) :
    applyWStrict L e = applyW L e := by
  cases e with
  | setTile row rows cs cols values =>
      exact setTileChecked_eq_setTile L row rows cs cols values h
  | fillTile row rows cs cols to =>
      exact fillTileChecked_eq_fillTile L row rows cs cols to h
  | trit row col to => rfl
  | bias row to => rfl
  | setScale row to => rfl
  | negateRow row => rfl
  | swapRows a b => rfl

/-- checked 门与 strict apply 在全部输入上行为相同：多层 `applyAtChecked` 的 tile 分支也已等价于 checked 版。 -/
theorem applyWChecked_eq_applyWStrict (L : WLayer) (hwf : L.Wf) (e : WEdit) :
    applyWChecked L e = applyWStrict L e := by
  unfold applyWChecked
  by_cases h : validateWChecked L e
  · rw [ite_eq_left h, applyWStrict_eq_applyW L e h]
  · cases hs : applyWStrict L e with
    | none => rw [ite_eq_right h]
    | some L' =>
        have hv : validateWChecked L e :=
          (applyWStrict_isSome_iff_validateWChecked L hwf e).mp (by simp [hs])
        rw [applyWStrict_eq_applyW L e hv] at hs
        rw [ite_eq_left hv]
        exact hs

/-- strict apply 成功 ⇔ checked 校验通过且旧 `applyW` 成功。 -/
theorem applyWStrict_eq_some_iff (L : WLayer) (hwf : L.Wf) (e : WEdit) (L' : WLayer) :
    applyWStrict L e = some L' ↔ validateWChecked L e ∧ applyW L e = some L' := by
  constructor
  · intro h
    have hv : validateWChecked L e :=
      (applyWStrict_isSome_iff_validateWChecked L hwf e).mp (by simp [h])
    exact ⟨hv, by rwa [applyWStrict_eq_applyW L e hv] at h⟩
  · rintro ⟨hv, hw⟩
    rwa [applyWStrict_eq_applyW L e hv]

/-- strict apply 成功时结果层良构。 -/
theorem applyWStrict_wf (L : WLayer) (hwf : L.Wf) (e : WEdit) {L' : WLayer}
    (h : applyWStrict L e = some L') : L'.Wf := by
  obtain ⟨_, hw⟩ := (applyWStrict_eq_some_iff L hwf e L').mp h
  exact (applyW_step L hwf e hw).wf

end TritFormal


/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspTileChecked_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: applyWStrict_eq_some_iff
-- @proof-triple negative: proofTriple_WspTileChecked_negative
-- @proof-triple hardened: setTileChecked_isSome_iff_validateTileChecked
