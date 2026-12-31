import MirCharonCSimCallLemmas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem evalSpec_assign_ub_rv {sid : Nat} {lhs : CPlace} {rhs : CRValue} {e : CEnv}
    (hrv : cEvalRVal e.st e.locs e.frameId rhs = none) :
    EvalSpec (.inOne (CStmt.mk sid (.ckAssign lhs rhs)) e) (.cUb UB_BADVAL e.st) := by
  apply evalSpec_of_step_all
  intro self
  simp [cEvalStep, hrv]

theorem evalSpec_call_ub {sid funId : Nat} {args : List COperand} {dest : CPlace} {ou : CBlock}
    {e : CEnv} {vals : List MVal} {lA : List (Nat × MVal)} {sA : MState} {c : Nat} {s1 : MState}
    (hargs : cEvalOperands e.st e.locs e.frameId args = some vals)
    (hinv : cInvalidateOpsMoves e.st e.locs e.frameId args = (lA, sA))
    (hmc : EvalSpec (.inModelCall sid funId vals { e with locs := lA, st := sA }) (.cUb c s1)) :
    EvalSpec (.inOne (CStmt.mk sid (.ckCall funId args dest ou)) e) (.cUb c s1) := by
  obtain ⟨fm, hfm⟩ := hmc
  refine ⟨fm + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfn : fm ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep]
  simp [hargs, hinv, hfm n hfn]

theorem evalSpec_inUserBody_ub {b : CBody} {vals : List MVal} {callerEnv e1 : CEnv} {c : Nat} {s1 : MState}
    (hac : b.argCount = vals.length)
    (hblk : EvalSpec (.inStmts b.blk.stmts
        (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 vals callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cUb c s1)) :
    EvalSpec (.inUserBody b vals callerEnv) (.cUb c s1) := by
  obtain ⟨fb, hfb⟩ := hblk
  refine ⟨fb + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfn : fb ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep]
  simp [hac, hfb n hfn]

theorem evalSpec_drop_do {sid dropFunId : Nat} {place : CPlace} {ou : CBlock} {e : CEnv} {dk : DropKind} {v : MVal} {l2 : List (Nat × MVal)} {s2 : MState}
    (hdk : cDropKindOf dropFunId = some dk)
    (hrp : readPlace e.st e.locs (mapPPlace e.frameId place) = some v)
    (hdo : cShouldDrop dk v = true)
    (hdd : doDrop e.st e.locs dk (mapPPlace e.frameId place) = .dOk l2 s2) :
    EvalSpec (.inOne (CStmt.mk sid (.ckDrop place dropFunId ou)) e)
      (.cNext { e with locs := l2, st := s2, uw := { e.uw with drops := e.uw.drops ++ [mapDropSlot place.slot] } }) := by
  apply evalSpec_of_step_all
  intro self
  simp [cEvalStep, hdk, hrp, hdo, hdd]

theorem evalSpec_inModelCall_mapOr_some {sid did : Nat} {cb : CBody} {innerV defV envV : MVal} {e : CEnv} {r : CRes}
    (hmap : cMapOrClosureDefId sid = some did)
    (hbody : cUserFunBody did = some cb)
    (hsub : EvalSpec (.inUserBody cb [envV, MVal.prod [innerV]] e) r) :
    EvalSpec (.inModelCall sid 35 [MVal.opt (some innerV), defV, envV] e) r := by
  have hm : cCallModelMap 35 = some CFunModel.cmMapOr := rfl
  obtain ⟨fs, hfs⟩ := hsub
  refine ⟨fs + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfn : fs ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep, hm, hmap, hbody, cModelMapOrRun]
  exact hfs n hfn

theorem evalSpec_inModelCall_mapOr_none {sid : Nat} {defV envV : MVal} {e : CEnv} :
    EvalSpec (.inModelCall sid 35 [MVal.opt none, defV, envV] e) (.cCallOk defV e) := by
  apply evalSpec_of_step_all
  intro self
  have hm : cCallModelMap 35 = some CFunModel.cmMapOr := rfl
  simp only [cEvalStep, hm, cModelMapOrRun]

theorem evalSpec_inModelCall_iterAll {sid : Nat} {r : PRef} {envV : MVal} {cw ew : W} {e : CEnv} {res : CRes}
    (hr : readAtRef e.st e.locs r = some (MVal.prod [MVal.u cw, MVal.u ew]))
    (hsub : EvalSpec (.inIterAll charonAst_did191 r envV cw.toNat ew.toNat e) res) :
    EvalSpec (.inModelCall sid 151 [MVal.ptr r, envV] e) res := by
  have hm : cCallModelMap 151 = some CFunModel.cmIterAll := rfl
  have h191 : cUserFunBody 191 = some charonAst_did191 := rfl
  obtain ⟨fs, hfs⟩ := hsub
  refine ⟨fs + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfn : fs ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep, hm, hr, h191, cModelIterAllRun]
  exact hfs n hfn

