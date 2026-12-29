/-
trit-formal / BlockCodesRefines.lean

**`trit-ops` 块码模块的隔离 refinement 证明**

覆盖 `crates/trit-ops/src/{gf3,golay,golay_syn,ecc_packed}.rs`：
- `Gf3Refines`：GF(3) 标量运算、`dot_mod3`、Hamming/ExtendedHamming 控制流契约；
- `Golay.Contract`：三元 `[11,6,5]` 编码零伴随式、单/双错查表纠错；
- `EccPacked.EccPackedRefines`：双位平面 GF(3) 加法/单点减法、Golay 分块译码与
  PackedHamming SECDED 分支的判定/消息平面一致性。
-/

import TritFormal.Spec.BlockCodesSpec

namespace TritFormal
namespace BlockCodesRefines

open BlockCodesSpec
open TritSpec

/-! ### GF(3) 标量与通用列表引理 -/

theorem gfDigit_fromDigit (d : Nat) : gfDigit (gfFromDigit d) = d % 3 := by
  unfold gfFromDigit gfDigit
  have h := Nat.mod_lt d (show 0 < 3 by decide)
  generalize hm : d % 3 = m at h ⊢
  have hcases : m = 0 ∨ m = 1 ∨ m = 2 := by omega
  rcases hcases with rfl | rfl | rfl <;> rfl

theorem gf3_fromDigit_digit (t : Tri) : gfFromDigit (gfDigit t) = t := by
  cases t <;> rfl

theorem gf3_add_digit (a b : Tri) :
    gfDigit (gfAdd a b) = (gfDigit a + gfDigit b) % 3 := by
  unfold gfAdd
  rw [gfDigit_fromDigit]

theorem gf3_sub_digit (a b : Tri) :
    gfDigit (gfSub a b) = (gfDigit a + 3 - gfDigit b) % 3 := by
  cases a <;> cases b <;> rfl

theorem gf3_mul_digit (a b : Tri) :
    gfDigit (gfMul a b) = gfDigit a * gfDigit b % 3 := by
  unfold gfMul
  rw [gfDigit_fromDigit]

theorem gf3_sub_add_cancel (a d : Tri) : gfSub (gfAdd a d) d = a := by
  cases a <;> cases d <;> decide

theorem gf3_add_comm (a b : Tri) : gfAdd a b = gfAdd b a := by
  cases a <;> cases b <;> rfl

theorem gf3_add_neg_cancel (a : Tri) : gfAdd a (gfNeg a) = .zero := by
  cases a <;> rfl

theorem mod3_sum_congr (a b : Nat) : (a % 3 + b) % 3 = (a + b) % 3 := by
  rw [Nat.mod_add_mod a 3 b]

theorem mod3_add_mod_both (a b : Nat) : (a % 3 + b % 3) % 3 = (a + b) % 3 := by
  rw [Nat.add_mod (a % 3) (b % 3) 3, Nat.mod_mod a 3, Nat.mod_mod b 3, ← Nat.add_mod]

theorem mod3_add_mod (a b : Nat) : (a + b % 3) % 3 = (a + b) % 3 := by
  rw [Nat.add_comm a (b % 3), mod3_sum_congr b a, Nat.add_comm]

theorem gfDigit_lt3 (t : Tri) : gfDigit t < 3 := by cases t <;> decide

theorem takeN_append_singleton_of_eq {α : Type} (xs : List α) (y : α) :
    takeN xs.length (xs ++ [y]) = xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
      show x :: takeN xs.length (xs ++ [y]) = x :: xs
      rw [ih]

theorem takeN_addErrorAt (w : List Tri) (pos : Nat) (d : Tri) (n : Nat)
    (hpos : pos < n) :
    takeN n (addErrorAt w pos d) = addErrorAt (takeN n w) pos d := by
  induction w generalizing pos n with
  | nil => cases n <;> rfl
  | cons x xs ih =>
      cases pos with
      | zero =>
          cases n with
          | zero => omega
          | succ k => rfl
      | succ p =>
          cases n with
          | zero => omega
          | succ k =>
              simp only [takeN, addErrorAt]
              rw [ih p k (by omega)]

