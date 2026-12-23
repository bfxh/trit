/-
trit-formal / RailDotRefines.lean

**`trit-ops::pack::Rail::dot` / `Rail::dot_scalar` 的隔离 refinement**：
证明合法的双导轨（字数一致、不重叠、尾位干净）上，按字
`AND + popcount` 的点积模型与逐 trit 标量点积模型相等。
-/
import TritFormal.Spec.RailDotSpec
import TritFormal.RailBitsRefines
import Init.Omega

namespace TritFormal
namespace RailDotRefines

open TriPlane
open RailSpec
open RailBitsSpec
open RailDotSpec

/-- `tailMask` 的逐位读出：`len = 0` 时全字为 1；其余情况只覆盖 `len % 64`
以上的尾位。 -/
theorem allOnes_getLsbD_of_lt (j : Nat) (hj : j < 64) :
    (WordBits.allOnes).getLsbD j = true := by
  change (BitVec.allOnes 64).getLsbD j = true
  rw [BitVec.getLsbD_allOnes]
  simp [hj]

theorem tailMask_getLsbD (len j : Nat) (hj : j < 64) :
    (RailSpec.tailMask len).getLsbD j =
      decide (len = 0 ∨ (len % 64 ≠ 0 ∧ len % 64 ≤ j)) := by
  unfold RailSpec.tailMask
  by_cases h0 : len = 0
  · simp [h0, allOnes_getLsbD_of_lt j hj]
  · simp only [h0, ↓reduceIte]
    by_cases hr : len % 64 = 0
    · simp [hr]
    · simp only [hr, ↓reduceIte]
      rw [BitVec.getLsbD_shiftLeft]
      rw [allOnes_getLsbD_of_lt (j - len % 64) (by omega)]
      by_cases hlt : j < len % 64
      · have hle : ¬ (len % 64 ≤ j) := by omega
        simp [hj, hlt, hle, hr]
      · have hle : len % 64 ≤ j := by omega
        simp [hj, hlt, hle, hr]

/-- `countP` 转成整数逐项指示函数之和。 -/
theorem countP_cast_eq_sum (p : Nat → Bool) (l : List Nat) :
    ((l.countP p : Nat) : Int) =
      (l.map fun j => if p j then (1 : Int) else 0).sum := by
  induction l with
  | nil => simp
  | cons a t ih =>
      rw [List.countP_cons, List.map_cons, List.sum_cons]
      by_cases h : p a = true
      · simp [h, ih]
        omega
      · simp [h, ih]

/-- `countOnes` 转成 64 位指示函数之和。 -/
theorem countOnes_eq_sum (w : Word64) :
    (WordBits.countOnes w : Int) =
      ((List.range 64).map fun j => if w.getLsbD j then (1 : Int) else 0).sum := by
  unfold WordBits.countOnes
  exact countP_cast_eq_sum (fun j => w.getLsbD j) (List.range 64)

/-- 单 bit 的正负贡献差等于两个标量 trit 的乘积。 -/
theorem bitScore_eq (ap an bp bn : Bool)
    (ha : ¬ (ap = true ∧ an = true))
    (hb : ¬ (bp = true ∧ bn = true)) :
    (if ((ap && bp) || (an && bn)) then (1 : Int) else 0) -
        (if ((ap && bn) || (an && bp)) then (1 : Int) else 0) =
      valAt ap an * valAt bp bn := by
  cases ap <;> cases an <;> cases bp <;> cases bn <;> simp_all [valAt]

theorem positiveWord_getLsbD (ap an bp bn : Word64) (j : Nat) :
    (positiveWord ap an bp bn).getLsbD j =
      ((ap.getLsbD j && bp.getLsbD j) || (an.getLsbD j && bn.getLsbD j)) := by
  simp [positiveWord, BitVec.getLsbD_or, BitVec.getLsbD_and]

theorem negativeWord_getLsbD (ap an bp bn : Word64) (j : Nat) :
    (negativeWord ap an bp bn).getLsbD j =
      ((ap.getLsbD j && bn.getLsbD j) || (an.getLsbD j && bp.getLsbD j)) := by
  simp [negativeWord, BitVec.getLsbD_or, BitVec.getLsbD_and]

