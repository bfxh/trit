import MirAllocAndLoopSpec

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem refLoopGo_cons_add (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (bothBin : Bool) (w k : Nat) :
    refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin w (k + 1) =
      ((specWordSel isOr ones1 u1 ones2 u2 bitLen lastM algTag w).1 ::
        (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w + 1) k).1,
       if bothBin then (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w + 1) k).2
       else (specWordSel isOr ones1 u1 ones2 u2 bitLen lastM algTag w).2 ::
        (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w + 1) k).2) := by
  rw [refLoopGo]
  cases refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w + 1) k with
  | mk os xs => simp [specWordSel]

theorem specWordSel_false (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (w : Nat) :
    specWordSel false ones1 u1 ones2 u2 bitLen lastM algTag w =
      specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW u1 w) (unkAtW u2 w) (specMaskOf w bitLen lastM) algTag := by
  rfl

theorem nthW_refLoopGo_closed_fst (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (bothBin : Bool) (w0 k i : Nat) (hi : i < k) :
    nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin w0 k).1 i =
      (specWordSel isOr ones1 u1 ones2 u2 bitLen lastM algTag (w0 + i)).1 := by
  induction k generalizing w0 i with
  | zero => omega
  | succ j ih =>
      cases i with
      | zero =>
          rw [refLoopGo_cons_add (w := w0) (k := j)]
          simp [nthW]
      | succ j' =>
          rw [refLoopGo_cons_add (w := w0) (k := j)]
          have e1 : nthW ((specWordSel isOr ones1 u1 ones2 u2 bitLen lastM algTag w0).1 ::
              (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w0 + 1) j).1) (j' + 1) =
              nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w0 + 1) j).1 j' := by
            simp [nthW]
          rw [e1, ih (w0 + 1) j' (by omega)]
          congr 2
          omega

theorem nthW_refLoopGo_closed_snd_false (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (w0 k i : Nat) (hi : i < k) :
    nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag false w0 k).2 i =
      (specWordSel isOr ones1 u1 ones2 u2 bitLen lastM algTag (w0 + i)).2 := by
  induction k generalizing w0 i with
  | zero => omega
  | succ j ih =>
      cases i with
      | zero =>
          rw [refLoopGo_cons_add (w := w0) (k := j)]
          simp [nthW]
      | succ j' =>
          rw [refLoopGo_cons_add (w := w0) (k := j)]
          have e1 : nthW (if false then (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag false (w0 + 1) j).2
              else (specWordSel isOr ones1 u1 ones2 u2 bitLen lastM algTag w0).2 ::
                (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag false (w0 + 1) j).2) (j' + 1) =
              nthW (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag false (w0 + 1) j).2 j' := by
            simp [nthW]
          rw [e1, ih (w0 + 1) j' (by omega)]
          congr 2
          omega

theorem lookupL_nil_none_a (a : Nat) : lookupL [] a = none := by rfl

theorem lookupL_words_undef_none_b (base : Nat) (ws : List W) (a : Nat)
    (ha : ∀ j, j < ws.length → a ≠ base + 8 * j) :
    lookupL (wordsAt base ws ++ undefWordsRange base ws.length ws.length) a = none := by
  refine lookupL_append_none_a (wordsAt base ws) (undefWordsRange base ws.length ws.length) a ?_ ?_
  · exact lookupL_wordsAt_not_mem ws base a ha
  · unfold undefWordsRange
    rw [Nat.sub_self]
    exact lookupL_uninitWordsFrom_none 0 (base + 8 * ws.length) a (by intro i hi; omega)

theorem lookupL_memOnes_none (base : Nat) (ws : List W) (cap : Nat) (a : Nat)
    (hc : cap = ws.length) (ha : ∀ j, j < ws.length → a ≠ base + 8 * j) :
    lookupL (if cap = 0 then [] else wordsAt base ws ++ undefWordsRange base ws.length cap) a = none := by
  subst cap
  by_cases h0 : ws.length = 0
  · simp [h0, lookupL]
  · simp only [h0, ↓reduceIte]
    exact lookupL_words_undef_none_b base ws a ha

theorem sideEntries_ones_lookup (bitLen triAddr onesBase : Nat) (onesWs : List W) (onesCap : Nat)
    (unkBase : Nat) (unkWs : Option (List W)) (unkCap : Nat) (i : Nat)
    (hcap : onesCap = onesWs.length) (hi : i < onesWs.length)
    (htri : triAddr ≠ onesBase + 8 * i) :
    lookupL (sideEntries bitLen triAddr onesBase onesWs onesCap unkBase unkWs unkCap).2 (onesBase + 8 * i) =
      some (.u (nthW onesWs i)) := by
  have h0 : onesCap ≠ 0 := by omega
  dsimp only [sideEntries]
  try simp only [h0, ↓reduceIte]
  rw [lookupL_cons_ne_a _ _ _ _ htri]
  exact lookupL_app_some_a (lookupL_app_some_a (lookupL_wordsAt_self onesWs onesBase i hi))

theorem sideEntries_unk_lookup (bitLen triAddr onesBase : Nat) (onesWs : List W) (onesCap : Nat)
    (unkBase : Nat) (ws : List W) (i : Nat) (hi : i < ws.length)
    (htri : triAddr ≠ unkBase + 8 * i)
    (hskipO : lookupL (if onesCap = 0 then [] else wordsAt onesBase onesWs ++ undefWordsRange onesBase onesWs.length onesCap)
      (unkBase + 8 * i) = none) :
    lookupL (sideEntries bitLen triAddr onesBase onesWs onesCap unkBase (some ws) ws.length).2 (unkBase + 8 * i) =
      some (.u (nthW ws i)) := by
  have hlen0 : ws.length ≠ 0 := by omega
  dsimp only [sideEntries]
  try simp only [hlen0, ↓reduceIte]
  rw [lookupL_cons_ne_a _ _ _ _ htri]
  rw [lookupL_append_left_of_none hskipO]
  try simp only [hlen0, ↓reduceIte]
  exact lookupL_app_some_a (lookupL_wordsAt_self ws unkBase i hi)

theorem sideEntries_none_u_none (bitLen triAddr onesBase : Nat) (onesWs : List W) (onesCap : Nat)
    (unkBase : Nat) (unkCap : Nat) (a : Nat)
    (hcap : onesCap = onesWs.length)
    (htri : a ≠ triAddr) (ho : ∀ j, j < onesWs.length → a ≠ onesBase + 8 * j) :
    lookupL (sideEntries bitLen triAddr onesBase onesWs onesCap unkBase none unkCap).2 a = none := by
  dsimp only [sideEntries]
  try simp only [↓reduceIte]
  rw [lookupL_cons_ne_a _ _ _ _ (Ne.symm htri)]
  exact lookupL_append_none_a _ _ _ (lookupL_memOnes_none onesBase onesWs onesCap a hcap ho) (lookupL_nil_none_a a)

theorem sideEntries_none_u_some (bitLen triAddr onesBase : Nat) (onesWs : List W) (onesCap : Nat)
    (unkBase : Nat) (ws : List W) (a : Nat)
    (hcap : onesCap = onesWs.length)
    (htri : a ≠ triAddr) (ho : ∀ j, j < onesWs.length → a ≠ onesBase + 8 * j)
    (hu : ∀ j, j < ws.length → a ≠ unkBase + 8 * j) :
    lookupL (sideEntries bitLen triAddr onesBase onesWs onesCap unkBase (some ws) ws.length).2 a = none := by
  dsimp only [sideEntries]
  try simp only [↓reduceIte]
  rw [lookupL_cons_ne_a _ _ _ _ (Ne.symm htri)]
  refine lookupL_append_none_a _ _ a ?_ ?_
  · exact lookupL_memOnes_none onesBase onesWs onesCap a hcap ho
  · by_cases hlen0 : ws.length = 0
    · simp [hlen0, lookupL]
    · simp only [hlen0, ↓reduceIte]
      exact lookupL_words_undef_none_b unkBase ws a hu

theorem makeInitS_ones1_memWordsAt (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W)) :
    MemWordsAt (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).mem DO_SELF ones1 := by
  intro i hi
  rw [makeInitS_mem_eq]
  exact lookupL_app_some_a (sideEntries_ones_lookup bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF u1 (unkCapOf u1) i (by rfl) hi
    (by simp only [cT_SELF, cDO_SELF]; omega))

theorem makeInitS_unk1_memWordsAt (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W))
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2))
    (ws1 : List W) (hu1 : u1 = some ws1) :
    MemWordsAt (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).mem DU_SELF ws1 := by
  subst u1
  intro i hi
  rw [makeInitS_mem_eq]
  have hcu1 : unkCapOf (some ws1) = ws1.length := by simp [unkCapOf]
  have bO1 := hfit.bO1
  have bU1 := hfit.bU1
  rw [hcu1] at bU1
  rw [hcu1]
  refine lookupL_app_some_a (sideEntries_unk_lookup bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF ws1 i hi ?_ ?_)
  · simp only [cT_SELF, cDU_SELF]; omega
  · apply lookupL_memOnes_none (base := DO_SELF) (ws := ones1) (cap := ones1.length) (a := DU_SELF + 8 * i) (by rfl) ?_
    intro j hj
    simp only [cDO_SELF, cDU_SELF] at bO1 ⊢
    omega

