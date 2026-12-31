import MirAllocHeapLemmas
import MirAllocSymShape

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

/-- Result specification for a successful `malloc` of `sz` bytes with alignment `al` at base `b`. -/
structure MallocSpecResult (s s' : MState) (b sz : Nat) : Prop where
  next_eq : s'.nextPtr = b + sz
  live_self : (b, sz) ∈ s'.live
  below_old : ∀ p, p ∈ s.live → p.1 + p.2 ≤ b
  live_iff : ∀ p, p ∈ s'.live ↔ (p = (b, sz) ∨ p ∈ s.live)
  alog_eq : s'.allocLog = s.allocLog ++ [(b, sz)]
  flog_eq : s'.freeLog = s.freeLog
  heap_inv : HeapInv s'
  undef_words : ∀ i, i < sz / 8 → lookupL s'.mem (b + 8*i) = some .undef
  mem_frame : ∀ a, (∀ i, i < sz / 8 → a ≠ b + 8*i) → lookupL s'.mem a = lookupL s.mem a

/-- Result specification for a successful `free` of `(base, sz)`. -/
structure FreeSpecResult (s s' : MState) (base sz : Nat) : Prop where
  live_iff : ∀ p, p ∈ s'.live ↔ (p ∈ s.live ∧ p.1 ≠ base)
  next_eq : s'.nextPtr = s.nextPtr
  alog_eq : s'.allocLog = s.allocLog
  flog_eq : s'.freeLog = s.freeLog ++ [(base, sz)]
  heap_inv : HeapInv s'
  undef_words : ∀ i, i < sz / 8 → lookupL s'.mem (base + 8*i) = some .undef
  mem_frame : ∀ a, (∀ i, i < sz / 8 → a ≠ base + 8*i) → lookupL s'.mem a = lookupL s.mem a

/-- Abstract heap allocator contract parameterized over `mallocOp` and `freeOp` transition functions.
Proved here for the concrete bump allocator `mallocBlock`/`freeBlock`; any other allocator (including
a contract satisfying an external OS `malloc`/`free` FFI model) satisfying these fields instantiates it. -/
structure AllocContract (mallocOp : Nat → Nat → MState → Option (Nat × MState))
    (freeOp : Nat → Nat → MState → Option MState) : Prop where
  malloc_ok : ∀ s sz al b s', HeapInv s → 0 < sz → 0 < al → mallocOp sz al s = some (b, s') →
      b % al = 0 ∧ MallocSpecResult s s' b sz
  free_ok : ∀ s base sz s', HeapInv s → 0 < sz → (base, sz) ∈ s.live → freeOp base sz s = some s' →
      FreeSpecResult s s' base sz
  free_not_mem : ∀ s base sz, sz ≠ 0 → (base, sz) ∉ s.live → freeOp base sz s = none
  free_zero : ∀ s base, freeOp base 0 s = some s
  free_exists : ∀ s base sz, HeapInv s → 0 < sz → (base, sz) ∈ s.live → ∃ s', freeOp base sz s = some s'

def bumpMallocOp : Nat → Nat → MState → Option (Nat × MState) :=
  fun sz al s => some (mallocBlock s sz al)

def bumpFreeOp : Nat → Nat → MState → Option MState :=
  fun base sz s => freeBlock s base sz

theorem bumpAllocContract : AllocContract bumpMallocOp bumpFreeOp := by
  constructor
  · intro s sz al b s' hinv hsz hal hm
    have hm' : mallocBlock s sz al = (b, s') := Option.some.inj hm
    obtain ⟨hnext, hlive, hbelow, hmod, hinv', hliveiff, hundef, hframe⟩ :=
      mallocBlock_spec s sz al b s' hinv hsz hal hm'
    have hrec : (alignUp s.nextPtr al,
        { s with
          live := (alignUp s.nextPtr al, sz) :: s.live
          mem := uninitWordsFrom (alignUp s.nextPtr al) (sz / 8) ++ s.mem
          nextPtr := alignUp s.nextPtr al + sz
          allocLog := s.allocLog ++ [(alignUp s.nextPtr al, sz)] }) = (b, s') := by
      exact hm'
    simp only [Prod.mk.injEq] at hrec
    obtain ⟨hb, hs'⟩ := hrec
    subst b
    subst s'
    exact ⟨hmod, ⟨hnext, hlive, hbelow, hliveiff, rfl, rfl, hinv', hundef, hframe⟩⟩
  · intro s base sz s' hinv hsz hmem hf
    have hf' : freeBlock s base sz = some s' := hf
    obtain ⟨s'', hfs, hlive, hnext, halog, hflog, hinv', hundef, hframe⟩ :=
      freeBlock_spec s base sz hinv hsz hmem
    have heq : s' = s'' := by
      have h1 : some s' = some s'' := by rw [← hf', hfs]
      exact Option.some.inj h1
    subst s'
    exact ⟨hlive, hnext, halog, hflog, hinv', hundef, hframe⟩
  · intro s base sz hsz hnot
    exact freeBlock_none_of_not_mem s base sz hsz hnot
  · intro s base
    rfl
  · intro s base sz hinv hsz hmem
    have hszne : sz ≠ 0 := by omega
    have hb : pairInLive s.live base sz = true := (pairInLive_iff s.live base sz).mpr hmem
    refine ⟨{ s with live := s.live.filter (fun q => !(q.1 == base)), mem := uninitWordsFrom base (sz / 8) ++ s.mem, freeLog := s.freeLog ++ [(base, sz)] }, ?_⟩
    simp [bumpFreeOp, freeBlock, hszne, hb]

