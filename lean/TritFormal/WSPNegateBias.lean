/-
trit-formal / WSPNegateBias.lean

整行取反（`Edit::NegateRow`）与原始 f32 偏置（`Layer::bias_f32`）的**同号约束**。

`Layer` 里两套偏置：三值 `bias` 是行为判据，`bias_f32` 是"只影响读数与导出"的
原始幅度（`crates/trit-wspace/src/net.rs:27`）。二者必须同号，否则导出的读数与转发判决打架。

- `set_bias` 的处理是**清空**整层 `bias_f32`（改了三值偏置，旧幅度不再对应）；
- `swap_rows` 把 `bias_f32` 一起换位；
- `negate_row` 此前只翻三值与 `bias`，`bias_f32` 原样留下——这是本模块要钉的缺口。

模型只关心**符号**与**取反对合**：用 `Int` 代替 f32（`some m` 表示"录了一个
符号为 `sign m` 的幅度"），不碰舍入，所以不需要引入位模式或 `Float32`。

结论：正确的整行取反要把 `bias_f32` 一起翻；只翻三值会让 `Coherent` 破掉，
而 `Coherent` 是 `canonical` 规范键含 `bias_f32` 位模式的前提。

零依赖：只用 Lean 核心库。
-/
import TritFormal.WSP
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace NegateBias

open Trit

/-- 一行：三值权重、三值偏置、scale（正有理占位）、原始 f32 偏置（可选，整数模拟）。 -/
structure Row where
  /-- 三值权重。 -/
  w : List Trit
  /-- 三值偏置（行为判据）。 -/
  b : Trit
  /-- 行 scale；本模块只要求它不被取反改动。 -/
  s : Rat
  /-- 原始 f32 偏置的符号载体：`none` 表示没录，`some m` 表示幅度符号为 `sign m`。 -/
  biasF32 : Option Int

/-- 同号约束：录了 `biasF32`，三值偏置就必须等于它的符号。`none` 恒相容。 -/
def Coherent (r : Row) : Prop := ∀ m, r.biasF32 = some m → r.b = signOf m

/-- 取反在整数层就是取负（`Trit::neg` 的符号版）。 -/
theorem signOf_neg_int (m : Int) : signOf (-m) = (signOf m).neg := by
  rcases Int.lt_trichotomy m 0 with h | h | h
  · have h' : 0 < -m := by omega
    rw [signOf_pos h', signOf_neg h]
    rfl
  · subst h
    simp [signOf]
    rfl
  · have h' : -m < 0 := by omega
    rw [signOf_neg h', signOf_pos h]
    rfl

/-- **正确的整行取反**：权重、三值偏置、`biasF32` 三者一起翻。 -/
def negate (r : Row) : Row :=
  ⟨r.w.map Trit.neg, r.b.neg, r.s, r.biasF32.map fun m => -m⟩

/-- 目前 Rust `negate_row` 的形状：只翻权重与三值偏置，`biasF32` 原样。 -/
def negateTritOnly (r : Row) : Row :=
  ⟨r.w.map Trit.neg, r.b.neg, r.s, r.biasF32⟩

/-- 取反是对合：`Undo::NegateRow` 靠"再做一次"撤销，这一步必须精确。 -/
theorem negate_negate (r : Row) : negate (negate r) = r := by
  rcases r with ⟨w, b, s, biasF32⟩
  simp [negate, List.map_map, Trit.neg_neg, Function.comp_def, Int.neg_neg]

/-- **取反保同号**：录了幅度的行取反后仍然同号。 -/
theorem negate_coherent (r : Row) (h : Coherent r) : Coherent (negate r) := by
  intro m' hm'
  cases hb : r.biasF32 with
  | none => simp [negate, hb] at hm'
  | some m =>
      have hm' : -m = m' := by simpa [negate, hb] using hm'
      have hm : m' = -m := hm'.symm
      subst hm
      rw [signOf_neg_int]
      exact congrArg Trit.neg (h m hb)

/-- 反例用的行：偏置 `+1`、幅度 `+3`，两者同号。 -/
def rowPos : Row := ⟨[], .True, 1, some 3⟩

/-- `rowPos` 满足同号约束。 -/
theorem rowPos_coherent : Coherent rowPos := by
  intro m hm
  simp [rowPos] at hm
  subst hm
  rfl

/-- **只翻三值会破掉同号约束**：偏置翻成 `-1`，幅度还停在 `+3`。 -/
theorem negateTritOnly_breaks : ¬ Coherent (negateTritOnly rowPos) := by
  intro h
  have hb : Trit.neg .True = signOf 3 := h 3 rfl
  simp [signOf, Trit.neg] at hb

/-- 同一行按正确方式取反后仍然同号。 -/
theorem negate_keeps : Coherent (negate rowPos) :=
  negate_coherent rowPos rowPos_coherent

/-- 通用版：只要原始行同号且幅度非零，只翻三值就一定破约束。 -/
theorem negateTritOnly_breaks_generic (m : Int) (hm : m ≠ 0) :
    ¬ Coherent (negateTritOnly ⟨[], signOf m, 1, some m⟩) := by
  intro h
  have hb : Trit.neg (signOf m) = signOf m := h m rfl
  rcases Int.lt_trichotomy m 0 with hneg | hzero | hpos
  · have hs : signOf m = .False := signOf_neg hneg
    rw [hs] at hb
    exact absurd hb (by decide)
  · exact hm hzero
  · have hs : signOf m = .True := signOf_pos hpos
    rw [hs] at hb
    exact absurd hb (by decide)

end NegateBias
end WSP
end TritFormal

-- @proof-triple positive: signOf_neg_int
-- @proof-triple negative: negateTritOnly_breaks_generic
-- @proof-triple hardened: negate_negate
