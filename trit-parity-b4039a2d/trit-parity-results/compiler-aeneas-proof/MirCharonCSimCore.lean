import MirCharonCEval

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def EvalSpec (inp : CInput) (r : CRes) : Prop :=
  ∃ f0 : Nat, ∀ f : Nat, f0 ≤ f → cEvalF f inp = r

theorem cEvalF_zero_eq : cEvalF 0 = cEvalBaseStep := by rfl
theorem cEvalF_succ_eq (n : Nat) : cEvalF (n + 1) = cEvalStep (cEvalF n) := by rfl

theorem evalSpec_of_step_all (inp : CInput) (r : CRes)
    (h : ∀ self : CInput → CRes, cEvalStep self inp = r) : EvalSpec inp r := by
  refine ⟨1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  rw [cEvalF_succ_eq]
  exact h (cEvalF n)

theorem evalSpec_stmts_nil (e : CEnv) : EvalSpec (.inStmts [] e) (.cNext e) := by
  refine ⟨1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  rw [cEvalF_succ_eq]
  rfl

theorem evalSpec_stmts_cons {st : CStmt} {rest : List CStmt} {e e1 : CEnv} {r : CRes}
    (h1 : EvalSpec (.inOne st e) (.cNext e1)) (hrest : EvalSpec (.inStmts rest e1) r) :
    EvalSpec (.inStmts (st :: rest) e) r := by
  obtain ⟨f1, hf1⟩ := h1
  obtain ⟨fr, hfr⟩ := hrest
  refine ⟨max f1 fr + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hn1 : f1 ≤ n := by omega
  have hnr : fr ≤ n := by omega
  rw [cEvalF_succ_eq]
  show (match cEvalF n (.inOne st e) with
        | .cNext e1' => cEvalF n (.inStmts rest e1')
        | other => other) = r
  rw [hf1 n hn1]
  exact hfr n hnr

theorem evalSpec_stmts_stop {st : CStmt} {rest : List CStmt} {e : CEnv} {r : CRes}
    (h1 : EvalSpec (.inOne st e) r) (hnot : ∀ e', r ≠ .cNext e') :
    EvalSpec (.inStmts (st :: rest) e) r := by
  obtain ⟨f1, hf1⟩ := h1
  refine ⟨f1 + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hn1 : f1 ≤ n := by omega
  rw [cEvalF_succ_eq]
  show (match cEvalF n (.inOne st e) with
        | .cNext e1' => cEvalF n (.inStmts rest e1')
        | other => other) = r
  rw [hf1 n hn1]
  cases r with
  | cNext e' => exact absurd rfl (hnot e')
  | _ => rfl

theorem evalSpec_storageLive (sid slot : Nat) (e : CEnv) :
    EvalSpec (.inOne (CStmt.mk sid (.ckStorageLive slot)) e) (.cNext e) := by
  apply evalSpec_of_step_all
  intro self
  rfl

theorem evalSpec_storageDead (sid slot : Nat) (e : CEnv) :
    EvalSpec (.inOne (CStmt.mk sid (.ckStorageDead slot)) e) (.cNext e) := by
  apply evalSpec_of_step_all
  intro self
  rfl

theorem evalSpec_borrowck (sid : Nat) (e : CEnv) :
    EvalSpec (.inOne (CStmt.mk sid (.ckBorrowck)) e) (.cNext e) := by
  apply evalSpec_of_step_all
  intro self
  rfl

theorem evalSpec_break (sid d : Nat) (e : CEnv) :
    EvalSpec (.inOne (CStmt.mk sid (.ckBreak d)) e) (.cBreak d e) := by
  apply evalSpec_of_step_all
  intro self
  rfl

theorem evalSpec_continue (sid d : Nat) (e : CEnv) :
    EvalSpec (.inOne (CStmt.mk sid (.ckContinue d)) e) (.cCont d e) := by
  apply evalSpec_of_step_all
  intro self
  rfl

theorem evalSpec_return (sid : Nat) (e : CEnv) :
    EvalSpec (.inOne (CStmt.mk sid (.ckReturn)) e) (.cRet e) := by
  apply evalSpec_of_step_all
  intro self
  rfl

theorem evalSpec_unwindResume (sid : Nat) (e : CEnv) :
    EvalSpec (.inOne (CStmt.mk sid (.ckUnwindResume)) e) (.cUnw e) := by
  apply evalSpec_of_step_all
  intro self
  rfl

