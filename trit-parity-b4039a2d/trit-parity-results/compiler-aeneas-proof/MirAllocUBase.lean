import MirAllocSymShape
import MirAllocHeapLemmas
import MirAllocCheck

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

-- Threshold block-step combinators for MirAlloc.evalBlocks (uniform fuel m = fuel' - 1 instantiation)

theorem chain_goto_u (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (t : Nat)
    (r : Outcome) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .goto t)
    (hnext : ∀ f, K ≤ f → evalBlocks prog f fn l1 s1 t uw1 = r) :
    ∀ f, (K + 1) ≤ f → evalBlocks prog f fn locs s cur uw = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm]
  exact hnext m (by omega)

theorem chain_switch_u (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (e : RV)
    (cases : List (Nat × Nat)) (oth : Nat) (v1 : MVal) (tg target : Nat) (r : Outcome) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .switchInt e cases oth)
    (he : evalR s1 l1 e = some v1)
    (htg : switchTagOf v1 = some tg)
    (htarget : switchTarget tg cases oth = target)
    (hnext : ∀ f, K ≤ f → evalBlocks prog f fn l1 s1 target uw1 = r) :
    ∀ f, (K + 1) ≤ f → evalBlocks prog f fn locs s cur uw = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, he, htg, htarget]
  exact hnext m (by omega)

theorem nonOOB_of_outcome (r : Outcome) (h : ∃ v s0, r = .ok v s0) : ∀ s', r ≠ .outOfBudget s' := by
  obtain ⟨v, s0, rfl⟩ := h
  exact nonOOB_ok v s0

theorem blk_assert_true_a (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (e : RV)
    (succ : Nat) (uwT : UTarget) (r : Outcome) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .assertTerm e succ uwT)
    (he : evalR s1 l1 e = some (.b true))
    (hne : ∀ s', r ≠ .outOfBudget s')
    (hnext : evalBlocks prog fuelNext fn l1 s1 succ uw1 = r) :
    ∀ f, fuelNext + 1 ≤ f → evalBlocks prog f fn locs s cur uw = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, he]
  exact evalBlocks_mono prog fuelNext fn l1 s1 succ uw1 r hnext hne m (by omega)

theorem chain_assert_true_u (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk) (e : RV)
    (succ : Nat) (uwT : UTarget) (r : Outcome) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .assertTerm e succ uwT)
    (he : evalR s1 l1 e = some (.b true))
    (hnext : ∀ f, K ≤ f → evalBlocks prog f fn l1 s1 succ uw1 = r) :
    ∀ f, (K + 1) ≤ f → evalBlocks prog f fn locs s cur uw = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, he]
  exact hnext m (by omega)

theorem chain_ret_u (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (blk : Blk) (v : MVal)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk locs s uw)
    (hterm : blk.term = .ret)
    (hl0 : lookupL locs 0 = some v) :
    ∀ f, 1 ≤ f → evalBlocks prog f fn locs s cur uw = .ok v s := by
  apply blk_ret_a prog fn locs s cur uw blk locs s uw v hblk hstm hterm hl0

theorem chain_dropT_ok_u (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat)
    (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk)
    (dk : DropKind) (p : PPlace) (target : Nat) (uwT : UTarget) (ld : List (Nat × MVal)) (sd : MState)
    (r : Outcome) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .dropT dk p target uwT)
    (hd : doDrop s1 l1 dk p = .dOk ld sd)
    (hnext : ∀ f, K ≤ f → evalBlocks prog f fn ld sd target { uw1 with drops := uw1.drops ++ [p.slot] } = r) :
    ∀ f, (K + 1) ≤ f → evalBlocks prog f fn locs s cur uw = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, hd]
  exact hnext m (by omega)

theorem chain_call_fn_ok_u (prog : List Func) (fn cfn : Func) (locs : List (Nat × MVal)) (s : MState)
    (cur : Nat) (uw : UwState) (l1 : List (Nat × MVal)) (s1 : MState) (uw1 : UwState) (blk : Blk)
    (cfid : Nat) (args : List RV) (vals : List MVal) (clocs : List (Nat × MVal)) (dest : Nat) (target : Nat)
    (uwT : UTarget) (rv : MVal) (s2 : MState) (r : Outcome) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts locs s uw = .sOk l1 s1 uw1)
    (hterm : blk.term = .callA (.ctFuncA cfid) args dest (some target) uwT)
    (hargs : evalRList s1 l1 args = some vals)
    (hfn : findMFunc cfid prog = some cfn)
    (hloc : initLocals cfn vals = some clocs)
    (hcall : ∀ f, K ≤ f → evalBlocks prog f cfn clocs s1 cfn.entry initUw = .ok rv s2)
    (hnext : ∀ f, K ≤ f → evalBlocks prog f fn (setLocal l1 dest rv) s2 target uw1 = r) :
    ∀ f, (K + 1) ≤ f → evalBlocks prog f fn locs s cur uw = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  have hmK : K ≤ m := by omega
  rw [evalBlocks]
  simp only [hblk, hstm, hterm, hargs, hfn, hloc, hcall m hmK]
  exact hnext m hmK

