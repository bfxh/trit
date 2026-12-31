import MirAllocReplTop

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem chain_goto_p (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (t : Nat)
    (P : Outcome → Prop) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .goto t)
    (hnext : ∀ f, K ≤ f → P (evalBlocks prog f fn l1 s1 t uw1)) :
    ∀ f, (K + 1) ≤ f → P (evalBlocks prog f fn locs s cur uw) := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm]
  exact hnext m (by omega)

theorem chain_switch_p (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (e : RV)
    (cases : List (Nat × Nat)) (oth : Nat) (v1 : MVal) (tg target : Nat)
    (P : Outcome → Prop) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .switchInt e cases oth)
    (he : evalR s1 l1 e = some v1)
    (htg : switchTagOf v1 = some tg)
    (htarget : switchTarget tg cases oth = target)
    (hnext : ∀ f, K ≤ f → P (evalBlocks prog f fn l1 s1 target uw1)) :
    ∀ f, (K + 1) ≤ f → P (evalBlocks prog f fn locs s cur uw) := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, he, htg, htarget]
  exact hnext m (by omega)

theorem chain_assert_true_p (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (e : RV)
    (succ : Nat) (uwT : UTarget) (P : Outcome → Prop) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .assertTerm e succ uwT)
    (he : evalR s1 l1 e = some (.b true))
    (hnext : ∀ f, K ≤ f → P (evalBlocks prog f fn l1 s1 succ uw1)) :
    ∀ f, (K + 1) ≤ f → P (evalBlocks prog f fn locs s cur uw) := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, he]
  exact hnext m (by omega)

theorem chain_dropT_ok_p (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk)
    (dk : DropKind) (p : PPlace) (target : Nat) (uwT : UTarget) (ld : List (Nat × MVal)) (sd : MState)
    (P : Outcome → Prop) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .dropT dk p target uwT)
    (hd : doDrop s1 l1 dk p = .dOk ld sd)
    (hnext : ∀ f, K ≤ f → P (evalBlocks prog f fn ld sd target { uw1 with drops := uw1.drops ++ [p.slot] })) :
    ∀ f, (K + 1) ≤ f → P (evalBlocks prog f fn locs s cur uw) := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, hd]
  exact hnext m (by omega)

theorem chain_call_nonfn_ok_p (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState)
    (cur : Nat) (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk)
    (ck : CallKindA) (args : List RV) (vals : List MVal) (dest : Nat) (target : Nat) (uwT : UTarget)
    (rv : MVal) (locs2 : List (Nat × MVal)) (s2 : MState)
    (P : Outcome → Prop) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .callA ck args dest (some target) uwT)
    (hck : ck = .ctRustAlloc ∨ ck = .ctNoAllocShim)
    (hargs : evalRList s1 l1 args = some vals)
    (henf : evalNonFnCall ck vals l1 s1 = .cOk rv locs2 s2)
    (hnext : ∀ f, K ≤ f → P (evalBlocks prog f fn (setLocal locs2 dest rv) s2 target uw1)) :
    ∀ f, (K + 1) ≤ f → P (evalBlocks prog f fn locs s cur uw) := by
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

theorem chain_call_fn_ok_p (prog : List Func) (fn cfn : Func) (locs : List (Nat × MVal)) (s : MState)
    (cur : Nat) (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk)
    (cfid : Nat) (args : List RV) (vals : List MVal) (clocs : List (Nat × MVal)) (dest : Nat) (target : Nat)
    (uwT : UTarget) (rv : MVal) (s2 : MState) (P : Outcome → Prop) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .callA (.ctFuncA cfid) args dest (some target) uwT)
    (hargs : evalRList s1 l1 args = some vals)
    (hfn : findMFunc cfid prog = some cfn)
    (hloc : initLocals cfn vals = some clocs)
    (hcall : ∀ f, K ≤ f → evalBlocks prog f cfn clocs s1 cfn.entry initUw = .ok rv s2)
    (hnext : ∀ f, K ≤ f → P (evalBlocks prog f fn (setLocal l1 dest rv) s2 target uw1)) :
    ∀ f, (K + 1) ≤ f → P (evalBlocks prog f fn locs s cur uw) := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  have hmK : K ≤ m := by omega
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, hargs, hfn, hloc, hcall m hmK]
  exact hnext m hmK

theorem chain_ret_p (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (v : MVal)
    (P : Outcome → Prop)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .ret)
    (hl0 : lookupL l1 0 = some v)
    (hP : P (Outcome.ok v s1)) :
    ∀ f, 1 ≤ f → P (evalBlocks prog f fn locs s cur uw) := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, hl0]
  exact hP

end MirAlloc