/-- 逐项指示函数之差的求和等于逐项差之和。 -/
theorem sum_indicator_sub_eq_sum (l : List Nat) (p q : Nat → Bool) (r : Nat → Int)
    (h : ∀ j ∈ l,
      (if p j then (1 : Int) else 0) - (if q j then (1 : Int) else 0) = r j) :
    (l.map fun j => if p j then (1 : Int) else 0).sum -
        (l.map fun j => if q j then (1 : Int) else 0).sum =
      (l.map r).sum := by
  induction l with
  | nil => simp
  | cons a t ih =>
      rw [List.map_cons, List.map_cons, List.map_cons,
        List.sum_cons, List.sum_cons, List.sum_cons]
      have ha := h a (by simp)
      have ht : ∀ j ∈ t,
          (if p j then (1 : Int) else 0) - (if q j then (1 : Int) else 0) = r j := by
        intro j hj
        exact h j (by simp [hj])
      have iht := ih ht
      omega

/-- 单字点积贡献等于该字 64 个 bit 上标量 trit 乘积之和。 -/
theorem wordScore_eq_sumBits (ap an bp bn : Word64)
    (ha : ∀ j, j < 64 → ¬ (ap.getLsbD j = true ∧ an.getLsbD j = true))
    (hb : ∀ j, j < 64 → ¬ (bp.getLsbD j = true ∧ bn.getLsbD j = true)) :
    wordScore ap an bp bn =
      ((List.range 64).map fun j =>
        valAt (ap.getLsbD j) (an.getLsbD j) *
          valAt (bp.getLsbD j) (bn.getLsbD j)).sum := by
  unfold wordScore
  rw [countOnes_eq_sum (positiveWord ap an bp bn),
    countOnes_eq_sum (negativeWord ap an bp bn)]
  let p : Nat → Bool := fun j => (positiveWord ap an bp bn).getLsbD j
  let q : Nat → Bool := fun j => (negativeWord ap an bp bn).getLsbD j
  let r : Nat → Int := fun j =>
    valAt (ap.getLsbD j) (an.getLsbD j) * valAt (bp.getLsbD j) (bn.getLsbD j)
  change ((List.range 64).map (fun j => if p j then (1 : Int) else 0)).sum -
      ((List.range 64).map (fun j => if q j then (1 : Int) else 0)).sum =
    ((List.range 64).map r).sum
  apply sum_indicator_sub_eq_sum
  intro j hj
  have hjlt : j < 64 := List.mem_range.mp hj
  simp only [p, q, r, positiveWord_getLsbD, negativeWord_getLsbD]
  exact bitScore_eq _ _ _ _ (ha j hjlt) (hb j hjlt)

/-- 正长度时 `allocWords len = (len - 1) / 64 + 1`，即 `ceil(len / 64)`。 -/
theorem allocWords_eq_succ_div (len : Nat) (hpos : 0 < len) :
    RailSpec.allocWords len = (len - 1) / 64 + 1 := by
  unfold RailSpec.allocWords RailSpec.wordCount
  have hq : 1 ≤ (len + 63) / 64 := by
    rw [Nat.le_div_iff_mul_le (by decide : 0 < 64)]
    omega
  rw [Nat.max_eq_right hq]
  have h1 : len + 63 = (len - 1) + 64 * 1 := by omega
  rw [h1]
  have hdiv := Nat.add_mul_div_left (len - 1) 1 (y := 64) (by decide : 0 < 64)
  simp

/-- 最后一个字的下界：`(allocWords len - 1) * 64 ≤ len`。 -/
theorem last_mul_64_le (len : Nat) :
    (RailSpec.allocWords len - 1) * 64 ≤ len := by
  by_cases hpos : len = 0
  · subst len
    decide
  · have hlt : 0 < len := Nat.pos_of_ne_zero hpos
    rw [allocWords_eq_succ_div len hlt]
    have hdm := Nat.div_add_mod (len - 1) 64
    have hcomm : 64 * ((len - 1) / 64) = ((len - 1) / 64) * 64 := Nat.mul_comm _ _
    omega

theorem last_eq_div_of_rem_ne_zero (len : Nat) (hpos : 0 < len)
    (hrem : len % 64 ≠ 0) :
    RailSpec.allocWords len - 1 = len / 64 := by
  rw [allocWords_eq_succ_div len hpos]
  simp only [Nat.add_sub_cancel]
  have hdm := Nat.div_add_mod len 64
  have hmod := Nat.mod_lt len (by decide : 0 < 64)
  apply Nat.div_eq_of_lt_le
  · omega
  · omega