-- List / address association-list lookup lemmas

theorem nthW_eq_getElem (ws : List W) (i : Nat) (hi : i < ws.length) : nthW ws i = ws[i] := by
  induction ws generalizing i with
  | nil => simp at hi
  | cons a rest ih =>
      cases i with
      | zero => rfl
      | succ j =>
          have hj : j < rest.length := by simpa using hi
          have h := ih j hj
          simpa [nthW] using h

theorem lookupL_wordsAt_self (ws : List W) (base i : Nat) (hi : i < ws.length) :
    lookupL (wordsAt base ws) (base + 8 * i) = some (.u (nthW ws i)) := by
  induction ws generalizing base i with
  | nil => simp at hi
  | cons a rest ih =>
      cases i with
      | zero =>
          simp [wordsAt, lookupL, nthW]
      | succ j =>
          have hj : j < rest.length := by simpa using hi
          have hne : base ≠ base + 8 * (j + 1) := by omega
          have heq : base + 8 * (j + 1) = (base + 8) + 8 * j := by omega
          have hNw : nthW (a :: rest) (j + 1) = nthW rest j := by simp [nthW]
          simp only [wordsAt, lookupL, hne, ↓reduceIte]
          rw [heq, hNw]
          exact ih (base + 8) j hj

theorem lookupL_wordsAt_not_mem (ws : List W) (base a : Nat)
    (hnot : ∀ i, i < ws.length → a ≠ base + 8 * i) :
    lookupL (wordsAt base ws) a = none := by
  induction ws generalizing base with
  | nil => rfl
  | cons w rest ih =>
      have h0 : a ≠ base + 8 * 0 := hnot 0 (by simp)
      have hne : ¬ (base = a) := by
        intro he
        apply h0
        omega
      have hrest : ∀ i, i < rest.length → a ≠ (base + 8) + 8 * i := by
        intro i hi he
        have hbad := hnot (i + 1) (by simp [List.length_cons]; omega)
        omega
      simp only [wordsAt, lookupL, hne, ↓reduceIte]
      exact ih (base + 8) hrest

theorem lookupL_append_left_of_none {l1 l2 : List (Nat × MVal)} {a : Nat} (h : lookupL l1 a = none) :
    lookupL (l1 ++ l2) a = lookupL l2 a := by
  induction l1 with
  | nil => rfl
  | cons hd rest ih =>
      obtain ⟨j, v⟩ := hd
      by_cases hj : j = a
      · subst j
        simp [lookupL] at h
      · simp only [List.cons_append, lookupL, hj] at h ⊢
        exact ih h

-- `wordsWList` characterization from pointwise `lookupL` equalities

theorem wordsWList_eq_of_lookup (mem : List (Nat × MVal)) (base : Nat) (ws : List W)
    (h : ∀ i, i < ws.length → lookupL mem (base + 8 * i) = some (.u (nthW ws i))) :
    wordsWList mem base ws.length = some ws := by
  induction ws generalizing base with
  | nil => rfl
  | cons w rest ih =>
      have h0 : lookupL mem base = some (.u w) := by
        have hh := h 0 (by simp)
        have hnw : nthW (w :: rest) 0 = w := by simp [nthW]
        rw [hnw] at hh
        simpa using hh
      have hrest : wordsWList mem (base + 8) rest.length = some rest := by
        apply ih (base := base + 8)
        intro i hi
        have hh := h (i + 1) (by simp only [List.length_cons]; omega)
        have hnw : nthW (w :: rest) (i + 1) = nthW rest i := by simp [nthW]
        rw [hnw] at hh
        have heq : base + 8 * (i + 1) = (base + 8) + 8 * i := by omega
        rw [heq] at hh
        exact hh
      simp [wordsWList, h0, hrest]

theorem wordsWList_ext (m1 m2 : List (Nat × MVal)) (base n : Nat)
    (h : ∀ i, i < n → lookupL m1 (base + 8 * i) = lookupL m2 (base + 8 * i)) :
    wordsWList m1 base n = wordsWList m2 base n := by
  induction n generalizing base with
  | zero => rfl
  | succ k ih =>
      have h0 : lookupL m1 base = lookupL m2 base := by
        have hh := h 0 (by omega)
        simpa using hh
      have hrest : wordsWList m1 (base + 8) k = wordsWList m2 (base + 8) k := by
        apply ih (base := base + 8)
        intro i hi
        have hh := h (i + 1) (by omega)
        have heq : base + 8 * (i + 1) = (base + 8) + 8 * i := by omega
        rw [heq] at hh
        exact hh
      simp [wordsWList, h0, hrest]

end MirAlloc
