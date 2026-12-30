import MirAllocAndTopPure
import MirAllocOrSpecBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def badMemS : MState :=
  { mem := [], live := [], nextPtr := HEAP_LO, allocLog := [], freeLog := [] }

theorem and_badMemS_ub_step (algTag : Nat) (k : Nat) :
    evalFn PROG (k + 1) FID_AND badMemS (makeArgs algTag) = .ub UB_BADVAL badMemS := by
  rw [evalFn_and_entry_eq]
  rfl

theorem or_badMemS_ub_step (algTag : Nat) (k : Nat) :
    evalFn PROG (k + 1) FID_OR badMemS (makeArgs algTag) = .ub UB_BADVAL badMemS := by
  rw [evalFn_or_entry_eq]
  rfl

theorem and_badMemS_evalFn_ub (algTag : Nat) : ∀ f, 1 ≤ f → evalFn PROG f FID_AND badMemS (makeArgs algTag) = .ub UB_BADVAL badMemS := by
  intro f hf
  obtain ⟨k, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  exact and_badMemS_ub_step algTag k

theorem or_badMemS_evalFn_ub (algTag : Nat) : ∀ f, 1 ≤ f → evalFn PROG f FID_OR badMemS (makeArgs algTag) = .ub UB_BADVAL badMemS := by
  intro f hf
  obtain ⟨k, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  exact or_badMemS_ub_step algTag k

theorem and_no_uniform_ok_arb_init (algTag : Nat) :
    ¬ (∀ (s : MState) (f : Nat), 1 ≤ f → ∃ (v : MVal) (st : MState), evalFn PROG f FID_AND s (makeArgs algTag) = .ok v st) := by
  intro h
  obtain ⟨v, st, he⟩ := h badMemS 1 (by omega)
  have he' := (and_badMemS_evalFn_ub algTag 1 (by omega)).symm.trans he
  exact Outcome.noConfusion he'

theorem or_no_uniform_ok_arb_init (algTag : Nat) :
    ¬ (∀ (s : MState) (f : Nat), 1 ≤ f → ∃ (v : MVal) (st : MState), evalFn PROG f FID_OR s (makeArgs algTag) = .ok v st) := by
  intro h
  obtain ⟨v, st, he⟩ := h badMemS 1 (by omega)
  have he' := (or_badMemS_evalFn_ub algTag 1 (by omega)).symm.trans he
  exact Outcome.noConfusion he'

end MirAlloc
