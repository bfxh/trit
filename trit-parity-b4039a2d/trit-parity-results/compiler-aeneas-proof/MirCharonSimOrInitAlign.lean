import MirCharonSimOrInitDispatch
import MirAllocCheck

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

/-- cEval-side shape classification in the r34 `CaseInput` vocabulary:
same hypotheses surface as `or_assign_arb_classify_shape_eq_evalFn`
(equal bit lengths, `InitStateSpec`, `InitFitOk`), conclusion stated as
`or_initShapeConcl` (the cEvalBody classification of `or_init_dispatch_total`). -/
theorem or_assign_shape_cEvalBody_total (c : CaseInput) (hOr : c.isOr = true) (hbl : c.bitLen1 = c.bitLen2)
    (s : MState) (hI : InitStateSpec s c.bitLen1 c.bitLen2 c.ones1 c.unk1 c.ones2 c.unk2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (halg3 : c.algTag < 3)
    (hbl64 : c.bitLen1 < 18446744073709551616)
    (hle : c.ones1.length ≤ c.ones2.length)
    (hnu1 : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hnu2 : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (h0 : c.ones1.length ≠ 0) :
    or_initShapeConcl s c.algTag c.bitLen1 c.ones1 c.ones2 c.unk1 c.unk2 := by
  rw [← hbl] at hI
  exact or_init_dispatch_total s c.algTag c.bitLen1 c.ones1 c.ones2 c.unk1 c.unk2 hI hfit halg3 hbl64 hle hnu1 hnu2 h0

end MirAlloc