theorem makeInitS_ones2_memWordsAt (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W))
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2)) :
    MemWordsAt (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).mem DO_OTHER ones2 := by
  intro i hi
  have bO1 := hfit.bO1
  have bU1 := hfit.bU1
  cases u1 with
  | none =>
      rw [makeInitS_mem_eq]
      simp only [unkCapOf] at bU1
      have hnone : lookupL (sideEntries bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF (none : Option (List W)) (unkCapOf (none : Option (List W)))).2 (DO_OTHER + 8 * i) = none := by
        simp only [unkCapOf]
        exact sideEntries_none_u_none bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF 0 (DO_OTHER + 8 * i) (by rfl)
          (by simp only [cT_SELF, cDO_OTHER]; omega)
          (by intro j hj; simp only [cDO_SELF, cDU_SELF, cDO_OTHER] at bO1 bU1 ⊢; omega)
      rw [lookupL_append_left_of_none hnone]
      exact sideEntries_ones_lookup bitLen2 T_OTHER DO_OTHER ones2 ones2.length DU_OTHER u2 (unkCapOf u2) i (by rfl) hi
        (by simp only [cT_OTHER, cDO_OTHER]; omega)
  | some ws1 =>
      rw [makeInitS_mem_eq]
      have hcu : unkCapOf (some ws1) = ws1.length := by simp [unkCapOf]
      rw [hcu] at bU1
      have hnone : lookupL (sideEntries bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF (some ws1) (unkCapOf (some ws1))).2 (DO_OTHER + 8 * i) = none := by
        rw [hcu]
        exact sideEntries_none_u_some bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF ws1 (DO_OTHER + 8 * i) (by rfl)
          (by simp only [cT_SELF, cDO_OTHER]; omega)
          (by intro j hj; simp only [cDO_SELF, cDU_SELF, cDO_OTHER] at bO1 bU1 ⊢; omega)
          (by intro j hj; simp only [cDU_SELF, cDO_OTHER] at bU1 ⊢; omega)
      rw [lookupL_append_left_of_none hnone]
      exact sideEntries_ones_lookup bitLen2 T_OTHER DO_OTHER ones2 ones2.length DU_OTHER u2 (unkCapOf u2) i (by rfl) hi
        (by simp only [cT_OTHER, cDO_OTHER]; omega)

