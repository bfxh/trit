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
（`WspCore.scaleBitsValid` 判定有限正数），不做 f32 算术；完整层批量日志另见
`WF32Back` / `applyAllWFJ`：`SetBias` 记录旧 `biasF32`，`SwapRows` 走 `WF32Layer.swap`
连 `biasF32` 一起换，`NegateRow` 走 `WspF32Negate` 的 `WF32Layer.negate` 翻符号位
（旧模型把这一步当"不动"，见 `WSP-ISSUE-0017`）。`net.rs` 的 f32 读数/乘法仍留在
`.github/lean-pending.txt`。
-/

import TritFormal.WspRow
import TritFormal.WspSwap
import TritFormal.WspTile
import TritFormal.WspF32Negate
import Init.RCases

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

/-! ## 完整层批量日志（含 `biasF32`）

`applyAllWJ` 只跑在 `WLayer` 上，`bias_f32` 不在其中。这里把同一个日志模型抬到
`WF32Layer`：普通编辑只改基础层并原样保留 `biasF32`；`SetBias` 走
`WF32Layer.setBias`，会清空 `biasF32`，所以撤销记录额外存一份旧位模式。
批量撤销时逆序调用 `WF32Layer.restoreBias`，覆盖整层而不只是 `w` / `b` / `scales`。
-/

/-- 完整层的撤销记录：普通编辑沿用 `WEdit`；`SetBias` 额外存旧 `biasF32` 位模式；
    `NegateRow` 是自逆记录（`biasF32` 的符号位翻两次回原样）。 -/
inductive WF32Back where
  /-- 不触碰 `biasF32` 的普通编辑。 -/
  | base (e : WEdit)
  /-- 行交换：`biasF32` 与基础层一起换，记录本身自逆。 -/
  | swapRows (a b : Nat)
  /-- 行取反：`biasF32` 的符号位跟着翻，记录本身自逆。 -/
  | negateRow (row : Nat)
  /-- `SetBias`：旧三值偏置与旧 `biasF32`。 -/
  | bias (row : Nat) (old : WTrit) (oldF32 : List UInt32)
  deriving DecidableEq, Repr

/-- 在完整层上执行一条编辑：`SetBias` 清空 `biasF32`，`SwapRows` 连 `biasF32` 一起换，
    `NegateRow` 翻符号位，其余编辑只改基础层。 -/
def applyWF (F : WF32Layer) : WEdit → Option WF32Layer
  | .bias row to => F.setBias row to
  | .swapRows a b => F.swap a b
  | .negateRow row => F.negate row
  | e =>
      (applyW F.base e).map (fun base' => { base := base', biasF32 := F.biasF32 })

/-- 完整层的一条撤销记录：普通编辑取基础层旧值；`SetBias` 额外取旧 `biasF32`；
    `SwapRows` / `NegateRow` 是自逆记录。 -/
def undoOfWF (F : WF32Layer) : WEdit → Option WF32Back
  | .bias row _ =>
      (F.base.b[row]?).map (fun old => .bias row old F.biasF32)
  | .swapRows a b =>
      (F.swap a b).map (fun _ => .swapRows a b)
  | .negateRow row =>
      (F.base.negateRow row).map (fun _ => .negateRow row)
  | e => (undoOfW F.base e).map WF32Back.base

/-- 把一条完整层撤销记录写回。 -/
def applyBackWF (F : WF32Layer) : WF32Back → Option WF32Layer
  | .bias row old oldF32 => F.restoreBias row old oldF32
  | .swapRows a b => F.swap a b
  | .negateRow row => F.negate row
  | .base e =>
      (applyW F.base e).map (fun base' => { base := base', biasF32 := F.biasF32 })

/-- 完整层撤销表顺序写回。 -/
def applyAllBackWF : WF32Layer → List WF32Back → Option WF32Layer
  | F, [] => some F
  | F, b :: bs => (applyBackWF F b).bind (fun F' => applyAllBackWF F' bs)

/-- 既不碰 `biasF32`、也不置换行、也不取反的普通编辑：应用就是基础层应用再包回原偏置。 -/
theorem applyWF_eq_map_of_plain (F : WF32Layer) (e : WEdit)
    (hb : ∀ row to, e ≠ .bias row to) (hs : ∀ a b, e ≠ .swapRows a b)
    (hn : ∀ row, e ≠ .negateRow row) :
    applyWF F e =
      (applyW F.base e).map (fun base' => { base := base', biasF32 := F.biasF32 }) := by
  cases e <;> simp [applyWF] at *

