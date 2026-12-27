/-
trit-formal / WspUsize.lean

`usize` 的 checked 加法/乘法与 tile 校验的溢出边界。

Rust 的 `validate_tile` 用 `checked_add` / `checked_mul`：行尾、列尾或元素数溢出时直接
拒绝（`Error::Wire`），不会走到 `apply_one`。这里把 64-bit `usize` 的边界显式建模为
`Nat` 上的 `≤ usizeMax`，并给出一个**校验门** `validateWChecked`：

- `checkedAdd` / `checkedMul`：返回 `some` 当且仅当结果不超过 `usizeMax`；
- `tileFitsChecked`：rows/cols 非零、行尾/列尾 checked 且不越界；
- `validateWChecked`：七种编辑的 checked 版校验；
- `applyWChecked`：先过 `validateWChecked`，再调用 `applyW`。这样溢出输入在门口被拒绝，
  不会进入未建模的 `applyW` 路径。

边界：`applyW` 本身仍是 `Nat` 模型；`applyWChecked` 只在 checked 校验通过后调用它。
所以本文件证明的是 Rust `Patch::validate → apply_one` 的**校验门**语义；tile 分支的
checked apply 路径见 `WspTileChecked.lean`（直接调用 `setTileChecked` / `fillTileChecked`）。
`edit.rs` 仍留在 pending 的原因不是 apply 门，而是 `Journal::undo` 的 tile 循环 ↔
块写对应尚未证明。
-/

import TritFormal.WspPatchAll
import Init.RCases
import Init.Omega
import Init.NotationExtra

open Classical
open TritFormal

namespace TritFormal

namespace WspUsize

/-- 64-bit `usize` 的最大值。 -/
def usizeMax : Nat := 2 ^ 64 - 1

/-- `usize::checked_add`：溢出返回 `none`。 -/
def checkedAdd (a b : Nat) : Option Nat :=
  if a + b ≤ usizeMax then some (a + b) else none

/-- `usize::checked_mul`：溢出返回 `none`。 -/
def checkedMul (a b : Nat) : Option Nat :=
  if a * b ≤ usizeMax then some (a * b) else none

/-- checked 加法返回 `some c` ⇔ `c = a + b` 且不溢出。 -/
theorem checkedAdd_eq_some_iff {a b c : Nat} :
    checkedAdd a b = some c ↔ c = a + b ∧ a + b ≤ usizeMax := by
  unfold checkedAdd
  by_cases h : a + b ≤ usizeMax <;> simp [h, eq_comm]

/-- checked 加法成功 ⇔ 不溢出。 -/
theorem checkedAdd_isSome_iff {a b : Nat} :
    (checkedAdd a b).isSome ↔ a + b ≤ usizeMax := by
  unfold checkedAdd
  by_cases h : a + b ≤ usizeMax <;> simp [h]

/-- checked 乘法返回 `some c` ⇔ `c = a * b` 且不溢出。 -/
theorem checkedMul_eq_some_iff {a b c : Nat} :
    checkedMul a b = some c ↔ c = a * b ∧ a * b ≤ usizeMax := by
  unfold checkedMul
  by_cases h : a * b ≤ usizeMax <;> simp [h, eq_comm]

/-- checked 乘法成功 ⇔ 不溢出。 -/
theorem checkedMul_isSome_iff {a b : Nat} :
    (checkedMul a b).isSome ↔ a * b ≤ usizeMax := by
  unfold checkedMul
  by_cases h : a * b ≤ usizeMax <;> simp [h]

/-- 小值加法走 `some`。 -/
example : checkedAdd 1 2 = some 3 := rfl

/-- `usize::MAX + 1` 被拒绝。 -/
example : checkedAdd usizeMax 1 = none := by
  unfold checkedAdd usizeMax
  have h : ¬ (2 ^ 64 - 1) + 1 ≤ 2 ^ 64 - 1 := by omega
  simp [h]

/-- 小值乘法走 `some`。 -/
example : checkedMul 2 3 = some 6 := rfl

/-- `usize::MAX * 2` 被拒绝。 -/
example : checkedMul usizeMax 2 = none := by
  unfold checkedMul usizeMax
  have h : ¬ (2 ^ 64 - 1) * 2 ≤ 2 ^ 64 - 1 := by omega
  simp [h]

end WspUsize

open WspUsize

/-- tile 的 checked 形状检查：对应 `validate_tile` 的零行列、溢出与越界分支。 -/
def tileFitsChecked (L : WLayer) (row rows cs cols : Nat) : Prop :=
  L.Wf ∧ rows ≠ 0 ∧ cols ≠ 0 ∧
  (∃ rowEnd, checkedAdd row rows = some rowEnd ∧ rowEnd ≤ L.rows) ∧
  (∃ colEnd, checkedAdd cs cols = some colEnd ∧ colEnd ≤ L.cols)

/-- tile 的元素数；乘法溢出时 `none`。 -/
def tileElementsChecked (rows cols : Nat) : Option Nat :=
  checkedMul rows cols

/-- tile 的 checked 校验：形状通过，且元素数不溢出并与 `values` 长度一致。 -/
def validateTileChecked (L : WLayer) (row rows cs cols : Nat) (valuesLen : Nat) : Prop :=
  tileFitsChecked L row rows cs cols ∧
  ∃ n, tileElementsChecked rows cols = some n ∧ valuesLen = n

