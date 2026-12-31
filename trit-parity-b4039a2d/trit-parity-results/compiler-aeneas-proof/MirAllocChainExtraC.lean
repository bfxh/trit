import MirAllocPChain

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem chain_assert_false_ublock_p (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (e : RV)
    (succ : Nat) (lbl : Nat) (P : Outcome → Prop) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .assertTerm e succ (UTarget.uBlock lbl))
    (he : evalR s1 l1 e = some (.b false))
    (hnext : ∀ f, K ≤ f → P (evalBlocks prog f fn l1 s1 lbl { code := PC_ASSERT_BASE + cur, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops })) :
    ∀ f, (K + 1) ≤ f → P (evalBlocks prog f fn locs s cur uw) := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, he]
  exact hnext m (by omega)

theorem chain_resume_p (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk)
    (P : Outcome → Prop) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .resume)
    (hnext : ∀ f, K ≤ f → P (.panicked uw1.code uw1.cblocks uw1.drops s1)) :
    ∀ f, (K + 1) ≤ f → P (evalBlocks prog f fn locs s cur uw) := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm]
  exact hnext m (by omega)

theorem chain_unreachable_p (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk)
    (P : Outcome → Prop) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .unreachable)
    (hnext : ∀ f, K ≤ f → P (.ub UB_UNREACH s1)) :
    ∀ f, (K + 1) ≤ f → P (evalBlocks prog f fn locs s cur uw) := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm]
  exact hnext m (by omega)

theorem pairInLive_of_mem (live : List (Nat × Nat)) (base byteSize : Nat) (h : (base, byteSize) ∈ live) :
    pairInLive live base byteSize = true := by
  induction live with
  | nil => simp at h
  | cons p rest ih =>
      simp only [pairInLive]
      split
      · rfl
      · rename_i hc
        apply ih
        simp only [List.mem_cons] at h
        cases h with
        | inl he => subst p; simp_all
        | inr hr => exact hr

theorem doDrop_dkVec_opt11_success (s : MState) (locs : List (Nat × MVal)) (tv : MVal) (uBase cap : Nat)
    (h11 : lookupL locs 11 = some (MVal.opt (some tv)))
    (hpc : vecPtrCap tv = some (uBase, cap))
    (hlive : 0 < cap → (uBase, cap * 8) ∈ s.live) :
    ∃ (ld : List (Nat × MVal)) (sd : MState), doDrop s locs DropKind.dkVec (PPlace.mk 11 [PStep.variant 1, PStep.field 0]) = .dOk ld sd := by
  have hfree : ∃ (s1 : MState), freeVecVal s tv = some s1 := by
    by_cases hcap : cap = 0
    · subst cap
      simp [freeVecVal, hpc]
    · have hmem : (uBase, cap * 8) ∈ s.live := hlive (by omega)
      have hpil := pairInLive_of_mem s.live uBase (cap * 8) hmem
      simp [freeVecVal, hpc, freeBlock, hcap, hpil]
  obtain ⟨s1, hfs1⟩ := hfree
  simp [doDrop, readPlace, goPlace, getField, projVariant, nthOpt, h11, hpc, hfs1, applyStore, goWTarget, wtAddStep, updateMValPath, setNth, setLocal, lookupL]

end MirAlloc
