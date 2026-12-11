/-
trit-formal / WspNetJournal.lean

`trit-wspace` 的多层撤销面：`Edit` 带 `layer` 下标，`Journal` 的每个 `Undo` 也带
`layer`，`undo` 逐条逆序写回对应层。

模型：

- `WLayers := List WLayer`：层表，下标即 `layer`；
- `applyAt net layer e`：在第 `layer` 层上执行 `e`（层号越界即 `none`）；
- `undoOfAt net layer e`：取该层上同位置的旧值；层号/坐标越界即 `none`；
- `applyAllN` / `applyAllNJ`：顺序应用（可跨层）并在每步记撤销表，表项是
  `(layer, 旧值)`——与 Rust `Undo` 一样带层号。

证明了什么：

- `applyAt_undo`：把撤销记录写回刚改过的层，整张层表逐位还原；
- `applyAllNJ_revert`：`applyAllNJ net es = some (net', back)` ⇒
  `applyAllN net' back.reverse = some net`——多层补丁按日志逆序撤销一定还原；
- `applyAllNJ_length`：日志条数 = 编辑条数。

覆盖边界：`NegateRow` 的原子语义与对合在 `WspRow.lean`，日志项由 `WEdit.negateRow` 承载；
`SwapRows` 的原子语义、良构保持与对合在 `WspSwap.lean`，日志项由 `WEdit.swapRows` 承载；
`SetScale` 的位模式定位写在 `WspCore.lean`，日志项由 `WEdit.setScale` 承载；
`SetTile`/`FillTile` 在 `WspTile.lean`。`net.rs` 的 f32 读数/乘法仍不在模型里，
`net.rs` 继续留在 `.github/lean-pending.txt`。
-/

import TritFormal.WspJournal

/-- 层表：下标就是 `Edit` 的 `layer`。 -/
abbrev WLayers := List WLayer

/-- 在第 `layer` 层上执行一条编辑；层号越界即 `none`。 -/
def applyAt : WLayers → Nat → WEdit → Option WLayers
  | [], _, _ => none
  | L :: ls, 0, e => (applyW L e).map (fun L' => L' :: ls)
  | L :: ls, n + 1, e => (applyAt ls n e).map (fun ls' => L :: ls')

/-- 第 `layer` 层上一条编辑的撤销记录（取该层的旧值）；层号越界即 `none`。 -/
def undoOfAt : WLayers → Nat → WEdit → Option WEdit
  | [], _, _ => none
  | L :: _, 0, e => undoOfW L e
  | _ :: ls, n + 1, e => undoOfAt ls n e

@[simp] theorem applyAt_nil (layer : Nat) (e : WEdit) : applyAt [] layer e = none := rfl

@[simp] theorem applyAt_zero (L : WLayer) (ls : WLayers) (e : WEdit) :
    applyAt (L :: ls) 0 e = (applyW L e).map (fun L' => L' :: ls) := rfl

@[simp] theorem applyAt_succ (L : WLayer) (ls : WLayers) (n : Nat) (e : WEdit) :
    applyAt (L :: ls) (n + 1) e = (applyAt ls n e).map (fun ls' => L :: ls') := rfl

@[simp] theorem undoOfAt_nil (layer : Nat) (e : WEdit) : undoOfAt [] layer e = none := rfl

@[simp] theorem undoOfAt_zero (L : WLayer) (ls : WLayers) (e : WEdit) :
    undoOfAt (L :: ls) 0 e = undoOfW L e := rfl

@[simp] theorem undoOfAt_succ (L : WLayer) (ls : WLayers) (n : Nat) (e : WEdit) :
    undoOfAt (L :: ls) (n + 1) e = undoOfAt ls n e := rfl