theorem makeInitS_unk2_memWordsAt (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W))
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2))
    (ws2 : List W) (hu2 : u2 = some ws2) :
    MemWordsAt (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).mem DU_OTHER ws2 := by
  subst u2
  intro i hi
  rw [makeInitS_mem_eq]
  have hcu2 : unkCapOf (some ws2) = ws2.length := by simp [unkCapOf]
  have nB1 : 1048576 + 8 * ones1.length ≤ 4194304 := by
    have h := hfit.bO1
    simpa only [cDO_SELF, cDU_SELF] using h
  have nB2 : 7340032 + 8 * ones2.length ≤ 10485760 := by
    have h := hfit.bO2
    simpa only [cDO_OTHER, cDU_OTHER] using h
  have hnone : lookupL (sideEntries bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF u1 (unkCapOf u1)).2 (DU_OTHER + 8 * i) = none := by
    cases u1 with
    | none =>
        have hcu0 : unkCapOf (none : Option (List W)) = 0 := by simp [unkCapOf]
        rw [hcu0]
        exact sideEntries_none_u_none bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF 0 (DU_OTHER + 8 * i) (by rfl)
          (by simp only [cT_SELF, cDU_OTHER]; omega)
          (by intro j hj; simp only [cDO_SELF, cDU_SELF, cDU_OTHER]; omega)
    | some ws1 =>
        have hcu1 : unkCapOf (some ws1) = ws1.length := by simp [unkCapOf]
        have nU1 : 4194304 + 8 * ws1.length ≤ 7340032 := by
          have h := hfit.bU1
          rw [hcu1] at h
          simpa only [cDU_SELF, cDO_OTHER] using h
        rw [hcu1]
        refine sideEntries_none_u_some bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF ws1 (DU_OTHER + 8 * i) (by rfl) ?_ ?_ ?_
        · simp only [cT_SELF, cDU_OTHER]; omega
        · intro j hj
          simp only [cDO_SELF, cDU_SELF, cDU_OTHER] at ⊢
          omega
        · intro j hj
          simp only [cDU_SELF, cDU_OTHER] at ⊢
          omega
  rw [lookupL_append_left_of_none hnone]
  rw [hcu2]
  exact sideEntries_unk_lookup bitLen2 T_OTHER DO_OTHER ones2 ones2.length DU_OTHER ws2 i hi
    (by simp only [cT_OTHER, cDU_OTHER]; omega)
    (by apply lookupL_memOnes_none (base := DO_OTHER) (ws := ones2) (cap := ones2.length) (a := DU_OTHER + 8 * i) (by rfl) ?_; intro j hj; simp only [cDO_OTHER, cDU_OTHER] at nB2 ⊢; omega)

end MirAlloc
