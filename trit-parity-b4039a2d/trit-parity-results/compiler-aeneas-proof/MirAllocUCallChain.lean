import MirAllocUDropField

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem chain_call_nonfn_ok_u (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState)
    (cur : Nat) (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk)
    (ck : CallKindA) (args : List RV) (vals : List MVal) (dest : Nat) (target : Nat) (uwT : UTarget)
    (rv : MVal) (locs2 : List (Nat × MVal)) (s2 : MState) (r : Outcome) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .callA ck args dest (some target) uwT)
    (hck : ck = .ctRustAlloc ∨ ck = .ctNoAllocShim)
    (hargs : evalRList s1 l1 args = some vals)
    (henf : evalNonFnCall ck vals l1 s1 = .cOk rv locs2 s2)
    (hnext : ∀ f, K ≤ f → evalBlocks prog f fn (setLocal locs2 dest rv) s2 target uw1 = r) :
    ∀ f, (K + 1) ≤ f → evalBlocks prog f fn locs s cur uw = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  have hmK : K ≤ m := by omega
  cases hck with
  | inl hckr =>
      subst ck
      rw [evalBlocks]
      simp only [hblk, hstm, hterm, hargs, henf]
      exact hnext m hmK
  | inr hckn =>
      subst ck
      rw [evalBlocks]
      simp only [hblk, hstm, hterm, hargs, henf]
      exact hnext m hmK

end MirAlloc