theorem takeN_addErrorAt_ge (w : List Tri) (pos : Nat) (d : Tri) (n : Nat)
    (hn : n ≤ pos) :
    takeN n (addErrorAt w pos d) = takeN n w := by
  induction w generalizing pos n with
  | nil => rfl
  | cons x xs ih =>
      cases n with
      | zero => rfl
      | succ k =>
          cases pos with
          | zero => omega
          | succ p =>
              simp only [takeN, addErrorAt]
              rw [ih p k (by omega)]

theorem subAt_addErrorAt_cancel (w : List Tri) (pos : Nat) (d : Tri) :
    subAt (addErrorAt w pos d) pos d = w := by
  induction w generalizing pos with
  | nil => rfl
  | cons x xs ih =>
      cases pos with
      | zero =>
          simp only [addErrorAt, subAt]
          rw [gf3_sub_add_cancel x d]
      | succ p =>
          simp only [addErrorAt, subAt]
          rw [ih p]

theorem subAt_addErrorAt_other (w : List Tri) (i j : Nat) (e d : Tri)
    (hij : i ≠ j) :
    subAt (addErrorAt w j d) i e = addErrorAt (subAt w i e) j d := by
  induction w generalizing i j with
  | nil => rfl
  | cons x xs ih =>
      cases i with
      | zero =>
          cases j with
          | zero => contradiction
          | succ p => rfl
      | succ p =>
          cases j with
          | zero => rfl
          | succ q =>
              simp only [addErrorAt, subAt]
              rw [ih p q (by omega)]

theorem subAt_addErrorAt_double_cancel (w : List Tri) (p q : Nat) (a b : Tri)
    (hpq : p ≠ q) :
    subAt (subAt (addErrorAt (addErrorAt w p a) q b) p a) q b = w := by
  rw [subAt_addErrorAt_other (addErrorAt w p a) p q a b hpq]
  rw [subAt_addErrorAt_cancel w p a]
  rw [subAt_addErrorAt_cancel w q b]

def sumDigits (xs : List Tri) : Nat := sumNat (xs.map gfDigit)

theorem sumDigits_nil : sumDigits [] = 0 := rfl

theorem sumDigits_cons (x : Tri) (xs : List Tri) :
    sumDigits (x :: xs) = gfDigit x + sumDigits xs := rfl

theorem sumWord_append_singleton (xs : List Tri) (y : Tri) :
    sumWord (xs ++ [y]) = gfAdd (sumWord xs) y := by
  unfold sumWord
  suffices h : ∀ acc : Tri,
      (xs ++ [y]).foldl gfAdd acc = gfAdd (xs.foldl gfAdd acc) y from h .zero
  induction xs with
  | nil => intro acc; rfl
  | cons x xs ih =>
      intro acc
      simp only [List.cons_append, List.foldl_cons]
      exact ih (gfAdd acc x)

theorem gfDigit_foldl_gfAdd (xs : List Tri) (acc : Tri) :
    gfDigit (xs.foldl gfAdd acc) =
      (gfDigit acc + sumDigits xs) % 3 := by
  induction xs generalizing acc with
  | nil =>
      rw [List.foldl_nil, sumDigits_nil, Nat.add_zero,
        Nat.mod_eq_of_lt (gfDigit_lt3 acc)]
  | cons x xs ih =>
      rw [List.foldl_cons, ih (gfAdd acc x), sumDigits_cons,
        gf3_add_digit acc x]
      rw [Nat.mod_add_mod (gfDigit acc + gfDigit x) 3 (sumDigits xs)]
      congr 1
      omega

theorem sumWord_digit (xs : List Tri) :
    gfDigit (sumWord xs) = sumDigits xs % 3 := by
  unfold sumWord
  have h := gfDigit_foldl_gfAdd xs .zero
  simpa only [gfDigit, Nat.zero_add] using h

