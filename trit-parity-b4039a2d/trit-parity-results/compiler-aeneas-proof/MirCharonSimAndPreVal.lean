import MirCharonSimAndUnrollP

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option linter.deprecated false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

-- ============================================================
-- did12 pre-loop static layer: value-at-written-address lemmas.
--
-- After w iterations the output word k (< w) holds the specWordAnd
-- projections written by andLPxxStepS.
--
-- hsepOU is bounded by w: only the 2w addresses touched during the
-- first w iterations are required to stay disjoint.
-- ============================================================

-- ---------- P-10 ----------

theorem lookupL_andLP10State_uBase (oBase uBase sBitLen algTag lastM : Nat)
    (ones1 ones2 ws1 : List W) (s : MState) (w : Nat)
    (hsepOU : ∀ i j, i < w → j < w → oBase + 8 * i ≠ uBase + 8 * j) :
    ∀ k, k < w →
      lookupL (andLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w s).mem (uBase + 8 * k)
        = some (MVal.u (specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k)
            (specMaskOf k sBitLen (BitVec.ofNat 64 lastM)) algTag).2) := by
  revert hsepOU
  induction w with
  | zero => intro hsepOU k hk; omega
  | succ n ih =>
      intro hsepOU k hk
      rw [andLP10State_succ]
      simp only [andLP10StepS]
      by_cases hkn : k = n
      · subst hkn
        rw [lookupL_set_self]
      · have hklt : k < n := by omega
        rw [lookupL_set_ne _ _ _ _ (by omega)]
        rw [lookupL_set_ne _ _ _ _ (hsepOU n k (by omega) (by omega))]
        exact ih (fun i j hi hj => hsepOU i j (by omega) (by omega)) k hklt

theorem lookupL_andLP10State_oBase (oBase uBase sBitLen algTag lastM : Nat)
    (ones1 ones2 ws1 : List W) (s : MState) (w : Nat)
    (hsepOU : ∀ i j, i < w → j < w → oBase + 8 * i ≠ uBase + 8 * j) :
    ∀ k, k < w →
      lookupL (andLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w s).mem (oBase + 8 * k)
        = some (MVal.u (specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k)
            (specMaskOf k sBitLen (BitVec.ofNat 64 lastM)) algTag).1) := by
  revert hsepOU
  induction w with
  | zero => intro hsepOU k hk; omega
  | succ n ih =>
      intro hsepOU k hk
      rw [andLP10State_succ]
      simp only [andLP10StepS]
      by_cases hkn : k = n
      · rw [hkn]
        rw [lookupL_set_ne _ _ _ _ (hsepOU n n (by omega) (by omega)).symm]
        rw [lookupL_set_self]
      · have hklt : k < n := by omega
        rw [lookupL_set_ne _ _ _ _ (hsepOU k n (by omega) (by omega)).symm]
        rw [lookupL_set_ne _ _ _ _ (by omega)]
        exact ih (fun i j hi hj => hsepOU i j (by omega) (by omega)) k hklt

-- ---------- P-01 ----------

theorem lookupL_andLP01State_uBase (oBase uBase sBitLen algTag lastM : Nat)
    (ones1 ones2 ws2 : List W) (s : MState) (w : Nat)
    (hsepOU : ∀ i j, i < w → j < w → oBase + 8 * i ≠ uBase + 8 * j) :
    ∀ k, k < w →
      lookupL (andLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w s).mem (uBase + 8 * k)
        = some (MVal.u (specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k)
            (specMaskOf k sBitLen (BitVec.ofNat 64 lastM)) algTag).2) := by
  revert hsepOU
  induction w with
  | zero => intro hsepOU k hk; omega
  | succ n ih =>
      intro hsepOU k hk
      rw [andLP01State_succ]
      simp only [andLP01StepS]
      by_cases hkn : k = n
      · subst hkn
        rw [lookupL_set_self]
      · have hklt : k < n := by omega
        rw [lookupL_set_ne _ _ _ _ (by omega)]
        rw [lookupL_set_ne _ _ _ _ (hsepOU n k (by omega) (by omega))]
        exact ih (fun i j hi hj => hsepOU i j (by omega) (by omega)) k hklt