/-- 把撤销记录写回刚改过的层，整张层表逐位还原。 -/
theorem applyAt_undo_aux (net : WLayers) (layer : Nat) (e : WEdit) :
    ∀ (net' : WLayers) (back : WEdit),
      undoOfAt net layer e = some back →
      applyAt net layer e = some net' →
      applyAt net' layer back = some net := by
  induction net generalizing layer with
  | nil =>
      intro net' back hu _
      simp [undoOfAt] at hu
  | cons L ls ih =>
      intro net' back hu ha
      cases layer with
      | zero =>
          simp only [undoOfAt_zero] at hu
          change (applyW L e).map (fun L' => L' :: ls) = some net' at ha
          cases hw : applyW L e with
          | none => simp [hw] at ha
          | some L' =>
              simp only [hw, Option.map_some, Option.some.injEq] at ha
              subst ha
              change (applyW L' back).map (fun L' => L' :: ls) = some (L :: ls)
              rw [applyOne_undoW hu hw]
              rfl
      | succ n =>
          simp only [undoOfAt_succ] at hu
          change (applyAt ls n e).map (fun ls' => L :: ls') = some net' at ha
          cases hr : applyAt ls n e with
          | none => simp [hr] at ha
          | some ls' =>
              simp only [hr, Option.map_some, Option.some.injEq] at ha
              subst ha
              change (applyAt ls' n back).map (fun ls' => L :: ls') = some (L :: ls)
              rw [ih n ls' back hu hr]
              rfl

/-- 陈述形态。 -/
theorem applyAt_undo {net net' : WLayers} {layer : Nat} {e back : WEdit}
    (hu : undoOfAt net layer e = some back) (ha : applyAt net layer e = some net') :
    applyAt net' layer back = some net :=
  applyAt_undo_aux net layer e net' back hu ha

/-- 顺序应用（可跨层）；任一步失败整批 `none`。 -/
def applyAllN : WLayers → List (Nat × WEdit) → Option WLayers
  | net, [] => some net
  | net, (layer, e) :: es =>
      (applyAt net layer e).bind (fun net' => applyAllN net' es)

/-- 顺序应用并记录撤销表（正序，表项带层号）；任一步失败整批 `none`。 -/
def applyAllNJ : WLayers → List (Nat × WEdit) → Option (WLayers × List (Nat × WEdit))
  | net, [] => some (net, [])
  | net, (layer, e) :: es =>
      match undoOfAt net layer e with
      | none => none
      | some back =>
          match applyAt net layer e with
          | none => none
          | some net' =>
              match applyAllNJ net' es with
              | none => none
              | some (net'', backs) => some (net'', (layer, back) :: backs)

/-- 顺序应用可拼接。 -/
theorem applyAllN_append (net : WLayers) (xs ys : List (Nat × WEdit)) :
    applyAllN net (xs ++ ys) = (applyAllN net xs).bind (fun net' => applyAllN net' ys) := by
  induction xs generalizing net with
  | nil => rfl
  | cons p xs ih =>
      obtain ⟨layer, e⟩ := p
      cases h : applyAt net layer e with
      | none => simp [applyAllN, h]
      | some net' => simpa [applyAllN, h] using ih net'

/-- 多层补丁成功应用后，按日志逆序撤销一定还原。 -/
theorem applyAllNJ_revert_aux (net : WLayers) (es : List (Nat × WEdit)) :
    ∀ (net' : WLayers) (back : List (Nat × WEdit)),
      applyAllNJ net es = some (net', back) → applyAllN net' back.reverse = some net := by
  induction es generalizing net with
  | nil =>
      intro net' back h
      simp only [applyAllNJ, Option.some.injEq, Prod.mk.injEq] at h
      obtain ⟨rfl, rfl⟩ := h
      rfl
  | cons p es ih =>
      obtain ⟨layer, e⟩ := p
      intro net' back h
      simp only [applyAllNJ] at h
      cases hu : undoOfAt net layer e with
      | none => simp [hu] at h
      | some undo =>
          cases ha : applyAt net layer e with
          | none => simp [hu, ha] at h
          | some net1 =>
              cases hr : applyAllNJ net1 es with
              | none => simp [hu, ha, hr] at h
              | some q =>
                  obtain ⟨net2, backs⟩ := q
                  simp only [hu, ha, hr, Option.some.injEq, Prod.mk.injEq] at h
                  obtain ⟨rfl, rfl⟩ := h
                  rw [List.reverse_cons, applyAllN_append, ih net1 net2 backs hr]
                  simp only [Option.bind_some]
                  simp only [applyAllN]
                  rw [applyAt_undo_aux net layer e net1 undo hu ha]
                  rfl

/-- `applyAllNJ_revert_aux` 的陈述形态。 -/
theorem applyAllNJ_revert {net net' : WLayers} {es : List (Nat × WEdit)} {back : List (Nat × WEdit)}
    (h : applyAllNJ net es = some (net', back)) :
    applyAllN net' back.reverse = some net :=
  applyAllNJ_revert_aux net es net' back h

/-- 日志条数恒等于编辑条数。 -/
theorem applyAllNJ_length_aux (net : WLayers) (es : List (Nat × WEdit)) :
    ∀ (net' : WLayers) (back : List (Nat × WEdit)),
      applyAllNJ net es = some (net', back) → back.length = es.length := by
  induction es generalizing net with
  | nil =>
      intro net' back h
      simp only [applyAllNJ, Option.some.injEq, Prod.mk.injEq] at h
      obtain ⟨rfl, rfl⟩ := h
      rfl
  | cons p es ih =>
      obtain ⟨layer, e⟩ := p
      intro net' back h
      simp only [applyAllNJ] at h
      cases hu : undoOfAt net layer e with
      | none => simp [hu] at h
      | some undo =>
          cases ha : applyAt net layer e with
          | none => simp [hu, ha] at h
          | some net1 =>
              cases hr : applyAllNJ net1 es with
              | none => simp [hu, ha, hr] at h
              | some q =>
                  obtain ⟨net2, backs⟩ := q
                  simp only [hu, ha, hr, Option.some.injEq, Prod.mk.injEq] at h
                  obtain ⟨rfl, rfl⟩ := h
                  simpa using ih net1 net2 backs hr

/-- `applyAllNJ_length_aux` 的陈述形态。 -/
theorem applyAllNJ_length {net net' : WLayers} {es : List (Nat × WEdit)} {back : List (Nat × WEdit)}
    (h : applyAllNJ net es = some (net', back)) :
    back.length = es.length :=
  applyAllNJ_length_aux net es net' back h