/-- 普通编辑的撤销记录只包基础层记录，不会伪造 `biasF32` 快照。 -/
theorem undoOfWF_eq_map_of_plain (F : WF32Layer) (e : WEdit)
    (hb : ∀ row to, e ≠ .bias row to) (hs : ∀ a b, e ≠ .swapRows a b)
    (hn : ∀ row, e ≠ .negateRow row) :
    undoOfWF F e = (undoOfW F.base e).map WF32Back.base := by
  cases e <;> simp [undoOfWF] at *

/-- `SetBias` 的完整层撤销：写回旧三值偏置与旧 `biasF32`。 -/
theorem applyOneWF_undo_bias {F F' : WF32Layer} {row : Nat} {to old : WTrit}
    {oldF32 : List UInt32}
    (hget : F.base.b[row]? = some old) (hf32 : F.biasF32 = oldF32)
    (h : F.setBias row to = some F') :
    applyBackWF F' (.bias row old oldF32) = some F := by
  unfold applyBackWF
  exact WF32Layer.setBias_revert hget hf32 h

/-- 普通编辑（非 `SetBias`、非 `SwapRows`、非 `NegateRow`）的完整层撤销。 -/
theorem applyOneWF_undo_plain {F F' : WF32Layer} {e : WEdit} {back : WF32Back}
    (hb : ∀ row to, e ≠ .bias row to) (hs : ∀ a b, e ≠ .swapRows a b)
    (hn : ∀ row, e ≠ .negateRow row)
    (hu : undoOfWF F e = some back) (ha : applyWF F e = some F') :
    applyBackWF F' back = some F := by
  rw [applyWF_eq_map_of_plain F e hb hs hn] at ha
  rcases Option.map_eq_some_iff.mp ha with ⟨base', hbase, rfl⟩
  rw [undoOfWF_eq_map_of_plain F e hb hs hn] at hu
  rcases Option.map_eq_some_iff.mp hu with ⟨back0, hback, rfl⟩
  simp only [applyBackWF]
  rw [applyOne_undoW hback hbase]
  rfl

/-- 一条完整层编辑写回刚被写过的层，逐位还原（含 `biasF32`）。 -/
theorem applyOneWF_undo {F F' : WF32Layer} {e : WEdit} {back : WF32Back}
    (hu : undoOfWF F e = some back) (ha : applyWF F e = some F') :
    applyBackWF F' back = some F := by
  cases e with
  | bias row to =>
      simp only [undoOfWF] at hu
      rcases Option.map_eq_some_iff.mp hu with ⟨old, hget, rfl⟩
      simp only [applyWF] at ha
      exact applyOneWF_undo_bias hget rfl ha
  | swapRows a b =>
      simp only [undoOfWF] at hu
      rcases Option.map_eq_some_iff.mp hu with ⟨F0, hswap, rfl⟩
      simp only [applyWF] at ha
      exact WF32Layer.swap_revert ha
  | negateRow row =>
      simp only [undoOfWF] at hu
      rcases Option.map_eq_some_iff.mp hu with ⟨L0, hneg, rfl⟩
      simp only [applyWF] at ha
      exact WF32Layer.negate_revert ha
  | trit row col to => exact applyOneWF_undo_plain (by simp) (by simp) (by simp) hu ha
  | setScale row to => exact applyOneWF_undo_plain (by simp) (by simp) (by simp) hu ha
  | setTile row rows cs cols values =>
      exact applyOneWF_undo_plain (by simp) (by simp) (by simp) hu ha
  | fillTile row rows cs cols to =>
      exact applyOneWF_undo_plain (by simp) (by simp) (by simp) hu ha

/-- 完整层顺序应用（事务式：任一步失败整批 `none`）。 -/
def applyAllWF : WF32Layer → List WEdit → Option WF32Layer
  | F, [] => some F
  | F, e :: es => (applyWF F e).bind (fun F' => applyAllWF F' es)

/-- 完整层顺序应用并记录撤销表（正序）；任一步失败整批 `none`。 -/
def applyAllWFJ : WF32Layer → List WEdit → Option (WF32Layer × List WF32Back)
  | F, [] => some (F, [])
  | F, e :: es =>
      match undoOfWF F e with
      | none => none
      | some back =>
          match applyWF F e with
          | none => none
          | some F' =>
              match applyAllWFJ F' es with
              | none => none
              | some (F'', backs) => some (F'', back :: backs)

/-- 完整层顺序应用可拼接。 -/
theorem applyAllWF_append (F : WF32Layer) (xs ys : List WEdit) :
    applyAllWF F (xs ++ ys) = (applyAllWF F xs).bind (fun F' => applyAllWF F' ys) := by
  induction xs generalizing F with
  | nil => rfl
  | cons x xs ih =>
      cases h : applyWF F x with
      | none => simp [applyAllWF, h]
      | some F' => simpa [applyAllWF, h] using ih F'

/-- 完整层撤销表可拼接。 -/
theorem applyAllBackWF_append (F : WF32Layer) (xs ys : List WF32Back) :
    applyAllBackWF F (xs ++ ys) =
      (applyAllBackWF F xs).bind (fun F' => applyAllBackWF F' ys) := by
  induction xs generalizing F with
  | nil => rfl
  | cons x xs ih =>
      cases h : applyBackWF F x with
      | none => simp [applyAllBackWF, h]
      | some F' => simpa [applyAllBackWF, h] using ih F'

/-- 完整层补丁成功应用后，按日志逆序撤销一定还原（含 `biasF32`）。 -/
theorem applyAllWFJ_revert_aux (F : WF32Layer) (es : List WEdit) :
    ∀ (F' : WF32Layer) (back : List WF32Back),
      applyAllWFJ F es = some (F', back) → applyAllBackWF F' back.reverse = some F := by
  induction es generalizing F with
  | nil =>
      intro F' back h
      simp only [applyAllWFJ, Option.some.injEq, Prod.mk.injEq] at h
      obtain ⟨rfl, rfl⟩ := h
      rfl
  | cons e es ih =>
      intro F' back h
      unfold applyAllWFJ at h
      cases hu : undoOfWF F e with
      | none => simp [hu] at h
      | some undo =>
          cases ha : applyWF F e with
          | none => simp [hu, ha] at h
          | some F1 =>
              cases hr : applyAllWFJ F1 es with
              | none => simp [hu, ha, hr] at h
              | some p =>
                  obtain ⟨F2, backs⟩ := p
                  simp only [hu, ha, hr, Option.some.injEq, Prod.mk.injEq] at h
                  obtain ⟨rfl, rfl⟩ := h
                  rw [List.reverse_cons, applyAllBackWF_append, ih F1 F2 backs hr]
                  simp only [Option.bind_some]
                  unfold applyAllBackWF
                  rw [applyOneWF_undo hu ha]
                  rfl

/-- `applyAllWFJ_revert_aux` 的陈述形态。 -/
theorem applyAllWFJ_revert {F F' : WF32Layer} {es : List WEdit} {back : List WF32Back}
    (h : applyAllWFJ F es = some (F', back)) :
    applyAllBackWF F' back.reverse = some F :=
  applyAllWFJ_revert_aux F es F' back h

/-- `applyAllWFJ_length_aux` 的陈述形态。 -/
theorem applyAllWFJ_length_aux (F : WF32Layer) (es : List WEdit) :
    ∀ (F' : WF32Layer) (back : List WF32Back),
      applyAllWFJ F es = some (F', back) → back.length = es.length := by
  induction es generalizing F with
  | nil =>
      intro F' back h
      simp only [applyAllWFJ, Option.some.injEq, Prod.mk.injEq] at h
      obtain ⟨rfl, rfl⟩ := h
      rfl
  | cons e es ih =>
      intro F' back h
      unfold applyAllWFJ at h
      cases hu : undoOfWF F e with
      | none => simp [hu] at h
      | some undo =>
          cases ha : applyWF F e with
          | none => simp [hu, ha] at h
          | some F1 =>
              cases hr : applyAllWFJ F1 es with
              | none => simp [hu, ha, hr] at h
              | some p =>
                  obtain ⟨F2, backs⟩ := p
                  simp only [hu, ha, hr, Option.some.injEq, Prod.mk.injEq] at h
                  obtain ⟨rfl, rfl⟩ := h
                  simpa using ih F1 F2 backs hr

/-- 完整层日志条数恒等于编辑条数。 -/
theorem applyAllWFJ_length {F F' : WF32Layer} {es : List WEdit} {back : List WF32Back}
    (h : applyAllWFJ F es = some (F', back)) :
    back.length = es.length :=
  applyAllWFJ_length_aux F es F' back h

/-- `tests/journal_bias_f32.rs` 的位模式级对拍：`SetBias` 清空 `biasF32` 后，
    批量日志逆序撤销把整层（含 `[0.25, -0.75]`）写回。 -/
theorem journal_setBias_f32_vector :
    let F : WF32Layer :=
      { base := { rows := 2, cols := 1,
                  w := [.pos, .neg], b := [.pos, .neg],
                  scales := [0x3fc00000, 0x40200000] },
        biasF32 := [0x3e800000, 0xbf400000] }
    let es : List WEdit := [.bias 0 .neg]
    applyAllWFJ F es =
        some ({ base := { rows := 2, cols := 1,
                          w := [.pos, .neg], b := [.neg, .neg],
                          scales := [0x3fc00000, 0x40200000] },
                biasF32 := [] },
              [.bias 0 .pos [0x3e800000, 0xbf400000]]) ∧
      applyAllBackWF
        { base := { rows := 2, cols := 1,
                    w := [.pos, .neg], b := [.neg, .neg],
                    scales := [0x3fc00000, 0x40200000] },
          biasF32 := [] }
        [.bias 0 .pos [0x3e800000, 0xbf400000]] = some F := by
  decide

/-- `tests/swap_rows_f32.rs` 的批量日志对拍：`SwapRows` 在 `WF32Layer` 上连
    `biasF32` 一起换，日志项是自逆行号，逆序撤销整层回原。 -/
theorem journal_swapRows_f32_vector :
    let F : WF32Layer :=
      { base := { rows := 2, cols := 2,
                  w := [.pos, .neg, .zero, .pos],
                  b := [.pos, .neg],
                  scales := [0x3fc00000, 0x40200000] },
        biasF32 := [0x3e800000, 0xbf400000] }
    let es : List WEdit := [.swapRows 0 1]
    applyAllWFJ F es =
        some ({ base := { rows := 2, cols := 2,
                          w := [.zero, .pos, .pos, .neg],
                          b := [.neg, .pos],
                          scales := [0x40200000, 0x3fc00000] },
                biasF32 := [0xbf400000, 0x3e800000] },
              [.swapRows 0 1]) ∧
      applyAllBackWF
        { base := { rows := 2, cols := 2,
                    w := [.zero, .pos, .pos, .neg],
                    b := [.neg, .pos],
                    scales := [0x40200000, 0x3fc00000] },
          biasF32 := [0xbf400000, 0x3e800000] }
        [.swapRows 0 1] = some F := by
  decide

/-- `tests/negate_bias.rs` 的批量日志对拍：`NegateRow` 把第 0 行符号位翻过去
    （`+0.0 → -0.0`、`+0.5 → -0.5`），日志项是自逆行号，逆序撤销整层回原。 -/
theorem journal_negateRow_f32_vector :
    let F : WF32Layer :=
      { base := { rows := 2, cols := 1,
                  w := [.pos, .neg], b := [.pos, .neg],
                  scales := [0x3fc00000, 0x40200000] },
        biasF32 := [0x00000000, 0xbf400000] }
    let es : List WEdit := [.negateRow 0]
    applyAllWFJ F es =
        some ({ base := { rows := 2, cols := 1,
                          w := [.neg, .neg], b := [.neg, .neg],
                          scales := [0x3fc00000, 0x40200000] },
                biasF32 := [0x80000000, 0xbf400000] },
              [.negateRow 0]) ∧
      applyAllBackWF
        { base := { rows := 2, cols := 1,
                    w := [.neg, .neg], b := [.neg, .neg],
                    scales := [0x3fc00000, 0x40200000] },
          biasF32 := [0x80000000, 0xbf400000] }
        [.negateRow 0] = some F := by
  decide


-- @proof-triple positive: applyAllWJ_length_aux
-- @proof-triple negative: applyOneWF_undo_plain
-- @proof-triple hardened: applyAllWFJ_revert_aux
