import MirFullSemantics

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirFull

theorem opt_cases {α : Type _} (o : Option α) : o = none ∨ ∃ a, o = some a :=
  match o with | none => Or.inl rfl | some a => Or.inr ⟨a, rfl⟩

theorem lookupL_sliceMem_of_nth (xs : List W) (D i : Nat) (w : W)
    (hn : nthOpt xs i = some w) :
    lookupL (sliceMem D xs) (D + 8 * i) = some (.u w) := by
  induction xs generalizing D i with
  | nil =>
      cases i with
      | zero => simp [nthOpt] at hn
      | succ j => simp [nthOpt] at hn
  | cons a xs' ih =>
      cases i with
      | zero =>
          have haw : a = w := by simpa [nthOpt] using hn
          subst haw
          have h0 : D + 8 * 0 = D := by omega
          rw [h0]
          simp [sliceMem, lookupL]
      | succ j =>
          have hn' : nthOpt xs' j = some w := by simpa [nthOpt] using hn
          have haddr : D + 8 * (j + 1) = (D + 8) + 8 * j := by omega
          have hne : D ≠ (D + 8) + 8 * j := by omega
          rw [haddr]
          rw [sliceMem]
          simp only [lookupL, hne, ite_false]
          exact ih (D + 8) j hn'

theorem lookupL_initMem_word (T D : Nat) (hTD : T < D) (xs : List W) (i : Nat) (w : W)
    (hn : nthOpt xs i = some w) :
    lookupL (initMem T D (some xs)) (D + 8 * i) = some (.u w) := by
  have hne : T ≠ D + 8 * i := by omega
  simp only [initMem]
  simp only [lookupL, hne, ite_false]
  exact lookupL_sliceMem_of_nth xs D i w hn

theorem lookupL_initMem_tri (T D : Nat) (uo : Option (List W)) :
    lookupL (initMem T D uo) T = some (triMVal D uo) := by
  simp [initMem, lookupL]

def pc64 (w : W) : W := BitVec.ofNat 64 (BitVec.setWidth 32 w.cpop).toNat

theorem pc64_toNat (w : W) : (pc64 w).toNat = w.cpop.toNat := by
  have hle : w.cpop.toNat ≤ 64 := BitVec.toNat_cpop_le w
  have h32 : (2 : Nat) ^ 32 = 4294967296 := by decide
  have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
  simp only [pc64, BitVec.toNat_ofNat, BitVec.toNat_setWidth, h32, h64]
  omega

theorem add1_toNat (x : W) (hx : x.toNat + 1 < 18446744073709551616) :
    (x + BitVec.ofNat 64 1).toNat = x.toNat + 1 := by
  have h1 : (BitVec.ofNat 64 1).toNat = 1 := by decide
  rw [BitVec.toNat_add, h1]
  exact Nat.mod_eq_of_lt hx

def foldPopSum (acc : W) (l : List W) : W :=
  match l with
  | [] => acc
  | w :: ws => foldPopSum (acc + pc64 w) ws

def natPopList (l : List W) : Nat :=
  match l with
  | [] => 0
  | w :: ws => w.cpop.toNat + natPopList ws

theorem natPopList_append (a b : List W) : natPopList (a ++ b) = natPopList a + natPopList b := by
  induction a with
  | nil => simp [natPopList]
  | cons x xs ih => simp [natPopList, ih]; omega

theorem foldPopSum_toNat_mod (acc : W) (l : List W) :
    (foldPopSum acc l).toNat = (acc.toNat + natPopList l) % 18446744073709551616 := by
  induction l generalizing acc with
  | nil =>
      have hlt : acc.toNat < 18446744073709551616 := by
        have h := BitVec.isLt acc
        have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
        rw [h64] at h
        exact h
      simp [foldPopSum, natPopList, Nat.mod_eq_of_lt hlt]
  | cons w ws ih =>
      have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
      have hadd : (acc + pc64 w).toNat = (acc.toNat + (pc64 w).toNat) % 18446744073709551616 := by
        rw [BitVec.toNat_add]
      have hp : (pc64 w).toNat = w.cpop.toNat := pc64_toNat w
      rw [foldPopSum, ih (acc + pc64 w), hadd, hp]
      simp only [natPopList]
      omega

