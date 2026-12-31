import MirAllocAndDropAllocLemmas
import MirAllocCheck

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def unkCapOf (u : Option (List W)) : Nat :=
  match u with
  | some ws => ws.length
  | none => 0

def uoTriOf (unkBase unkCap : Nat) (u : Option (List W)) : Option (Nat × Nat × Nat) :=
  match u with
  | none => none
  | some ws => some (unkBase, unkCap, ws.length)

theorem lookupL_append_none_a (l1 l2 : List (Nat × MVal)) (a : Nat)
    (h1 : lookupL l1 a = none) (h2 : lookupL l2 a = none) :
    lookupL (l1 ++ l2) a = none := by
  induction l1 with
  | nil => simpa using h2
  | cons hd rest ih =>
      obtain ⟨k, v⟩ := hd
      by_cases hk : k = a
      · subst k
        simp [lookupL] at h1
      · simp only [List.cons_append, lookupL, hk, ↓reduceIte] at h1 ⊢
        exact ih h1

theorem lookupL_cons_ne_a (k a : Nat) (v : MVal) (l : List (Nat × MVal)) (h : k ≠ a) :
    lookupL ((k, v) :: l) a = lookupL l a := by
  simp [lookupL, h]

theorem lookupL_side_words_none (base cap : Nat) (ws : List W) (a : Nat)
    (ha : ∀ i : Nat, a ≠ base + 8 * i) :
    lookupL (if cap = 0 then [] else wordsAt base ws ++ undefWordsRange base ws.length cap) a = none := by
  by_cases hc : cap = 0
  · simp [hc, lookupL]
  · simp only [hc, ↓reduceIte]
    apply lookupL_append_none_a
    · apply lookupL_wordsAt_not_mem
      intro i hi
      exact ha i
    · unfold undefWordsRange
      apply lookupL_uninitWordsFrom_none
      intro i hi
      have hne := ha (ws.length + i)
      omega

theorem sideEntries_mem_none_of_outside (bitLen triAddr onesBase : Nat) (onesWs : List W) (onesCap : Nat)
    (unkBase : Nat) (unkWs : Option (List W)) (unkCap : Nat) (a : Nat)
    (htri : a ≠ triAddr) (ho : ∀ i : Nat, a ≠ onesBase + 8 * i)
    (hu : ∀ i : Nat, a ≠ unkBase + 8 * i) :
    lookupL (sideEntries bitLen triAddr onesBase onesWs onesCap unkBase unkWs unkCap).2 a = none := by
  have hu' : ∀ i : Nat, a ≠ unkBase + 8 * i := hu
  cases unkWs with
  | none =>
      dsimp only [sideEntries]
      rw [lookupL_cons_ne_a triAddr a _ _ (Ne.symm htri)]
      exact lookupL_append_none_a _ _ _ (lookupL_side_words_none onesBase onesCap onesWs a ho) (by simp [lookupL])
  | some ws =>
      dsimp only [sideEntries]
      rw [lookupL_cons_ne_a triAddr a _ _ (Ne.symm htri)]
      apply lookupL_append_none_a
      · exact lookupL_side_words_none onesBase onesCap onesWs a ho
      · by_cases hc : unkCap = 0
        · simp [hc, lookupL]
        · simp only [hc, ↓reduceIte]
          apply lookupL_append_none_a
          · apply lookupL_wordsAt_not_mem
            intro i hi
            exact hu' i
          · unfold undefWordsRange
            apply lookupL_uninitWordsFrom_none
            intro i hi
            have hne := hu' (ws.length + i)
            omega

theorem lookupL_side_tri (bitLen triAddr onesBase : Nat) (onesWs : List W) (onesCap : Nat)
    (unkBase : Nat) (unkWs : Option (List W)) (unkCap : Nat) :
    lookupL (sideEntries bitLen triAddr onesBase onesWs onesCap unkBase unkWs unkCap).2 triAddr =
      some (triValA bitLen onesBase onesCap onesWs.length (uoTriOf unkBase unkCap unkWs)) := by
  cases unkWs <;> simp [sideEntries, lookupL, uoTriOf]

