import MirAllocReplTop
import MirAllocAndInitLemmas
import MirAllocCheck
import MirAllocAndLoopMem

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc


theorem key_mem_map {l : List (Nat × Nat)} {a : Nat} (h : a ∈ l.map Prod.fst) :
    ∃ p, p ∈ l ∧ p.1 = a := by
  rcases List.mem_map.mp h with ⟨p, hp, hpa⟩
  exact ⟨p, hp, hpa⟩

theorem key_of_mem_map {l : List (Nat × Nat)} {p : Nat × Nat} (h : p ∈ l) :
    p.1 ∈ l.map Prod.fst :=
  List.mem_map.mpr ⟨p, h, rfl⟩

theorem heapAccountingProp_dropSum (s0 s sd : MState) (frL : List (Nat × Nat)) (ex bb : List Nat)
    (ha0 : heapAccountingProp s0 s) (hinv_s : HeapInv s)
    (hds : DropSum s sd frL ex bb) : heapAccountingProp s0 sd := by
  obtain ⟨hnd_l, hnd_al, hnd_fl, hfl_not_l, hl_sub, hl_s0, hal_sub⟩ := ha0
  have hstep6 : ∀ p, p ∈ s.live ∨ p ∈ s.freeLog → p ∈ sd.live ∨ p ∈ sd.freeLog := by
    intro p hp
    rcases hp with hpl | hpfl
    · by_cases hf : ∃ q, q ∈ frL ∧ q.1 = p.1
      · obtain ⟨q, hq, hqp⟩ := hf
        have hqs := hds.freed_sub q hq
        have hpq : p = q := live_base_pair_inj hinv_s p q hpl hqs (by exact hqp.symm)
        subst hpq
        apply Or.inr
        rw [hds.flog_eq]
        exact List.mem_append_right _ hq
      · apply Or.inl
        apply (hds.live_iff p).mpr
        refine ⟨hpl, ?_⟩
        intro q hq heq
        exact hf ⟨q, hq, heq.symm⟩
    · apply Or.inr
      rw [hds.flog_eq]
      exact List.mem_append_left _ hpfl
  unfold heapAccountingProp
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · have hsub : (sd.live.map Prod.fst).Sublist (s.live.map Prod.fst) :=
      List.Sublist.map Prod.fst hds.live_sub
    exact List.Sublist.nodup hsub hnd_l
  · rw [hds.alog_eq]; exact hnd_al
  · rw [hds.flog_eq, List.map_append, List.nodup_append]
    refine ⟨hnd_fl, hds.fl_keys_nodup, ?_⟩
    intro a ha b hb hab
    obtain ⟨ra, hra, hraeq⟩ := key_mem_map ha
    obtain ⟨rb, hrb, hrbeq⟩ := key_mem_map hb
    have hfl := hfl_not_l ra hra
    have hqs : rb ∈ s.live := hds.freed_sub rb hrb
    have hmem : rb.1 ∈ s.live.map Prod.fst := key_of_mem_map hqs
    have heq : rb.1 = ra.1 := by omega
    rw [heq] at hmem
    exact hfl hmem
  · intro p hp hmem
    rw [hds.flog_eq] at hp
    rcases List.mem_append.mp hp with hp1 | hp2
    · apply hfl_not_l p hp1
      obtain ⟨q, hq, hqp⟩ := key_mem_map hmem
      have hq_s := ((hds.live_iff q).mp hq).1
      have hqk : q.1 ∈ s.live.map Prod.fst := key_of_mem_map hq_s
      rw [hqp] at hqk
      exact hqk
    · obtain ⟨q, hq, hqp⟩ := key_mem_map hmem
      have hne := ((hds.live_iff q).mp hq).2 p hp2
      exact hne (by rw [hqp])
  · intro p hp
    have hp_s := ((hds.live_iff p).mp hp).1
    rw [hds.alog_eq]
    exact hl_sub p hp_s
  · intro p hp
    exact hstep6 p (hl_s0 p hp)
  · intro p hp
    rw [hds.alog_eq] at hp
    exact hstep6 p (hal_sub p hp)

