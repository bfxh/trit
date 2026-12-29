/- trit-ui/src/ui.rs、ui/input.rs、ui/paint.rs 的交互与绘制模型。
   覆盖前序无障碍树的可聚焦条件、隐藏子树取消交互状态、指针抬起时的
   click 判定、Tab 环、状态优先级与焦点边框宽度，以及按钮文本居中布局。
   代码级锚点见 crates/trit-ui/tests/input.rs。 -/
import Init.Data.List.Basic
import Init.Omega
import Init.RCases

namespace UiInteraction

abbrev Color := Nat × Nat × Nat × Nat

inductive Role where
  | panel
  | label
  | button
  | spacer
  deriving DecidableEq

structure State where
  hovered : Bool
  pressed : Bool
  focused : Bool
  deriving DecidableEq

def idleState : State :=
  { hovered := false, pressed := false, focused := false }

/-- 与 crates/trit-ui/src/ui.rs 的 Role/focusable 对应：只有按钮且几何非空可聚焦。 -/
def focusable (role : Role) (nonEmpty : Bool) : Bool :=
  (role == .button) && nonEmpty

/-- 隐藏子树时 clear_hover/clear_focus/clear_press 的 filter(outside) 模型。 -/
def cancelSlot (inside : Nat → Bool) : Option Nat → Option Nat
  | none => none
  | some id => if inside id then none else some id

def stateOf (hover press focus : Option Nat) (id : Nat) : State :=
  { hovered := decide (hover = some id)
    pressed := decide (press = some id)
    focused := decide (focus = some id) }

/-- 与 ui/input.rs 的 Up 分支一致：只有按下与抬起命中同一按钮才产生 Click。 -/
def clickOnUp : Option Nat → Option Nat → Bool
  | some a, some b => decide (a = b)
  | _, _ => false

/-- Tab 顺序遍历：无焦点从第一个开始，否则取下一个并回绕。 -/
def tabNext (n : Nat) (pos : Option Nat) : Nat :=
  match pos with
  | none => 0
  | some i => (i + 1) % n

/-- 与 ui/paint.rs 的背景选择一致：pressed 优先于 hovered，再退回 background。 -/
def activeBackground (bg hover pressed : Color) (st : State) : Color :=
  if st.pressed then pressed
  else if st.hovered then hover
  else bg

def borderEdge (normal focus : Color) (focused : Bool) : Color :=
  if focused then focus else normal

/-- 聚焦时至少画一像素边框，其余至少保留样式边框。 -/
def borderWidth (base : Nat) (focused : Bool) : Nat :=
  max base (if focused then 1 else 0)

/-- 文本在主轴/交叉轴上的居中偏移，对应 paint.rs 的 saturating_add + div_euclid。 -/
def centerPos (start avail content : Int) : Int :=
  start + (avail - content) / 2

/-- 边框内单元：bounds 内缩 width 后宽度、高度各减 2*width。 -/
def inset (size cut : Nat) : Nat :=
  size - 2 * cut

-- @proof-triple positive: pressed_dominates_hover
theorem pressed_dominates_hover (bg hover pressed : Color) :
    activeBackground bg hover pressed
      { hovered := true, pressed := true, focused := false } = pressed := by
  simp [activeBackground]

theorem hover_dominates_idle (bg hover pressed : Color) :
    activeBackground bg hover pressed
      { hovered := true, pressed := false, focused := false } = hover := by
  simp [activeBackground]

theorem idle_uses_background (bg hover pressed : Color) :
    activeBackground bg hover pressed
      { hovered := false, pressed := false, focused := false } = bg := by
  simp [activeBackground]

-- @proof-triple negative: released_elsewhere_no_click
theorem released_elsewhere_no_click (a b : Nat) (h : a ≠ b) :
    clickOnUp (some a) (some b) = false := by
  simp [clickOnUp, h]

-- @proof-triple hardened: focusable_iff
theorem focusable_iff (role : Role) (nonEmpty : Bool) :
    focusable role nonEmpty = true ↔ role = .button ∧ nonEmpty = true := by
  cases role <;> cases nonEmpty <;> simp [focusable]

theorem label_never_focusable (nonEmpty : Bool) :
    focusable .label nonEmpty = false := by
  cases nonEmpty <;> rfl

