import MirStoreStringBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 50000000
set_option maxRecDepth 50000

namespace MirStore

theorem evalBlocks_zero_m (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (cur : Nat) (uw : UwState) :
    evalBlocks 0 fn locs mem cur uw = .outOfBudget := by rfl

theorem opt_cases_m {α : Type _} (o : Option α) : o = none ∨ ∃ a, o = some a :=
  match o with | none => Or.inl rfl | some a => Or.inr ⟨a, rfl⟩

/-- Budget monotonicity for `MirStore.evalBlocks`: non-budget outcomes are stable when fuel increases.
Threads and generalizes `mem`, `locs`, `cur`, `uw`, `r`. -/
theorem evalBlocks_mono_m (fuel : Nat) (fn : Func) :
    ∀ (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (cur : Nat) (uw : UwState) (r : Outcome),
      evalBlocks fuel fn locs mem cur uw = r → r ≠ .outOfBudget →
      ∀ (fuel' : Nat), fuel ≤ fuel' → evalBlocks fuel' fn locs mem cur uw = r := by
  induction fuel with
  | zero =>
      intro locs mem cur uw r h hne fuel' hle
      rw [evalBlocks_zero_m] at h
      exact absurd h.symm hne
  | succ k ih =>
      intro locs mem cur uw r h hne fuel' hle
      obtain ⟨k', hkf'⟩ : ∃ k', fuel' = k' + 1 := ⟨fuel' - 1, by omega⟩
      subst hkf'
      have hkk' : k ≤ k' := by omega
      rw [evalBlocks_succ] at h
      rw [evalBlocks_succ]
      rcases opt_cases_m (findMBlock cur fn.blocks) with hfb | ⟨blk, hfb⟩
      · simp only [hfb] at h ⊢
        exact h
      · cases hs : evalStmts mem locs blk.stmts uw with
        | sUb c =>
            simp only [hfb, hs] at h ⊢
            exact h
        | sOk l1 m1 uw1 =>
            cases hterm : blk.term with
            | ret =>
                cases hl : lookupL l1 0 with
                | none => simp only [hfb, hs, hterm, hl] at h ⊢; exact h
                | some vv => simp only [hfb, hs, hterm, hl] at h ⊢; exact h
            | goto t =>
                simp only [hfb, hs, hterm] at h ⊢
                exact ih l1 m1 t uw1 r h hne k' hkk'
            | switchInt e cases oth =>
                cases he : evalR m1 l1 e with
                | none => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                | some v1 =>
                    cases htg : switchTagOf v1 with
                    | none => simp only [hfb, hs, hterm, he, htg] at h ⊢; exact h
                    | some tg =>
                        simp only [hfb, hs, hterm, he, htg] at h ⊢
                        exact ih l1 m1 (switchTarget tg cases oth) uw1 r h hne k' hkk'
            | unreachable => simp only [hfb, hs, hterm] at h ⊢; exact h
            | resume => simp only [hfb, hs, hterm] at h ⊢; exact h
            | assertTerm e succ uwT =>
                cases he : evalR m1 l1 e with
                | none => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                | some v1 =>
                    cases v1 with
                    | b bb =>
                        cases bb with
                        | true =>
                            simp only [hfb, hs, hterm, he] at h ⊢
                            exact ih l1 m1 succ uw1 r h hne k' hkk'
                        | false =>
                            cases uwT with
                            | uContinue => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                            | uUnreachable => simp only [hfb, hs, hterm, he] at h ⊢; exact h
                            | uBlock lbl =>
                                simp only [hfb, hs, hterm, he] at h ⊢
                                exact ih l1 m1 lbl _ r h hne k' hkk'
                    | _ => simp only [hfb, hs, hterm, he] at h ⊢; exact h
            | dropT p target _ =>
                simp only [hfb, hs, hterm] at h ⊢
                exact ih l1 m1 target _ r h hne k' hkk'

/-- Converts a `match`-based pure postcondition on `evalStmts` (no mvars) into an explicit
equation `.sOk l1 m1 uw` with `P l1 m1`. -/
theorem stRes_of_match {P : List (Nat × MVal) → List (Nat × MVal) → Prop}
    {mem : List (Nat × MVal)} {locs : List (Nat × MVal)} {stmts : List St} {uw : UwState}
    (h : (match evalStmts mem locs stmts uw with
          | .sOk l1 m1 uw1 => uw1 = uw ∧ P l1 m1
          | .sUb _ => False)) :
    ∃ l1 m1, evalStmts mem locs stmts uw = .sOk l1 m1 uw ∧ P l1 m1 := by
  cases hs : evalStmts mem locs stmts uw with
  | sUb c => simp only [hs] at h
  | sOk l1 m1 uw1 =>
      simp only [hs] at h
      obtain ⟨huw, hp⟩ := h
      subst huw
      exact ⟨l1, m1, rfl, hp⟩

theorem blk_ret_m (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (uw : UwState)
    (l1 : List (Nat × MVal)) (m1 : List (Nat × MVal)) (cur : Nat) (blk : Blk) (v : MVal)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem locs blk.stmts uw = .sOk l1 m1 uw)
    (hterm : blk.term = .ret)
    (hv : lookupL l1 0 = some v) :
    ∀ (fuel' : Nat), 1 ≤ fuel' → evalBlocks fuel' fn locs mem cur uw = .ok v m1 := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, hv]

theorem blk_goto_gen (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (uw : UwState)
    (l1 : List (Nat × MVal)) (m1 : List (Nat × MVal)) (cur : Nat) (blk : Blk) (t : Nat) (r : Outcome) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem locs blk.stmts uw = .sOk l1 m1 uw)
    (hterm : blk.term = .goto t)
    (hr : r ≠ .outOfBudget)
    (hnext : evalBlocks fuelNext fn l1 m1 t uw = r) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks fuel' fn locs mem cur uw = r := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm]
  exact evalBlocks_mono_m fuelNext fn l1 m1 t uw r hnext hr m (by omega)

theorem blk_switch_gen (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (uw : UwState)
    (l1 : List (Nat × MVal)) (m1 : List (Nat × MVal)) (cur : Nat) (blk : Blk) (e : RV)
    (cases : List (Nat × Nat)) (oth : Nat) (v1 : MVal) (tg target : Nat) (r : Outcome) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem locs blk.stmts uw = .sOk l1 m1 uw)
    (hterm : blk.term = .switchInt e cases oth)
    (he : evalR m1 l1 e = some v1)
    (htg : switchTagOf v1 = some tg)
    (htarget : switchTarget tg cases oth = target)
    (hr : r ≠ .outOfBudget)
    (hnext : evalBlocks fuelNext fn l1 m1 target uw = r) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks fuel' fn locs mem cur uw = r := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, he, htg, htarget]
  exact evalBlocks_mono_m fuelNext fn l1 m1 target uw r hnext hr m (by omega)

theorem blk_assert_true_gen (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (uw : UwState)
    (l1 : List (Nat × MVal)) (m1 : List (Nat × MVal)) (cur : Nat) (blk : Blk) (e : RV) (succ : Nat) (uwT : UTarget)
    (r : Outcome) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem locs blk.stmts uw = .sOk l1 m1 uw)
    (hterm : blk.term = .assertTerm e succ uwT)
    (he : evalR m1 l1 e = some (.b true))
    (hr : r ≠ .outOfBudget)
    (hnext : evalBlocks fuelNext fn l1 m1 succ uw = r) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks fuel' fn locs mem cur uw = r := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, he]
  exact evalBlocks_mono_m fuelNext fn l1 m1 succ uw r hnext hr m (by omega)

theorem blk_assert_false_continue_m (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (uw : UwState)
    (l1 : List (Nat × MVal)) (m1 : List (Nat × MVal)) (cur : Nat) (blk : Blk) (e : RV) (succ : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem locs blk.stmts uw = .sOk l1 m1 uw)
    (hterm : blk.term = .assertTerm e succ .uContinue)
    (he : evalR m1 l1 e = some (.b false)) :
    ∀ (fuel' : Nat), 1 ≤ fuel' →
      evalBlocks fuel' fn locs mem cur uw =
        .panicked (PC_ASSERT_BASE + cur) uw.cblocks uw.drops := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, he]

-- Memory and value model helpers

def vecValS (D len : Nat) : MVal :=
  .prod [.prod [.prod [.ptr ⟨D, []⟩]], .u (BitVec.ofNat 64 len)]

def optUnkValS (DU : Nat) (uopt : Option (List W)) : MVal :=
  .opt (match uopt with | none => none | some uxs => some (vecValS DU uxs.length))

def triValS (bitLen Dones DU onesLen : Nat) (uopt : Option (List W)) : MVal :=
  .prod [.u (BitVec.ofNat 64 bitLen), vecValS Dones onesLen, optUnkValS DU uopt]

def sliceMemWords (D : Nat) (ws : List W) : List (Nat × MVal) :=
  match ws with
  | [] => []
  | w :: rest => (D, .u w) :: sliceMemWords (D + 8) rest

/-- Initial byte-address memory: `TriVec` struct at byte address `T` (`len = bitLen`, `ones` `Vec` pointing
at `Dones` with `ones.length` elements, `unknowns` `Option<Vec>` pointing at `DU`), `ones` slice words
at `Dones + 8*j`, and `unknowns` words (if `some`) at `DU + 8*j`. -/
def initMemNot (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W)) : List (Nat × MVal) :=
  (T, triValS bitLen Dones DU ones.length uopt) ::
    (sliceMemWords Dones ones ++ (match uopt with | none => [] | some uxs => sliceMemWords DU uxs))

/-- `IterMut` + `Enumerate` local value: 3-field iter struct `(curPtr, endPtr, marker)` and count `cntW`. -/
def iterVal (curAddr endAddr : Nat) (cntW : W) : MVal :=
  .prod [.prod [.ptr ⟨curAddr, []⟩, .ptr ⟨endAddr, []⟩, .prod []], .u cntW]

def nthOptW (xs : List W) (j : Nat) : W :=
  match nthOpt xs j with
  | some w => w
  | none => 0#64

/-- `unknowns` word `x` at index `j`: `0` when `None`, `uxs[j]` when `Some uxs`. -/
def unkAt (uopt : Option (List W)) (j : Nat) : W :=
  match uopt with
  | none => 0#64
  | some uxs => nthOptW uxs j

/-- Initial mask `_2` from `bb3`/`bb4`: `(1 << (bitLen % 64)) - 1` when `bitLen % 64 ≠ 0`, else `u64::MAX`. -/
def maskInitW (bitLen : Nat) : W :=
  if bitLen % 64 = 0 then BitVec.ofNat 64 18446744073709551615
  else BitVec.sub (BitVec.shiftLeft (BitVec.ofNat 64 1) (bitLen % 64)) (BitVec.ofNat 64 1)

/-- `div_ceil(bitLen, 64)` in `Nat`. -/
def cdNat (bitLen : Nat) : Nat :=
  if bitLen % 64 = 0 then bitLen / 64 else bitLen / 64 + 1

/-- Mask `_16` used in `bb15` for word index `i`: `_2` on the last word (`i + 1 = div_ceil`), `u64::MAX` otherwise. -/
def div64W (bitLen : Nat) : W := BitVec.ofNat 64 bitLen / (64#64 : W)

def maskFor (mask0 : W) (bitLen i : Nat) : W :=
  if i + 1 = cdNat bitLen then mask0 else BitVec.ofNat 64 18446744073709551615

/-- Final word value stored in `bb15`: `(!(ow | x)) & mask`. -/
def notWord (mask0 : W) (bitLen : Nat) (ow xw : W) (i : Nat) : W :=
  BitVec.and (BitVec.not (BitVec.or ow xw)) (maskFor mask0 bitLen i)

-- List lookup lemmas

theorem lookupL_append_left (l1 l2 : List (Nat × MVal)) (k : Nat) (v : MVal)
    (h : lookupL l1 k = some v) : lookupL (l1 ++ l2) k = some v := by
  induction l1 with
  | nil => simp [lookupL] at h
  | cons p rest ih =>
      by_cases hkj : p.1 = k
      · simp only [List.cons_append, lookupL, hkj, ite_true]
        simpa [lookupL, hkj] using h
      · simp only [List.cons_append, lookupL, hkj, ite_false]
        exact ih (by simpa [lookupL, hkj] using h)

theorem lookupL_append_none (l1 l2 : List (Nat × MVal)) (k : Nat)
    (h : lookupL l1 k = none) : lookupL (l1 ++ l2) k = lookupL l2 k := by
  induction l1 with
  | nil => rfl
  | cons p rest ih =>
      by_cases hkj : p.1 = k
      · simp [lookupL, List.cons_append, hkj] at h
      · simp only [List.cons_append, lookupL, hkj, ite_false]
        exact ih (by simpa [lookupL, hkj] using h)

theorem lookupL_sliceMemWords (ws : List W) (D i : Nat) (w : W)
    (hn : nthOpt ws i = some w) :
    lookupL (sliceMemWords D ws) (D + 8 * i) = some (.u w) := by
  induction ws generalizing D i with
  | nil =>
      cases i with
      | zero => simp [nthOpt] at hn
      | succ j => simp [nthOpt] at hn
  | cons a rest ih =>
      cases i with
      | zero =>
          have haw : a = w := by simpa [nthOpt] using hn
          subst haw
          have h0 : D + 8 * 0 = D := by omega
          rw [h0]
          simp [sliceMemWords, lookupL]
      | succ j =>
          have hn' : nthOpt rest j = some w := by simpa [nthOpt] using hn
          have haddr : D + 8 * (j + 1) = (D + 8) + 8 * j := by omega
          have hne : D ≠ (D + 8) + 8 * j := by omega
          rw [haddr, sliceMemWords]
          simp only [lookupL, hne, ite_false]
          exact ih (D + 8) j hn'

theorem lookupL_sliceMemWords_none (ws : List W) (D a : Nat)
    (ha : ∀ j, j < ws.length → a ≠ D + 8 * j) :
    lookupL (sliceMemWords D ws) a = none := by
  induction ws generalizing D with
  | nil => rfl
  | cons w rest ih =>
      have ha0 : D ≠ a := by
        have h := ha 0 (by simp)
        intro hcon
        apply h
        omega
      have ha' : ∀ j, j < rest.length → a ≠ (D + 8) + 8 * j := by
        intro j hj hcon
        have h := ha (j + 1) (by simp; omega)
        apply h
        omega
      simp only [sliceMemWords, lookupL, ha0, ite_false]
      exact ih (D + 8) ha'

/-- Initial lookup lemmas on `initMemNot`. -/
theorem memInit_not_tri (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W)) :
    lookupL (initMemNot T Dones DU bitLen ones uopt) T =
      some (triValS bitLen Dones DU ones.length uopt) := by
  simp [initMemNot, lookupL]

theorem memInit_not_ones_word (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W))
    (hTD : T < Dones) (j : Nat) (w : W) (hn : nthOpt ones j = some w) :
    lookupL (initMemNot T Dones DU bitLen ones uopt) (Dones + 8 * j) = some (.u w) := by
  have hne : T ≠ Dones + 8 * j := by omega
  simp only [initMemNot, lookupL, hne, ite_false]
  exact lookupL_append_left _ _ _ _ (lookupL_sliceMemWords ones Dones j w hn)

theorem memInit_not_unk_word (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W))
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (uxs : List W) (hu : uopt = some uxs) (j : Nat) (w : W) (hn : nthOpt uxs j = some w) :
    lookupL (initMemNot T Dones DU bitLen ones uopt) (DU + 8 * j) = some (.u w) := by
  have hneT : T ≠ DU + 8 * j := by omega
  have hnone : lookupL (sliceMemWords Dones ones) (DU + 8 * j) = none := by
    apply lookupL_sliceMemWords_none
    intro k hk hcon
    omega
  simp only [initMemNot, hu, lookupL, hneT, ite_false, List.append_nil]
  rw [lookupL_append_none _ _ _ hnone]
  exact lookupL_sliceMemWords uxs DU j w hn

/-- Pointwise loop memory invariant at processed prefix count `i`. -/
structure NotMemInv (T Dones DU bitLen : Nat) (mask0 : W) (ones : List W) (uopt : Option (List W))
    (i : Nat) (mem : List (Nat × MVal)) : Prop where
  hTri : lookupL mem T = some (triValS bitLen Dones DU ones.length uopt)
  hDone : ∀ j w, j < i → nthOpt ones j = some w →
      lookupL mem (Dones + 8 * j) = some (.u (notWord mask0 bitLen w (unkAt uopt j) j))
  hRest : ∀ j w, i ≤ j → nthOpt ones j = some w →
      lookupL mem (Dones + 8 * j) = some (.u w)
  hFrame : ∀ a, (∀ k, k < ones.length → a ≠ Dones + 8 * k) →
      lookupL mem a = lookupL (initMemNot T Dones DU bitLen ones uopt) a

theorem notMemInv_init (T Dones DU bitLen : Nat) (mask0 : W) (ones : List W) (uopt : Option (List W))
    (hTD : T < Dones) :
    NotMemInv T Dones DU bitLen mask0 ones uopt 0 (initMemNot T Dones DU bitLen ones uopt) := by
  refine ⟨memInit_not_tri T Dones DU bitLen ones uopt, ?_, ?_, ?_⟩
  · intro j w hj _
    omega
  · intro j w _ hn
    exact memInit_not_ones_word T Dones DU bitLen ones uopt hTD j w hn
  · intro a _
    rfl

theorem notMemInv_store (T Dones DU bitLen : Nat) (mask0 : W) (ones : List W) (uopt : Option (List W))
    (i : Nat) (mem : List (Nat × MVal)) (ow xw : W) (hTD : T < Dones)
    (hmem : NotMemInv T Dones DU bitLen mask0 ones uopt i mem)
    (hi : i < ones.length)
    (hcur : lookupL mem (Dones + 8 * i) = some (.u ow))
    (hx : unkAt uopt i = xw) :
    NotMemInv T Dones DU bitLen mask0 ones uopt (i + 1)
      (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow xw i))) := by
  subst xw
  have hframe : ∀ a, (∀ k, k < ones.length → a ≠ Dones + 8 * k) →
      lookupL (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow (unkAt uopt i) i))) a =
        lookupL (initMemNot T Dones DU bitLen ones uopt) a := by
    intro a ha
    have hne : Dones + 8 * i ≠ a := by
      have h := ha i hi
      omega
    rw [lookupL_set_ne mem (Dones + 8 * i) a _ hne]
    exact hmem.hFrame a ha
  have htri : lookupL (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow (unkAt uopt i) i))) T =
      some (triValS bitLen Dones DU ones.length uopt) := by
    have hne : Dones + 8 * i ≠ T := by omega
    rw [lookupL_set_ne mem (Dones + 8 * i) T _ hne]
    exact hmem.hTri
  refine ⟨htri, ?_, ?_, hframe⟩
  · intro j w hj hn
    by_cases hji : j < i
    · have hne : Dones + 8 * i ≠ Dones + 8 * j := by omega
      rw [lookupL_set_ne mem (Dones + 8 * i) (Dones + 8 * j) _ hne]
      exact hmem.hDone j w hji hn
    · have hji_eq : j = i := by omega
      subst j
      have h1 : lookupL mem (Dones + 8 * i) = some (.u w) := hmem.hRest i w (by omega) hn
      rw [hcur] at h1
      have how : ow = w := by cases h1; rfl
      subst w
      exact lookupL_set_self _ _ _
  · intro j w hj hn
    have hne : Dones + 8 * i ≠ Dones + 8 * j := by omega
    rw [lookupL_set_ne mem (Dones + 8 * i) (Dones + 8 * j) _ hne]
    exact hmem.hRest j w (by omega) hn


theorem evalR_readP_of_lookup (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (slot : Nat) (v : MVal)
    (h : lookupL locs slot = some v) :
    evalR mem locs (.readP ⟨slot, []⟩) = some v := by
  simp [evalR, readPlace, goPlace, h]

theorem notMemInv_unk_word (T Dones DU bitLen : Nat) (mask0 : W) (ones : List W) (uopt : Option (List W))
    (i : Nat) (mem : List (Nat × MVal))
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (hmem : NotMemInv T Dones DU bitLen mask0 ones uopt i mem)
    (uxs : List W) (hu : uopt = some uxs) (j : Nat) (w : W) (hn : nthOpt uxs j = some w) :
    lookupL mem (DU + 8 * j) = some (.u w) := by
  have hfr := hmem.hFrame (DU + 8 * j) (by intro k hk hcon; omega)
  rw [hfr]
  exact memInit_not_unk_word T Dones DU bitLen ones uopt hTD hDOU uxs hu j w hn

end MirStore