theorem heapAccountingProp_init (s0 : MState)
    (hal0 : s0.allocLog = []) (hfl0 : s0.freeLog = [])
    (hndl : (s0.live.map Prod.fst).Nodup) : heapAccountingProp s0 s0 := by
  unfold heapAccountingProp
  refine ⟨hndl, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · simp [hal0]
  · simp [hfl0]
  · intro p hp; simp [hfl0] at hp
  · intro p hp; exact Or.inl hp
  · intro p hp; exact Or.inl hp
  · intro p hp; simp [hal0] at hp

theorem makeInitS_allocFree_eq (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W)) :
    (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).allocLog = [] ∧
    (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).freeLog = [] := by
  constructor <;> rfl

theorem makeInitS_live_base_bounds (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W))
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2)) :
    ∀ p, p ∈ (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).live →
      DO_SELF ≤ p.1 ∧ p.1 < HEAP_LO ∧ p.1 ≠ T_SELF := by
  intro p hp
  have bO1 := hfit.bO1
  have bU1 := hfit.bU1
  have bO2 := hfit.bO2
  have bU2 := hfit.bU2
  rcases makeInitS_live_four bitLen1 ones1 u1 bitLen2 ones2 u2 p hp with
    ⟨he, hpos⟩ | ⟨he, hpos⟩ | ⟨he, hpos⟩ | ⟨he, hpos⟩ <;> subst p <;> simp only [Prod.fst] <;>
    simp only [cDO_SELF, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO, cT_SELF] at bO1 bU1 bO2 bU2 ⊢ <;>
    simp only [unkCapOf] at bU1 bU2 <;> omega

theorem makeInitS_live_map_nodup (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W))
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2)) :
    ((makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).live.map Prod.fst).Nodup := by
  have bO1 := hfit.bO1
  have bU1 := hfit.bU1
  have bO2 := hfit.bO2
  have bU2 := hfit.bU2
  simp only [cDO_SELF, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO] at bO1 bU1 bO2 bU2
  cases u1 <;> cases u2 <;>
    by_cases h1 : ones1.length = 0 <;> by_cases h3 : ones2.length = 0 <;>
    simp_all [makeInitS, sideEntries, unkCapOf, List.nodup_append, List.map_append, List.nodup_cons,
              cDO_SELF, cDU_SELF, cDO_OTHER, cDU_OTHER, cHEAP_LO] <;>
    grind (gen := 100)

theorem makeInitS_heapAccounting (bitLen1 : Nat) (ones1 : List W) (u1 : Option (List W))
    (bitLen2 : Nat) (ones2 : List W) (u2 : Option (List W))
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2)) :
    heapAccountingProp (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) := by
  obtain ⟨ha, hf⟩ := makeInitS_allocFree_eq bitLen1 ones1 u1 bitLen2 ones2 u2
  exact heapAccountingProp_init _ ha hf (makeInitS_live_map_nodup bitLen1 ones1 u1 bitLen2 ones2 u2 hfit)

theorem heapAccountingProp_addBlock (s0 s : MState) (b sz : Nat)
    (ha0 : heapAccountingProp s0 s)
    (hnb_l : b ∉ s.live.map Prod.fst) (hnb_a : b ∉ s.allocLog.map Prod.fst)
    (hnb_f : b ∉ s.freeLog.map Prod.fst) :
    heapAccountingProp s0 { s with live := (b, sz) :: s.live, allocLog := s.allocLog ++ [(b, sz)] } := by
  obtain ⟨hnd_l, hnd_al, hnd_fl, hfl_not_l, hl_sub, hl_s0, hal_sub⟩ := ha0
  unfold heapAccountingProp
  simp only
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [List.map_cons, List.nodup_cons]
    exact ⟨hnb_l, hnd_l⟩
  · rw [List.map_append, List.nodup_append]
    refine ⟨hnd_al, by simp, ?_⟩
    intro a ha x hx hax
    have hxb : x = b := by simpa using hx
    have hab : a = b := by rw [hax, hxb]
    apply hnb_a
    rw [← hab]
    exact ha
  · exact hnd_fl
  · intro p hp hmem
    simp only [List.map_cons, List.mem_cons] at hmem
    rcases hmem with he | hm
    · apply hnb_f
      rw [← he]
      exact key_of_mem_map hp
    · exact hfl_not_l p hp hm
  · intro p hp
    simp only [List.mem_cons] at hp
    rcases hp with he | hm
    · apply Or.inr
      simp only [List.mem_append, List.mem_singleton]
      exact Or.inr (by rw [he])
    · rcases hl_sub p hm with h0 | ha1
      · exact Or.inl h0
      · exact Or.inr (List.mem_append_left _ ha1)
  · intro p hp
    rcases hl_s0 p hp with hm | hf1
    · exact Or.inl (List.mem_cons_of_mem _ hm)
    · exact Or.inr (by simpa using hf1)
  · intro p hp
    rw [List.mem_append, List.mem_singleton] at hp
    rcases hp with ha1 | he
    · rcases hal_sub p ha1 with hm | hf1
      · exact Or.inl (List.mem_cons_of_mem _ hm)
      · exact Or.inr (by simpa using hf1)
    · subst he
      exact Or.inl (by simp)

