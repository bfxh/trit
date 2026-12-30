import MirCharonSimHbrObsAlign

set_option linter.unusedVariables false
set_option linter.deprecated false
set_option maxHeartbeats 100000000

namespace MirAlloc

/-- Final promoted observational interface: aliases the observational EvalFnAlign total theorem. -/
theorem or_final_initShapeConclObsEvalFn_total
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (u1 u2 : Option (List W))
    (hspec : InitStateSpec s bitLen bitLen ones1 u1 ones2 u2)
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hnu1 : ∀ ws, u1 = some ws → ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, u2 = some ws → ones1.length ≤ ws.length)
    (huC0 : ones1.length ≠ 0) :
    or_initShapeConclObsEvalFn s algTag bitLen ones1 ones2 u1 u2 :=
  or_initShapeConclObsEvalFn_total s algTag bitLen ones1 ones2 u1 u2
    hspec hfit halg3 hbl hleO2 hnu1 hnu2 huC0

theorem and_final_initShapeConclObsEvalFn_total
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (u1 u2 : Option (List W))
    (hspec : InitStateSpec s bitLen bitLen ones1 u1 ones2 u2)
    (hfit : InitFitOk ones1.length (unkCapOf u1) ones2.length (unkCapOf u2))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hnu1 : ∀ ws, u1 = some ws → ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, u2 = some ws → ones1.length ≤ ws.length)
    (huC0 : ones1.length ≠ 0) :
    initShapeConclObsEvalFn s algTag bitLen ones1 ones2 u1 u2 :=
  and_initShapeConclObsEvalFn_total s algTag bitLen ones1 ones2 u1 u2
    hspec hfit halg3 hbl hleO2 hnu1 hnu2 huC0

end MirAlloc
