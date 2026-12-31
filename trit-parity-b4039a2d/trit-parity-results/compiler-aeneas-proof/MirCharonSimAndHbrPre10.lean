import MirCharonSimOrHbrPre10
import MirCharonSimAndHbrValue
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000
set_option linter.deprecated false

namespace MirAlloc
attribute [local instance] Classical.propDecidable

theorem and_refLoopGo_snd_nthW_false (ones1 ones2 : List W) (u1 u2 : Option (List W))
    (bitLen algTag w0 k i : Nat) (lastM : W) (hi : i < k) :
    nthW (refLoopGo false ones1 u1 ones2 u2 bitLen lastM algTag false w0 k).2 i =
      (specWordAnd (nthW ones1 (w0 + i)) (nthW ones2 (w0 + i))
        (unkAtW u1 (w0 + i)) (unkAtW u2 (w0 + i))
        (specMaskOf (w0 + i) bitLen lastM) algTag).2 := by
  induction k generalizing w0 i with
  | zero => omega
  | succ j ih =>
      rw [show j + 1 = Nat.succ j from rfl, refLoopGo_cons_succ]
      simp only [Bool.false_eq_true, ↓reduceIte]
      cases i with
      | zero => simp [nthW, specWordSel]
      | succ i' =>
          have hi' : i' < j := by omega
          have h := ih (w0 + 1) i' hi'
          rw [show w0 + 1 + i' = w0 + (i' + 1) from by omega] at h
          simpa [nthW] using h



