import Init.Omega
import Init.Data.Nat.Bitwise.Lemmas

/-!
Mask2 共享内存 swizzle 的纯算术层：K32 `slot(line, w)` 与 K16 `slot16(line, w)` 的
单射、界内与行偏置性质。从 `WgslMask2` 拆出，主文件只保留点积与累加模型。
-/

namespace TritFormal.WGSL

/-! ## K32 共享内存 swizzle：`slot(line, w) = (33 * line) ^ w` -/

/-- 对应 WGSL `fn slot(line, word) { return (33u * line) ^ word; }`。 -/
def mask2Slot (line w : Nat) : Nat := (33 * line) ^^^ w

/-- 对应 WGSL `const ROW8 / ROW16 / ROW24 = 8u/16u/24u * 33u`。 -/
def mask2Row8 : Nat := 8 * 33
def mask2Row16 : Nat := 16 * 33
def mask2Row24 : Nat := 24 * 33

theorem mul33_div32 {line : Nat} (hl : line < 32) : (33 * line) / 32 = line := by
  have heq : 33 * line = line + 32 * line := by omega
  rw [heq, Nat.add_mul_div_left line line (by decide : 0 < 32)]
  rw [Nat.div_eq_of_lt hl, Nat.zero_add]

theorem mul33_mod32 {line : Nat} (hl : line < 32) : (33 * line) % 32 = line := by
  have heq : 33 * line = line * 32 + line := by omega
  rw [heq, Nat.mul_add_mod_self_right line 32 line]
  exact Nat.mod_eq_of_lt hl

