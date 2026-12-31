import MirCharonCSimCore

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

/-! Generic `inLoop` plumbing for the cEval machine.

`cEvalStep` at `.inLoop body e` evaluates `self (.inStmts body.stmts e)` with one unit of
fuel and then dispatches on the result: `cNext` / `cCont 0` re-enter the loop, `cBreak 0`
leaves it with `cNext`.  The lemmas below turn an `EvalSpec` for a single loop-body
execution into a one-step unfolding of `cEvalF` (consuming exactly one unit of fuel), and
iterate such unfoldings `n` times (the `w`-step unrolling pattern used for the main loops
of `and_assign` / `or_assign`). -/

/-- One loop iteration ending with `Continue 0`: the loop re-enters with the post-body env. -/
theorem cEvalF_inLoop_cont {body : CBlock} {e e' : CEnv} {f0 : Nat}
    (h : ∀ f, f0 ≤ f -> cEvalF f (.inStmts body.stmts e) = CRes.cCont 0 e') :
    ∀ F, f0 + 1 ≤ F -> cEvalF F (.inLoop body e) = cEvalF (F - 1) (.inLoop body e') := by
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hn : f0 ≤ n := by omega
  have hsub : n + 1 - 1 = n := by omega
  rw [hsub, cEvalF_succ_eq]
  simp only [cEvalStep]
  rw [h n hn]

/-- One loop iteration that exits with `Break 0`: the loop finishes with `cNext` of the
post-body environment. -/
theorem cEvalF_inLoop_break {body : CBlock} {e e' : CEnv} {f0 : Nat}
    (h : ∀ f, f0 ≤ f -> cEvalF f (.inStmts body.stmts e) = CRes.cBreak 0 e') :
    ∀ F, f0 + 1 ≤ F -> cEvalF F (.inLoop body e) = CRes.cNext e' := by
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hn : f0 ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep]
  rw [h n hn]

/-- One loop iteration that falls through with `cNext` (no back-edge): also re-enters. -/
theorem cEvalF_inLoop_next {body : CBlock} {e e' : CEnv} {f0 : Nat}
    (h : ∀ f, f0 ≤ f -> cEvalF f (.inStmts body.stmts e) = CRes.cNext e') :
    ∀ F, f0 + 1 ≤ F -> cEvalF F (.inLoop body e) = cEvalF (F - 1) (.inLoop body e') := by
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hn : f0 ≤ n := by omega
  have hsub : n + 1 - 1 = n := by omega
  rw [hsub, cEvalF_succ_eq]
  simp only [cEvalStep]
  rw [h n hn]

/-- `w`-step unrolling: a family of one-iteration unfoldings
`cEvalF F (.inLoop body (e w)) = cEvalF (F - 1) (.inLoop body (e (w + 1)))`
composes to `n - w` iterations, reaching the loop state `e n`. -/
theorem cEvalF_inLoop_unroll {body : CBlock} {n : Nat} {e : Nat -> CEnv} {fst : Nat -> Nat}
    (hstep : ∀ w, w < n -> ∀ F, fst w + 1 ≤ F ->
      cEvalF F (.inLoop body (e w)) = cEvalF (F - 1) (.inLoop body (e (w + 1)))) :
    ∀ w, w ≤ n -> ∃ B, ∀ F, B ≤ F ->
      cEvalF F (.inLoop body (e w)) = cEvalF (F - (n - w)) (.inLoop body (e n)) := by
  have key : ∀ k w, w + k = n -> ∃ B, ∀ F, B ≤ F ->
      cEvalF F (.inLoop body (e w)) = cEvalF (F - (n - w)) (.inLoop body (e n)) := by
    intro k
    induction k with
    | zero =>
      intro w hw
      refine ⟨0, ?_⟩
      intro F _
      have hwn : w = n := by omega
      subst hwn
      rw [Nat.sub_self, Nat.sub_zero]
    | succ k ih =>
      intro w hw
      obtain ⟨B', hB'⟩ := ih (w + 1) (by omega)
      refine ⟨max (fst w + 1) (B' + 1), ?_⟩
      intro F hF
      have hF1 : fst w + 1 ≤ F := le_trans (le_max_left _ _) hF
      have hF2 : B' ≤ F - 1 := by
        have := le_trans (le_max_right _ _) hF
        omega
      have h1 := hstep w (by omega) F hF1
      have h2 := hB' (F - 1) hF2
      rw [h1, h2]
      congr 1
      omega
  intro w hw
  exact key (n - w) w (by omega)

/-- Unrolling plus exit: if the loop state `e n` exits with `r` (sufficiently large fuel),
then the loop started at `e 0` also exits with `r`. -/
theorem cEvalF_inLoop_terminates {body : CBlock} {n : Nat} {e : Nat -> CEnv} {fst : Nat -> Nat}
    {r : CRes} {fe : Nat}
    (hstep : ∀ w, w < n -> ∀ F, fst w + 1 ≤ F ->
      cEvalF F (.inLoop body (e w)) = cEvalF (F - 1) (.inLoop body (e (w + 1))))
    (hexit : ∀ F, fe ≤ F -> cEvalF F (.inLoop body (e n)) = r) :
    ∃ B, ∀ F, B ≤ F -> cEvalF F (.inLoop body (e 0)) = r := by
  obtain ⟨B, hB⟩ := cEvalF_inLoop_unroll hstep 0 (Nat.zero_le n)
  refine ⟨max B (fe + n), ?_⟩
  intro F hF
  have h0 := hB F (le_trans (le_max_left _ _) hF)
  rw [h0]
  apply hexit
  have := le_trans (le_max_right _ _) hF
  omega

end MirAlloc
