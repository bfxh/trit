import MirCharonSimAndHbrBranch

set_option maxHeartbeats 100000000
set_option maxRecDepth 200000
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false

set_option linter.deprecated false

namespace MirAlloc

theorem and_p10_evalFn_state_eq (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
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
    (halg64 : algTag < 18446744073709551616) (halg3 : algTag < 3) (hpos1 : 0 < ones1.length)
    (hnb2 : ones1.length ≤ ones2.length) (hnu1 : ones1.length ≤ ws1.length)
    (sArb : MState) (hI : InitStateSpec sArb bitLen bitLen ones1 (some ws1) ones2 none) :
    ∀ f, (139 * ones1.length + 1553) ≤ f →
      evalFn PROG f FID_AND sArb (makeArgs algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []])
          (if ((refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) then
            replZeroFin (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
              (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
              (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length
          else
            replNzFin (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
              (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
              (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length
              (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2) := by
  intro f hf
  have hr := and_arb_ok_full_evalFn_p10 bitLen algTag ones1 ones2 ws1 ws2
    hx_bO1 hx_bU1 hx_bO2 hx_bU2 hx_hl hx_nm hx_nm2 hx_ws1lt hx_ws2lt
    hfit halg64 halg3 hpos1 hnb2 hnu1 sArb hI f hf
  by_cases hz : ((refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true)
  · have hall := all_true_of_refLoopGo_and_p10 bitLen algTag ones1 ones2 ws1 hz
    have hall' : ∀ i : Nat, i < (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length → nthW (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 i = 0#64 := by
      intro i hi
      have hxs := refLoopGo_snd_len_false false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag 0 ones1.length
      exact hall i (by omega)
    have hpre := repl_evalBlocks_and_p10_allzero_state_temp bitLen algTag ones1 ones2 ws1 ws2
      hx_bO1 hx_hl hx_nm hx_ws1lt hpos1 hnu1 sArb hI hall'
    have hev := hpre (10 * (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) (le_refl _)
    rw [hr]
    simp [hz, outcomeState, hev, show REPL_FN.entry = 0 from rfl]
  · have hxs_ne : (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) ≠ true := hz
    obtain ⟨j0, hj0_lt, hval, hpre0⟩ := exists_first_ne_zero_of_all_false
      (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 hxs_ne
    have hpre := repl_evalBlocks_and_p10_nz_state_temp bitLen algTag ones1 ones2 ws1 ws2
      hx_bO1 hx_hl hx_nm hx_ws1lt hpos1 hnu1 sArb hI j0 hj0_lt hval hpre0
    have hle : 10 * j0 + 256 ≤ 10 * (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256 := by omega
    have hev := hpre (10 * (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) hle
    rw [hr]
    simp [hz, outcomeState, hev, show REPL_FN.entry = 0 from rfl]

theorem and_p01_evalFn_state_eq (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
    (hx_bO1 : 1048576 + 8 * ones1.length ≤ 4194304)
    (hx_bU1 : 4194304 + 8 * 0 ≤ 7340032)
    (hx_bO2 : 7340032 + 8 * ones2.length ≤ 10485760)
    (hx_bU2 : 10485760 + 8 * ws2.length ≤ 4294967296)
    (hx_hl : bitLen < 18446744073709551616)
    (hx_nm : ones1.length ≤ 1152921504606846975)
    (hx_nm2 : ones2.length ≤ 1152921504606846975)
    (hx_ws1lt : ws1.length < 18446744073709551616)
    (hx_ws2lt : ws2.length < 18446744073709551616)
    (hfit : InitFitOk ones1.length (unkCapOf none) ones2.length (unkCapOf (some ws2)))
    (halg64 : algTag < 18446744073709551616) (halg3 : algTag < 3) (hpos1 : 0 < ones1.length)
    (hnb2 : ones1.length ≤ ones2.length) (hnu2 : ones1.length ≤ ws2.length)
    (sArb : MState) (hI : InitStateSpec sArb bitLen bitLen ones1 none ones2 (some ws2)) :
    ∀ f, (139 * ones1.length + 1553) ≤ f →
      evalFn PROG f FID_AND sArb (makeArgs algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []])
          (if ((refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) then
            replZeroFin (loopStateAt_and_p01 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
              (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
              none HEAP_LO ones1.length
          else
            replNzFin (loopStateAt_and_p01 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
              (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
              none HEAP_LO ones1.length
              (refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2) := by
  intro f hf
  have hr := and_arb_ok_full_evalFn_p01 bitLen algTag ones1 ones2 ws1 ws2
    hx_bO1 hx_bU1 hx_bO2 hx_bU2 hx_hl hx_nm hx_nm2 hx_ws1lt hx_ws2lt
    hfit halg64 halg3 hpos1 hnb2 hnu2 sArb hI f hf
  by_cases hz : ((refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true)
  · have hall := all_true_of_refLoopGo_and_p01 bitLen algTag ones1 ones2 ws2 hz
    have hall' : ∀ i : Nat, i < (refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length → nthW (refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 i = 0#64 := by
      intro i hi
      have hxs := refLoopGo_snd_len_false false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag 0 ones1.length
      exact hall i (by omega)
    have hpre := repl_evalBlocks_and_p01_allzero_state_temp bitLen algTag ones1 ones2 ws1 ws2
      hx_bO1 hx_hl hx_nm hx_ws1lt hpos1 hnu2 sArb hI hall'
    have hev := hpre (10 * (refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) (le_refl _)
    rw [hr]
    simp [hz, outcomeState, hev, show REPL_FN.entry = 0 from rfl]
  · have hxs_ne : (refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) ≠ true := hz
    obtain ⟨j0, hj0_lt, hval, hpre0⟩ := exists_first_ne_zero_of_all_false
      (refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 hxs_ne
    have hpre := repl_evalBlocks_and_p01_nz_state_temp bitLen algTag ones1 ones2 ws1 ws2
      hx_bO1 hx_hl hx_nm hx_ws1lt hpos1 hnu2 sArb hI j0 hj0_lt hval hpre0
    have hle : 10 * j0 + 256 ≤ 10 * (refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256 := by omega
    have hev := hpre (10 * (refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) hle
    rw [hr]
    simp [hz, outcomeState, hev, show REPL_FN.entry = 0 from rfl]

theorem and_p11_evalFn_state_eq (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W)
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
    (halg64 : algTag < 18446744073709551616) (halg3 : algTag < 3) (hpos1 : 0 < ones1.length)
    (hnb2 : ones1.length ≤ ones2.length) (hnu1 : ones1.length ≤ ws1.length) (hnu2 : ones1.length ≤ ws2.length)
    (sArb : MState) (hI : InitStateSpec sArb bitLen bitLen ones1 (some ws1) ones2 (some ws2)) :
    ∀ f, (140 * ones1.length + 1553) ≤ f →
      evalFn PROG f FID_AND sArb (makeArgs algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []])
          (if ((refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true) then
            replZeroFin (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
              (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
              (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length
          else
            replNzFin (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 HEAP_LO ones1.length (mallocBlock sArb (ones1.length * 8) 8).2)
              (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF ones1.length ones1.length)
              (some (vecValA DU_SELF ws1.length ws1.length)) HEAP_LO ones1.length
              (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2) := by
  intro f hf
  have hr := and_arb_ok_full_evalFn_p11 bitLen algTag ones1 ones2 ws1 ws2
    hx_bO1 hx_bU1 hx_bO2 hx_bU2 hx_hl hx_nm hx_nm2 hx_ws1lt hx_ws2lt
    hfit halg64 halg3 hpos1 hnb2 hnu1 hnu2 sArb hI f hf
  by_cases hz : ((refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) = true)
  · have hall := all_true_of_refLoopGo_and_p11 bitLen algTag ones1 ones2 ws1 ws2 hz
    have hall' : ∀ i : Nat, i < (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length → nthW (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 i = 0#64 := by
      intro i hi
      have hxs := refLoopGo_snd_len_false false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag 0 ones1.length
      exact hall i (by omega)
    have hpre := repl_evalBlocks_and_p11_allzero_state_temp bitLen algTag ones1 ones2 ws1 ws2
      hx_bO1 hx_hl hx_nm hx_ws1lt hpos1 hnu1 sArb hI hall'
    have hev := hpre (10 * (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) (le_refl _)
    rw [hr]
    simp [hz, outcomeState, hev, show REPL_FN.entry = 0 from rfl]
  · have hxs_ne : (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.all (fun w => w == 0#64) ≠ true := hz
    obtain ⟨j0, hj0_lt, hval, hpre0⟩ := exists_first_ne_zero_of_all_false
      (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2 hxs_ne
    have hpre := repl_evalBlocks_and_p11_nz_state_temp bitLen algTag ones1 ones2 ws1 ws2
      hx_bO1 hx_hl hx_nm hx_ws1lt hpos1 hnu1 sArb hI j0 hj0_lt hval hpre0
    have hle : 10 * j0 + 256 ≤ 10 * (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256 := by omega
    have hev := hpre (10 * (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length + 256) hle
    rw [hr]
    simp [hz, outcomeState, hev, show REPL_FN.entry = 0 from rfl]

end MirAlloc
