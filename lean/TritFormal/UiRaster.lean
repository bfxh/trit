/- trit-ui/src/raster.rs 的几何、采样与预乘混合模型。
   覆盖 Rect::contains / rounded 圆角判定、字形坐标求位、8 位 source-over
   与输出缓冲长度/上限检查；不建模 GPU 驱动行为。 -/
import Init.Data.List.Basic
import Init.Data.Nat.Div.Lemmas
import Init.Omega
import Init.RCases

namespace UiRaster

/-- 左闭右开、上闭下开的像素矩形命中（i32 坐标）。 -/
def contains (rx ry : Int) (w h : Nat) (x y : Int) : Bool :=
  decide (rx ≤ x ∧ ry ≤ y ∧ x - rx < (w : Int) ∧ y - ry < (h : Int))

def natAbsDiff (a b : Nat) : Nat := if a ≥ b then a - b else b - a

def satSub (a b : Nat) : Nat := if a ≥ b then a - b else 0

/-- 两倍坐标上的圆角 SDF 单轴距离平方项。 -/
def delta (p o : Int) (size r : Nat) : Nat :=
  let d := 2 * (p - o).natAbs + 1
  let t := satSub (natAbsDiff d size) (size - r)
  t * t

/-- raster::rounded：先要求落在矩形内，再检查两轴平方和不超过 r²。 -/
def rounded (rx ry : Int) (w h radius : Nat) (x y : Int) : Bool :=
  if !contains rx ry w h x y then false
  else if radius = 0 then true
  else
    let r := Nat.min (2 * radius) (Nat.min w h)
    let dx := delta x rx w r
    let dy := delta y ry h r
    decide (dx + dy ≤ r * r)

theorem rounded_contains (rx ry : Int) (w h radius : Nat) (x y : Int)
    (hp : rounded rx ry w h radius x y = true) :
    contains rx ry w h x y = true := by
  unfold rounded at hp
  by_cases hc : contains rx ry w h x y = true
  · exact hc
  · simp [hc] at hp

theorem rounded_zero_radius (rx ry : Int) (w h : Nat) (x y : Int) :
    rounded rx ry w h 0 x y = contains rx ry w h x y := by
  unfold rounded
  by_cases hc : contains rx ry w h x y = true <;> simp [hc]

-- 对应 tests/render.rs 的 centers_rounding_and_clipped_glyph：
-- 5×5 矩形在半径 999（被夹到短边 5）时只保留圆角内部。
-- @proof-triple positive: rounded_corner_fixture
theorem rounded_corner_fixture :
    rounded 0 0 5 5 999 0 0 = false ∧
    rounded 0 0 5 5 999 1 1 = true ∧
    rounded 0 0 5 5 999 2 0 = true ∧
    rounded 0 0 5 5 999 2 2 = true ∧
    rounded 0 0 5 5 999 4 4 = false := by
  decide

-- @proof-triple negative: corner_is_not_covered_by_large_radius
theorem corner_is_not_covered_by_large_radius :
    rounded 0 0 5 5 999 0 0 ≠ true ∧
    rounded 0 0 5 5 999 4 4 ≠ true := by
  decide

/-- raster::blend 的单通道公式：source-over，加 127 后除以 255。 -/
def blendChannel (c d a : Nat) : Nat :=
  (c * a + d * (255 - a) + 127) / 255

theorem blend_alpha_zero (c d : Nat) : blendChannel c d 0 = d := by
  unfold blendChannel
  have h : c * 0 + d * (255 - 0) + 127 = 127 + 255 * d := by omega
  rw [h, Nat.add_mul_div_left _ _ (by decide : 0 < 255)]
  simp

theorem blend_alpha_full (c d : Nat) : blendChannel c d 255 = c := by
  unfold blendChannel
  have h : c * 255 + d * (255 - 255) + 127 = 127 + 255 * c := by omega
  rw [h, Nat.add_mul_div_left _ _ (by decide : 0 < 255)]
  simp