theorem and_refLoopGo_snd_all_false (ones1 ones2 : List W) (u1 u2 : Option (List W))
    (bitLen algTag w0 k : Nat) (lastM : W) :
    ((refLoopGo false ones1 u1 ones2 u2 bitLen lastM algTag false w0 k).2.all (fun w => w == 0#64) = true)
      ↔ (∀ i, i < k → (specWordAnd (nthW ones1 (w0 + i)) (nthW ones2 (w0 + i)) (unkAtW u1 (w0 + i)) (unkAtW u2 (w0 + i)) (specMaskOf (w0 + i) bitLen lastM) algTag).2.toNat = 0) := by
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
            have h0 : (specWordSel false ones1 u1 ones2 u2 bitLen lastM algTag w0).2.toNat = 0 :=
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

theorem and_refLoopGo_snd_all_zero_iff (ones1 ones2 : List W) (u1 u2 : Option (List W)) (bitLen algTag : Nat) :
    ((refLoopGo false ones1 u1 ones2 u2 bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true)
      ↔ (∀ k, k < ones1.length →
          ((specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW u1 k) (unkAtW u2 k)
              (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat = 0) := by
  rw [and_refLoopGo_snd_all_false ones1 ones2 u1 u2 bitLen algTag 0 ones1.length (specLastMask bitLen)]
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

theorem loopStateAt_and_p10_fields (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
    (uBase n : Nat) (s : MState) :
    (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n s).live = s.live ∧
    (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n s).nextPtr = s.nextPtr ∧
    (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n s).allocLog = s.allocLog ∧
    (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n s).freeLog = s.freeLog := by
  induction n generalizing s with
  | zero => simp [loopStateAt_and_p10_zero]
  | succ n ih =>
      rw [loopStateAt_and_p10_succ]
      obtain ⟨hl, hn, ha, hf⟩ := ih s
      simp [loopStepS_and_p10, hl, hn, ha, hf]

theorem loopStateAt_and_p10_heapInv (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
    (uBase n : Nat) (s : MState) (hinv : HeapInv s) :
    HeapInv (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n s) := by
  obtain ⟨hl, hn, ha, hf⟩ := loopStateAt_and_p10_fields bitLen algTag ones1 ones2 ws1 ws2 uBase n s
  cases hinv with
  | mk h1 h2 h3 h4 h5 =>
      refine ⟨?_, ?_, ?_, ?_, ?_⟩
      · simpa [hn] using h1
      · simpa [hl, hn] using h2
      · simpa [hl, hn] using h3
      · simpa [ha, hn] using h4
      · simpa [ha, hn] using h5


theorem loopStateAt_and_p10_word (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
    (uBase k i : Nat) (s : MState) (huBase : uBase = HEAP_LO)
    (hbound : DO_SELF + 8 * k < uBase) (hk : k < 18446744073709551616) (hi : i < k) :
    lookupL (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase k s).mem (uBase + 8 * i) =
      some (MVal.u (specWordAnd (nthW ones1 i) (nthW ones2 i) (nthW ws1 i) (unkAtW none i)
        (specMaskOf i bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2) := by
  induction k generalizing s with
  | zero => omega
  | succ k ih =>
      have hklt : k < 18446744073709551616 := by omega
      have hboundk : DO_SELF + 8 * k < uBase := by omega
      have hbv : (BitVec.ofNat 64 k).toNat = k := by simp [Nat.mod_eq_of_lt hklt]
      rw [loopStateAt_and_p10_succ]
      by_cases hik : i = k
      · subst hik
        simp [loopStepS_and_p10, lookupL_set_self, hbv, unkAtW]
      · have hil : i < k := by omega
        have hne_outer : uBase + 8 * ((BitVec.ofNat 64 k).toNat) ≠ uBase + 8 * i := by
          rw [hbv]; omega
        have hne_inner : DO_SELF + 8 * ((BitVec.ofNat 64 k).toNat) ≠ uBase + 8 * i := by
          rw [hbv]; omega
        simp only [loopStepS_and_p10]
        rw [lookupL_set_ne _ _ _ _ hne_outer]
        rw [lookupL_set_ne _ _ _ _ hne_inner]
        exact ih s hboundk hklt hil

theorem loopStateAt_and_p10_lookupT (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
    (uBase k : Nat) (s : MState) (huBase : uBase = HEAP_LO) :
    lookupL (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase k s).mem T_SELF =
      lookupL s.mem T_SELF := by
  induction k generalizing s with
  | zero => simp [loopStateAt_and_p10_zero]
  | succ k ih =>
      rw [loopStateAt_and_p10_succ]
      simp only [loopStepS_and_p10]
      have hne1 : T_SELF ≠ uBase + 8 * ((BitVec.ofNat 64 k).toNat) := by
        have hlt : T_SELF < uBase := by rw [huBase]; decide
        omega
      have hne2 : T_SELF ≠ DO_SELF + 8 * ((BitVec.ofNat 64 k).toNat) := by
        have hlt : T_SELF < DO_SELF := by decide
        omega
      rw [lookupL_set_ne _ _ _ _ hne1.symm]
      rw [lookupL_set_ne _ _ _ _ hne2.symm]
      exact ih s


theorem all_true_of_refLoopGo_and_p10 (bitLen algTag : Nat) (ones1 ones2 ws1 : List W)
    (h : ((refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64)) = true) :
    ∀ i : Nat, i < ones1.length →
      nthW (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 i = 0#64 := by
  intro i hi
  have hze := (and_refLoopGo_snd_all_zero_iff ones1 ones2 (some ws1) none bitLen algTag).mp h i hi
  have heq := (and_refLoopGo_snd_nthW_false ones1 ones2 (some ws1) none bitLen algTag 0 ones1.length i (specLastMask bitLen) (by omega))
  rw [show 0 + i = i from by omega] at heq
  rw [heq]
  apply BitVec.eq_of_toNat_eq
  simpa using hze


theorem repl_evalBlocks_and_p10_nz_state_temp (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
    (hx_bO1 : 1048576 + 8 * ones1.length ≤ 4194304)
    (hx_hl : bitLen < 18446744073709551616)
    (hx_nm : ones1.length ≤ 1152921504606846975)
    (hx_ws1lt : ws1.length < 18446744073709551616)
    (hpos1 : 0 < ones1.length) (hnu1 : ones1.length ≤ ws1.length)
    (sArb : MState) (hI : InitStateSpec sArb bitLen bitLen ones1 (some ws1) ones2 none)
    (j0 : Nat)
    (hj0_lt : j0 < (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)
    (hval : nthW (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 j0 ≠ 0#64)
    (hpre0 : ∀ i : Nat, i < j0 → nthW (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 i = 0#64) :
    ∀ f, (10 * j0 + 256) ≤ f →
      evalBlocks PROG f REPL_FN
        [(1, MVal.ptr ⟨T_SELF, [], false⟩),
         (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)]
        (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
        0 initUw
        = Outcome.ok (MVal.prod []) (replNzFin
          (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
          (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
          (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length
          (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2) := by
  unfold InitStateSpec at hI
  obtain ⟨hI_hinv, hI_np, hI_hs, hI_ho, hI_mw_o1, hI_mw_o2, hI_mw_u1, hI_mw_u2, hI_lo1, hI_lo2, hI_lu1, hI_al0, hI_fl0, hI_lbounds, hI_hacct⟩ := hI
  have hxslen : (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length = ones1.length :=
    refLoopGo_snd_len_false false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag 0 ones1.length
  have hpos8 : 0 < ones1.length * 8 := by omega
  have hmb : mallocBlock sArb (ones1.length * 8) 8 = (HEAP_LO, (mallocBlock sArb (ones1.length * 8) 8).2) := by
    simp [mallocBlock, hI_np, alignUp_heap_lo]
  obtain ⟨halloc_np, hlive_new, hbelow, hmod, halloc_hinv, hlive_iff, hmem_undef, hmem_other⟩ :=
    mallocBlock_spec sArb (ones1.length * 8) 8 HEAP_LO ((mallocBlock sArb (ones1.length * 8) 8).2) hI_hinv hpos8 (by omega) hmb
  let sAlloc := (mallocBlock sArb (ones1.length * 8) 8).2
  let s0 := loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length sAlloc
  have hs0_fields := loopStateAt_and_p10_fields bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length sAlloc
  obtain ⟨hs0_live, hs0_np, hs0_alog, hs0_flog⟩ := hs0_fields
  have hs0_hinv : HeapInv s0 := loopStateAt_and_p10_heapInv bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length sAlloc halloc_hinv
  have hs0_hdr0 : lookupL s0.mem T_SELF = lookupL sAlloc.mem T_SELF := loopStateAt_and_p10_lookupT bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length sAlloc rfl
  have halloc_hdr : lookupL sAlloc.mem T_SELF = lookupL sArb.mem T_SELF := by
    apply hmem_other
    intro i hi
    have hlt : T_SELF < HEAP_LO := by decide
    omega
  have hI_hdr : lookupL sArb.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA DO_SELF ones1.length ones1.length, MVal.opt (some (vecValA DU_SELF ws1.length ws1.length))]) := by
    simpa [triHdrSpec, uoTriSpec, triValA, uoTriOf, vecValA, unkCapOf] using hI_hs
  have hs0_header : lookupL s0.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA DO_SELF ones1.length ones1.length, MVal.opt (some (vecValA DU_SELF ws1.length ws1.length))]) := by
    rw [hs0_hdr0, halloc_hdr, hI_hdr]
  have hb0 : DO_SELF + 8 * ones1.length < HEAP_LO := by
    simp only [DO_SELF, HEAP_LO] at *
    omega
  have hwords : ∀ i : Nat, i < (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length →
      lookupL s0.mem (HEAP_LO + 8 * i) = some (MVal.u (nthW (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 i)) := by
    intro i hi
    have hi' : i < ones1.length := by omega
    have hones_lt : ones1.length < 18446744073709551616 := by omega
    have hw := loopStateAt_and_p10_word bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length i sAlloc rfl hb0 hones_lt hi'
    have heq := and_refLoopGo_snd_nthW_false ones1 ones2 (some ws1) none bitLen algTag 0 ones1.length i (specLastMask bitLen) (by omega)
    rw [show 0 + i = i from by omega] at heq
    rw [heq]
    simpa [s0, sAlloc, unkAtW] using hw
  have hlive_eq : (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2).live =
      (mallocBlock sArb (ones1.length * 8) 8).2.live := by
    simpa [sAlloc] using hs0_live
  have hlive_loop_HEAP : (HEAP_LO, ones1.length * 8) ∈ (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2).live := by
    rw [hlive_eq]
    simpa [sAlloc] using hlive_new
  have hho_word : ∀ i : Nat, i < (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length →
      heapAddrOk (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2).live (HEAP_LO + 8 * i) = true := by
    intro i hi
    have hi' : i < ones1.length := by omega
    apply heapAddrOk_of_mem_word
    · exact hlive_loop_HEAP
    · omega
    · omega
    · omega
  have hlu1_pos : 0 < ws1.length := by omega
  have hlu1_live_alloc : (DU_SELF, ws1.length * 8) ∈ sAlloc.live := by
    have := hI_lu1 ws1 rfl hlu1_pos
    simpa [sAlloc] using (hlive_iff (DU_SELF, ws1.length * 8)).mpr (Or.inr this)
  have hlu1_live_loop : (DU_SELF, ws1.length * 8) ∈ (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2).live := by
    rw [hlive_eq]; simpa [sAlloc] using hlu1_live_alloc
  have ht_not : ∀ uB cap : Nat, (uB, cap * 8) ∈ (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2).live → ∀ i : Nat, T_SELF ≠ uB + 8 * i := by
    intro uB cap hmem i
    rw [hlive_eq] at hmem
    have hmem_alloc : (uB, cap * 8) ∈ sAlloc.live := by simpa [sAlloc] using hmem
    have hmem_cases := (hlive_iff (uB, cap * 8)).mp hmem_alloc
    cases hmem_cases with
    | inl hnew =>
        have hb : uB = HEAP_LO := congrArg Prod.fst hnew
        subst hb
        have hlt : T_SELF < HEAP_LO := by decide
        omega
    | inr hold =>
        exact (hI_lbounds (uB, cap * 8) hold).2 i
  have hbad : ∀ tv : MVal, ∀ uB c : Nat, (some (vecValA DU_SELF ws1.length ws1.length)) = some tv → vecPtrCap tv = some (uB, c) → uB ∈ ([DU_SELF] : List Nat) := by
    intro tv uB c htv hpc
    have hv : tv = vecValA DU_SELF ws1.length ws1.length := by injection htv with h; exact h.symm
    subst hv
    have hpc' : vecPtrCap (vecValA DU_SELF ws1.length ws1.length) = some (DU_SELF, ws1.length) :=
      vecPtrCap_vecValA DU_SELF ws1.length ws1.length hx_ws1lt
    rw [hpc'] at hpc
    injection hpc with hpair
    have hu : uB = DU_SELF := by injection hpair with h1 h2; exact h1.symm
    simp [hu]
  have hlen_le_cap : (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length ≤ ones1.length := by omega
  have hcap_lt : ones1.length < 18446744073709551616 := by omega
  have hlen_lt : (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length < 18446744073709551616 := by omega
  have h1 : lookupL [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) := by simp [lookupL]
  have h2 : lookupL [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] 2 = some (vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length) := by simp [lookupL]
  intro f hf
  have hres := (repl_evalBlocks_nz_state
    (s := s0)
    (locs := [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)])
    (uw := initUw)
    (uOld := some (vecValA DU_SELF ws1.length ws1.length))
    (lenV := MVal.u (BitVec.ofNat 64 bitLen))
    (onesV := vecValA DO_SELF ones1.length ones1.length)
    (uBase := HEAP_LO) (cap := ones1.length)
    (xs := (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2)
    (bbOld := [DU_SELF])
    h1 h2 hs0_header hs0_hinv hlen_lt hcap_lt (by decide) (by decide) (by
      intro tv htv
      have hv : tv = vecValA DU_SELF ws1.length ws1.length := by injection htv with h; exact h.symm
      rw [hv]
      rw [vecPtrCap_vecValA DU_SELF ws1.length ws1.length hx_ws1lt]
      exact ⟨DU_SELF, ws1.length, rfl⟩)
    (by
      intro tv uB cap htv hpc hcap
      have hv : tv = vecValA DU_SELF ws1.length ws1.length := by injection htv with h; exact h.symm
      rw [hv] at hpc
      have hpc' : vecPtrCap (vecValA DU_SELF ws1.length ws1.length) = some (DU_SELF, ws1.length) :=
        vecPtrCap_vecValA DU_SELF ws1.length ws1.length hx_ws1lt
      rw [hpc'] at hpc
      injection hpc with hpair
      injection hpair with hu hc
      have huB : uB = DU_SELF := hu.symm
      have hcap' : cap = ws1.length := hc.symm
      subst huB; subst hcap'
      exact hlu1_live_loop)
    ht_not hbad hwords hho_word (by intro _; exact hlive_loop_HEAP) (by decide)
    j0 hj0_lt hval hpre0 hlen_le_cap).1 f hf
  simpa [s0, sAlloc] using hres


theorem repl_evalBlocks_and_p10_allzero_state_temp (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
    (hx_bO1 : 1048576 + 8 * ones1.length ≤ 4194304)
    (hx_hl : bitLen < 18446744073709551616)
    (hx_nm : ones1.length ≤ 1152921504606846975)
    (hx_ws1lt : ws1.length < 18446744073709551616)
    (hpos1 : 0 < ones1.length) (hnu1 : ones1.length ≤ ws1.length)
    (sArb : MState) (hI : InitStateSpec sArb bitLen bitLen ones1 (some ws1) ones2 none)
    (hall : ∀ i : Nat, i < (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length → nthW (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 i = 0#64) :
    ∀ f, (10 * (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) ≤ f →
      evalBlocks PROG f REPL_FN
        [(1, MVal.ptr ⟨T_SELF, [], false⟩),
         (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)]
        (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
        0 initUw
        = Outcome.ok (MVal.prod []) (replZeroFin
          (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
          (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
          (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length) := by
  unfold InitStateSpec at hI
  obtain ⟨hI_hinv, hI_np, hI_hs, hI_ho, hI_mw_o1, hI_mw_o2, hI_mw_u1, hI_mw_u2, hI_lo1, hI_lo2, hI_lu1, hI_al0, hI_fl0, hI_lbounds, hI_hacct⟩ := hI
  have hxslen : (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length = ones1.length :=
    refLoopGo_snd_len_false false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag 0 ones1.length
  have hpos8 : 0 < ones1.length * 8 := by omega
  have hmb : mallocBlock sArb (ones1.length * 8) 8 = (HEAP_LO, (mallocBlock sArb (ones1.length * 8) 8).2) := by
    simp [mallocBlock, hI_np, alignUp_heap_lo]
  obtain ⟨halloc_np, hlive_new, hbelow, hmod, halloc_hinv, hlive_iff, hmem_undef, hmem_other⟩ :=
    mallocBlock_spec sArb (ones1.length * 8) 8 HEAP_LO ((mallocBlock sArb (ones1.length * 8) 8).2) hI_hinv hpos8 (by omega) hmb
  let sAlloc := (mallocBlock sArb (ones1.length * 8) 8).2
  let s0 := loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length sAlloc
  have hs0_fields := loopStateAt_and_p10_fields bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length sAlloc
  obtain ⟨hs0_live, hs0_np, hs0_alog, hs0_flog⟩ := hs0_fields
  have hs0_hinv : HeapInv s0 := loopStateAt_and_p10_heapInv bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length sAlloc halloc_hinv
  have hs0_hdr0 : lookupL s0.mem T_SELF = lookupL sAlloc.mem T_SELF := loopStateAt_and_p10_lookupT bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length sAlloc rfl
  have halloc_hdr : lookupL sAlloc.mem T_SELF = lookupL sArb.mem T_SELF := by
    apply hmem_other
    intro i hi
    have hlt : T_SELF < HEAP_LO := by decide
    omega
  have hI_hdr : lookupL sArb.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA DO_SELF ones1.length ones1.length, MVal.opt (some (vecValA DU_SELF ws1.length ws1.length))]) := by
    simpa [triHdrSpec, uoTriSpec, triValA, uoTriOf, vecValA, unkCapOf] using hI_hs
  have hs0_header : lookupL s0.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA DO_SELF ones1.length ones1.length, MVal.opt (some (vecValA DU_SELF ws1.length ws1.length))]) := by
    rw [hs0_hdr0, halloc_hdr, hI_hdr]
  have hb0 : DO_SELF + 8 * ones1.length < HEAP_LO := by
    simp only [DO_SELF, HEAP_LO] at *
    omega
  have hwords : ∀ i : Nat, i < (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length →
      lookupL s0.mem (HEAP_LO + 8 * i) = some (MVal.u (nthW (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 i)) := by
    intro i hi
    have hi' : i < ones1.length := by omega
    have hones_lt : ones1.length < 18446744073709551616 := by omega
    have hw := loopStateAt_and_p10_word bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length i sAlloc rfl hb0 hones_lt hi'
    have heq := and_refLoopGo_snd_nthW_false ones1 ones2 (some ws1) none bitLen algTag 0 ones1.length i (specLastMask bitLen) (by omega)
    rw [show 0 + i = i from by omega] at heq
    rw [heq]
    simpa [s0, sAlloc, unkAtW] using hw
  have hlive_eq : (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2).live =
      (mallocBlock sArb (ones1.length * 8) 8).2.live := by
    simpa [sAlloc] using hs0_live
  have hlive_loop_HEAP : (HEAP_LO, ones1.length * 8) ∈ (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2).live := by
    rw [hlive_eq]
    simpa [sAlloc] using hlive_new
  have hho_word : ∀ i : Nat, i < (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length →
      heapAddrOk (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2).live (HEAP_LO + 8 * i) = true := by
    intro i hi
    have hi' : i < ones1.length := by omega
    apply heapAddrOk_of_mem_word
    · exact hlive_loop_HEAP
    · omega
    · omega
    · omega
  have hlu1_pos : 0 < ws1.length := by omega
  have hlu1_live_alloc : (DU_SELF, ws1.length * 8) ∈ sAlloc.live := by
    have := hI_lu1 ws1 rfl hlu1_pos
    simpa [sAlloc] using (hlive_iff (DU_SELF, ws1.length * 8)).mpr (Or.inr this)
  have hlu1_live_loop : (DU_SELF, ws1.length * 8) ∈ (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2).live := by
    rw [hlive_eq]; simpa [sAlloc] using hlu1_live_alloc
  have ht_not : ∀ uB cap : Nat, (uB, cap * 8) ∈ (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2).live → ∀ i : Nat, T_SELF ≠ uB + 8 * i := by
    intro uB cap hmem i
    rw [hlive_eq] at hmem
    have hmem_alloc : (uB, cap * 8) ∈ sAlloc.live := by simpa [sAlloc] using hmem
    have hmem_cases := (hlive_iff (uB, cap * 8)).mp hmem_alloc
    cases hmem_cases with
    | inl hnew =>
        have hb : uB = HEAP_LO := congrArg Prod.fst hnew
        subst hb
        have hlt : T_SELF < HEAP_LO := by decide
        omega
    | inr hold =>
        exact (hI_lbounds (uB, cap * 8) hold).2 i
  have hbad : ∀ tv : MVal, ∀ uB c : Nat, (some (vecValA DU_SELF ws1.length ws1.length)) = some tv → vecPtrCap tv = some (uB, c) → uB ∈ ([DU_SELF] : List Nat) := by
    intro tv uB c htv hpc
    have hv : tv = vecValA DU_SELF ws1.length ws1.length := by injection htv with h; exact h.symm
    subst hv
    have hpc' : vecPtrCap (vecValA DU_SELF ws1.length ws1.length) = some (DU_SELF, ws1.length) :=
      vecPtrCap_vecValA DU_SELF ws1.length ws1.length hx_ws1lt
    rw [hpc'] at hpc
    injection hpc with hpair
    have hu : uB = DU_SELF := by injection hpair with h1 h2; exact h1.symm
    simp [hu]
  have hlen_le_cap : (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length ≤ ones1.length := by omega
  have hcap_lt : ones1.length < 18446744073709551616 := by omega
  have hlen_lt : (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length < 18446744073709551616 := by omega
  have h1 : lookupL [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) := by simp [lookupL]
  have h2 : lookupL [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] 2 = some (vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length) := by simp [lookupL]
  intro f hf
  have hres := (repl_evalBlocks_allzero_state
    (s := s0)
    (locs := [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)])
    (uw := initUw)
    (uOld := some (vecValA DU_SELF ws1.length ws1.length))
    (lenV := MVal.u (BitVec.ofNat 64 bitLen))
    (onesV := vecValA DO_SELF ones1.length ones1.length)
    (uBase := HEAP_LO) (cap := ones1.length)
    (xs := (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2)
    (bbOld := [DU_SELF])
    h1 h2 hs0_header hs0_hinv hlen_lt hcap_lt (by decide) (by decide) (by
      intro tv htv
      have hv : tv = vecValA DU_SELF ws1.length ws1.length := by injection htv with h; exact h.symm
      rw [hv]
      rw [vecPtrCap_vecValA DU_SELF ws1.length ws1.length hx_ws1lt]
      exact ⟨DU_SELF, ws1.length, rfl⟩)
    (by
      intro tv uB cap htv hpc hcap
      have hv : tv = vecValA DU_SELF ws1.length ws1.length := by injection htv with h; exact h.symm
      rw [hv] at hpc
      have hpc' : vecPtrCap (vecValA DU_SELF ws1.length ws1.length) = some (DU_SELF, ws1.length) :=
        vecPtrCap_vecValA DU_SELF ws1.length ws1.length hx_ws1lt
      rw [hpc'] at hpc
      injection hpc with hpair
      injection hpair with hu hc
      have huB : uB = DU_SELF := hu.symm
      have hcap' : cap = ws1.length := hc.symm
      subst huB; subst hcap'
      exact hlu1_live_loop)
    ht_not hbad hwords hho_word (by intro _; exact hlive_loop_HEAP)
    hall).1 f hf
  simpa [s0, sAlloc] using hres


end MirAlloc
