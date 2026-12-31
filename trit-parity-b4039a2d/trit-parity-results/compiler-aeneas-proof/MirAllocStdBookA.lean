import MirAllocStdModelRefined

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def SBookEq (s1 s2 : StdChain.SState) : Prop :=
  s1.live = s2.live ∧ s1.nextPtr = s2.nextPtr ∧ s1.allocLog = s2.allocLog ∧ s1.freeLog = s2.freeLog

theorem sBookEq_refl (s : StdChain.SState) : SBookEq s s := ⟨rfl, rfl, rfl, rfl⟩

theorem sBookEq_symm {a b : StdChain.SState} (h : SBookEq a b) : SBookEq b a :=
  ⟨h.1.symm, h.2.1.symm, h.2.2.1.symm, h.2.2.2.symm⟩

theorem sBookEq_trans {a b c : StdChain.SState} (h1 : SBookEq a b) (h2 : SBookEq b c) : SBookEq a c :=
  ⟨h1.1.trans h2.1, h1.2.1.trans h2.2.1, h1.2.2.1.trans h2.2.2.1, h1.2.2.2.trans h2.2.2.2⟩

theorem stdOsConfig2_ffi_eq : StdChain.stdOsConfig2.ffi = StdChain.stdOsFFI2 := rfl

theorem stdOsConfig2_dynCall_eq (a : StdChain.SVal) (b : List StdChain.SVal) (c : StdChain.SState) :
    StdChain.stdOsConfig2.dynCall a b c = StdChain.SFFIRes.cDiv c := rfl

theorem sevalStmts_book_calls (cfg : StdChain.SConfig) (h : Nat) (stmts : List StdChain.SSt)
    (s s1 : StdChain.SState) (hrun : StdChain.sevalStmts cfg h stmts s = some s1) :
    SBookEq s s1 ∧ s1.calls = s.calls := by
  induction stmts generalizing s s1 with
  | nil =>
      simp only [StdChain.sevalStmts, Option.some.injEq] at hrun
      subst s1
      exact ⟨sBookEq_refl s, rfl⟩
  | cons st rest ih =>
      cases st with
      | sAssign slot e =>
          cases hrv : StdChain.sevalRV cfg s h e with
          | none => simp [StdChain.sevalStmts, hrv] at hrun
          | some v =>
              have hrun' : StdChain.sevalStmts cfg h rest { s with mem := StdChain.sset s.mem (StdChain.locKey h slot) v } = some s1 := by
                simpa only [StdChain.sevalStmts, hrv] using hrun
              obtain ⟨hb1, hc1⟩ := ih _ _ hrun'
              have hb0 : SBookEq s { s with mem := StdChain.sset s.mem (StdChain.locKey h slot) v } := ⟨rfl, rfl, rfl, rfl⟩
              exact ⟨sBookEq_trans hb0 hb1, hc1⟩

theorem pureLeaf_book_eq (fid : Nat) (vals : List StdChain.SVal) (s : StdChain.SState) (rv : StdChain.SVal) (s2 : StdChain.SState)
    (hrun : StdChain.pureLeaf fid vals s = some (rv, s2)) : s2 = s := by
  unfold StdChain.pureLeaf at hrun
  repeat' first | split at hrun
  all_goals simp_all

def FfiBookStep (fid : Nat) (vals : List StdChain.SVal) (s_mid s_next : StdChain.SState) : Prop :=
  ∃ (rv : StdChain.SVal) (s_after : StdChain.SState),
    StdChain.stdOsFFI2 fid vals s_mid = StdChain.SFFIRes.cRet rv s_after ∧ SBookEq s_after s_next

def FfiBook (L : List (Nat × List StdChain.SVal)) (s_init s_fin : StdChain.SState) : Prop :=
  match L with
  | [] => SBookEq s_init s_fin
  | hd :: rest => ∃ s_mid s_next, SBookEq s_init s_mid ∧ FfiBookStep hd.1 hd.2 s_mid s_next ∧ FfiBook rest s_next s_fin

