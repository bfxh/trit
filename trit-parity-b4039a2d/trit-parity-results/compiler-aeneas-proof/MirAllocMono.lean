import MirAllocSemantics

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 32768

namespace MirAlloc

theorem opt_cases_a {α : Type _} (o : Option α) : o = none ∨ ∃ a, o = some a := by
  cases o with
  | none => exact Or.inl rfl
  | some a => exact Or.inr ⟨a, rfl⟩

theorem nonOOB_ok (v : MVal) (s : MState) : ∀ s', Outcome.ok v s ≠ .outOfBudget s' := by
  intro s' hcon
  cases hcon

theorem nonOOB_panicked (c : Nat) (cb ds : List Nat) (s : MState) : ∀ s', Outcome.panicked c cb ds s ≠ .outOfBudget s' := by
  intro s' hcon
  cases hcon

theorem nonOOB_ub (c : Nat) (s : MState) : ∀ s', Outcome.ub c s ≠ .outOfBudget s' := by
  intro s' hcon
  cases hcon

theorem nonOOB_terminated (c : Nat) (s : MState) : ∀ s', Outcome.terminated c s ≠ .outOfBudget s' := by
  intro s' hcon
  cases hcon

theorem evalBlocks_mono (prog : List Func) (fuel : Nat) (fn : Func)
    (locs : List (Nat × MVal)) (s : MState) (cur : Nat) (uw : UwState) (r : Outcome)
    (h : evalBlocks prog fuel fn locs s cur uw = r) (hne : ∀ s', r ≠ .outOfBudget s') :
    ∀ (fuel' : Nat), fuel ≤ fuel' → evalBlocks prog fuel' fn locs s cur uw = r := by
  induction fuel generalizing fn locs s cur uw r with
  | zero =>
      rw [evalBlocks_zero] at h
      exact absurd h.symm (hne s)
  | succ k ih0 =>
      have ih' : ∀ (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat) (uw : UwState) (r : Outcome),
          evalBlocks prog k fn locs s cur uw = r → (∀ s', r ≠ .outOfBudget s') →
          ∀ (fuel' : Nat), k ≤ fuel' → evalBlocks prog fuel' fn locs s cur uw = r := ih0
      clear ih0
      intro fuel' hle
      obtain ⟨k', hkf'⟩ : ∃ k', fuel' = k' + 1 := ⟨fuel' - 1, by omega⟩
      subst hkf'
      have hkk' : k ≤ k' := by omega
      rw [evalBlocks] at h
      rw [evalBlocks]
      rcases opt_cases_a (findMBlock cur fn.blocks) with hfb | ⟨blk, hfb⟩
      · simp only [hfb] at h ⊢
        exact h
      · cases hs : evalStmts blk.stmts locs s uw with
        | sUb c s' =>
            simp only [hfb, hs] at h ⊢
            exact h
        | sOk l1 s1 uw1 =>
            cases hterm : blk.term with
            | ret =>
                cases hl : lookupL l1 0 with
                | none => simp only [hfb, hs, hterm, hl] at h ⊢; exact h
                | some vv => simp only [hfb, hs, hterm, hl] at h ⊢; exact h
            | goto t =>
                simp only [hfb, hs, hterm] at h ⊢
                exact ih' fn l1 s1 t uw1 r h hne k' hkk'
            | switchInt e cases oth =>
                cases he : evalR s1 l1 e with
                | none => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                | some v1 =>
                    cases htg : switchTagOf v1 with
                    | none => simp only [hfb, hs, hterm, he, htg] at h ⊢; exact h
                    | some tg =>
                        simp only [hfb, hs, hterm, he, htg] at h ⊢
                        exact ih' fn l1 s1 (switchTarget tg cases oth) uw1 r h hne k' hkk'
            | unreachable => simp only [hfb, hs, hterm] at h ⊢; exact h
            | resume => simp only [hfb, hs, hterm] at h ⊢; exact h
            | assertTerm e succ uwT =>
                cases he : evalR s1 l1 e with
                | none => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                | some v1 =>
                    cases v1 with
                    | b bb =>
                        cases bb with
                        | true =>
                            simp only [hfb, hs, hterm, he] at h ⊢
                            exact ih' fn l1 s1 succ uw1 r h hne k' hkk'
                        | false =>
                            cases uwT with
                            | uContinue => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                            | uUnreachable => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                            | uTerminate => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                            | uBlock lbl =>
                                simp only [hfb, hs, hterm, he] at h ⊢
                                exact ih' fn l1 s1 lbl _ r h hne k' hkk'
                    | _ => simp only [hfb, hs, hterm, he] at h ⊢; exact h
            | dropT dk p target _uwT =>
                cases hdrop : doDrop s1 l1 dk p with
                | dOk l' s' =>
                    simp only [hfb, hs, hterm, hdrop] at h ⊢
                    exact ih' fn l' s' target _ r h hne k' hkk'
                | dUb c s' =>
                    simp only [hfb, hs, hterm, hdrop] at h ⊢
                    exact h
            | callA ck args dest targetOpt uwT =>
                cases ck
                case ctFuncA cfid =>
                  cases hargs : evalRList s1 l1 args with
                  | none => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                  | some vals =>
                    cases hfn : findMFunc cfid prog with
                    | none => simp only [hfb, hs, hterm, hargs, hfn] at h ⊢; exact h
                    | some cfn =>
                      cases hloc : initLocals cfn vals with
                      | none => simp only [hfb, hs, hterm, hargs, hfn, hloc] at h ⊢; exact h
                      | some clocs =>
                        cases hcall : evalBlocks prog k cfn clocs s1 cfn.entry initUw with
                        | ok rv s2 =>
                            have hc' : evalBlocks prog k' cfn clocs s1 cfn.entry initUw = .ok rv s2 :=
                              ih' cfn clocs s1 cfn.entry initUw (.ok rv s2) hcall (nonOOB_ok rv s2) k' hkk'
                            cases targetOpt with
                            | none =>
                                simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢
                                exact h
                            | some t =>
                                simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢
                                exact ih' fn (setLocal l1 dest rv) s2 t uw1 r h hne k' hkk'
                        | ub c s2 =>
                            have hc' : evalBlocks prog k' cfn clocs s1 cfn.entry initUw = .ub c s2 :=
                              ih' cfn clocs s1 cfn.entry initUw (.ub c s2) hcall (nonOOB_ub c s2) k' hkk'
                            simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢
                            exact h
                        | outOfBudget s2 =>
                            simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall] at h
                            exact absurd h.symm (hne s2)
                        | terminated c s2 =>
                            have hc' : evalBlocks prog k' cfn clocs s1 cfn.entry initUw = .terminated c s2 :=
                              ih' cfn clocs s1 cfn.entry initUw (.terminated c s2) hcall (nonOOB_terminated c s2) k' hkk'
                            simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢
                            exact h
                        | panicked pc cb ds s2 =>
                            have hc' : evalBlocks prog k' cfn clocs s1 cfn.entry initUw = .panicked pc cb ds s2 :=
                              ih' cfn clocs s1 cfn.entry initUw (.panicked pc cb ds s2) hcall (nonOOB_panicked pc cb ds s2) k' hkk'
                            cases uwT with
                            | uContinue => simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢; exact h
                            | uUnreachable => simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢; exact h
                            | uTerminate => simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢; exact h
                            | uBlock lbl =>
                                simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢
                                exact ih' fn l1 s2 lbl _ r h hne k' hkk'
                all_goals
                  cases hargs : evalRList s1 l1 args with
                  | none => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                  | some vals =>
                      simp only [hfb, hs, hterm, hargs] at h ⊢
                      split at h
                      all_goals (cases targetOpt <;> cases uwT <;>
                        first
                          | exact h
                          | exact ih' _ _ _ _ _ r h hne k' hkk')

theorem blk_ret_a (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat) (uw : UwState)
    (blk : Blk) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (v : MVal)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .ret)
    (hl0 : lookupL l1 0 = some v) :
    ∀ fuel, 1 ≤ fuel → evalBlocks prog fuel fn locs s cur uw = .ok v s1 := by
  intro fuel hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel = m + 1 := ⟨fuel - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, hl0]

theorem blk_goto_a (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat) (uw : UwState)
    (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (t : Nat) (r : Outcome)
    (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .goto t)
    (hne : ∀ s', r ≠ .outOfBudget s')
    (hnext : evalBlocks prog fuelNext fn l1 s1 t uw1 = r) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks prog fuel' fn locs s cur uw = r := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm]
  exact evalBlocks_mono prog fuelNext fn l1 s1 t uw1 r hnext hne m (by omega)

theorem blk_switch_a (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat) (uw : UwState)
    (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (e : RV)
    (cases : List (Nat × Nat)) (oth : Nat) (v1 : MVal) (tg target : Nat) (r : Outcome) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .switchInt e cases oth)
    (he : evalR s1 l1 e = some v1)
    (htg : switchTagOf v1 = some tg)
    (htarget : switchTarget tg cases oth = target)
    (hne : ∀ s', r ≠ .outOfBudget s')
    (hnext : evalBlocks prog fuelNext fn l1 s1 target uw1 = r) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks prog fuel' fn locs s cur uw = r := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, he, htg, htarget]
  exact evalBlocks_mono prog fuelNext fn l1 s1 target uw1 r hnext hne m (by omega)

end MirAlloc