theorem wordsWList_of_mem (mem : List (Nat × MVal)) (ws : List W) (base : Nat)
    (h : ∀ i, i < ws.length → lookupL mem (base + 8 * i) = some (MVal.u (nthW ws i))) :
    wordsWList mem base ws.length = some ws := by
  induction ws generalizing base with
  | nil => simp [wordsWList]
  | cons w ws ih =>
      have h0 := h 0 (by simp)
      have h0' : lookupL mem base = some (.u w) := by
        simpa [nthW] using h0
      have hs : ∀ i, i < ws.length → lookupL mem ((base + 8) + 8 * i) = some (MVal.u (nthW ws i)) := by
        intro i hi
        have hi' := h (i + 1) (by simp; omega)
        have ha : base + 8 * (i + 1) = (base + 8) + 8 * i := by omega
        rw [ha] at hi'
        rw [hi']
        have hn : nthW (w :: ws) (i + 1) = nthW ws i := nthW_csucc w ws i
        rw [hn]
      have hrec := ih (base + 8) hs
      rw [List.length_cons, wordsWList, h0', hrec]

theorem bitvec_beq_zero_iff (w : W) : (w == BitVec.ofNat 64 0) = true ↔ w = BitVec.ofNat 64 0 := by
  exact beq_iff_eq

theorem list_all_zero_iff (xs : List W) :
    xs.all (fun w => w == BitVec.ofNat 64 0) = true ↔
      ∀ i, i < xs.length → nthW xs i = BitVec.ofNat 64 0 := by
  induction xs with
  | nil =>
      constructor
      · intro _ i hi; simp at hi
      · intro _; simp
  | cons x xs ih =>
      rw [List.all_cons, Bool.and_eq_true]
      constructor
      · rintro ⟨hx, hrest⟩ i hi
        cases i with
        | zero =>
            have hx0 := bitvec_beq_zero_iff x |>.mp hx
            simpa [nthW] using hx0
        | succ j =>
            rw [nthW_csucc]
            apply (ih.mp hrest) j
            simpa using hi
      · intro hall
        constructor
        · apply (bitvec_beq_zero_iff x).mpr
          have h := hall 0 (by simp)
          simpa [nthW] using h
        · apply ih.mpr
          intro i hi
          have h := hall (i + 1) (by simp; omega)
          rwa [nthW_csucc] at h

theorem exists_first_nonzero (xs : List W)
    (hnot : ¬ (xs.all (fun w => w == BitVec.ofNat 64 0) = true)) :
    ∃ j0, j0 < xs.length ∧ nthW xs j0 ≠ BitVec.ofNat 64 0 ∧
      ∀ i, i < j0 → nthW xs i = BitVec.ofNat 64 0 := by
  induction xs with
  | nil =>
      exfalso
      apply hnot
      rfl
  | cons x xs ih =>
      by_cases hx : x = BitVec.ofNat 64 0
      · have hrest : ¬ (xs.all (fun w => w == BitVec.ofNat 64 0) = true) := by
          intro ht
          apply hnot
          rw [List.all_cons, ht, hx]
          simp
        obtain ⟨j0, hj0, hval, hpre⟩ := ih hrest
        refine ⟨j0 + 1, by simp; omega, ?_, ?_⟩
        · rw [nthW_csucc]
          exact hval
        · intro i hi
          cases i with
          | zero => simpa [nthW] using hx
          | succ k =>
              rw [nthW_csucc]
              exact hpre k (by omega)
      · refine ⟨0, by simp, ?_, ?_⟩
        · simpa [nthW] using hx
        · intro i hi; omega

theorem vecInfo_vecValA (b c l : Nat) (hc : c < 18446744073709551616) (hl : l < 18446744073709551616) :
    vecInfo (vecValA b c l) = some (b, c, l) := by
  simp [vecInfo, vecValA, bv64_toNat_ofNat_lt c hc, bv64_toNat_ofNat_lt l hl]

theorem optU64Nat_ofNat (b : Nat) (hb : b < 18446744073709551616) :
    optU64Nat (some (MVal.u (BitVec.ofNat 64 b))) = some b := by
  simp [optU64Nat, bv64_toNat_ofNat_lt b hb]

theorem optVecInfo_none : optVecInfo (some (MVal.opt none)) = some none := by
  rfl

theorem optVecInfo_some_vec (b c l : Nat) (hc : c < 18446744073709551616) (hl : l < 18446744073709551616) :
    optVecInfo (some (MVal.opt (some (vecValA b c l)))) = some (some (b, c, l)) := by
  simp [optVecInfo, vecInfo_vecValA b c l hc hl]


theorem triFlat_of_hdr_none (mem : List (Nat × MVal)) (tAddr bitLen onesB onesC onesL : Nat)
    (hbl : bitLen < 18446744073709551616) (hoc : onesC < 18446744073709551616)
    (hol : onesL < 18446744073709551616)
    (hmem : lookupL mem tAddr = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA onesB onesC onesL, MVal.opt none])) :
    triFlat mem tAddr = some ([bitLen, onesB, onesC, onesL] ++ [0, 0, 0, 0]) := by
  simp [triFlat, hmem, optU64Nat_ofNat bitLen hbl, vecInfo_vecValA onesB onesC onesL hoc hol,
        optVecInfo_none, uoFlat]