theorem empty_button_not_focusable :
    focusable .button false = false := rfl

theorem click_fixture :
    clickOnUp (some 4) (some 4) = true ∧
    clickOnUp (some 4) (some 5) = false ∧
    clickOnUp none none = false ∧
    clickOnUp none (some 4) = false := by
  decide

theorem click_requires_pressed (pressed target : Option Nat)
    (h : clickOnUp pressed target = true) : pressed.isSome = true := by
  cases pressed <;> cases target <;> simp [clickOnUp] at h ⊢

theorem click_requires_same_target (pressed target : Option Nat)
    (h : clickOnUp pressed target = true) : pressed = target := by
  cases pressed with
  | none => simp [clickOnUp] at h
  | some a =>
    cases target with
    | none => simp [clickOnUp] at h
    | some b => simpa [clickOnUp] using h

theorem tab_next_lt (n i : Nat) (hn : 0 < n) : tabNext n (some i) < n := by
  simp [tabNext]
  exact Nat.mod_lt _ hn

theorem tab_next_wraps (n : Nat) (hn : 0 < n) : tabNext n (some (n - 1)) = 0 := by
  change (n - 1 + 1) % n = 0
  have h : n - 1 + 1 = n := Nat.sub_add_cancel (Nat.succ_le_of_lt hn)
  rw [h]
  exact Nat.mod_self n

theorem tab_none_starts_first (n : Nat) : tabNext n none = 0 := rfl

theorem tab_fixture :
    tabNext 2 none = 0 ∧ tabNext 2 (some 0) = 1 ∧ tabNext 2 (some 1) = 0 ∧
    tabNext 2 (some 5) = 0 := by
  decide

theorem border_width_unfocused (base : Nat) : borderWidth base false = base := by
  simp [borderWidth]

theorem border_width_focused (base : Nat) :
    borderWidth base true = max base 1 := by
  simp [borderWidth]

theorem focused_border_at_least_one (base : Nat) : 1 ≤ borderWidth base true := by
  rw [border_width_focused]
  exact Nat.le_max_right base 1

theorem border_width_ge_base (base : Nat) (focused : Bool) :
    base ≤ borderWidth base focused := by
  cases focused
  · simp [borderWidth]
  · rw [border_width_focused]
    exact Nat.le_max_left base 1

theorem focused_edge_color (normal focus : Color) :
    borderEdge normal focus true = focus := by
  simp [borderEdge]

theorem unfocused_edge_color (normal focus : Color) :
    borderEdge normal focus false = normal := by
  simp [borderEdge]

theorem cancel_clears_inside (inside : Nat → Bool) (id : Nat)
    (h : inside id = true) : cancelSlot inside (some id) = none := by
  simp [cancelSlot, h]

theorem cancel_keeps_outside (inside : Nat → Bool) (id : Nat)
    (h : inside id = false) : cancelSlot inside (some id) = some id := by
  simp [cancelSlot, h]

theorem cancelled_slot_not_id (inside : Nat → Bool) (id : Nat)
    (h : inside id = true) (slot : Option Nat) :
    cancelSlot inside slot ≠ some id := by
  cases slot with
  | none => simp [cancelSlot]
  | some x =>
    by_cases hx : x = id
    · subst hx
      simp [cancelSlot, h]
    · intro heq
      cases hix : inside x <;> simp [cancelSlot, hix] at heq
      exact hx heq

theorem cancelled_subtree_is_idle (inside : Nat → Bool) (id : Nat)
    (h : inside id = true) (hover press focus : Option Nat) :
    stateOf (cancelSlot inside hover) (cancelSlot inside press)
      (cancelSlot inside focus) id = idleState := by
  have hh := cancelled_slot_not_id inside id h hover
  have hp := cancelled_slot_not_id inside id h press
  have hf := cancelled_slot_not_id inside id h focus
  simp [stateOf, idleState, hh, hp, hf]

theorem text_center_fixture :
    centerPos 4 22 3 = 13 ∧ centerPos 4 12 5 = 7 := by
  decide

theorem focused_inner_bounds_fixture :
    inset 30 1 = 28 ∧ inset 20 1 = 18 := by
  decide

end UiInteraction