import MirAllocOrSpecBridge
import MirAllocOrForallTop
import MirAllocOrLoopStateP10
import MirAllocLoopStateDefsC
import MirAllocOrLoopSteps
import MirAllocOrArbPostP10
import MirAllocOrTopP10
import MirAllocOrBranchOOB43
import MirAllocOrBranchUB
import MirAllocOrBranchOOB46
import MirAllocInitStateSpecC
import MirAllocChainExtraC2
import MirAllocHeapAcct
import MirAllocAndTopPure
import MirAllocWholeBridge
import MirAllocAndPreHelpers
import MirAllocAndForallTop
import MirAllocChainExtraC
import MirAllocAndInitLemmas
import MirAllocOrArbInitBrP10_Part05

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
theorem or_tag_arb_classify_parsed_p10 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
    (hx_bO1 : 1048576 + 8 * ones1.length ≤ 4194304)
    (hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032)
    (hx_bO2 : 7340032 + 8 * ones2.length ≤ 10485760)
    (hx_bU2 : 10485760 + 8 * 0 ≤ 4294967296)
    (hx_hl : bitLen < 18446744073709551616)
    (hx_nm : ones1.length ≤ 1152921504606846975)
    (hx_nm2 : ones2.length ≤ 1152921504606846975)
    (hx_ws1lt : ws1.length < 18446744073709551616)
    (hx_ws2lt : ws2.length < 18446744073709551616)
    (hfit : InitFitOk ones1.length (unkCapOf (some ws1)) ones2.length (unkCapOf none))
    (halg64 : algTag < 18446744073709551616) (sArb : MState)
    (hI : InitStateSpec sArb bitLen bitLen ones1 (some ws1) ones2 none) :
    ∀ f, (139 * ones1.length + 1553) ≤ f → ((evalParsedFromWhole f FID_OR sArb (makeArgs algTag) = ((if ones1.length = 0 then (.ok (MVal.en 0 [MVal.prod []]) ((outcomeState (evalBlocks PROG (10 * (refLoopGo true ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) REPL_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA 8 ones1.length (refLoopGo true ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ws2 8 (ones1.length) sArb) REPL_FN.entry initUw)))) else (.ok (MVal.en 0 [MVal.prod []]) ((if ((refLoopGo true ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) then ((outcomeState (evalBlocks PROG (10 * (refLoopGo true ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) REPL_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo true ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ones1.length) (mallocBlock sArb (ones1.length * 8) 8).2) REPL_FN.entry initUw))) else ((outcomeState (evalBlocks PROG (10 * (refLoopGo true ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) REPL_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo true ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ones1.length) (mallocBlock sArb (ones1.length * 8) 8).2) REPL_FN.entry initUw))))))))) ∨ ((evalParsedFromWhole f FID_OR sArb (makeArgs algTag) = (.panicked 7043 [23] [11] (oobDropVecState (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ones2.length) (mallocBlock sArb (ones1.length * 8) 8).2) HEAP_LO ones1.length))) ∨ ((evalParsedFromWhole f FID_OR sArb (makeArgs algTag) = (.panicked 7046 [23] [11] (oobDropVecState (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ws1.length) (mallocBlock sArb (ones1.length * 8) 8).2) HEAP_LO ones1.length))) ∨ ((evalParsedFromWhole f FID_OR sArb (makeArgs algTag) = (.panicked 7050 [23] [11] (oobDropVecState (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ws2.length) (mallocBlock sArb (ones1.length * 8) 8).2) HEAP_LO ones1.length))) ∨ (evalParsedFromWhole f FID_OR sArb (makeArgs algTag) = (.ub UB_UNREACH ((mallocBlock sArb (ones1.length * 8) 8).2)))))))  := by
  intro f hf
  simp only [evalParsedFromWhole_eq]
  exact (or_tag_arb_classify_evalFn_p10 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI)) f hf

end MirAlloc
