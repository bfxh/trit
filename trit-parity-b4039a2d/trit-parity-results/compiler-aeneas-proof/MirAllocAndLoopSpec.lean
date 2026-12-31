import MirAllocReplTop

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem bv64_toNat_one_lit : (1#64 : BitVec 64).toNat = 1 := by decide
theorem bv64_toNat_max_lit : (BitVec.ofNat 64 18446744073709551615).toNat = 18446744073709551615 := by
  exact bv64_toNat_ofNat_lt _ (by decide)

theorem bv64_add_toNat (a b : Nat) (h : a + b < 18446744073709551616) :
    (BitVec.ofNat 64 a + BitVec.ofNat 64 b).toNat = a + b := by
  rw [← BitVec.ofNat_add]
  exact bv64_toNat_ofNat_lt (a + b) h

theorem bv64_udiv_64 (x : Nat) (hx : x < 18446744073709551616) :
    BitVec.udiv (BitVec.ofNat 64 x) (BitVec.ofNat 64 64) = BitVec.ofNat 64 (x / 64) := by
  rw [BitVec.udiv_eq, BitVec.udiv_def]
  have h64 : (BitVec.ofNat 64 64).toNat = 64 := bv64_toNat_ofNat_lt 64 (by decide)
  have hx' : (BitVec.ofNat 64 x).toNat = x := bv64_toNat_ofNat_lt x hx
  rw [h64, hx']

theorem bb8_o_spec (o1 o2 x1 x2 m : W) (algTag : Nat) (h : algTag ≠ 2) :
    (BitVec.and ((BitVec.and (o1) (o2))) (m)) = (specWordAnd o1 o2 x1 x2 m algTag).1 := by
  simp [specWordAnd, h]

theorem bb8_x_spec (o1 o2 x1 x2 m : W) (algTag : Nat) (h : algTag ≠ 2) :
    (BitVec.and ((BitVec.not ((BitVec.or ((BitVec.and ((BitVec.and (o1) (o2))) (m))) ((BitVec.and ((BitVec.or ((BitVec.and ((BitVec.not (o1))) ((BitVec.not (x1))))) ((BitVec.and ((BitVec.not (o2))) ((BitVec.not (x2))))))) (m))))))) (m)) = (specWordAnd o1 o2 x1 x2 m algTag).2 := by
  simp [specWordAnd, h]

theorem bb9_o_spec (o1 o2 x1 x2 m : W) (algTag : Nat) (h : algTag = 2) :
    (BitVec.and ((BitVec.and ((BitVec.and (o1) (o2))) ((BitVec.not ((BitVec.and ((BitVec.or (x1) (x2))) (m))))))) (m)) = (specWordAnd o1 o2 x1 x2 m algTag).1 := by
  subst algTag
  simp [specWordAnd]

theorem bb9_x_spec (o1 o2 x1 x2 m : W) (algTag : Nat) (h : algTag = 2) :
    (BitVec.and ((BitVec.or (x1) (x2))) (m)) = (specWordAnd o1 o2 x1 x2 m algTag).2 := by
  subst algTag
  simp [specWordAnd]

theorem specMaskOf_not_last (w bitLen : Nat) (h : ¬ w + 1 = (bitLen + 63) / 64) :
    specMaskOf w bitLen (specLastMask bitLen) = BitVec.ofNat 64 18446744073709551615 := by
  simp [specMaskOf, h]

theorem specMaskOf_is_last (w bitLen : Nat) (h : w + 1 = (bitLen + 63) / 64) :
    specMaskOf w bitLen (specLastMask bitLen) = specLastMask bitLen := by
  simp [specMaskOf, h]

theorem ceil_words_of_rem0 (bitLen : Nat) (h : bitLen % 64 = 0) :
    bitLen / 64 = (bitLen + 63) / 64 := by omega

theorem ceil_words_of_rem_ne (bitLen : Nat) (h : ¬ bitLen % 64 = 0) :
    bitLen / 64 + 1 = (bitLen + 63) / 64 := by omega

theorem unkAtW_none (i : Nat) : unkAtW none i = 0#64 := by
  simp [unkAtW]

theorem unkAtW_some (ws : List W) (i : Nat) : unkAtW (some ws) i = nthW ws i := by
  simp [unkAtW]

theorem nthW_c0 (w : W) (ws : List W) : nthW (w :: ws) 0 = w := by
  simp [nthW]

theorem nthW_csucc (w : W) (ws : List W) (i : Nat) : nthW (w :: ws) (Nat.succ i) = nthW ws i := by
  simp [nthW]

def specWordSel (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (w : Nat) : W × W :=
  if isOr then specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW u1 w) (unkAtW u2 w) (specMaskOf w bitLen lastM) algTag
  else specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW u1 w) (unkAtW u2 w) (specMaskOf w bitLen lastM) algTag

theorem refLoopGo_cons_succ (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (bothBin : Bool) (w k : Nat) :
    refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin w (Nat.succ k) =
      ((specWordSel isOr ones1 u1 ones2 u2 bitLen lastM algTag w).1 ::
        (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w + 1) k).1,
       if bothBin then (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w + 1) k).2
       else (specWordSel isOr ones1 u1 ones2 u2 bitLen lastM algTag w).2 ::
        (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w + 1) k).2) := by
  rw [refLoopGo]
  cases refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w + 1) k with
  | mk os xs => simp [specWordSel]

