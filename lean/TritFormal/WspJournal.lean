/-
trit-formal / WspJournal.lean

`trit-wspace` 的撤销面：`Patch::apply` 返回 `Journal`，`Journal::undo` 逆序写回旧值。
对逐点编辑（`SetTrit` / `SetBias` / `SetScale`）、行取反（`NegateRow`）、行交换
（`SwapRows`）与矩形块编辑（`SetTile` / `FillTile`），这里给出“边写边记、逆序写回即还原”
的模型与证明。

模型：

- `WEdit`：一条编辑——写权重（`setTrit`）、写偏置（`setBias`）、写 scale
  （`setScale`，f32 位模式）、整行取反（`negateRow`，靠 `WspRow.negateRow_revert`
  的对合撤销）、行交换（`swapRows`，靠 `WspSwap.swapRows_revert` 的对合撤销，
  日志项不存旧值）、矩形块写入（`setTile` / `fillTile`，靠 `WspTile` 的索引表与
  旧值写回，日志项存旧值）；
- `undoOfW L e`：在 `L` 上执行 `e` 的撤销记录——同位置、旧值（取反/交换记录自身）；
  `SetScale` 只在旧位模式本身合法时记日志；索引越界返回 `none`；
- `applyAllW L es`：顺序应用，任一步失败整批 `none`（与 `WspPatch.applyAll` 的事务语义一致；
  写权重不会改形状，所以前一步的在界判断对后一步照样成立）；
- `applyAllWJ L es`：同上，并在每步记下撤销记录（正序）；
- 撤销就是把记录表**逆序**应用（`List.reverse`），对应 `Journal::undo` 的 `rev()`。

证明了什么：

- `applyOne_undoW`：撤销记录写回刚被写过的层，逐位还原（写权重/偏置走 `setTrit_revert` /
  `setBias_revert`，写 scale 走 `setScale_revert`，行取反走 `negateRow_revert`，
  行交换走 `swapRows_revert`，矩形块走 `setTile_revert` / `fillTile_revert`）；
- `applyAllWJ_revert`：只要 `applyAllWJ L es = some (L', back)`，则
  `applyAllW L' back.reverse = some L`——补丁成功应用后，按日志逆序撤销一定逐位还原。
  这是 `Journal` 对逐点编辑承诺的“可撤销”，不是“撤销函数看着对”；
- `applyAllWJ_length`：日志条数恒等于编辑条数——没有编辑被静默丢掉。

覆盖边界：七种 `Edit` 变体的撤销记录已覆盖。f32 在 `SetScale` 里只是 32-bit 位模式
（`WspCore.scaleBitsValid` 判定有限正数），不做 f32 算术；`net.rs` 的 f32 读数/乘法
仍留在 `.github/lean-pending.txt`。
-/

import TritFormal.WspRow
import TritFormal.WspSwap
import TritFormal.WspTile

open TritFormal

/-- 一条编辑：写一个权重、写一个偏置、写一行 scale、整行取反、交换两行，或写一个矩形块
（对应 `Edit::SetTrit` / `Edit::SetBias` / `Edit::SetScale` / `Edit::NegateRow` /
`Edit::SwapRows` / `Edit::SetTile` / `Edit::FillTile`）。 -/
inductive WEdit where
  /-- 写权重：(行, 列, 目标值)。 -/
  | trit (row col : Nat) (to : WTrit)
  /-- 写偏置：(行, 目标值)。 -/
  | bias (row : Nat) (to : WTrit)
  /-- 写 scale：(行, f32 位模式)。 -/
  | setScale (row : Nat) (to : UInt32)
  /-- 整行取反：(行)。 -/
  | negateRow (row : Nat)
  /-- 交换两行：(行 a, 行 b)。 -/
  | swapRows (a b : Nat)
  /-- 矩形块写入：(起始行, 行数, 起始列, 列数, 行主序值表)。 -/
  | setTile (rowStart rows colStart cols : Nat) (values : List WTrit)
  /-- 矩形块填充：(起始行, 行数, 起始列, 列数, 目标值)。 -/
  | fillTile (rowStart rows colStart cols : Nat) (to : WTrit)
  deriving DecidableEq, Repr