theorem last_eq_pred_div_of_rem_zero (len : Nat) (hpos : 0 < len)
    (hrem : len % 64 = 0) :
    RailSpec.allocWords len - 1 = len / 64 - 1 := by
  rw [allocWords_eq_succ_div len hpos]
  simp only [Nat.add_sub_cancel]
  have hdm := Nat.div_add_mod len 64
  have hq : 1 ≤ len / 64 := by omega
  have hstep : len / 64 - 1 + 1 = len / 64 := Nat.sub_add_cancel hq
  apply Nat.div_eq_of_lt_le
  · rw [Nat.mul_comm]
    have : 64 * (len / 64 - 1) = 64 * (len / 64) - 64 := by
      rw [Nat.mul_sub_left_distrib]
    omega
  · rw [hstep]
    omega

theorem tail_condition_of_last_ge (len j : Nat) (hj : j < 64)
    (hge : len ≤ (RailSpec.allocWords len - 1) * 64 + j) :
    len = 0 ∨ (len % 64 ≠ 0 ∧ len % 64 ≤ j) := by
  by_cases h0 : len = 0
  · exact Or.inl h0
  · right
    have hpos : 0 < len := Nat.pos_of_ne_zero h0
    have hdm := Nat.div_add_mod len 64
    have hmod := Nat.mod_lt len (by decide : 0 < 64)
    by_cases hrem : len % 64 = 0
    · exfalso
      have hlast := last_eq_pred_div_of_rem_zero len hpos hrem
      rw [hlast] at hge
      have hq : 1 ≤ len / 64 := by omega
      have hlt : (len / 64 - 1) * 64 + j < len := by
        have hmul : (len / 64 - 1) * 64 = (len / 64) * 64 - 64 := by
          rw [Nat.sub_mul]
        rw [hmul]
        omega
      omega
    · constructor
      · exact hrem
      · have hlast := last_eq_div_of_rem_ne_zero len hpos hrem
        rw [hlast] at hge
        have hmul : len / 64 * 64 = 64 * (len / 64) := Nat.mul_comm _ _
        omega

/-- `readAt` 在整字块坐标 `w * 64 + j` 上就是逐位读取第 `w` 个字的第 `j` 位。 -/
theorem readAt_mul_add (pos neg : List Word64) (w j : Nat) (hj : j < 64) :
    readAt pos neg (w * 64 + j) =
      valAt ((RailSpec.wordAt pos w).getLsbD j)
        ((RailSpec.wordAt neg w).getLsbD j) := by
  unfold readAt
  have hdiv : (w * 64 + j) / 64 = w := by
    rw [Nat.mul_comm w 64, Nat.mul_add_div (by decide : 0 < 64) w j,
      Nat.div_eq_of_lt hj]
    simp
  have hmod : (w * 64 + j) % 64 = j := by
    rw [Nat.mul_comm w 64, Nat.mul_add_mod, Nat.mod_eq_of_lt hj]
  rw [hdiv, hmod]

/-- 不重叠导轨在同一字同一位上不可能同时为 1。 -/
theorem bit_noOverlap {pos neg : List Word64}
    (hno : noOverlap pos neg) {w : Nat} (hw : w < pos.length) (j : Nat) :
    ¬ ((RailSpec.wordAt pos w).getLsbD j = true ∧
        (RailSpec.wordAt neg w).getLsbD j = true) := by
  intro h
  have hbit := congrArg (fun x : Word64 => x.getLsbD j) (hno w hw)
  rw [BitVec.getLsbD_and, BitVec.getLsbD_zero, h.1, h.2] at hbit
  simp at hbit

