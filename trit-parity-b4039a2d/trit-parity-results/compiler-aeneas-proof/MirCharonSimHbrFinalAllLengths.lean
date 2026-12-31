import MirCharonSimHbrFinal
import MirCharonSimOrHbrZeroObsTotal
import MirCharonSimAndHbrZeroObsTotal

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.deprecated false
set_option maxHeartbeats 100000000
set_option maxRecDepth 2000000

namespace MirAlloc

/-- Unified final observational interface for `or_assign`, dispatching on `ones1.length`.
Positive length uses the promoted positive-capacity observational interface; length zero uses the
dedicated zero-capacity observational interface (because cModelWithCapacity_ok_zero uses
vecValA 8 0 0 and leaves the state unchanged at capacity zero). -/
def or_finalAllLengthsObsEvalFn (s : MState) (algTag bitLen : Nat)
    (ones1 ones2 : List W) (u1 u2 : Option (List W)) : Prop :=
  if ones1.length = 0 then
    or_initShapeConclZeroObsEvalFn s algTag bitLen ones1 ones2 u1 u2
  else
    or_initShapeConclObsEvalFn s algTag bitLen ones1 ones2 u1 u2

theorem or_finalAllLengthsObsEvalFn_total
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (u1 u2 : Option (List W))
    (hspec : InitStateSpec s bitLen bitLen ones1 u1 ones2 u2)
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hnu1 : ∀ ws, u1 = some ws → ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, u2 = some ws → ones1.length ≤ ws.length) :
    or_finalAllLengthsObsEvalFn s algTag bitLen ones1 ones2 u1 u2 := by
  by_cases h0 : ones1.length = 0
  · simpa [or_finalAllLengthsObsEvalFn, h0] using
      or_initShapeConclZeroObsEvalFn_total s algTag bitLen ones1 ones2 u1 u2
        hspec hfit halg3 hbl hleO2 h0
  · simpa [or_finalAllLengthsObsEvalFn, h0] using
      or_final_initShapeConclObsEvalFn_total s algTag bitLen ones1 ones2 u1 u2
        hspec hfit halg3 hbl hleO2 hnu1 hnu2 h0

/-- Unified final observational interface for `and_assign`, dispatching on `ones1.length`. -/
def and_finalAllLengthsObsEvalFn (s : MState) (algTag bitLen : Nat)
    (ones1 ones2 : List W) (u1 u2 : Option (List W)) : Prop :=
  if ones1.length = 0 then
    and_initShapeConclZeroObsEvalFn s algTag bitLen ones1 ones2 u1 u2
  else
    initShapeConclObsEvalFn s algTag bitLen ones1 ones2 u1 u2

theorem and_finalAllLengthsObsEvalFn_total
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (u1 u2 : Option (List W))
    (hspec : InitStateSpec s bitLen bitLen ones1 u1 ones2 u2)
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hnu1 : ∀ ws, u1 = some ws → ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, u2 = some ws → ones1.length ≤ ws.length) :
    and_finalAllLengthsObsEvalFn s algTag bitLen ones1 ones2 u1 u2 := by
  by_cases h0 : ones1.length = 0
  · simpa [and_finalAllLengthsObsEvalFn, h0] using
      and_initShapeConclZeroObsEvalFn_total s algTag bitLen ones1 ones2 u1 u2
        hspec hfit halg3 hbl hleO2 h0
  · simpa [and_finalAllLengthsObsEvalFn, h0] using
      and_final_initShapeConclObsEvalFn_total s algTag bitLen ones1 ones2 u1 u2
        hspec hfit halg3 hbl hleO2 hnu1 hnu2 h0

end MirAlloc