theorem foldPopSum_toNat_of_sum_lt (acc : W) (l : List W)
    (h : acc.toNat + natPopList l < 18446744073709551616) :
    (foldPopSum acc l).toNat = acc.toNat + natPopList l := by
  rw [foldPopSum_toNat_mod]
  exact Nat.mod_eq_of_lt h

theorem evalBlocks_zero (prog : List MFunc) (fn : MFunc) (mem : List (Nat × MVal))
    (locs : List (Nat × MVal)) (cur : Nat) (uw : UwState) :
    evalBlocks prog 0 fn mem locs cur uw = .outOfBudget := by
  rw [evalBlocks]

theorem evalBlocks_succ (prog : List MFunc) (k : Nat) (fn : MFunc) (mem : List (Nat × MVal))
    (locs : List (Nat × MVal)) (cur : Nat) (uw : UwState) :
    evalBlocks prog (k + 1) fn mem locs cur uw =
      (match findMBlock cur fn.blocks with
       | none => .ub UB_BADVAL
       | some blk =>
           match evalStmts mem blk.stmts locs uw with
           | .sUb c => .ub c
           | .sOk l1 uw1 =>
               match blk.term with
               | .ret =>
                   match lookupL l1 0 with
                   | some v => .ok v
                   | none => .ub UB_BADVAL
               | .goto t => evalBlocks prog k fn mem l1 t uw1
               | .switchInt e cases oth =>
                   match evalR mem l1 e with
                   | some v =>
                       match switchTagOf v with
                       | some tg => evalBlocks prog k fn mem l1 (switchTarget tg cases oth) uw1
                       | none => .ub UB_BADVAL
                   | none => .ub UB_BADVAL
               | .unreachable => .ub UB_UNREACH
               | .resume => .panicked uw1.code uw1.cblocks uw1.drops
               | .assertTerm e succ uwT =>
                   match evalR mem l1 e with
                   | some (.b true) => evalBlocks prog k fn mem l1 succ uw1
                   | some (.b false) =>
                       let pc := PC_ASSERT_BASE + cur
                       match uwT with
                       | .uContinue => .panicked pc uw1.cblocks uw1.drops
                       | .uUnreachable => .ub (UB_UNWIND_UNREACH_BASE + pc)
                       | .uBlock lbl =>
                           evalBlocks prog k fn mem l1 lbl
                             { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops }
                   | _ => .ub UB_BADVAL
               | .dropT p target _ =>
                   evalBlocks prog k fn mem l1 target { uw1 with drops := uw1.drops ++ [p.slot] }
               | .call ck args dest target uwT =>
                   match ck with
                   | .ctCtpop =>
                       match evalRList mem l1 args with
                       | some [.u w] =>
                           evalBlocks prog k fn mem
                             (setLocal l1 dest (.u32 (BitVec.setWidth 32 w.cpop))) target uw1
                       | _ => .ub UB_BADVAL
                   | .ctPtrOffset =>
                       match evalRList mem l1 args with
                       | some [.ptr ra, .ptr rb] =>
                           if rb.baseAddr ≤ ra.baseAddr then
                             evalBlocks prog k fn mem
                               (setLocal l1 dest (.u (BitVec.ofNat 64 ((ra.baseAddr - rb.baseAddr) / 8))))
                               target uw1
                           else .ub UB_PTR_OFF
                       | _ => .ub UB_BADVAL
                   | .ctFunc cfid =>
                       match evalRList mem l1 args with
                       | none => .ub UB_BADVAL
                       | some vals =>
                           match findMFunc cfid prog with
                           | none => .ub UB_BADVAL
                           | some cfn =>
                               match initLocals cfn vals with
                               | none => .ub UB_BADVAL
                               | some clocs =>
                                   match evalBlocks prog k cfn mem clocs cfn.entry uw1 with
                                   | .ok rv => evalBlocks prog k fn mem (setLocal l1 dest rv) target uw1
                                   | .ub c => .ub c
                                   | .outOfBudget => .outOfBudget
                                   | .panicked pc cb ds =>
                                       match uwT with
                                       | .uContinue => .panicked pc cb ds
                                       | .uUnreachable => .ub (UB_UNWIND_UNREACH_BASE + pc)
                                       | .uBlock lbl =>
                                           evalBlocks prog k fn mem l1 lbl
                                             { code := pc, cblocks := cb ++ [lbl], drops := ds }) := by
  rfl

