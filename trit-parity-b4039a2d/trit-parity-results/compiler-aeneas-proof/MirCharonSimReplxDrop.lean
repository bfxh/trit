import MirAllocDropHdrSum

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

set_option linter.deprecated false

namespace MirAlloc

/-- Explicit terminal state of `freeBlock`, exposing the state expression hidden in
`freeBlock_spec`. -/
def freeBlockState (s : MState) (base sz : Nat) : MState :=
  { s with
    live := s.live.filter (fun q => !(q.1 == base))
    mem := uninitWordsFrom base (sz / 8) ++ s.mem
    freeLog := s.freeLog ++ [(base, sz)] }

theorem freeBlock_eq_freeBlockState (s : MState) (base sz : Nat)
    (hsz : 0 < sz) (hmem : (base, sz) ∈ s.live) :
    freeBlock s base sz = some (freeBlockState s base sz) := by
  have hszne : sz ≠ 0 := by omega
  have hb : pairInLive s.live base sz = true := (pairInLive_iff s.live base sz).mpr hmem
  simp [freeBlock, hszne, hb, freeBlockState]

/-- Explicit state after freeing a vector: no-op when capacity is zero, otherwise the
explicit `freeBlockState`. -/
def dropVecState (s : MState) (uBase cap : Nat) : MState :=
  if cap = 0 then s else freeBlockState s uBase (cap * 8)

theorem doDrop_dkVec_local_live_state (s : MState) (locs : List (Nat × MVal))
    (slot : Nat) (v : MVal) (uBase cap : Nat)
    (h : lookupL locs slot = some v) (hpc : vecPtrCap v = some (uBase, cap))
    (hcap : 0 < cap) (hlive : (uBase, cap * 8) ∈ s.live) :
    doDrop s locs .dkVec ⟨slot, []⟩ =
      .dOk (setLocal locs slot .undef) (dropVecState s uBase cap) := by
  have hcapne : cap ≠ 0 := by omega
  have hd : dropVecState s uBase cap = freeBlockState s uBase (cap * 8) := by
    simp [dropVecState, hcapne]
  rw [hd]
  have hfv_eq : freeVecVal s v = freeBlock s uBase (cap * 8) :=
    freeVecVal_eq_freeBlock s v uBase cap hpc hcapne
  have hfb : freeBlock s uBase (cap * 8) = some (freeBlockState s uBase (cap * 8)) :=
    freeBlock_eq_freeBlockState s uBase (cap * 8) (by omega) hlive
  have hfv : freeVecVal s v = some (freeBlockState s uBase (cap * 8)) := by
    rw [hfv_eq, hfb]
  have hrp : readPlace s locs ⟨slot, []⟩ = some v := by
    simp [readPlace, goPlace, h]
  have happ : applyStore (freeBlockState s uBase (cap * 8)) locs ⟨slot, []⟩ .undef =
      some (setLocal locs slot .undef, freeBlockState s uBase (cap * 8)) :=
    applyStore_local_nil _ _ _ _
  simp [doDrop, hrp, hpc, hfv, happ]

theorem doDrop_local_vec_sum_state (s : MState) (locs : List (Nat × MVal)) (slot : Nat)
    (v : MVal) (uB cap : Nat) (exAddrs : List Nat) (badBases : List Nat)
    (hinv : HeapInv s)
    (hslot : lookupL locs slot = some v)
    (hpc : vecPtrCap v = some (uB, cap))
    (hlive_u : 0 < cap → (uB, cap * 8) ∈ s.live)
    (hbad : 0 < cap → uB ∈ badBases) :
    doDrop s locs .dkVec ⟨slot, []⟩ =
      .dOk (setLocal locs slot .undef) (dropVecState s uB cap) := by
  by_cases hcap0 : cap = 0
  · subst cap
    have : dropVecState s uB 0 = s := by simp [dropVecState]
    rw [this]
    exact doDrop_vec_cap0_local s locs slot v uB hslot hpc
  · have hcap : 0 < cap := by omega
    have hd : dropVecState s uB cap = freeBlockState s uB (cap * 8) := by
      simp [dropVecState, hcap0]
    rw [hd]
    simpa [hd] using doDrop_dkVec_local_live_state s locs slot v uB cap hslot hpc hcap (hlive_u hcap)

