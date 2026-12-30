import MirCharonSimAndPreM

set_option maxHeartbeats 100000000
set_option maxRecDepth 200000
set_option linter.unusedVariables false

namespace MirAlloc

theorem cEvalF_stable_succ (n : Nat) (inp : CInput) (r : CRes)
    (h : cEvalF n inp = r) (hno : ∀ s, r ≠ CRes.cOOB s) :
    cEvalF (n + 1) inp = r := by
  induction n generalizing inp r with
  | zero =>
      rw [cEvalF_zero_eq] at h
      have hb : ∃ s, cEvalBaseStep inp = CRes.cOOB s := by
        cases inp <;> exact ⟨_, rfl⟩
      obtain ⟨s, hs⟩ := hb
      rw [hs] at h
      exact absurd h.symm (hno s)
  | succ n ih =>
      rw [cEvalF_succ_eq] at h ⊢
      cases inp with
      | inStmts stmts e =>
          cases stmts with
          | nil =>
              simp only [cEvalStep] at h ⊢
              exact h
          | cons st rest =>
              simp only [cEvalStep] at h ⊢
              cases h1 : cEvalF n (.inOne st e) with
              | cNext e1 =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inOne st e) = CRes.cNext e1 := ih _ _ h1 (by intro s hh; cases hh)
                  have hs2 : cEvalF (n + 1) (.inStmts rest e1) = r := ih _ _ h hno
                  rw [hs1]
                  exact hs2
              | cBreak d e' =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inOne st e) = CRes.cBreak d e' := ih _ _ h1 (by intro s hh; cases hh)
                  rw [hs1]; exact h
              | cCont d e' =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inOne st e) = CRes.cCont d e' := ih _ _ h1 (by intro s hh; cases hh)
                  rw [hs1]; exact h
              | cRet e' =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inOne st e) = CRes.cRet e' := ih _ _ h1 (by intro s hh; cases hh)
                  rw [hs1]; exact h
              | cUnw e' =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inOne st e) = CRes.cUnw e' := ih _ _ h1 (by intro s hh; cases hh)
                  rw [hs1]; exact h
              | cCallOk v e' =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inOne st e) = CRes.cCallOk v e' := ih _ _ h1 (by intro s hh; cases hh)
                  rw [hs1]; exact h
              | cUb c s1 =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inOne st e) = CRes.cUb c s1 := ih _ _ h1 (by intro s hh; cases hh)
                  rw [hs1]; exact h
              | cTerm c s1 =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inOne st e) = CRes.cTerm c s1 := ih _ _ h1 (by intro s hh; cases hh)
                  rw [hs1]; exact h
              | cOOB s1 =>
                  simp only [h1] at h
                  exact absurd h.symm (hno s1)
      | inLoop body e =>
          simp only [cEvalStep] at h ⊢
          cases h1 : cEvalF n (.inStmts body.stmts e) with
          | cNext e1 =>
              simp only [h1] at h
              have hs1 : cEvalF (n + 1) (.inStmts body.stmts e) = CRes.cNext e1 := ih _ _ h1 (by intro s hh; cases hh)
              have hs2 : cEvalF (n + 1) (.inLoop body e1) = r := ih _ _ h hno
              rw [hs1]
              exact hs2
          | cCont d e1 =>
              cases d with
              | zero =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inStmts body.stmts e) = CRes.cCont 0 e1 := ih _ _ h1 (by intro s hh; cases hh)
                  have hs2 : cEvalF (n + 1) (.inLoop body e1) = r := ih _ _ h hno
                  rw [hs1]
                  exact hs2
              | succ d =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inStmts body.stmts e) = CRes.cCont (d + 1) e1 := ih _ _ h1 (by intro s hh; cases hh)
                  rw [hs1]; exact h
          | cBreak d e1 =>
              cases d with
              | zero =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inStmts body.stmts e) = CRes.cBreak 0 e1 := ih _ _ h1 (by intro s hh; cases hh)
                  rw [hs1]; exact h
              | succ d =>
                  simp only [h1] at h
                  have hs1 : cEvalF (n + 1) (.inStmts body.stmts e) = CRes.cBreak (d + 1) e1 := ih _ _ h1 (by intro s hh; cases hh)
                  rw [hs1]; exact h
          | cRet e1 =>
              simp only [h1] at h
              have hs1 : cEvalF (n + 1) (.inStmts body.stmts e) = CRes.cRet e1 := ih _ _ h1 (by intro s hh; cases hh)
              rw [hs1]; exact h
          | cUnw e1 =>
              simp only [h1] at h
              have hs1 : cEvalF (n + 1) (.inStmts body.stmts e) = CRes.cUnw e1 := ih _ _ h1 (by intro s hh; cases hh)
              rw [hs1]; exact h
          | cCallOk v e1 =>
              simp only [h1] at h
              have hs1 : cEvalF (n + 1) (.inStmts body.stmts e) = CRes.cCallOk v e1 := ih _ _ h1 (by intro s hh; cases hh)
              rw [hs1]; exact h
          | cUb c s1 =>
              simp only [h1] at h
              have hs1 : cEvalF (n + 1) (.inStmts body.stmts e) = CRes.cUb c s1 := ih _ _ h1 (by intro s hh; cases hh)
              rw [hs1]; exact h
          | cTerm c s1 =>
              simp only [h1] at h
              have hs1 : cEvalF (n + 1) (.inStmts body.stmts e) = CRes.cTerm c s1 := ih _ _ h1 (by intro s hh; cases hh)
              rw [hs1]; exact h
          | cOOB s1 =>
              simp only [h1] at h
              exact absurd h.symm (hno s1)
      | inOne st e =>
          rcases st with ⟨sid, kind⟩
          cases kind with
          | ckStorageLive slot => simp only [cEvalStep] at h ⊢; exact h
          | ckStorageDead slot => simp only [cEvalStep] at h ⊢; exact h
          | ckBorrowck => simp only [cEvalStep] at h ⊢; exact h
          | ckBreak d => simp only [cEvalStep] at h ⊢; exact h
          | ckContinue d => simp only [cEvalStep] at h ⊢; exact h
          | ckReturn => simp only [cEvalStep] at h ⊢; exact h
          | ckUnwindResume => simp only [cEvalStep] at h ⊢; exact h
          | ckUnwindTerminate => simp only [cEvalStep] at h ⊢; exact h
          | ckAssign lhs rhs => simp only [cEvalStep] at h ⊢; exact h
          | ckDrop place dropFunId ou => simp only [cEvalStep] at h ⊢; exact h
          | ckLoop body =>
              simp only [cEvalStep] at h ⊢
              exact ih _ _ h hno
          | ckSwitch scr branches fallback blocks =>
              simp only [cEvalStep] at h ⊢
              cases hA : cScrTag e.st e.locs e.frameId scr with
              | none => simp only [hA] at h ⊢; exact h
              | some tag =>
                  simp only [hA] at h ⊢
                  cases hB : cSelectBranch tag branches fallback with
                  | none => simp only [hB] at h ⊢; exact h
                  | some idx =>
                      simp only [hB] at h ⊢
                      cases hC : nthOpt blocks idx with
                      | none => simp only [hC] at h ⊢; exact h
                      | some blk =>
                          simp only [hC] at h ⊢
                          exact ih _ _ h hno
          | ckCall funId args dest ou =>
              simp only [cEvalStep] at h ⊢
              cases hA : cEvalOperands e.st e.locs e.frameId args with
              | none => simp only [hA] at h ⊢; exact h
              | some vals =>
                  simp only [hA] at h ⊢
                  cases hB : cEvalF n (CInput.inModelCall sid funId vals { locs := (cInvalidateOpsMoves e.st e.locs e.frameId args).1, st := (cInvalidateOpsMoves e.st e.locs e.frameId args).2, uw := e.uw, frameId := e.frameId, nextFrame := e.nextFrame }) with
                  | cNext e1 =>
                      simp only [hB] at h
                      have hs := ih _ _ hB (by intro s hh; cases hh)
                      rw [hs]; exact h
                  | cBreak d e1 =>
                      simp only [hB] at h
                      have hs := ih _ _ hB (by intro s hh; cases hh)
                      rw [hs]; exact h
                  | cCont d e1 =>
                      simp only [hB] at h
                      have hs := ih _ _ hB (by intro s hh; cases hh)
                      rw [hs]; exact h
                  | cRet e1 =>
                      simp only [hB] at h
                      have hs := ih _ _ hB (by intro s hh; cases hh)
                      rw [hs]; exact h
                  | cCallOk val eRes =>
                      simp only [hB] at h
                      have hs := ih _ _ hB (by intro s hh; cases hh)
                      rw [hs]; exact h
                  | cUb c s1 =>
                      simp only [hB] at h
                      have hs := ih _ _ hB (by intro s hh; cases hh)
                      rw [hs]; exact h
                  | cTerm c s1 =>
                      simp only [hB] at h
                      have hs := ih _ _ hB (by intro s hh; cases hh)
                      rw [hs]; exact h
                  | cOOB s2 =>
                      simp only [hB] at h
                      exact absurd h.symm (hno s2)
                  | cUnw eP =>
                      simp only [hB] at h
                      have hsX := ih _ _ hB (by intro s hh; cases hh)
                      simp only [hsX]
                      cases hC : cEvalF n (CInput.inStmts ou.stmts { locs := eP.locs, st := eP.st, uw := { code := eP.uw.code, cblocks := if cStmtsListHasDrop ou.stmts = true then eP.uw.cblocks ++ [23] else eP.uw.cblocks, drops := eP.uw.drops }, frameId := e.frameId, nextFrame := eP.nextFrame }) with
                      | cOOB s2 => simp only [hC] at h; exact absurd h.symm (hno s2)
                      | _ =>
                          simp only [hC] at h
                          have hs2 := ih _ _ hC (by intro s hh; cases hh)
                          rw [hs2]
                          exact h
      | inUserBody body vals callerEnv =>
          simp only [cEvalStep] at h ⊢
          by_cases hc : body.argCount = vals.length
          · simp only [hc] at h ⊢
            simp only [ite_true] at h ⊢
            cases hA : cEvalF n (CInput.inStmts body.blk.stmts { locs := cBindSlotsFrom callerEnv.nextFrame 1 vals callerEnv.locs, st := callerEnv.st, uw := initUw, frameId := callerEnv.nextFrame, nextFrame := callerEnv.nextFrame + 1 }) with
            | cOOB s1 => simp only [hA] at h; exact absurd h.symm (hno s1)
            | _ =>
                simp only [hA] at h ⊢
                have hs := ih _ _ hA (by intro s hh; cases hh)
                rw [hs]
                exact h
          · simp only [hc] at h ⊢
            simp only [ite_false] at h ⊢
            exact h
      | inModelCall stmtId funId vals e =>
          simp only [cEvalStep] at h ⊢
          cases hM : cCallModelMap funId with
          | none => simp only [hM] at h ⊢; exact h
          | some model =>
              simp only [hM] at h ⊢
              cases model with
              | cmUserAst did =>
                  cases hF : cUserFunBody did with
                  | none => simp only [hF] at h ⊢; exact h
                  | some b => simp only [hF] at h ⊢; exact ih _ _ h hno
              | cmWithCapacity => exact h
              | cmBranch => exact h
              | cmFromResidual => exact h
              | cmIsNone => exact h
              | cmVecLen => exact h
              | cmIntoIter => exact h
              | cmRangeNext => exact h
              | cmVecIndex => exact h
              | cmVecIndexMut => exact h
              | cmOptionAsRef => exact h
              | cmMapOr =>
                  cases vals with
                  | nil => exact h
                  | cons v0 rest =>
                      cases rest with
                      | nil => exact h
                      | cons v1 rest =>
                          cases rest with
                          | nil => exact h
                          | cons v2 rest =>
                              cases rest with
                              | cons _ _ => exact h
                              | nil =>
                                  cases v0 with
                                  | opt o =>
                                      cases o with
                                      | none => exact h
                                      | some innerV =>
                                          cases hD : cMapOrClosureDefId stmtId with
                                          | none => simp only [hD] at h ⊢; exact h
                                          | some did =>
                                              simp only [hD] at h ⊢
                                              cases hF : cUserFunBody did with
                                              | none => simp only [hF] at h ⊢; exact h
                                              | some cb => simp only [hF] at h ⊢; exact ih _ _ h hno
                                  | _ => exact h
              | cmVecPush => exact h
              | cmDivCeil => exact h
              | cmVecDeref => exact h
              | cmSliceIter => exact h
              | cmIterAll =>
                  dsimp only at h ⊢
                  cases vals with
                  | nil => exact h
                  | cons v0 rest =>
                      cases rest with
                      | nil => cases v0 <;> exact h
                      | cons v1 rest =>
                          cases rest with
                          | cons _ _ => cases v0 <;> exact h
                          | nil =>
                              cases v0 with
                              | ptr r =>
                                  cases hR : readAtRef e.st e.locs r with
                                  | none => simp only [hR] at h ⊢; exact h
                                  | some vv =>
                                      simp only [hR] at h ⊢
                                      cases vv with
                                      | prod l =>
                                          cases l with
                                          | nil => exact h
                                          | cons a l1 =>
                                              cases a with
                                              | u cw =>
                                                  cases l1 with
                                                  | nil => exact h
                                                  | cons b l2 =>
                                                      cases b with
                                                      | u ew =>
                                                          cases l2 with
                                                          | cons _ _ => exact h
                                                          | nil =>
                                                              cases hF : cUserFunBody 191 with
                                                              | none => simp only [hF] at h ⊢; exact h
                                                              | some cb => simp only [hF] at h ⊢; exact ih _ _ h hno
                                                      | _ => exact h
                                              | _ => exact h
                                      | _ => exact h
                              | _ => exact h
      | inIterAll cb iterR envV curAddr endAddr e =>
          simp only [cEvalStep] at h ⊢
          by_cases hc : endAddr ≤ curAddr
          · simp only [hc, ite_true] at h ⊢; exact h
          · simp only [hc, ite_false] at h ⊢
            cases hA : cEvalF n (CInput.inUserBody cb [MVal.ptr { baseAddr := encSlot e.nextFrame 1, path := [], localRoot := true }, MVal.prod [MVal.ptr { baseAddr := curAddr, path := [], localRoot := false }]] { locs := setLocal e.locs (encSlot e.nextFrame 1) envV, st := e.st, uw := e.uw, frameId := e.frameId, nextFrame := e.nextFrame + 1 }) with
            | cOOB s1 => simp only [hA] at h; exact absurd h.symm (hno s1)
            | cCallOk val0 eR0 =>
                simp only [hA] at h
                have hs := ih _ _ hA (by intro s hh; cases hh)
                cases val0 with
                | b bv =>
                    cases bv with
                    | false => simp only [hs] at ⊢; exact h
                    | true =>
                        simp only [hs] at ⊢
                        cases hS : storeAtRef eR0.st eR0.locs iterR (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) with
                        | none => simp only [hS] at h ⊢; exact h
                        | some p => cases p with | mk l2 s2 => simp only [hS] at h ⊢; exact ih _ _ h hno
                | _ => simp only [hs] at ⊢; exact h
            | _ =>
                simp only [hA] at h ⊢
                have hs := ih _ _ hA (by intro s hh; cases hh)
                simp only [hs] at ⊢
                exact h

