import ExtractLocalConcrete
import TritFormal.TritParity

namespace ExtractLocalProof

open Aeneas Aeneas.Std Result ControlFlow Error
open TritFormal.TritMod3 TritFormal.TritParity TritFormal.TritParity.Carry

abbrev BV (n : Nat) := TritFormal.TritMod3.BV n
abbrev Row (n : Nat) := TritFormal.TritParity.Row n

def oddBit (i : Nat) : Bool := decide (i % 2 = 1)

theorem oddBit_zero : oddBit 0 = false := by decide
theorem oddBit_succ (i : Nat) : oddBit (i + 1) = !oddBit i := by
  unfold oddBit
  rw [Nat.add_mod]
  rcases Nat.mod_two_eq_zero_or_one i with h | h <;> rw [h] <;> decide

theorem getLsbD_ofFn {n : Nat} (f : Fin n → Bool) (i : Nat) :
    (BitVec.ofFn f).getLsbD i = if h : i < n then f ⟨i, h⟩ else false := by
  unfold BitVec.ofFn
  rw [BitVec.getLsbD_cast]
  rw [BitVec.getLsbD_ofBoolListLE]
  by_cases h : i < n
  · rw [dif_pos h]
    rw [List.ofFn_eq_map]
    have hlen : i < (List.map f (List.finRange n)).length := by
      rw [List.length_map, List.length_finRange]; exact h
    rw [List.getD_eq_getElem?_getD]
    rw [List.getElem?_eq_getElem hlen]
    simp only [Option.getD_some]
    rw [List.getElem_map]
    rw [List.getElem_finRange]
    rfl
  · rw [dif_neg h]
    rw [List.ofFn_eq_map]
    have hge : (List.map f (List.finRange n)).length ≤ i := by
      rw [List.length_map, List.length_finRange]; omega
    rw [List.getD_eq_getElem?_getD]
    rw [List.getElem?_eq_none hge]
    rfl

section Arith

theorem div_two_add_two_mul (b : Nat) (hb : b < 2) (r : Nat) :
    (b + 2 * r) / 2 = r := by
  omega

theorem testBit_zero_add_two_mul (b : Nat) (hb : b < 2) (r : Nat) :
    (b + 2 * r).testBit 0 = decide (b = 1) := by
  rw [Nat.testBit_zero]
  have hbmod : b % 2 = b := Nat.mod_eq_of_lt hb
  have hmod : (b + 2 * r) % 2 = b % 2 := by omega
  rw [hmod, hbmod]

theorem testBit_succ_add_two_mul (b : Nat) (hb : b < 2) (r i : Nat) :
    (b + 2 * r).testBit (i + 1) = r.testBit i := by
  rw [Nat.testBit_succ, div_two_add_two_mul b hb r]

end Arith

section Encode

open TritFormal.TritParity.Carry

theorem encode_lt : ∀ {n : Nat} (f : Bool → TritFormal.TritParity.D → Bool)
    (x : Row n) (p : Bool), encode f x p < 2 ^ n := by
  intro n
  induction n with
  | zero =>
    intro f x p
    simp [encode]
  | succ n ih =>
    intro f x p
    have hb : (f p (x 0)).toNat < 2 := by cases f p (x 0) <;> decide
    have ht := ih f (TritFormal.TritParity.rest x) (!p)
    simp only [encode, Nat.pow_succ]
    omega