theorem refLoopGo_len_fst (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (bothBin : Bool) (w k : Nat) :
    (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin w k).1.length = k := by
  induction k generalizing w with
  | zero => rfl
  | succ j ih =>
      rw [show j + 1 = Nat.succ j from rfl, refLoopGo_cons_succ]
      simp [ih]

theorem refLoopGo_snd_len_true (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (w k : Nat) :
    (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag true w k).2 = [] := by
  induction k generalizing w with
  | zero => rfl
  | succ j ih =>
      rw [show j + 1 = Nat.succ j from rfl, refLoopGo_cons_succ]
      simpa using ih (w + 1)

theorem refLoopGo_snd_len_false (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (w k : Nat) :
    (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag false w k).2.length = k := by
  induction k generalizing w with
  | zero => rfl
  | succ j ih =>
      rw [show j + 1 = Nat.succ j from rfl, refLoopGo_cons_succ]
      simp [ih]

theorem refLoopGo_fst_nth_step (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (bothBin : Bool) (w0 k i : Nat) (hi : i < k) :
    nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin w0 (k + 1)).1 i =
    nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin w0 k).1 i := by
  induction k generalizing w0 i with
  | zero => omega
  | succ j ih =>
      cases i with
      | zero =>
          rw [refLoopGo_cons_succ (w := w0) (k := j + 1), refLoopGo_cons_succ (w := w0) (k := j)]
          exact nthW_c0 _ _
      | succ j' =>
          rw [refLoopGo_cons_succ (w := w0) (k := j + 1), refLoopGo_cons_succ (w := w0) (k := j)]
          simp only [nthW, List.getElem?_cons_succ]
          exact ih (w0 + 1) j' (by omega)

theorem refLoopGo_fst_nth_mono (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (bothBin : Bool) (w0 k1 k2 i : Nat) (hi : i < k1) (hle : k1 ≤ k2) :
    nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin w0 k2).1 i =
    nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin w0 k1).1 i := by
  obtain ⟨d, hd⟩ : ∃ d, k2 = k1 + d := ⟨k2 - k1, by omega⟩
  rw [hd]
  clear hle hd
  induction d with
  | zero => rfl
  | succ d ih =>
      have hi' : i < k1 + d := by omega
      rw [show k1 + (d + 1) = (k1 + d) + 1 from by omega]
      exact (refLoopGo_fst_nth_step isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin w0 (k1 + d) i hi').trans ih

theorem refLoopGo_snd_nth_step_false (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (w0 k i : Nat) (hi : i < k) :
    nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag false w0 (k + 1)).2 i =
    nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag false w0 k).2 i := by
  induction k generalizing w0 i with
  | zero => omega
  | succ j ih =>
      cases i with
      | zero =>
          rw [refLoopGo_cons_succ (w := w0) (k := j + 1), refLoopGo_cons_succ (w := w0) (k := j)]
          simp only [Bool.false_eq_true, ↓reduceIte, Prod.snd]
          exact nthW_c0 _ _
      | succ j' =>
          rw [refLoopGo_cons_succ (w := w0) (k := j + 1), refLoopGo_cons_succ (w := w0) (k := j)]
          simp only [Bool.false_eq_true, ↓reduceIte, Prod.snd]
          simp only [nthW, List.getElem?_cons_succ]
          exact ih (w0 + 1) j' (by omega)

theorem refLoopGo_snd_nth_mono_false (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (w0 k1 k2 i : Nat) (hi : i < k1) (hle : k1 ≤ k2) :
    nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag false w0 k2).2 i =
    nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag false w0 k1).2 i := by
  obtain ⟨d, hd⟩ : ∃ d, k2 = k1 + d := ⟨k2 - k1, by omega⟩
  rw [hd]
  clear hle hd
  induction d with
  | zero => rfl
  | succ d ih =>
      have hi' : i < k1 + d := by omega
      rw [show k1 + (d + 1) = (k1 + d) + 1 from by omega]
      exact (refLoopGo_snd_nth_step_false isOr ones1 u1 ones2 u2 bitLen lastM algTag w0 (k1 + d) i hi').trans ih

end MirAlloc