/-- 执行一条编辑：写权重走 `setTrit`，写偏置走 `setBias`，写 scale 走 `setScale`，
行取反走 `negateRow`，行交换走 `swapRows`，矩形块走 `WspTile.setTile` / `WspTile.fillTile`；
越界或非法位模式即 `none`。 -/
def applyW (L : WLayer) : WEdit → Option WLayer
  | .trit row col to => L.setTrit row col to
  | .bias row to => L.setBias row to
  | .setScale row to => L.setScale row to
  | .negateRow row => L.negateRow row
  | .swapRows a b => L.swapRows a b
  | .setTile row rows cs cols values => WTile.setTile L row rows cs cols values
  | .fillTile row rows cs cols to => WTile.fillTile L row rows cs cols to

/-- 一条编辑的撤销记录：同位置写回旧值（取反/交换记录自身，矩形块存旧值表）；
索引越界或旧 scale 位模式非法返回 `none`。 -/
def undoOfW (L : WLayer) : WEdit → Option WEdit
  | .trit row col _ => (L.w[row * L.cols + col]?).map (fun old => .trit row col old)
  | .bias row _ => (L.b[row]?).map (fun old => .bias row old)
  | .setScale row _ =>
      match L.scales[row]? with
      | none => none
      | some old =>
          if WLayer.scaleBitsValid old = true then some (.setScale row old) else none
  | .negateRow row => if row < L.rows then some (.negateRow row) else none
  | .swapRows a b => (L.swapRows a b).map (fun _ => .swapRows a b)
  | .setTile row rows cs cols values =>
      if _h : WTile.tileFits L row rows cs cols ∧ values.length = rows * cols then
        some (.setTile row rows cs cols (WTile.readTile L row rows cs cols))
      else
        none
  | .fillTile row rows cs cols _ =>
      if _h : WTile.tileFits L row rows cs cols then
        some (.setTile row rows cs cols (WTile.readTile L row rows cs cols))
      else
        none

/-- 顺序应用（事务式：任一步失败整批 `none`）。 -/
def applyAllW : WLayer → List WEdit → Option WLayer
  | L, [] => some L
  | L, e :: es => (applyW L e).bind (fun L' => applyAllW L' es)

/-- 顺序应用并记录撤销表（正序）；任一步失败整批 `none`。 -/
def applyAllWJ : WLayer → List WEdit → Option (WLayer × List WEdit)
  | L, [] => some (L, [])
  | L, e :: es =>
      match undoOfW L e with
      | none => none
      | some back =>
          match applyW L e with
          | none => none
          | some L' =>
              match applyAllWJ L' es with
              | none => none
              | some (L'', backs) => some (L'', back :: backs)

