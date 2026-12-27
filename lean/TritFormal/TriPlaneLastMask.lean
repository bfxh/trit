/-
trit-formal / TriPlaneLastMask.lean

**`last_mask` / `mask_of` 的位运算模型**：对应
`crates/trit-core/src/bulk.rs::last_mask` 与 `mask_of`。

- `lastMask len`：`len % 64 = 0` 时是全 1；否则是 `(1 << (len % 64)) - 1`。
  这正是 Rust `match len % 64 { 0 => u64::MAX, r => (1u64 << r) - 1 }`；
- `maskWidth len`：最后一个字保留的位数，整 64 位时为 64，否则为 `len % 64`；
- `lastMask_getLsbD`：第 `j` 位为真当且仅当 `j < maskWidth len`；
- `lastMask_add_64`：`last_mask` 只依赖 `len % 64`，长度加一个字不改变掩码；
- `lastMask_and_getLsbD`：`x &&& last_mask len` 保留低位、清零尾部，
  对应 `try_from_binary` 的 `*last &= last_mask(len)`；
- `maskOf word len last`：只在最后一个字用 `last`，其余字全 1；
- `maskOf_getLsbD`：`mask_of` 的逐位效果正好是全局有效位
  `active len (word * 64 + j)`，与 `Packed.ones_padded` 的抽象一致。

边界：`Word64 = BitVec 64` 是 `u64` 的替身；不建模 `Vec` 容量 / 扩容、
`&mut self` 的原地写回时序，也不重复 `TriPlaneBinary` 已证的
`truncate` / 字数不足错误分支。
-/

import TritFormal.TriPlane
import TritFormal.TriPlaneBinary
import TritFormal.TriPlaneWord
import Init.Omega

namespace TriPlane

/-- Rust `last_mask(len)`：整字时全 1，否则低 `len % 64` 位为 1。 -/
def lastMask (len : Nat) : Word64 :=
  if len % 64 = 0 then WordBits.allOnes else (BitVec.twoPow 64 (len % 64)) - 1

/-- 最后一个字保留的位数：整 64 位取 64，否则取 `len % 64`。 -/
def maskWidth (len : Nat) : Nat :=
  if len % 64 = 0 then 64 else len % 64

/-- Rust `mask_of(word, len, last)`：最后一个字用 `last`，其余字全 1。 -/
def maskOf (word len : Nat) (last : Word64) : Word64 :=
  if word + 1 = wordCount len then last else WordBits.allOnes

/-- `len % 64 = 0` 时 `last_mask` 是全 1 字。 -/
theorem lastMask_of_mod_zero {len : Nat} (hr : len % 64 = 0) :
    lastMask len = WordBits.allOnes := by
  simp [lastMask, hr]

/-- `len % 64 ≠ 0` 时 `last_mask` 是 `(1 << r) - 1`。 -/
theorem lastMask_of_mod_ne_zero {len : Nat} (hr : len % 64 ≠ 0) :
    lastMask len = (BitVec.twoPow 64 (len % 64)) - 1 := by
  simp [lastMask, hr]

/-- `last_mask` 只依赖 `len % 64`：长度加 64 不改变掩码。 -/
theorem lastMask_add_64 (len : Nat) : lastMask (len + 64) = lastMask len := by
  simp [lastMask, Nat.add_mod_right]