theorem sumDigits_addErrorAt_mod (xs : List Tri) (pos : Nat) (d : Tri)
    (hpos : pos < xs.length) :
    sumDigits (addErrorAt xs pos d) % 3 = (sumDigits xs + gfDigit d) % 3 := by
  induction xs generalizing pos with
  | nil => cases hpos
  | cons x xs ih =>
      cases pos with
      | zero =>
          simp only [addErrorAt, sumDigits_cons]
          rw [gf3_add_digit x d]
          rw [Nat.mod_add_mod (gfDigit x + gfDigit d) 3 (sumDigits xs)]
          congr 1
          omega
      | succ p =>
          simp only [addErrorAt, sumDigits_cons]
          have hp : p < xs.length := by
            simp only [List.length_cons] at hpos; omega
          rw [← mod3_add_mod (gfDigit x) (sumDigits (addErrorAt xs p d))]
          rw [ih p hp]
          rw [mod3_add_mod (gfDigit x) (sumDigits xs + gfDigit d)]
          congr 1
          omega

theorem sumWord_addError_digit (w : List Tri) (pos mag : Nat)
    (hpos : pos < w.length) (hmag : mag = 1 ∨ mag = 2)
    (hzero : gfDigit (sumWord w) = 0) :
    gfDigit (sumWord (addErrorAt w pos (gfFromDigit mag))) = mag := by
  rw [sumWord_digit, sumDigits_addErrorAt_mod w pos _ hpos]
  have hd : gfDigit (gfFromDigit mag) = mag := by
    rw [gfDigit_fromDigit]
    omega
  rw [hd]
  have hw : sumDigits w % 3 = 0 := by
    rw [sumWord_digit] at hzero
    exact hzero
  rw [← Nat.mod_add_mod (sumDigits w) 3 mag, hw]
  rw [Nat.zero_add]
  exact Nat.mod_eq_of_lt (by omega)

/-! ### GF(3) 标量、Hamming 与 ExtendedHamming -/

theorem dot_digit (xs ys : List Tri) :
    gfDigit (dotMod3 xs ys) = dotResidue xs ys % 3 := by
  induction xs generalizing ys with
  | nil => cases ys <;> rfl
  | cons a as ih =>
      cases ys with
      | nil => rfl
      | cons b bs =>
          simp only [dotMod3, dotResidue]
          rw [gf3_add_digit, gf3_mul_digit, ih bs]
          exact mod3_add_mod_both _ _

theorem hamming_table_none_zero (c : HammingCode) (hc : ValidHamming c) (w : List Tri)
    (h : c.table (c.syndrome w) = none) : c.syndrome w = 0 := by
  by_cases h0 : c.syndrome w = 0
  · exact h0
  · exfalso
    obtain ⟨p, hp⟩ := hc.table_nonzero (c.syndrome w) h0 (hc.syndrome_bound w)
    rw [h] at hp
    cases hp

theorem hamming_contract_proof (c : HammingCode) (hc : ValidHamming c) :
    HammingContract c := by
  constructor
  · intro msg hm
    have hs := hc.syndrome_encode msg hm
    simp [HammingCode.decode, hs, hc.table_zero]
  · intro msg pos mag hm hpos hmag
    have hs := hc.syndrome_single msg pos mag hm hpos hmag
    have ht := hc.table_single pos mag hpos hmag
    simp [HammingCode.decode, hs, ht, subAt_addErrorAt_cancel]
  · intro msg p q a b hm hp hq hpq ha hb
    have hsne := hc.syndrome_double msg p q a b hm hp hq hpq ha hb
    unfold HammingCode.decode
    split
    · rename_i ht
      exfalso
      exact hsne (hamming_table_none_zero c hc
        (addErrorAt (addErrorAt (c.encode msg) p (gfFromDigit a)) q (gfFromDigit b)) ht)
    · intro heq
      cases heq

theorem extended_encode_sum_zero (e : ExtendedCode) (msg : List Tri) :
    gfDigit (sumWord (e.encode msg)) = 0 := by
  unfold ExtendedCode.encode
  rw [sumWord_append_singleton, gf3_add_neg_cancel]
  rfl