theorem evalSpec_iterAll_done {cb : CBody} {iterR : PRef} {envV : MVal} {curAddr endAddr : Nat} {e : CEnv}
    (hge : endAddr ≤ curAddr) :
    EvalSpec (.inIterAll cb iterR envV curAddr endAddr e) (.cCallOk (MVal.b true) e) := by
  apply evalSpec_of_step_all
  intro self
  simp [cEvalStep, hge]

theorem evalSpec_iterAll_step_true {cb : CBody} {iterR : PRef} {envV : MVal} {curAddr endAddr : Nat} {e : CEnv} {eR : CEnv} {l2 : List (Nat × MVal)} {s2 : MState} {res : CRes}
    (hlt : ¬ endAddr ≤ curAddr)
    (huser : EvalSpec (.inUserBody cb
        [MVal.ptr (PRef.mk (encSlot e.nextFrame 1) [] true), MVal.prod [MVal.ptr (PRef.mk curAddr [] false)]]
        (CEnv.mk (setLocal e.locs (encSlot e.nextFrame 1) envV) e.st e.uw e.frameId (e.nextFrame + 1)))
        (.cCallOk (MVal.b true) eR))
    (hstore : storeAtRef eR.st eR.locs iterR
        (MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]) = some (l2, s2))
    (hrest : EvalSpec (.inIterAll cb iterR envV (curAddr + 8) endAddr { eR with locs := l2, st := s2 }) res) :
    EvalSpec (.inIterAll cb iterR envV curAddr endAddr e) res := by
  obtain ⟨fu, hfu⟩ := huser
  obtain ⟨fr, hfr⟩ := hrest
  refine ⟨max fu fr + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfnu : fu ≤ n := by omega
  have hfnr : fr ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep]
  simp only [hlt, ↓reduceIte]
  simp only [hfu n hfnu, hstore, hfr n hfnr]

theorem evalSpec_iterAll_step_false {cb : CBody} {iterR : PRef} {envV : MVal} {curAddr endAddr : Nat} {e : CEnv} {eR : CEnv}
    (hlt : ¬ endAddr ≤ curAddr)
    (huser : EvalSpec (.inUserBody cb
        [MVal.ptr (PRef.mk (encSlot e.nextFrame 1) [] true), MVal.prod [MVal.ptr (PRef.mk curAddr [] false)]]
        (CEnv.mk (setLocal e.locs (encSlot e.nextFrame 1) envV) e.st e.uw e.frameId (e.nextFrame + 1)))
        (.cCallOk (MVal.b false) eR)) :
    EvalSpec (.inIterAll cb iterR envV curAddr endAddr e) (.cCallOk (MVal.b false) eR) := by
  obtain ⟨fu, hfu⟩ := huser
  refine ⟨fu + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfnu : fu ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep]
  simp only [hlt, ↓reduceIte]
  simp only [hfu n hfnu]

theorem lookupL_append_of_none (l1 l2 : List (Nat × MVal)) (k : Nat) (h : lookupL l1 k = none) :
    lookupL (l1 ++ l2) k = lookupL l2 k := by
  induction l1 with
  | nil => rfl
  | cons hd tl ih =>
      obtain ⟨j, v⟩ := hd
      simp only [List.cons_append, lookupL] at h ⊢
      by_cases hj : j = k
      · simp only [hj, ↓reduceIte] at h
        simp at h
      · have hj' : ¬ j = k := hj
        simp only [hj', ↓reduceIte] at h ⊢
        exact ih h

theorem lookupL_uninitWordsFrom_above (cur n k : Nat) (h : cur + 8 * n ≤ k) :
    lookupL (uninitWordsFrom cur n) k = none := by
  induction n generalizing cur with
  | zero => simp [uninitWordsFrom, lookupL]
  | succ m ih =>
      have h0 : cur ≠ k := by omega
      have hm : cur + 8 + 8 * m ≤ k := by omega
      simp only [uninitWordsFrom, lookupL, h0, ↓reduceIte]
      exact ih (cur + 8) hm

theorem lookupL_uninitWordsFrom_append_above (cur n k : Nat) (mem : List (Nat × MVal)) (h : cur + 8 * n ≤ k) :
    lookupL (uninitWordsFrom cur n ++ mem) k = lookupL mem k := by
  exact lookupL_append_of_none _ _ _ (lookupL_uninitWordsFrom_above cur n k h)

theorem lookupL_uninitWordsFrom_below (cur n k : Nat) (h : k < cur) :
    lookupL (uninitWordsFrom cur n) k = none := by
  induction n generalizing cur with
  | zero => simp [uninitWordsFrom, lookupL]
  | succ m ih =>
      have h0 : cur ≠ k := by omega
      have hm : k < cur + 8 := by omega
      simp only [uninitWordsFrom, lookupL, h0, ↓reduceIte]
      exact ih (cur + 8) hm

theorem lookupL_uninitWordsFrom_append_below (cur n k : Nat) (mem : List (Nat × MVal)) (h : k < cur) :
    lookupL (uninitWordsFrom cur n ++ mem) k = lookupL mem k := by
  exact lookupL_append_of_none _ _ _ (lookupL_uninitWordsFrom_below cur n k h)

end MirAlloc
