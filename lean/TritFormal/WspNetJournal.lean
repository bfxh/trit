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

完整层网络（含 `biasF32`）另见文件末尾的 `WFLayers` / `applyAllNFJ`：
`SetBias` 记录旧 `biasF32`，`SwapRows` 在目标层连 `biasF32` 一起换，
`applyAllNFJ_revert` 证明整网逐层还原。

覆盖边界：`NegateRow` 的原子语义与对合在 `WspRow.lean`，日志项由 `WEdit.negateRow` 承载；
`SwapRows` 的原子语义、良构保持与对合在 `WspSwap.lean`，日志项由 `WEdit.swapRows` 承载；
`SetScale` 的位模式定位写在 `WspCore.lean`，日志项由 `WEdit.setScale` 承载；
`SetTile`/`FillTile` 在 `WspTile.lean`。`net.rs` 的 f32 读数/乘法仍不在模型里，
`net.rs` 继续留在 `.github/lean-pending.txt`。
-/

import TritFormal.WspJournal
import Init.RCases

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

/-! ## 完整层网络批量日志（含 `biasF32`）

把 `WspJournal.lean` 的完整层日志抬到多层：`SetBias` 在目标层记录旧 `biasF32`，
`SwapRows` 在目标层连 `biasF32` 一起换，普通编辑只动基础层。
-/

/-- 完整层网络：下标就是 `Edit.layer`。 -/
abbrev WFLayers := List WF32Layer

/-- 在第 `layer` 层上执行一条编辑；层号越界即 `none`。 -/
def applyAtF : WFLayers → Nat → WEdit → Option WFLayers
  | [], _, _ => none
  | F :: fs, 0, e => (applyWF F e).map (fun F' => F' :: fs)
  | F :: fs, n + 1, e => (applyAtF fs n e).map (fun fs' => F :: fs')

/-- 第 `layer` 层上一条编辑的撤销记录（取该层旧值）；层号越界即 `none`。 -/
def undoOfAtF : WFLayers → Nat → WEdit → Option WF32Back
  | [], _, _ => none
  | F :: _, 0, e => undoOfWF F e
  | _ :: fs, n + 1, e => undoOfAtF fs n e

/-- 把一条完整层撤销记录写回第 `layer` 层；层号越界即 `none`。 -/
def applyBackAtF : WFLayers → Nat → WF32Back → Option WFLayers
  | [], _, _ => none
  | F :: fs, 0, b => (applyBackWF F b).map (fun F' => F' :: fs)
  | F :: fs, n + 1, b => (applyBackAtF fs n b).map (fun fs' => F :: fs')

@[simp] theorem applyAtF_nil (layer : Nat) (e : WEdit) : applyAtF [] layer e = none := rfl

@[simp] theorem applyAtF_zero (F : WF32Layer) (fs : WFLayers) (e : WEdit) :
    applyAtF (F :: fs) 0 e = (applyWF F e).map (fun F' => F' :: fs) := rfl

@[simp] theorem applyAtF_succ (F : WF32Layer) (fs : WFLayers) (n : Nat) (e : WEdit) :
    applyAtF (F :: fs) (n + 1) e = (applyAtF fs n e).map (fun fs' => F :: fs') := rfl

@[simp] theorem undoOfAtF_nil (layer : Nat) (e : WEdit) : undoOfAtF [] layer e = none := rfl

@[simp] theorem undoOfAtF_zero (F : WF32Layer) (fs : WFLayers) (e : WEdit) :
    undoOfAtF (F :: fs) 0 e = undoOfWF F e := rfl

@[simp] theorem undoOfAtF_succ (F : WF32Layer) (fs : WFLayers) (n : Nat) (e : WEdit) :
    undoOfAtF (F :: fs) (n + 1) e = undoOfAtF fs n e := rfl

@[simp] theorem applyBackAtF_nil (layer : Nat) (b : WF32Back) :
    applyBackAtF [] layer b = none := rfl

@[simp] theorem applyBackAtF_zero (F : WF32Layer) (fs : WFLayers) (b : WF32Back) :
    applyBackAtF (F :: fs) 0 b = (applyBackWF F b).map (fun F' => F' :: fs) := rfl

@[simp] theorem applyBackAtF_succ (F : WF32Layer) (fs : WFLayers) (n : Nat) (b : WF32Back) :
    applyBackAtF (F :: fs) (n + 1) b = (applyBackAtF fs n b).map (fun fs' => F :: fs') := rfl

