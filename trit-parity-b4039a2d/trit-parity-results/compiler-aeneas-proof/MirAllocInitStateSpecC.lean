import MirAllocAndInitLemmas
import MirAllocAndPreHelpers
import MirAllocAndTopPure
import MirAllocHeapAcct

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def uoTriSpec (unkBase : Nat) (u : Option (List W)) : Option (Nat × Nat × Nat) :=
  match u with
  | none => none
  | some ws => some (unkBase, ws.length, ws.length)

def triHdrSpec (bitLen base unkBase : Nat) (ones : List W) (u : Option (List W)) : MVal :=
  triValA bitLen base ones.length ones.length (uoTriSpec unkBase u)

def InitStateSpec (s : MState) (bitLen1 bitLen2 : Nat) (ones1 : List W) (u1 : Option (List W))
    (ones2 : List W) (u2 : Option (List W)) : Prop :=
  (HeapInv s) ∧
  (s.nextPtr = HEAP_LO) ∧
  (lookupL s.mem T_SELF = some (triHdrSpec bitLen1 DO_SELF DU_SELF ones1 u1)) ∧
  (lookupL s.mem T_OTHER = some (triHdrSpec bitLen2 DO_OTHER DU_OTHER ones2 u2)) ∧
  (MemWordsAt s.mem DO_SELF ones1) ∧
  (MemWordsAt s.mem DO_OTHER ones2) ∧
  ((∀ ws, u1 = some ws → MemWordsAt s.mem DU_SELF ws)) ∧
  ((∀ ws, u2 = some ws → MemWordsAt s.mem DU_OTHER ws)) ∧
  ((0 < ones1.length → (DO_SELF, ones1.length * 8) ∈ s.live)) ∧
  ((0 < ones2.length → (DO_OTHER, ones2.length * 8) ∈ s.live)) ∧
  ((∀ ws, u1 = some ws → 0 < ws.length → (DU_SELF, ws.length * 8) ∈ s.live)) ∧
  (s.allocLog = ([] : List (Nat × Nat))) ∧
  (s.freeLog = ([] : List (Nat × Nat))) ∧
  ((∀ q, q ∈ s.live → q.1 < HEAP_LO ∧ (∀ i : Nat, T_SELF ≠ q.1 + 8 * i))) ∧
  (heapAccountingProp s s)

theorem initStateSpec_s0Of (bitLen1 bitLen2 : Nat) (ones1 : List W) (u1 : Option (List W))
    (ones2 : List W) (u2 : Option (List W))
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2)) :
    InitStateSpec (s0Of (CaseInput.mk false bitLen1 ones1 u1 bitLen2 ones2 u2 0 0)) bitLen1 bitLen2 ones1 u1 ones2 u2 := by
  unfold InitStateSpec
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · simpa [s0Of] using (makeInitS_heapInv bitLen1 ones1 u1 bitLen2 ones2 u2 hfit)
  · simp [s0Of, makeInitS]
  · cases u1 with
    | none => simpa [s0Of, triHdrSpec, uoTriSpec, triValA, uoTriOf, vecValA, unkCapOf] using (makeInitS_lookup_self bitLen1 ones1 none bitLen2 ones2 u2)
    | some ws1 => simpa [s0Of, triHdrSpec, uoTriSpec, triValA, uoTriOf, vecValA, unkCapOf] using (makeInitS_lookup_self bitLen1 ones1 (some ws1) bitLen2 ones2 u2)
  · cases u2 with
    | none => simpa [s0Of, triHdrSpec, uoTriSpec, triValA, uoTriOf, vecValA, unkCapOf] using (makeInitS_lookup_other bitLen1 ones1 u1 bitLen2 ones2 none)
    | some ws2 => simpa [s0Of, triHdrSpec, uoTriSpec, triValA, uoTriOf, vecValA, unkCapOf] using (makeInitS_lookup_other bitLen1 ones1 u1 bitLen2 ones2 (some ws2))
  · simpa [s0Of] using (makeInitS_ones1_memWordsAt bitLen1 ones1 u1 bitLen2 ones2 u2)
  · simpa [s0Of] using (makeInitS_ones2_memWordsAt bitLen1 ones1 u1 bitLen2 ones2 u2 hfit)
  · intro ws heq
    simpa [s0Of] using (makeInitS_unk1_memWordsAt bitLen1 ones1 u1 bitLen2 ones2 u2 hfit ws heq)
  · intro ws heq
    simpa [s0Of] using (makeInitS_unk2_memWordsAt bitLen1 ones1 u1 bitLen2 ones2 u2 hfit ws heq)
  · intro hc
    simpa [s0Of] using (makeInitS_ones1_live_mem bitLen1 ones1 u1 bitLen2 ones2 u2 hc)
  · intro hc
    simpa [s0Of] using (makeInitS_ones2_live_mem bitLen1 ones1 u1 bitLen2 ones2 u2 hc)
  · intro ws heq hc
    simpa [s0Of] using (makeInitS_unk1_live_mem bitLen1 ones1 u1 bitLen2 ones2 u2 ws heq hc)
  · simp [s0Of, makeInitS]
  · simp [s0Of, makeInitS]
  · intro q hq
    exact preInit_live_bounds bitLen1 ones1 ones2 u1 u2 q (by simpa [s0Of, makeInitS, sideEntries] using hq)
  · exact makeInitS_heapAccounting bitLen1 ones1 u1 bitLen2 ones2 u2 hfit

end MirAlloc