/-- Explicit state after dropping the header option-vector of `uOld`. -/
def hdrDropState (s : MState) (tAddr : Nat) (lenV onesV : MVal) (uOld : Option MVal) : MState :=
  let upd : MState → MState := fun st =>
    { st with mem := setLocal st.mem tAddr (MVal.prod [lenV, onesV, MVal.undef]) }
  match uOld with
  | none => upd s
  | some tv =>
    match vecPtrCap tv with
    | none => upd s
    | some (uB, cap) =>
      if cap = 0 then upd s
      else upd (freeBlockState s uB (cap * 8))

theorem doDrop_optSome_mem_field_live_state (s : MState) (locs : List (Nat × MVal))
    (slot tAddr : Nat) (lenV onesV tv : MVal) (uBase cap : Nat)
    (hinv : HeapInv s) (htAddr_lt : tAddr < HEAP_LO)
    (h1 : lookupL locs slot = some (.ptr ⟨tAddr, [], false⟩))
    (hmem : lookupL s.mem tAddr = some (.prod [lenV, onesV, .opt (some tv)]))
    (hpc : vecPtrCap tv = some (uBase, cap)) (hcap : 0 < cap)
    (hlive : (uBase, cap * 8) ∈ s.live)
    (htAddr_not : ∀ i, i < cap → tAddr ≠ uBase + 8 * i) :
    doDrop s locs .dkOptVec ⟨slot, [.deref, .field 2]⟩ =
      .dOk locs { freeBlockState s uBase (cap * 8) with
        mem := setLocal (freeBlockState s uBase (cap * 8)).mem tAddr
          (MVal.prod [lenV, onesV, MVal.undef]) } := by
  have hcapne : cap ≠ 0 := by omega
  have hho : heapAddrOk s.live tAddr = true := heapAddrOk_of_lt s.live tAddr htAddr_lt
  have hfv_eq : freeVecVal s tv = freeBlock s uBase (cap * 8) :=
    freeVecVal_eq_freeBlock s tv uBase cap hpc hcapne
  have hfb : freeBlock s uBase (cap * 8) = some (freeBlockState s uBase (cap * 8)) :=
    freeBlock_eq_freeBlockState s uBase (cap * 8) (by omega) hlive
  obtain ⟨s1, hfb_spec, hlive1, hnext1, halog1, hflog1, hinv1, hundef1, hframe1⟩ :=
    freeBlock_spec s uBase (cap * 8) hinv (by omega) hlive
  rw [hfb] at hfb_spec
  injection hfb_spec with hs1
  subst hs1
  have hfv : freeVecVal s tv = some (freeBlockState s uBase (cap * 8)) := by
    rw [hfv_eq, hfb]
  have hho1 : heapAddrOk (freeBlockState s uBase (cap * 8)).live tAddr = true :=
    heapAddrOk_of_lt (freeBlockState s uBase (cap * 8)).live tAddr htAddr_lt
  have hmem1_eq : lookupL (freeBlockState s uBase (cap * 8)).mem tAddr =
      lookupL s.mem tAddr := by
    apply hframe1
    intro i hi heq
    exact (htAddr_not i (by omega)) heq
  have hmem1 : lookupL (freeBlockState s uBase (cap * 8)).mem tAddr =
      some (.prod [lenV, onesV, .opt (some tv)]) := by
    rw [hmem1_eq]; exact hmem
  have happ : applyStore (freeBlockState s uBase (cap * 8)) locs ⟨slot, [.deref, .field 2]⟩ .undef =
      some (locs, { freeBlockState s uBase (cap * 8) with
        mem := setLocal (freeBlockState s uBase (cap * 8)).mem tAddr
          (MVal.prod [lenV, onesV, MVal.undef]) }) := by
    simp [applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readAtRef, readPurePath,
      getField, nthOpt, lookupL, setLocal, h1, hho1, hmem1]
  have hdd : doDrop s locs .dkOptVec ⟨slot, [.deref, .field 2]⟩ =
      .dOk locs { freeBlockState s uBase (cap * 8) with
        mem := setLocal (freeBlockState s uBase (cap * 8)).mem tAddr
          (MVal.prod [lenV, onesV, MVal.undef]) } := by
    simp [doDrop, readPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, lookupL, setLocal, h1, hmem, hho,
      hpc, hfv, happ]
  exact hdd