theorem evalBlocks_mono (prog : List MFunc) (fuel : Nat) (fn : MFunc) (mem : List (Nat × MVal))
    (locs : List (Nat × MVal)) (cur : Nat) (uw : UwState) (r : Outcome)
    (h : evalBlocks prog fuel fn mem locs cur uw = r) (hne : r ≠ .outOfBudget) :
    ∀ (fuel' : Nat), fuel ≤ fuel' → evalBlocks prog fuel' fn mem locs cur uw = r := by
  induction fuel generalizing fn locs cur uw r with
  | zero =>
      rw [evalBlocks_zero] at h
      exact absurd h.symm hne
  | succ k ih0 =>
      have ih' : ∀ (fn : MFunc) (locs : List (Nat × MVal)) (cur : Nat) (uw : UwState) (r : Outcome),
          evalBlocks prog k fn mem locs cur uw = r → r ≠ .outOfBudget →
          ∀ (fuel' : Nat), k ≤ fuel' → evalBlocks prog fuel' fn mem locs cur uw = r := ih0
      clear ih0
      intro fuel' hle
      obtain ⟨k', hkf'⟩ : ∃ k', fuel' = k' + 1 := ⟨fuel' - 1, by omega⟩
      subst hkf'
      have hkk' : k ≤ k' := by omega
      rw [evalBlocks_succ] at h
      rw [evalBlocks_succ]
      rcases opt_cases (findMBlock cur fn.blocks) with hfb | ⟨blk, hfb⟩
      · simp only [hfb] at h ⊢
        exact h
      · cases hs : evalStmts mem blk.stmts locs uw with
        | sUb c =>
            simp only [hfb, hs] at h ⊢
            exact h
        | sOk l1 uw1 =>
            cases hterm : blk.term with
            | ret =>
                cases hl : lookupL l1 0 with
                | none => simp only [hfb, hs, hterm, hl] at h ⊢; exact h
                | some vv => simp only [hfb, hs, hterm, hl] at h ⊢; exact h
            | goto t =>
                simp only [hfb, hs, hterm] at h ⊢
                exact ih' fn l1 t uw1 r h hne k' hkk'
            | switchInt e cases oth =>
                cases he : evalR mem l1 e with
                | none => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                | some v1 =>
                    cases htg : switchTagOf v1 with
                    | none => simp only [hfb, hs, hterm, he, htg] at h ⊢; exact h
                    | some tg =>
                        simp only [hfb, hs, hterm, he, htg] at h ⊢
                        exact ih' fn l1 (switchTarget tg cases oth) uw1 r h hne k' hkk'
            | unreachable => simp only [hfb, hs, hterm] at h ⊢; exact h
            | resume => simp only [hfb, hs, hterm] at h ⊢; exact h
            | assertTerm e succ uwT =>
                cases he : evalR mem l1 e with
                | none => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                | some v1 =>
                    cases v1 with
                    | b bb =>
                        cases bb with
                        | true =>
                            simp only [hfb, hs, hterm, he] at h ⊢
                            exact ih' fn l1 succ uw1 r h hne k' hkk'
                        | false =>
                            cases uwT with
                            | uContinue => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                            | uUnreachable => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                            | uBlock lbl =>
                                simp only [hfb, hs, hterm, he] at h ⊢
                                exact ih' fn l1 lbl _ r h hne k' hkk'
                    | _ => simp only [hfb, hs, hterm, he] at h ⊢; exact h
            | dropT p target _ =>
                simp only [hfb, hs, hterm] at h ⊢
                exact ih' fn l1 target _ r h hne k' hkk'
            | call ck args dest target uwT =>
                cases ck with
                | ctCtpop =>
                    cases hargs : evalRList mem l1 args with
                    | none => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                    | some vals =>
                        cases vals with
                        | nil => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                        | cons vh vt =>
                            cases vh with
                            | u w =>
                                cases vt with
                                | nil =>
                                    simp only [hfb, hs, hterm, hargs] at h ⊢
                                    exact ih' fn (setLocal l1 dest (.u32 (BitVec.setWidth 32 w.cpop))) target uw1 r h hne k' hkk'
                                | cons _ _ => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                            | _ => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                | ctPtrOffset =>
                    cases hargs : evalRList mem l1 args with
                    | none => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                    | some vals =>
                        cases vals with
                        | nil => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                        | cons v1 vt1 =>
                            cases v1 with
                            | ptr ra =>
                                cases vt1 with
                                | nil => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                                | cons v2 vt2 =>
                                    cases v2 with
                                    | ptr rb =>
                                        cases vt2 with
                                        | nil =>
                                            by_cases hcmp : rb.baseAddr ≤ ra.baseAddr
                                            · simp only [hfb, hs, hterm, hargs, hcmp, ite_true] at h ⊢
                                              exact ih' fn (setLocal l1 dest (.u (BitVec.ofNat 64 ((ra.baseAddr - rb.baseAddr) / 8)))) target uw1 r h hne k' hkk'
                                            · simp only [hfb, hs, hterm, hargs, hcmp, ite_false] at h ⊢
                                              exact h
                                        | cons _ _ => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                                    | _ => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                            | _ => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                | ctFunc cfid =>
                    cases hargs : evalRList mem l1 args with
                    | none => simp only [hfb, hs, hterm, hargs] at h ⊢; exact h
                    | some vals =>
                        cases hfn : findMFunc cfid prog with
                        | none => simp only [hfb, hs, hterm, hargs, hfn] at h ⊢; exact h
                        | some cfn =>
                            cases hloc : initLocals cfn vals with
                            | none => simp only [hfb, hs, hterm, hargs, hfn, hloc] at h ⊢; exact h
                            | some clocs =>
                                cases hcall : evalBlocks prog k cfn mem clocs cfn.entry uw1 with
                                | ok rv =>
                                    have hc' : evalBlocks prog k' cfn mem clocs cfn.entry uw1 = .ok rv :=
                                      ih' cfn clocs cfn.entry uw1 (.ok rv) hcall (by intro hcon; cases hcon) k' hkk'
                                    simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢
                                    exact ih' fn (setLocal l1 dest rv) target uw1 r h hne k' hkk'
                                | ub c =>
                                    have hc' : evalBlocks prog k' cfn mem clocs cfn.entry uw1 = .ub c :=
                                      ih' cfn clocs cfn.entry uw1 (.ub c) hcall (by intro hcon; cases hcon) k' hkk'
                                    simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢
                                    exact h
                                | outOfBudget =>
                                    simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall] at h
                                    exact absurd h.symm hne
                                | panicked pc cb ds =>
                                    have hc' : evalBlocks prog k' cfn mem clocs cfn.entry uw1 = .panicked pc cb ds :=
                                      ih' cfn clocs cfn.entry uw1 (.panicked pc cb ds) hcall (by intro hcon; cases hcon) k' hkk'
                                    cases uwT with
                                    | uContinue =>
                                        simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢
                                        exact h
                                    | uUnreachable =>
                                        simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢
                                        exact h
                                    | uBlock lbl =>
                                        simp only [hfb, hs, hterm, hargs, hfn, hloc, hcall, hc'] at h ⊢
                                        exact ih' fn l1 lbl _ r h hne k' hkk'

theorem evalFn_eq (prog : List MFunc) (fuel fid : Nat) (mem : List (Nat × MVal)) (args : List MVal) :
    evalFn prog fuel fid mem args =
      (match findMFunc fid prog with
       | none => .ub UB_BADVAL
       | some fn =>
           match initLocals fn args with
           | none => .ub UB_BADVAL
           | some l0 => evalBlocks prog fuel fn mem l0 fn.entry { code := 0, cblocks := [], drops := [] }) := by
  rfl

theorem blk_ret (prog : List MFunc) (fn : MFunc) (mem : List (Nat × MVal)) (uw : UwState)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock) (v : MVal)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem blk.stmts locs uw = .sOk l1 uw)
    (hterm : blk.term = .ret)
    (hv : lookupL l1 0 = some v) :
    ∀ (fuel' : Nat), 1 ≤ fuel' → evalBlocks prog fuel' fn mem locs cur uw = .ok v := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, hv]

theorem blk_goto (prog : List MFunc) (fn : MFunc) (mem : List (Nat × MVal)) (uw : UwState)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock) (t : Nat) (out : MVal) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem blk.stmts locs uw = .sOk l1 uw)
    (hterm : blk.term = .goto t)
    (hnext : evalBlocks prog fuelNext fn mem l1 t uw = .ok out) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks prog fuel' fn mem locs cur uw = .ok out := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm]
  exact evalBlocks_mono prog fuelNext fn mem l1 t uw (.ok out) hnext (by intro hcon; cases hcon) m (by omega)

