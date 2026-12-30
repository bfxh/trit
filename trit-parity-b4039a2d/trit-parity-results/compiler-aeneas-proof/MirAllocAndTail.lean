import MirAllocAndPureLemmas
import MirAllocUBase
import MirAllocUDropField
import MirAllocUHeapOk
import MirAllocUCallChain

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
theorem ta_and_b13_bb (lenV : MVal) (onesV : MVal) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false)))) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 54 []) RV.constOptNone)] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))) ∧
      lookupL l1 54 = some ((MVal.opt none)) ∧
      l1 = (setLocal locs 54 (MVal.opt none)) ∧
      s1 = s) := by
  have he0 : evalR s locs RV.constOptNone = some (MVal.opt none) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, h1]
  have hs0 : applyStore s locs (PPlace.mk 54 []) (MVal.opt none) = some ((setLocal locs 54 (MVal.opt none)), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, h1]
  have hEval : evalStmts [(St.assignP (PPlace.mk 54 []) RV.constOptNone)] locs s uw = .sOk ((setLocal locs 54 (MVal.opt none))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 54 []) RV.constOptNone)] locs s uw = evalStmts [] (setLocal locs 54 (MVal.opt none)) s uw :=
      evalStmts_cons_assign (PPlace.mk 54 []) RV.constOptNone ([]) locs s uw (MVal.opt none) (setLocal locs 54 (MVal.opt none)) s he0 hs0
      _ = .sOk ((setLocal locs 54 (MVal.opt none))) (s) uw := by rfl
  refine ⟨((setLocal locs 54 (MVal.opt none))), (s), hEval, ?_⟩
  simp [lookupL, setLocal, h1] <;> (try omega)


theorem ta_and_b16_bb (lenV : MVal) (onesV : MVal) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h54 : lookupL locs 54 = some ((MVal.opt none)))
    (hmem0 : lookupL s.mem (T_SELF) = some ((MVal.prod [lenV, onesV, MVal.undef])))
    (hho0 : heapAddrOk s.live (T_SELF) = true) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 54 [])))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))) ∧
      lookupL s1.mem (T_SELF) = some ((MVal.prod [lenV, onesV, (MVal.opt none)])) ∧
      l1 = locs ∧
      s1 = { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }) := by
  have he0 : evalR s locs (RV.readP (PPlace.mk 54 [])) = some (MVal.opt none) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, h1, h54, hmem0, hho0]
  have hs0 : applyStore s locs (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (MVal.opt none) = some (locs, { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, h1, h54, hmem0, hho0]
  have hEval : evalStmts [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 54 [])))] locs s uw = .sOk (locs) ({ s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 54 [])))] locs s uw = evalStmts [] locs { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) } uw :=
      evalStmts_cons_assign (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 54 [])) ([]) locs s uw (MVal.opt none) locs { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) } he0 hs0
      _ = .sOk (locs) ({ s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }) uw := by rfl
  refine ⟨(locs), ({ s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }), hEval, ?_⟩
  simp [lookupL, setLocal, h1, h54, hmem0, hho0] <;> (try omega)


theorem ta_and_b18_bb (s : MState) (locs : List (Nat × MVal)) (uw : UwState) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.en 0 [(MVal.prod [])])) ∧
      l1 = (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.en1 0 RV.constUnit) = some (MVal.en 0 [(MVal.prod [])]) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, ]
  have hs0 : applyStore s locs (PPlace.mk 0 []) (MVal.en 0 [(MVal.prod [])]) = some ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])])), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, ]
  have hEval : evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = .sOk ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] locs s uw = evalStmts [] (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) s uw :=
      evalStmts_cons_assign (PPlace.mk 0 []) (RV.en1 0 RV.constUnit) ([]) locs s uw (MVal.en 0 [(MVal.prod [])]) (setLocal locs 0 (MVal.en 0 [(MVal.prod [])])) s he0 hs0
      _ = .sOk ((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))) (s) uw := by rfl
  refine ⟨((setLocal locs 0 (MVal.en 0 [(MVal.prod [])]))), (s), hEval, ?_⟩
  simp [lookupL, setLocal] <;> (try omega)


