/- trit-ui/src/style.rs 的不可变样式与调色板模型。
   结构与 Rust 的 Style/Palette 字段一一对应；builder 每次只更新目标字段，
   这里证明默认值精确、setter 互不串扰以及链式调用的字段保持性。 -/
import Init.Data.List.Basic
import Init.Omega
import Init.RCases

namespace UiStyle

abbrev Color := Nat × Nat × Nat × Nat

inductive Direction where
  | row
  | column
  deriving DecidableEq

inductive Justify where
  | start
  | center
  | end
  | spaceBetween
  deriving DecidableEq

inductive Align where
  | start
  | center
  | end
  | stretch
  deriving DecidableEq

structure Palette where
  background : Color
  foreground : Color
  hover : Color
  pressed : Color
  focus : Color
  deriving DecidableEq

structure Style where
  width : Option Nat
  height : Option Nat
  direction : Direction
  grow : Nat
  justify : Justify
  align : Align
  gap : Nat
  padding : Nat
  margin : Nat
  border : Nat
  borderColor : Color
  radius : Nat
  clip : Bool
  visible : Bool
  scale : Nat
  palette : Palette
  deriving DecidableEq

def defaultPalette : Palette :=
  { background := (0, 0, 0, 0)
    foreground := (245, 248, 255, 255)
    hover := (42, 104, 179, 255)
    pressed := (19, 64, 131, 255)
    focus := (255, 194, 72, 255) }

def paletteNew (bg fg : Color) : Palette :=
  { defaultPalette with background := bg, foreground := fg }

def setPaletteBackground (p : Palette) (v : Color) : Palette :=
  { p with background := v }

def setPaletteForeground (p : Palette) (v : Color) : Palette :=
  { p with foreground := v }

def setPaletteHover (p : Palette) (v : Color) : Palette :=
  { p with hover := v }

def setPalettePressed (p : Palette) (v : Color) : Palette :=
  { p with pressed := v }

def setPaletteFocus (p : Palette) (v : Color) : Palette :=
  { p with focus := v }

def defaultStyle : Style :=
  { width := none
    height := none
    direction := .column
    grow := 0
    justify := .start
    align := .start
    gap := 0
    padding := 0
    margin := 0
    border := 0
    borderColor := (0, 0, 0, 255)
    radius := 0
    clip := false
    visible := true
    scale := 1
    palette := defaultPalette }

def newStyle : Style := defaultStyle

def setWidth (s : Style) (v : Nat) : Style := { s with width := some v }
def setHeight (s : Style) (v : Nat) : Style := { s with height := some v }
def setBorder (s : Style) (v : Nat) (color : Color) : Style :=
  { s with border := v, borderColor := color }
def setDirection (s : Style) (v : Direction) : Style := { s with direction := v }
def setGrow (s : Style) (v : Nat) : Style := { s with grow := v }
def setJustify (s : Style) (v : Justify) : Style := { s with justify := v }
def setAlign (s : Style) (v : Align) : Style := { s with align := v }
def setGap (s : Style) (v : Nat) : Style := { s with gap := v }
def setPadding (s : Style) (v : Nat) : Style := { s with padding := v }
def setMargin (s : Style) (v : Nat) : Style := { s with margin := v }
def setRadius (s : Style) (v : Nat) : Style := { s with radius := v }
def setClip (s : Style) (v : Bool) : Style := { s with clip := v }
def setVisible (s : Style) (v : Bool) : Style := { s with visible := v }
def setScale (s : Style) (v : Nat) : Style := { s with scale := v }
def setPalette (s : Style) (v : Palette) : Style := { s with palette := v }

/-- 字号为零时按一处理。 -/
def effectiveScale (s : Style) : Nat := Nat.max s.scale 1

-- @proof-triple positive: default_style_exact
theorem default_style_exact :
    defaultStyle.width = none ∧
    defaultStyle.height = none ∧
    defaultStyle.direction = .column ∧
    defaultStyle.justify = .start ∧
    defaultStyle.align = .start ∧
    defaultStyle.border = 0 ∧
    defaultStyle.clip = false ∧
    defaultStyle.visible = true ∧
    defaultStyle.scale = 1 ∧
    defaultStyle.gap = 0 ∧
    defaultStyle.padding = 0 ∧
    defaultStyle.margin = 0 ∧
    defaultStyle.radius = 0 := by
  decide

theorem palette_new_exact (bg fg : Color) :
    (paletteNew bg fg).background = bg ∧
    (paletteNew bg fg).foreground = fg ∧
    (paletteNew bg fg).hover = (42, 104, 179, 255) ∧
    (paletteNew bg fg).pressed = (19, 64, 131, 255) ∧
    (paletteNew bg fg).focus = (255, 194, 72, 255) := by
  simp [paletteNew, defaultPalette]

-- @proof-triple negative: builder_does_not_leak_cross_field
theorem builder_does_not_leak_cross_field :
    (setWidth defaultStyle 7).height ≠ some 7 ∧
    (setHeight defaultStyle 7).width ≠ some 7 ∧
    (setGap defaultStyle 4).padding ≠ 4 := by
  decide

-- @proof-triple hardened: style_builders_preserve_other_fields
theorem style_builders_preserve_other_fields :
    (setWidth defaultStyle 10).height = defaultStyle.height ∧
    (setWidth defaultStyle 10).direction = defaultStyle.direction ∧
    (setHeight defaultStyle 20).width = defaultStyle.width ∧
    (setBorder defaultStyle 2 (1, 2, 3, 255)).border = 2 ∧
    (setBorder defaultStyle 2 (1, 2, 3, 255)).borderColor = (1, 2, 3, 255) ∧
    (setVisible defaultStyle false).visible = false ∧
    (setVisible defaultStyle false).clip = defaultStyle.clip ∧
    (setScale defaultStyle 3).scale = 3 ∧
    (setPalette defaultStyle (paletteNew (7, 8, 9, 255) (1, 1, 1, 255))).palette.background =
      (7, 8, 9, 255) := by
  decide

theorem palette_builders_isolated (p : Palette) (v : Color) :
    (setPaletteBackground p v).foreground = p.foreground ∧
    (setPaletteForeground p v).background = p.background ∧
    (setPaletteHover p v).pressed = p.pressed ∧
    (setPalettePressed p v).focus = p.focus ∧
    (setPaletteFocus p v).hover = p.hover := by
  simp [setPaletteBackground, setPaletteForeground, setPaletteHover,
    setPalettePressed, setPaletteFocus]

theorem setter_chain_exact :
    let s := setWidth (setHeight defaultStyle 20) 10
    s.width = some 10 ∧ s.height = some 20 ∧ s.visible = true ∧
    s.direction = .column ∧ s.scale = 1 := by
  decide

theorem effective_scale_zero (s : Style) (h : s.scale = 0) :
    effectiveScale s = 1 := by
  simp [effectiveScale, h]

theorem effective_scale_positive (s : Style) (h : 0 < s.scale) :
    effectiveScale s = s.scale := by
  unfold effectiveScale
  exact Nat.max_eq_left (Nat.succ_le_of_lt h)

end UiStyle