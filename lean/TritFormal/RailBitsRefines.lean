/-
trit-formal / RailBitsRefines.lean

**`trit-ops::pack::Rail::from_trits` / `Rail::to_trits` 的隔离 refinement**：
把 `pack_row` 的打包结果收束为 `allocWords` 个字的双导轨列表，并证明
`to_trits` 的逐位读取模型在合法 trit 输入上与 `from_trits` 互逆。
-/
import TritFormal.Spec.RailBitsSpec
import TritFormal.PackRowRefines
import Init.Omega

namespace TritFormal
namespace RailBitsRefines

open TriPlane
open RailSpec
open RailBitsSpec

/-- `len ≤ allocWords len * 64`：`allocWords` 至少覆盖所有有效位。 -/
theorem len_le_allocWords_mul_64 (len : Nat) : len ≤ allocWords len * 64 := by
  unfold RailSpec.allocWords RailSpec.wordCount
  have hdiv := Nat.div_add_mod (len + 63) 64
  have hmod := Nat.mod_lt (len + 63) (by decide : 0 < 64)
  have hmain : len ≤ 64 * ((len + 63) / 64) := by omega
  have hcomm : 64 * ((len + 63) / 64) = ((len + 63) / 64) * 64 := Nat.mul_comm _ _
  rw [hcomm] at hmain
  by_cases hq : 1 ≤ (len + 63) / 64
  · simp [hq]
    exact hmain
  · have hq0 : (len + 63) / 64 = 0 := by omega
    simp [hq0]
    omega

/-- 从 `fromTritsPos` 取第 `w` 个字等于 `packRow` 正导轨的第 `w` 个字。 -/
theorem wordAt_fromTritsPos (trits : List Int) (w : Nat)
    (hw : w < allocWords trits.length) :
    RailSpec.wordAt (fromTritsPos trits) w = (PackRowSpec.packRow trits).1 w := by
  unfold RailSpec.wordAt fromTritsPos
  rw [List.getD_eq_getElem?_getD, List.getElem?_map, List.getElem?_range hw]
  rfl

/-- 从 `fromTritsNeg` 取第 `w` 个字等于 `packRow` 负导轨的第 `w` 个字。 -/
theorem wordAt_fromTritsNeg (trits : List Int) (w : Nat)
    (hw : w < allocWords trits.length) :
    RailSpec.wordAt (fromTritsNeg trits) w = (PackRowSpec.packRow trits).2 w := by
  unfold RailSpec.wordAt fromTritsNeg
  rw [List.getD_eq_getElem?_getD, List.getElem?_map, List.getElem?_range hw]
  rfl

theorem fromTrits_pos_len (trits : List Int) :
    (fromTritsPos trits).length = allocWords trits.length := by
  simp [fromTritsPos]

theorem fromTrits_neg_len (trits : List Int) :
    (fromTritsNeg trits).length = allocWords trits.length := by
  simp [fromTritsNeg]

/-- `i < trits.length` 时 `i / 64` 落在分配的字数内。 -/
theorem div64_lt_allocWords {trits : List Int} {i : Nat} (hi : i < trits.length) :
    i / 64 < allocWords trits.length := by
  rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 64)]
  exact Nat.lt_of_lt_of_le hi (len_le_allocWords_mul_64 trits.length)

/-- `from_trits` 的正导轨逐 trit 落位。 -/
theorem fromTrits_pos_bit (trits : List Int) :
    ∀ i, i < trits.length →
      (RailSpec.wordAt (fromTritsPos trits) (i / 64)).getLsbD (i % 64) =
        decide (trits.getD i 0 = 1) := by
  intro i hi
  rw [wordAt_fromTritsPos trits (i / 64) (div64_lt_allocWords hi)]
  exact (PackRowRefines.packRow_refines trits (RailSpec.allocWords trits.length)
    (len_le_allocWords_mul_64 trits.length)).pos_set i hi

/-- `from_trits` 的负导轨逐 trit 落位。 -/
theorem fromTrits_neg_bit (trits : List Int) :
    ∀ i, i < trits.length →
      (RailSpec.wordAt (fromTritsNeg trits) (i / 64)).getLsbD (i % 64) =
        decide (trits.getD i 0 = -1) := by
  intro i hi
  rw [wordAt_fromTritsNeg trits (i / 64) (div64_lt_allocWords hi)]
  exact (PackRowRefines.packRow_refines trits (RailSpec.allocWords trits.length)
    (len_le_allocWords_mul_64 trits.length)).neg_set i hi

/-- 合法 trit 的逐位读取：`valAt` 与两个导轨位一致。 -/
theorem valAt_bits (t : Int) (ht : validTrit t) :
    valAt (decide (t = 1)) (decide (t = -1)) = t := by
  rcases ht with rfl | rfl | rfl <;> simp [valAt]

/-- `from_trits` 后 `to_trits` 逐下标还原原 trit。 -/
theorem toTritsModel_fromTrits_getD (trits : List Int) (hvalid : validTrits trits) :
    ∀ i, i < trits.length →
      readAt (fromTritsPos trits) (fromTritsNeg trits) i = trits.getD i 0 := by
  intro i hi
  unfold readAt
  rw [fromTrits_pos_bit trits i hi, fromTrits_neg_bit trits i hi]
  have hmem : trits.getD i 0 ∈ trits := by
    rw [List.getD_eq_getElem?_getD]
    have hlt : trits[i]? = some trits[i] := List.getElem?_eq_getElem hi
    rw [hlt]
    simp
  exact valAt_bits (trits.getD i 0) (hvalid _ hmem)

/-- **主定理（编解码）**：`from_trits` 的字列表、字数、逐位落位与合法输入的
`to_trits` 往返均满足隔离契约。 -/
theorem railBits_refines (trits : List Int) :
    RailFromTritsRefines trits (fromTritsPos trits) (fromTritsNeg trits) where
  pos_eq := rfl
  neg_eq := rfl
  pos_len := fromTrits_pos_len trits
  neg_len := fromTrits_neg_len trits
  pos_bit := fromTrits_pos_bit trits
  neg_bit := fromTrits_neg_bit trits
  roundtrip := by
    intro hvalid
    unfold toTritsModel
    apply List.ext_getElem
    · simp
    · intro i h₁ h₂
      rw [List.getElem_map, List.getElem_range]
      rw [toTritsModel_fromTrits_getD trits hvalid i h₂]
      simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h₂]

/-- 正例锚点：`[+1, 0, -1]` 经 `from_trits` 后由 `to_trits` 原样还原。 -/
theorem railBits_roundtrip_example :
    toTritsModel (fromTritsPos [1, 0, -1]) (fromTritsNeg [1, 0, -1]) 3 =
      [1, 0, -1] := by
  apply (railBits_refines [1, 0, -1]).roundtrip
  intro t ht
  simp at ht
  rcases ht with rfl | rfl | rfl <;> simp [validTrit]

/-- 反例锚点：正负导轨对调后 `to_trits` 读出相反的 trit。 -/
theorem toTrits_pos_ne_neg :
    toTritsModel [1#64] [0#64] 1 ≠ toTritsModel [0#64] [1#64] 1 := by
  decide

end RailBitsRefines
end TritFormal

-- @proof-triple positive: railBits_roundtrip_example
-- @proof-triple negative: toTrits_pos_ne_neg
-- @proof-triple hardened: railBits_refines