theorem extended_encode_take (e : ExtendedCode) (c : HammingCode)
    (hc : ValidHamming c) (msg : List Tri) (hm : msg.length = c.k)
    (he : e.inner = c) :
    takeN e.inner.n (e.encode msg) = e.inner.encode msg := by
  subst he
  have hclen := hc.encode_len msg hm
  unfold ExtendedCode.encode
  rw [← hclen]
  exact takeN_append_singleton_of_eq (e.inner.encode msg) _

theorem extended_word_len (e : ExtendedCode) (c : HammingCode)
    (hc : ValidHamming c) (msg : List Tri) (hm : msg.length = c.k)
    (he : e.inner = c) :
    (e.encode msg).length = e.inner.n + 1 := by
  subst he
  have hclen := hc.encode_len msg hm
  unfold ExtendedCode.encode
  simp [hclen]

theorem extended_decode_not_clean_of_table_some (e : ExtendedCode) (w : List Tri)
    (ht : ∃ p m, e.inner.table
      (e.inner.syndrome (takeN e.inner.n w)) = some (p, m)) :
    (e.decode w).1 ≠ ExtendedDecode.clean := by
  obtain ⟨p, m, ht⟩ := ht
  unfold ExtendedCode.decode
  simp only [ht]
  split <;> intro h <;> cases h