theorem evalSpec_unwindTerminate (sid : Nat) (e : CEnv) :
    EvalSpec (.inOne (CStmt.mk sid (.ckUnwindTerminate)) e) (.cTerm (PC_TERM_BASE + e.uw.code) e.st) := by
  apply evalSpec_of_step_all
  intro self
  rfl

theorem evalSpec_assign {sid : Nat} {lhs : CPlace} {rhs : CRValue} {e : CEnv}
    {v : MVal} {lM : List (Nat × MVal)} {sM : MState} {l2 : List (Nat × MVal)} {s2 : MState}
    (hrv : cEvalRVal e.st e.locs e.frameId rhs = some v)
    (hinv : cInvalidateRvMoves e.st e.locs e.frameId rhs = (lM, sM))
    (hst : applyStore sM lM (mapPPlace e.frameId lhs) v = some (l2, s2)) :
    EvalSpec (.inOne (CStmt.mk sid (.ckAssign lhs rhs)) e)
      (.cNext { e with locs := l2, st := s2 }) := by
  apply evalSpec_of_step_all
  intro self
  simp [cEvalStep, hrv, hinv, hst]

theorem evalSpec_drop_skip {sid dropFunId : Nat} {place : CPlace} {ou : CBlock} {e : CEnv} {dk : DropKind} {v : MVal}
    (hdk : cDropKindOf dropFunId = some dk)
    (hrp : readPlace e.st e.locs (mapPPlace e.frameId place) = some v)
    (hskip : cShouldDrop dk v = false) :
    EvalSpec (.inOne (CStmt.mk sid (.ckDrop place dropFunId ou)) e) (.cNext e) := by
  apply evalSpec_of_step_all
  intro self
  simp [cEvalStep, hdk, hrp, hskip]

theorem cEvalBody_at_fuel_of_evalSpec {F : Nat} {body : CBody} {s : MState} {args : List MVal} {r : CRes} {f0 : Nat}
    (hac : body.argCount = args.length)
    (hspec : ∀ f : Nat, f0 ≤ f → cEvalF f (.inStmts body.blk.stmts
                { locs := cBindSlotsFrom 1 1 args ([] : List (Nat × MVal)), st := s, uw := initUw, frameId := 1, nextFrame := 2 }) = r)
    (hF : f0 ≤ F) :
    cEvalBody F body s args = cOutcomeOfFrame 1 r := by
  simp [cEvalBody, cEvalStmts, hac, hspec F hF]

def MemObsEq (m1 m2 : List (Nat × MVal)) : Prop :=
  ∀ a : Nat, lookupL m1 a = lookupL m2 a

def MStateObsEq (s1 s2 : MState) : Prop :=
  MemObsEq s1.mem s2.mem ∧ s1.live = s2.live ∧ s1.nextPtr = s2.nextPtr ∧
    s1.allocLog = s2.allocLog ∧ s1.freeLog = s2.freeLog

def OutcomeSimEq (o1 o2 : Outcome) : Prop :=
  match o1, o2 with
  | .ok v1 s1, .ok v2 s2 => v1 = v2 ∧ MStateObsEq s1 s2
  | .ub c1 s1, .ub c2 s2 => c1 = c2 ∧ MStateObsEq s1 s2
  | .terminated c1 s1, .terminated c2 s2 => c1 = c2 ∧ MStateObsEq s1 s2
  | .outOfBudget s1, .outOfBudget s2 => MStateObsEq s1 s2
  | .panicked c1 cb1 ds1 s1, .panicked c2 cb2 ds2 s2 => c1 = c2 ∧ cb1 = cb2 ∧ ds1 = ds2 ∧ MStateObsEq s1 s2
  | _, _ => False

theorem memObsEq_refl (m : List (Nat × MVal)) : MemObsEq m m := fun _ => rfl
theorem memObsEq_trans {m1 m2 m3 : List (Nat × MVal)} (h12 : MemObsEq m1 m2) (h23 : MemObsEq m2 m3) : MemObsEq m1 m3 := by
  intro a
  rw [h12 a, h23 a]
theorem mstateObsEq_refl (s : MState) : MStateObsEq s s :=
  ⟨memObsEq_refl s.mem, rfl, rfl, rfl, rfl⟩
theorem mstateObsEq_trans {s1 s2 s3 : MState} (h12 : MStateObsEq s1 s2) (h23 : MStateObsEq s2 s3) : MStateObsEq s1 s3 :=
  ⟨memObsEq_trans h12.1 h23.1, h12.2.1.trans h23.2.1, h12.2.2.1.trans h23.2.2.1,
   h12.2.2.2.1.trans h23.2.2.2.1, h12.2.2.2.2.trans h23.2.2.2.2⟩

