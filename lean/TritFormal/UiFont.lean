/- trit-ui/src/font.rs 的 3×5 点阵与尺寸模型。
   表值按八进制每行三位；reverse_bits() >> 1 将第 0 行放到低 3 位，
   maskFromRows 用同样的行主序展开。尺寸模型镜像 measure 的截断与饱和。 -/
import Init.Data.List.Lemmas
import Init.Data.Nat.Div.Lemmas
import Init.Omega
import Init.RCases

namespace UiFont

/-- ASCII 小写映射到大写，其余保持不变。 -/
def upperCode (c : Nat) : Nat :=
  if 97 ≤ c ∧ c ≤ 122 then c - 32 else c

/-- 3×5 字形表的 15 位原始行值，默认项是问号。 -/
def rows (c : Nat) : Nat :=
  match upperCode c with
  | 48 => 31599
  | 49 => 11415
  | 50 => 29671
  | 51 => 29647
  | 52 => 23497
  | 53 => 31183
  | 54 => 31215
  | 55 => 29266
  | 56 => 31727
  | 57 => 31695
  | 65 => 11245
  | 66 => 27566
  | 67 => 31015
  | 68 => 27502
  | 69 => 31143
  | 70 => 31140
  | 71 => 31087
  | 72 => 23533
  | 73 => 29847
  | 74 => 4714
  | 75 => 23469
  | 76 => 18727
  | 77 => 24557
  | 78 => 24573
  | 79 => 11114
  | 80 => 31716
  | 81 => 31611
  | 82 => 31661
  | 83 => 30863
  | 84 => 29842
  | 85 => 23407
  | 86 => 23402
  | 87 => 23549
  | 88 => 23213
  | 89 => 23186
  | 90 => 29351
  | 43 => 1488
  | 45 => 448
  | 61 => 3640
  | 42 => 2728
  | 58 => 1040
  | 46 => 2
  | 44 => 20
  | 47 => 4772
  | 91 => 26918
  | 93 => 12875
  | 40 => 10530
  | 41 => 8778
  | 95 => 7
  | 62 => 17492
  | 60 => 5393
  | 33 => 9346
  | 37 => 21157
  | 35 => 24445
  | 32 => 0
  | _ => 29314

/-- 反转一个 3 位行，使最左列落在最低位。 -/
def rev3 (n : Nat) : Nat :=
  (n % 2) * 4 + ((n / 2) % 2) * 2 + (n / 4) % 2

/-- 从 15 位表值取出行主序的五组三位行。 -/
def rowDigits (v : Nat) : List Nat :=
  [(v / 4096) % 8, (v / 512) % 8, (v / 64) % 8, (v / 8) % 8, v % 8]

/-- 把五行三位展开为低位在前的 15 位掩码。 -/
def maskFromRows : List Nat → Nat
  | [] => 0
  | r :: rs => rev3 r + 8 * maskFromRows rs

/-- font::glyph 的模型：返回 u64 的低 15 位。 -/
def glyphMask (c : Nat) : Nat := maskFromRows (rowDigits (rows c))

theorem rev3_lt (n : Nat) (_h : n < 8) : rev3 n < 8 := by
  have h1 : n % 2 < 2 := Nat.mod_lt _ (by decide)
  have h2 : (n / 2) % 2 < 2 := Nat.mod_lt _ (by decide)
  have h3 : (n / 4) % 2 < 2 := Nat.mod_lt _ (by decide)
  unfold rev3
  omega

theorem maskFromRows_lt (rs : List Nat) (hb : ∀ r ∈ rs, r < 8) :
    maskFromRows rs < 8 ^ rs.length := by
  induction rs with
  | nil => simp [maskFromRows]
  | cons r rs ih =>
    have hr : rev3 r < 8 := rev3_lt r (hb r List.mem_cons_self)
    have ht : maskFromRows rs < 8 ^ rs.length :=
      ih (fun x hx => hb x (List.mem_cons_of_mem r hx))
    simp only [maskFromRows, List.length_cons, Nat.pow_succ]
    have h8 : 8 ^ rs.length * 8 = 8 * 8 ^ rs.length := Nat.mul_comm _ _
    rw [h8]
    omega

theorem glyph_mask_15bit (c : Nat) : glyphMask c < 32768 := by
  unfold glyphMask
  have hb : ∀ r ∈ rowDigits (rows c), r < 8 := by
    intro r hr
    simp [rowDigits] at hr
    rcases hr with rfl | rfl | rfl | rfl | rfl <;> omega
  have h := maskFromRows_lt (rowDigits (rows c)) hb
  simpa [rowDigits] using h
-- @proof-triple positive: glyph_lowercase_and_table
theorem glyph_lowercase_and_table :
    glyphMask 97 = glyphMask 65 ∧
    glyphMask 76 = 0b111001001001001 ∧
    glyphMask 43 = 0b000010111010000 := by
  decide

-- @proof-triple negative: unsupported_glyph_is_question
theorem unsupported_glyph_is_question :
    glyphMask 20320 ≠ glyphMask 65 ∧ glyphMask 20320 = glyphMask 63 := by
  decide

-- @proof-triple hardened: glyph_mask_bounded
theorem glyph_mask_bounded (c : Nat) : glyphMask c < 32768 := glyph_mask_15bit c

/-- 镜像 measure：空串返回 (0,0)，非空串截断字符数并饱和到 u16。 -/
def measureModel (chars scale : Nat) : Nat × Nat :=
  if chars = 0 then (0, 0)
  else
    let s := Nat.max scale 1
    let count := Nat.min chars 16384
    (Nat.min ((count * 4 - 1) * s) 65535, Nat.min (5 * s) 65535)

theorem measure_empty (scale : Nat) : measureModel 0 scale = (0, 0) := by
  simp [measureModel]

theorem measure_scale_zero (chars : Nat) (h : 0 < chars) :
    measureModel chars 0 = measureModel chars 1 := by
  have hne : chars ≠ 0 := by omega
  simp [measureModel, hne]

theorem measure_bounds (chars scale : Nat) :
    (measureModel chars scale).1 ≤ 65535 ∧
    (measureModel chars scale).2 ≤ 65535 := by
  unfold measureModel
  split
  · simp
  · dsimp only
    exact ⟨Nat.min_le_right _ _, Nat.min_le_right _ _⟩

-- 对应 crates/trit-ui/tests/layout.rs 的 bitmap_metrics_and_masks。
theorem measure_fixture :
    measureModel 3 2 = (22, 10) ∧
    measureModel 1 0 = (3, 5) ∧
    measureModel 17000 255 = (65535, 1275) := by
  decide

end UiFont