/-- Explicit terminal state of the zero-result REPL path (header dropped and cleared,
then the result vector released). -/
def replZeroFin (s : MState) (lenV onesV : MVal) (uOld : Option MVal) (uBase cap : Nat) : MState :=
  dropVecState { hdrDropState s T_SELF lenV onesV uOld with
    mem := setLocal (hdrDropState s T_SELF lenV onesV uOld).mem T_SELF
      (MVal.prod [lenV, onesV, MVal.opt none]) } uBase cap

/-- Explicit terminal state of the non-zero-result REPL path (header dropped and overwritten
with the header carrying the returned vector option). -/
def replNzFin (s : MState) (lenV onesV : MVal) (uOld : Option MVal)
    (uBase cap : Nat) (xs : List W) : MState :=
  { hdrDropState s T_SELF lenV onesV uOld with
    mem := setLocal (hdrDropState s T_SELF lenV onesV uOld).mem T_SELF
      (MVal.prod [lenV, onesV, MVal.opt (some (vecValA uBase cap xs.length))]) }

theorem doDrop_hdr_unk_sum_state (s : MState) (locs : List (Nat × MVal)) (slot tAddr : Nat)
    (lenV onesV : MVal) (uOld : Option MVal) (badBases : List Nat)
    (hinv : HeapInv s) (ht_lo : tAddr < HEAP_LO)
    (hslot : lookupL locs slot = some (MVal.ptr ⟨tAddr, [], false⟩))
    (hmem : lookupL s.mem tAddr = some (MVal.prod [lenV, onesV, MVal.opt uOld]))
    (hvec : ∀ tv, uOld = some tv → ∃ uB cap, vecPtrCap tv = some (uB, cap))
    (hlive_u : ∀ tv uB cap, uOld = some tv → vecPtrCap tv = some (uB, cap) → 0 < cap → (uB, cap * 8) ∈ s.live)
    (ht_not : ∀ uB cap, (uB, cap * 8) ∈ s.live → ∀ i : Nat, tAddr ≠ uB + 8 * i)
    (hbad : ∀ tv uB c, uOld = some tv → vecPtrCap tv = some (uB, c) → uB ∈ badBases) :
    doDrop s locs .dkOptVec ⟨slot, [.deref, .field 2]⟩ = .dOk locs (hdrDropState s tAddr lenV onesV uOld) := by
  have hho : heapAddrOk s.live tAddr = true := heapAddrOk_of_lt s.live tAddr ht_lo
  cases uOld with
  | none =>
    simp [hdrDropState]
    exact doDrop_optNone_mem_field s locs slot tAddr lenV onesV hslot hmem hho
  | some tv =>
    obtain ⟨uB, cap, hpc⟩ := hvec tv rfl
    by_cases hcap0 : cap = 0
    · subst cap
      simp [hdrDropState, hpc]
      exact doDrop_optSome_mem_field_cap0 s locs slot tAddr lenV onesV tv uB hslot hmem hpc hho
    · have hcap : 0 < cap := by omega
      have hlive := hlive_u tv uB cap rfl hpc hcap
      have ht_n := ht_not uB cap hlive
      simp [hdrDropState, hpc, hcap0]
      exact doDrop_optSome_mem_field_live_state s locs slot tAddr lenV onesV tv uB cap
        hinv ht_lo hslot hmem hpc hcap hlive (by intro i hi; exact ht_n i)

end MirAlloc
