import MirAllocAndInitLemmas
import MirAllocUDropField

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem applyStore_live_eq (s : MState) (locs : List (Nat × MVal)) (p : PPlace) (nv : MVal)
    (l' : List (Nat × MVal)) (s' : MState) (h : applyStore s locs p nv = some (l', s')) : s'.live = s.live := by
  unfold applyStore storeAtRef at h
  grind (gen := 100)

theorem freeVecVal_live_sub (s : MState) (v : MVal) (s1 : MState) (h : freeVecVal s v = some s1) : s1.live.Sublist s.live := by
  unfold freeVecVal freeBlock at h
  grind (gen := 100) [List.filter_sublist]

theorem doDrop_live_sublist (s : MState) (locs : List (Nat × MVal)) (dk : DropKind) (p : PPlace)
    (l' : List (Nat × MVal)) (sd : MState) (h : doDrop s locs dk p = .dOk l' sd) : sd.live.Sublist s.live := by
  have h_as : ∀ (sX : MState) (lX lY : List (Nat × MVal)) (sY : MState),
      applyStore sX lX p .undef = some (lY, sY) → sY.live = sX.live :=
    fun sX lX lY sY hst => applyStore_live_eq sX lX p .undef lY sY hst
  have h_fv : ∀ (vX : MVal) (s1X : MState),
      freeVecVal s vX = some s1X → s1X.live.Sublist s.live :=
    fun vX s1X hf => freeVecVal_live_sub s vX s1X hf
  unfold doDrop at h
  dsimp only at h
  split at h <;> try (split at h) <;> try (split at h) <;> try (split at h) <;> try (split at h) <;> try (split at h)
  all_goals simp_all
  all_goals grind (gen := 80) [List.Sublist.trans]

structure DropSum (s sd : MState) (freedPairs : List (Nat × Nat)) (exAddrs : List Nat) (badBases : List Nat) : Prop where
  hinv : HeapInv sd
  next_eq : sd.nextPtr = s.nextPtr
  alog_eq : sd.allocLog = s.allocLog
  flog_eq : sd.freeLog = s.freeLog ++ freedPairs
  freed_sub : ∀ q, q ∈ freedPairs → q ∈ s.live
  freed_mem_bad : ∀ q, q ∈ freedPairs → q.1 ∈ badBases
  live_iff : ∀ p, p ∈ sd.live ↔ (p ∈ s.live ∧ ∀ q : Nat × Nat, q ∈ freedPairs → p.1 ≠ q.1)
  frame : ∀ a, a ∉ exAddrs →
    (∀ b sz, (b, sz) ∈ freedPairs → ∀ i, i < sz / 8 → a ≠ b + 8 * i) →
    lookupL sd.mem a = lookupL s.mem a
  live_sub : sd.live.Sublist s.live
  fl_keys_nodup : (freedPairs.map Prod.fst).Nodup

theorem DropSum.live_mem_of_not_bad (hds : DropSum s sd fr ex bb) (q : Nat × Nat)
    (hq : q ∈ s.live) (hqb : q.1 ∉ bb) : q ∈ sd.live := by
  apply (hds.live_iff q).mpr
  refine ⟨hq, ?_⟩
  intro r hr hreq
  apply hqb
  rw [hreq]
  exact hds.freed_mem_bad r hr

theorem DropSum.word_lookup_eq (hds : DropSum s sd fr ex bb) (hinv : HeapInv s)
    (base bsz n : Nat) (hbase_live : (base, bsz) ∈ s.live) (hnbsz : 8 * n ≤ bsz)
    (hbase_not_bad : base ∉ bb)
    (hexcept : ∀ i, i < n → base + 8 * i ∉ ex)
    (i : Nat) (hi : i < n) :
    lookupL sd.mem (base + 8 * i) = lookupL s.mem (base + 8 * i) := by
  apply hds.frame (base + 8 * i) (hexcept i hi)
  intro b sz hb j hj
  have hqb := hds.freed_sub (b, sz) hb
  have hne_pair : (base, bsz) ≠ (b, sz) := by
    intro heq
    have h1 : base = b := congrArg Prod.fst heq
    apply hbase_not_bad
    rw [h1]
    exact hds.freed_mem_bad (b, sz) hb
  have hd := hinv.live_disj _ hbase_live _ hqb hne_pair
  omega

theorem DropSum.lookup_pres_of_gt (hds : DropSum s sd fr ex bb)
    (a : Nat) (ha_ex : a ∉ ex) (hb_gt : ∀ b, b ∈ bb → a < b) :
    lookupL sd.mem a = lookupL s.mem a := by
  apply hds.frame a ha_ex
  intro b sz hb j hj
  have hb_gt_a := hb_gt b (hds.freed_mem_bad (b, sz) hb)
  omega

theorem DropSum.refl (s : MState) (ex bb : List Nat) (hinv : HeapInv s) :
    DropSum s s [] ex bb := by
  refine ⟨hinv, rfl, rfl, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · simp
  · intro q hq; simp at hq
  · intro q hq; simp at hq
  · intro p; simp
  · intro a _ _; rfl
  · exact List.Sublist.refl _
  · simp