theorem encode_testBit : ∀ {n : Nat} (f : Bool → TritFormal.TritParity.D → Bool)
    (x : Row n) (p : Bool) (i : Nat) (hi : i < n),
    (encode f x p).testBit i = f (p ^^ oddBit i) (x ⟨i, hi⟩) := by
  intro n
  induction n with
  | zero => intro f x p i hi; omega
  | succ n ih =>
    intro f x p i hi
    have hb : (f p (x 0)).toNat < 2 := by cases f p (x 0) <;> decide
    have he : encode f x p =
        (f p (x 0)).toNat + 2 * encode f (TritFormal.TritParity.rest x) (!p) := by
      simp [encode]
    cases i with
    | zero =>
      rw [he, testBit_zero_add_two_mul _ hb]
      have hx : x ⟨0, hi⟩ = x 0 := rfl
      rw [hx, oddBit_zero, Bool.xor_false]
      cases f p (x 0) <;> decide
    | succ i =>
      have hi' : i < n := by omega
      rw [he, testBit_succ_add_two_mul _ hb]
      rw [ih f (TritFormal.TritParity.rest x) (!p) i hi']
      have hx : TritFormal.TritParity.rest x ⟨i, hi'⟩ = x ⟨i + 1, hi⟩ := rfl
      rw [hx, oddBit_succ]
      have hphase : (!p ^^ !oddBit i) = (p ^^ oddBit i) := by
        cases p <;> cases oddBit i <;> rfl
      -- need p ^^ oddBit (i+1) = !p ^^ oddBit i
      -- actually goal has p ^^ (!oddBit i); simplify
      cases p <;> cases oddBit i <;> rfl

end Encode


section Striped

def stripedWord {n : Nat} (f : BV n) (p : Bool) : BitVec n :=
  BitVec.ofFn (fun i => f i ^^ p ^^ oddBit i.val)

theorem striped_testBit : ∀ {n : Nat} (f : BV n) (p : Bool) (i : Nat) (hi : i < n),
    (striped f p).testBit i = (f ⟨i, hi⟩ ^^ p ^^ oddBit i) := by
  intro n
  induction n with
  | zero => intro f p i hi; omega
  | succ n ih =>
    intro f p i hi
    have hb : (f 0 ^^ p).toNat < 2 := by cases (f 0 ^^ p) <;> decide
    have he : striped f p = (f 0 ^^ p).toNat + 2 * striped (rest f) (!p) := by
      simp [striped]
    cases i with
    | zero =>
      rw [he, testBit_zero_add_two_mul _ hb]
      have hx : f ⟨0, hi⟩ = f 0 := rfl
      rw [hx, oddBit_zero, Bool.xor_false]
      cases (f 0 ^^ p) <;> decide
    | succ i =>
      have hi' : i < n := by omega
      rw [he, testBit_succ_add_two_mul _ hb]
      rw [ih (rest f) (!p) i hi']
      have hx : rest f ⟨i, hi'⟩ = f ⟨i + 1, hi⟩ := rfl
      rw [hx, oddBit_succ]
      cases p <;> cases (f ⟨i + 1, hi⟩) <;> cases oddBit i <;> rfl

theorem striped_eq_toNat {n : Nat} (f : BV n) (p : Bool) :
    striped f p = (stripedWord f p).toNat := by
  apply Nat.eq_of_testBit_eq
  intro i
  by_cases hi : i < n
  · rw [BitVec.testBit_toNat]
    unfold stripedWord
    rw [getLsbD_ofFn, dif_pos hi]
    rw [striped_testBit f p i hi]
  · have hle : n ≤ i := by omega
    have hpow : 2 ^ n ≤ 2 ^ i := Nat.pow_le_pow_right (by decide) hle
    have hlt := striped_lt f p
    have hlt2 : (stripedWord f p).toNat < 2 ^ n := BitVec.isLt _
    have h1 : (striped f p).testBit i = false := Nat.testBit_lt_two_pow (lt_of_lt_of_le hlt hpow)
    have h2 : (stripedWord f p).toNat.testBit i = false :=
      Nat.testBit_lt_two_pow (lt_of_lt_of_le hlt2 hpow)
    rw [h1, h2]

end Striped


section Count

def bitsOf (x : Std.U64) : BV 64 := fun i => x.bv.getLsbD i.val

theorem card_eq_countP_finRange : ∀ {n : Nat} (v : BV n),
    card v = (List.finRange n).countP (fun i => v i) := by
  intro n
  induction n with
  | zero => intro v; rfl
  | succ n ih =>
    intro v
    have hv : v = cons (v 0) (tail v) := (cons_head_tail v).symm
    cases h : v 0 with
    | false =>
      have hc : v = cons false (tail v) := by
        calc v = cons (v 0) (tail v) := hv
          _ = cons false (tail v) := by rw [h]
      conv_lhs => rw [hc]
      conv_rhs => rw [hc]
      rw [card_cons_false, ih (tail v)]
      rw [List.finRange_succ, List.countP_cons, List.countP_map]
      have hhead : (if (cons false (tail v) 0) = true then 1 else 0) = 0 := by simp
      rw [hhead, Nat.add_zero]
      congr 1
    | true =>
      have hc : v = cons true (tail v) := by
        calc v = cons (v 0) (tail v) := hv
          _ = cons true (tail v) := by rw [h]
      conv_lhs => rw [hc]
      conv_rhs => rw [hc]
      rw [card_cons_true, ih (tail v)]
      rw [List.finRange_succ, List.countP_cons, List.countP_map]
      have hhead : (if (cons true (tail v) 0) = true then 1 else 0) = 1 := by simp
      rw [hhead]
      congr 1

theorem countP_finRange_eq_range : ∀ {n : Nat} (p : Fin n → Bool),
    (List.finRange n).countP p =
      (List.range n).countP (fun i => if h : i < n then p ⟨i, h⟩ else false) := by
  intro n
  induction n with
  | zero => intro p; rfl
  | succ n ih =>
    intro p
    rw [List.finRange_succ, List.range_succ_eq_map]
    rw [List.countP_cons, List.countP_cons, List.countP_map, List.countP_map]
    have hhead : (if p 0 = true then 1 else 0) =
        (if (if h : 0 < n + 1 then p ⟨0, h⟩ else false) = true then 1 else 0) := by simp
    rw [hhead]
    congr 1
    change List.countP (fun i : Fin n => p i.succ) (List.finRange n) =
      List.countP (fun i : Nat => if h : i + 1 < n + 1 then p ⟨i + 1, h⟩ else false)
        (List.range n)
    rw [ih (fun i : Fin n => p i.succ)]
    apply List.countP_congr
    intro i hiMem
    rw [List.mem_range] at hiMem
    have h1 : i < n := by omega
    have h2 : i + 1 < n + 1 := by omega
    simp only [dif_pos h1, dif_pos h2]
    rfl

theorem popcount64_eq_card_bitsOf (x : Std.U64) :
    extract_local.popcount64 x = card (bitsOf x) := by
  unfold extract_local.popcount64
  rw [card_eq_countP_finRange (bitsOf x)]
  rw [countP_finRange_eq_range (fun i => bitsOf x i)]
  apply List.countP_congr
  intro i hiMem
  rw [List.mem_range] at hiMem
  simp [bitsOf, hiMem]

end Count


section WordBits

def rowOfBits {n : Nat} (a b : BV n) : Row n :=
  fun i => if a i then (1 : D) else if b i then 2 else 0

theorem ODD_bv_eq : extract_local.ODD.bv = 12297829382473034410#64 := by
  unfold extract_local.ODD
  rfl

theorem ODD_bv_toNat : (extract_local.ODD.bv).toNat = 12297829382473034410 := by
  rw [ODD_bv_eq]
  decide

theorem ODD_bv_getLsbD_fin : ∀ i : Fin 64,
    (extract_local.ODD.bv).getLsbD i.val = oddBit i.val := by
  rw [ODD_bv_eq]
  decide

theorem ODD_bv_getLsbD (i : Nat) (hi : i < 64) :
    (extract_local.ODD.bv).getLsbD i = oddBit i := by
  simpa using ODD_bv_getLsbD_fin ⟨i, hi⟩

theorem lhs_row_bit (a b p : Bool) :
    Carry.lhs p (if a then (1 : D) else if b then 2 else 0) =
      (a || (!a && (b ^^ p))) := by
  cases a <;> cases b <;> cases p <;> decide

theorem gen_row_bit (a b p : Bool) :
    Carry.gen p (if a then (1 : D) else if b then 2 else 0) =
      (!a && (b ^^ p)) := by
  cases a <;> cases b <;> cases p <;> decide

end WordBits


section EncodeWord

def gWord (a b : Std.U64) : Std.U64 := ~~~a &&& (b ^^^ extract_local.ODD)

theorem rowOfBits_bitsOf (a b : Std.U64) (i : Fin 64) :
    rowOfBits (bitsOf a) (bitsOf b) i =
      (if a.bv.getLsbD i.val then (1 : D) else if b.bv.getLsbD i.val then 2 else 0) := by
  by_cases ha : a.bv.getLsbD i.val = true <;>
    by_cases hb : b.bv.getLsbD i.val = true <;>
    simp [rowOfBits, bitsOf, ha, hb]

theorem encode_lhs_eq (a b : Std.U64) :
    encode Carry.lhs (rowOfBits (bitsOf a) (bitsOf b)) false =
      (a ||| gWord a b).bv.toNat := by
  apply Nat.eq_of_testBit_eq
  intro i
  by_cases hi : i < 64
  · rw [encode_testBit Carry.lhs _ false i hi]
    rw [BitVec.testBit_toNat]
    rw [rowOfBits_bitsOf, lhs_row_bit]
    rw [Bool.false_xor]
    rw [show (a ||| gWord a b).bv =
      (a.bv ||| (~~~a.bv &&& (b.bv ^^^ extract_local.ODD.bv))) from rfl]
    rw [BitVec.getLsbD_or, BitVec.getLsbD_and, BitVec.getLsbD_xor, BitVec.getLsbD_not]
    rw [ODD_bv_getLsbD i hi]
    have hnum : i < UScalarTy.U64.numBits := by
      rw [UScalarTy.U64_numBits_eq]; exact hi
    simp only [hnum, hi, decide_true, Bool.true_and]
  · have hle : 64 ≤ i := by omega
    have hpow : 2 ^ 64 ≤ 2 ^ i := Nat.pow_le_pow_right (by decide) hle
    rw [Nat.testBit_lt_two_pow (lt_of_lt_of_le (encode_lt _ _ _) hpow)]
    have h2 : (a ||| gWord a b).bv.toNat < 2 ^ 64 := BitVec.isLt _
    rw [Nat.testBit_lt_two_pow (lt_of_lt_of_le h2 hpow)]

theorem encode_gen_eq (a b : Std.U64) :
    encode Carry.gen (rowOfBits (bitsOf a) (bitsOf b)) false =
      (gWord a b).bv.toNat := by
  apply Nat.eq_of_testBit_eq
  intro i
  by_cases hi : i < 64
  · rw [encode_testBit Carry.gen _ false i hi]
    rw [BitVec.testBit_toNat]
    rw [rowOfBits_bitsOf, gen_row_bit]
    rw [Bool.false_xor]
    rw [show (gWord a b).bv =
      (~~~a.bv &&& (b.bv ^^^ extract_local.ODD.bv)) from rfl]
    rw [BitVec.getLsbD_and, BitVec.getLsbD_xor, BitVec.getLsbD_not]
    rw [ODD_bv_getLsbD i hi]
    have hnum : i < UScalarTy.U64.numBits := by
      rw [UScalarTy.U64_numBits_eq]; exact hi
    simp only [hnum, hi, decide_true, Bool.true_and]
  · have hle : 64 ≤ i := by omega
    have hpow : 2 ^ 64 ≤ 2 ^ i := Nat.pow_le_pow_right (by decide) hle
    rw [Nat.testBit_lt_two_pow (lt_of_lt_of_le (encode_lt _ _ _) hpow)]
    have h2 : (gWord a b).bv.toNat < 2 ^ 64 := BitVec.isLt _
    rw [Nat.testBit_lt_two_pow (lt_of_lt_of_le h2 hpow)]

end EncodeWord


section TotalBridge

theorem total_rowOfBits_succ {n : Nat} (a0 b0 : Bool) (ta tb : BV n) :
    TritFormal.TritParity.total (rowOfBits (cons a0 ta) (cons b0 tb)) =
      (rowOfBits (cons a0 ta) (cons b0 tb) 0) + TritFormal.TritParity.total (rowOfBits ta tb) := by
  have hrest : TritFormal.TritParity.rest (rowOfBits (cons a0 ta) (cons b0 tb)) =
      rowOfBits ta tb := by
    funext i
    by_cases hta : ta i = true <;> by_cases htb : tb i = true <;>
      simp [TritFormal.TritParity.rest, rowOfBits, cons, hta, htb]
  simp [TritFormal.TritParity.total, hrest]

theorem total_rowOfBits_val3 : ∀ {n : Nat} (a b : BV n),
    (∀ i, ¬(a i = true ∧ b i = true)) →
    (TritFormal.TritParity.total (rowOfBits a b)).val = val3 a b := by
  intro n
  induction n with
  | zero => intro a b _; rfl
  | succ n ih =>
    intro a b hdisj
    have hdisj_tail : ∀ i, ¬(tail a i = true ∧ tail b i = true) :=
      fun i h => hdisj i.succ h
    cases ha0 : a 0 <;> cases hb0 : b 0
    · have ha : a = cons false (tail a) := by
        have h := (cons_head_tail a).symm
        rw [ha0] at h
        exact h
      have hb : b = cons false (tail b) := by
        have h := (cons_head_tail b).symm
        rw [hb0] at h
        exact h
      conv_lhs => rw [ha, hb]
      conv_rhs => rw [ha, hb]
      rw [total_rowOfBits_succ, Fin.val_add, ih (tail a) (tail b) hdisj_tail]
      simp [rowOfBits, cons, val3_cons_false_false, val3_zero]
    · have ha : a = cons false (tail a) := by
        have h := (cons_head_tail a).symm
        rw [ha0] at h
        exact h
      have hb : b = cons true (tail b) := by
        have h := (cons_head_tail b).symm
        rw [hb0] at h
        exact h
      conv_lhs => rw [ha, hb]
      conv_rhs => rw [ha, hb]
      rw [total_rowOfBits_succ, Fin.val_add, ih (tail a) (tail b) hdisj_tail]
      simp only [rowOfBits, cons, Fin.cases_zero, ↓reduceIte, Bool.false_eq_true]
      rw [val3_cons_false_true]
      change (2 + val3 (tail a) (tail b)) % 3 = (val3 (tail a) (tail b) + 2) % 3
      rw [Nat.add_comm]
    · have ha : a = cons true (tail a) := by
        have h := (cons_head_tail a).symm
        rw [ha0] at h
        exact h
      have hb : b = cons false (tail b) := by
        have h := (cons_head_tail b).symm
        rw [hb0] at h
        exact h
      conv_lhs => rw [ha, hb]
      conv_rhs => rw [ha, hb]
      rw [total_rowOfBits_succ, Fin.val_add, ih (tail a) (tail b) hdisj_tail]
      simp only [rowOfBits, cons, Fin.cases_zero, ↓reduceIte, Bool.false_eq_true]
      rw [val3_cons_true_false]
      change (1 + val3 (tail a) (tail b)) % 3 = (val3 (tail a) (tail b) + 1) % 3
      rw [Nat.add_comm]
    · exact absurd ⟨ha0, hb0⟩ (hdisj 0)

end TotalBridge


section WordHelpers

theorem ODD_bv_eq_ofFn :
    extract_local.ODD.bv = BitVec.ofFn (fun i : Fin 64 => oddBit i.val) := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  rw [ODD_bv_getLsbD i hi]
  rw [getLsbD_ofFn, dif_pos hi]

theorem ofFn_xor {n : Nat} (f g : Fin n → Bool) :
    BitVec.ofFn (fun i => f i ^^ g i) = BitVec.ofFn f ^^^ BitVec.ofFn g := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  rw [BitVec.getLsbD_xor, getLsbD_ofFn, getLsbD_ofFn, getLsbD_ofFn]
  simp [hi]

theorem carry_word_eq_ok (a b : Std.U64) (h : (a &&& b) = 0#u64) :
    extract_local.carry_word a b =
      (let z := core.num.U64.overflowing_add (a ||| gWord a b) (gWord a b)
       ok (z.1 ^^^ extract_local.ODD, z.2)) := by
  simp only [extract_local.carry_word, lift, massert, Std.bind_ok, h]
  simp [gWord]
  rfl

end WordHelpers


section CarryComponents

theorem U64_max_eq : UScalar.max UScalarTy.U64 = 2 ^ 64 - 1 := by
  rw [UScalar.max_def, UScalarTy.U64_numBits_eq]

theorem U64_size_eq : UScalar.size UScalarTy.U64 = 2 ^ 64 := by
  rw [UScalar.size_def, UScalarTy.U64_numBits_eq]

theorem disjoint_bits_of_and_zero (a b : Std.U64) (h : (a &&& b) = 0#u64) :
    ∀ i : Fin 64, ¬(bitsOf a i = true ∧ bitsOf b i = true) := by
  intro i hi
  obtain ⟨ha, hb⟩ := hi
  have hbit : (a &&& b).bv.getLsbD i.val = false := by
    rw [h]
    exact BitVec.getLsbD_zero
  rw [show (a &&& b).bv = a.bv &&& b.bv from rfl, BitVec.getLsbD_and] at hbit
  simp only [bitsOf] at ha hb
  rw [ha, hb] at hbit
  simp at hbit

theorem stripedWord_false_eq (f : BV 64) :
    stripedWord f false = BitVec.ofFn f ^^^ extract_local.ODD.bv := by
  rw [ODD_bv_eq_ofFn, ← ofFn_xor]
  unfold stripedWord
  congr 1
  funext i
  simp

theorem carry_word_components (a b : Std.U64) (h : (a &&& b) = 0#u64) :
    let x : Row 64 := rowOfBits (bitsOf a) (bitsOf b)
    let z := core.num.U64.overflowing_add (a ||| gWord a b) (gWord a b)
    let sum : Std.U64 := z.1
    let carry : Bool := z.2
    (sum ^^^ extract_local.ODD).bv = BitVec.ofFn (Carry.transcript x false) ∧
    carry = Carry.last x false := by
  dsimp only
  let x : Row 64 := rowOfBits (bitsOf a) (bitsOf b)
  let z := core.num.U64.overflowing_add (a ||| gWord a b) (gWord a b)
  let sum : Std.U64 := z.1
  let carry : Bool := z.2
  change (sum ^^^ extract_local.ODD).bv =
      BitVec.ofFn (Carry.transcript x false) ∧ carry = Carry.last x false
  have hdisj := disjoint_bits_of_and_zero a b h
  have hw := Carry.word64 x
  dsimp only at hw
  obtain ⟨hripple, hstriped, hmod⟩ := hw
  dsimp only [x] at hripple hstriped hmod
  rw [encode_lhs_eq, encode_gen_eq] at hripple
  have hov := core.num.U64.overflowing_add_eq (a ||| gWord a b) (gWord a b)
  dsimp only at hov
  rw [U64_max_eq, U64_size_eq] at hov
  let X : Nat := (a ||| gWord a b).bv.toNat
  let Y : Nat := (gWord a b).bv.toNat
  let S : Nat := striped (Carry.transcript (rowOfBits (bitsOf a) (bitsOf b)) false) false
  let L : Bool := Carry.last (rowOfBits (bitsOf a) (bitsOf b)) false
  change (if X + Y > 2 ^ 64 - 1 then
      (core.num.U64.overflowing_add (a ||| gWord a b) (gWord a b)).1.val + 2 ^ 64 = X + Y ∧
        (core.num.U64.overflowing_add (a ||| gWord a b) (gWord a b)).2 = true
    else
      (core.num.U64.overflowing_add (a ||| gWord a b) (gWord a b)).1.val = X + Y ∧
        (core.num.U64.overflowing_add (a ||| gWord a b) (gWord a b)).2 = false) at hov
  have hXY : X + Y = S + 2 ^ 64 * L.toNat := by
    dsimp only [X, Y, S, L]
    exact hripple
  have hSlt : S < 2 ^ 64 := by
    dsimp only [S]
    exact hstriped
  have hz1_toNat : sum.bv.toNat = S := by
    cases hL : L with
    | false =>
      have hL0 : L.toNat = 0 := by rw [hL]; rfl
      have hsumlt : X + Y < 2 ^ 64 := by
        rw [hXY, hL0]
        simpa using hSlt
      have hnot : ¬ (X + Y > 2 ^ 64 - 1) := by omega
      rw [if_neg hnot] at hov
      have hzval : sum.val = X + Y := hov.1
      change sum.bv.toNat = S
      rw [show sum.bv.toNat = sum.val from rfl, hzval]
      rw [hXY, hL0]
      simp
    | true =>
      have hL1 : L.toNat = 1 := by rw [hL]; rfl
      have hsumgt : X + Y > 2 ^ 64 - 1 := by
        rw [hXY, hL1]
        omega
      rw [if_pos hsumgt] at hov
      have hzval : sum.val + 2 ^ 64 = X + Y := hov.1
      change sum.bv.toNat = S
      rw [show sum.bv.toNat = sum.val from rfl]
      rw [hXY, hL1] at hzval
      omega
  have hz1_eq : sum.bv =
      BitVec.ofFn (Carry.transcript (rowOfBits (bitsOf a) (bitsOf b)) false) ^^^
        extract_local.ODD.bv := by
    apply BitVec.eq_of_toNat_eq
    rw [hz1_toNat]
    rw [← stripedWord_false_eq, ← striped_eq_toNat]
  constructor
  · change sum.bv ^^^ extract_local.ODD.bv =
      BitVec.ofFn (Carry.transcript (rowOfBits (bitsOf a) (bitsOf b)) false)
    rw [hz1_eq, BitVec.xor_assoc, BitVec.xor_self, BitVec.xor_zero]
  · cases hL : L with
    | false =>
      have hL0 : L.toNat = 0 := by rw [hL]; rfl
      have hsumlt : X + Y < 2 ^ 64 := by
        rw [hXY, hL0]
        simpa using hSlt
      have hnot : ¬ (X + Y > 2 ^ 64 - 1) := by omega
      rw [if_neg hnot] at hov
      have hL' : Carry.last x false = false := by simpa [x, L] using hL
      change (core.num.U64.overflowing_add (a ||| gWord a b) (gWord a b)).2 =
        Carry.last x false
      rw [hov.2, hL']
    | true =>
      have hL1 : L.toNat = 1 := by rw [hL]; rfl
      have hsumgt : X + Y > 2 ^ 64 - 1 := by
        rw [hXY, hL1]
        omega
      rw [if_pos hsumgt] at hov
      have hL' : Carry.last x false = true := by simpa [x, L] using hL
      change (core.num.U64.overflowing_add (a ||| gWord a b) (gWord a b)).2 =
        Carry.last x false
      rw [hov.2, hL']

end CarryComponents


section CarryCorrect

theorem carry_word_correct (a b : Std.U64) (h : (a &&& b) = 0#u64) :
    ∃ q carry, extract_local.carry_word a b = ok (q, carry) ∧
      (extract_local.popcount64 q + (if carry then 1 else 0) + 2) % 3 =
        (extract_local.popcount64 a + 2 * extract_local.popcount64 b) % 3 := by
  let x : Row 64 := rowOfBits (bitsOf a) (bitsOf b)
  let z := core.num.U64.overflowing_add (a ||| gWord a b) (gWord a b)
  let sum : Std.U64 := z.1
  let carry : Bool := z.2
  let q : Std.U64 := sum ^^^ extract_local.ODD
  have hcomp : q.bv = BitVec.ofFn (Carry.transcript x false) ∧
      carry = Carry.last x false := by
    change (sum ^^^ extract_local.ODD).bv = BitVec.ofFn
        (Carry.transcript (rowOfBits (bitsOf a) (bitsOf b)) false) ∧
      carry = Carry.last (rowOfBits (bitsOf a) (bitsOf b)) false
    exact carry_word_components a b h
  have hok : extract_local.carry_word a b = ok (q, carry) := by
    have hh := carry_word_eq_ok a b h
    simpa [q, carry, sum, z] using hh
  have hdisj := disjoint_bits_of_and_zero a b h
  have hbits : bitsOf q = Carry.transcript x false := by
    funext i
    dsimp [bitsOf]
    rw [hcomp.1, getLsbD_ofFn, dif_pos i.isLt]
  have hcard : extract_local.popcount64 q = card (Carry.transcript x false) := by
    rw [popcount64_eq_card_bitsOf q, hbits]
  have htotal : (TritFormal.TritParity.total x).val =
      (extract_local.popcount64 a + 2 * extract_local.popcount64 b) % 3 := by
    have ht := total_rowOfBits_val3 (bitsOf a) (bitsOf b) hdisj
    change (TritFormal.TritParity.total (rowOfBits (bitsOf a) (bitsOf b))).val = _
    rw [ht, val3]
    rw [popcount64_eq_card_bitsOf a, popcount64_eq_card_bitsOf b]
  have hw := Carry.word64 x
  dsimp only at hw
  obtain ⟨hripple, hstriped, hmod⟩ := hw
  have hL : (Carry.last x false).toNat = (if carry then 1 else 0) := by
    rw [← hcomp.2]
    cases carry <;> rfl
  rw [← hcard, hL, htotal] at hmod
  exact ⟨q, carry, hok, hmod⟩

end CarryCorrect

end ExtractLocalProof
