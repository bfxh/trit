import MirCharonSimOrInitDispatch

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem or_bv64_toNat_zero_iff_beq (x : W) : ((x == 0#64) = true) ↔ x.toNat = 0 := by
  constructor
  · intro h
    have hx : x = 0#64 := by simpa using h
    rw [hx]
    simp
  · intro h
    have hx : x = 0#64 := by
      apply BitVec.eq_of_toNat_eq
      simpa using h
    simp [hx]

/-- Index form of the `bothBin = false` push list of `refLoopGo`: the i-th pushed
word is exactly the second component of the pure `specWordOr` at word index `w0 + i`. -/
theorem or_refLoopGo_snd_all_false (ones1 ones2 : List W) (u1 u2 : Option (List W))
    (bitLen algTag w0 k : Nat) (lastM : W) :
    ((refLoopGo true ones1 u1 ones2 u2 bitLen lastM algTag false w0 k).2.all (fun w => w == 0#64) = true)
      ↔ (∀ i, i < k → (specWordOr (nthW ones1 (w0 + i)) (nthW ones2 (w0 + i)) (unkAtW u1 (w0 + i)) (unkAtW u2 (w0 + i)) (specMaskOf (w0 + i) bitLen lastM) algTag).2.toNat = 0) := by
  induction k generalizing w0 with
  | zero =>
      constructor
      · intro _ i hi; omega
      · intro _; rfl
  | succ j ih =>
      rw [show j + 1 = Nat.succ j from rfl, refLoopGo_cons_succ]
      simp only [Bool.false_eq_true, ↓reduceIte]
      rw [List.all_cons, Bool.and_eq_true]
      constructor
      · intro h i hi
        cases i with
        | zero =>
            have h0 : (specWordSel true ones1 u1 ones2 u2 bitLen lastM algTag w0).2.toNat = 0 :=
              (or_bv64_toNat_zero_iff_beq _).mp h.1
            simpa [specWordSel] using h0
        | succ i' =>
            have h' := (ih (w0 + 1)).mp h.2 i' (by omega)
            rw [show w0 + 1 + i' = w0 + (i' + 1) from by omega] at h'
            exact h'
      · intro h
        constructor
        · apply (or_bv64_toNat_zero_iff_beq _).mpr
          have h0 := h 0 (by omega)
          simpa [specWordSel] using h0
        · rw [ih (w0 + 1)]
          intro i' hi'
          have h' := h (i' + 1) (by omega)
          rw [show w0 + 1 + i' = w0 + (i' + 1) from by omega]
          exact h'

/-- The r34 zero-test `(refLoopGo ...).2.all (w == 0#64) = true` coincides with the
`specWordOr`-word predicate used in the r35 `or_initShapeConcl` dispatch branches. -/
theorem or_refLoopGo_snd_all_zero_iff (ones1 ones2 : List W) (u1 u2 : Option (List W)) (bitLen algTag : Nat) :
    ((refLoopGo true ones1 u1 ones2 u2 bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true)
      ↔ (∀ k, k < ones1.length →
          ((specWordOr (nthW ones1 k) (nthW ones2 k) (unkAtW u1 k) (unkAtW u2 k)
              (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat = 0) := by
  rw [or_refLoopGo_snd_all_false ones1 ones2 u1 u2 bitLen algTag 0 ones1.length (specLastMask bitLen)]
  constructor
  · intro h k hk
    have hk' := h k (by omega)
    rw [show 0 + k = k from by omega] at hk'
    have hmask : BitVec.ofNat 64 (specLastMask bitLen).toNat = specLastMask bitLen := by simp
    rw [hmask]
    exact hk'
  · intro h i hi
    have h' := h i (by omega)
    rw [show 0 + i = i from by omega]
    have hmask : BitVec.ofNat 64 (specLastMask bitLen).toNat = specLastMask bitLen := by simp
    rw [← hmask]
    exact h'

end MirAlloc