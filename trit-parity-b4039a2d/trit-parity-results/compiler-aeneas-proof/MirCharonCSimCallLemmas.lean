import MirCharonCSimModels
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000
namespace MirAlloc
theorem evalSpec_inModelCall_pure {sid funId : Nat} {vals : List MVal} {e : CEnv} {r : CRes}
    (h : ∀ self : CInput → CRes, cEvalStep self (.inModelCall sid funId vals e) = r) :
    EvalSpec (.inModelCall sid funId vals e) r :=
  evalSpec_of_step_all _ _ h
theorem evalSpec_inModelCall_user {sid funId did : Nat} {b : CBody} {vals : List MVal} {e : CEnv} {r : CRes}
    (hmap : cCallModelMap funId = some (CFunModel.cmUserAst did))
    (hbody : cUserFunBody did = some b)
    (hsub : EvalSpec (.inUserBody b vals e) r) :
    EvalSpec (.inModelCall sid funId vals e) r := by
  obtain ⟨fs, hfs⟩ := hsub
  refine ⟨fs + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfn : fs ≤ n := by omega
  rw [cEvalF_succ_eq]
  by_cases h1 : did = 1000001
  · subst h1; simp [cUserFunBody] at hbody
  · by_cases h2 : did = 1000002
    · subst h2; simp [cUserFunBody] at hbody
    · simp only [cEvalStep, hmap, h1, h2, ite_false, hbody]; exact hfs n hfn
theorem evalSpec_inUserBody_ret {b : CBody} {vals : List MVal} {callerEnv e1 : CEnv} {rv : MVal}
    (hac : b.argCount = vals.length)
    (hblk : EvalSpec (.inStmts b.blk.stmts
        (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 vals callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cRet e1))
    (hret : lookupL e1.locs (encSlot callerEnv.nextFrame 0) = some rv) :
    EvalSpec (.inUserBody b vals callerEnv)
      (.cCallOk rv { callerEnv with locs := e1.locs, st := e1.st, nextFrame := e1.nextFrame }) := by
  obtain ⟨fb, hfb⟩ := hblk
  refine ⟨fb + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfn : fb ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep]
  simp [hac, hfb n hfn, hret]

theorem evalSpec_inUserBody_next {b : CBody} {vals : List MVal} {callerEnv e1 : CEnv} {rv : MVal}
    (hac : b.argCount = vals.length)
    (hblk : EvalSpec (.inStmts b.blk.stmts
        (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 vals callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cNext e1))
    (hret : lookupL e1.locs (encSlot callerEnv.nextFrame 0) = some rv) :
    EvalSpec (.inUserBody b vals callerEnv)
      (.cCallOk rv { callerEnv with locs := e1.locs, st := e1.st, nextFrame := e1.nextFrame }) := by
  obtain ⟨fb, hfb⟩ := hblk
  refine ⟨fb + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfn : fb ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep]
  simp [hac, hfb n hfn, hret]

theorem evalSpec_inUserBody_unw {b : CBody} {vals : List MVal} {callerEnv e1 : CEnv}
    (hac : b.argCount = vals.length)
    (hblk : EvalSpec (.inStmts b.blk.stmts
        (CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 vals callerEnv.locs) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1))) (.cUnw e1)) :
    EvalSpec (.inUserBody b vals callerEnv)
      (.cUnw { callerEnv with locs := e1.locs, st := e1.st, uw := e1.uw, nextFrame := e1.nextFrame }) := by
  obtain ⟨fb, hfb⟩ := hblk
  refine ⟨fb + 1, ?_⟩
  intro F hF
  obtain ⟨n, rfl⟩ : ∃ n, F = n + 1 := ⟨F - 1, by omega⟩
  have hfn : fb ≤ n := by omega
  rw [cEvalF_succ_eq]
  simp only [cEvalStep]
  simp [hac, hfb n hfn]

end MirAlloc