theorem ta_and_b19_bb (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h0 : lookupL locs 0 = some ((MVal.en 0 [(MVal.prod [])]))) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.en 0 [(MVal.prod [])])) ∧
      l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp [lookupL, setLocal, h0] <;> (try omega)


theorem ta_and_b12_bb (s : MState) (locs : List (Nat × MVal)) (uw : UwState) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp [lookupL, setLocal] <;> (try omega)


theorem and_bothBin_tail_ok (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (lenV onesV : MVal)
    (hmemT : lookupL s.mem T_SELF = some ((MVal.prod [lenV, onesV, (MVal.opt none)])))
    (h1_arg : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false)))) :
    ∃ s_fin, (∀ f, ((((1 + 1) + 1) + 1)) ≤ f → evalBlocks PROG f AND_FN locs s 13 uw = (Outcome.ok (MVal.en 0 [(MVal.prod [])]) s_fin)) ∧
      (True) := by
  obtain ⟨L_st0, S_st0, hs0, hP0⟩ := ta_and_b13_bb (s := s) (locs := locs) (uw := uw) (lenV := lenV) (onesV := onesV) (h1 := h1_arg)
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3⟩ := hP0
  obtain ⟨L_st1, S_st1, hs1, hP1⟩ := ta_and_b16_bb (s := { S_st0 with mem := setLocal S_st0.mem T_SELF (MVal.prod [lenV, onesV, MVal.undef]) }) (locs := L_st0) (uw := {uw with drops := uw.drops ++ [1]}) (lenV := lenV) (onesV := onesV) (h1 := hp0_0) (h54 := hp0_1) (hmem0 := (by simp (discharger := omega) [lookupL_set_self, lookupL_set_ne, h1_arg, hmemT, hp0_0, hp0_1, hp0_2, hp0_3] <;> (try omega))) (hho0 := (by simp (discharger := omega) [heapAddrOk, T_SELF, T_OTHER, DO_SELF, DU_SELF, DO_OTHER, DU_OTHER, HEAP_LO, lookupL_set_self, lookupL_set_ne, h1_arg, hmemT, hp0_0, hp0_1, hp0_2, hp0_3] <;> (try omega)))
  obtain ⟨hp1_0, hp1_1, hp1_2, hp1_3⟩ := hP1
  obtain ⟨L_st2, S_st2, hs2, hP2⟩ := ta_and_b18_bb (s := S_st1) (locs := L_st1) (uw := {uw with drops := uw.drops ++ [1]})
  obtain ⟨hp2_0, hp2_1, hp2_2⟩ := hP2
  obtain ⟨L_st3, S_st3, hs3, hP3⟩ := ta_and_b19_bb (s := S_st2) (locs := L_st2) (uw := {uw with drops := uw.drops ++ [1]}) (h0 := hp2_0)
  obtain ⟨hp3_0, hp3_1, hp3_2⟩ := hP3
  have hch_3 : ∀ f, 1 ≤ f → evalBlocks PROG f AND_FN L_st2 S_st2 19 {uw with drops := uw.drops ++ [1]} = (Outcome.ok (MVal.en 0 [(MVal.prod [])]) S_st3) :=
    blk_ret_a PROG AND_FN L_st2 S_st2 19 {uw with drops := uw.drops ++ [1]} ((Blk.mk 19 false [] Tm.ret)) L_st3 S_st3 {uw with drops := uw.drops ++ [1]} ((MVal.en 0 [(MVal.prod [])])) (by decide) hs3 rfl hp3_0
  have hch_2 : ∀ f, (1 + 1) ≤ f → evalBlocks PROG f AND_FN L_st1 S_st1 18 {uw with drops := uw.drops ++ [1]} = ((Outcome.ok (MVal.en 0 [(MVal.prod [])]) S_st3)) :=
    chain_goto_u PROG AND_FN L_st1 S_st1 18 {uw with drops := uw.drops ++ [1]} L_st2 S_st2 {uw with drops := uw.drops ++ [1]} ((Blk.mk 18 false [(St.assignP (PPlace.mk 0 []) (RV.en1 0 RV.constUnit))] (Tm.goto 19))) 19 ((Outcome.ok (MVal.en 0 [(MVal.prod [])]) S_st3)) 1 (by decide) hs2 rfl (fun f' hf' => hch_3 f' (by omega))
  have hch_1 : ∀ f, ((1 + 1) + 1) ≤ f → evalBlocks PROG f AND_FN L_st0 { S_st0 with mem := setLocal S_st0.mem T_SELF (MVal.prod [lenV, onesV, MVal.undef]) } 16 {uw with drops := uw.drops ++ [1]} = ((Outcome.ok (MVal.en 0 [(MVal.prod [])]) S_st3)) :=
    chain_goto_u PROG AND_FN L_st0 { S_st0 with mem := setLocal S_st0.mem T_SELF (MVal.prod [lenV, onesV, MVal.undef]) } 16 {uw with drops := uw.drops ++ [1]} L_st1 S_st1 {uw with drops := uw.drops ++ [1]} ((Blk.mk 16 false [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 54 [])))] (Tm.goto 18))) 18 ((Outcome.ok (MVal.en 0 [(MVal.prod [])]) S_st3)) (1 + 1) (by decide) hs1 rfl (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, (((1 + 1) + 1) + 1) ≤ f → evalBlocks PROG f AND_FN locs s 13 uw = ((Outcome.ok (MVal.en 0 [(MVal.prod [])]) S_st3)) :=
    chain_dropT_ok_u PROG AND_FN locs s 13 uw L_st0 S_st0 uw ((Blk.mk 13 false [(St.assignP (PPlace.mk 54 []) RV.constOptNone)] (Tm.dropT DropKind.dkOptVec (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) 16 (UTarget.uBlock 17)))) (DropKind.dkOptVec) ((PPlace.mk 1 [PStep.deref, (PStep.field 2)])) 16 ((UTarget.uBlock 17)) (L_st0) ({ S_st0 with mem := setLocal S_st0.mem T_SELF (MVal.prod [lenV, onesV, MVal.undef]) }) ((Outcome.ok (MVal.en 0 [(MVal.prod [])]) S_st3)) ((1 + 1) + 1) (by decide) hs0 rfl (doDrop_optNone_mem_field S_st0 L_st0 1 T_SELF lenV onesV hp0_0 (by simp (discharger := omega) [lookupL_set_self, lookupL_set_ne, h1_arg, hmemT, hp0_0, hp0_1, hp0_2, hp0_3] <;> (try omega)) (heapAddrOk_of_lt S_st0.live T_SELF hts_lt)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st3), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · trivial

theorem and_b12_goto_back (s : MState) (locs : List (Nat × MVal)) (uw : UwState) (r : Outcome) (K_tail : Nat)
    (hcont : ∀ (l' : List (Nat × MVal)) (s' : MState), ∀ f, K_tail ≤ f → evalBlocks PROG f AND_FN l' s' 7 uw = r) :
    ∀ f, ((K_tail + 1)) ≤ f → evalBlocks PROG f AND_FN locs s 12 uw = r := by
  obtain ⟨L_st0, S_st0, hs0, hP0⟩ := ta_and_b12_bb (s := s) (locs := locs) (uw := uw)
  obtain ⟨hp0_0, hp0_1⟩ := hP0
  have hch_0 : ∀ f, (K_tail + 1) ≤ f → evalBlocks PROG f AND_FN locs s 12 uw = r :=
    chain_goto_u PROG AND_FN locs s 12 uw L_st0 S_st0 uw ((Blk.mk 12 false [] (Tm.goto 7))) 7 r K_tail (by decide) hs0 rfl (hcont L_st0 S_st0)
  intro f hf
  exact hch_0 f (by omega)

end MirAlloc