theorem lookupL_andLP01State_oBase (oBase uBase sBitLen algTag lastM : Nat)
    (ones1 ones2 ws2 : List W) (s : MState) (w : Nat)
    (hsepOU : ∀ i j, i < w → j < w → oBase + 8 * i ≠ uBase + 8 * j) :
    ∀ k, k < w →
      lookupL (andLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w s).mem (oBase + 8 * k)
        = some (MVal.u (specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k)
            (specMaskOf k sBitLen (BitVec.ofNat 64 lastM)) algTag).1) := by
  revert hsepOU
  induction w with
  | zero => intro hsepOU k hk; omega
  | succ n ih =>
      intro hsepOU k hk
      rw [andLP01State_succ]
      simp only [andLP01StepS]
      by_cases hkn : k = n
      · rw [hkn]
        rw [lookupL_set_ne _ _ _ _ (hsepOU n n (by omega) (by omega)).symm]
        rw [lookupL_set_self]
      · have hklt : k < n := by omega
        rw [lookupL_set_ne _ _ _ _ (hsepOU k n (by omega) (by omega)).symm]
        rw [lookupL_set_ne _ _ _ _ (by omega)]
        exact ih (fun i j hi hj => hsepOU i j (by omega) (by omega)) k hklt

-- ---------- P-11 ----------

theorem lookupL_andLP11State_uBase (oBase uBase sBitLen algTag lastM : Nat)
    (ones1 ones2 ws1 ws2 : List W) (s : MState) (w : Nat)
    (hsepOU : ∀ i j, i < w → j < w → oBase + 8 * i ≠ uBase + 8 * j) :
    ∀ k, k < w →
      lookupL (andLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w s).mem (uBase + 8 * k)
        = some (MVal.u (specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k)
            (specMaskOf k sBitLen (BitVec.ofNat 64 lastM)) algTag).2) := by
  revert hsepOU
  induction w with
  | zero => intro hsepOU k hk; omega
  | succ n ih =>
      intro hsepOU k hk
      rw [andLP11State_succ]
      simp only [andLP11StepS]
      by_cases hkn : k = n
      · subst hkn
        rw [lookupL_set_self]
      · have hklt : k < n := by omega
        rw [lookupL_set_ne _ _ _ _ (by omega)]
        rw [lookupL_set_ne _ _ _ _ (hsepOU n k (by omega) (by omega))]
        exact ih (fun i j hi hj => hsepOU i j (by omega) (by omega)) k hklt

theorem lookupL_andLP11State_oBase (oBase uBase sBitLen algTag lastM : Nat)
    (ones1 ones2 ws1 ws2 : List W) (s : MState) (w : Nat)
    (hsepOU : ∀ i j, i < w → j < w → oBase + 8 * i ≠ uBase + 8 * j) :
    ∀ k, k < w →
      lookupL (andLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w s).mem (oBase + 8 * k)
        = some (MVal.u (specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k)
            (specMaskOf k sBitLen (BitVec.ofNat 64 lastM)) algTag).1) := by
  revert hsepOU
  induction w with
  | zero => intro hsepOU k hk; omega
  | succ n ih =>
      intro hsepOU k hk
      rw [andLP11State_succ]
      simp only [andLP11StepS]
      by_cases hkn : k = n
      · rw [hkn]
        rw [lookupL_set_ne _ _ _ _ (hsepOU n n (by omega) (by omega)).symm]
        rw [lookupL_set_self]
      · have hklt : k < n := by omega
        rw [lookupL_set_ne _ _ _ _ (hsepOU k n (by omega) (by omega)).symm]
        rw [lookupL_set_ne _ _ _ _ (by omega)]
        exact ih (fun i j hi hj => hsepOU i j (by omega) (by omega)) k hklt

end MirAlloc