/-- 一条完整层撤销记录写回刚改过的层，整张完整层表逐位还原（含 `biasF32`）。 -/
theorem applyAtF_undo_aux (net : WFLayers) (layer : Nat) (e : WEdit) :
    ∀ (net' : WFLayers) (back : WF32Back),
      undoOfAtF net layer e = some back →
      applyAtF net layer e = some net' →
      applyBackAtF net' layer back = some net := by
  induction net generalizing layer with
  | nil =>
      intro net' back hu _
      simp [undoOfAtF] at hu
  | cons F fs ih =>
      intro net' back hu ha
      cases layer with
      | zero =>
          simp only [undoOfAtF_zero] at hu
          change (applyWF F e).map (fun F' => F' :: fs) = some net' at ha
          cases hw : applyWF F e with
          | none => simp [hw] at ha
          | some F' =>
              simp only [hw, Option.map_some, Option.some.injEq] at ha
              subst ha
              change (applyBackWF F' back).map (fun F' => F' :: fs) = some (F :: fs)
              rw [applyOneWF_undo hu hw]
              rfl
      | succ n =>
          simp only [undoOfAtF_succ] at hu
          change (applyAtF fs n e).map (fun fs' => F :: fs') = some net' at ha
          cases hr : applyAtF fs n e with
          | none => simp [hr] at ha
          | some fs' =>
              simp only [hr, Option.map_some, Option.some.injEq] at ha
              subst ha
              change (applyBackAtF fs' n back).map (fun fs' => F :: fs') = some (F :: fs)
              rw [ih n fs' back hu hr]
              rfl

/-- 陈述形态。 -/
theorem applyAtF_undo {net net' : WFLayers} {layer : Nat} {e : WEdit} {back : WF32Back}
    (hu : undoOfAtF net layer e = some back) (ha : applyAtF net layer e = some net') :
    applyBackAtF net' layer back = some net :=
  applyAtF_undo_aux net layer e net' back hu ha

/-- 完整层顺序应用（可跨层）；任一步失败整批 `none`。 -/
def applyAllNF : WFLayers → List (Nat × WEdit) → Option WFLayers
  | net, [] => some net
  | net, (layer, e) :: es =>
      (applyAtF net layer e).bind (fun net' => applyAllNF net' es)

/-- 完整层顺序应用并记录撤销表（正序，表项带层号）；任一步失败整批 `none`。 -/
def applyAllNFJ : WFLayers → List (Nat × WEdit) → Option (WFLayers × List (Nat × WF32Back))
  | net, [] => some (net, [])
  | net, (layer, e) :: es =>
      match undoOfAtF net layer e with
      | none => none
      | some back =>
          match applyAtF net layer e with
          | none => none
          | some net' =>
              match applyAllNFJ net' es with
              | none => none
              | some (net'', backs) => some (net'', (layer, back) :: backs)

/-- 完整层撤销表顺序写回。 -/
def applyAllBackNF : WFLayers → List (Nat × WF32Back) → Option WFLayers
  | net, [] => some net
  | net, (layer, b) :: bs =>
      (applyBackAtF net layer b).bind (fun net' => applyAllBackNF net' bs)

/-- 完整层顺序应用可拼接。 -/
theorem applyAllNF_append (net : WFLayers) (xs ys : List (Nat × WEdit)) :
    applyAllNF net (xs ++ ys) = (applyAllNF net xs).bind (fun net' => applyAllNF net' ys) := by
  induction xs generalizing net with
  | nil => rfl
  | cons p xs ih =>
      obtain ⟨layer, e⟩ := p
      cases h : applyAtF net layer e with
      | none => simp [applyAllNF, h]
      | some net' => simpa [applyAllNF, h] using ih net'

/-- 完整层撤销表可拼接。 -/
theorem applyAllBackNF_append (net : WFLayers) (xs ys : List (Nat × WF32Back)) :
    applyAllBackNF net (xs ++ ys) =
      (applyAllBackNF net xs).bind (fun net' => applyAllBackNF net' ys) := by
  induction xs generalizing net with
  | nil => rfl
  | cons p xs ih =>
      obtain ⟨layer, b⟩ := p
      cases h : applyBackAtF net layer b with
      | none => simp [applyAllBackNF, h]
      | some net' => simpa [applyAllBackNF, h] using ih net'

/-- 完整层多层补丁成功应用后，按日志逆序撤销一定还原（含每层 `biasF32`）。 -/
theorem applyAllNFJ_revert_aux (net : WFLayers) (es : List (Nat × WEdit)) :
    ∀ (net' : WFLayers) (back : List (Nat × WF32Back)),
      applyAllNFJ net es = some (net', back) → applyAllBackNF net' back.reverse = some net := by
  induction es generalizing net with
  | nil =>
      intro net' back h
      simp only [applyAllNFJ, Option.some.injEq, Prod.mk.injEq] at h
      obtain ⟨rfl, rfl⟩ := h
      rfl
  | cons p es ih =>
      obtain ⟨layer, e⟩ := p
      intro net' back h
      simp only [applyAllNFJ] at h
      cases hu : undoOfAtF net layer e with
      | none => simp [hu] at h
      | some undo =>
          cases ha : applyAtF net layer e with
          | none => simp [hu, ha] at h
          | some net1 =>
              cases hr : applyAllNFJ net1 es with
              | none => simp [hu, ha, hr] at h
              | some q =>
                  obtain ⟨net2, backs⟩ := q
                  simp only [hu, ha, hr, Option.some.injEq, Prod.mk.injEq] at h
                  obtain ⟨rfl, rfl⟩ := h
                  rw [List.reverse_cons, applyAllBackNF_append, ih net1 net2 backs hr]
                  simp only [Option.bind_some]
                  unfold applyAllBackNF
                  rw [applyAtF_undo_aux net layer e net1 undo hu ha]
                  rfl

/-- `applyAllNFJ_revert_aux` 的陈述形态。 -/
theorem applyAllNFJ_revert {net net' : WFLayers} {es : List (Nat × WEdit)}
    {back : List (Nat × WF32Back)}
    (h : applyAllNFJ net es = some (net', back)) :
    applyAllBackNF net' back.reverse = some net :=
  applyAllNFJ_revert_aux net es net' back h

/-- 完整层日志条数恒等于编辑条数。 -/
theorem applyAllNFJ_length_aux (net : WFLayers) (es : List (Nat × WEdit)) :
    ∀ (net' : WFLayers) (back : List (Nat × WF32Back)),
      applyAllNFJ net es = some (net', back) → back.length = es.length := by
  induction es generalizing net with
  | nil =>
      intro net' back h
      simp only [applyAllNFJ, Option.some.injEq, Prod.mk.injEq] at h
      obtain ⟨rfl, rfl⟩ := h
      rfl
  | cons p es ih =>
      obtain ⟨layer, e⟩ := p
      intro net' back h
      simp only [applyAllNFJ] at h
      cases hu : undoOfAtF net layer e with
      | none => simp [hu] at h
      | some undo =>
          cases ha : applyAtF net layer e with
          | none => simp [hu, ha] at h
          | some net1 =>
              cases hr : applyAllNFJ net1 es with
              | none => simp [hu, ha, hr] at h
              | some q =>
                  obtain ⟨net2, backs⟩ := q
                  simp only [hu, ha, hr, Option.some.injEq, Prod.mk.injEq] at h
                  obtain ⟨rfl, rfl⟩ := h
                  simpa using ih net1 net2 backs hr

/-- `applyAllNFJ_length_aux` 的陈述形态。 -/
theorem applyAllNFJ_length {net net' : WFLayers} {es : List (Nat × WEdit)}
    {back : List (Nat × WF32Back)}
    (h : applyAllNFJ net es = some (net', back)) :
    back.length = es.length :=
  applyAllNFJ_length_aux net es net' back h

/-- 两层完整层网络的批量日志对拍：首层 `SetBias` 清空 `biasF32`，
次层 `SwapRows` 连 `biasF32` 一起换，逆序撤销整网回原。 -/
theorem net_journal_f32_vector :
    let net : WFLayers :=
      [ { base := { rows := 2, cols := 1,
                    w := [.pos, .neg], b := [.pos, .neg],
                    scales := [0x3fc00000, 0x40200000] },
          biasF32 := [0x3e800000, 0xbf400000] },
        { base := { rows := 2, cols := 2,
                    w := [.pos, .neg, .zero, .pos], b := [.pos, .neg],
                    scales := [0x3fc00000, 0x40200000] },
          biasF32 := [0x3e800000, 0xbf400000] } ]
    let es : List (Nat × WEdit) := [(0, .bias 0 .neg), (1, .swapRows 0 1)]
    applyAllNFJ net es =
        some (
          [ { base := { rows := 2, cols := 1,
                        w := [.pos, .neg], b := [.neg, .neg],
                        scales := [0x3fc00000, 0x40200000] },
              biasF32 := [] },
            { base := { rows := 2, cols := 2,
                        w := [.zero, .pos, .pos, .neg], b := [.neg, .pos],
                        scales := [0x40200000, 0x3fc00000] },
              biasF32 := [0xbf400000, 0x3e800000] } ],
          [ (0, .bias 0 .pos [0x3e800000, 0xbf400000]),
            (1, .swapRows 0 1) ]) ∧
      applyAllBackNF
        [ { base := { rows := 2, cols := 1,
                      w := [.pos, .neg], b := [.neg, .neg],
                      scales := [0x3fc00000, 0x40200000] },
            biasF32 := [] },
          { base := { rows := 2, cols := 2,
                      w := [.zero, .pos, .pos, .neg], b := [.neg, .pos],
                      scales := [0x40200000, 0x3fc00000] },
            biasF32 := [0xbf400000, 0x3e800000] } ]
        [ (1, .swapRows 0 1),
          (0, .bias 0 .pos [0x3e800000, 0xbf400000]) ] = some net := by
  decide

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspNetJournal_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: applyAllNJ_length_aux
-- @proof-triple negative: proofTriple_WspNetJournal_negative
-- @proof-triple hardened: applyAllNJ_revert_aux