theorem blk_switch (prog : List MFunc) (fn : MFunc) (mem : List (Nat × MVal)) (uw : UwState)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock) (e : RVal)
    (cases : List (Nat × Nat)) (oth : Nat) (v1 : MVal) (tg target : Nat) (out : MVal) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem blk.stmts locs uw = .sOk l1 uw)
    (hterm : blk.term = .switchInt e cases oth)
    (he : evalR mem l1 e = some v1)
    (htg : switchTagOf v1 = some tg)
    (htarget : switchTarget tg cases oth = target)
    (hnext : evalBlocks prog fuelNext fn mem l1 target uw = .ok out) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks prog fuel' fn mem locs cur uw = .ok out := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, he, htg, htarget]
  exact evalBlocks_mono prog fuelNext fn mem l1 target uw (.ok out) hnext (by intro hcon; cases hcon) m (by omega)

theorem blk_assert_true (prog : List MFunc) (fn : MFunc) (mem : List (Nat × MVal)) (uw : UwState)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock) (e : RVal) (succ : Nat) (uwT : UTarget)
    (out : MVal) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem blk.stmts locs uw = .sOk l1 uw)
    (hterm : blk.term = .assertTerm e succ uwT)
    (he : evalR mem l1 e = some (.b true))
    (hnext : evalBlocks prog fuelNext fn mem l1 succ uw = .ok out) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks prog fuel' fn mem locs cur uw = .ok out := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, he]
  exact evalBlocks_mono prog fuelNext fn mem l1 succ uw (.ok out) hnext (by intro hcon; cases hcon) m (by omega)