theorem outcomeSimEq_refl (o : Outcome) : OutcomeSimEq o o := by
  cases o with
  | ok v s => exact ⟨rfl, mstateObsEq_refl s⟩
  | panicked c cb ds s => exact ⟨rfl, rfl, rfl, mstateObsEq_refl s⟩
  | ub c s => exact ⟨rfl, mstateObsEq_refl s⟩
  | terminated c s => exact ⟨rfl, mstateObsEq_refl s⟩
  | outOfBudget s => exact mstateObsEq_refl s

theorem outcomeSimEq_of_eq {o1 o2 : Outcome} (h : o1 = o2) : OutcomeSimEq o1 o2 := by
  cases h
  exact outcomeSimEq_refl _

theorem outcomeSimEq_trans {o1 o2 o3 : Outcome} (h12 : OutcomeSimEq o1 o2) (h23 : OutcomeSimEq o2 o3) : OutcomeSimEq o1 o3 := by
  cases o1 with
  | ok v1 s1 =>
    cases o2 with
    | ok v2 s2 =>
      cases o3 with
      | ok v3 s3 =>
        simp only [OutcomeSimEq] at h12 h23 ⊢
        exact ⟨by rw [h12.1, h23.1], mstateObsEq_trans h12.2 h23.2⟩
      | panicked c3 cb3 ds3 s3 => simp [OutcomeSimEq] at h23
      | ub c3 s3 => simp [OutcomeSimEq] at h23
      | terminated c3 s3 => simp [OutcomeSimEq] at h23
      | outOfBudget s3 => simp [OutcomeSimEq] at h23
    | panicked c2 cb2 ds2 s2 => simp [OutcomeSimEq] at h12
    | ub c2 s2 => simp [OutcomeSimEq] at h12
    | terminated c2 s2 => simp [OutcomeSimEq] at h12
    | outOfBudget s2 => simp [OutcomeSimEq] at h12
  | panicked c1 cb1 ds1 s1 =>
    cases o2 with
    | ok v2 s2 => simp [OutcomeSimEq] at h12
    | panicked c2 cb2 ds2 s2 =>
      cases o3 with
      | ok v3 s3 => simp [OutcomeSimEq] at h23
      | panicked c3 cb3 ds3 s3 =>
        simp only [OutcomeSimEq] at h12 h23 ⊢
        exact ⟨by rw [h12.1, h23.1], by rw [h12.2.1, h23.2.1], by rw [h12.2.2.1, h23.2.2.1], mstateObsEq_trans h12.2.2.2 h23.2.2.2⟩
      | ub c3 s3 => simp [OutcomeSimEq] at h23
      | terminated c3 s3 => simp [OutcomeSimEq] at h23
      | outOfBudget s3 => simp [OutcomeSimEq] at h23
    | ub c2 s2 => simp [OutcomeSimEq] at h12
    | terminated c2 s2 => simp [OutcomeSimEq] at h12
    | outOfBudget s2 => simp [OutcomeSimEq] at h12
  | ub c1 s1 =>
    cases o2 with
    | ok v2 s2 => simp [OutcomeSimEq] at h12
    | panicked c2 cb2 ds2 s2 => simp [OutcomeSimEq] at h12
    | ub c2 s2 =>
      cases o3 with
      | ok v3 s3 => simp [OutcomeSimEq] at h23
      | panicked c3 cb3 ds3 s3 => simp [OutcomeSimEq] at h23
      | ub c3 s3 =>
        simp only [OutcomeSimEq] at h12 h23 ⊢
        exact ⟨by rw [h12.1, h23.1], mstateObsEq_trans h12.2 h23.2⟩
      | terminated c3 s3 => simp [OutcomeSimEq] at h23
      | outOfBudget s3 => simp [OutcomeSimEq] at h23
    | terminated c2 s2 => simp [OutcomeSimEq] at h12
    | outOfBudget s2 => simp [OutcomeSimEq] at h12
  | terminated c1 s1 =>
    cases o2 with
    | ok v2 s2 => simp [OutcomeSimEq] at h12
    | panicked c2 cb2 ds2 s2 => simp [OutcomeSimEq] at h12
    | ub c2 s2 => simp [OutcomeSimEq] at h12
    | terminated c2 s2 =>
      cases o3 with
      | ok v3 s3 => simp [OutcomeSimEq] at h23
      | panicked c3 cb3 ds3 s3 => simp [OutcomeSimEq] at h23
      | ub c3 s3 => simp [OutcomeSimEq] at h23
      | terminated c3 s3 =>
        simp only [OutcomeSimEq] at h12 h23 ⊢
        exact ⟨by rw [h12.1, h23.1], mstateObsEq_trans h12.2 h23.2⟩
      | outOfBudget s3 => simp [OutcomeSimEq] at h23
    | outOfBudget s2 => simp [OutcomeSimEq] at h12
  | outOfBudget s1 =>
    cases o2 with
    | ok v2 s2 => simp [OutcomeSimEq] at h12
    | panicked c2 cb2 ds2 s2 => simp [OutcomeSimEq] at h12
    | ub c2 s2 => simp [OutcomeSimEq] at h12
    | terminated c2 s2 => simp [OutcomeSimEq] at h12
    | outOfBudget s2 =>
      cases o3 with
      | ok v3 s3 => simp [OutcomeSimEq] at h23
      | panicked c3 cb3 ds3 s3 => simp [OutcomeSimEq] at h23
      | ub c3 s3 => simp [OutcomeSimEq] at h23
      | terminated c3 s3 => simp [OutcomeSimEq] at h23
      | outOfBudget s3 =>
        simp only [OutcomeSimEq] at h12 h23 ⊢
        exact mstateObsEq_trans h12 h23

