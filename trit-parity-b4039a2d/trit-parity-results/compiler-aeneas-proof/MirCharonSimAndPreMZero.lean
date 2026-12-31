import MirCharonSimAndPreM

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.deprecated false
set_option maxHeartbeats 100000000

namespace MirAlloc

theorem cModelWithCapacity_ok_zero {cap : Nat} {cw : W} {e : CEnv}
    (hcw : cw.toNat = cap) (hcap0 : cap = 0) :
    cModelWithCapacity [MVal.u cw] e = CRes.cCallOk (vecValA 8 0 0) e := by
  subst hcap0
  simp [cModelWithCapacity, hcw]

theorem andM_inModelCall_withCapacity_zero {sid : Nat} {e : CEnv} {cw : W} {cap : Nat}
    (hcw : cw.toNat = cap) (hcap0 : cap = 0)
    (hszle : cap * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp e.st.nextPtr 8 + cap * 8 < 18446744073709551616) :
    EvalSpec (.inModelCall sid 22 [MVal.u cw] e)
      (.cCallOk (vecValA 8 0 0) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 22 = some CFunModel.cmWithCapacity := rfl
  simp only [cEvalStep, hm]
  exact cModelWithCapacity_ok_zero hcw hcap0

theorem freeVecVal_zero (s : MState) (v : MVal) (base cap : Nat)
    (hpc : vecPtrCap v = some (base, cap)) (hcap : cap = 0) :
    freeVecVal s v = some s := by
  simp [freeVecVal, hpc, hcap]

theorem doDrop_dkVec_zero_cap {s : MState} {locs : List (Nat × MVal)} {p : PPlace} {v : MVal}
    {base : Nat} {locs' : List (Nat × MVal)} {s2 : MState}
    (hrp : readPlace s locs p = some v) (hpc : vecPtrCap v = some (base, 0))
    (hstd : applyStore s locs p MVal.undef = some (locs', s2)) :
    doDrop s locs DropKind.dkVec p = .dOk locs' s2 := by
  have hfv : freeVecVal s v = some s := freeVecVal_zero s v base 0 hpc rfl
  unfold doDrop
  rw [hrp]
  simp only [hpc, hfv, hstd]

theorem applyStore_mapPPlace_nil_undef (s : MState) (locs : List (Nat × MVal)) (f slot : Nat) :
    applyStore s locs (mapPPlace f (CPlace.mk slot [])) MVal.undef =
      some (setLocal locs (encSlot f slot) MVal.undef, s) := by
  simp [mapPPlace, cStepsToPSteps, applyStore_nil_steps, applyStore, goWTarget, wtAddStep,
    storeAtRef, lookupL_set_self]

end MirAlloc