theorem mask2Slot_div32 {line w : Nat} (hl : line < 32) (hw : w < 32) :
    mask2Slot line w / 32 = line := by
  unfold mask2Slot
  have h := Nat.xor_div_two_pow (a := 33 * line) (b := w) (n := 5)
  have h5 : (2 : Nat) ^ 5 = 32 := by decide
  rw [h5] at h
  rw [h]
  have hw' : w / 32 = 0 := Nat.div_eq_of_lt hw
  rw [hw', Nat.xor_zero, mul33_div32 hl]

theorem mask2Slot_mod32 {line w : Nat} (hl : line < 32) (hw : w < 32) :
    mask2Slot line w % 32 = line ^^^ w := by
  unfold mask2Slot
  have h := Nat.xor_mod_two_pow (a := 33 * line) (b := w) (n := 5)
  have h5 : (2 : Nat) ^ 5 = 32 := by decide
  rw [h5] at h
  rw [h]
  have hw' : w % 32 = w := Nat.mod_eq_of_lt hw
  rw [hw', mul33_mod32 hl]

theorem eq_of_div32_mod32 {x y : Nat}
    (hd : x / 32 = y / 32) (hm : x % 32 = y % 32) : x = y := by
  have hx := Nat.div_add_mod x 32
  have hy := Nat.div_add_mod y 32
  omega

theorem xor_cancel_left {a b c : Nat} (h : a ^^^ b = a ^^^ c) : b = c := by
  have h2 := congrArg (fun x => a ^^^ x) h
  rw [← Nat.xor_assoc, ← Nat.xor_assoc, Nat.xor_self, Nat.zero_xor] at h2
  simpa using h2

theorem mask2Slot_injective {l1 w1 l2 w2 : Nat}
    (hl1 : l1 < 32) (hw1 : w1 < 32) (hl2 : l2 < 32) (hw2 : w2 < 32)
    (h : mask2Slot l1 w1 = mask2Slot l2 w2) : l1 = l2 ∧ w1 = w2 := by
  have hd : l1 = l2 := by
    have := congrArg (fun x => x / 32) h
    simpa [mask2Slot_div32 hl1 hw1, mask2Slot_div32 hl2 hw2] using this
  subst hd
  have hm : l1 ^^^ w1 = l1 ^^^ w2 := by
    have := congrArg (fun x => x % 32) h
    simpa [mask2Slot_mod32 hl1 hw1, mask2Slot_mod32 hl2 hw2] using this
  exact ⟨rfl, xor_cancel_left hm⟩

theorem mask2Slot_lt_512 {line w : Nat} (hl : line < 16) (hw : w < 32) :
    mask2Slot line w < 512 := by
  unfold mask2Slot
  have h512 : (2 : Nat) ^ 9 = 512 := by decide
  have hx : 33 * line < 2 ^ 9 := by rw [h512]; omega
  have hy : w < 2 ^ 9 := by rw [h512]; omega
  rw [← h512]
  exact Nat.xor_lt_two_pow hx hy

theorem mask2Slot_lt_1024 {line w : Nat} (hl : line < 32) (hw : w < 32) :
    mask2Slot line w < 1024 := by
  unfold mask2Slot
  have h1024 : (2 : Nat) ^ 10 = 1024 := by decide
  have hx : 33 * line < 2 ^ 10 := by rw [h1024]; omega
  have hy : w < 2 ^ 10 := by rw [h1024]; omega
  rw [← h1024]
  exact Nat.xor_lt_two_pow hx hy

theorem xor_of_lt8_eq_add {l b : Nat} (hl : l < 8)
    (hb : b = 8 ∨ b = 16 ∨ b = 24) : l ^^^ b = l + b := by
  have hcases : l = 0 ∨ l = 1 ∨ l = 2 ∨ l = 3 ∨ l = 4 ∨ l = 5 ∨ l = 6 ∨ l = 7 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    rcases hb with rfl | rfl | rfl <;> decide

theorem mask2Slot_xor_bias {l w b : Nat} (hl : l < 8) (hw : w < 32)
    (hb : b = 8 ∨ b = 16 ∨ b = 24) :
    mask2Slot l w ^^^ (33 * b) = mask2Slot (l + b) w := by
  have hb32 : b < 32 := by rcases hb with rfl | rfl | rfl <;> omega
  have hdb := mul33_div32 hb32
  have hmb := mul33_mod32 hb32
  have hxor := xor_of_lt8_eq_add hl hb
  have hlb32 : l + b < 32 := by rcases hb with rfl | rfl | rfl <;> omega
  apply eq_of_div32_mod32
  · have h5 : (2 : Nat) ^ 5 = 32 := by decide
    have hdiv := Nat.xor_div_two_pow (a := mask2Slot l w) (b := 33 * b) (n := 5)
    rw [h5] at hdiv
    rw [hdiv, mask2Slot_div32 (by omega : l < 32) hw, hdb, hxor]
    exact (mask2Slot_div32 hlb32 hw).symm
  · have hmod := Nat.xor_mod_two_pow (a := mask2Slot l w) (b := 33 * b) (n := 5)
    have h5 : (2 : Nat) ^ 5 = 32 := by decide
    rw [h5] at hmod
    rw [hmod, mask2Slot_mod32 (by omega : l < 32) hw, hmb]
    have hcomm : (l ^^^ w) ^^^ b = (l ^^^ b) ^^^ w := by
      rw [Nat.xor_assoc, Nat.xor_comm w b, ← Nat.xor_assoc]
    rw [hcomm, hxor]
    exact (mask2Slot_mod32 hlb32 hw).symm

theorem mask2Slot_xor_row8 {l w : Nat} (hl : l < 8) (hw : w < 32) :
    mask2Slot l w ^^^ mask2Row8 = mask2Slot (l + 8) w := by
  simpa [mask2Row8] using mask2Slot_xor_bias (l := l) (w := w) (b := 8) hl hw (by simp)

theorem mask2Slot_xor_row16 {l w : Nat} (hl : l < 8) (hw : w < 32) :
    mask2Slot l w ^^^ mask2Row16 = mask2Slot (l + 16) w := by
  simpa [mask2Row16] using mask2Slot_xor_bias (l := l) (w := w) (b := 16) hl hw (by simp)

theorem mask2Slot_xor_row24 {l w : Nat} (hl : l < 8) (hw : w < 32) :
    mask2Slot l w ^^^ mask2Row24 = mask2Slot (l + 24) w := by
  simpa [mask2Row24] using mask2Slot_xor_bias (l := l) (w := w) (b := 24) hl hw (by simp)

/-! ## K16 共享内存 swizzle：`slot16(line, w) = line * 16 + (w ^ (line % 16))` -/

/-- 对应 `mask2_k16.wgsl` 的 `slot16`；`line < 32`、`w < 16` 时高/低半字不重叠。 -/
def mask2Slot16 (line w : Nat) : Nat := line * 16 + (w ^^^ (line % 16))

/-- 对应 `BIAS8 = (8u << 4u) | (8u & 15u)` 等三个偏置常量。 -/
def mask2K16Bias8 : Nat := 8 * 16 + 8
def mask2K16Bias16 : Nat := 16 * 16
def mask2K16Bias24 : Nat := 24 * 16 + 8

theorem mask2Slot16_low_lt {line w : Nat} (hw : w < 16) :
    w ^^^ (line % 16) < 16 := by
  have h16 : (2 : Nat) ^ 4 = 16 := by decide
  have hlmod : line % 16 < 16 := Nat.mod_lt line (by decide : 0 < 16)
  rw [← h16] at hw hlmod ⊢
  exact Nat.xor_lt_two_pow hw hlmod

theorem mask2Slot16_div16 {line w : Nat} (hw : w < 16) :
    mask2Slot16 line w / 16 = line := by
  unfold mask2Slot16
  have hlow := mask2Slot16_low_lt (line := line) hw
  have heq : line * 16 + (w ^^^ (line % 16)) = (w ^^^ (line % 16)) + 16 * line := by omega
  rw [heq, Nat.add_mul_div_left _ line (by decide : 0 < 16)]
  rw [Nat.div_eq_of_lt hlow, Nat.zero_add]

theorem mask2Slot16_mod16 {line w : Nat} (hw : w < 16) :
    mask2Slot16 line w % 16 = w ^^^ (line % 16) := by
  unfold mask2Slot16
  rw [Nat.mul_add_mod_self_right line 16 (w ^^^ (line % 16))]
  exact Nat.mod_eq_of_lt (mask2Slot16_low_lt (line := line) hw)

theorem eq_of_div16_mod16 {x y : Nat}
    (hd : x / 16 = y / 16) (hm : x % 16 = y % 16) : x = y := by
  have hx := Nat.div_add_mod x 16
  have hy := Nat.div_add_mod y 16
  omega

theorem xor_cancel_right {a b c : Nat} (h : b ^^^ a = c ^^^ a) : b = c := by
  have h2 := congrArg (fun x => x ^^^ a) h
  rw [Nat.xor_assoc, Nat.xor_assoc, Nat.xor_self, Nat.xor_zero] at h2
  simpa using h2

theorem mask2Slot16_injective {l1 w1 l2 w2 : Nat}
    (hw1 : w1 < 16) (hw2 : w2 < 16)
    (h : mask2Slot16 l1 w1 = mask2Slot16 l2 w2) : l1 = l2 ∧ w1 = w2 := by
  have hd : l1 = l2 := by
    have := congrArg (fun x => x / 16) h
    simpa [mask2Slot16_div16 hw1, mask2Slot16_div16 hw2] using this
  subst hd
  have hm : w1 ^^^ (l1 % 16) = w2 ^^^ (l1 % 16) := by
    have := congrArg (fun x => x % 16) h
    simpa [mask2Slot16_mod16 hw1, mask2Slot16_mod16 hw2] using this
  exact ⟨rfl, xor_cancel_right hm⟩

theorem mask2Slot16_lt_256 {line w : Nat} (hl : line < 16) (hw : w < 16) :
    mask2Slot16 line w < 256 := by
  unfold mask2Slot16
  have hlow := mask2Slot16_low_lt (line := line) hw
  omega

theorem mask2Slot16_lt_512 {line w : Nat} (hl : line < 32) (hw : w < 16) :
    mask2Slot16 line w < 512 := by
  unfold mask2Slot16
  have hlow := mask2Slot16_low_lt (line := line) hw
  omega

theorem xor_mod16_add {l b : Nat} (hl : l < 8)
    (hb : b = 8 ∨ b = 16 ∨ b = 24) :
    (l % 16) ^^^ (b % 16) = (l + b) % 16 := by
  have hcases : l = 0 ∨ l = 1 ∨ l = 2 ∨ l = 3 ∨ l = 4 ∨ l = 5 ∨ l = 6 ∨ l = 7 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    rcases hb with rfl | rfl | rfl <;> decide

theorem mask2Slot16_xor_bias {l w b bias : Nat} (hl : l < 8) (hw : w < 16)
    (hb : b = 8 ∨ b = 16 ∨ b = 24) (hbias : bias = b * 16 + b % 16) :
    mask2Slot16 l w ^^^ bias = mask2Slot16 (l + b) w := by
  have hdb : bias / 16 = b := by
    rw [hbias]
    have hbmod : b % 16 < 16 := Nat.mod_lt b (by decide : 0 < 16)
    have heq : b * 16 + b % 16 = (b % 16) + 16 * b := by omega
    rw [heq, Nat.add_mul_div_left _ b (by decide : 0 < 16)]
    rw [Nat.div_eq_of_lt hbmod, Nat.zero_add]
  have hmb : bias % 16 = b % 16 := by
    rw [hbias]
    rw [Nat.mul_add_mod_self_right b 16 (b % 16)]
    exact Nat.mod_eq_of_lt (Nat.mod_lt b (by decide : 0 < 16))
  have hxor := xor_of_lt8_eq_add hl hb
  have hmodxor := xor_mod16_add hl hb
  apply eq_of_div16_mod16
  · have h4 : (2 : Nat) ^ 4 = 16 := by decide
    have hdiv := Nat.xor_div_two_pow (a := mask2Slot16 l w) (b := bias) (n := 4)
    rw [h4] at hdiv
    rw [hdiv, mask2Slot16_div16 hw, hdb, hxor]
    exact (mask2Slot16_div16 hw).symm
  · have h4 : (2 : Nat) ^ 4 = 16 := by decide
    have hmod := Nat.xor_mod_two_pow (a := mask2Slot16 l w) (b := bias) (n := 4)
    rw [h4] at hmod
    rw [hmod, mask2Slot16_mod16 hw, hmb]
    have hcomm : (w ^^^ (l % 16)) ^^^ (b % 16) = w ^^^ ((l % 16) ^^^ (b % 16)) := by
      rw [Nat.xor_assoc]
    rw [hcomm, hmodxor]
    exact (mask2Slot16_mod16 hw).symm

theorem mask2Slot16_xor_bias8 {l w : Nat} (hl : l < 8) (hw : w < 16) :
    mask2Slot16 l w ^^^ mask2K16Bias8 = mask2Slot16 (l + 8) w := by
  simpa [mask2K16Bias8] using
    mask2Slot16_xor_bias (l := l) (w := w) (b := 8) (bias := mask2K16Bias8)
      hl hw (by simp) (by decide)

theorem mask2Slot16_xor_bias16 {l w : Nat} (hl : l < 8) (hw : w < 16) :
    mask2Slot16 l w ^^^ mask2K16Bias16 = mask2Slot16 (l + 16) w := by
  simpa [mask2K16Bias16] using
    mask2Slot16_xor_bias (l := l) (w := w) (b := 16) (bias := mask2K16Bias16)
      hl hw (by simp) (by decide)

theorem mask2Slot16_xor_bias24 {l w : Nat} (hl : l < 8) (hw : w < 16) :
    mask2Slot16 l w ^^^ mask2K16Bias24 = mask2Slot16 (l + 24) w := by
  simpa [mask2K16Bias24] using
    mask2Slot16_xor_bias (l := l) (w := w) (b := 24) (bias := mask2K16Bias24)
      hl hw (by simp) (by decide)

/-- 三件套反例锚点：不满足 `line < 16` 时，K32 小块下界 512 已被越过。 -/
theorem proofTriple_WgslMask2Slots_negative : ¬ mask2Slot 16 0 < 512 := by decide

end TritFormal.WGSL

-- @proof-triple positive: mask2Slot_injective
-- @proof-triple negative: proofTriple_WgslMask2Slots_negative
-- @proof-triple hardened: mask2Slot16_xor_bias24
