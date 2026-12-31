import MirAllocAndLoopStateP11
import MirAllocLoopStateDefsC
import MirAllocAndLoopSteps
import MirAllocAndArbPostP11
import MirAllocAndTopP11
import MirAllocAndBranchOOB43
import MirAllocAndBranchUB
import MirAllocAndBranchOOB46
import MirAllocAndBranchOOB50
import MirAllocInitStateSpecC
import MirAllocChainExtraC2
import MirAllocHeapAcct
import MirAllocAndTopPure
import MirAllocWholeBridge
import MirAllocAndPreHelpers
import MirAllocAndForallTop
import MirAllocChainExtraC
import MirAllocAndInitLemmas
import MirAllocAndArbInitBrP11_Part06

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
theorem and_tag_arb_classify_evalFn_p11 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
    (hx_bO1 : 1048576 + 8 * ones1.length ≤ 4194304)
    (hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032)
    (hx_bO2 : 7340032 + 8 * ones2.length ≤ 10485760)
    (hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296)
    (hx_hl : bitLen < 18446744073709551616)
    (hx_nm : ones1.length ≤ 1152921504606846975)
    (hx_nm2 : ones2.length ≤ 1152921504606846975)
    (hx_ws1lt : ws1.length < 18446744073709551616)
    (hx_ws2lt : ws2.length < 18446744073709551616)
    (hfit : InitFitOk ones1.length (unkCapOf (some ws1)) ones2.length (unkCapOf (some ws2)))
    (halg64 : algTag < 18446744073709551616) (sArb : MState)
    (hI : InitStateSpec sArb bitLen bitLen ones1 (some ws1) ones2 (some ws2)) :
    ∀ f, (140 * ones1.length + 1553) ≤ f → ((evalFn PROG f FID_AND sArb (makeArgs algTag) = ((if ones1.length = 0 then (.ok (MVal.en 0 [MVal.prod []]) ((outcomeState (evalBlocks PROG (10 * (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) REPL_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA 8 ones1.length (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 8 (ones1.length) sArb) REPL_FN.entry initUw)))) else (.ok (MVal.en 0 [MVal.prod []]) ((if ((refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) then ((outcomeState (evalBlocks PROG (10 * (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) REPL_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ones1.length) (mallocBlock sArb (ones1.length * 8) 8).2) REPL_FN.entry initUw))) else ((outcomeState (evalBlocks PROG (10 * (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) REPL_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ones1.length) (mallocBlock sArb (ones1.length * 8) 8).2) REPL_FN.entry initUw))))))))) ∨ ((evalFn PROG f FID_AND sArb (makeArgs algTag) = (.panicked 7043 [23] [11] (oobDropVecState (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ones2.length) (mallocBlock sArb (ones1.length * 8) 8).2) HEAP_LO ones1.length))) ∨ ((evalFn PROG f FID_AND sArb (makeArgs algTag) = (.panicked 7046 [23] [11] (oobDropVecState (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ws1.length) (mallocBlock sArb (ones1.length * 8) 8).2) HEAP_LO ones1.length))) ∨ ((evalFn PROG f FID_AND sArb (makeArgs algTag) = (.panicked 7050 [23] [11] (oobDropVecState (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ws2.length) (mallocBlock sArb (ones1.length * 8) 8).2) HEAP_LO ones1.length))) ∨ (evalFn PROG f FID_AND sArb (makeArgs algTag) = (.ub UB_UNREACH ((mallocBlock sArb (ones1.length * 8) 8).2))))))) := by
  intro f hf
  by_cases hlen0 : ones1.length = 0
  ·
    refine (Or.inl ?_)
    rw [ite_eq_left (show ones1.length = 0 from (by omega))]
    exact (and_arb_ok_empty_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hn0 := (by omega)) f (by omega))
  ·
    by_cases halg3_c : algTag < 3
    ·
      by_cases h2 : ones1.length ≤ ones2.length
      ·
        by_cases hu1 : ones1.length ≤ ws1.length
        ·
          by_cases hu2 : ones1.length ≤ ws2.length
          ·
            refine (Or.inl ?_)
            rw [ite_eq_right (show ¬ ones1.length = 0 from (by omega))]
            exact (and_arb_ok_full_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (halg3 := (by omega)) (hpos1 := (by omega)) (hnb2 := (by omega)) (hnu1 := (by omega)) (hnu2 := (by omega)) f (by omega))
          ·
            exact (Or.inr (Or.inr (Or.inr (Or.inl (and_arb_oob50_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hN1 := (by omega)) (hN2 := (by omega)) (hU1 := (by omega)) (halg_or := (Or.inl halg3_c)) f (by omega))))))
        ·
          by_cases hw12 : ws1.length ≤ ws2.length
          ·
            exact (Or.inr (Or.inr (Or.inl (and_arb_oob46_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hN1 := (by omega)) (hN2 := (by omega)) (hNws2 := (by omega)) (halg_or := (Or.inl halg3_c)) f (by omega)))))
          ·
            exact (Or.inr (Or.inr (Or.inr (Or.inl (and_arb_oob50_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hN1 := (by omega)) (hN2 := (by omega)) (hU1 := (by omega)) (halg_or := (Or.inl halg3_c)) f (by omega))))))
      ·
        by_cases h23 : ones2.length ≤ ws1.length
        ·
          by_cases h2c : ones2.length ≤ ws2.length
          ·
            exact (Or.inr (Or.inl (and_arb_oob43_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hN1 := (by omega)) (hwu1 := (by omega)) (hwu2 := (by omega)) (halg_or := (Or.inl halg3_c)) f (by omega))))
          ·
            exact (Or.inr (Or.inr (Or.inr (Or.inl (and_arb_oob50_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hN1 := (by omega)) (hN2 := (by omega)) (hU1 := (by omega)) (halg_or := (Or.inl halg3_c)) f (by omega))))))
        ·
          by_cases hw12b : ws1.length ≤ ws2.length
          ·
            exact (Or.inr (Or.inr (Or.inl (and_arb_oob46_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hN1 := (by omega)) (hN2 := (by omega)) (hNws2 := (by omega)) (halg_or := (Or.inl halg3_c)) f (by omega)))))
          ·
            exact (Or.inr (Or.inr (Or.inr (Or.inl (and_arb_oob50_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hN1 := (by omega)) (hN2 := (by omega)) (hU1 := (by omega)) (halg_or := (Or.inl halg3_c)) f (by omega))))))
    ·
      by_cases h2 : 0 < ones2.length
      ·
        by_cases hu1 : 0 < ws1.length
        ·
          by_cases hu2 : 0 < ws2.length
          ·
            exact (Or.inr (Or.inr (Or.inr (Or.inr (and_arb_ub55_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (halg_ge := (by omega)) (hpos1 := (by omega)) (hpos2 := (by omega)) (hposu1 := (by omega)) (hposu2 := (by omega)) f (by omega))))))
          ·
            exact (Or.inr (Or.inr (Or.inr (Or.inl (and_arb_oob50_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hN1 := (by omega)) (hN2 := (by omega)) (hU1 := (by omega)) (halg_or := (Or.inr (by omega))) f (by omega))))))
        ·
          exact (Or.inr (Or.inr (Or.inl (and_arb_oob46_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hN1 := (by omega)) (hN2 := (by omega)) (hNws2 := (by omega)) (halg_or := (Or.inr (by omega))) f (by omega)))))
      ·
        exact (Or.inr (Or.inl (and_arb_oob43_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI) (hN1 := (by omega)) (hwu1 := (by omega)) (hwu2 := (by omega)) (halg_or := (Or.inr (by omega))) f (by omega))))