theorem ffiBook_nil_eq (s s' : StdChain.SState) : FfiBook [] s s' = SBookEq s s' := rfl

theorem ffiBook_cons_eq (hd : Nat × List StdChain.SVal) (rest : List (Nat × List StdChain.SVal)) (s s' : StdChain.SState) :
    FfiBook (hd :: rest) s s' =
      ∃ s_mid s_next, SBookEq s s_mid ∧ FfiBookStep hd.1 hd.2 s_mid s_next ∧ FfiBook rest s_next s' := rfl

theorem ffiBook_left_congr (L : List (Nat × List StdChain.SVal)) :
    ∀ {s s' s_fin : StdChain.SState}, SBookEq s' s → FfiBook L s s_fin → FfiBook L s' s_fin := by
  induction L with
  | nil =>
      intro s s' s_fin heq h
      rw [ffiBook_nil_eq] at h ⊢
      exact sBookEq_trans heq h
  | cons hd rest ih =>
      intro s s' s_fin heq h
      rw [ffiBook_cons_eq] at h ⊢
      obtain ⟨s_mid, s_next, hsm, hstep, hrest⟩ := h
      exact ⟨s_mid, s_next, sBookEq_trans heq hsm, hstep, ih (sBookEq_refl s_next) hrest⟩

theorem FfiBook_append (L1 L2 : List (Nat × List StdChain.SVal)) :
    ∀ {s1 s2 s3 : StdChain.SState}, FfiBook L1 s1 s2 → FfiBook L2 s2 s3 → FfiBook (L1 ++ L2) s1 s3 := by
  induction L1 with
  | nil =>
      intro s1 s2 s3 h1 h2
      rw [List.nil_append]
      rw [ffiBook_nil_eq] at h1
      exact ffiBook_left_congr L2 h1 h2
  | cons hd rest ih =>
      intro s1 s2 s3 h1 h2
      rw [ffiBook_cons_eq] at h1
      rw [List.cons_append, ffiBook_cons_eq]
      obtain ⟨s_mid, s_next, hsm, hstep, hrest⟩ := h1
      exact ⟨s_mid, s_next, hsm, hstep, ih hrest h2⟩

theorem sevalBlocks_book_trace (fuel : Nat) : ∀ (fn : StdChain.FnD) (h cur : Nat) (s : StdChain.SState) (rv : StdChain.SVal) (s_fin : StdChain.SState),
    StdChain.sevalBlocks StdChain.stdOsConfig2 StdChain.S_PROG fuel fn h cur s = StdChain.SOutcome.ok rv s_fin →
    ∃ L : List (Nat × List StdChain.SVal), s_fin.calls = s.calls ++ L ∧ FfiBook L s s_fin := by
  induction fuel with
  | zero =>
      intro fn h cur s rv s_fin hr
      simp [StdChain.sevalBlocks] at hr
  | succ k ih =>
      intro fn h cur s rv s_fin hr
      cases hblk : StdChain.findSBlk cur fn.blocks with
      | none => simp [StdChain.sevalBlocks, hblk] at hr
      | some blk =>
          cases hst : StdChain.sevalStmts StdChain.stdOsConfig2 h blk.stmts s with
          | none => simp [StdChain.sevalBlocks, hblk, hst] at hr
          | some s1 =>
              obtain ⟨hb_s_s1, hc_s1_s⟩ := sevalStmts_book_calls _ _ _ _ _ hst
              cases ht : blk.term with
              | sRet =>
                  cases hlk : StdChain.slookup s1.mem (StdChain.locKey h 0) with
                  | none => simp [StdChain.sevalBlocks, hblk, hst, ht, hlk] at hr
                  | some v =>
                      have hr' : StdChain.SOutcome.ok v s1 = StdChain.SOutcome.ok rv s_fin := by
                        simpa only [StdChain.sevalBlocks, hblk, hst, ht, hlk] using hr
                      simp only [StdChain.SOutcome.ok.injEq] at hr'
                      obtain ⟨-, hs1f⟩ := hr'
                      subst s_fin
                      refine ⟨[], ?_, ?_⟩
                      · simp [hc_s1_s]
                      · rw [ffiBook_nil_eq]
                        exact hb_s_s1
              | sGoto t =>
                  have hr' : StdChain.sevalBlocks StdChain.stdOsConfig2 StdChain.S_PROG k fn h t s1 = StdChain.SOutcome.ok rv s_fin := by
                    simpa only [StdChain.sevalBlocks, hblk, hst, ht] using hr
                  obtain ⟨L, hcL, hbL⟩ := ih fn h t s1 rv s_fin hr'
                  refine ⟨L, ?_, ffiBook_left_congr L hb_s_s1 hbL⟩
                  rw [hcL, hc_s1_s]
              | sSwitch e cases oth =>
                  cases hrv : StdChain.sevalRV StdChain.stdOsConfig2 s1 h e with
                  | none => simp [StdChain.sevalBlocks, hblk, hst, ht, hrv] at hr
                  | some v =>
                      cases htag : StdChain.switchTagS v with
                      | none => simp [StdChain.sevalBlocks, hblk, hst, ht, hrv, htag] at hr
                      | some tg =>
                          have hr' : StdChain.sevalBlocks StdChain.stdOsConfig2 StdChain.S_PROG k fn h (StdChain.switchTargetS tg cases oth) s1 = StdChain.SOutcome.ok rv s_fin := by
                            simpa only [StdChain.sevalBlocks, hblk, hst, ht, hrv, htag] using hr
                          obtain ⟨L, hcL, hbL⟩ := ih fn h (StdChain.switchTargetS tg cases oth) s1 rv s_fin hr'
                          refine ⟨L, ?_, ffiBook_left_congr L hb_s_s1 hbL⟩
                          rw [hcL, hc_s1_s]
              | sCallFn cfid args dest t =>
                  cases har : StdChain.sevalRVList StdChain.stdOsConfig2 s1 h args with
                  | none => simp [StdChain.sevalBlocks, hblk, hst, ht, har] at hr
                  | some vals =>
                      cases hfn : StdChain.findSFn cfid StdChain.S_PROG with
                      | none => simp [StdChain.sevalBlocks, hblk, hst, ht, har, hfn] at hr
                      | some cfn =>
                          cases hk : cfn.kind with
                          | kExt =>
                              cases hfi : StdChain.stdOsFFI2 cfid vals { s1 with calls := s1.calls ++ [(cfid, vals)] } with
                              | cDiv s2 =>
                                  simp only [StdChain.sevalBlocks, hblk, hst, ht, har, hfn, hk, stdOsConfig2_ffi_eq, hfi] at hr
                                  contradiction
                              | cRet rv0 s2 =>
                                  have hr' : StdChain.sevalBlocks StdChain.stdOsConfig2 StdChain.S_PROG k fn h t { s2 with calls := s1.calls ++ [(cfid, vals)], mem := StdChain.sset s2.mem (StdChain.locKey h dest) rv0 } = StdChain.SOutcome.ok rv s_fin := by
                                    simpa only [StdChain.sevalBlocks, hblk, hst, ht, har, hfn, hk, stdOsConfig2_ffi_eq, hfi] using hr
                                  obtain ⟨L, hcL, hbL⟩ := ih fn h t _ rv s_fin hr'
                                  refine ⟨(cfid, vals) :: L, ?_, ?_⟩
                                  · simp [hcL, hc_s1_s, List.append_assoc]
                                  · rw [ffiBook_cons_eq]
                                    refine ⟨{ s1 with calls := s1.calls ++ [(cfid, vals)] }, { s2 with calls := s1.calls ++ [(cfid, vals)], mem := StdChain.sset s2.mem (StdChain.locKey h dest) rv0 }, ?_, ?_, ?_⟩
                                    · exact sBookEq_trans hb_s_s1 ⟨rfl, rfl, rfl, rfl⟩
                                    · exact ⟨rv0, s2, hfi, ⟨rfl, rfl, rfl, rfl⟩⟩
                                    · exact hbL
                          | kBody =>
                              cases hinner : StdChain.sevalBlocks StdChain.stdOsConfig2 StdChain.S_PROG k cfn s1.nextH 0 { s1 with nextH := s1.nextH + 1, mem := StdChain.initSArgs ({ s1 with nextH := s1.nextH + 1 } : StdChain.SState).mem (StdChain.locKey s1.nextH 0) 1 vals } with
                              | ok rvin s2 =>
                                  have hr' : StdChain.sevalBlocks StdChain.stdOsConfig2 StdChain.S_PROG k fn h t { s2 with mem := StdChain.sset s2.mem (StdChain.locKey h dest) rvin } = StdChain.SOutcome.ok rv s_fin := by
                                    simpa only [StdChain.sevalBlocks, hblk, hst, ht, har, hfn, hk, hinner] using hr
                                  obtain ⟨Lin, hcLin, hbLin⟩ := ih cfn s1.nextH 0 _ rvin s2 hinner
                                  obtain ⟨Ltail, hcLtail, hbLtail⟩ := ih fn h t _ rv s_fin hr'
                                  have hb1c : SBookEq s1 { s1 with nextH := s1.nextH + 1, mem := StdChain.initSArgs ({ s1 with nextH := s1.nextH + 1 } : StdChain.SState).mem (StdChain.locKey s1.nextH 0) 1 vals } := ⟨rfl, rfl, rfl, rfl⟩
                                  have hb2f : SBookEq s2 { s2 with mem := StdChain.sset s2.mem (StdChain.locKey h dest) rvin } := ⟨rfl, rfl, rfl, rfl⟩
                                  refine ⟨Lin ++ Ltail, ?_, ?_⟩
                                  · simp only [hcLtail]
                                    have h2 : s2.calls = s1.calls ++ Lin := hcLin
                                    simp [h2, hc_s1_s, List.append_assoc]
                                  · have hb_in : FfiBook Lin s1 s2 := ffiBook_left_congr Lin hb1c hbLin
                                    have hb_tail : FfiBook Ltail s2 s_fin := ffiBook_left_congr Ltail hb2f hbLtail
                                    exact ffiBook_left_congr (Lin ++ Ltail) hb_s_s1 (FfiBook_append Lin Ltail hb_in hb_tail)
                              | ub _ _ => simp [StdChain.sevalBlocks, hblk, hst, ht, har, hfn, hk, hinner] at hr
                              | unwind _ => simp [StdChain.sevalBlocks, hblk, hst, ht, har, hfn, hk, hinner] at hr
                              | term _ => simp [StdChain.sevalBlocks, hblk, hst, ht, har, hfn, hk, hinner] at hr
                              | extDiv _ _ _ => simp [StdChain.sevalBlocks, hblk, hst, ht, har, hfn, hk, hinner] at hr
                              | outOfBudget _ => simp [StdChain.sevalBlocks, hblk, hst, ht, har, hfn, hk, hinner] at hr
                          | kPure =>
                              cases hpl : StdChain.pureLeaf cfid vals s1 with
                              | none => simp [StdChain.sevalBlocks, hblk, hst, ht, har, hfn, hk, hpl] at hr
                              | some pair =>
                                  cases pair with
                                  | mk rvp s2 =>
                                      have hs2 : s2 = s1 := pureLeaf_book_eq cfid vals s1 rvp s2 hpl
                                      subst s2
                                      have hr' : StdChain.sevalBlocks StdChain.stdOsConfig2 StdChain.S_PROG k fn h t { s1 with mem := StdChain.sset s1.mem (StdChain.locKey h dest) rvp } = StdChain.SOutcome.ok rv s_fin := by
                                        simpa only [StdChain.sevalBlocks, hblk, hst, ht, har, hfn, hk, hpl] using hr
                                      obtain ⟨L, hcL, hbL⟩ := ih fn h t _ rv s_fin hr'
                                      have hb2f : SBookEq s1 { s1 with mem := StdChain.sset s1.mem (StdChain.locKey h dest) rvp } := ⟨rfl, rfl, rfl, rfl⟩
                                      have hb_s_s2f : SBookEq s { s1 with mem := StdChain.sset s1.mem (StdChain.locKey h dest) rvp } := sBookEq_trans hb_s_s1 hb2f
                                      refine ⟨L, ?_, ffiBook_left_congr L hb_s_s2f hbL⟩
                                      rw [hcL, hc_s1_s]
              | sCallDyn f args dest t =>
                  cases hfr : StdChain.sevalRV StdChain.stdOsConfig2 s1 h f <;> cases har2 : StdChain.sevalRVList StdChain.stdOsConfig2 s1 h args <;>
                    simp only [StdChain.sevalBlocks, hblk, hst, ht, hfr, har2, stdOsConfig2_dynCall_eq] at hr <;> simp at hr
              | sUbT code => simp [StdChain.sevalBlocks, hblk, hst, ht] at hr
              | sResume => simp [StdChain.sevalBlocks, hblk, hst, ht] at hr
              | sTermT => simp [StdChain.sevalBlocks, hblk, hst, ht] at hr

theorem sevalFn_book_trace (fuel fid : Nat) (fn : StdChain.FnD) (s : StdChain.SState) (args : List StdChain.SVal) (rv : StdChain.SVal) (s_fin : StdChain.SState)
    (hfn : StdChain.findSFn fid StdChain.S_PROG = some fn)
    (hr : StdChain.sevalFn StdChain.stdOsConfig2 StdChain.S_PROG fuel fid s args = StdChain.SOutcome.ok rv s_fin) :
    ∃ L : List (Nat × List StdChain.SVal), s_fin.calls = s.calls ++ L ∧ FfiBook L s s_fin := by
  simp only [StdChain.sevalFn, hfn] at hr
  obtain ⟨L, hcL, hbL⟩ := sevalBlocks_book_trace fuel fn s.nextH 0 _ rv s_fin hr
  refine ⟨L, ?_, ?_⟩
  · exact hcL
  · apply ffiBook_left_congr L _ hbL
    exact ⟨rfl, rfl, rfl, rfl⟩

end MirAlloc