theorem triFlat_of_hdr_some (mem : List (Nat × MVal)) (tAddr bitLen onesB onesC onesL uB uC uL : Nat)
    (hbl : bitLen < 18446744073709551616) (hoc : onesC < 18446744073709551616)
    (hol : onesL < 18446744073709551616) (huc : uC < 18446744073709551616)
    (hul : uL < 18446744073709551616)
    (hmem : lookupL mem tAddr = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA onesB onesC onesL, MVal.opt (some (vecValA uB uC uL))])) :
    triFlat mem tAddr = some ([bitLen, onesB, onesC, onesL] ++ [1, uB, uC, uL]) := by
  simp [triFlat, hmem, optU64Nat_ofNat bitLen hbl, vecInfo_vecValA onesB onesC onesL hoc hol,
        optVecInfo_some_vec uB uC uL huc hul, uoFlat]

theorem wordsWList_eq_of_memWordsAt (mem : List (Nat × MVal)) (base : Nat) (ws : List W)
    (h : MemWordsAt mem base ws) :
    wordsWList mem base ws.length = some ws := by
  apply wordsWList_of_mem
  intro i hi
  exact h i hi


theorem alignUp_heap_lo : alignUp HEAP_LO 8 = HEAP_LO := by
  decide

theorem onesMemAt_end_memWordsAt {mem : List (Nat × MVal)} {base n : Nat} {wsOut ws1 : List W}
    (hM : OnesMemAt mem base n n wsOut ws1) (hlen : wsOut.length = n) :
    MemWordsAt mem base wsOut := by
  intro i hi
  have hin : i < n := by rw [← hlen]; exact hi
  have hm := hM i hin
  rw [ite_eq_left hin] at hm
  exact hm

theorem frame_word_ne_of_ivl {s : MState} {bbAll : List Nat} {aLo aHi a : Nat}
    (hiv : aLo ≤ a ∧ a < aHi)
    (hsep : ∀ q, q ∈ s.live → q.1 ∈ bbAll → q.1 + q.2 ≤ aLo ∨ aHi ≤ q.1) :
    ∀ q, q ∈ s.live → q.1 ∈ bbAll → ∀ j, j < q.2 / 8 → a ≠ q.1 + 8 * j := by
  intro q hq hqb j hj
  have hs := hsep q hq hqb
  omega

end MirAlloc