theorem extended_contract_proof (e : ExtendedCode) (hc : ValidHamming e.inner) :
    ExtendedContract e := by
  constructor
  · intro msg _hm
    exact extended_encode_sum_zero e msg
  · intro msg hm
    have htake := extended_encode_take e e.inner hc msg hm rfl
    have hs := hc.syndrome_encode msg hm
    have hsum := extended_encode_sum_zero e msg
    simp [ExtendedCode.decode, htake, hs, hc.table_zero, hsum]
  · intro msg pos mag hm hpos hmag
    have htake0 := extended_encode_take e e.inner hc msg hm rfl
    have htakeErr : takeN e.inner.n
        (addErrorAt (e.encode msg) pos (gfFromDigit mag)) =
        addErrorAt (e.inner.encode msg) pos (gfFromDigit mag) := by
      rw [takeN_addErrorAt _ pos _ e.inner.n hpos, htake0]
    have hs := hc.syndrome_single msg pos mag hm hpos hmag
    have ht := hc.table_single pos mag hpos hmag
    have hlen := extended_word_len e e.inner hc msg hm rfl
    have hposlen : pos < (e.encode msg).length := by rw [hlen]; omega
    have hsum := sumWord_addError_digit (e.encode msg) pos mag hposlen hmag
      (extended_encode_sum_zero e msg)
    simp [ExtendedCode.decode, htakeErr, hs, ht, hsum, subAt_addErrorAt_cancel]
  · intro msg mag hm hmag
    have htake0 := extended_encode_take e e.inner hc msg hm rfl
    have htakeErr : takeN e.inner.n
        (addErrorAt (e.encode msg) e.inner.n (gfFromDigit mag)) =
        e.inner.encode msg := by
      rw [takeN_addErrorAt_ge _ _ _ _ (Nat.le_refl _), htake0]
    have hs := hc.syndrome_encode msg hm
    have hlen := extended_word_len e e.inner hc msg hm rfl
    have hposlen : e.inner.n < (e.encode msg).length := by rw [hlen]; omega
    have hsum := sumWord_addError_digit (e.encode msg) e.inner.n mag hposlen hmag
      (extended_encode_sum_zero e msg)
    rcases hmag with rfl | rfl <;>
      simp [ExtendedCode.decode, htakeErr, hs, hc.table_zero, hsum,
        subAt_addErrorAt_cancel]
  · intro msg p q a b hm hp hq hpq ha hb
    have htake0 := extended_encode_take e e.inner hc msg hm rfl
    let w := addErrorAt (addErrorAt (e.encode msg) p (gfFromDigit a))
      q (gfFromDigit b)
    change (e.decode w).1 ≠ ExtendedDecode.clean
    by_cases hp_in : p < e.inner.n
    · by_cases hq_in : q < e.inner.n
      · have htake_inner : takeN e.inner.n w =
            addErrorAt (addErrorAt (e.inner.encode msg) p (gfFromDigit a))
              q (gfFromDigit b) := by
          dsimp [w]
          rw [takeN_addErrorAt _ q _ _ hq_in]
          rw [takeN_addErrorAt _ p _ _ hp_in, htake0]
        have hsne := hc.syndrome_double msg p q a b hm hp_in hq_in hpq ha hb
        have ht_some : ∃ p' m', e.inner.table
            (e.inner.syndrome (takeN e.inner.n w)) = some (p', m') := by
          rw [htake_inner]
          by_cases ht : e.inner.table
              (e.inner.syndrome (addErrorAt (addErrorAt (e.inner.encode msg) p
                (gfFromDigit a)) q (gfFromDigit b))) = none
          · exfalso
            exact hsne (hamming_table_none_zero e.inner hc _ ht)
          · cases hval : e.inner.table
                (e.inner.syndrome (addErrorAt (addErrorAt (e.inner.encode msg) p
                  (gfFromDigit a)) q (gfFromDigit b))) with
            | none => exact False.elim (ht hval)
            | some pm =>
                cases pm with
                | mk p' m' => exact ⟨p', m', rfl⟩
        exact extended_decode_not_clean_of_table_some e w ht_some
      · have hq_parity : q = e.inner.n := by
          unfold ExtendedCode.n at hq; omega
        subst q
        have htake_inner : takeN e.inner.n w =
            addErrorAt (e.inner.encode msg) p (gfFromDigit a) := by
          dsimp [w]
          rw [takeN_addErrorAt_ge _ e.inner.n (gfFromDigit b) _ (Nat.le_refl _)]
          rw [takeN_addErrorAt _ p _ _ hp_in, htake0]
        have hs := hc.syndrome_single msg p a hm hp_in ha
        have ht := hc.table_single p a hp_in ha
        have ht_some : ∃ p' m', e.inner.table
            (e.inner.syndrome (takeN e.inner.n w)) = some (p', m') := by
          rw [htake_inner, hs]
          exact ⟨p, a, ht⟩
        exact extended_decode_not_clean_of_table_some e w ht_some
    · have hp_parity : p = e.inner.n := by
        unfold ExtendedCode.n at hp; omega
      subst p
      by_cases hq_in : q < e.inner.n
      · have htake_inner : takeN e.inner.n w =
            addErrorAt (e.inner.encode msg) q (gfFromDigit b) := by
          dsimp [w]
          rw [takeN_addErrorAt _ q _ _ hq_in]
          rw [takeN_addErrorAt_ge _ e.inner.n (gfFromDigit a) _ (Nat.le_refl _)]
          rw [htake0]
        have hs := hc.syndrome_single msg q b hm hq_in hb
        have ht := hc.table_single q b hq_in hb
        have ht_some : ∃ p' m', e.inner.table
            (e.inner.syndrome (takeN e.inner.n w)) = some (p', m') := by
          rw [htake_inner, hs]
          exact ⟨q, b, ht⟩
        exact extended_decode_not_clean_of_table_some e w ht_some
      · have hq_parity : q = e.inner.n := by
          unfold ExtendedCode.n at hq; omega
        subst q
        exact False.elim (hpq rfl)

/-! ### 标量/Hamming refinement 组合 -/

theorem gf3_refines : Gf3Refines := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro d; exact gfDigit_fromDigit d
  · intro t; exact gf3_fromDigit_digit t
  · intro t; cases t <;> rfl
  · intro a b; exact gf3_add_digit a b
  · intro a b; exact gf3_sub_digit a b
  · intro a b; exact gf3_mul_digit a b
  · intro a d; exact gf3_sub_add_cancel a d
  · intro a b; exact gf3_add_comm a b
  · intro xs ys; exact dot_digit xs ys
  · decide
  · decide
  · decide
  · decide
  · decide
  · intro c hc; exact hamming_contract_proof c hc
  · intro e he; exact extended_contract_proof e he

/-! ### Golay 标量契约 -/

