import MirAllocAndPureLemmas
import MirAllocUDropField
import MirAllocUCallChain

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem doDrop_dkVec_local_live (s : MState) (locs : List (Nat × MVal)) (slot : Nat)
    (v : MVal) (uBase cap : Nat)
    (hinv : HeapInv s)
    (h : lookupL locs slot = some v)
    (hpc : vecPtrCap v = some (uBase, cap))
    (hcap : 0 < cap)
    (hlive : (uBase, cap * 8) ∈ s.live) :
    ∃ sFin, doDrop s locs .dkVec ⟨slot, []⟩ = .dOk (setLocal locs slot .undef) sFin ∧
      HeapInv sFin ∧
      sFin.nextPtr = s.nextPtr ∧
      sFin.allocLog = s.allocLog ∧
      sFin.freeLog = s.freeLog ++ [(uBase, cap * 8)] ∧
      (∀ p, p ∈ sFin.live ↔ (p ∈ s.live ∧ p.1 ≠ uBase)) ∧
      (uBase, cap * 8) ∉ sFin.live ∧
      (∀ a, (∀ i, i < cap → a ≠ uBase + 8*i) → lookupL sFin.mem a = lookupL s.mem a) := by
  have hcapne : cap ≠ 0 := by omega
  have hfv_eq : freeVecVal s v = freeBlock s uBase (cap * 8) :=
    freeVecVal_eq_freeBlock s v uBase cap hpc hcapne
  obtain ⟨s1, hfb, hlive1, hnext1, halog1, hflog1, hinv1, hundef1, hframe1⟩ :=
    freeBlock_spec s uBase (cap * 8) hinv (by omega) hlive
  have hfv : freeVecVal s v = some s1 := by rw [hfv_eq, hfb]
  have hrp : readPlace s locs ⟨slot, []⟩ = some v := by
    simp [readPlace, goPlace, h]
  have happ : applyStore s1 locs ⟨slot, []⟩ .undef = some (setLocal locs slot .undef, s1) :=
    applyStore_local_nil s1 locs slot .undef
  have hdd : doDrop s locs .dkVec ⟨slot, []⟩ = .dOk (setLocal locs slot .undef) s1 := by
    simp [doDrop, hrp, hpc, hfv, happ]
  refine ⟨s1, hdd, hinv1, hnext1, halog1, hflog1, ?_, ?_, ?_⟩
  · intro p
    exact hlive1 p
  · intro hm
    exact (freeBlock_live_not_mem_after s s1 uBase (cap * 8) (by omega) hfb) hm
  · intro a ha
    apply hframe1
    intro i hi
    exact ha i (by omega)

theorem doDrop_dkVec_local_cap0' (s : MState) (locs : List (Nat × MVal)) (slot : Nat)
    (v : MVal) (base : Nat)
    (h : lookupL locs slot = some v) (hpc : vecPtrCap v = some (base, 0)) :
    doDrop s locs .dkVec ⟨slot, []⟩ = .dOk (setLocal locs slot .undef) s :=
  doDrop_vec_cap0_local s locs slot v base h hpc

theorem evalNonFnCall_noShim (vals : List MVal) (locs : List (Nat × MVal)) (s : MState) :
    evalNonFnCall .ctNoAllocShim vals locs s = .cOk (MVal.prod []) locs s := by
  rfl

theorem evalNonFnCall_rustAlloc8 (sz : Nat) (locs : List (Nat × MVal)) (s : MState)
    (hsz : 0 < sz) (hsz8 : sz % 8 = 0) (hszmax : sz ≤ MAX_LAYOUT_SZ)
    (hsz64 : sz < 18446744073709551616) (hwrap : alignUp s.nextPtr 8 + sz < 18446744073709551616) :
    evalNonFnCall .ctRustAlloc [MVal.u (BitVec.ofNat 64 sz), MVal.u (BitVec.ofNat 64 8)] locs s =
      .cOk (MVal.ptr ⟨alignUp s.nextPtr 8, [], false⟩) locs (mallocBlock s sz 8).2 := by
  have hsz0 : sz ≠ 0 := by omega
  have hcond : ¬ (18446744073709551616 ≤ alignUp s.nextPtr 8 + sz) := by omega
  simp [evalNonFnCall, bv64_toNat_ofNat_lt sz hsz64, bv64_toNat_ofNat_lt 8 (by decide),
        hsz0, hsz8, hszmax, hcond] <;> (try omega)

theorem evalNonFnCall_rustAlloc8_spec (sz : Nat) (locs : List (Nat × MVal)) (s : MState)
    (hinv : HeapInv s) (hsz : 0 < sz) (hsz8 : sz % 8 = 0) (hszmax : sz ≤ MAX_LAYOUT_SZ)
    (hsz64 : sz < 18446744073709551616) (hwrap : alignUp s.nextPtr 8 + sz < 18446744073709551616) :
    ∃ s2, evalNonFnCall .ctRustAlloc [MVal.u (BitVec.ofNat 64 sz), MVal.u (BitVec.ofNat 64 8)] locs s =
        .cOk (MVal.ptr ⟨alignUp s.nextPtr 8, [], false⟩) locs s2 ∧
      (0 < alignUp s.nextPtr 8) ∧
      HeapInv s2 ∧
      s2.nextPtr = alignUp s.nextPtr 8 + sz ∧
      (alignUp s.nextPtr 8, sz) ∈ s2.live ∧
      s2.allocLog = s.allocLog ++ [(alignUp s.nextPtr 8, sz)] ∧
      s2.freeLog = s.freeLog ∧
      (∀ a, (∀ i, i < sz / 8 → a ≠ alignUp s.nextPtr 8 + 8*i) → lookupL s2.mem a = lookupL s.mem a) := by
  have hmb : mallocBlock s sz 8 = (alignUp s.nextPtr 8, (mallocBlock s sz 8).2) := by
    simp [mallocBlock]
  obtain ⟨hnext, hlive, hbelow, hmod, hinv', hliveiff, hundef, hframe⟩ :=
    mallocBlock_spec s sz 8 (alignUp s.nextPtr 8) (mallocBlock s sz 8).2 hinv hsz (by decide) hmb
  have halog : (mallocBlock s sz 8).2.allocLog = s.allocLog ++ [(alignUp s.nextPtr 8, sz)] := by
    simp [mallocBlock]
  refine ⟨(mallocBlock s sz 8).2, evalNonFnCall_rustAlloc8 sz locs s hsz hsz8 hszmax hsz64 hwrap,
          ?_, hinv', hnext, hlive, halog, ?_, ?_⟩
  · have hge := alignUp_ge s.nextPtr 8 (by decide)
    have hlo := hinv.next_lo
    have hhe : 0 < HEAP_LO := by decide
    omega
  · rfl
  · intro a ha
    apply hframe
    intro i hi
    exact ha i hi

end MirAlloc
