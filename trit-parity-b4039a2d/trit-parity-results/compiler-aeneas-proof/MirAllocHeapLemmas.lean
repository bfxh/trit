import MirAllocSemantics

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirAlloc

def HEAP_MIN_ADDR : Nat := 65536

structure HeapInv (s : MState) : Prop where
  next_lo : HEAP_LO ≤ s.nextPtr
  live_pos_bounds : ∀ p, p ∈ s.live → 0 < p.2 ∧ HEAP_MIN_ADDR ≤ p.1 ∧ p.1 + p.2 ≤ s.nextPtr
  live_disj : ∀ p, p ∈ s.live → ∀ q, q ∈ s.live → p ≠ q → p.1 + p.2 ≤ q.1 ∨ q.1 + q.2 ≤ p.1
  alog_pos_bounds : ∀ p, p ∈ s.allocLog → 0 < p.2 ∧ HEAP_MIN_ADDR ≤ p.1 ∧ p.1 + p.2 ≤ s.nextPtr
  alog_disj : ∀ p, p ∈ s.allocLog → ∀ q, q ∈ s.allocLog → p ≠ q → p.1 + p.2 ≤ q.1 ∨ q.1 + q.2 ≤ p.1

-- Pure interval-list helpers

def BelowNext (L : List (Nat × Nat)) (N : Nat) : Prop :=
  ∀ p, p ∈ L → p.1 + p.2 ≤ N

def PairDisj (L : List (Nat × Nat)) : Prop :=
  ∀ p, p ∈ L → ∀ q, q ∈ L → p ≠ q → p.1 + p.2 ≤ q.1 ∨ q.1 + q.2 ≤ p.1

theorem belowNext_cons (P : List (Nat × Nat)) (b sz : Nat)
    (hP : BelowNext P b) : BelowNext ((b, sz) :: P) (b + sz) := by
  intro p hp
  simp only [List.mem_cons] at hp
  cases hp with
  | inl heq =>
      subst p
      omega
  | inr hpold =>
      have hb := hP p hpold
      omega

theorem belowNext_snoc (P : List (Nat × Nat)) (b sz : Nat)
    (hP : BelowNext P b) : BelowNext (P ++ [(b, sz)]) (b + sz) := by
  intro p hp
  have hp' : p ∈ P ∨ p ∈ [(b, sz)] := List.mem_append.mp hp
  cases hp' with
  | inl hpP =>
      have hb := hP p hpP
      omega
  | inr hps =>
      have heq : p = (b, sz) := by simpa using hps
      subst p
      omega

theorem disj_cons (P : List (Nat × Nat)) (b sz : Nat)
    (hP : BelowNext P b) (hd : PairDisj P) : PairDisj ((b, sz) :: P) := by
  intro p hp q hq hne
  simp only [List.mem_cons] at hp hq
  cases hp with
  | inl heqp =>
      subst p
      cases hq with
      | inl heqq =>
          subst q
          exact absurd rfl hne
      | inr hqold =>
          have hb := hP q hqold
          right
          omega
  | inr hpold =>
      cases hq with
      | inl heqq =>
          subst q
          have hb := hP p hpold
          left
          omega
      | inr hqold =>
          exact hd p hpold q hqold hne

theorem disj_snoc (P : List (Nat × Nat)) (b sz : Nat)
    (hP : BelowNext P b) (hd : PairDisj P) : PairDisj (P ++ [(b, sz)]) := by
  intro p hp q hq hne
  have hp' : p ∈ P ∨ p ∈ [(b, sz)] := List.mem_append.mp hp
  have hq' : q ∈ P ∨ q ∈ [(b, sz)] := List.mem_append.mp hq
  cases hp' with
  | inl hpP =>
      cases hq' with
      | inl hqP => exact hd p hpP q hqP hne
      | inr hqs =>
          have heq : q = (b, sz) := by simpa using hqs
          subst q
          have hb := hP p hpP
          left
          omega
  | inr hps =>
      have heqp : p = (b, sz) := by simpa using hps
      subst p
      cases hq' with
      | inl hqP =>
          have hb := hP q hqP
          right
          omega
      | inr hqs =>
          have heqq : q = (b, sz) := by simpa using hqs
          subst q
          exact absurd rfl hne