/-- 把撤销记录写回刚被写过的层，逐位还原。 -/
theorem applyOne_undoW {L L' : WLayer} {e back : WEdit}
    (hu : undoOfW L e = some back) (ha : applyW L e = some L') :
    applyW L' back = some L := by
  cases e with
  | trit row col to =>
      simp only [undoOfW] at hu
      rcases Option.map_eq_some_iff.mp hu with ⟨old, hget, rfl⟩
      exact WLayer.setTrit_revert hget ha
  | bias row to =>
      simp only [undoOfW] at hu
      rcases Option.map_eq_some_iff.mp hu with ⟨old, hget, rfl⟩
      exact WLayer.setBias_revert hget ha
  | setScale row to =>
      cases hget : L.scales[row]? with
      | none => simp [undoOfW, hget] at hu
      | some old =>
          by_cases hvalid : WLayer.scaleBitsValid old = true
          · simp [undoOfW, hget, hvalid] at hu
            subst hu
            exact WLayer.setScale_revert hvalid hget ha
          · simp [undoOfW, hget, hvalid] at hu
  | negateRow row =>
      simp only [undoOfW] at hu
      split at hu
      · rename_i hr
        simp only [Option.some.injEq] at hu
        subst hu
        exact WLayer.negateRow_revert ha
      · cases hu
  | swapRows a b =>
      simp only [undoOfW] at hu
      rcases Option.map_eq_some_iff.mp hu with ⟨L0, hswap, rfl⟩
      exact WLayer.swapRows_revert ha
  | setTile row rows cs cols values =>
      simp only [undoOfW] at hu
      split at hu
      · rename_i hg
        simp only [Option.some.injEq] at hu
        subst hu
        have ha' : WTile.setTile L row rows cs cols values = some L' := by
          simpa [applyW] using ha
        simpa [applyW] using WTile.setTile_revert ha'
      · simp at hu
  | fillTile row rows cs cols to =>
      simp only [undoOfW] at hu
      split at hu
      · rename_i hg
        simp only [Option.some.injEq] at hu
        subst hu
        have ha' : WTile.fillTile L row rows cs cols to = some L' := by
          simpa [applyW] using ha
        simpa [applyW] using WTile.fillTile_revert ha'
      · simp at hu

/-- 顺序应用可拼接：先跑前段，再把后段接到结果层上。 -/
theorem applyAllW_append (L : WLayer) (xs ys : List WEdit) :
    applyAllW L (xs ++ ys) = (applyAllW L xs).bind (fun L' => applyAllW L' ys) := by
  induction xs generalizing L with
  | nil => rfl
  | cons x xs ih =>
      cases h : applyW L x with
      | none => simp [applyAllW, h]
      | some L' => simpa [applyAllW, h] using ih L'

/-- 补丁成功应用后，按日志逆序撤销一定还原。 -/
theorem applyAllWJ_revert_aux (L : WLayer) (es : List WEdit) :
    ∀ (L' : WLayer) (back : List WEdit),
      applyAllWJ L es = some (L', back) → applyAllW L' back.reverse = some L := by
  induction es generalizing L with
  | nil =>
      intro L' back h
      simp only [applyAllWJ, Option.some.injEq, Prod.mk.injEq] at h
      obtain ⟨rfl, rfl⟩ := h
      rfl
  | cons e es ih =>
      intro L' back h
      unfold applyAllWJ at h
      cases hu : undoOfW L e with
      | none => simp [hu] at h
      | some undo =>
          cases ha : applyW L e with
          | none => simp [hu, ha] at h
          | some L1 =>
              cases hr : applyAllWJ L1 es with
              | none => simp [hu, ha, hr] at h
              | some p =>
                  obtain ⟨L2, backs⟩ := p
                  simp only [hu, ha, hr, Option.some.injEq, Prod.mk.injEq] at h
                  obtain ⟨rfl, rfl⟩ := h
                  rw [List.reverse_cons, applyAllW_append, ih L1 L2 backs hr]
                  simp only [Option.bind_some]
                  unfold applyAllW
                  rw [applyOne_undoW hu ha]
                  rfl

/-- `applyAllWJ_revert_aux` 的陈述形态。 -/
theorem applyAllWJ_revert {L L' : WLayer} {es back : List WEdit}
    (h : applyAllWJ L es = some (L', back)) :
    applyAllW L' back.reverse = some L :=
  applyAllWJ_revert_aux L es L' back h

/-- 日志条数恒等于编辑条数。 -/
theorem applyAllWJ_length_aux (L : WLayer) (es : List WEdit) :
    ∀ (L' : WLayer) (back : List WEdit),
      applyAllWJ L es = some (L', back) → back.length = es.length := by
  induction es generalizing L with
  | nil =>
      intro L' back h
      simp only [applyAllWJ, Option.some.injEq, Prod.mk.injEq] at h
      obtain ⟨rfl, rfl⟩ := h
      rfl
  | cons e es ih =>
      intro L' back h
      unfold applyAllWJ at h
      cases hu : undoOfW L e with
      | none => simp [hu] at h
      | some undo =>
          cases ha : applyW L e with
          | none => simp [hu, ha] at h
          | some L1 =>
              cases hr : applyAllWJ L1 es with
              | none => simp [hu, ha, hr] at h
              | some p =>
                  obtain ⟨L2, backs⟩ := p
                  simp only [hu, ha, hr, Option.some.injEq, Prod.mk.injEq] at h
                  obtain ⟨rfl, rfl⟩ := h
                  simpa using ih L1 L2 backs hr

/-- `applyAllWJ_length_aux` 的陈述形态。 -/
theorem applyAllWJ_length {L L' : WLayer} {es back : List WEdit}
    (h : applyAllWJ L es = some (L', back)) :
    back.length = es.length :=
  applyAllWJ_length_aux L es L' back h