/-- 合法双导轨在 `len` 之后的位必须为零（`len = 0` 时整字也为零）。 -/
theorem tail_bits_false {pos neg : List Word64} {len : Nat}
    (hv : RailFromPlanesRefines pos neg len)
    {w j : Nat} (hw : w < pos.length) (hj : j < 64)
    (hge : len ≤ w * 64 + j) :
    (RailSpec.wordAt pos w).getLsbD j = false ∧
      (RailSpec.wordAt neg w).getLsbD j = false := by
  have hposlen := hv.words_alloc
  have hlast : w = pos.length - 1 := by
    by_cases hne : w = pos.length - 1
    · exact hne
    · exfalso
      have hwlt : w < pos.length - 1 := by omega
      have hbound : (pos.length - 1) * 64 ≤ len := by
        rw [hposlen]
        exact last_mul_64_le len
      have hle : (w + 1) * 64 ≤ (pos.length - 1) * 64 := by
        apply Nat.mul_le_mul_right
        omega
      have hstep : w * 64 + j < (w + 1) * 64 := by omega
      omega
  rw [hlast] at hge
  have hgeAlloc : len ≤ (RailSpec.allocWords len - 1) * 64 + j := by
    rw [← hposlen]
    exact hge
  have hcond := tail_condition_of_last_ge len j hj hgeAlloc
  have htail : (RailSpec.tailMask len).getLsbD j = true := by
    rw [tailMask_getLsbD len j hj]
    simp [hcond]
  have hbit := congrArg (fun x : Word64 => x.getLsbD j) hv.tail_clean
  rw [BitVec.getLsbD_and, BitVec.getLsbD_or, htail, BitVec.getLsbD_zero] at hbit
  simp only [Bool.and_true] at hbit
  have hboth := Bool.or_eq_false_iff.mp hbit
  constructor
  · rw [hlast]
    exact hboth.1
  · rw [hlast]
    exact hboth.2


/-- 合法导轨上第 `w` 个字的点积贡献等于该字 64 个 bit 上标量乘积之和。 -/
theorem wordScore_valid {posA negA posB negB : List Word64} {len : Nat}
    (hA : RailFromPlanesRefines posA negA len)
    (hB : RailFromPlanesRefines posB negB len)
    {w : Nat} (hw : w < RailSpec.allocWords len) :
    wordScore (RailSpec.wordAt posA w) (RailSpec.wordAt negA w)
        (RailSpec.wordAt posB w) (RailSpec.wordAt negB w) =
      ((List.range 64).map fun j =>
        readAt posA negA (w * 64 + j) * readAt posB negB (w * 64 + j)).sum := by
  have hwA : w < posA.length := by
    rw [hA.words_alloc]
    exact hw
  have hwB : w < posB.length := by
    rw [hB.words_alloc]
    exact hw
  rw [wordScore_eq_sumBits _ _ _ _
    (fun j _hj => bit_noOverlap hA.non_overlap hwA j)
    (fun j _hj => bit_noOverlap hB.non_overlap hwB j)]
  apply congrArg List.sum
  apply List.map_congr_left
  intro j hjmem
  have hj : j < 64 := List.mem_range.mp hjmem
  rw [readAt_mul_add posA negA w j hj, readAt_mul_add posB negB w j hj]

theorem sum_flatMap (g : Nat → List Int) (l : List Nat) :
    (l.flatMap g).sum = (l.map fun w => (g w).sum).sum := by
  induction l with
  | nil => simp
  | cons a t ih =>
      rw [List.flatMap_cons, List.sum_append, List.map_cons, List.sum_cons, ih]

/-- 把 `range (n * 64)` 上的求和拆成 `n` 个字、每字 64 个 bit 的求和。 -/
theorem sum_range_mul_64 (n : Nat) (f : Nat → Int) :
    ((List.range (n * 64)).map f).sum =
      ((List.range n).map fun w =>
        ((List.range 64).map fun j => f (w * 64 + j)).sum).sum := by
  have hmap : (List.range (n * 64)).map f =
      (List.range n).flatMap fun w =>
        (List.range 64).map fun j => f (w * 64 + j) := by
    rw [TriPlane.WordBits.range_mul_64 n, List.map_flatMap]
    simp only [List.map_map]
    rfl
  rw [hmap, sum_flatMap]

theorem sum_map_eq_zero_of_all_zero (l : List Nat) (f : Nat → Int)
    (h : ∀ x ∈ l, f x = 0) :
    (l.map f).sum = 0 := by
  induction l with
  | nil => simp
  | cons a t ih =>
      rw [List.map_cons, List.sum_cons, h a (by simp),
        ih (fun x hx => h x (by simp [hx]))]
      simp

