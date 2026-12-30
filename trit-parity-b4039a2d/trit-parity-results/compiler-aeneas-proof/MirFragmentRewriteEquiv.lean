import Aeneas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 2000000
set_option maxRecDepth 8192

namespace MirFrag

/-- Formal MIR fragment value type: 64-bit words (`BitVec 64`). -/
abbrev W := BitVec 64

/-- Interpreter state: local variable slots plus explicit `TriVec`/`Vec` memory fields. -/
structure MirState where
  locals : List (Nat × W)
  selfOnes : List W
  selfUnk : Option (List W)
  otherOnes : List W
  otherUnk : Option (List W)
  newUnk : Option (List W)
  loopW : Nat
  selfLen : Nat
  countAcc : Nat
  planes : List W
  deriving Repr

def setLocal (l : List (Nat × W)) (k : Nat) (v : W) : List (Nat × W) := (k, v) :: l

def getLocal (l : List (Nat × W)) (k : Nat) : W :=
  match l with
  | [] => 0#64
  | (j, v) :: rest => if j = k then v else getLocal rest k

theorem getLocal_set_self (l : List (Nat × W)) (k : Nat) (v : W) :
    getLocal (setLocal l k v) k = v := by
  simp [getLocal, setLocal]

theorem getLocal_set_ne (l : List (Nat × W)) (k j : Nat) (v : W) (h : k ≠ j) :
    getLocal (setLocal l k v) j = getLocal l j := by
  simp [getLocal, setLocal, h]

inductive MExpr where
  | constW (w : W)
  | localW (k : Nat)
  | andW (a b : MExpr)
  | orW (a b : MExpr)
  | notW (a : MExpr)
  | selfOnesAtW
  | selfUnkAtW
  | otherOnesAtW
  | otherUnkAtW
  | maskOfW (lastMaskLocal : Nat)
  | planePopcountAtW
  deriving Repr