theorem golay_contract_proof (code : Golay.Code) (hc : Golay.ValidCode code) :
    Golay.Contract code := by
  constructor
  · exact hc.table_coverage
  · intro msg hm
    have hs := hc.syndrome_encode msg hm
    simp [Golay.Code.decode, hs, hc.table_zero]
  · intro msg pos mag hm hpos hmag
    have hs := hc.syndrome_single msg pos mag hm hpos hmag
    have ht := hc.table_single pos mag hpos hmag
    simp [Golay.Code.decode, hs, ht, subAt_addErrorAt_cancel]
  · intro msg p q a b hm hp hq hpq ha hb
    have hs := hc.syndrome_double msg p q a b hm hp hq hpq ha hb
    have ht := hc.table_double p q a b hp hq hpq ha hb
    unfold Golay.Code.decode
    rw [hs, ht]
    dsimp only
    rw [subAt_addErrorAt_double_cancel (Golay.encode msg) p q (gfFromDigit a)
      (gfFromDigit b) (Nat.ne_of_lt hpq)]

/-! ### 双平面打包 ECC -/

open EccPacked

theorem addBit_digit_proof :
    ∀ (a1 a2 b1 b2 : Bool), ¬(a1 = true ∧ a2 = true) →
    ¬(b1 = true ∧ b2 = true) →
    bitDigit (addBit a1 a2 b1 b2) =
      (bitDigit (a1, a2) + bitDigit (b1, b2)) % 3 := by
  intro a1 a2 b1 b2 h1 h2
  cases a1 <;> cases a2 <;> cases b1 <;> cases b2 <;>
    simp_all [addBit, bitDigit]

theorem addBit_valid_proof :
    ∀ (a1 a2 b1 b2 : Bool), ¬(a1 = true ∧ a2 = true) →
    ¬(b1 = true ∧ b2 = true) →
    ¬((addBit a1 a2 b1 b2).1 = true ∧ (addBit a1 a2 b1 b2).2 = true) := by
  intro a1 a2 b1 b2 h1 h2
  cases a1 <;> cases a2 <;> cases b1 <;> cases b2 <;>
    simp_all [addBit]

theorem subBit_digit_proof (b : Bool × Bool) (mag : Nat)
    (hmag : mag = 1 ∨ mag = 2) :
    bitDigit (subBit b mag) = (bitDigit b + 3 - mag) % 3 := by
  rcases b with ⟨b1, b2⟩
  rcases hmag with rfl | rfl <;>
    (cases b1 <;> cases b2 <;> decide)

theorem subBit_valid_proof (b : Bool × Bool) (mag : Nat)
    (hb : ¬(b.1 = true ∧ b.2 = true)) (hmag : mag = 1 ∨ mag = 2) :
    ¬((subBit b mag).1 = true ∧ (subBit b mag).2 = true) := by
  rcases b with ⟨b1, b2⟩
  rcases hmag with rfl | rfl <;>
    (cases b1 <;> cases b2 <;> simp_all [subBit])

theorem plane_add_valid_proof (w : Nat) (p q : Plane w)
    (hp : Plane.valid p) (hq : Plane.valid q) :
    Plane.valid (Plane.add p q) := by
  intro i
  exact addBit_valid_proof (p i).1 (p i).2 (q i).1 (q i).2 (hp i) (hq i)

theorem plane_add_digit_proof (w : Nat) (p q : Plane w) (i : Fin w)
    (hp : Plane.valid p) (hq : Plane.valid q) :
    bitAt (Plane.add p q) i = (bitAt p i + bitAt q i) % 3 := by
  exact addBit_digit_proof (p i).1 (p i).2 (q i).1 (q i).2 (hp i) (hq i)

theorem plane_subAt_valid_proof (w : Nat) (p : Plane w) (i : Fin w) (mag : Nat)
    (hp : Plane.valid p) (hmag : mag = 1 ∨ mag = 2) :
    Plane.valid (Plane.subAt p i mag) := by
  intro j
  by_cases h : j = i
  · subst j
    simpa [Plane.subAt] using subBit_valid_proof (p i) mag (hp i) hmag
  · simpa [Plane.subAt, h] using hp j