/-- 尾部恒为零时，`range n` 的求和可截断到 `range len`。 -/
theorem sum_range_eq_of_zero_beyond (n len : Nat) (f : Nat → Int)
    (hlen : len ≤ n) (hzero : ∀ i, len ≤ i → i < n → f i = 0) :
    ((List.range n).map f).sum = ((List.range len).map f).sum := by
  have hn : n = len + (n - len) := (Nat.add_sub_of_le hlen).symm
  rw [hn]
  rw [List.range_add, List.map_append, List.sum_append]
  have htail : ((List.map (fun x => len + x) (List.range (n - len))).map f).sum = 0 := by
    have hmap : (List.map (fun x => len + x) (List.range (n - len))).map f =
        (List.range (n - len)).map (fun x => f (len + x)) := by
      rw [List.map_map]
      rfl
    rw [hmap]
    apply sum_map_eq_zero_of_all_zero
    intro x hx
    have hxlt : x < n - len := List.mem_range.mp hx
    exact hzero (len + x) (Nat.le_add_right len x) (by omega)
  rw [htail]
  simp


/-- **主定理**：两个合法 `Rail` 的字级 `AND + popcount` 点积等于逐 trit 标量
点积。 -/
theorem railDot_refines (posA negA posB negB : List Word64) (len : Nat)
    (hA : RailFromPlanesRefines posA negA len)
    (hB : RailFromPlanesRefines posB negB len) :
    RailDotRefines posA negA posB negB len where
  dot_eq := by
    unfold dotWords dotScalar
    have hlenA_pos : posA.length = RailSpec.allocWords len := hA.words_alloc
    have hlenA_neg : negA.length = RailSpec.allocWords len := by
      rw [← hA.words_len]
      exact hlenA_pos
    have hlenB_pos : posB.length = RailSpec.allocWords len := hB.words_alloc
    have hlenB_neg : negB.length = RailSpec.allocWords len := by
      rw [← hB.words_len]
      exact hlenB_pos
    have hmin : min (min posA.length negA.length) (min posB.length negB.length) =
        RailSpec.allocWords len := by
      rw [hlenA_pos, hlenA_neg, hlenB_pos, hlenB_neg]
      simp
    rw [hmin]
    let f : Nat → Int := fun i => readAt posA negA i * readAt posB negB i
    have hstep : ((List.range (RailSpec.allocWords len)).map fun w =>
          wordScore (RailSpec.wordAt posA w) (RailSpec.wordAt negA w)
            (RailSpec.wordAt posB w) (RailSpec.wordAt negB w)).sum =
        ((List.range (RailSpec.allocWords len)).map fun w =>
          ((List.range 64).map fun j => f (w * 64 + j)).sum).sum := by
      apply congrArg List.sum
      apply List.map_congr_left
      intro w hwmem
      have hw : w < RailSpec.allocWords len := List.mem_range.mp hwmem
      exact wordScore_valid hA hB hw
    rw [hstep, ← sum_range_mul_64 (RailSpec.allocWords len) f]
    apply sum_range_eq_of_zero_beyond (RailSpec.allocWords len * 64) len f
      (RailBitsRefines.len_le_allocWords_mul_64 len)
    intro i hge hlt
    have hi_words : i / 64 < RailSpec.allocWords len := by
      rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 64)]
      exact hlt
    have hwA : i / 64 < posA.length := by
      rw [hA.words_alloc]
      exact hi_words
    have hj : i % 64 < 64 := Nat.mod_lt i (by decide : 0 < 64)
    have hieq : (i / 64) * 64 + i % 64 = i := by
      rw [Nat.mul_comm]
      exact Nat.div_add_mod i 64
    have hge' : len ≤ (i / 64) * 64 + i % 64 := by
      simpa [hieq] using hge
    have hbits := tail_bits_false hA hwA hj hge'
    have hread : readAt posA negA i = 0 := by
      rw [← hieq, readAt_mul_add posA negA (i / 64) (i % 64) hj]
      simp [hbits.1, hbits.2, valAt]
    simp [f, hread]

/-- 正例锚点：`(1, 0)` 与 `(1, 0)` 的单字点积为 `+1`。 -/
theorem railDot_positive_example :
    dotWords [1#64] [0#64] [1#64] [0#64] = 1 := by
  decide

/-- 反例锚点：正负导轨同相与异相给出相反的点积符号。 -/
theorem railDot_pos_ne_neg :
    dotWords [1#64] [0#64] [1#64] [0#64] ≠
      dotWords [1#64] [0#64] [0#64] [1#64] := by
  decide

end RailDotRefines
end TritFormal

-- @proof-triple positive: railDot_positive_example
-- @proof-triple negative: railDot_pos_ne_neg
-- @proof-triple hardened: railDot_refines