theorem DropSum.trans (h1 : DropSum s1 s2 fr1 ex bb) (h2 : DropSum s2 s3 fr2 ex bb) :
    DropSum s1 s3 (fr1 ++ fr2) ex bb := by
  refine ⟨h2.hinv, h2.next_eq.trans h1.next_eq, h2.alog_eq.trans h1.alog_eq, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [h2.flog_eq, h1.flog_eq, List.append_assoc]
  · intro q hq
    rcases List.mem_append.mp hq with hq1 | hq2
    · exact h1.freed_sub q hq1
    · exact ((h1.live_iff q).mp (h2.freed_sub q hq2)).1
  · intro q hq
    rcases List.mem_append.mp hq with hq1 | hq2
    · exact h1.freed_mem_bad q hq1
    · exact h2.freed_mem_bad q hq2
  · intro p
    rw [h2.live_iff p, h1.live_iff p]
    constructor
    · intro h
      obtain ⟨⟨hp1, hc1⟩, hc2⟩ := h
      refine ⟨hp1, ?_⟩
      intro q hq
      rcases List.mem_append.mp hq with hm1 | hm2
      · exact hc1 q hm1
      · exact hc2 q hm2
    · intro h
      obtain ⟨hp1, hcall⟩ := h
      refine ⟨⟨hp1, fun q hqm => hcall q (List.mem_append_left _ hqm)⟩, ?_⟩
      intro q hqm
      exact hcall q (List.mem_append_right _ hqm)
  · intro a ha hwords
    have ew2 : ∀ b sz, (b, sz) ∈ fr2 → ∀ i, i < sz / 8 → a ≠ b + 8 * i :=
      fun b sz hb i hi => hwords b sz (List.mem_append_right _ hb) i hi
    have ew1 : ∀ b sz, (b, sz) ∈ fr1 → ∀ i, i < sz / 8 → a ≠ b + 8 * i :=
      fun b sz hb i hi => hwords b sz (List.mem_append_left _ hb) i hi
    exact (h2.frame a ha ew2).trans
      (h1.frame a ha ew1)
  · exact h2.live_sub.trans h1.live_sub
  · rw [List.map_append, List.nodup_append]
    refine ⟨h1.fl_keys_nodup, h2.fl_keys_nodup, ?_⟩
    intro a ha b hb hab
    obtain ⟨q1, hq1, rfl⟩ := List.mem_map.mp ha
    obtain ⟨q2, hq2, rfl⟩ := List.mem_map.mp hb
    have hq2_s2 := h2.freed_sub q2 hq2
    have hne := ((h1.live_iff q2).mp hq2_s2).2 q1 hq1
    exact hne hab.symm

theorem vecPtrCap_vecValA (uBase cap len : Nat) (hcap_lt : cap < 18446744073709551616) :
    vecPtrCap (vecValA uBase cap len) = some (uBase, cap) := by
  simp [vecPtrCap, vecValA, bv64_toNat_ofNat_lt cap hcap_lt]

