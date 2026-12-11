/-
trit-formal / WspJournal.lean

`trit-wspace` 的撤销面：`Patch::apply` 返回 `Journal`，`Journal::undo` 逆序写回旧值。
对由 `SetTrit` 组成的补丁，这里给出“边写边记、逆序写回即还原”的模型与证明。

模型：

- `undoOf L e`：在 `L` 上执行 `e` 的撤销记录——同位置、旧值；索引越界返回 `none`；
- `applyAllJ L es`：顺序应用并在每步记下撤销记录（正序），任一步失败整批 `none`
  （与 `WspPatch.applyAll` 的事务语义一致）；
- 撤销就是把记录表**逆序**应用（`List.reverse`），对应 `Journal::undo` 的 `rev()`。

证明了什么：

- `applyAllJ_revert`：只要 `applyAllJ L es = some (L', back)`，则
  `applyAll L' back.reverse = some L`——补丁成功应用后，按日志逆序撤销一定逐位还原。
  这是 `Journal` 对 `SetTrit` 补丁承诺的“可撤销”，不是“撤销函数看着对”。

覆盖边界：只覆盖 `SetTrit`；`SetBias` / 行级编辑 / tile / scale 的撤销记录不在本文件
（`edit.rs` 仍留在 `.github/lean-pending.txt`）。
-/

import TritFormal.WspPatch

/-- 一条编辑的撤销记录：同位置写回旧值；索引越界返回 `none`。 -/
def undoOf (L : WLayer) (e : TritEdit) : Option TritEdit :=
  (L.w[e.row * L.cols + e.col]?).map (fun old => { row := e.row, col := e.col, to := old })

/-- 顺序应用并记录撤销表（正序）；任一步失败整批 `none`。 -/
def applyAllJ : WLayer → List TritEdit → Option (WLayer × List TritEdit)
  | L, [] => some (L, [])
  | L, e :: es =>
      match undoOf L e with
      | none => none
      | some back =>
          match applyOne L e with
          | none => none
          | some L' =>
              match applyAllJ L' es with
              | none => none
              | some (L'', backs) => some (L'', back :: backs)

/-- 撤销记录的三条事实：行列不变、旧值就是原层该下标上的值。 -/
theorem undoOf_spec {L : WLayer} {e back : TritEdit}
    (h : undoOf L e = some back) :
    back.row = e.row ∧ back.col = e.col ∧ L.w[e.row * L.cols + e.col]? = some back.to := by
  unfold undoOf at h
  rcases Option.map_eq_some_iff.mp h with ⟨old, hget, rfl⟩
  exact ⟨rfl, rfl, hget⟩

/-- 把撤销记录写回刚被写过的层，逐位还原。 -/
theorem applyOne_undo {L L' : WLayer} {e back : TritEdit}
    (hu : undoOf L e = some back) (ha : applyOne L e = some L') :
    applyOne L' back = some L := by
  rcases back with ⟨brow, bcol, bto⟩
  obtain ⟨hr, hc, hget⟩ := undoOf_spec hu
  simp only at hr hc hget
  subst hr
  subst hc
  exact WLayer.setTrit_revert hget ha

/-- 顺序应用可拼接：先跑前段，再把后段接到结果层上。 -/
theorem applyAll_append (L : WLayer) (xs ys : List TritEdit) :
    applyAll L (xs ++ ys) = (applyAll L xs).bind (fun L' => applyAll L' ys) := by
  induction xs generalizing L with
  | nil => rfl
  | cons x xs ih =>
      cases h : applyOne L x with
      | none => simp [applyAll, h]
      | some L' => simpa [applyAll, h] using ih L'

/-- 补丁成功应用后，按日志逆序撤销一定还原。 -/
theorem applyAllJ_revert_aux (L : WLayer) (es : List TritEdit) :
    ∀ (L' : WLayer) (back : List TritEdit),
      applyAllJ L es = some (L', back) → applyAll L' back.reverse = some L := by
  induction es generalizing L with
  | nil =>
      intro L' back h
      simp only [applyAllJ, Option.some.injEq, Prod.mk.injEq] at h
      obtain ⟨rfl, rfl⟩ := h
      rfl
  | cons e es ih =>
      intro L' back h
      unfold applyAllJ at h
      cases hu : undoOf L e with
      | none => simp [hu] at h
      | some undo =>
          cases ha : applyOne L e with
          | none => simp [hu, ha] at h
          | some L1 =>
              cases hr : applyAllJ L1 es with
              | none => simp [hu, ha, hr] at h
              | some p =>
                  obtain ⟨L2, backs⟩ := p
                  simp only [hu, ha, hr, Option.some.injEq, Prod.mk.injEq] at h
                  obtain ⟨rfl, rfl⟩ := h
                  rw [List.reverse_cons, applyAll_append, ih L1 L2 backs hr]
                  simp only [Option.bind_some]
                  unfold applyAll
                  rw [applyOne_undo hu ha]
                  rfl

/-- `applyAllJ_revert_aux` 的陈述形态。 -/
theorem applyAllJ_revert {L L' : WLayer} {es back : List TritEdit}
    (h : applyAllJ L es = some (L', back)) :
    applyAll L' back.reverse = some L :=
  applyAllJ_revert_aux L es L' back h