theorem evalSpec_switch {sid : Nat} {scr : CScrutinee} {branches : List (CPat × Nat)}
    {fallback : Option Nat} {blocks : List CBlock} {e : CEnv} {tag idx : Nat} {blk : CBlock} {r : CRes}
    (hscr : cScrTag e.st e.locs e.frameId scr = some tag)
    (hsel : cSelectBranch tag branches fallback = some idx)
    (hnth : nthOpt blocks idx = some blk)
    (hblk : EvalSpec (.inStmts blk.stmts e) r) :
    EvalSpec (.inOne (CStmt.mk sid (.ckSwitch scr branches fallback blocks)) e) r := by
  obtain ⟨fb, hfb⟩ := hblk
  refine ⟨fb + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfn : fb ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep]
  simp [hscr, hsel, hnth, hfb n hfn]

theorem evalSpec_call_ok {sid funId : Nat} {args : List COperand} {dest : CPlace} {ou : CBlock}
    {e : CEnv} {vals : List MVal} {lA : List (Nat × MVal)} {sA : MState} {val : MVal} {eRes : CEnv} {l2 : List (Nat × MVal)} {s2 : MState}
    (hargs : cEvalOperands e.st e.locs e.frameId args = some vals)
    (hinv : cInvalidateOpsMoves e.st e.locs e.frameId args = (lA, sA))
    (hmc : ∃ fm, ∀ f : Nat, fm ≤ f → cEvalF f (.inModelCall sid funId vals { e with locs := lA, st := sA }) = .cCallOk val eRes)
    (hst : applyStore eRes.st eRes.locs (mapPPlace e.frameId dest) val = some (l2, s2)) :
    EvalSpec (.inOne (CStmt.mk sid (.ckCall funId args dest ou)) e)
      (.cNext { eRes with locs := l2, st := s2, frameId := e.frameId, uw := e.uw }) := by
  obtain ⟨fm, hfm⟩ := hmc
  refine ⟨max fm 1 + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfn : fm ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep]
  simp [hargs, hinv, hfm n hfn, hst]

theorem cModelBranch_ok (x : MVal) (e : CEnv) :
    cModelBranch [MVal.en 0 [x]] e = CRes.cCallOk (MVal.en 0 [x]) e := by rfl
theorem cModelBranch_err (fs : List MVal) (e : CEnv) :
    cModelBranch [MVal.en 1 fs] e = CRes.cCallOk (MVal.en 1 [MVal.en 1 fs]) e := by rfl
theorem cModelFromResidual_ok (fs : List MVal) (e : CEnv) :
    cModelFromResidual [MVal.en 1 fs] e = CRes.cCallOk (MVal.en 1 fs) e := by rfl

theorem readPlace_nil_steps {s : MState} {locs : List (Nat × MVal)} {slot : Nat} {v : MVal}
    (h : lookupL locs slot = some v) : readPlace s locs (PPlace.mk slot []) = some v := by
  simp [readPlace, goPlace, h]

theorem applyStore_nil_steps {s : MState} {locs : List (Nat × MVal)} {slot : Nat} {v : MVal} :
    applyStore s locs (PPlace.mk slot []) v = some (setLocal locs slot v, s) := by rfl

end MirAlloc