theorem plane_subAt_digit_self_proof (w : Nat) (p : Plane w) (i : Fin w) (mag : Nat)
    (hmag : mag = 1 ∨ mag = 2) :
    bitAt (Plane.subAt p i mag) i = (bitAt p i + 3 - mag) % 3 := by
  have h : bitAt (Plane.subAt p i mag) i = bitDigit (subBit (p i) mag) := by
    simp [bitAt, Plane.subAt]
  rw [h]
  exact subBit_digit_proof (p i) mag hmag

theorem plane_subAt_digit_other_proof (w : Nat) (p : Plane w) (i j : Fin w) (mag : Nat)
    (hji : j ≠ i) :
    bitAt (Plane.subAt p i mag) j = bitAt p j := by
  simp [bitAt, Plane.subAt, hji]

theorem golay_packed_contract_proof (g : GolayPacked) : GolayPackedContract g := by
  constructor
  · intro p
    rfl
  · intro p ht
    simp [GolayPacked.decodePlanes, ht]
  · intro p pos mag ht
    simp [GolayPacked.decodePlanes, ht]
  · intro p p0 a q b ht
    simp [GolayPacked.decodePlanes, ht]

theorem packed_hamming_contract_proof (h : PackedHamming) : PackedHammingContract h := by
  constructor
  · intro p ht hs
    simp [PackedHamming.decodePlanes, ht, hs]
  · intro p s ht hs hne
    simp [PackedHamming.decodePlanes, ht, hs, hne]
  · intro p pos mag ht hs
    simp [PackedHamming.decodePlanes, ht, hs]
  · intro p pos mag ht hne
    simp [PackedHamming.decodePlanes, ht, hne]
  · intro p ht
    unfold PackedHamming.decodePlanes
    simp only [ht]
    split <;> rfl
  · intro p pos mag ht hs
    simp [PackedHamming.decodePlanes, ht, hs]

theorem ecc_packed_refines : EccPackedRefines := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro a1 a2 b1 b2 h1 h2
    exact addBit_digit_proof a1 a2 b1 b2 h1 h2
  · intro b mag hmag
    exact subBit_digit_proof b mag hmag
  · intro b mag hb hmag
    exact subBit_valid_proof b mag hb hmag
  · intro w p q hp hq
    exact plane_add_valid_proof w p q hp hq
  · intro w p q i hp hq
    exact plane_add_digit_proof w p q i hp hq
  · intro w p i mag hp hmag
    exact plane_subAt_valid_proof w p i mag hp hmag
  · intro w p i mag hmag
    exact plane_subAt_digit_self_proof w p i mag hmag
  · intro w p i j mag hji
    exact plane_subAt_digit_other_proof w p i j mag hji
  · intro g
    exact golay_packed_contract_proof g
  · intro h
    exact packed_hamming_contract_proof h

/-! ### 顶层组合与证明三件套锚点 -/

theorem blockcodes_refines : BlockCodesRefines :=
  ⟨gf3_refines, fun code hc => golay_contract_proof code hc, ecc_packed_refines⟩

theorem blockcodes_positive :
    gfDigit (gfAdd .pos .pos) = 2 ∧
    gfDigit (gfMul .neg .neg) = 1 ∧
    hammingNew 3 = some 3 ∧
    hammingNew 4 = some 4 ∧
    Golay.N = 11 ∧ Golay.K = 6 ∧ Golay.SYNDROMES = 243 ∧
    EccPacked.bitDigit (EccPacked.addBit true false true false) = 2 ∧
    EccPacked.bitDigit (EccPacked.subBit (false, true) 1) = 1 := by
  decide

theorem blockcodes_negative :
    hammingNew 2 = none ∧
    hammingNew 5 = none ∧
    EccPacked.bitDigit (EccPacked.addBit true false false true) = 0 ∧
    EccPacked.bitDigit (EccPacked.subBit (true, false) 2) = 2 ∧
    (hammingNew 1 ≠ some 1) := by
  decide

-- @proof-triple positive: blockcodes_positive
-- @proof-triple negative: blockcodes_negative
-- @proof-triple hardened: blockcodes_refines

end BlockCodesRefines
end TritFormal
