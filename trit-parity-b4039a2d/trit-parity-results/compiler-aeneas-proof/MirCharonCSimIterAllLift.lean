import MirCharonCSimIterAll

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

-- Frame-generalised iterAll (for lifted / symbolic-frame user-body proofs).
-- Frame `fr` plays the role that frame 1 played in iterAll191_all_true / iterAll191_not_all.
-- Two preservation conjuncts: outer frame-1 slots AND own-frame `fr` slots (except slot 5).

def iterAll191IterRefAt (fr : Nat) : PRef := PRef.mk (encSlot fr 5) [] true

theorem iterAll191IterRefAt_root (fr : Nat) : (iterAll191IterRefAt fr).localRoot = true := rfl
theorem iterAll191IterRefAt_path (fr : Nat) : (iterAll191IterRefAt fr).path = [] := rfl
theorem iterAll191IterRefAt_base (fr : Nat) : (iterAll191IterRefAt fr).baseAddr = encSlot fr 5 := rfl

theorem iterAll191_all_true_at (fr : Nat) (hfr : 2 ≤ fr) (n : Nat) :
    ∀ (curAddr endAddr nf : Nat) (locs : List (Nat × MVal)) (s : MState) (uw : UwState) (envV : MVal),
      curAddr + 8 * n = endAddr →
      fr < nf →
      (∃ lv, lookupL locs (encSlot fr 5) = some lv) →
      (∀ k : Nat, k < n → (∃ ew : W, lookupL s.mem (curAddr + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s.live (curAddr + 8 * k) = true)) →
      ∃ eF : CEnv, eF.st = s ∧ eF.uw = uw ∧ eF.nextFrame = nf + 2 * n ∧
        (∀ sl : Nat, sl < 1048576 → lookupL eF.locs (encSlot 1 sl) = lookupL locs (encSlot 1 sl)) ∧
        (∀ sl : Nat, sl < 1048576 → sl ≠ 5 → lookupL eF.locs (encSlot fr sl) = lookupL locs (encSlot fr sl)) ∧
        EvalSpec (.inIterAll charonAst_did191 (iterAll191IterRefAt fr) envV curAddr endAddr (CEnv.mk locs s uw fr nf)) (.cCallOk (MVal.b true) eF) := by
  induction n with
  | zero =>
    intro curAddr endAddr nf locs s uw envV halign hfn hiter hwords
    have hge : endAddr ≤ curAddr := by omega
    have hsp := evalSpec_iterAll_done (cb := charonAst_did191) (iterR := iterAll191IterRefAt fr) (envV := envV) (curAddr := curAddr) (endAddr := endAddr) (e := CEnv.mk locs s uw fr nf) hge
    exact ⟨CEnv.mk locs s uw fr nf, rfl, rfl, rfl, (by intro sl hsl; rfl), (by intro sl hsl hsl5; rfl), hsp⟩
  | succ m ih =>
    intro curAddr endAddr nf locs s uw envV halign hfn hiter hwords
    have hlt : ¬ endAddr ≤ curAddr := by omega
    obtain ⟨ew0, hmem0, hew0, hha0⟩ := hwords 0 (by omega)
    have hcur0 : curAddr + 8 * 0 = curAddr := by omega
    rw [hcur0] at hmem0 hha0
    obtain ⟨lv0, hl0⟩ := hiter
    let e0 : CEnv := CEnv.mk locs s uw fr nf
    let callerE : CEnv := { e0 with locs := setLocal e0.locs (encSlot e0.nextFrame 1) envV, nextFrame := e0.nextFrame + 1 }
    obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_l, hus0⟩ := closure191_user_spec callerE curAddr (encSlot e0.nextFrame 1) ew0
      (by simpa [callerE, e0] using hmem0) (by simpa [callerE, e0] using hha0)
    have hb : (ew0.toNat == 0) = true := by simp [hew0]
    rw [hb] at hus0
    have hnf_eq : eR.nextFrame = nf + 2 := by rw [heR_nf] <;> simp [callerE, e0]
    have hst_eq : eR.st = s := by simpa [callerE, e0] using heR_st
    have hlu_caller : lookupL callerE.locs (iterAll191IterRefAt fr).baseAddr = some lv0 := by
      change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot fr 5) = some lv0
      rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
      exact hl0
    have hlu_eR : lookupL eR.locs (iterAll191IterRefAt fr).baseAddr = some lv0 := by
      rw [heR_l _ (by intro sl2 hsl2; simp [callerE, e0, iterAll191IterRefAt, encSlot] <;> omega)]
      exact hlu_caller
    have hstore : storeAtRef eR.st eR.locs (iterAll191IterRefAt fr)
        (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) =
        some (setLocal eR.locs (iterAll191IterRefAt fr).baseAddr (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]), eR.st) := by
      exact storeAtRef_local_nil (iterAll191IterRefAt_root fr) (iterAll191IterRefAt_path fr) hlu_eR
    set l2s : List (Nat × MVal) := setLocal eR.locs (iterAll191IterRefAt fr).baseAddr (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) with hl2s
    have hstore' : storeAtRef eR.st eR.locs (iterAll191IterRefAt fr)
        (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) =
        some (l2s, s) := by
      rw [← hst_eq]
      exact hstore
    have hiter_next : ∃ lv, lookupL l2s (iterAll191IterRefAt fr).baseAddr = some lv := by
      rw [hl2s]
      exact ⟨_, lookupL_set_self _ _ _⟩
    have hwords_next : ∀ k : Nat, k < m → (∃ ew : W, lookupL s.mem (curAddr + 8 + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s.live (curAddr + 8 + 8 * k) = true) := by
      intro k hk
      have hkk := hwords (k + 1) (by omega)
      have heq : curAddr + 8 * (k + 1) = curAddr + 8 + 8 * k := by omega
      rw [heq] at hkk
      exact hkk
    have halign_next : (curAddr + 8) + 8 * m = endAddr := by omega
    have hen_next : ({ eR with locs := l2s, st := s }) = CEnv.mk l2s s uw fr (nf + 2) := by
      cases eR with | mk l ss u ff nn => simp_all <;> exact ⟨rfl, rfl⟩
    have hrest0 := ih (curAddr + 8) endAddr (nf + 2) l2s s uw envV halign_next (by omega) hiter_next hwords_next
    rw [← hen_next] at hrest0
    obtain ⟨eF, heF_st, heF_uw, heF_nf, heF_l1, heF_l, hsp_rest⟩ := hrest0
    have hstep : EvalSpec (.inIterAll charonAst_did191 (iterAll191IterRefAt fr) envV curAddr endAddr e0) (.cCallOk (MVal.b true) eF) := by
      apply evalSpec_iterAll_step_true (l2 := l2s) (s2 := s) (eR := eR) hlt ?_ hstore' hsp_rest
      simpa [callerE, e0] using hus0
    refine ⟨eF, heF_st, heF_uw, ?_, ?_, ?_, ?_⟩
    · show eF.nextFrame = nf + 2 * (m + 1)
      rw [heF_nf]; omega
    · intro sl hsl
      have h1 := heF_l1 sl hsl
      have h2 : lookupL l2s (encSlot 1 sl) = lookupL locs (encSlot 1 sl) := by
        rw [hl2s]
        rw [lookupL_set_ne _ _ _ _ (by simp only [iterAll191IterRefAt, encSlot]; omega)]
        rw [heR_l (encSlot 1 sl) (by intro sl2 hsl2; simp [callerE, e0, encSlot] <;> omega)]
        change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot 1 sl) = lookupL locs (encSlot 1 sl)
        rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
      exact Eq.trans h1 h2
    · intro sl hsl hsl5
      have h1 := heF_l sl hsl hsl5
      change lookupL eF.locs (encSlot fr sl) = lookupL l2s (encSlot fr sl) at h1
      have h2 : lookupL l2s (encSlot fr sl) = lookupL locs (encSlot fr sl) := by
        rw [hl2s]
        rw [lookupL_set_ne _ _ _ _ (by simp only [iterAll191IterRefAt, encSlot]; omega)]
        rw [heR_l (encSlot fr sl) (by intro sl2 hsl2; simp [callerE, e0, encSlot] <;> omega)]
        change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot fr sl) = lookupL locs (encSlot fr sl)
        rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
      exact Eq.trans h1 h2
    · exact hstep

