import MirAllocAndTopPure
import MirAllocAndLoopPure

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem specWordSel_true (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (w : Nat) :
    specWordSel true ones1 u1 ones2 u2 bitLen lastM algTag w =
      specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW u1 w) (unkAtW u2 w) (specMaskOf w bitLen lastM) algTag := by
  rfl

def expOnesOr (c : CaseInput) : List W :=
  (refLoopGo true c.ones1 c.unk1 c.ones2 c.unk2 c.bitLen1 (specLastMask c.bitLen1) c.algTag (bothBinB c.unk1 c.unk2) 0 c.ones1.length).1

def expUnkOr (c : CaseInput) : Option (List W) :=
  let pushed := (refLoopGo true c.ones1 c.unk1 c.ones2 c.unk2 c.bitLen1 (specLastMask c.bitLen1) c.algTag (bothBinB c.unk1 c.unk2) 0 c.ones1.length).2
  if pushed.all (fun w => w == 0#64) then none else some pushed

theorem refAssignSpec_or_eq (isOr : Bool) (hOr : isOr = true) (c : CaseInput) (hbl : c.bitLen1 = c.bitLen2) :
    refAssignSpec isOr c.ones1 c.unk1 c.ones2 c.unk2 c.bitLen1 c.bitLen2 c.algTag =
      .ok (expOnesOr c) (expUnkOr c) := by
  rw [hOr, ← hbl]
  cases h1 : c.unk1 <;> cases h2 : c.unk2 <;>
    simp [refAssignSpec, expOnesOr, expUnkOr, bothBinB, h1, h2, hbl, refLoopGo_snd_true]

theorem runGoodOn_or_of_okFields (c : CaseInput) (hOr : c.isOr = true) (hbl : c.bitLen1 = c.bitLen2)
    (rv : MVal) (sFin : MState)
    (hok : okFieldsProp rv sFin (s0Of c) c (expOnesOr c) (expUnkOr c)) :
    RunGoodOn c (.ok rv sFin) := by
  simpa only [RunGoodOn, refAssignSpec_or_eq c.isOr hOr c hbl] using hok

theorem evalFn_or_entry_eq (f : Nat) (s : MState) (algTag : Nat) :
    evalFn PROG f FID_OR s (makeArgs algTag) =
      evalBlocks PROG f OR_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] s 0 initUw := by
  rfl

end MirAlloc