theorem makeInitS_mem_eq (bitLen1 : Nat) (ones1 : List W) (unk1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (unk2 : Option (List W)) :
    (makeInitS bitLen1 ones1 unk1 bitLen2 ones2 unk2).mem =
      (sideEntries bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF unk1 (unkCapOf unk1)).2 ++
      (sideEntries bitLen2 T_OTHER DO_OTHER ones2 ones2.length DU_OTHER unk2 (unkCapOf unk2)).2 := by
  cases unk1 <;> cases unk2 <;> simp [makeInitS, sideEntries, unkCapOf]

theorem makeInitS_live_eq (bitLen1 : Nat) (ones1 : List W) (unk1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (unk2 : Option (List W)) :
    (makeInitS bitLen1 ones1 unk1 bitLen2 ones2 unk2).live =
      (sideEntries bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF unk1 (unkCapOf unk1)).1 ++
      (sideEntries bitLen2 T_OTHER DO_OTHER ones2 ones2.length DU_OTHER unk2 (unkCapOf unk2)).1 := by
  cases unk1 <;> cases unk2 <;> simp [makeInitS, sideEntries, unkCapOf]

theorem makeInitS_lookup_self (bitLen1 : Nat) (ones1 : List W) (unk1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (unk2 : Option (List W)) :
    lookupL (makeInitS bitLen1 ones1 unk1 bitLen2 ones2 unk2).mem T_SELF =
      some (triValA bitLen1 DO_SELF ones1.length ones1.length (uoTriOf DU_SELF (unkCapOf unk1) unk1)) := by
  rw [makeInitS_mem_eq]
  apply lookupL_app_some_a
  exact lookupL_side_tri bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF unk1 (unkCapOf unk1)

theorem makeInitS_lookup_other (bitLen1 : Nat) (ones1 : List W) (unk1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (unk2 : Option (List W)) :
    lookupL (makeInitS bitLen1 ones1 unk1 bitLen2 ones2 unk2).mem T_OTHER =
      some (triValA bitLen2 DO_OTHER ones2.length ones2.length (uoTriOf DU_OTHER (unkCapOf unk2) unk2)) := by
  have hnone1 : lookupL (sideEntries bitLen1 T_SELF DO_SELF ones1 ones1.length DU_SELF unk1 (unkCapOf unk1)).2 T_OTHER = none := by
    apply sideEntries_mem_none_of_outside
    · unfold T_SELF T_OTHER; omega
    · intro i; unfold T_OTHER DO_SELF; omega
    · intro i; unfold T_OTHER DU_SELF; omega
  rw [makeInitS_mem_eq, lookupL_append_left_of_none hnone1]
  exact lookupL_side_tri bitLen2 T_OTHER DO_OTHER ones2 ones2.length DU_OTHER unk2 (unkCapOf unk2)

theorem nodup_map_filter_of_nodup_map {α β : Type _} (f : α → β) (q : α → Bool) (l : List α)
    (h : (l.map f).Nodup) : ((l.filter q).map f).Nodup := by
  induction l with
  | nil => simp
  | cons a rest ih =>
      have hfull : ((a :: rest).map f) = f a :: rest.map f := by simp
      rw [hfull, List.nodup_cons] at h
      by_cases hq : q a
      · have hfilt : ((a :: rest).filter q).map f = f a :: (rest.filter q).map f := by simp [hq]
        rw [hfilt, List.nodup_cons]
        obtain ⟨hnot, hnd⟩ := h
        refine ⟨?_, ih hnd⟩
        intro hm
        obtain ⟨x, hx, heq⟩ := List.mem_map.mp hm
        have hxl : x ∈ rest := (List.mem_filter.mp hx).1
        exact hnot (List.mem_map.mpr ⟨x, hxl, heq⟩)
      · have hfilt : (a :: rest).filter q = rest.filter q := by simp [hq]
        rw [hfilt]
        apply ih
        exact h.2

theorem nodup_map_append_singleton {α β : Type _} (f : α → β) (l : List α) (v : α)
    (hnd : (l.map f).Nodup) (hnot : f v ∉ l.map f) : ((l ++ [v]).map f).Nodup := by
  rw [List.map_append, List.nodup_append]
  refine ⟨hnd, by simp, ?_⟩
  intro a ha b hb
  have hbeq : b = f v := by simpa using hb
  rw [hbeq]
  intro heq
  rw [heq] at ha
  exact hnot ha

theorem nodup_map_cons_of_not_mem {α β : Type _} (f : α → β) (l : List α) (v : α)
    (hnd : (l.map f).Nodup) (hnot : f v ∉ l.map f) : ((v :: l).map f).Nodup := by
  simp only [List.map_cons, List.nodup_cons]
  exact ⟨hnot, hnd⟩

theorem live_base_pair_inj (hinv : HeapInv s) (p q : Nat × Nat)
    (hp : p ∈ s.live) (hq : q ∈ s.live) (hb : p.1 = q.1) : p = q := by
  by_contra hne
  have hd := hinv.live_disj p hp q hq hne
  have hbds1 := (hinv.live_pos_bounds p hp).1
  have hbds2 := (hinv.live_pos_bounds q hq).1
  cases hd with
  | inl h => omega
  | inr h => omega

theorem cT_SELF : T_SELF = 65536 := by decide
theorem cT_OTHER : T_OTHER = 131072 := by decide
theorem cDO_SELF : DO_SELF = 1048576 := by decide
theorem cDU_SELF : DU_SELF = 4194304 := by decide
theorem cDO_OTHER : DO_OTHER = 7340032 := by decide
theorem cDU_OTHER : DU_OTHER = 10485760 := by decide
theorem cHEAP_LO : HEAP_LO = 4294967296 := by decide
theorem cHEAP_MIN : HEAP_MIN_ADDR = 65536 := by decide

structure InitFitOk (nO1 nU1 nO2 nU2 : Nat) : Prop where
  bO1 : DO_SELF + 8 * nO1 ≤ DU_SELF
  bU1 : DU_SELF + 8 * nU1 ≤ DO_OTHER
  bO2 : DO_OTHER + 8 * nO2 ≤ DU_OTHER
  bU2 : DU_OTHER + 8 * nU2 ≤ HEAP_LO

theorem sideEntries_live_mem_spec (bitLen triAddr onesBase : Nat) (onesWs : List W) (onesCap : Nat)
    (unkBase : Nat) (unkWs : Option (List W)) (unkCap : Nat) (p : Nat × Nat) :
    p ∈ (sideEntries bitLen triAddr onesBase onesWs onesCap unkBase unkWs unkCap).1 ↔
      (onesCap ≠ 0 ∧ p = (onesBase, onesCap * 8)) ∨
      (∃ ws, unkWs = some ws ∧ unkCap ≠ 0 ∧ p = (unkBase, unkCap * 8)) := by
  cases unkWs with
  | none =>
      by_cases h1 : onesCap = 0 <;> simp [sideEntries, h1]
  | some uws =>
      by_cases h1 : onesCap = 0 <;> by_cases h2 : unkCap = 0 <;>
        simp [sideEntries, h1, h2, and_assoc]

theorem makeInitS_live_four (bitLen1 : Nat) (ones1 : List W) (unk1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (unk2 : Option (List W)) (r : Nat × Nat)
    (hr : r ∈ (makeInitS bitLen1 ones1 unk1 bitLen2 ones2 unk2).live) :
    (r = (DO_SELF, ones1.length * 8) ∧ 0 < ones1.length) ∨
    (r = (DU_SELF, (unkCapOf unk1) * 8) ∧ 0 < unkCapOf unk1) ∨
    (r = (DO_OTHER, ones2.length * 8) ∧ 0 < ones2.length) ∨
    (r = (DU_OTHER, (unkCapOf unk2) * 8) ∧ 0 < unkCapOf unk2) := by
  rw [makeInitS_live_eq] at hr
  rcases List.mem_append.mp hr with h1 | h2
  · rw [sideEntries_live_mem_spec] at h1
    rcases h1 with h | h
    · exact Or.inl ⟨h.2, by have := h.1; omega⟩
    · obtain ⟨_, _, hc, heq⟩ := h
      exact Or.inr (Or.inl ⟨heq, by omega⟩)
  · rw [sideEntries_live_mem_spec] at h2
    rcases h2 with h | h
    · exact Or.inr (Or.inr (Or.inl ⟨h.2, by have := h.1; omega⟩))
    · obtain ⟨_, _, hc, heq⟩ := h
      exact Or.inr (Or.inr (Or.inr ⟨heq, by omega⟩))

theorem makeInitS_heapInv (bitLen1 : Nat) (ones1 : List W) (unk1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (unk2 : Option (List W))
    (hfit : InitFitOk ones1.length (unkCapOf unk1) ones2.length (unkCapOf unk2)) :
    HeapInv (makeInitS bitLen1 ones1 unk1 bitLen2 ones2 unk2) := by
  obtain ⟨bO1, bU1, bO2, bU2⟩ := hfit
  have hnp : (makeInitS bitLen1 ones1 unk1 bitLen2 ones2 unk2).nextPtr = 4294967296 := by simp [makeInitS, HEAP_LO]
  constructor
  · rw [hnp, cHEAP_LO]
  · intro p hp
    rcases makeInitS_live_four bitLen1 ones1 unk1 bitLen2 ones2 unk2 p hp with
      ⟨he, hpos⟩ | ⟨he, hpos⟩ | ⟨he, hpos⟩ | ⟨he, hpos⟩ <;> subst p <;> dsimp only
    all_goals
      simp only [cHEAP_MIN, cDO_SELF, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO, hnp] at bO1 bU1 bO2 bU2 ⊢
      omega
  · intro p hp q hq hne
    rcases makeInitS_live_four bitLen1 ones1 unk1 bitLen2 ones2 unk2 p hp with
      ⟨ep, hp_pos⟩ | ⟨ep, hp_pos⟩ | ⟨ep, hp_pos⟩ | ⟨ep, hp_pos⟩ <;>
      rcases makeInitS_live_four bitLen1 ones1 unk1 bitLen2 ones2 unk2 q hq with
      ⟨eq, hq_pos⟩ | ⟨eq, hq_pos⟩ | ⟨eq, hq_pos⟩ | ⟨eq, hq_pos⟩ <;>
      subst p <;> subst q <;> dsimp only at hne ⊢ <;>
      simp [cDO_SELF, cDU_SELF, cDO_OTHER, cDU_OTHER] at * <;> omega
  · intro p hp
    have hpz : p ∈ ([] : List (Nat × Nat)) := hp
    simp at hpz
  · intro p hp
    have hpz : p ∈ ([] : List (Nat × Nat)) := hp
    simp at hpz

end MirAlloc
