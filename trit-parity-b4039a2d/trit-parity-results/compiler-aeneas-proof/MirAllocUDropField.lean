import MirAllocUHeapOk

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem doDrop_optNone_mem_field (s : MState) (locs : List (Nat × MVal)) (slot tAddr : Nat)
    (lenV onesV : MVal)
    (h1 : lookupL locs slot = some (.ptr ⟨tAddr, [], false⟩))
    (hmem : lookupL s.mem tAddr = some (.prod [lenV, onesV, .opt none]))
    (hho : heapAddrOk s.live tAddr = true) :
    doDrop s locs .dkOptVec ⟨slot, [.deref, .field 2]⟩ =
      .dOk locs { s with mem := setLocal s.mem tAddr (.prod [lenV, onesV, .undef]) } := by
  simp [doDrop, readPlace, goPlace, readAtRef, readPurePath, applyStore, storeAtRef, goWTarget, wtAddStep,
    updateMValPath, setNth, getField, nthOpt, lookupL, setLocal, h1, hmem, hho]

theorem doDrop_optSome_mem_field_cap0 (s : MState) (locs : List (Nat × MVal)) (slot tAddr : Nat)
    (lenV onesV tv : MVal) (uBase : Nat)
    (h1 : lookupL locs slot = some (.ptr ⟨tAddr, [], false⟩))
    (hmem : lookupL s.mem tAddr = some (.prod [lenV, onesV, .opt (some tv)]))
    (hpc : vecPtrCap tv = some (uBase, 0))
    (hho : heapAddrOk s.live tAddr = true) :
    doDrop s locs .dkOptVec ⟨slot, [.deref, .field 2]⟩ =
      .dOk locs { s with mem := setLocal s.mem tAddr (.prod [lenV, onesV, .undef]) } := by
  simp [doDrop, readPlace, goPlace, readAtRef, readPurePath, applyStore, storeAtRef, goWTarget, wtAddStep,
    updateMValPath, setNth, getField, nthOpt, lookupL, setLocal, freeVecVal, h1, hmem, hpc, hho]

theorem doDrop_vec_cap0_local (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v : MVal) (base : Nat)
    (h : lookupL locs slot = some v) (hpc : vecPtrCap v = some (base, 0)) :
    doDrop s locs .dkVec ⟨slot, []⟩ = .dOk (setLocal locs slot .undef) s := by
  simp [doDrop, readPlace, goPlace, h, hpc, freeVecVal, applyStore]

theorem doDrop_optSome_mem_field_live (s : MState) (locs : List (Nat × MVal)) (slot tAddr : Nat)
    (lenV onesV tv : MVal) (uBase cap : Nat)
    (hinv : HeapInv s)
    (htAddr_lt : tAddr < HEAP_LO)
    (h1 : lookupL locs slot = some (.ptr ⟨tAddr, [], false⟩))
    (hmem : lookupL s.mem tAddr = some (.prod [lenV, onesV, .opt (some tv)]))
    (hpc : vecPtrCap tv = some (uBase, cap))
    (hcap : 0 < cap)
    (hlive : (uBase, cap * 8) ∈ s.live)
    (htAddr_not : ∀ i, i < cap → tAddr ≠ uBase + 8*i) :
    ∃ sFin, doDrop s locs .dkOptVec ⟨slot, [.deref, .field 2]⟩ = .dOk locs sFin ∧
      HeapInv sFin ∧
      sFin.nextPtr = s.nextPtr ∧
      sFin.allocLog = s.allocLog ∧
      sFin.freeLog = s.freeLog ++ [(uBase, cap * 8)] ∧
      (∀ p, p ∈ sFin.live ↔ (p ∈ s.live ∧ p.1 ≠ uBase)) ∧
      (uBase, cap * 8) ∉ sFin.live ∧
      lookupL sFin.mem tAddr = some (.prod [lenV, onesV, .undef]) ∧
      (∀ a, a ≠ tAddr → (∀ i, i < cap → a ≠ uBase + 8*i) →
        lookupL sFin.mem a = lookupL s.mem a) := by
  have hcapne : cap ≠ 0 := by omega
  have hho : heapAddrOk s.live tAddr = true := heapAddrOk_of_lt s.live tAddr htAddr_lt
  have hfv_eq : freeVecVal s tv = freeBlock s uBase (cap * 8) :=
    freeVecVal_eq_freeBlock s tv uBase cap hpc hcapne
  obtain ⟨s1, hfb, hlive1, hnext1, halog1, hflog1, hinv1, hundef1, hframe1⟩ :=
    freeBlock_spec s uBase (cap * 8) hinv (by omega) hlive
  have hho1 : heapAddrOk s1.live tAddr = true := heapAddrOk_of_lt s1.live tAddr htAddr_lt
  have hfv : freeVecVal s tv = some s1 := by rw [hfv_eq, hfb]
  have hmem1_eq : lookupL s1.mem tAddr = lookupL s.mem tAddr := by
    apply hframe1
    intro i hi heq
    exact (htAddr_not i (by omega)) heq
  have hmem1 : lookupL s1.mem tAddr = some (.prod [lenV, onesV, .opt (some tv)]) := by
    rw [hmem1_eq]
    exact hmem
  have happ : applyStore s1 locs ⟨slot, [.deref, .field 2]⟩ .undef =
      some (locs, { s1 with mem := setLocal s1.mem tAddr (.prod [lenV, onesV, .undef]) }) := by
    simp [applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readAtRef, readPurePath,
      getField, nthOpt, lookupL, setLocal, h1, hho1, hmem1]
  have hrp : readPlace s locs ⟨slot, [.deref, .field 2]⟩ = some (.opt (some tv)) := by
    simp [readPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, lookupL, h1, hmem, hho]
  have hdd : doDrop s locs .dkOptVec ⟨slot, [.deref, .field 2]⟩ =
      .dOk locs { s1 with mem := setLocal s1.mem tAddr (.prod [lenV, onesV, .undef]) } := by
    simp [doDrop, hrp, hpc, hfv, happ]
  refine ⟨{ s1 with mem := setLocal s1.mem tAddr (.prod [lenV, onesV, .undef]) }, hdd, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · exact ⟨hinv1.next_lo, hinv1.live_pos_bounds, hinv1.live_disj, hinv1.alog_pos_bounds, hinv1.alog_disj⟩
  · exact hnext1
  · exact halog1
  · exact hflog1
  · intro p
    exact hlive1 p
  · intro hm
    exact (freeBlock_live_not_mem_after s s1 uBase (cap * 8) (by omega) hfb) hm
  · exact lookupL_set_self s1.mem tAddr (.prod [lenV, onesV, .undef])
  · intro a ha hout
    have hl1 : lookupL { s1 with mem := setLocal s1.mem tAddr (.prod [lenV, onesV, .undef]) }.mem a =
        lookupL s1.mem a :=
      lookupL_set_ne s1.mem tAddr a (.prod [lenV, onesV, .undef]) (Ne.symm ha)
    have hl2 : lookupL s1.mem a = lookupL s.mem a := by
      apply hframe1
      intro i hi heq
      exact (hout i (by omega)) heq
    exact hl1.trans hl2

end MirAlloc