theorem iterAll191_not_all_at (fr : Nat) (hfr : 2 ≤ fr) (j : Nat) :
    ∀ (curAddr endAddr nf : Nat) (locs : List (Nat × MVal)) (s : MState) (uw : UwState) (envV : MVal),
      curAddr + 8 * j < endAddr →
      fr < nf →
      (∃ lv, lookupL locs (encSlot fr 5) = some lv) →
      (∀ k : Nat, k < j → (∃ ew : W, lookupL s.mem (curAddr + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s.live (curAddr + 8 * k) = true)) →
      (∃ ew : W, lookupL s.mem (curAddr + 8 * j) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk s.live (curAddr + 8 * j) = true) →
      ∃ eF : CEnv, eF.st = s ∧ eF.uw = uw ∧ eF.nextFrame = nf + 2 * j + 2 ∧
        (∀ sl : Nat, sl < 1048576 → lookupL eF.locs (encSlot 1 sl) = lookupL locs (encSlot 1 sl)) ∧
        (∀ sl : Nat, sl < 1048576 → sl ≠ 5 → lookupL eF.locs (encSlot fr sl) = lookupL locs (encSlot fr sl)) ∧
        EvalSpec (.inIterAll charonAst_did191 (iterAll191IterRefAt fr) envV curAddr endAddr (CEnv.mk locs s uw fr nf)) (.cCallOk (MVal.b false) eF) := by
  induction j with
  | zero =>
    intro curAddr endAddr nf locs s uw envV hlt_a hfn hiter hpre hj
    have hlt : ¬ endAddr ≤ curAddr := by omega
    obtain ⟨ew0, hmem0, hew0, hha0⟩ := hj
    have hcur0 : curAddr + 8 * 0 = curAddr := by omega
    rw [hcur0] at hmem0 hha0
    let e0 : CEnv := CEnv.mk locs s uw fr nf
    let callerE : CEnv := { e0 with locs := setLocal e0.locs (encSlot e0.nextFrame 1) envV, nextFrame := e0.nextFrame + 1 }
    obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_l, hus0⟩ := closure191_user_spec callerE curAddr (encSlot e0.nextFrame 1) ew0
      (by simpa [callerE, e0] using hmem0) (by simpa [callerE, e0] using hha0)
    have hb : (ew0.toNat == 0) = false := by simp [hew0]
    rw [hb] at hus0
    have hstep : EvalSpec (.inIterAll charonAst_did191 (iterAll191IterRefAt fr) envV curAddr endAddr e0) (.cCallOk (MVal.b false) eR) := by
      apply evalSpec_iterAll_step_false (eR := eR) hlt
      simpa [callerE, e0] using hus0
    have hnf_eq : eR.nextFrame = nf + 2 := by rw [heR_nf] <;> simp [callerE, e0]
    refine ⟨eR, ?_, ?_, ?_, ?_, ?_, hstep⟩
    · simpa [callerE, e0] using heR_st
    · simpa [callerE, e0] using heR_uw
    · show eR.nextFrame = nf + 2 * 0 + 2
      omega
    · intro sl hsl
      rw [heR_l (encSlot 1 sl) (by intro sl2 hsl2; simp [callerE, e0, encSlot] <;> omega)]
      change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot 1 sl) = lookupL locs (encSlot 1 sl)
      rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
    · intro sl hsl hsl5
      rw [heR_l (encSlot fr sl) (by intro sl2 hsl2; simp [callerE, e0, encSlot] <;> omega)]
      change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot fr sl) = lookupL locs (encSlot fr sl)
      rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
  | succ m ih =>
    intro curAddr endAddr nf locs s uw envV hlt_a hfn hiter hpre hj
    have hlt : ¬ endAddr ≤ curAddr := by omega
    obtain ⟨ew0, hmem0, hew0, hha0⟩ := hpre 0 (by omega)
    have hcur0 : curAddr + 8 * 0 = curAddr := by omega
    rw [hcur0] at hmem0 hha0
    obtain ⟨lv0, hl0⟩ := hiter
    let e0 : CEnv := CEnv.mk locs s uw fr nf
    let callerE : CEnv := { e0 with locs := setLocal e0.locs (encSlot e0.nextFrame 1) envV, nextFrame := e0.nextFrame + 1 }
    obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_l, hus0⟩ := closure191_user_spec callerE curAddr (encSlot e0.nextFrame 1) ew0
      (by simpa [callerE, e0] using hmem0) (by simpa [callerE, e0] using hha0)
    have hb : (ew0.toNat == 0) = true := by simp [hew0]
    rw [hb] at hus0
    have hnf_eq : eR.nextFrame = nf + 2 := by rw [heR_nf] <;> simp [callerE, e0]
    have hst_eq : eR.st = s := by simpa [callerE, e0] using heR_st
    have hlu_caller : lookupL callerE.locs (iterAll191IterRefAt fr).baseAddr = some lv0 := by
      change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot fr 5) = some lv0
      rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
      exact hl0
    have hlu_eR : lookupL eR.locs (iterAll191IterRefAt fr).baseAddr = some lv0 := by
      rw [heR_l _ (by intro sl2 hsl2; simp [callerE, e0, iterAll191IterRefAt, encSlot] <;> omega)]
      exact hlu_caller
    have hstore : storeAtRef eR.st eR.locs (iterAll191IterRefAt fr)
        (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) =
        some (setLocal eR.locs (iterAll191IterRefAt fr).baseAddr (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]), eR.st) := by
      exact storeAtRef_local_nil (iterAll191IterRefAt_root fr) (iterAll191IterRefAt_path fr) hlu_eR
    set l2s : List (Nat × MVal) := setLocal eR.locs (iterAll191IterRefAt fr).baseAddr (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) with hl2s
    have hstore' : storeAtRef eR.st eR.locs (iterAll191IterRefAt fr)
        (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) =
        some (l2s, s) := by
      rw [← hst_eq]
      exact hstore
    have hiter_next : ∃ lv, lookupL l2s (iterAll191IterRefAt fr).baseAddr = some lv := by
      rw [hl2s]
      exact ⟨_, lookupL_set_self _ _ _⟩
    have hpre_next : ∀ k : Nat, k < m → (∃ ew : W, lookupL s.mem (curAddr + 8 + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s.live (curAddr + 8 + 8 * k) = true) := by
      intro k hk
      have hkk := hpre (k + 1) (by omega)
      have heq : curAddr + 8 * (k + 1) = curAddr + 8 + 8 * k := by omega
      rw [heq] at hkk
      exact hkk
    have hlt_next : (curAddr + 8) + 8 * m < endAddr := by omega
    have hj_next : (∃ ew : W, lookupL s.mem (curAddr + 8 + 8 * m) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk s.live (curAddr + 8 + 8 * m) = true) := by
      have h0 := hj
      have heq : curAddr + 8 * (m + 1) = curAddr + 8 + 8 * m := by omega
      rw [heq] at h0
      exact h0
    have hen_next : ({ eR with locs := l2s, st := s }) = CEnv.mk l2s s uw fr (nf + 2) := by
      cases eR with | mk l ss u ff nn => simp_all <;> exact ⟨rfl, rfl⟩
    have hrest0 := ih (curAddr + 8) endAddr (nf + 2) l2s s uw envV hlt_next (by omega) hiter_next hpre_next hj_next
    rw [← hen_next] at hrest0
    obtain ⟨eF, heF_st, heF_uw, heF_nf, heF_l1, heF_l, hsp_rest⟩ := hrest0
    have hstep : EvalSpec (.inIterAll charonAst_did191 (iterAll191IterRefAt fr) envV curAddr endAddr e0) (.cCallOk (MVal.b false) eF) := by
      apply evalSpec_iterAll_step_true (l2 := l2s) (s2 := s) (eR := eR) hlt ?_ hstore' hsp_rest
      simpa [callerE, e0] using hus0
    refine ⟨eF, heF_st, heF_uw, ?_, ?_, ?_, ?_⟩
    · show eF.nextFrame = nf + 2 * (m + 1) + 2
      rw [heF_nf]; omega
    · intro sl hsl
      have h1 := heF_l1 sl hsl
      have h2 : lookupL l2s (encSlot 1 sl) = lookupL locs (encSlot 1 sl) := by
        rw [hl2s]
        rw [lookupL_set_ne _ _ _ _ (by simp only [iterAll191IterRefAt, encSlot]; omega)]
        rw [heR_l (encSlot 1 sl) (by intro sl2 hsl2; simp [callerE, e0, encSlot] <;> omega)]
        change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot 1 sl) = lookupL locs (encSlot 1 sl)
        rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
      exact Eq.trans h1 h2
    · intro sl hsl hsl5
      have h1 := heF_l sl hsl hsl5
      change lookupL eF.locs (encSlot fr sl) = lookupL l2s (encSlot fr sl) at h1
      have h2 : lookupL l2s (encSlot fr sl) = lookupL locs (encSlot fr sl) := by
        rw [hl2s]
        rw [lookupL_set_ne _ _ _ _ (by simp only [iterAll191IterRefAt, encSlot]; omega)]
        rw [heR_l (encSlot fr sl) (by intro sl2 hsl2; simp [callerE, e0, encSlot] <;> omega)]
        change lookupL (setLocal locs (encSlot nf 1) envV) (encSlot fr sl) = lookupL locs (encSlot fr sl)
        rw [lookupL_set_ne _ _ _ _ (by simp only [encSlot]; omega)]
      exact Eq.trans h1 h2
    · exact hstep


theorem encSlot_eq_iff (f a b : Nat) : encSlot f a = encSlot f b ↔ a = b := by
  simp only [encSlot]
  constructor
  · intro h; omega
  · intro h; rw [h]

theorem encSlot_eq_ofNat_iff (f a : Nat) (k : Nat) : encSlot f a = k ↔ f * 1048576 + a = k := by
  simp only [encSlot]

end MirAlloc
