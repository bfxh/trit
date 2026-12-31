import MirAllocHeapAcct
import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def expOnesAnd (c : CaseInput) : List W :=
  (refLoopGo false c.ones1 c.unk1 c.ones2 c.unk2 c.bitLen1 (specLastMask c.bitLen1) c.algTag (bothBinB c.unk1 c.unk2) 0 c.ones1.length).1

def expUnkAnd (c : CaseInput) : Option (List W) :=
  let pushed := (refLoopGo false c.ones1 c.unk1 c.ones2 c.unk2 c.bitLen1 (specLastMask c.bitLen1) c.algTag (bothBinB c.unk1 c.unk2) 0 c.ones1.length).2
  if pushed.all (fun w => w == 0#64) then none else some pushed

theorem refLoopGo_snd_true (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag w k : Nat) :
    (refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag true w k).2 = [] := by
  induction k generalizing w with
  | zero => simp [refLoopGo]
  | succ j ih =>
      rw [refLoopGo_cons_add (bothBin := true) (w := w) (k := j)]
      simpa using ih (w + 1)

theorem refAssignSpec_and_eq (isOr : Bool) (hOr : isOr = false) (c : CaseInput) (hbl : c.bitLen1 = c.bitLen2) :
    refAssignSpec isOr c.ones1 c.unk1 c.ones2 c.unk2 c.bitLen1 c.bitLen2 c.algTag =
      .ok (expOnesAnd c) (expUnkAnd c) := by
  rw [hOr, ← hbl]
  cases h1 : c.unk1 <;> cases h2 : c.unk2 <;>
    simp [refAssignSpec, expOnesAnd, expUnkAnd, bothBinB, h1, h2, hbl, refLoopGo_snd_true]

theorem runGoodOn_and_of_okFields (c : CaseInput) (hOr : c.isOr = false) (hbl : c.bitLen1 = c.bitLen2)
    (rv : MVal) (sFin : MState)
    (hok : okFieldsProp rv sFin (s0Of c) c (expOnesAnd c) (expUnkAnd c)) :
    RunGoodOn c (.ok rv sFin) := by
  simpa only [RunGoodOn, refAssignSpec_and_eq c.isOr hOr c hbl] using hok

theorem bothBinB_none_none : bothBinB none none = true := by rfl

theorem bothBinB_eq_true_iff (u1 u2 : Option (List W)) :
    bothBinB u1 u2 = true ↔ (u1 = none ∧ u2 = none) := by
  cases u1 <;> cases u2 <;> simp [bothBinB]

theorem makeInitS_ones1_live_mem (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W))
    (hpos : 0 < ones1.length) :
    (DO_SELF, ones1.length * 8) ∈ (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).live := by
  rw [makeInitS_live_eq]
  apply List.mem_append_left
  rw [sideEntries_live_mem_spec]
  exact Or.inl ⟨by omega, rfl⟩

theorem makeInitS_ones2_live_mem (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W))
    (hpos : 0 < ones2.length) :
    (DO_OTHER, ones2.length * 8) ∈ (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).live := by
  rw [makeInitS_live_eq]
  apply List.mem_append_right
  rw [sideEntries_live_mem_spec]
  exact Or.inl ⟨by omega, rfl⟩

theorem makeInitS_unk1_live_mem (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W)) (ws1 : List W) (hu1 : u1 = some ws1)
    (hpos : 0 < ws1.length) :
    (DU_SELF, ws1.length * 8) ∈ (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).live := by
  subst u1
  rw [makeInitS_live_eq]
  apply List.mem_append_left
  rw [sideEntries_live_mem_spec]
  refine Or.inr ⟨ws1, rfl, ?_, ?_⟩
  · simp only [unkCapOf]; omega
  · simp only [unkCapOf]

theorem makeInitS_unk2_live_mem (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W)) (ws2 : List W) (hu2 : u2 = some ws2)
    (hpos : 0 < ws2.length) :
    (DU_OTHER, ws2.length * 8) ∈ (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).live := by
  subst u2
  rw [makeInitS_live_eq]
  apply List.mem_append_right
  rw [sideEntries_live_mem_spec]
  refine Or.inr ⟨ws2, rfl, ?_, ?_⟩
  · simp only [unkCapOf]; omega
  · simp only [unkCapOf]

theorem makeInitS_tself_not_live_word (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W)) :
    ∀ uB cap, (uB, cap * 8) ∈ (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).live →
      ∀ i : Nat, T_SELF ≠ uB + 8 * i := by
  intro uB cap hmem i
  rcases makeInitS_live_four bitLen1 ones1 u1 bitLen2 ones2 u2 (uB, cap * 8) hmem with
    ⟨he, hpos⟩ | ⟨he, hpos⟩ | ⟨he, hpos⟩ | ⟨he, hpos⟩ <;>
    have he1 := congrArg Prod.fst he <;> simp only [Prod.fst] at he1 <;>
    simp only [cT_SELF, cDO_SELF, cDU_SELF, cDO_OTHER, cDU_OTHER] at he1 ⊢ <;> omega

theorem evalFn_and_entry_eq (f : Nat) (s : MState) (algTag : Nat) :
    evalFn PROG f FID_AND s (makeArgs algTag) =
      evalBlocks PROG f AND_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] s 0 initUw := by
  rfl

theorem wordsWList_congr (m1 m2 : List (Nat × MVal)) (base n : Nat)
    (h : ∀ i, i < n → lookupL m1 (base + 8 * i) = lookupL m2 (base + 8 * i)) :
    wordsWList m1 base n = wordsWList m2 base n := by
  induction n generalizing base with
  | zero => simp [wordsWList]
  | succ k ih =>
      have h0 : lookupL m1 base = lookupL m2 base := by simpa using h 0 (by omega)
      have hk : wordsWList m1 (base + 8) k = wordsWList m2 (base + 8) k := by
        apply ih
        intro i hi
        have h' := h (i + 1) (by omega)
        have ha : base + 8 * (i + 1) = (base + 8) + 8 * i := by omega
        rw [ha] at h'
        exact h'
      rw [wordsWList, wordsWList, h0, hk]

theorem otherLive_in_s0 (c : CaseInput) :
    ∀ p, p ∈ otherLiveListOf c → p ∈ (s0Of c).live := by
  intro p hp
  unfold otherLiveListOf at hp
  dsimp only at hp
  unfold s0Of makeInitS
  apply List.mem_append_right
  exact hp

theorem makeInitS_ones1_wordsWList (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W)) :
    wordsWList (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).mem DO_SELF ones1.length = some ones1 := by
  have hm := makeInitS_ones1_memWordsAt bitLen1 ones1 u1 bitLen2 ones2 u2
  have hw := wordsWList_of_mem _ ones1 DO_SELF (by intro i hi; exact hm i hi)
  exact hw

theorem otherLiveProp_of_acct {sFin : MState} {c : CaseInput} {badB : List Nat}
    (hacct : heapAccountingProp (s0Of c) sFin) (hfl_bad : ∀ q, q ∈ sFin.freeLog → q.1 ∈ badB)
    (h_other : ∀ p, p ∈ otherLiveListOf c → p.1 ∉ badB) :
    otherLiveProp sFin c := by
  obtain ⟨h1, h2, h3, h4, h5, h6, h7⟩ := hacct
  intro p hp
  have hp0 : p ∈ (s0Of c).live := otherLive_in_s0 c p hp
  rcases h6 p hp0 with hl | hf
  · exact hl
  · exact (h_other p hp (hfl_bad p hf)).elim

end MirAlloc