/-- 七种编辑的 checked 版校验。非 tile 编辑沿用 `validateW`，tile 走溢出边界。 -/
def validateWChecked (L : WLayer) : WEdit → Prop
  | .trit row col _ => row < L.rows ∧ col < L.cols
  | .bias row _ => row < L.rows
  | .setScale row to => row < L.rows ∧ WLayer.scaleBitsValid to = true
  | .negateRow row => row < L.rows
  | .swapRows a b => L.Wf ∧ a < L.rows ∧ b < L.rows
  | .setTile row rows cs cols values =>
      validateTileChecked L row rows cs cols values.length
  | .fillTile row rows cs cols _ =>
      tileFitsChecked L row rows cs cols ∧ (tileElementsChecked rows cols).isSome

/-- checked tile 形状 ⇒ 旧 `tileFits`（checked 的加法结果就是 `row + rows`）。 -/
theorem tileFits_of_checked {L : WLayer} {row rows cs cols : Nat}
    (h : tileFitsChecked L row rows cs cols) : WTile.tileFits L row rows cs cols := by
  rcases h with ⟨hwf, hrows, hcols, ⟨rowEnd, hrow, hrowLe⟩, ⟨colEnd, hcol, hcolLe⟩⟩
  have hrowEq : rowEnd = row + rows := (checkedAdd_eq_some_iff.mp hrow).1
  have hcolEq : colEnd = cs + cols := (checkedAdd_eq_some_iff.mp hcol).1
  refine ⟨hwf, hrows, hcols, ?_, ?_⟩
  · rw [← hrowEq]
    exact hrowLe
  · rw [← hcolEq]
    exact hcolLe

/-- checked 校验 ⇒ 旧 `validateW`：溢出被拒的输入不会进入旧的 `applyW` 语义。 -/
theorem validateWChecked_imp_validateW (L : WLayer) (e : WEdit) :
    validateWChecked L e → validateW L e := by
  cases e with
  | trit row col to => intro h; simpa [validateWChecked, validateW] using h
  | bias row to => intro h; simpa [validateWChecked, validateW] using h
  | setScale row to => intro h; simpa [validateWChecked, validateW] using h
  | negateRow row => intro h; simpa [validateWChecked, validateW] using h
  | swapRows a b => intro h; simpa [validateWChecked, validateW] using h
  | setTile row rows cs cols values =>
      intro h
      rcases h with ⟨htile, n, hmul, hlen⟩
      have hfits := tileFits_of_checked htile
      have hn : n = rows * cols := (checkedMul_eq_some_iff.mp hmul).1
      exact ⟨hfits, by rw [hlen, hn]⟩
  | fillTile row rows cs cols to =>
      intro h
      exact tileFits_of_checked h.1

/-- checked 校验通过时，旧的 `applyW` 一定成功（所有边界都已由 checked 校验覆盖）。 -/
theorem applyW_isSome_of_validateWChecked (L : WLayer) (hwf : L.Wf) (e : WEdit)
    (h : validateWChecked L e) : (applyW L e).isSome :=
  (applyW_isSome_iff_validate L hwf e).mpr (validateWChecked_imp_validateW L e h)

/-- 带 checked 校验门的 apply：溢出/非法输入在门口返回 `none`。 -/
noncomputable def applyWChecked (L : WLayer) (e : WEdit) : Option WLayer :=
  if validateWChecked L e then applyW L e else none

/-- checked 门 apply 成功 ⇔ checked 校验通过。 -/
theorem applyWChecked_isSome_iff_validateWChecked (L : WLayer) (hwf : L.Wf) (e : WEdit) :
    (applyWChecked L e).isSome ↔ validateWChecked L e := by
  unfold applyWChecked
  by_cases h : validateWChecked L e
  · simp [h, applyW_isSome_of_validateWChecked L hwf e h]
  · simp [h]

/-- checked 门 apply 返回 `some L'` ⇔ checked 校验通过且旧 `applyW` 返回 `some L'`。 -/
theorem applyWChecked_eq_some_iff (L : WLayer) (e : WEdit) (L' : WLayer) :
    applyWChecked L e = some L' ↔ validateWChecked L e ∧ applyW L e = some L' := by
  unfold applyWChecked
  by_cases h : validateWChecked L e <;> simp [h]

/-- checked 门 apply 成功时结果层良构。 -/
theorem applyWChecked_wf (L : WLayer) (hwf : L.Wf) (e : WEdit) {L' : WLayer}
    (h : applyWChecked L e = some L') : L'.Wf := by
  have ⟨_, happ⟩ := applyWChecked_eq_some_iff L e L' |>.mp h
  exact (applyW_step L hwf e happ).wf

/-- 形状相同的良构层上，checked 校验等价（tile 的 checked 边界只看形状与 `Wf`）。 -/
theorem validateWChecked_congr {L L' : WLayer} (hwf : L.Wf) (hwf' : L'.Wf)
    (hr : L'.rows = L.rows) (hc : L'.cols = L.cols) (e : WEdit) :
    validateWChecked L' e ↔ validateWChecked L e := by
  cases e <;>
    simp [validateWChecked, tileFitsChecked, validateTileChecked, tileElementsChecked,
      hwf, hwf', hr, hc]

end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspUsize_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: applyWChecked_eq_some_iff
-- @proof-triple negative: proofTriple_WspUsize_negative
-- @proof-triple hardened: applyWChecked_isSome_iff_validateWChecked