theorem doDrop_hdr_unk_sum (s : MState) (locs : List (Nat × MVal)) (slot tAddr : Nat)
    (lenV onesV : MVal) (uOld : Option MVal) (badBases : List Nat)
    (hinv : HeapInv s) (ht_lo : tAddr < HEAP_LO)
    (hslot : lookupL locs slot = some (MVal.ptr ⟨tAddr, [], false⟩))
    (hmem : lookupL s.mem tAddr = some (MVal.prod [lenV, onesV, MVal.opt uOld]))
    (hvec : ∀ tv, uOld = some tv → ∃ uB cap, vecPtrCap tv = some (uB, cap))
    (hlive_u : ∀ tv uB cap, uOld = some tv → vecPtrCap tv = some (uB, cap) → 0 < cap → (uB, cap * 8) ∈ s.live)
    (ht_not : ∀ uB cap, (uB, cap * 8) ∈ s.live → ∀ i : Nat, tAddr ≠ uB + 8 * i)
    (hbad : ∀ tv uB c, uOld = some tv → vecPtrCap tv = some (uB, c) → uB ∈ badBases) :
    ∃ (sd : MState) (freed : List (Nat × Nat)),
      doDrop s locs .dkOptVec ⟨slot, [.deref, .field 2]⟩ = .dOk locs sd ∧
      DropSum s sd freed [tAddr] badBases ∧
      lookupL sd.mem tAddr = some (MVal.prod [lenV, onesV, MVal.undef]) := by
  have hho : heapAddrOk s.live tAddr = true := heapAddrOk_of_lt s.live tAddr ht_lo
  cases uOld with
  | none =>
      refine ⟨{ s with mem := setLocal s.mem tAddr (MVal.prod [lenV, onesV, MVal.undef]) }, [], ?_, ?_, ?_⟩
      · exact doDrop_optNone_mem_field s locs slot tAddr lenV onesV hslot hmem hho
      · refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
        · exact ⟨hinv.next_lo, hinv.live_pos_bounds, hinv.live_disj, hinv.alog_pos_bounds, hinv.alog_disj⟩
        · rfl
        · rfl
        · simp
        · intro q hq; simp at hq
        · intro q hq; simp at hq
        · intro p; simp
        · intro a hne _
          have hne' : a ≠ tAddr := by simpa using hne
          exact lookupL_set_ne s.mem tAddr a _ (Ne.symm hne')
        · exact List.Sublist.refl _
        · simp
      · exact lookupL_set_self s.mem tAddr _
  | some tv =>
      obtain ⟨uB, cap, hpc⟩ := hvec tv rfl
      by_cases hcap0 : cap = 0
      · subst cap
        refine ⟨{ s with mem := setLocal s.mem tAddr (MVal.prod [lenV, onesV, MVal.undef]) }, [], ?_, ?_, ?_⟩
        · exact doDrop_optSome_mem_field_cap0 s locs slot tAddr lenV onesV tv uB hslot hmem hpc hho
        · refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
          · exact ⟨hinv.next_lo, hinv.live_pos_bounds, hinv.live_disj, hinv.alog_pos_bounds, hinv.alog_disj⟩
          · rfl
          · rfl
          · simp
          · intro q hq; simp at hq
          · intro q hq; simp at hq
          · intro p; simp
          · intro a hne _
            have hne' : a ≠ tAddr := by simpa using hne
            exact lookupL_set_ne s.mem tAddr a _ (Ne.symm hne')
          · exact List.Sublist.refl _
          · simp
        · exact lookupL_set_self s.mem tAddr _
      · have hcap : 0 < cap := by omega
        have hlive := hlive_u tv uB cap rfl hpc hcap
        have ht_n := ht_not uB cap hlive
        obtain ⟨sFin, hdd, hinv', hnext, halog, hflog, hlive', _, hlok, hframe⟩ :=
          doDrop_optSome_mem_field_live s locs slot tAddr lenV onesV tv uB cap hinv ht_lo hslot hmem hpc hcap hlive (by intro i hi; exact ht_n i)
        refine ⟨sFin, [(uB, cap * 8)], hdd, ?_, hlok⟩
        refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
        · exact hinv'
        · exact hnext
        · exact halog
        · exact hflog
        · intro q hq
          simp only [List.mem_singleton] at hq
          subst q
          exact hlive
        · intro q hq
          simp only [List.mem_singleton] at hq
          subst q
          exact hbad tv uB cap rfl hpc
        · intro p
          rw [hlive' p]
          simp
        · intro a hne ha
          have hne' : a ≠ tAddr := by simpa using hne
          apply hframe a hne'
          intro i hi
          exact ha uB (cap * 8) (by simp) i (by omega)
        · exact doDrop_live_sublist s locs _ _ _ _ hdd
        · simp

theorem doDrop_local_vec_sum (s : MState) (locs : List (Nat × MVal)) (slot : Nat)
    (v : MVal) (uB cap : Nat) (exAddrs : List Nat) (badBases : List Nat)
    (hinv : HeapInv s)
    (hslot : lookupL locs slot = some v)
    (hpc : vecPtrCap v = some (uB, cap))
    (hlive_u : 0 < cap → (uB, cap * 8) ∈ s.live)
    (hbad : 0 < cap → uB ∈ badBases) :
    ∃ (sd : MState) (freed : List (Nat × Nat)),
      doDrop s locs .dkVec ⟨slot, []⟩ = .dOk (setLocal locs slot .undef) sd ∧
      DropSum s sd freed exAddrs badBases := by
  by_cases hcap0 : cap = 0
  · subst cap
    refine ⟨s, [], ?_, ?_⟩
    · exact doDrop_vec_cap0_local s locs slot v uB hslot hpc
    · refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
      · exact hinv
      · rfl
      · rfl
      · simp
      · intro q hq; simp at hq
      · intro q hq; simp at hq
      · intro p; simp
      · intro a _ _; rfl
      · exact List.Sublist.refl _
      · simp
  · have hcap : 0 < cap := by omega
    have hlive := hlive_u hcap
    obtain ⟨sFin, hdd, hinv', hnext, halog, hflog, hlive', _, hframe⟩ :=
      doDrop_dkVec_local_live s locs slot v uB cap hinv hslot hpc hcap hlive
    refine ⟨sFin, [(uB, cap * 8)], hdd, ?_⟩
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · exact hinv'
    · exact hnext
    · exact halog
    · exact hflog
    · intro q hq
      simp only [List.mem_singleton] at hq
      subst q
      exact hlive
    · intro q hq
      simp only [List.mem_singleton] at hq
      subst q
      exact hbad hcap
    · intro p
      rw [hlive' p]
      simp
    · intro a _ ha
      apply hframe a
      intro i hi
      exact ha uB (cap * 8) (by simp) i (by omega)
    · exact doDrop_live_sublist s locs _ _ _ _ hdd
    · simp

end MirAlloc