theorem and_tag_arb_classify_parsed_p11 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
    (hx_bO1 : 1048576 + 8 * ones1.length ≤ 4194304)
    (hx_bU1 : 4194304 + 8 * ws1.length ≤ 7340032)
    (hx_bO2 : 7340032 + 8 * ones2.length ≤ 10485760)
    (hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296)
    (hx_hl : bitLen < 18446744073709551616)
    (hx_nm : ones1.length ≤ 1152921504606846975)
    (hx_nm2 : ones2.length ≤ 1152921504606846975)
    (hx_ws1lt : ws1.length < 18446744073709551616)
    (hx_ws2lt : ws2.length < 18446744073709551616)
    (hfit : InitFitOk ones1.length (unkCapOf (some ws1)) ones2.length (unkCapOf (some ws2)))
    (halg64 : algTag < 18446744073709551616) (sArb : MState)
    (hI : InitStateSpec sArb bitLen bitLen ones1 (some ws1) ones2 (some ws2)) :
    ∀ f, (140 * ones1.length + 1553) ≤ f → ((evalParsedFromWhole f FID_AND sArb (makeArgs algTag) = ((if ones1.length = 0 then (.ok (MVal.en 0 [MVal.prod []]) ((outcomeState (evalBlocks PROG (10 * (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) REPL_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA 8 ones1.length (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 8 (ones1.length) sArb) REPL_FN.entry initUw)))) else (.ok (MVal.en 0 [MVal.prod []]) ((if ((refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) then ((outcomeState (evalBlocks PROG (10 * (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) REPL_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ones1.length) (mallocBlock sArb (ones1.length * 8) 8).2) REPL_FN.entry initUw))) else ((outcomeState (evalBlocks PROG (10 * (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) REPL_FN [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA HEAP_LO ones1.length (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)] (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ones1.length) (mallocBlock sArb (ones1.length * 8) 8).2) REPL_FN.entry initUw))))))))) ∨ ((evalParsedFromWhole f FID_AND sArb (makeArgs algTag) = (.panicked 7043 [23] [11] (oobDropVecState (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ones2.length) (mallocBlock sArb (ones1.length * 8) 8).2) HEAP_LO ones1.length))) ∨ ((evalParsedFromWhole f FID_AND sArb (makeArgs algTag) = (.panicked 7046 [23] [11] (oobDropVecState (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ws1.length) (mallocBlock sArb (ones1.length * 8) 8).2) HEAP_LO ones1.length))) ∨ ((evalParsedFromWhole f FID_AND sArb (makeArgs algTag) = (.panicked 7050 [23] [11] (oobDropVecState (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO (ws2.length) (mallocBlock sArb (ones1.length * 8) 8).2) HEAP_LO ones1.length))) ∨ (evalParsedFromWhole f FID_AND sArb (makeArgs algTag) = (.ub UB_UNREACH ((mallocBlock sArb (ones1.length * 8) 8).2)))))))  := by
  intro f hf
  simp only [evalParsedFromWhole_eq]
  exact (and_tag_arb_classify_evalFn_p11 (bitLen := bitLen) (algTag := algTag) (ones1 := ones1) (ones2 := ones2) (ws1 := ws1) (ws2 := ws2) (hx_bO1 := hx_bO1) (hx_bU1 := hx_bU1) (hx_bO2 := hx_bO2) (hx_bU2 := hx_bU2) (hx_hl := hx_hl) (hx_nm := hx_nm) (hx_nm2 := hx_nm2) (hx_ws1lt := hx_ws1lt) (hx_ws2lt := hx_ws2lt) (hfit := hfit) (halg64 := halg64) (sArb := sArb) (hI := hI)) f hf

end MirAlloc
