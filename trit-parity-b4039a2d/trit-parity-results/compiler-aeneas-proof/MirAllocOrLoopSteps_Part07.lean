import MirAllocAndLoopShared
import MirAllocOrSpecBridge
import MirAllocOrLoopSteps_Part06

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000
set_option maxErrors 50

namespace MirAlloc
theorem or_ls_p01_55_alg0 (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h26 : lookupL locs 26 = some ((MVal.u (specMaskOf w bitLen (specLastMask bitLen)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (h143 : lookupL locs 143 = some ((MVal.u ((BitVec.ofNat 64 ((bitLen + 63) / 64))))))
    (h146 : lookupL locs 146 = some ((MVal.u ((BitVec.ofNat 64 (bitLen / 64))))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (halg0 : algTag = 0) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specMaskOf w bitLen (specLastMask bitLen)))) ∧
      lookupL l1 27 = some ((MVal.u (BitVec.ofNat 64 algTag))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 143 = some ((MVal.u (BitVec.ofNat 64 ((bitLen + 63) / 64)))) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      l1 = (setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.disc (PPlace.mk 3 [])) = some (MVal.u ((BitVec.ofNat 64 algTag))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, halg0]
  have hs0 : applyStore s locs (PPlace.mk 27 []) (MVal.u ((BitVec.ofNat 64 algTag))) = some ((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, halg0]
  have hEval : evalStmts [(St.assignP (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])))] locs s uw = .sOk ((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])))] locs s uw = evalStmts [] (setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))) s uw :=
      evalStmts_cons_assign (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])) ([]) locs s uw (MVal.u ((BitVec.ofNat 64 algTag))) (setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))) s he0 hs0
      _ = .sOk ((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag))))) (s) uw := by rfl
  refine ⟨((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag))))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, halg0, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_55_alg1 (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h26 : lookupL locs 26 = some ((MVal.u (specMaskOf w bitLen (specLastMask bitLen)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (h143 : lookupL locs 143 = some ((MVal.u ((BitVec.ofNat 64 ((bitLen + 63) / 64))))))
    (h146 : lookupL locs 146 = some ((MVal.u ((BitVec.ofNat 64 (bitLen / 64))))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (halg1 : algTag = 1) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specMaskOf w bitLen (specLastMask bitLen)))) ∧
      lookupL l1 27 = some ((MVal.u (BitVec.ofNat 64 algTag))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 143 = some ((MVal.u (BitVec.ofNat 64 ((bitLen + 63) / 64)))) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      l1 = (setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.disc (PPlace.mk 3 [])) = some (MVal.u ((BitVec.ofNat 64 algTag))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, halg1]
  have hs0 : applyStore s locs (PPlace.mk 27 []) (MVal.u ((BitVec.ofNat 64 algTag))) = some ((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, halg1]
  have hEval : evalStmts [(St.assignP (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])))] locs s uw = .sOk ((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])))] locs s uw = evalStmts [] (setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))) s uw :=
      evalStmts_cons_assign (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])) ([]) locs s uw (MVal.u ((BitVec.ofNat 64 algTag))) (setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))) s he0 hs0
      _ = .sOk ((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag))))) (s) uw := by rfl
  refine ⟨((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag))))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, halg1, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_55_alg2 (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h26 : lookupL locs 26 = some ((MVal.u (specMaskOf w bitLen (specLastMask bitLen)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (h143 : lookupL locs 143 = some ((MVal.u ((BitVec.ofNat 64 ((bitLen + 63) / 64))))))
    (h146 : lookupL locs 146 = some ((MVal.u ((BitVec.ofNat 64 (bitLen / 64))))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (halg2 : algTag = 2) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specMaskOf w bitLen (specLastMask bitLen)))) ∧
      lookupL l1 27 = some ((MVal.u (BitVec.ofNat 64 algTag))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 143 = some ((MVal.u (BitVec.ofNat 64 ((bitLen + 63) / 64)))) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      l1 = (setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.disc (PPlace.mk 3 [])) = some (MVal.u ((BitVec.ofNat 64 algTag))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, halg2]
  have hs0 : applyStore s locs (PPlace.mk 27 []) (MVal.u ((BitVec.ofNat 64 algTag))) = some ((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, halg2]
  have hEval : evalStmts [(St.assignP (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])))] locs s uw = .sOk ((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])))] locs s uw = evalStmts [] (setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))) s uw :=
      evalStmts_cons_assign (PPlace.mk 27 []) (RV.disc (PPlace.mk 3 [])) ([]) locs s uw (MVal.u ((BitVec.ofNat 64 algTag))) (setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag)))) s he0 hs0
      _ = .sOk ((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag))))) (s) uw := by rfl
  refine ⟨((setLocal locs 27 (MVal.u ((BitVec.ofNat 64 algTag))))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, halg2, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_53 (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h26 : lookupL locs 26 = some ((MVal.u (specLastMask bitLen))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (h143 : lookupL locs 143 = some ((MVal.u ((BitVec.ofNat 64 ((bitLen + 63) / 64))))))
    (h146 : lookupL locs 146 = some ((MVal.u ((BitVec.ofNat 64 (bitLen / 64))))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (hlast : w + 1 = (bitLen + 63) / 64) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specMaskOf w bitLen (specLastMask bitLen)))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 143 = some ((MVal.u (BitVec.ofNat 64 ((bitLen + 63) / 64)))) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hlast, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_54 (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (h143 : lookupL locs 143 = some ((MVal.u ((BitVec.ofNat 64 ((bitLen + 63) / 64))))))
    (h146 : lookupL locs 146 = some ((MVal.u ((BitVec.ofNat 64 (bitLen / 64))))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (hnlast : ¬ (w + 1 = (bitLen + 63) / 64)) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 26 []) RV.constMax)] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specMaskOf w bitLen (specLastMask bitLen)))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 143 = some ((MVal.u (BitVec.ofNat 64 ((bitLen + 63) / 64)))) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      l1 = (setLocal locs 26 (MVal.u ((BitVec.ofNat 64 18446744073709551615)))) ∧
      s1 = s) := by
  have he0 : evalR s locs RV.constMax = some (MVal.u ((BitVec.ofNat 64 18446744073709551615))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hnlast]
  have hs0 : applyStore s locs (PPlace.mk 26 []) (MVal.u ((BitVec.ofNat 64 18446744073709551615))) = some ((setLocal locs 26 (MVal.u ((BitVec.ofNat 64 18446744073709551615)))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hnlast]
  have hEval : evalStmts [(St.assignP (PPlace.mk 26 []) RV.constMax)] locs s uw = .sOk ((setLocal locs 26 (MVal.u ((BitVec.ofNat 64 18446744073709551615))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 26 []) RV.constMax)] locs s uw = evalStmts [] (setLocal locs 26 (MVal.u ((BitVec.ofNat 64 18446744073709551615)))) s uw :=
      evalStmts_cons_assign (PPlace.mk 26 []) RV.constMax ([]) locs s uw (MVal.u ((BitVec.ofNat 64 18446744073709551615))) (setLocal locs 26 (MVal.u ((BitVec.ofNat 64 18446744073709551615)))) s he0 hs0
      _ = .sOk ((setLocal locs 26 (MVal.u ((BitVec.ofNat 64 18446744073709551615))))) (s) uw := by rfl
  refine ⟨((setLocal locs 26 (MVal.u ((BitVec.ofNat 64 18446744073709551615))))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hnlast, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_58_last (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h26 : lookupL locs 26 = some ((MVal.u (specLastMask bitLen))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (h143 : lookupL locs 143 = some ((MVal.u ((BitVec.ofNat 64 ((bitLen + 63) / 64))))))
    (h146 : lookupL locs 146 = some ((MVal.u ((BitVec.ofNat 64 (bitLen / 64))))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (hlast : w + 1 = (bitLen + 63) / 64) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 145 []) (RV.bin BOp.add (RV.readP (PPlace.mk 16 [])) (RV.constN 1))), (St.assignP (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 143 = some ((MVal.u (BitVec.ofNat 64 ((bitLen + 63) / 64)))) ∧
      lookupL l1 144 = some ((MVal.b true)) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      l1 = (setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat)))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.bin BOp.add (RV.readP (PPlace.mk 16 [])) (RV.constN 1)) = some (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1)))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hlast]
  have hs0 : applyStore s locs (PPlace.mk 145 []) (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1)))) = some ((setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hlast]
  have he1 : evalR s (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))) = some (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hlast]
  have hs1 : applyStore s (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) (PPlace.mk 144 []) (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))) = some ((setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat)))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hlast]
  have hEval : evalStmts [(St.assignP (PPlace.mk 145 []) (RV.bin BOp.add (RV.readP (PPlace.mk 16 [])) (RV.constN 1))), (St.assignP (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))))] locs s uw = .sOk ((setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 145 []) (RV.bin BOp.add (RV.readP (PPlace.mk 16 [])) (RV.constN 1))), (St.assignP (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))))] locs s uw = evalStmts [(St.assignP (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))))] (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) s uw :=
      evalStmts_cons_assign (PPlace.mk 145 []) (RV.bin BOp.add (RV.readP (PPlace.mk 16 [])) (RV.constN 1)) ([(St.assignP (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))))]) locs s uw (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1)))) (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) s he0 hs0
      _ = evalStmts [] (setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat)))) s uw :=
        evalStmts_cons_assign (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))) ([]) (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) s uw (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))) (setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat)))) s he1 hs1
      _ = .sOk ((setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))))) (s) uw := by rfl
  refine ⟨((setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hlast, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_58_notlast (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h26 : lookupL locs 26 = some ((MVal.u (specLastMask bitLen))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (h143 : lookupL locs 143 = some ((MVal.u ((BitVec.ofNat 64 ((bitLen + 63) / 64))))))
    (h146 : lookupL locs 146 = some ((MVal.u ((BitVec.ofNat 64 (bitLen / 64))))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (hnlast : ¬ (w + 1 = (bitLen + 63) / 64)) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 145 []) (RV.bin BOp.add (RV.readP (PPlace.mk 16 [])) (RV.constN 1))), (St.assignP (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 143 = some ((MVal.u (BitVec.ofNat 64 ((bitLen + 63) / 64)))) ∧
      lookupL l1 144 = some ((MVal.b false)) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      l1 = (setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat)))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.bin BOp.add (RV.readP (PPlace.mk 16 [])) (RV.constN 1)) = some (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1)))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hnlast]
  have hs0 : applyStore s locs (PPlace.mk 145 []) (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1)))) = some ((setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hnlast]
  have he1 : evalR s (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))) = some (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hnlast]
  have hs1 : applyStore s (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) (PPlace.mk 144 []) (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))) = some ((setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat)))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hnlast]
  have hEval : evalStmts [(St.assignP (PPlace.mk 145 []) (RV.bin BOp.add (RV.readP (PPlace.mk 16 [])) (RV.constN 1))), (St.assignP (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))))] locs s uw = .sOk ((setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 145 []) (RV.bin BOp.add (RV.readP (PPlace.mk 16 [])) (RV.constN 1))), (St.assignP (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))))] locs s uw = evalStmts [(St.assignP (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))))] (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) s uw :=
      evalStmts_cons_assign (PPlace.mk 145 []) (RV.bin BOp.add (RV.readP (PPlace.mk 16 [])) (RV.constN 1)) ([(St.assignP (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))))]) locs s uw (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1)))) (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) s he0 hs0
      _ = evalStmts [] (setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat)))) s uw :=
        evalStmts_cons_assign (PPlace.mk 144 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 143 [])) (RV.readP (PPlace.mk 145 []))) ([]) (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) s uw (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))) (setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat)))) s he1 hs1
      _ = .sOk ((setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))))) (s) uw := by rfl
  refine ⟨((setLocal (setLocal locs 145 (MVal.u (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))))) 144 (MVal.b ((((BitVec.ofNat 64 ((bitLen + 63) / 64))).toNat == (((BitVec.ofNat 64 w) + (BitVec.ofNat 64 1))).toNat))))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h143, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hnlast, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_57 (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h26 : lookupL locs 26 = some ((MVal.u (specLastMask bitLen))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (h146 : lookupL locs 146 = some ((MVal.u ((BitVec.ofNat 64 (bitLen / 64))))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (hrem0 : bitLen % 64 = 0) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 143 []) (RV.readP (PPlace.mk 146 [])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 143 = some ((MVal.u (BitVec.ofNat 64 ((bitLen + 63) / 64)))) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      l1 = (setLocal locs 143 (MVal.u ((BitVec.ofNat 64 (bitLen / 64))))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.readP (PPlace.mk 146 [])) = some (MVal.u ((BitVec.ofNat 64 (bitLen / 64)))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have hs0 : applyStore s locs (PPlace.mk 143 []) (MVal.u ((BitVec.ofNat 64 (bitLen / 64)))) = some ((setLocal locs 143 (MVal.u ((BitVec.ofNat 64 (bitLen / 64))))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have hEval : evalStmts [(St.assignP (PPlace.mk 143 []) (RV.readP (PPlace.mk 146 [])))] locs s uw = .sOk ((setLocal locs 143 (MVal.u ((BitVec.ofNat 64 (bitLen / 64)))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 143 []) (RV.readP (PPlace.mk 146 [])))] locs s uw = evalStmts [] (setLocal locs 143 (MVal.u ((BitVec.ofNat 64 (bitLen / 64))))) s uw :=
      evalStmts_cons_assign (PPlace.mk 143 []) (RV.readP (PPlace.mk 146 [])) ([]) locs s uw (MVal.u ((BitVec.ofNat 64 (bitLen / 64)))) (setLocal locs 143 (MVal.u ((BitVec.ofNat 64 (bitLen / 64))))) s he0 hs0
      _ = .sOk ((setLocal locs 143 (MVal.u ((BitVec.ofNat 64 (bitLen / 64)))))) (s) uw := by rfl
  refine ⟨((setLocal locs 143 (MVal.u ((BitVec.ofNat 64 (bitLen / 64)))))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_56 (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h26 : lookupL locs 26 = some ((MVal.u (specLastMask bitLen))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (h146 : lookupL locs 146 = some ((MVal.u ((BitVec.ofNat 64 (bitLen / 64))))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (hrem : ¬ (bitLen % 64 = 0)) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 143 []) (RV.bin BOp.add (RV.readP (PPlace.mk 146 [])) (RV.constN 1)))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 143 = some ((MVal.u (BitVec.ofNat 64 ((bitLen + 63) / 64)))) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      l1 = (setLocal locs 143 (MVal.u (((BitVec.ofNat 64 (bitLen / 64)) + (BitVec.ofNat 64 1))))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.bin BOp.add (RV.readP (PPlace.mk 146 [])) (RV.constN 1)) = some (MVal.u (((BitVec.ofNat 64 (bitLen / 64)) + (BitVec.ofNat 64 1)))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have hs0 : applyStore s locs (PPlace.mk 143 []) (MVal.u (((BitVec.ofNat 64 (bitLen / 64)) + (BitVec.ofNat 64 1)))) = some ((setLocal locs 143 (MVal.u (((BitVec.ofNat 64 (bitLen / 64)) + (BitVec.ofNat 64 1))))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have hEval : evalStmts [(St.assignP (PPlace.mk 143 []) (RV.bin BOp.add (RV.readP (PPlace.mk 146 [])) (RV.constN 1)))] locs s uw = .sOk ((setLocal locs 143 (MVal.u (((BitVec.ofNat 64 (bitLen / 64)) + (BitVec.ofNat 64 1)))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 143 []) (RV.bin BOp.add (RV.readP (PPlace.mk 146 [])) (RV.constN 1)))] locs s uw = evalStmts [] (setLocal locs 143 (MVal.u (((BitVec.ofNat 64 (bitLen / 64)) + (BitVec.ofNat 64 1))))) s uw :=
      evalStmts_cons_assign (PPlace.mk 143 []) (RV.bin BOp.add (RV.readP (PPlace.mk 146 [])) (RV.constN 1)) ([]) locs s uw (MVal.u (((BitVec.ofNat 64 (bitLen / 64)) + (BitVec.ofNat 64 1)))) (setLocal locs 143 (MVal.u (((BitVec.ofNat 64 (bitLen / 64)) + (BitVec.ofNat 64 1))))) s he0 hs0
      _ = .sOk ((setLocal locs 143 (MVal.u (((BitVec.ofNat 64 (bitLen / 64)) + (BitVec.ofNat 64 1)))))) (s) uw := by rfl
  refine ⟨((setLocal locs 143 (MVal.u (((BitVec.ofNat 64 (bitLen / 64)) + (BitVec.ofNat 64 1)))))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h26, h113, h146, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_51_rem0 (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (hmem0 : lookupL s.mem (T_SELF) = some ((MVal.prod [(MVal.u ((BitVec.ofNat 64 bitLen))), (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DO_SELF) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]), (MVal.opt none)])))
    (hho0 : heapAddrOk s.live (T_SELF) = true)
    (hside0 : (((BitVec.ofNat 64 64)).toNat ≠ 0))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (hrem0 : bitLen % 64 = 0) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 25 []) (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)]))), (St.assignP (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 []))), (St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      lookupL l1 148 = some ((MVal.b false)) ∧
      lookupL s1.mem (T_SELF) = some ((MVal.prod [(MVal.u ((BitVec.ofNat 64 bitLen))), (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DO_SELF) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]), (MVal.opt none)])) ∧
      l1 = (setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat))))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)])) = some (MVal.u ((BitVec.ofNat 64 bitLen))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have hs0 : applyStore s locs (PPlace.mk 25 []) (MVal.u ((BitVec.ofNat 64 bitLen))) = some ((setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have he1 : evalR s (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) (RV.readP (PPlace.mk 7 [])) = some (MVal.u (specLastMask bitLen)) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have hs1 : applyStore s (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) (PPlace.mk 26 []) (MVal.u (specLastMask bitLen)) = some ((setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have he2 : evalR s (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64)) = some (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64))))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have hs2 : applyStore s (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) (PPlace.mk 146 []) (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64))))) = some ((setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have he3 : evalR s (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64)) = some (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat)))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have hs3 : applyStore s (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) (PPlace.mk 147 []) (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat)))) = some ((setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have he4 : evalR s (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)) = some (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have hs4 : applyStore s (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) (PPlace.mk 148 []) (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))) = some ((setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat))))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0]
  have hEval : evalStmts [(St.assignP (PPlace.mk 25 []) (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)]))), (St.assignP (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 []))), (St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] locs s uw = .sOk ((setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 25 []) (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)]))), (St.assignP (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 []))), (St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] locs s uw = evalStmts [(St.assignP (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 []))), (St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) s uw :=
      evalStmts_cons_assign (PPlace.mk 25 []) (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)])) ([(St.assignP (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 []))), (St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))]) locs s uw (MVal.u ((BitVec.ofNat 64 bitLen))) (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) s he0 hs0
      _ = evalStmts [(St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) s uw :=
        evalStmts_cons_assign (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 [])) ([(St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))]) (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) s uw (MVal.u (specLastMask bitLen)) (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) s he1 hs1
      _ = evalStmts [(St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) s uw :=
        evalStmts_cons_assign (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64)) ([(St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))]) (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) s uw (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64))))) (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) s he2 hs2
      _ = evalStmts [(St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) s uw :=
        evalStmts_cons_assign (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64)) ([(St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))]) (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) s uw (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat)))) (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) s he3 hs3
      _ = evalStmts [] (setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat))))) s uw :=
        evalStmts_cons_assign (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)) ([]) (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) s uw (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))) (setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat))))) s he4 hs4
      _ = .sOk ((setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))))) (s) uw := by rfl
  refine ⟨((setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem0, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_51_remnz (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h23 : lookupL locs 23 = some ((MVal.u ((nthW ws2 w)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (hmem0 : lookupL s.mem (T_SELF) = some ((MVal.prod [(MVal.u ((BitVec.ofNat 64 bitLen))), (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DO_SELF) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]), (MVal.opt none)])))
    (hho0 : heapAddrOk s.live (T_SELF) = true)
    (hside0 : (((BitVec.ofNat 64 64)).toNat ≠ 0))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length)
    (hrem : ¬ (bitLen % 64 = 0)) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 25 []) (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)]))), (St.assignP (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 []))), (St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 23 = some ((MVal.u (nthW ws2 w))) ∧
      lookupL l1 26 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 146 = some ((MVal.u (BitVec.ofNat 64 (bitLen / 64)))) ∧
      lookupL l1 148 = some ((MVal.b true)) ∧
      lookupL s1.mem (T_SELF) = some ((MVal.prod [(MVal.u ((BitVec.ofNat 64 bitLen))), (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DO_SELF) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]), (MVal.opt none)])) ∧
      l1 = (setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat))))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)])) = some (MVal.u ((BitVec.ofNat 64 bitLen))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have hs0 : applyStore s locs (PPlace.mk 25 []) (MVal.u ((BitVec.ofNat 64 bitLen))) = some ((setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have he1 : evalR s (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) (RV.readP (PPlace.mk 7 [])) = some (MVal.u (specLastMask bitLen)) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have hs1 : applyStore s (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) (PPlace.mk 26 []) (MVal.u (specLastMask bitLen)) = some ((setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have he2 : evalR s (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64)) = some (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64))))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have hs2 : applyStore s (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) (PPlace.mk 146 []) (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64))))) = some ((setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have he3 : evalR s (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64)) = some (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat)))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have hs3 : applyStore s (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) (PPlace.mk 147 []) (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat)))) = some ((setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have he4 : evalR s (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)) = some (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have hs4 : applyStore s (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) (PPlace.mk 148 []) (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))) = some ((setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat))))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem]
  have hEval : evalStmts [(St.assignP (PPlace.mk 25 []) (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)]))), (St.assignP (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 []))), (St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] locs s uw = .sOk ((setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 25 []) (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)]))), (St.assignP (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 []))), (St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] locs s uw = evalStmts [(St.assignP (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 []))), (St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) s uw :=
      evalStmts_cons_assign (PPlace.mk 25 []) (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)])) ([(St.assignP (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 []))), (St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))]) locs s uw (MVal.u ((BitVec.ofNat 64 bitLen))) (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) s he0 hs0
      _ = evalStmts [(St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) s uw :=
        evalStmts_cons_assign (PPlace.mk 26 []) (RV.readP (PPlace.mk 7 [])) ([(St.assignP (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))]) (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) s uw (MVal.u (specLastMask bitLen)) (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) s he1 hs1
      _ = evalStmts [(St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) s uw :=
        evalStmts_cons_assign (PPlace.mk 146 []) (RV.bin BOp.div (RV.readP (PPlace.mk 25 [])) (RV.constN 64)) ([(St.assignP (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64))), (St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))]) (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) s uw (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64))))) (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) s he2 hs2
      _ = evalStmts [(St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))] (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) s uw :=
        evalStmts_cons_assign (PPlace.mk 147 []) (RV.bin BOp.rem (RV.readP (PPlace.mk 25 [])) (RV.constN 64)) ([(St.assignP (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)))]) (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) s uw (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat)))) (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) s he3 hs3
      _ = evalStmts [] (setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat))))) s uw :=
        evalStmts_cons_assign (PPlace.mk 148 []) (RV.bin BOp.gt (RV.readP (PPlace.mk 147 [])) (RV.constN 0)) ([]) (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) s uw (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))) (setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat))))) s he4 hs4
      _ = .sOk ((setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))))) (s) uw := by rfl
  refine ⟨((setLocal (setLocal (setLocal (setLocal (setLocal locs 25 (MVal.u ((BitVec.ofNat 64 bitLen)))) 26 (MVal.u (specLastMask bitLen))) 146 (MVal.u ((BitVec.udiv ((BitVec.ofNat 64 bitLen)) ((BitVec.ofNat 64 64)))))) 147 (MVal.u ((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))))) 148 (MVal.b ((decide (((BitVec.ofNat 64 (((BitVec.ofNat 64 bitLen)).toNat % ((BitVec.ofNat 64 64)).toNat))).toNat > ((BitVec.ofNat 64 0)).toNat)))))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h23, h113, hmem0, hho0, hside0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, hrem, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

