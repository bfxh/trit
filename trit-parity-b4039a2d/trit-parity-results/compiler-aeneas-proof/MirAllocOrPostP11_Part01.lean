import MirAllocOrLoopP11
import MirAllocOrSpecBridge
import MirAllocHeapAcct
import MirAllocAndTopPure

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
theorem or_post_allzero_p11_b42 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 52 = some ((MVal.u 1#64)) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = (setLocal locs 52 (MVal.u (1#64))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.disc (PPlace.mk 11 [])) = some (MVal.u (1#64)) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hs0 : applyStore s locs (PPlace.mk 52 []) (MVal.u (1#64)) = some ((setLocal locs 52 (MVal.u (1#64))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hEval : evalStmts [(St.assignP (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])))] locs s uw = .sOk ((setLocal locs 52 (MVal.u (1#64)))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])))] locs s uw = evalStmts [] (setLocal locs 52 (MVal.u (1#64))) s uw :=
      evalStmts_cons_assign (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])) ([]) locs s uw (MVal.u (1#64)) (setLocal locs 52 (MVal.u (1#64))) s he0 hs0
      _ = .sOk ((setLocal locs 52 (MVal.u (1#64)))) (s) uw := by rfl
  refine ⟨((setLocal locs 52 (MVal.u (1#64)))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_allzero_p11_b14 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hpl : (refLoopGo true ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length = ones1.length) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 55 []) (RV.constB false)), (St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 53 = some ((vecValA uBase ones1.length (refLoopGo true ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = (setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.constB false) = some (MVal.b (false)) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have hs0 : applyStore s locs (PPlace.mk 55 []) (MVal.b (false)) = some ((setLocal locs 55 (MVal.b (false))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have he1 : evalR s (setLocal locs 55 (MVal.b (false))) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])) = some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have hs1 : applyStore s (setLocal locs 55 (MVal.b (false))) (PPlace.mk 53 []) (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]) = some ((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have hEval : evalStmts [(St.assignP (PPlace.mk 55 []) (RV.constB false)), (St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] locs s uw = .sOk ((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 55 []) (RV.constB false)), (St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] locs s uw = evalStmts [(St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] (setLocal locs 55 (MVal.b (false))) s uw :=
      evalStmts_cons_assign (PPlace.mk 55 []) (RV.constB false) ([(St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))]) locs s uw (MVal.b (false)) (setLocal locs 55 (MVal.b (false))) s he0 hs0
      _ = evalStmts [] (setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])) s uw :=
        evalStmts_cons_assign (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])) ([]) (setLocal locs 55 (MVal.b (false))) s uw (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]) (setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])) s he1 hs1
      _ = .sOk ((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]))) (s) uw := by rfl
  refine ⟨((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_allzero_p11_b15 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_allzero_p11_b18 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.en 0 [MVal.prod []])) ∧
      lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.en1 0 RV.constUnit) = some (MVal.en 0 [(MVal.prod [])]) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hs0 : applyStore s locs (PPlace.mk 0 []) (MVal.en 0 [(MVal.prod [])]) = some ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])])), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hEval : evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = .sOk ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = evalStmts [] (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) s uw :=
      evalStmts_cons_assign (PPlace.mk 0 []) (RV.en1 0 RV.constUnit) ([]) locs s uw (MVal.en 0 [(MVal.prod [])]) (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) s he0 hs0
      _ = .sOk ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))) (s) uw := by rfl
  refine ⟨((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_allzero_p11_b19 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h0 : lookupL locs 0 = some ((MVal.en 0 [(MVal.prod [])])))
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.en 0 [MVal.prod []])) ∧
      lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h0, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_allzero0_p11_b42 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 52 = some ((MVal.u 1#64)) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = (setLocal locs 52 (MVal.u (1#64))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.disc (PPlace.mk 11 [])) = some (MVal.u (1#64)) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hs0 : applyStore s locs (PPlace.mk 52 []) (MVal.u (1#64)) = some ((setLocal locs 52 (MVal.u (1#64))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hEval : evalStmts [(St.assignP (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])))] locs s uw = .sOk ((setLocal locs 52 (MVal.u (1#64)))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])))] locs s uw = evalStmts [] (setLocal locs 52 (MVal.u (1#64))) s uw :=
      evalStmts_cons_assign (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])) ([]) locs s uw (MVal.u (1#64)) (setLocal locs 52 (MVal.u (1#64))) s he0 hs0
      _ = .sOk ((setLocal locs 52 (MVal.u (1#64)))) (s) uw := by rfl
  refine ⟨((setLocal locs 52 (MVal.u (1#64)))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_allzero0_p11_b14 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hpl : (refLoopGo true ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length = ones1.length) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 55 []) (RV.constB false)), (St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 53 = some ((vecValA uBase ones1.length (refLoopGo true ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = (setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.constB false) = some (MVal.b (false)) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have hs0 : applyStore s locs (PPlace.mk 55 []) (MVal.b (false)) = some ((setLocal locs 55 (MVal.b (false))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have he1 : evalR s (setLocal locs 55 (MVal.b (false))) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])) = some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have hs1 : applyStore s (setLocal locs 55 (MVal.b (false))) (PPlace.mk 53 []) (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]) = some ((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have hEval : evalStmts [(St.assignP (PPlace.mk 55 []) (RV.constB false)), (St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] locs s uw = .sOk ((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 55 []) (RV.constB false)), (St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] locs s uw = evalStmts [(St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] (setLocal locs 55 (MVal.b (false))) s uw :=
      evalStmts_cons_assign (PPlace.mk 55 []) (RV.constB false) ([(St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))]) locs s uw (MVal.b (false)) (setLocal locs 55 (MVal.b (false))) s he0 hs0
      _ = evalStmts [] (setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])) s uw :=
        evalStmts_cons_assign (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])) ([]) (setLocal locs 55 (MVal.b (false))) s uw (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]) (setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])) s he1 hs1
      _ = .sOk ((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]))) (s) uw := by rfl
  refine ⟨((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_allzero0_p11_b15 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_allzero0_p11_b18 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.en 0 [MVal.prod []])) ∧
      lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.en1 0 RV.constUnit) = some (MVal.en 0 [(MVal.prod [])]) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hs0 : applyStore s locs (PPlace.mk 0 []) (MVal.en 0 [(MVal.prod [])]) = some ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])])), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hEval : evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = .sOk ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = evalStmts [] (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) s uw :=
      evalStmts_cons_assign (PPlace.mk 0 []) (RV.en1 0 RV.constUnit) ([]) locs s uw (MVal.en 0 [(MVal.prod [])]) (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) s he0 hs0
      _ = .sOk ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))) (s) uw := by rfl
  refine ⟨((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_allzero0_p11_b19 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h0 : lookupL locs 0 = some ((MVal.en 0 [(MVal.prod [])])))
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.en 0 [MVal.prod []])) ∧
      lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h0, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_nz_p11_b42 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 52 = some ((MVal.u 1#64)) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = (setLocal locs 52 (MVal.u (1#64))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.disc (PPlace.mk 11 [])) = some (MVal.u (1#64)) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hs0 : applyStore s locs (PPlace.mk 52 []) (MVal.u (1#64)) = some ((setLocal locs 52 (MVal.u (1#64))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hEval : evalStmts [(St.assignP (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])))] locs s uw = .sOk ((setLocal locs 52 (MVal.u (1#64)))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])))] locs s uw = evalStmts [] (setLocal locs 52 (MVal.u (1#64))) s uw :=
      evalStmts_cons_assign (PPlace.mk 52 []) (RV.disc (PPlace.mk 11 [])) ([]) locs s uw (MVal.u (1#64)) (setLocal locs 52 (MVal.u (1#64))) s he0 hs0
      _ = .sOk ((setLocal locs 52 (MVal.u (1#64)))) (s) uw := by rfl
  refine ⟨((setLocal locs 52 (MVal.u (1#64)))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_nz_p11_b14 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616)
    (hpl : (refLoopGo true ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length = ones1.length) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 55 []) (RV.constB false)), (St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 53 = some ((vecValA uBase ones1.length (refLoopGo true ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length)) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = (setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.constB false) = some (MVal.b (false)) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have hs0 : applyStore s locs (PPlace.mk 55 []) (MVal.b (false)) = some ((setLocal locs 55 (MVal.b (false))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have he1 : evalR s (setLocal locs 55 (MVal.b (false))) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])) = some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have hs1 : applyStore s (setLocal locs 55 (MVal.b (false))) (PPlace.mk 53 []) (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]) = some ((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl]
  have hEval : evalStmts [(St.assignP (PPlace.mk 55 []) (RV.constB false)), (St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] locs s uw = .sOk ((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 55 []) (RV.constB false)), (St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] locs s uw = evalStmts [(St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))] (setLocal locs 55 (MVal.b (false))) s uw :=
      evalStmts_cons_assign (PPlace.mk 55 []) (RV.constB false) ([(St.assignP (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])))]) locs s uw (MVal.b (false)) (setLocal locs 55 (MVal.b (false))) s he0 hs0
      _ = evalStmts [] (setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])) s uw :=
        evalStmts_cons_assign (PPlace.mk 53 []) (RV.readP (PPlace.mk 11 [(PStep.variant 1), (PStep.field 0)])) ([]) (setLocal locs 55 (MVal.b (false))) s uw (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]) (setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])) s he1 hs1
      _ = .sOk ((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]))) (s) uw := by rfl
  refine ⟨((setLocal (setLocal locs 55 (MVal.b (false))) 53 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))]))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, hpl, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_nz_p11_b15 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_nz_p11_b18 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.en 0 [MVal.prod []])) ∧
      lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.en1 0 RV.constUnit) = some (MVal.en 0 [(MVal.prod [])]) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hs0 : applyStore s locs (PPlace.mk 0 []) (MVal.en 0 [(MVal.prod [])]) = some ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])])), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt]
  have hEval : evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = .sOk ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = evalStmts [] (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) s uw :=
      evalStmts_cons_assign (PPlace.mk 0 []) (RV.en1 0 RV.constUnit) ([]) locs s uw (MVal.en 0 [(MVal.prod [])]) (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) s he0 hs0
      _ = .sOk ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))) (s) uw := by rfl
  refine ⟨((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

theorem or_post_nz_p11_b19 (bitLen : Nat) (algTag : Nat) (ones1 : List W) (ones2 : List W) (uBase : Nat) (ws1 : List W) (ws2 : List W) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h0 : lookupL locs 0 = some ((MVal.en 0 [(MVal.prod [])])))
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.ptr (PRef.mk (T_OTHER) [] false))))
    (h3 : lookupL locs 3 = some ((MVal.en algTag [])))
    (h7 : lookupL locs 7 = some ((MVal.u (specLastMask bitLen))))
    (h11 : lookupL locs 11 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 ones1.length))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 ones1.length)))])))))
    (h14 : lookupL locs 14 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (h113 : lookupL locs 113 = some ((MVal.u ((BitVec.ofNat 64 ones1.length)))))
    (hn_max : ones1.length ≤ 1152921504606846975)
    (hn_max2 : ones2.length ≤ 1152921504606846975)
    (hbl_lt : bitLen < 18446744073709551616)
    (hws1_lt : ws1.length < 18446744073709551616)
    (hws2_lt : ws2.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.en 0 [MVal.prod []])) ∧
      lookupL l1 1 = some ((MVal.ptr ⟨T_SELF, [], false⟩)) ∧
      lookupL l1 2 = some ((MVal.ptr ⟨T_OTHER, [], false⟩)) ∧
      lookupL l1 3 = some ((MVal.en algTag [])) ∧
      lookupL l1 7 = some ((MVal.u (specLastMask bitLen))) ∧
      lookupL l1 11 = some ((MVal.opt (some (vecValA uBase ones1.length ones1.length)))) ∧
      lookupL l1 14 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      lookupL l1 113 = some ((MVal.u (BitVec.ofNat 64 ones1.length))) ∧
      l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp (discharger := omega) [lookupL, setLocal, h0, h1, h2, h3, h7, h11, h14, h113, hn_max, hn_max2, hbl_lt, hws1_lt, hws2_lt, bv64_toNat_ofNat_lt, BitVec.toNat_ofNat, Nat.mod_eq_of_lt, bv64_toNat_ofNat_lt 1 (by decide), bv64_toNat_ofNat_lt 64 (by decide), bv64_toNat_ofNat_lt 8 (by decide), bv64_toNat_max_lit, bv64_add_ofNat_eq, bv64_toNat_one_lit, bv64_toNat_64lit, bv64_toNat_0lit, vecValA, specWordOr, specMaskOf, unkAtW, specLastMask_shift, alignUp_heap_lo] <;> (try omega)

end MirAlloc