theorem blk_call_ctpop (prog : List MFunc) (fn : MFunc) (mem : List (Nat × MVal)) (uw : UwState)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock)
    (args : List RVal) (dest target : Nat) (uwT : UTarget) (w : W) (out : MVal) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem blk.stmts locs uw = .sOk l1 uw)
    (hterm : blk.term = .call .ctCtpop args dest target uwT)
    (hargs : evalRList mem l1 args = some [.u w])
    (hnext : evalBlocks prog fuelNext fn mem
      (setLocal l1 dest (.u32 (BitVec.setWidth 32 w.cpop))) target uw = .ok out) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks prog fuel' fn mem locs cur uw = .ok out := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, hargs]
  exact evalBlocks_mono prog fuelNext fn mem _ target uw (.ok out) hnext (by intro hcon; cases hcon) m (by omega)

theorem blk_call_ptroff (prog : List MFunc) (fn : MFunc) (mem : List (Nat × MVal)) (uw : UwState)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock)
    (args : List RVal) (dest target : Nat) (uwT : UTarget) (ra rb : PRef) (out : MVal) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem blk.stmts locs uw = .sOk l1 uw)
    (hterm : blk.term = .call .ctPtrOffset args dest target uwT)
    (hargs : evalRList mem l1 args = some [.ptr ra, .ptr rb])
    (hle : rb.baseAddr ≤ ra.baseAddr)
    (hnext : evalBlocks prog fuelNext fn mem
      (setLocal l1 dest (.u (BitVec.ofNat 64 ((ra.baseAddr - rb.baseAddr) / 8)))) target uw = .ok out) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks prog fuel' fn mem locs cur uw = .ok out := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, hargs, hle, ite_true]
  exact evalBlocks_mono prog fuelNext fn mem _ target uw (.ok out) hnext (by intro hcon; cases hcon) m (by omega)

theorem blk_assert_false_continue (prog : List MFunc) (fn : MFunc) (mem : List (Nat × MVal)) (uw : UwState)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock) (e : RVal) (succ : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem blk.stmts locs uw = .sOk l1 uw)
    (hterm : blk.term = .assertTerm e succ .uContinue)
    (he : evalR mem l1 e = some (.b false)) :
    ∀ (fuel' : Nat), 1 ≤ fuel' →
      evalBlocks prog fuel' fn mem locs cur uw =
        .panicked (PC_ASSERT_BASE + cur) uw.cblocks uw.drops := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, he]

end MirFull