def maskOfPure (w : Nat) (len : Nat) (last : W) : W :=
  if w + 1 = (len + 63) / 64 then last else (~~~ (0#64 : W))

def evalExpr (st : MirState) (e : MExpr) : W :=
  match e with
  | .constW w => w
  | .localW k => getLocal st.locals k
  | .andW a b => evalExpr st a &&& evalExpr st b
  | .orW a b => evalExpr st a ||| evalExpr st b
  | .notW a => ~~~ (evalExpr st a)
  | .selfOnesAtW => st.selfOnes.getD st.loopW (0#64)
  | .selfUnkAtW =>
      match st.selfUnk with
      | none => 0#64
      | some ps => ps.getD st.loopW 0#64
  | .otherOnesAtW => st.otherOnes.getD st.loopW 0#64
  | .otherUnkAtW =>
      match st.otherUnk with
      | none => 0#64
      | some ps => ps.getD st.loopW 0#64
  | .maskOfW lk => maskOfPure st.loopW st.selfLen (getLocal st.locals lk)
  | .planePopcountAtW => BitVec.cpop (st.planes.getD st.loopW 0#64)

inductive MStmt where
  | assignLocal (k : Nat) (e : MExpr)
  | setSelfOnesAtW (valE : MExpr)
  | pushNewUnkW (valE : MExpr)
  | addCountAccAtW
  | incLoopW
  deriving Repr

/-- Single statement step; `none` models panic (index out of bounds on `selfOnes` write). -/
def stepStmt (st : MirState) (s : MStmt) : Option MirState :=
  match s with
  | .assignLocal k e => some { st with locals := setLocal st.locals k (evalExpr st e) }
  | .setSelfOnesAtW valE =>
      let v := evalExpr st valE
      if st.loopW < st.selfOnes.length then
        some { st with selfOnes := st.selfOnes.set st.loopW v }
      else none
  | .pushNewUnkW valE =>
      let v := evalExpr st valE
      match st.newUnk with
      | none => some st
      | some ps => some { st with newUnk := some (ps ++ [v]) }
  | .addCountAccAtW =>
      let pc := (evalExpr st .planePopcountAtW).toNat
      some { st with countAcc := st.countAcc + pc }
  | .incLoopW =>
      some { st with loopW := st.loopW + 1 }

def evalStmts (stmts : List MStmt) (st : MirState) : Option MirState :=
  match stmts with
  | [] => some st
  | s :: rest =>
      match stepStmt st s with
      | none => none
      | some st1 => evalStmts rest st1

/-- Denotational control-flow / basic-block syntax for the formal MIR fragment:
- `execThen stmts next`: execute basic-block statements then jump to `next` (`Goto`);
- `switchTag ...`: switch terminator on a local tag to one of three case targets or default;
- `done stmts`: execute final statements and `Return`. -/
inductive MCode where
  | execThen (stmts : List MStmt) (next : MCode)
  | switchTag (k : Nat) (t0 : Nat) (b0 : MCode) (t1 : Nat) (b1 : MCode) (t2 : Nat) (b2 : MCode) (defB : MCode)
  | done (stmts : List MStmt)
  deriving Repr

/-- Structural interpreter over the MIR control-flow syntax (total, fuel-free). -/
def evalCode (c : MCode) (st : MirState) : Option MirState :=
  match c with
  | .execThen stmts next =>
      match evalStmts stmts st with
      | none => none
      | some st1 => evalCode next st1
  | .switchTag k t0 b0 t1 b1 t2 b2 defB =>
      let v := (getLocal st.locals k).toNat
      if v = t0 then evalCode b0 st
      else if v = t1 then evalCode b1 st
      else if v = t2 then evalCode b2 st
      else evalCode defB st
  | .done stmts => evalStmts stmts st

def obind {α β : Type _} (x : Option α) (f : α → Option β) : Option β :=
  match x with
  | none => none
  | some a => f a

def runLoopN (body : MirState → Option MirState) (n : Nat) (st : MirState) : Option MirState :=
  match n with
  | 0 => some st
  | k + 1 => obind (body st) (fun s1 => runLoopN body k s1)

theorem runLoopN_succ (body : MirState → Option MirState) (k : Nat) (st : MirState) :
    runLoopN body (k + 1) st = obind (body st) (fun s1 => runLoopN body k s1) := by
  simp [runLoopN]

structure StateRel (a b : MirState) : Prop where
  selfOnes_eq : a.selfOnes = b.selfOnes
  selfUnk_eq : a.selfUnk = b.selfUnk
  otherOnes_eq : a.otherOnes = b.otherOnes
  otherUnk_eq : a.otherUnk = b.otherUnk
  newUnk_eq : a.newUnk = b.newUnk
  loopW_eq : a.loopW = b.loopW
  selfLen_eq : a.selfLen = b.selfLen
  countAcc_eq : a.countAcc = b.countAcc
  planes_eq : a.planes = b.planes
  local5_eq : getLocal a.locals 5 = getLocal b.locals 5
  local6_eq : getLocal a.locals 6 = getLocal b.locals 6

theorem stateRel_refl (st : MirState) : StateRel st st :=
  { selfOnes_eq := rfl, selfUnk_eq := rfl, otherOnes_eq := rfl, otherUnk_eq := rfl,
    newUnk_eq := rfl, loopW_eq := rfl, selfLen_eq := rfl, countAcc_eq := rfl,
    planes_eq := rfl, local5_eq := rfl, local6_eq := rfl }

def OptRel (R : MirState → MirState → Prop) (x y : Option MirState) : Prop :=
  match x, y with
  | some a, some b => R a b
  | none, none => True
  | _, _ => False

theorem optRel_obind (x y : Option MirState) (f g : MirState → Option MirState)
    (hxy : OptRel StateRel x y)
    (hstep : ∀ a b, StateRel a b → OptRel StateRel (f a) (g b)) :
    OptRel StateRel (obind x f) (obind y g) := by
  cases x with
  | none =>
      cases y with
      | none => trivial
      | some b => simp [OptRel] at hxy
  | some a =>
      cases y with
      | none => simp [OptRel] at hxy
      | some b =>
          simp only [obind]
          exact hstep a b hxy

theorem runLoopN_optRel (bodyO bodyR : MirState → Option MirState)
    (hstep : ∀ a b, StateRel a b → OptRel StateRel (bodyO a) (bodyR b))
    (n : Nat) (a b : MirState) (hab : StateRel a b) :
    OptRel StateRel (runLoopN bodyO n a) (runLoopN bodyR n b) := by
  induction n generalizing a b with
  | zero =>
      simp only [runLoopN]
      exact hab
  | succ k ih =>
      rw [runLoopN_succ, runLoopN_succ]
      apply optRel_obind
      · exact hstep a b hab
      · intro x y hxy
        exact ih x y hxy

theorem option_eq_none_or_some {α : Type _} (o : Option α) :
    o = none ∨ ∃ a, o = some a := by
  cases o with
  | none => exact Or.inl rfl
  | some a => exact Or.inr ⟨a, rfl⟩

abbrev lO1 : Nat := 0
abbrev lO2 : Nat := 1
abbrev lX1 : Nat := 2
abbrev lX2 : Nat := 3
abbrev lAlg : Nat := 5
abbrev lLastMask : Nat := 6
abbrev lO : Nat := 10
abbrev lX : Nat := 11
abbrev lOOut : Nat := 12
abbrev lXOut : Nat := 13
abbrev lF1 : Nat := 14
abbrev lF2 : Nat := 15
abbrev lFOut : Nat := 16

def binW (isOr : Bool) (a b : MExpr) : MExpr :=
  if isOr then .orW a b else .andW a b

def xOutExpr : MExpr := .andW (.orW (.localW lX1) (.localW lX2)) (.maskOfW lLastMask)
def bochOExpr (isOr : Bool) : MExpr :=
  .andW (.andW (binW isOr (.localW lO1) (.localW lO2)) (.notW (.localW lXOut))) (.maskOfW lLastMask)

def f1Expr : MExpr := .andW (.notW (.localW lO1)) (.notW (.localW lX1))
def f2Expr : MExpr := .andW (.notW (.localW lO2)) (.notW (.localW lX2))
def oOutExpr (isOr : Bool) : MExpr := .andW (binW isOr (.localW lO1) (.localW lO2)) (.maskOfW lLastMask)
def fOutExpr (isOr : Bool) : MExpr := .andW (binW (!isOr) (.localW lF1) (.localW lF2)) (.maskOfW lLastMask)
def xCompExpr : MExpr := .andW (.notW (.orW (.localW lOOut) (.localW lFOut))) (.maskOfW lLastMask)

def inputStmts : List MStmt :=
  [.assignLocal lO1 .selfOnesAtW,
   .assignLocal lO2 .otherOnesAtW,
   .assignLocal lX1 .selfUnkAtW,
   .assignLocal lX2 .otherUnkAtW]

/-- Original structured MIR control flow: `let (o,x) = match alg ...; self.ones[w] = o; push x; w+=1`. -/
def origAssignCode (isOr : Bool) : MCode :=
  .execThen inputStmts
    (.switchTag lAlg
      2 (.execThen
          [.assignLocal lXOut xOutExpr, .assignLocal lO (bochOExpr isOr), .assignLocal lX (.localW lXOut)]
          (.done [.setSelfOnesAtW (.localW lO), .pushNewUnkW (.localW lX), .incLoopW]))
      0 (.execThen
          [.assignLocal lF1 f1Expr, .assignLocal lF2 f2Expr,
           .assignLocal lOOut (oOutExpr isOr), .assignLocal lFOut (fOutExpr isOr),
           .assignLocal lO (.localW lOOut), .assignLocal lX xCompExpr]
          (.done [.setSelfOnesAtW (.localW lO), .pushNewUnkW (.localW lX), .incLoopW]))
      1 (.execThen
          [.assignLocal lF1 f1Expr, .assignLocal lF2 f2Expr,
           .assignLocal lOOut (oOutExpr isOr), .assignLocal lFOut (fOutExpr isOr),
           .assignLocal lO (.localW lOOut), .assignLocal lX xCompExpr]
          (.done [.setSelfOnesAtW (.localW lO), .pushNewUnkW (.localW lX), .incLoopW]))
      (.done [.incLoopW]))

/-- Rewritten structured MIR control flow: per-branch assignments and in-branch writes, no `o`/`x` locals. -/
def rewriteAssignCode (isOr : Bool) : MCode :=
  .execThen inputStmts
    (.switchTag lAlg
      2 (.execThen
          [.assignLocal lXOut xOutExpr,
           .setSelfOnesAtW (bochOExpr isOr), .pushNewUnkW (.localW lXOut)]
          (.done [.incLoopW]))
      0 (.execThen
          [.assignLocal lF1 f1Expr, .assignLocal lF2 f2Expr,
           .assignLocal lOOut (oOutExpr isOr), .assignLocal lFOut (fOutExpr isOr),
           .setSelfOnesAtW (.localW lOOut), .pushNewUnkW xCompExpr]
          (.done [.incLoopW]))
      1 (.execThen
          [.assignLocal lF1 f1Expr, .assignLocal lF2 f2Expr,
           .assignLocal lOOut (oOutExpr isOr), .assignLocal lFOut (fOutExpr isOr),
           .setSelfOnesAtW (.localW lOOut), .pushNewUnkW xCompExpr]
          (.done [.incLoopW]))
      (.done [.incLoopW]))

def bodyAssignO (isOr : Bool) (st : MirState) : Option MirState :=
  evalCode (origAssignCode isOr) st

def bodyAssignR (isOr : Bool) (st : MirState) : Option MirState :=
  evalCode (rewriteAssignCode isOr) st

theorem bodyAssign_optRel (isOr : Bool) (a b : MirState)
    (hab : StateRel a b) (hlt : a.loopW < a.selfOnes.length) :
    OptRel StateRel (bodyAssignO isOr a) (bodyAssignR isOr b) := by
  rcases a with ⟨la, oa, ua, loa, uoa, nua, wa, lena, ca, pa⟩
  rcases b with ⟨lb, ob, ub, lob, uob, nub, wb, lenb, cb, pb⟩
  dsimp only at hab hlt ⊢
  have hso := hab.selfOnes_eq
  have hsu := hab.selfUnk_eq
  have hoo := hab.otherOnes_eq
  have hou := hab.otherUnk_eq
  have hnu0 := hab.newUnk_eq
  have hlw := hab.loopW_eq
  have hsl := hab.selfLen_eq
  have hca := hab.countAcc_eq
  have hpl := hab.planes_eq
  have h5 := hab.local5_eq
  have h6 := hab.local6_eq
  dsimp only at hso hsu hoo hou hnu0 hlw hsl hca hpl h5 h6
  subst ob; subst ub; subst lob; subst uob; subst nub; subst wb; subst lenb; subst cb; subst pb
  cases isOr <;>
    by_cases h2 : (getLocal la 5).toNat = 2 <;>
    by_cases h0 : (getLocal la 5).toNat = 0 <;>
    by_cases h1 : (getLocal la 5).toNat = 1 <;>
    rcases option_eq_none_or_some nua with hnu | ⟨ps, hps⟩
  all_goals simp_all [OptRel, bodyAssignO, bodyAssignR, origAssignCode, rewriteAssignCode, evalCode, evalStmts,
    stepStmt, evalExpr, getLocal, setLocal, binW, xOutExpr, bochOExpr, oOutExpr, fOutExpr, f1Expr, f2Expr,
    xCompExpr, inputStmts, maskOfPure, lO1, lO2, lX1, lX2, lO, lX, lOOut, lXOut, lF1, lF2, lFOut, lAlg, lLastMask]
  all_goals apply StateRel.mk <;> simp_all [getLocal, setLocal]

theorem bodyAssignO_some_fields (isOr : Bool) (st s1 : MirState)
    (hlt : st.loopW < st.selfOnes.length) (h : bodyAssignO isOr st = some s1) :
    s1.loopW = st.loopW + 1 ∧ s1.selfOnes.length = st.selfOnes.length := by
  by_cases h2 : (getLocal st.locals 5).toNat = 2 <;>
    by_cases h0 : (getLocal st.locals 5).toNat = 0 <;>
    by_cases h1 : (getLocal st.locals 5).toNat = 1 <;>
    rcases option_eq_none_or_some st.newUnk with hnu | ⟨ps, hps⟩
  all_goals simp_all [bodyAssignO, origAssignCode, evalCode, evalStmts, stepStmt, evalExpr, getLocal, setLocal,
    inputStmts, xOutExpr, bochOExpr, f1Expr, f2Expr, oOutExpr, fOutExpr, xCompExpr, maskOfPure, binW,
    lO1, lO2, lX1, lX2, lO, lX, lOOut, lXOut, lF1, lF2, lFOut, lAlg, lLastMask]
  all_goals subst s1 <;> simp [List.length_set]

theorem obind_of_some {α β : Type _} (a : α) (f : α → Option β) :
    obind (some a) f = f a := rfl

theorem obind_of_none {α β : Type _} (f : α → Option β) :
    obind (none : Option α) f = none := rfl

theorem assign_loop_optRel (isOr : Bool) (n : Nat) (a b : MirState)
    (hab : StateRel a b) (hbound : a.loopW + n ≤ a.selfOnes.length) :
    OptRel StateRel (runLoopN (bodyAssignO isOr) n a) (runLoopN (bodyAssignR isOr) n b) := by
  induction n generalizing a b with
  | zero =>
      simp only [runLoopN]
      exact hab
  | succ k ih =>
      have hlt : a.loopW < a.selfOnes.length := by omega
      have hbody := bodyAssign_optRel isOr a b hab hlt
      rcases option_eq_none_or_some (bodyAssignO isOr a) with hx0 | ⟨s1o, hxo⟩
      · have hy0 : bodyAssignR isOr b = none := by
          rcases option_eq_none_or_some (bodyAssignR isOr b) with h0 | ⟨s, h1⟩
          · exact h0
          · rw [hx0, h1] at hbody; simp [OptRel] at hbody
        simp [runLoopN_succ, hx0, hy0, obind, OptRel]
      · rcases option_eq_none_or_some (bodyAssignR isOr b) with hy0 | ⟨s1r, hyo⟩
        · rw [hxo, hy0] at hbody; simp [OptRel] at hbody
        · have hrel1 : StateRel s1o s1r := by
            have h' := hbody
            simp only [hxo, hyo, OptRel] at h'
            exact h'
          have hfields := bodyAssignO_some_fields isOr a s1o hlt hxo
          have hnext_bound : s1o.loopW + k ≤ s1o.selfOnes.length := by
            rw [hfields.1, hfields.2]
            omega
          have htail := ih s1o s1r hrel1 hnext_bound
          simp only [runLoopN_succ, hxo, hyo, obind_of_some]
          exact htail

def obsFields (st : MirState) : List W × Option (List W) := (st.selfOnes, st.newUnk)

theorem assign_loop_obs_equiv (isOr : Bool) (n : Nat) (st : MirState)
    (hbound : st.loopW + n ≤ st.selfOnes.length) :
    obsFields <$> runLoopN (bodyAssignO isOr) n st =
      obsFields <$> runLoopN (bodyAssignR isOr) n st := by
  have h := assign_loop_optRel isOr n st st (stateRel_refl st) hbound
  rcases option_eq_none_or_some (runLoopN (bodyAssignO isOr) n st) with hx0 | ⟨sO, hxo⟩
  · have hy0 : runLoopN (bodyAssignR isOr) n st = none := by
      rcases option_eq_none_or_some (runLoopN (bodyAssignR isOr) n st) with h0 | ⟨s, h1⟩
      · exact h0
      · rw [hx0, h1] at h; simp [OptRel] at h
    rw [hx0, hy0]
  · rcases option_eq_none_or_some (runLoopN (bodyAssignR isOr) n st) with h0 | ⟨sR, h1⟩
    · rw [hxo, h0] at h; simp [OptRel] at h
    · rw [hxo, h1]
      have hrel : StateRel sO sR := by
        have h' := h
        simp only [hxo, h1, OptRel] at h'
        exact h'
      simp [obsFields, hrel.selfOnes_eq, hrel.newUnk_eq]


/-- `count_unknowns` original-style loop body program (accumulate popcount in block 0, increment index in block 1). -/
def origCountCode : MCode :=
  .execThen [.addCountAccAtW] (.done [.incLoopW])

/-- `count_unknowns` rewritten index-loop body program (single block accumulate + increment). -/
def rewriteCountCode : MCode :=
  .done [.addCountAccAtW, .incLoopW]

def bodyCountO (st : MirState) : Option MirState := evalCode origCountCode st
def bodyCountR (st : MirState) : Option MirState := evalCode rewriteCountCode st

theorem bodyCount_optRel (a b : MirState) (hab : StateRel a b) :
    OptRel StateRel (bodyCountO a) (bodyCountR b) := by
  rcases a with ⟨la, oa, ua, loa, uoa, nua, wa, lena, ca, pa⟩
  rcases b with ⟨lb, ob, ub, lob, uob, nub, wb, lenb, cb, pb⟩
  have hso := hab.selfOnes_eq
  have hsu := hab.selfUnk_eq
  have hoo := hab.otherOnes_eq
  have hou := hab.otherUnk_eq
  have hnu0 := hab.newUnk_eq
  have hlw := hab.loopW_eq
  have hsl := hab.selfLen_eq
  have hca := hab.countAcc_eq
  have hpl := hab.planes_eq
  have h5 := hab.local5_eq
  have h6 := hab.local6_eq
  dsimp only at hso hsu hoo hou hnu0 hlw hsl hca hpl h5 h6
  subst ob; subst ub; subst lob; subst uob; subst nub; subst wb; subst lenb; subst cb; subst pb
  simp [OptRel, bodyCountO, bodyCountR, origCountCode, rewriteCountCode, evalCode, evalStmts, stepStmt, evalExpr]
  apply StateRel.mk <;> simp [getLocal, setLocal, h5, h6]

/-- Single-step accumulator specification: `countAcc` increases by `popcount` of current plane word. -/
theorem bodyCountO_acc_spec (st s1 : MirState) (h : bodyCountO st = some s1) :
    s1.countAcc = st.countAcc + (BitVec.cpop (st.planes.getD st.loopW 0#64)).toNat ∧
      s1.loopW = st.loopW + 1 := by
  simp [bodyCountO, origCountCode, evalCode, evalStmts, stepStmt, evalExpr] at h
  subst s1
  exact ⟨by simp, by simp⟩

theorem count_loop_optRel (n : Nat) (a b : MirState) (hab : StateRel a b) :
    OptRel StateRel (runLoopN bodyCountO n a) (runLoopN bodyCountR n b) := by
  induction n generalizing a b with
  | zero =>
      simp only [runLoopN]
      exact hab
  | succ k ih =>
      have hbody := bodyCount_optRel a b hab
      rcases option_eq_none_or_some (bodyCountO a) with hx0 | ⟨s1o, hxo⟩
      · have hy0 : bodyCountR b = none := by
          rcases option_eq_none_or_some (bodyCountR b) with h0 | ⟨s, h1⟩
          · exact h0
          · rw [hx0, h1] at hbody; simp [OptRel] at hbody
        simp [runLoopN_succ, hx0, hy0, obind, OptRel]
      · rcases option_eq_none_or_some (bodyCountR b) with hy0 | ⟨s1r, hyo⟩
        · rw [hxo, hy0] at hbody; simp [OptRel] at hbody
        · have hrel1 : StateRel s1o s1r := by
            have h' := hbody
            simp only [hxo, hyo, OptRel] at h'
            exact h'
          have htail := ih s1o s1r hrel1
          simp only [runLoopN_succ, hxo, hyo, obind_of_some]
          exact htail

/-- Full `n`-iteration loop equivalence for `count_unknowns` loop rewrite in formal MIR fragment
interpreter: holds for all `n` and all starting states (both start from same `st`), including `countAcc`! -/
theorem count_loop_obs_equiv (n : Nat) (st : MirState) :
    (fun s => (s.countAcc, s.loopW, s.selfOnes, s.newUnk)) <$> runLoopN bodyCountO n st =
      (fun s => (s.countAcc, s.loopW, s.selfOnes, s.newUnk)) <$> runLoopN bodyCountR n st := by
  have h := count_loop_optRel n st st (stateRel_refl st)
  rcases option_eq_none_or_some (runLoopN bodyCountO n st) with hx0 | ⟨sO, hxo⟩
  · have hy0 : runLoopN bodyCountR n st = none := by
      rcases option_eq_none_or_some (runLoopN bodyCountR n st) with h0 | ⟨s, h1⟩
      · exact h0
      · rw [hx0, h1] at h; simp [OptRel] at h
    rw [hx0, hy0]
  · rcases option_eq_none_or_some (runLoopN bodyCountR n st) with h0 | ⟨sR, h1⟩
    · rw [hxo, h0] at h; simp [OptRel] at h
    · rw [hxo, h1]
      have hrel : StateRel sO sR := by
        have h' := h
        simp only [hxo, h1, OptRel] at h'
        exact h'
      simp [hrel.selfOnes_eq, hrel.newUnk_eq, hrel.countAcc_eq, hrel.loopW_eq]

end MirFrag