/-- `(1 << r) - 1` 的 `Nat` 值就是 `2^r - 1`（`r < 64` 时无模回绕）。 -/
theorem lastMask_shift_toNat {r : Nat} (hr : r < 64) :
    ((BitVec.twoPow 64 r) - 1).toNat = 2 ^ r - 1 := by
  rw [BitVec.toNat_sub]
  change (2 ^ 64 - (1#64).toNat + (BitVec.twoPow 64 r).toNat) % 2 ^ 64 = 2 ^ r - 1
  rw [BitVec.toNat_one (by decide), BitVec.toNat_twoPow]
  have hpow : 2 ^ r < 2 ^ 64 := Nat.pow_lt_pow_right (by decide) hr
  have hmod : 2 ^ r % 2 ^ 64 = 2 ^ r := Nat.mod_eq_of_lt hpow
  rw [hmod]
  have hk : 2 ^ r - 1 + 1 = 2 ^ r := Nat.sub_add_cancel (Nat.one_le_two_pow)
  have hklt : 2 ^ r - 1 < 2 ^ 64 := by omega
  calc
    (2 ^ 64 - 1 + 2 ^ r) % 2 ^ 64 = (2 ^ 64 - 1 + (2 ^ r - 1 + 1)) % 2 ^ 64 := by rw [hk]
    _ = (2 ^ 64 + (2 ^ r - 1)) % 2 ^ 64 := by omega
    _ = 2 ^ r - 1 := by
      rw [Nat.add_comm (2 ^ 64) (2 ^ r - 1), Nat.add_mod_right]
      exact Nat.mod_eq_of_lt hklt

/-- `last_mask` 的逐位读出：低 `maskWidth len` 位为真，其余为假。 -/
theorem lastMask_getLsbD (len j : Nat) (hj : j < 64) :
    (lastMask len).getLsbD j = decide (j < maskWidth len) := by
  by_cases hr : len % 64 = 0
  · rw [lastMask_of_mod_zero hr]
    change (BitVec.allOnes 64).getLsbD j = decide (j < maskWidth len)
    rw [BitVec.getLsbD_allOnes]
    simp [maskWidth, hr, hj]
  · rw [lastMask_of_mod_ne_zero hr]
    have hlt : len % 64 < 64 := Nat.mod_lt _ (by decide)
    rw [← BitVec.testBit_toNat, lastMask_shift_toNat hlt, Nat.testBit_two_pow_sub_one]
    simp [maskWidth, hr]

/-- 掩码范围内的位读出为真。 -/
theorem lastMask_getLsbD_of_lt {len j : Nat} (hj : j < 64) (h : j < maskWidth len) :
    (lastMask len).getLsbD j = true := by
  rw [lastMask_getLsbD len j hj]
  simp [h]

/-- 掩码范围外的位读出为假：尾部位被清零。 -/
theorem lastMask_getLsbD_of_le {len j : Nat} (hj : j < 64) (h : maskWidth len ≤ j) :
    (lastMask len).getLsbD j = false := by
  rw [lastMask_getLsbD len j hj]
  simp [Nat.not_lt_of_ge h]

/-- `x &&& last_mask len` 保留低位、清零尾部，逐位写出。 -/
theorem lastMask_and_getLsbD (x : Word64) (len j : Nat) (hj : j < 64) :
    (x &&& lastMask len).getLsbD j = (x.getLsbD j && decide (j < maskWidth len)) := by
  rw [BitVec.getLsbD_and, lastMask_getLsbD len j hj]

/-- `mask_of` 的逐位效果就是全局有效位 `active`。 -/
theorem maskOf_getLsbD (len word j : Nat) (hword : word < wordCount len) (hj : j < 64) :
    (maskOf word len (lastMask len)).getLsbD j = active len (word * 64 + j) := by
  by_cases hlast : word + 1 = wordCount len
  · have hwidth : word * 64 + maskWidth len = len := by
      have hdiv := Nat.div_add_mod len 64
      unfold wordCount at hlast
      unfold maskWidth
      split <;> omega
    simp only [maskOf, hlast, ite_true, lastMask_getLsbD len j hj]
    have hiff : j < maskWidth len ↔ word * 64 + j < len := by
      calc
        j < maskWidth len ↔ word * 64 + j < word * 64 + maskWidth len :=
          (Nat.add_lt_add_iff_left (k := word * 64) (n := j) (m := maskWidth len)).symm
        _ ↔ word * 64 + j < len := by rw [hwidth]
    simp [active, hiff]
  · have hlt : word + 1 < wordCount len := by omega
    have hbound : (word + 1) * 64 < len := by
      have hdiv := Nat.div_add_mod len 64
      unfold wordCount at hlt
      omega
    have hin : word * 64 + j < len := by omega
    simp only [maskOf, hlast, ite_false]
    change (BitVec.allOnes 64).getLsbD j = active len (word * 64 + j)
    rw [BitVec.getLsbD_allOnes]
    simp [active, hj, hin]

end TriPlane

-- @proof-triple positive: lastMask_getLsbD_of_lt
-- @proof-triple negative: lastMask_of_mod_ne_zero
-- @proof-triple hardened: lastMask_of_mod_zero