theorem cEvalF_stable_ge {n m : Nat} {inp : CInput} {r : CRes}
    (h : cEvalF n inp = r) (hno : ∀ s, r ≠ CRes.cOOB s) (hnm : n ≤ m) :
    cEvalF m inp = r := by
  induction m, hnm using Nat.le_induction with
  | base => exact h
  | succ m hnm ih => exact cEvalF_stable_succ m inp r ih hno

theorem evalSpec_stmts_cons_inv {st : CStmt} {rest : List CStmt} {e e1 : CEnv}
    (h : EvalSpec (.inStmts (st :: rest) e) (.cNext e1)) :
    ∃ e', EvalSpec (.inOne st e) (.cNext e') ∧ EvalSpec (.inStmts rest e') (.cNext e1) := by
  obtain ⟨f0, hf0⟩ := h
  obtain ⟨k, hk⟩ : ∃ k, max f0 1 = k + 1 := ⟨max f0 1 - 1, by omega⟩
  have h1 : cEvalF (k + 1) (.inStmts (st :: rest) e) = CRes.cNext e1 := by
    have h' := hf0 (max f0 1) (le_max_left _ _)
    rwa [hk] at h'
  rw [cEvalF_succ_eq] at h1
  simp only [cEvalStep] at h1
  cases hA : cEvalF k (.inOne st e) with
  | cNext e' =>
      simp only [hA] at h1
      refine ⟨e', ?_, ?_⟩
      · refine ⟨k, fun f hf => ?_⟩
        exact cEvalF_stable_ge hA (by intro s hh; cases hh) hf
      · refine ⟨k, fun f hf => ?_⟩
        exact cEvalF_stable_ge h1 (by intro s hh; cases hh) hf
  | _ =>
      simp only [hA] at h1
      cases h1

theorem evalSpec_stmts_append {a : List CStmt} {b : List CStmt} {e : CEnv} {e1 : CEnv} {r : CRes}
    (ha : EvalSpec (.inStmts a e) (.cNext e1)) (hb : EvalSpec (.inStmts b e1) r) :
    EvalSpec (.inStmts (a ++ b) e) r := by
  induction a generalizing e e1 with
  | nil =>
      obtain ⟨f0, hf0⟩ := ha
      obtain ⟨k, hk⟩ : ∃ k, max f0 1 = k + 1 := ⟨max f0 1 - 1, by omega⟩
      have h1 := hf0 (k + 1) (by omega)
      have h2 : cEvalF (k + 1) (.inStmts [] e) = CRes.cNext e := by
        rw [cEvalF_succ_eq]
        rfl
      rw [h2] at h1
      have hee : e = e1 := by injection h1
      subst hee
      simpa using hb
  | cons st rest ih =>
      obtain ⟨e', hstep, hrest⟩ := evalSpec_stmts_cons_inv ha
      exact evalSpec_stmts_cons hstep (ih hrest hb)

end MirAlloc