-- Contract-parametric lemmas (use ONLY `hcon : AllocContract`, never `mallocBlock`/`freeBlock` definitions)

theorem contract_free_not_live_after (mallocOp freeOp) (hcon : AllocContract mallocOp freeOp)
    (s s' : MState) (base sz : Nat) (hinv : HeapInv s) (hsz : 0 < sz) (hmem : (base, sz) ∈ s.live)
    (hf : freeOp base sz s = some s') : (base, sz) ∉ s'.live := by
  have hres := hcon.free_ok s base sz s' hinv hsz hmem hf
  intro hm
  have hiff := (hres.live_iff (base, sz)).mp hm
  have hne : base ≠ base := hiff.2
  exact absurd rfl hne

theorem contract_double_free_none (mallocOp freeOp) (hcon : AllocContract mallocOp freeOp)
    (s s1 : MState) (base sz : Nat) (hinv : HeapInv s) (hsz : 0 < sz) (hmem : (base, sz) ∈ s.live)
    (hf1 : freeOp base sz s = some s1) : freeOp base sz s1 = none := by
  have hnot : (base, sz) ∉ s1.live :=
    contract_free_not_live_after mallocOp freeOp hcon s s1 base sz hinv hsz hmem hf1
  exact hcon.free_not_mem s1 base sz (by omega) hnot

theorem contract_free_live_of_ne_base (mallocOp freeOp) (hcon : AllocContract mallocOp freeOp)
    (s s' : MState) (base sz b sz2 : Nat) (hinv : HeapInv s) (hsz : 0 < sz) (hmem : (base, sz) ∈ s.live)
    (hf : freeOp base sz s = some s') (hp : (b, sz2) ∈ s.live) (hne : b ≠ base) :
    (b, sz2) ∈ s'.live := by
  have hres := hcon.free_ok s base sz s' hinv hsz hmem hf
  exact (hres.live_iff (b, sz2)).mpr ⟨hp, hne⟩

theorem contract_malloc_preserves_old_live (mallocOp freeOp) (hcon : AllocContract mallocOp freeOp)
    (s s' : MState) (b sz al : Nat) (hinv : HeapInv s) (hsz : 0 < sz) (hal : 0 < al)
    (hm : mallocOp sz al s = some (b, s')) (p : Nat × Nat) (hp : p ∈ s.live) : p ∈ s'.live := by
  have hres := hcon.malloc_ok s sz al b s' hinv hsz hal hm
  exact (hres.2.live_iff p).mpr (Or.inr hp)

theorem contract_malloc_allocLog_mem (mallocOp freeOp) (hcon : AllocContract mallocOp freeOp)
    (s s' : MState) (b sz al : Nat) (hinv : HeapInv s) (hsz : 0 < sz) (hal : 0 < al)
    (hm : mallocOp sz al s = some (b, s')) : (b, sz) ∈ s'.allocLog := by
  have hres := (hcon.malloc_ok s sz al b s' hinv hsz hal hm).2
  rw [hres.alog_eq]
  simp

theorem contract_malloc_freeLog_unchanged (mallocOp freeOp) (hcon : AllocContract mallocOp freeOp)
    (s s' : MState) (b sz al : Nat) (hinv : HeapInv s) (hsz : 0 < sz) (hal : 0 < al)
    (hm : mallocOp sz al s = some (b, s')) : s'.freeLog = s.freeLog :=
  (hcon.malloc_ok s sz al b s' hinv hsz hal hm).2.flog_eq

-- Contract-parametric Vec free and Drop glue

def freeVecWith (freeOp : Nat → Nat → MState → Option MState) (s : MState) (v : MVal) : Option MState :=
  match vecPtrCap v with
  | some (base, cap) => if cap = 0 then some s else freeOp base (cap * 8) s
  | none => none

def doDropWith (freeOp : Nat → Nat → MState → Option MState) (s : MState) (locs : List (Nat × MVal))
    (dk : DropKind) (p : PPlace) : DropRes :=
  match readPlace s locs p with
  | none => .dUb UB_DROP_BADVAL s
  | some v =>
      let targetOpt : Option MVal :=
        match dk with
        | .dkOptVec =>
            match v with
            | .opt (some tv) => some tv
            | _ => none
        | .dkVec => some v
      match dk, v, targetOpt with
      | .dkOptVec, .opt none, _ =>
          match applyStore s locs p .undef with
          | some (l', s') => .dOk l' s'
          | none => .dUb UB_DROP_BADVAL s
      | _, _, some tv =>
          match vecPtrCap tv with
          | none => .dUb UB_DROP_BADVAL s
          | some _ =>
              match freeVecWith freeOp s tv with
              | none => .dUb UB_FREE_INVALID s
              | some s1 =>
                  match applyStore s1 locs p .undef with
                  | some (l', s') => .dOk l' s'
                  | none => .dUb UB_DROP_BADVAL s1
      | _, _, none => .dUb UB_DROP_BADVAL s

theorem freeVecWith_bump_eq (s : MState) (v : MVal) : freeVecWith bumpFreeOp s v = freeVecVal s v := by
  unfold freeVecWith freeVecVal bumpFreeOp
  cases hpc : vecPtrCap v with
  | none => rfl
  | some p =>
      obtain ⟨base, cap⟩ := p
      by_cases hc : cap = 0 <;> simp [hc]

theorem doDropWith_bump_eq (freeOp : Nat → Nat → MState → Option MState) (hfo : freeOp = bumpFreeOp) :
    ∀ (s : MState) (locs : List (Nat × MVal)) (dk : DropKind) (p : PPlace),
      doDropWith freeOp s locs dk p = doDrop s locs dk p := by
  subst freeOp
  intro s locs dk p
  simp only [doDropWith, doDrop, freeVecWith_bump_eq] <;> rfl

theorem freeVecWith_none_of_not_live (mallocOp : Nat → Nat → MState → Option (Nat × MState)) (freeOp : Nat → Nat → MState → Option MState)
    (hcon : AllocContract mallocOp freeOp) (s : MState) (v : MVal) (base cap : Nat)
    (hpc : vecPtrCap v = some (base, cap)) (hcap : 0 < cap) (hnot : (base, cap * 8) ∉ s.live) :
    freeVecWith freeOp s v = none := by
  unfold freeVecWith
  rw [hpc]
  have hne : cap ≠ 0 := by omega
  simp only [hne, ↓reduceIte]
  exact hcon.free_not_mem s base (cap * 8) (by omega) hnot

theorem doDropWith_double_free_local (mallocOp : Nat → Nat → MState → Option (Nat × MState)) (freeOp : Nat → Nat → MState → Option MState)
    (hcon : AllocContract mallocOp freeOp) (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v : MVal)
    (base cap : Nat) (h : lookupL locs slot = some v) (hpc : vecPtrCap v = some (base, cap))
    (hcap : 0 < cap) (hnot : (base, cap * 8) ∉ s.live) :
    doDropWith freeOp s locs .dkVec ⟨slot, []⟩ = .dUb UB_FREE_INVALID s := by
  have hfv : freeVecWith freeOp s v = none :=
    freeVecWith_none_of_not_live mallocOp freeOp hcon s v base cap hpc hcap hnot
  simp [doDropWith, readPlace, goPlace, h, hpc, hfv]

theorem doDropWith_live_local (mallocOp : Nat → Nat → MState → Option (Nat × MState)) (freeOp : Nat → Nat → MState → Option MState)
    (hcon : AllocContract mallocOp freeOp) (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v : MVal)
    (base cap : Nat) (hinv : HeapInv s) (h : lookupL locs slot = some v) (hpc : vecPtrCap v = some (base, cap))
    (hcap : 0 < cap) (hmem : (base, cap * 8) ∈ s.live) :
    ∃ s', doDropWith freeOp s locs .dkVec ⟨slot, []⟩ = .dOk (setLocal locs slot .undef) s' ∧
      FreeSpecResult s s' base (cap * 8) ∧ (base, cap * 8) ∉ s'.live := by
  have hcapne : cap ≠ 0 := by omega
  have hfv : freeVecWith freeOp s v = freeOp base (cap * 8) s := by
    simp [freeVecWith, hpc, hcapne]
  cases hfo : freeOp base (cap * 8) s with
  | none =>
      exfalso
      obtain ⟨s', hs'⟩ := hcon.free_exists s base (cap * 8) hinv (by omega) hmem
      rw [hfo] at hs'
      simp at hs'
  | some s1 =>
      have hfr : freeOp base (cap * 8) s = some s1 := hfo
      have hres : FreeSpecResult s s1 base (cap * 8) := hcon.free_ok s base (cap * 8) s1 hinv (by omega) hmem hfr
      have hfv1 : freeVecWith freeOp s v = some s1 := by rw [hfv, hfr]
      have hdd : doDropWith freeOp s locs .dkVec ⟨slot, []⟩ = .dOk (setLocal locs slot .undef) s1 := by
        simp [doDropWith, readPlace, goPlace, h, hpc, hfv1, applyStore, setLocal]
      refine ⟨s1, hdd, hres, ?_⟩
      intro hm
      have hiff := (hres.live_iff (base, cap * 8)).mp hm
      exact hiff.2 rfl

end MirAlloc