theorem blend_in_range (c d a : Nat) (hc : c ≤ 255) (hd : d ≤ 255) (ha : a ≤ 255) :
    blendChannel c d a ≤ 255 := by
  unfold blendChannel
  have h1 : c * a ≤ 255 * a := Nat.mul_le_mul_right _ hc
  have h2 : d * (255 - a) ≤ 255 * (255 - a) := Nat.mul_le_mul_right _ hd
  have hm : c * a + d * (255 - a) + 127 < 255 * 256 := by omega
  have hlt := Nat.div_lt_of_lt_mul hm
  omega

-- @proof-triple hardened: source_over_is_bounded
theorem source_over_is_bounded (c d a : Nat) (hc : c ≤ 255) (hd : d ≤ 255)
    (ha : a ≤ 255) : blendChannel c d a ≤ 255 :=
  blend_in_range c d a hc hd ha

-- 对应 tests/render.rs 的 source_over_is_premultiplied_and_deterministic。
theorem blend_fixture :
    blendChannel 255 0 128 = 128 ∧
    blendChannel 0 128 128 = 64 ∧
    blendChannel 255 128 128 = 192 ∧
    blendChannel 0 0 128 = 0 := by
  decide

/-- 栅格输出字节数：width × height × 4。 -/
def frameBytes (w h : Nat) : Nat := w * h * 4

/-- 64 Mi 像素上限按字节表达为 256 MiB。 -/
def tooLarge (w h : Nat) : Bool :=
  decide (256 * 1024 * 1024 < frameBytes w h)

/-- rasterize_into 的缓冲区大小检查。 -/
def sizeOk (w h outLen : Nat) : Bool :=
  decide (frameBytes w h = outLen)

theorem max_frame_too_large : tooLarge 65535 65535 = true := by decide

theorem empty_frame_bytes (h : Nat) : frameBytes 0 h = 0 := by
  simp [frameBytes]

theorem size_check_rejects (w h outLen : Nat) (hneq : frameBytes w h ≠ outLen) :
    sizeOk w h outLen = false := by
  simp [sizeOk, hneq]
-- @proof-triple positive: rounded_zero_radius_is_contains
theorem rounded_zero_radius_is_contains (rx ry : Int) (w h : Nat) (x y : Int) :
    rounded rx ry w h 0 x y = contains rx ry w h x y :=
  rounded_zero_radius rx ry w h x y

/-- 字形采样的列索引：像素中心在 3 列上的离散落点。 -/
def glyphCol (x0 w x : Nat) : Nat :=
  (2 * (x - x0) + 1) * 3 / (2 * w)

/-- 字形采样的行索引：像素中心在 5 行上的离散落点。 -/
def glyphRow (y0 h y : Nat) : Nat :=
  (2 * (y - y0) + 1) * 5 / (2 * h)

theorem glyph_col_lt (x0 w x : Nat) (hx : x0 ≤ x)
    (hx2 : x < x0 + w) : glyphCol x0 w x < 3 := by
  unfold glyphCol
  apply Nat.div_lt_of_lt_mul
  have hlt : x - x0 < w := by omega
  omega

theorem glyph_row_lt (y0 h y : Nat) (hy : y0 ≤ y)
    (hy2 : y < y0 + h) : glyphRow y0 h y < 5 := by
  unfold glyphRow
  apply Nat.div_lt_of_lt_mul
  have hlt : y - y0 < h := by omega
  omega

theorem glyph_index_lt_15 (x0 y0 w h x y : Nat)
    (hx : x0 ≤ x) (hx2 : x < x0 + w) (hy : y0 ≤ y) (hy2 : y < y0 + h) :
    glyphRow y0 h y * 3 + glyphCol x0 w x < 15 := by
  have hc := glyph_col_lt x0 w x hx hx2
  have hr := glyph_row_lt y0 h y hy hy2
  omega

end UiRaster