theorem or_ls_p01_47_u2some (bitLen : Nat) (algTag : Nat) (w : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 w)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h16 : lookupL locs 16 = some ((MVal.u ((BitVec.ofNat 64 w)))))
    (h17 : lookupL locs 17 = some ((MVal.u ((nthW ones1 w)))))
    (h19 : lookupL locs 19 = some ((MVal.u ((nthW ones2 w)))))
    (h21 : lookupL locs 21 = some ((MVal.u (0#64))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 (w + 1))))))
    (hmem0 : lookupL s.mem (T_OTHER) = some ((MVal.prod [(MVal.u ((BitVec.ofNat 64 bitLen))), (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DO_OTHER) [] false)), (MVal.u ((BitVec.ofNat 64 ones2.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones2.length)))]), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DU_OTHER) [] false)), (MVal.u ((BitVec.ofNat 64 ws2.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ws2.length)))])))])))
    (hho0 : heapAddrOk s.live (T_OTHER) = true)
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hw_lt : w < 18446744073709551616)
    (hw1_lt : w + 1 < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hwn : w < ones1.length) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 134 []) (RV.disc (PPlace.mk 2 [PStep.deref, (PStep.field 2)])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length w)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 16 = some ((MVal.u (BitVec.ofNat 64 w))) ∧
      lookupL l1 17 = some ((MVal.u (nthW ones1 w))) ∧
      lookupL l1 19 = some ((MVal.u (nthW ones2 w))) ∧
      lookupL l1 21 = some ((MVal.u 0#64)) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 (w + 1)))) ∧
      lookupL l1 134 = some ((MVal.u 1#64)) ∧
      lookupL s1.mem (T_OTHER) = some ((MVal.prod [(MVal.u ((BitVec.ofNat 64 bitLen))), (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DO_OTHER) [] false)), (MVal.u ((BitVec.ofNat 64 ones2.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones2.length)))]), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (DU_OTHER) [] false)), (MVal.u ((BitVec.ofNat 64 ws2.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ws2.length)))])))])) ∧
      l1 = (setLocal locs 134 (MVal.u (1#64))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.disc (PPlace.mk 2 [PStep.deref, (PStep.field 2)])) = some (MVal.u (1#64)) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h113, hmem0, hho0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn]
  have hs0 : applyStore s locs (PPlace.mk 134 []) (MVal.u (1#64)) = some ((setLocal locs 134 (MVal.u (1#64))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h113, hmem0, hho0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn]
  have hEval : evalStmts [(St.assignP (PPlace.mk 134 []) (RV.disc (PPlace.mk 2 [PStep.deref, (PStep.field 2)])))] locs s uw = .sOk ((setLocal locs 134 (MVal.u (1#64)))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 134 []) (RV.disc (PPlace.mk 2 [PStep.deref, (PStep.field 2)])))] locs s uw = evalStmts [] (setLocal locs 134 (MVal.u (1#64))) s uw :=
      evalStmts_cons_assign (PPlace.mk 134 []) (RV.disc (PPlace.mk 2 [PStep.deref, (PStep.field 2)])) ([]) locs s uw (MVal.u (1#64)) (setLocal locs 134 (MVal.u (1#64))) s he0 hs0
      _ = .sOk ((setLocal locs 134 (MVal.u (1#64)))) (s) uw := by rfl
  refine ⟨((setLocal locs 134 (MVal.u (1#64)))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h16, h17, h19, h21, h113, hmem0, hho0, hn_max, hn_max2, hbl_lt, hw_lt, hw1_lt, hws1_lt, hws2_lt, hwn, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt w hw_lt, bv64_toNat_ofNat_lt (w + 1) hw1_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_add_toNat w 1 hw1_lt, bv64_div64_ofNat bitLen hbl_lt, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, specMaskOf_not_last, specMaskOf_is_last, ceil_words_of_rem0, ceil_words_of_rem_ne, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift] <;> (try omega)

end MirAlloc