theorem belowNext_of_mem_subset {L L' : List (Nat × Nat)} {N : Nat}
    (hsub : ∀ p, p ∈ L → p ∈ L') (hb : BelowNext L' N) : BelowNext L N := by
  intro p hp
  exact hb p (hsub p hp)

-- Generic lookup lemmas on association lists

theorem lookupL_append_of_none (l1 l2 : List (Nat × MVal)) (a : Nat) (h : lookupL l1 a = none) :
    lookupL (l1 ++ l2) a = lookupL l2 a := by
  induction l1 with
  | nil => rfl
  | cons hd rest ih =>
      obtain ⟨j, w⟩ := hd
      by_cases hj : j = a
      · subst a
        simp [lookupL] at h
      · have h' := h
        simp only [List.cons_append, lookupL, hj] at h' ⊢
        exact ih h'

theorem lookupL_append_of_some (l1 l2 : List (Nat × MVal)) (a : Nat) (v : MVal) (h : lookupL l1 a = some v) :
    lookupL (l1 ++ l2) a = some v := by
  induction l1 with
  | nil => simp [lookupL] at h
  | cons hd rest ih =>
      obtain ⟨j, w⟩ := hd
      by_cases hj : j = a
      · subst a
        simp [lookupL] at h ⊢
        exact h
      · simp only [List.cons_append, lookupL, hj] at h ⊢
        exact ih h

theorem lookupL_uninitWordsFrom_self (n : Nat) (cur i : Nat) (hi : i < n) :
    lookupL (uninitWordsFrom cur n) (cur + 8 * i) = some .undef := by
  induction n generalizing cur i with
  | zero => omega
  | succ k ih =>
      cases i with
      | zero => simp [uninitWordsFrom, lookupL]
      | succ j =>
          have hj : j < k := by omega
          have hne : cur ≠ (cur + 8) + 8 * j := by omega
          have haddr : cur + 8 * (j + 1) = (cur + 8) + 8 * j := by omega
          rw [haddr]
          simp only [uninitWordsFrom, lookupL, hne]
          exact ih (cur + 8) j hj

theorem lookupL_uninitWordsFrom_none (n : Nat) (cur a : Nat)
    (h : ∀ i, i < n → a ≠ cur + 8 * i) :
    lookupL (uninitWordsFrom cur n) a = none := by
  induction n generalizing cur with
  | zero => rfl
  | succ k ih =>
      have h0 : a ≠ cur + 8 * 0 := h 0 (by omega)
      have h0' : a ≠ cur := by
        intro he
        apply h0
        omega
      have hne : cur ≠ a := Ne.symm h0'
      have hrest : ∀ i, i < k → a ≠ (cur + 8) + 8 * i := by
        intro i hi hcon
        apply h (i + 1) (by omega)
        omega
      simp only [uninitWordsFrom, lookupL, hne]
      exact ih (cur + 8) hrest

theorem pairInLive_iff (live : List (Nat × Nat)) (base sz : Nat) :
    pairInLive live base sz = true ↔ (base, sz) ∈ live := by
  induction live with
  | nil => simp [pairInLive]
  | cons hd rest ih =>
      obtain ⟨b, s⟩ := hd
      simp only [pairInLive]
      split
      · next hc =>
          simp at hc
          obtain ⟨hb, hs⟩ := hc
          subst b
          subst s
          simp
      · next hc =>
          rw [ih, List.mem_cons]
          constructor
          · intro hm
            exact Or.inr hm
          · intro hm
            cases hm with
            | inl heq =>
                exfalso
                apply hc
                simp [Prod.ext_iff] at heq ⊢
                exact ⟨heq.1.symm, heq.2.symm⟩
            | inr hr => exact hr

theorem pairInLive_false_iff (live : List (Nat × Nat)) (base sz : Nat) :
    pairInLive live base sz = false ↔ (base, sz) ∉ live := by
  constructor
  · intro hf hm
    have ht : pairInLive live base sz = true := (pairInLive_iff live base sz).mpr hm
    rw [hf] at ht
    simp at ht
  · intro hn
    cases h : pairInLive live base sz with
    | true => exact absurd ((pairInLive_iff live base sz).mp h) hn
    | false => rfl

theorem HeapInv.live_pair_unique (s : MState) (hinv : HeapInv s) {p q : Nat × Nat}
    (hp : p ∈ s.live) (hq : q ∈ s.live) (hbase : p.1 = q.1) : p = q := by
  by_contra hne
  have hdp := hinv.live_pos_bounds p hp
  have hdq := hinv.live_pos_bounds q hq
  have hdisj := hinv.live_disj p hp q hq hne
  obtain ⟨hp1, -, -⟩ := hdp
  obtain ⟨hq1, -, -⟩ := hdq
  omega

theorem alignUp_ge (a al : Nat) (hal : 0 < al) : a ≤ alignUp a al := by
  have halne : al ≠ 0 := by omega
  have hdm := Nat.div_add_mod (a + al - 1) al
  have hmodlt := Nat.mod_lt (a + al - 1) hal
  have hcomm : al * ((a + al - 1) / al) = ((a + al - 1) / al) * al := Nat.mul_comm _ _
  rw [hcomm] at hdm
  unfold alignUp
  rw [ite_eq_right halne]
  omega

theorem alignUp_le (a al : Nat) (hal : 0 < al) : alignUp a al ≤ a + al - 1 := by
  have halne : al ≠ 0 := by omega
  unfold alignUp
  rw [ite_eq_right halne]
  exact Nat.div_mul_le_self (a + al - 1) al

theorem alignUp_mod (a al : Nat) (hal : 0 < al) : alignUp a al % al = 0 := by
  have halne : al ≠ 0 := by omega
  unfold alignUp
  rw [ite_eq_right halne]
  apply Nat.mod_eq_zero_of_dvd
  exact ⟨((a + al - 1) / al), Nat.mul_comm _ _⟩

-- freeBlock theorems

theorem freeBlock_none_of_not_mem (s : MState) (base sz : Nat) (hsz : sz ≠ 0) (hnot : (base, sz) ∉ s.live) :
    freeBlock s base sz = none := by
  have hb : pairInLive s.live base sz = false := (pairInLive_false_iff s.live base sz).mpr hnot
  simp [freeBlock, hsz, hb]

theorem freeBlock_spec (s : MState) (base sz : Nat) (hinv : HeapInv s) (hsz : 0 < sz) (hmem : (base, sz) ∈ s.live) :
    ∃ s', freeBlock s base sz = some s' ∧
      (∀ p, p ∈ s'.live ↔ (p ∈ s.live ∧ p.1 ≠ base)) ∧
      s'.nextPtr = s.nextPtr ∧
      s'.allocLog = s.allocLog ∧
      s'.freeLog = s.freeLog ++ [(base, sz)] ∧
      HeapInv s' ∧
      (∀ i, i < sz / 8 → lookupL s'.mem (base + 8*i) = some .undef) ∧
      (∀ a, (∀ i, i < sz / 8 → a ≠ base + 8*i) → lookupL s'.mem a = lookupL s.mem a) := by
  have hszne : sz ≠ 0 := by omega
  have hb : pairInLive s.live base sz = true := (pairInLive_iff s.live base sz).mpr hmem
  let s' : MState := {
    s with
    live := s.live.filter (fun q => !(q.1 == base))
    mem := uninitWordsFrom base (sz / 8) ++ s.mem
    freeLog := s.freeLog ++ [(base, sz)]
  }
  have hfs : freeBlock s base sz = some s' := by
    simp [freeBlock, hszne, hb, s']
  refine ⟨s', hfs, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro p
    simp only [s', List.mem_filter]
    constructor
    · rintro ⟨hp, hq⟩
      exact ⟨hp, by simpa using hq⟩
    · rintro ⟨hp, hqb⟩
      exact ⟨hp, by simp [hqb]⟩
  · rfl
  · rfl
  · rfl
  · constructor <;> (try dsimp only)
    · exact hinv.next_lo
    · intro p hp
      have hpm : p ∈ s.live := (List.mem_filter.mp hp).1
      exact hinv.live_pos_bounds p hpm
    · intro p hp q hq hne
      have hpm : p ∈ s.live := (List.mem_filter.mp hp).1
      have hqm : q ∈ s.live := (List.mem_filter.mp hq).1
      exact hinv.live_disj p hpm q hqm hne
    · intro p hp
      exact hinv.alog_pos_bounds p hp
    · intro p hp q hq hne
      exact hinv.alog_disj p hp q hq hne
  · intro i hi
    exact lookupL_append_of_some _ _ _ _ (lookupL_uninitWordsFrom_self (sz / 8) base i hi)
  · intro a ha
    exact lookupL_append_of_none _ _ _ (lookupL_uninitWordsFrom_none (sz / 8) base a ha)

theorem freeBlock_live_not_mem_after (s s' : MState) (base sz : Nat) (hsz : 0 < sz)
    (hs' : freeBlock s base sz = some s') : (base, sz) ∉ s'.live := by
  have hszne : sz ≠ 0 := by omega
  by_cases hp : pairInLive s.live base sz = true
  · simp [freeBlock, hszne, hp] at hs'
    subst s'
    simp [List.mem_filter]
  · have hpf : pairInLive s.live base sz = false := by
      cases h : pairInLive s.live base sz with
      | true => exact absurd h hp
      | false => rfl
    simp [freeBlock, hszne, hpf] at hs'

-- mallocBlock theorems

theorem mallocBlock_spec (s : MState) (sz al b : Nat) (s' : MState) (hinv : HeapInv s) (hsz : 0 < sz) (hal : 0 < al)
    (hmb : mallocBlock s sz al = (b, s')) :
    s'.nextPtr = b + sz ∧
    (b, sz) ∈ s'.live ∧
    (∀ p, p ∈ s.live → p.1 + p.2 ≤ b) ∧
    b % al = 0 ∧
    HeapInv s' ∧
    (∀ p, p ∈ s'.live ↔ (p = (b, sz) ∨ p ∈ s.live)) ∧
    (∀ i, i < sz / 8 → lookupL s'.mem (b + 8*i) = some .undef) ∧
    (∀ a, (∀ i, i < sz / 8 → a ≠ b + 8*i) → lookupL s'.mem a = lookupL s.mem a) := by
  simp only [mallocBlock, Prod.mk.injEq] at hmb
  obtain ⟨hb, hs'eq⟩ := hmb
  subst b
  subst s'
  have hge : s.nextPtr ≤ alignUp s.nextPtr al := alignUp_ge _ _ hal
  have hle : alignUp s.nextPtr al ≤ s.nextPtr + al - 1 := alignUp_le _ _ hal
  have hmod := alignUp_mod s.nextPtr al hal
  have hnlo := hinv.next_lo
  have hmin : HEAP_MIN_ADDR < HEAP_LO := by decide
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rfl
  · simp
  · intro p hp
    have hbds := hinv.live_pos_bounds p hp
    omega
  · exact hmod
  · constructor <;> (try dsimp only)
    · have hnlo := hinv.next_lo
      omega
    · intro p hp
      simp only [List.mem_cons] at hp
      cases hp with
      | inl heq =>
          subst p
          have hnlo := hinv.next_lo
          exact ⟨hsz, by omega, by omega⟩
      | inr hpold =>
          have hbds := hinv.live_pos_bounds p hpold
          exact ⟨hbds.1, hbds.2.1, by omega⟩
    · exact disj_cons _ _ _ (by intro q hq; have := hinv.live_pos_bounds q hq; omega) (hinv.live_disj)
    · intro p hp
      have hp' : p ∈ s.allocLog ++ [(alignUp s.nextPtr al, sz)] := hp
      have hp'' : p ∈ s.allocLog ∨ p = (alignUp s.nextPtr al, sz) := by simpa using hp'
      have hnlo := hinv.next_lo
      cases hp'' with
      | inl hpold =>
          have hbds := hinv.alog_pos_bounds p hpold
          exact ⟨hbds.1, hbds.2.1, by omega⟩
      | inr heq =>
          subst p
          exact ⟨hsz, by omega, by omega⟩
    · apply disj_snoc
      · intro q hq
        have hbds := hinv.alog_pos_bounds q hq
        omega
      · exact hinv.alog_disj
  · intro p
    simp only [List.mem_cons]
  · intro i hi
    exact lookupL_append_of_some _ _ _ _ (lookupL_uninitWordsFrom_self (sz / 8) _ i hi)
  · intro a ha
    exact lookupL_append_of_none _ _ _ (lookupL_uninitWordsFrom_none (sz / 8) _ a ha)

-- Drop glue theorems

theorem freeVecVal_eq_freeBlock (s : MState) (v : MVal) (base cap : Nat)
    (hpc : vecPtrCap v = some (base, cap)) (hcap : cap ≠ 0) :
    freeVecVal s v = freeBlock s base (cap * 8) := by
  simp [freeVecVal, hpc, hcap]

theorem doDrop_optNone_local (s : MState) (locs : List (Nat × MVal)) (slot : Nat)
    (h : lookupL locs slot = some (.opt none)) :
    doDrop s locs .dkOptVec ⟨slot, []⟩ = .dOk (setLocal locs slot .undef) s := by
  simp [doDrop, readPlace, goPlace, h, applyStore]

theorem doDrop_double_free_local (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v : MVal)
    (base cap : Nat) (h : lookupL locs slot = some v) (hpc : vecPtrCap v = some (base, cap))
    (hcap : 0 < cap) (hnot : (base, cap * 8) ∉ s.live) :
    doDrop s locs .dkVec ⟨slot, []⟩ = .dUb UB_FREE_INVALID s := by
  have hcapne : cap ≠ 0 := by omega
  have hfb : freeBlock s base (cap * 8) = none :=
    freeBlock_none_of_not_mem s base (cap * 8) (by omega) hnot
  have hfv : freeVecVal s v = none := by
    rw [freeVecVal_eq_freeBlock s v base cap hpc hcapne]
    exact hfb
  simp [doDrop, readPlace, goPlace, h, hpc, hfv]

theorem doDrop_live_vec_local (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v : MVal)
    (base cap : Nat) (hinv : HeapInv s) (h : lookupL locs slot = some v) (hpc : vecPtrCap v = some (base, cap))
    (hcap : 0 < cap) (hmem : (base, cap * 8) ∈ s.live) :
    ∃ s', doDrop s locs .dkVec ⟨slot, []⟩ = .dOk (setLocal locs slot .undef) s' ∧
      (∀ p, p ∈ s'.live ↔ (p ∈ s.live ∧ p.1 ≠ base)) ∧
      s'.nextPtr = s.nextPtr ∧
      s'.allocLog = s.allocLog ∧
      s'.freeLog = s.freeLog ++ [(base, cap * 8)] ∧
      HeapInv s' ∧
      (base, cap * 8) ∉ s'.live := by
  have hcapne : cap ≠ 0 := by omega
  obtain ⟨s', hfs, hlive, hnext, halog, hflog, hinv', hundef, hout⟩ :=
    freeBlock_spec s base (cap * 8) hinv (by omega) hmem
  have hfv : freeVecVal s v = some s' := by
    rw [freeVecVal_eq_freeBlock s v base cap hpc hcapne]
    exact hfs
  have hdd : doDrop s locs .dkVec ⟨slot, []⟩ = .dOk (setLocal locs slot .undef) s' := by
    simp [doDrop, readPlace, goPlace, h, hpc, hfv, hcapne, applyStore]
  refine ⟨s', hdd, hlive, hnext, halog, hflog, hinv', ?_⟩
  exact freeBlock_live_not_mem_after s s' base (cap * 8) (by omega) hfs

-- growOne capacity model lemmas (RawVec grow_amortized with min_non_zero_cap(8) = 4)

theorem minNonZeroCapU64_eight : minNonZeroCapU64 8 = 4 := by rfl

theorem growOneCap_eq (cap : Nat) : growOneCap cap = max (2 * cap) 4 := by
  simp [growOneCap, minNonZeroCapU64_eight]
  omega

theorem growOneCap_gt_cap (cap : Nat) : cap < growOneCap cap := by
  rw [growOneCap_eq]
  omega

theorem growOneCap_ge_double (cap : Nat) : 2 * cap ≤ growOneCap cap := by
  rw [growOneCap_eq]
  omega

theorem growOneCap_le_max_layout (cap : Nat) (hnc : growOneCap cap ≤ MAX_CAP_U64) :
    growOneCap cap * 8 ≤ MAX_LAYOUT_SZ := by
  have hmul := Nat.mul_le_mul_right 8 hnc
  have hconst : MAX_CAP_U64 * 8 = MAX_LAYOUT_SZ := by decide
  rw [hconst] at hmul
  exact hmul

def growOneCapTableB (l : List (Nat × Nat)) : Bool :=
  match l with
  | [] => true
  | p :: rest => (growOneCap p.1 == p.2) && growOneCapTableB rest

theorem growOneCap_native_measured_table :
    growOneCapTableB [(0, 4), (1, 4), (2, 4), (3, 6), (4, 8), (5, 10), (7, 14), (8, 16), (10, 20), (16, 32), (17, 34), (64, 128), (100, 200)] = true := by
  decide

end MirAlloc
