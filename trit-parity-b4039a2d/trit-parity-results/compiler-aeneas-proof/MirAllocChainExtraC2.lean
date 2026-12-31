import MirAllocChainExtraC
import MirAllocDropHdrSum

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def oobDropVecState (s : MState) (uBase cap : Nat) : MState :=
  if cap = 0 then s else
    { s with
      live := s.live.filter (fun q => !(q.1 == uBase))
      mem := uninitWordsFrom uBase (cap * 8 / 8) ++ s.mem
      freeLog := s.freeLog ++ [(uBase, cap * 8)] }

theorem doDrop_dkVec_opt11_exact (s : MState) (locs : List (Nat × MVal)) (tv : MVal) (uBase cap : Nat)
    (h11 : lookupL locs 11 = some (MVal.opt (some tv)))
    (hpc : vecPtrCap tv = some (uBase, cap))
    (hlive : 0 < cap → (uBase, cap * 8) ∈ s.live) :
    ∃ (ld : List (Nat × MVal)), doDrop s locs DropKind.dkVec (PPlace.mk 11 [PStep.variant 1, PStep.field 0]) = .dOk ld (oobDropVecState s uBase cap) := by
  have hfs1 : freeVecVal s tv = some (oobDropVecState s uBase cap) := by
    by_cases hcap : cap = 0
    · simp [freeVecVal, hpc, hcap, oobDropVecState]
    · have hmem : (uBase, cap * 8) ∈ s.live := hlive (by omega)
      have hpil := pairInLive_of_mem s.live uBase (cap * 8) hmem
      simp [freeVecVal, hpc, freeBlock, hcap, hpil, oobDropVecState, Nat.mul_eq_zero]
  simp [doDrop, readPlace, goPlace, getField, projVariant, nthOpt, h11, hpc, hfs1, applyStore, goWTarget, wtAddStep, updateMValPath, setNth, setLocal, lookupL]
