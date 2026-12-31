import MirAllocStdChainBasic

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain
theorem bs_ag_dn_0 (pAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.ptr (pAddr))))
    (hl2 : slookup s.mem (locKey h 2) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 3) ≠ (locKey h 1))))
    (hside1 : (((locKey h 5) ≠ (locKey h 1))))
    (hside2 : (((locKey h 3) ≠ (locKey h 2))))
    (hside3 : (((locKey h 5) ≠ (locKey h 2))))
    (hside4 : (((locKey h 5) ≠ (locKey h 3))))
    (hside5 : (((locKey h 3) ≠ (locKey h 5)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 2) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.ptr (pAddr))) ∧
      slookup s1.mem (locKey h 2) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 3) = some ((SVal.ptr (pAddr))) ∧
      slookup s1.mem (locKey h 5) = some ((SVal.ptr ((locKey h 2)))) ∧
      s1 = ({ s with mem := (sset (sset s.mem (locKey h 3) (SVal.ptr (pAddr))) (locKey h 5) (SVal.ptr ((locKey h 2)))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [])) = some (SVal.ptr (pAddr)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hside5]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 3) (SVal.ptr (pAddr))) })) h (SRV.sRef (P.mk (SRoot.loc 2) [])) = some (SVal.ptr ((locKey h 2))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hside5]
  have hEval : sevalStmts cfg h [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 2) [])))] s = some (({ s with mem := (sset (sset s.mem (locKey h 3) (SVal.ptr (pAddr))) (locKey h 5) (SVal.ptr ((locKey h 2)))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 2) [])))] s = sevalStmts cfg h [(SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 2) [])))] (({ s with mem := (sset s.mem (locKey h 3) (SVal.ptr (pAddr))) })) :=
      sevalStmts_cons_assign cfg h 3 (SRV.sRead (P.mk (SRoot.loc 1) [])) ([(SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 2) [])))]) (s) (SVal.ptr (pAddr)) he0
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset s.mem (locKey h 3) (SVal.ptr (pAddr))) (locKey h 5) (SVal.ptr ((locKey h 2)))) })) :=
        sevalStmts_cons_assign cfg h 5 (SRV.sRef (P.mk (SRoot.loc 2) [])) ([]) (({ s with mem := (sset s.mem (locKey h 3) (SVal.ptr (pAddr))) })) (SVal.ptr ((locKey h 2))) he1
      _ = some (({ s with mem := (sset (sset s.mem (locKey h 3) (SVal.ptr (pAddr))) (locKey h 5) (SVal.ptr ((locKey h 2)))) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset s.mem (locKey h 3) (SVal.ptr (pAddr))) (locKey h 5) (SVal.ptr ((locKey h 2)))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hside5]


theorem bs_ag_dn_1 (pAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl2 : slookup s.mem (locKey h 2) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.ptr (pAddr))))
    (hl4 : slookup s.mem (locKey h 4) = some ((SVal.u (size))))
    (hside0 : (((locKey h 7) ≠ (locKey h 2))))
    (hside1 : (((locKey h 7) ≠ (locKey h 3))))
    (hside2 : (((locKey h 7) ≠ (locKey h 4)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 2) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 2) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 3) = some ((SVal.ptr (pAddr))) ∧
      slookup s1.mem (locKey h 4) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 7) = some ((SVal.ptr ((locKey h 2)))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 7) (SVal.ptr ((locKey h 2)))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRef (P.mk (SRoot.loc 2) [])) = some (SVal.ptr ((locKey h 2))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl2, hl3, hl4, hside0, hside1, hside2]
  have hEval : sevalStmts cfg h [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 2) [])))] s = some (({ s with mem := (sset s.mem (locKey h 7) (SVal.ptr ((locKey h 2)))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 2) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 7) (SVal.ptr ((locKey h 2)))) })) :=
      sevalStmts_cons_assign cfg h 7 (SRV.sRef (P.mk (SRoot.loc 2) [])) ([]) (s) (SVal.ptr ((locKey h 2))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 7) (SVal.ptr ((locKey h 2)))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 7) (SVal.ptr ((locKey h 2)))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl2, hl3, hl4, hside0, hside1, hside2]


theorem bs_ag_dn_2 (pAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.ptr (pAddr))))
    (hl4 : slookup s.mem (locKey h 4) = some ((SVal.u (size))))
    (hl6 : slookup s.mem (locKey h 6) = some ((SVal.u (al)))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 3) = some ((SVal.ptr (pAddr))) ∧
      slookup s1.mem (locKey h 4) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 6) = some ((SVal.u (al))) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl3, hl4, hl6]


theorem bs_ag_dn_3 (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.prod []))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.prod [])) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_dealloc_nonnull_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (pAddr size al : Nat)
    (hh : hInX < sInX.nextH)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.ptr pAddr))
    (hl2 : slookup sInX.mem (locKey hInX 2) = some (SVal.prod [SVal.u size, SVal.u al]))
    (hffi_dealloc : ∀ (s_in : SState), ∃ s_out, cfg.ffi 20 [SVal.ptr pAddr, SVal.u size, SVal.u al] s_in = .cRet (SVal.prod []) s_out) :
    ∃ s_fin, (∀ f, (((max ((max (1 + 1) 1) + 1) 1) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_12 hInX 0 (sInX) = ((SOutcome.ok (SVal.prod []) s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(20, [SVal.ptr pAddr, SVal.u size, SVal.u al])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_ag_dn_0 (cfg := cfg) (h := hInX) (s := sInX) (pAddr := pAddr) (size := size) (al := al) (hl1 := hl1) (hl2 := hl2) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega)) (hside3 := (by simp [locKey] <;> omega)) (hside4 := (by simp [locKey] <;> omega)) (hside5 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3, hp0_4⟩ := hP0
  obtain ⟨s2_c0, hB_c0⟩ := sfn_size_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [((SVal.ptr ((locKey hInX 2))))] }) (layoutAddr := (locKey hInX 2)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3, hh, hp0_4])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3, hh, hp0_4]))
  have hc_c0 := (hB_c0).1
  have heq_c0 := (hB_c0).2
  let S_next0 : SState := { s2_c0 with mem := sset (s2_c0).mem (locKey hInX 4) (SVal.u size) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_ag_dn_1 (cfg := cfg) (h := hInX) (s := S_next0) (pAddr := pAddr) (size := size) (al := al) (hl2 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3, hh, heq_c0, hp0_4, S_next0])) (hl3 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3, hh, heq_c0, hp0_4, S_next0])) (hl4 := (by simp (zetaDelta := true) [S_next0, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega))
  obtain ⟨hp1_0, hp1_1, hp1_2, hp1_3, hp1_4⟩ := hP1
  obtain ⟨s2_c1, hB_c1⟩ := sfn_alignment_blocks (cfg := cfg) (hInX := (S_st1).nextH) (sInX := { S_st1 with nextH := (S_st1).nextH + 1, mem := initSArgs (S_st1).mem (locKey (S_st1).nextH 0) 1 [((SVal.ptr ((locKey hInX 2))))] }) (layoutAddr := (locKey hInX 2)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3, hp1_0, hp1_1, hp1_2, hp1_3, hh, heq_c0, hp0_4, hp1_4, S_next0])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3, hp1_0, hp1_1, hp1_2, hp1_3, hh, heq_c0, hp0_4, hp1_4, S_next0]))
  have hc_c1 := (hB_c1).1
  have heq_c1 := (hB_c1).2
  let S_next1 : SState := { s2_c1 with mem := sset (s2_c1).mem (locKey hInX 6) (SVal.u al) }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_ag_dn_2 (cfg := cfg) (h := hInX) (s := S_next1) (pAddr := pAddr) (size := size) (al := al) (hl3 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3, hp1_0, hp1_1, hp1_2, hp1_3, hh, heq_c0, heq_c1, hp0_4, hp1_4, S_next0, S_next1])) (hl4 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3, hp1_0, hp1_1, hp1_2, hp1_3, hh, heq_c0, heq_c1, hp0_4, hp1_4, S_next0, S_next1])) (hl6 := (by simp (zetaDelta := true) [S_next1, slookup_sset_self]))
  obtain ⟨hp2_0, hp2_1, hp2_2, hp2_3⟩ := hP2
  obtain ⟨s2_d20, hffi_d20⟩ := hffi_dealloc ({ S_st2 with calls := (S_st2).calls ++ [(20, [((SVal.ptr (pAddr))), ((SVal.u (size))), ((SVal.u (al)))])] })
  let S_next2 : SState := { s2_d20 with calls := (S_st2).calls ++ [(20, [((SVal.ptr (pAddr))), ((SVal.u (size))), ((SVal.u (al)))])], mem := sset (s2_d20).mem (locKey hInX 0) (SVal.prod []) }
  obtain ⟨S_st3, hs3, hP3⟩ := bs_ag_dn_3 (cfg := cfg) (h := hInX) (s := S_next2) (hl0 := (by simp (zetaDelta := true) [S_next2, slookup_sset_self]))
  obtain ⟨hp3_0, hp3_1⟩ := hP3
  have hch_3 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_12 hInX 3 (S_next2) = ((SOutcome.ok (SVal.prod []) S_st3)) :=
    schain_ret_u cfg S_PROG SFN_12 hInX (S_next2) 3 (S_st3) ((Blk.mk 3 [] STm.sRet)) (SVal.prod []) (findSBlk_12_3) hs3 (by rfl) hp3_0
  have hch_2 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_12 hInX 2 (S_next1) = ((SOutcome.ok (SVal.prod []) S_st3)) :=
    schain_call_ext_ret_u cfg S_PROG SFN_12 SFN_20 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [] (STm.sCallFn 20 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))] 0 3))) 20 ([(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))]) ([((SVal.ptr (pAddr))), ((SVal.u (size))), ((SVal.u (al)))]) 0 3 ((SVal.prod [])) (s2_d20) ((SOutcome.ok (SVal.prod []) S_st3)) 1 (findSBlk_12_2) hs2 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3, hp1_0, hp1_1, hp1_2, hp1_3, hp2_0, hp2_1, hp2_2]) (findSFn_20) (by rfl) hffi_d20 (fun f' hf' => hch_3 f' (by omega))
  have hch_1 : ∀ f, ((max (1 + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_12 hInX 1 (S_next0) = ((SOutcome.ok (SVal.prod []) S_st3)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_12 SFN_9 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 9 [(SRV.sRead (P.mk (SRoot.loc 7) []))] 6 2))) 9 ([(SRV.sRead (P.mk (SRoot.loc 7) []))]) ([((SVal.ptr ((locKey hInX 2))))]) 6 2 ((SVal.u al)) (s2_c1) ((SOutcome.ok (SVal.prod []) S_st3)) (max (1 + 1) 1) (findSBlk_12_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3, hp1_0, hp1_1, hp1_2, hp1_3]) (findSFn_9) (by rfl) (fun f' hf' => hc_c1 f' (by omega)) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((max ((max (1 + 1) 1) + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_12 hInX 0 (sInX) = ((SOutcome.ok (SVal.prod []) S_st3)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_12 SFN_8 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 5) []))] 4 1))) 8 ([(SRV.sRead (P.mk (SRoot.loc 5) []))]) ([((SVal.ptr ((locKey hInX 2))))]) 4 1 ((SVal.u size)) (s2_c0) ((SOutcome.ok (SVal.prod []) S_st3)) (max ((max (1 + 1) 1) + 1) 1) (findSBlk_12_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2, hp0_3]) (findSFn_8) (by rfl) (fun f' hf' => hc_c0 f' (by omega)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st3), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem bs_ag_de_0 (pAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.ptr (pAddr))))
    (hl2 : slookup s.mem (locKey h 2) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 4) ≠ (locKey h 1))))
    (hside1 : (((locKey h 4) ≠ (locKey h 2)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.ptr (pAddr))) ∧
      slookup s1.mem (locKey h 2) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 4) = some ((SVal.ptr (pAddr))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [])) = some (SVal.ptr (pAddr)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1]
  have hEval : sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) [])))] s = some (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })) :=
      sevalStmts_cons_assign cfg h 4 (SRV.sRead (P.mk (SRoot.loc 1) [])) ([]) (s) (SVal.ptr (pAddr)) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl2, hside0, hside1]


theorem bs_ag_de_1 (pAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl2 : slookup s.mem (locKey h 2) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.ptr (pAddr))))
    (hside0 : (((locKey h 5) ≠ (locKey h 3)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 3) = some ((SVal.ptr (pAddr))) ∧
      slookup s1.mem (locKey h 5) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 5) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 2) [])) = some (SVal.prod [(SVal.u (size)), (SVal.u (al))]) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl2, hl3, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] s = some (({ s with mem := (sset s.mem (locKey h 5) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 5) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) :=
      sevalStmts_cons_assign cfg h 5 (SRV.sRead (P.mk (SRoot.loc 2) [])) ([]) (s) (SVal.prod [(SVal.u (size)), (SVal.u (al))]) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 5) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 5) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl2, hl3, hside0]


theorem bs_ag_de_2 (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.prod []))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.prod [])) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_dealloc_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (pAddr size al : Nat)
    (hh : hInX < sInX.nextH)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.ptr pAddr))
    (hl2 : slookup sInX.mem (locKey hInX 2) = some (SVal.prod [SVal.u size, SVal.u al]))
    (hffi_dealloc : ∀ (s_in : SState), ∃ s_out, cfg.ffi 20 [SVal.ptr pAddr, SVal.u size, SVal.u al] s_in = .cRet (SVal.prod []) s_out) :
    ∃ s_fin, (∀ f, ((((max 1 4) + 1) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_1 hInX 0 (sInX) = ((SOutcome.ok (SVal.prod []) s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(20, [SVal.ptr pAddr, SVal.u size, SVal.u al])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_ag_de_0 (cfg := cfg) (h := hInX) (s := sInX) (pAddr := pAddr) (size := size) (al := al) (hl1 := hl1) (hl2 := hl2) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3⟩ := hP0
  let S_next0 : SState := { S_st0 with mem := sset (S_st0).mem (locKey hInX 3) ((SVal.ptr (pAddr))) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_ag_de_1 (cfg := cfg) (h := hInX) (s := S_next0) (pAddr := pAddr) (size := size) (al := al) (hl2 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hh, hp0_3, S_next0])) (hl3 := (by simp (zetaDelta := true) [S_next0, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  obtain ⟨s2_c1, hB_c1⟩ := sfn_dealloc_nonnull_blocks (cfg := cfg) (hInX := (S_st1).nextH) (sInX := { S_st1 with nextH := (S_st1).nextH + 1, mem := initSArgs (S_st1).mem (locKey (S_st1).nextH 0) 1 [((SVal.ptr (pAddr))), ((SVal.prod [(SVal.u (size)), (SVal.u (al))]))] }) (pAddr := pAddr) (size := size) (al := al) (hh := (by simp (zetaDelta := true) <;> omega)) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1, hh, hp0_3, hp1_2, S_next0])) (hl2 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1, hh, hp0_3, hp1_2, S_next0])) (hffi_dealloc := hffi_dealloc)
  have hc_c1 := (hB_c1).1
  have heq_c1 := (hB_c1).2
  let S_next1 : SState := { s2_c1 with mem := sset (s2_c1).mem (locKey hInX 0) (SVal.prod []) }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_ag_de_2 (cfg := cfg) (h := hInX) (s := S_next1) (hl0 := (by simp (zetaDelta := true) [S_next1, slookup_sset_self]))
  obtain ⟨hp2_0, hp2_1⟩ := hP2
  have hch_2 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_1 hInX 2 (S_next1) = ((SOutcome.ok (SVal.prod []) S_st2)) :=
    schain_ret_u cfg S_PROG SFN_1 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [] STm.sRet)) (SVal.prod []) (findSBlk_1_2) hs2 (by rfl) hp2_0
  have hch_1 : ∀ f, ((max 1 4) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_1 hInX 1 (S_next0) = ((SOutcome.ok (SVal.prod []) S_st2)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_1 SFN_12 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 12 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 0 2))) 12 ([(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))]) ([((SVal.ptr (pAddr))), ((SVal.prod [(SVal.u (size)), (SVal.u (al))]))]) 0 2 ((SVal.prod [])) (s2_c1) ((SOutcome.ok (SVal.prod []) S_st2)) (max 1 4) (findSBlk_1_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1]) (findSFn_12) (by rfl) (fun f' hf' => hc_c1 f' (by omega)) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, (((max 1 4) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_1 hInX 0 (sInX) = ((SOutcome.ok (SVal.prod []) S_st2)) :=
    schain_call_pure_ok_u cfg S_PROG SFN_1 SFN_11 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 11 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1))) 11 ([(SRV.sRead (P.mk (SRoot.loc 4) []))]) ([((SVal.ptr (pAddr)))]) 3 1 (((SVal.ptr (pAddr)))) (S_st0) ((SOutcome.ok (SVal.prod []) S_st2)) ((max 1 4) + 1) (findSBlk_1_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2]) (findSFn_11) (by rfl) (pureLeaf_11 ((SVal.ptr (pAddr))) S_st0) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st2), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem dealloc_std_chain (cfg : SConfig) (s : SState)
    (pAddr size al : Nat)
    (hffi_dealloc : ∀ (s_in : SState), ∃ s_out, cfg.ffi 20 [SVal.ptr pAddr, SVal.u size, SVal.u al] s_in = .cRet (SVal.prod []) s_out) :
    ∃ s_fin, (∀ f, (10) ≤ f → sevalFn cfg S_PROG f 1 s [SVal.ptr pAddr, SVal.prod [SVal.u size, SVal.u al]] = ((SOutcome.ok (SVal.prod []) s_fin))) ∧
      ((s_fin.calls = s.calls ++ [(20, [SVal.ptr pAddr, SVal.u size, SVal.u al])])) := by
  obtain ⟨s_fin0, hB_top, hpost0⟩ := sfn_dealloc_blocks (cfg := cfg) (hInX := s.nextH) (sInX := { s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.ptr pAddr, SVal.prod [SVal.u size, SVal.u al]] }) (pAddr := pAddr) (size := size) (al := al) (hh := (by simp (zetaDelta := true) <;> omega)) (hl1 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hl2 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hffi_dealloc := hffi_dealloc)
  refine ⟨s_fin0, ?_, ?_⟩
  · intro f hf
    have hblk : sevalBlocks cfg S_PROG f SFN_1 s.nextH 0 ({ s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.ptr pAddr, SVal.prod [SVal.u size, SVal.u al]] }) = ((SOutcome.ok (SVal.prod []) s_fin0)) := hB_top f (by omega)
    exact sevalFn_eq_of_blocks cfg S_PROG SFN_1 1 f s [SVal.ptr pAddr, SVal.prod [SVal.u size, SVal.u al]] ((SOutcome.ok (SVal.prod []) s_fin0)) findSFn_1 hblk
  · exact hpost0


theorem bs_ag_al_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))]))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1]


theorem bs_ag_al_1 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 4) ≠ (locKey h 1)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 4) = some ((SVal.ptr ((locKey h 1)))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr ((locKey h 1)))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRef (P.mk (SRoot.loc 1) [])) = some (SVal.ptr ((locKey h 1))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr ((locKey h 1)))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr ((locKey h 1)))) })) :=
      sevalStmts_cons_assign cfg h 4 (SRV.sRef (P.mk (SRoot.loc 1) [])) ([]) (s) (SVal.ptr ((locKey h 1))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr ((locKey h 1)))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr ((locKey h 1)))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hside0]


theorem bs_ag_al_2 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 6) ≠ (locKey h 1)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 6) = some ((SVal.ptr ((locKey h 1)))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 6) (SVal.ptr ((locKey h 1)))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRef (P.mk (SRoot.loc 1) [])) = some (SVal.ptr ((locKey h 1))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some (({ s with mem := (sset s.mem (locKey h 6) (SVal.ptr ((locKey h 1)))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 6) (SVal.ptr ((locKey h 1)))) })) :=
      sevalStmts_cons_assign cfg h 6 (SRV.sRef (P.mk (SRoot.loc 1) [])) ([]) (s) (SVal.ptr ((locKey h 1))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 6) (SVal.ptr ((locKey h 1)))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 6) (SVal.ptr ((locKey h 1)))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hside0]


theorem bs_ag_al_3 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.u (size))))
    (hl5 : slookup s.mem (locKey h 5) = some ((SVal.u (al)))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 3) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 5) = some ((SVal.u (al))) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl3, hl5]


theorem bs_ag_al_4 (rvAlloc : SVal) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some (rvAlloc)) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some (rvAlloc) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_alloc_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat) (rvShim rvAlloc : SVal)
    (hh : hInX < sInX.nextH)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.prod [SVal.u size, SVal.u al]))
    (hffi_shim : ∀ (s_in : SState), ∃ s_out, cfg.ffi 7 [] s_in = .cRet rvShim s_out ∧ s_out.mem = s_in.mem ∧ s_out.nextH = s_in.nextH ∧ s_out.calls = s_in.calls)
    (hffi_alloc : ∀ (s_in : SState), ∃ s_out, cfg.ffi 10 [SVal.u size, SVal.u al] s_in = .cRet rvAlloc s_out) :
    ∃ s_fin, (∀ f, ((((max ((max (1 + 1) 1) + 1) 1) + 1) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 0 (sInX) = ((SOutcome.ok rvAlloc s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(7, []), (10, [SVal.u size, SVal.u al])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_ag_al_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1)
  obtain ⟨hp0_0, hp0_1⟩ := hP0
  obtain ⟨s2_sh, hffi_sh, hmem_sh, hnh_sh, hcalls_sh⟩ := hffi_shim ({ S_st0 with calls := (S_st0).calls ++ [(7, [])] })
  let S_next0 : SState := { s2_sh with calls := (S_st0).calls ++ [(7, [])], mem := sset (s2_sh).mem (locKey hInX 2) rvShim }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_ag_al_1 (cfg := cfg) (h := hInX) (s := S_next0) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hh, hmem_sh, hnh_sh, hp0_1, S_next0])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  obtain ⟨s2_c1, hB_c1⟩ := sfn_size_blocks (cfg := cfg) (hInX := (S_st1).nextH) (sInX := { S_st1 with nextH := (S_st1).nextH + 1, mem := initSArgs (S_st1).mem (locKey (S_st1).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hh, hmem_sh, hnh_sh, hp0_1, hp1_2, S_next0])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hh, hmem_sh, hnh_sh, hp0_1, hp1_2, S_next0]))
  have hc_c1 := (hB_c1).1
  have heq_c1 := (hB_c1).2
  let S_next1 : SState := { s2_c1 with mem := sset (s2_c1).mem (locKey hInX 3) (SVal.u size) }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_ag_al_2 (cfg := cfg) (h := hInX) (s := S_next1) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hh, hmem_sh, hnh_sh, heq_c1, hp0_1, hp1_2, S_next0, S_next1])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp2_0, hp2_1, hp2_2⟩ := hP2
  obtain ⟨s2_c2, hB_c2⟩ := sfn_alignment_blocks (cfg := cfg) (hInX := (S_st2).nextH) (sInX := { S_st2 with nextH := (S_st2).nextH + 1, mem := initSArgs (S_st2).mem (locKey (S_st2).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hp2_0, hp2_1, hh, hmem_sh, hnh_sh, heq_c1, hp0_1, hp1_2, hp2_2, S_next0, S_next1])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hp2_0, hp2_1, hh, hmem_sh, hnh_sh, heq_c1, hp0_1, hp1_2, hp2_2, S_next0, S_next1]))
  have hc_c2 := (hB_c2).1
  have heq_c2 := (hB_c2).2
  let S_next2 : SState := { s2_c2 with mem := sset (s2_c2).mem (locKey hInX 5) (SVal.u al) }
  obtain ⟨S_st3, hs3, hP3⟩ := bs_ag_al_3 (cfg := cfg) (h := hInX) (s := S_next2) (size := size) (al := al) (hl3 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hp2_0, hp2_1, hh, hmem_sh, hnh_sh, heq_c1, heq_c2, hp0_1, hp1_2, hp2_2, S_next0, S_next1, S_next2])) (hl5 := (by simp (zetaDelta := true) [S_next2, slookup_sset_self]))
  obtain ⟨hp3_0, hp3_1, hp3_2⟩ := hP3
  obtain ⟨s2_a10, hffi_a10⟩ := hffi_alloc ({ S_st3 with calls := (S_st3).calls ++ [(10, [((SVal.u (size))), ((SVal.u (al)))])] })
  let S_next3 : SState := { s2_a10 with calls := (S_st3).calls ++ [(10, [((SVal.u (size))), ((SVal.u (al)))])], mem := sset (s2_a10).mem (locKey hInX 0) rvAlloc }
  obtain ⟨S_st4, hs4, hP4⟩ := bs_ag_al_4 (cfg := cfg) (h := hInX) (s := S_next3) (rvAlloc := rvAlloc) (hl0 := (by simp (zetaDelta := true) [S_next3, slookup_sset_self]))
  obtain ⟨hp4_0, hp4_1⟩ := hP4
  have hch_4 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 4 (S_next3) = ((SOutcome.ok rvAlloc S_st4)) :=
    schain_ret_u cfg S_PROG SFN_0 hInX (S_next3) 4 (S_st4) ((Blk.mk 4 [] STm.sRet)) rvAlloc (findSBlk_0_4) hs4 (by rfl) hp4_0
  have hch_3 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 3 (S_next2) = ((SOutcome.ok rvAlloc S_st4)) :=
    schain_call_ext_ret_u cfg S_PROG SFN_0 SFN_10 hInX (S_next2) 3 (S_st3) ((Blk.mk 3 [] (STm.sCallFn 10 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 0 4))) 10 ([(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))]) ([((SVal.u (size))), ((SVal.u (al)))]) 0 4 (rvAlloc) (s2_a10) ((SOutcome.ok rvAlloc S_st4)) 1 (findSBlk_0_3) hs3 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1]) (findSFn_10) (by rfl) hffi_a10 (fun f' hf' => hch_4 f' (by omega))
  have hch_2 : ∀ f, ((max (1 + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 2 (S_next1) = ((SOutcome.ok rvAlloc S_st4)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_0 SFN_9 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 9 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 5 3))) 9 ([(SRV.sRead (P.mk (SRoot.loc 6) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 5 3 ((SVal.u al)) (s2_c2) ((SOutcome.ok rvAlloc S_st4)) (max (1 + 1) 1) (findSBlk_0_2) hs2 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp1_0, hp1_1, hp2_0, hp2_1]) (findSFn_9) (by rfl) (fun f' hf' => hc_c2 f' (by omega)) (fun f' hf' => hch_3 f' (by omega))
  have hch_1 : ∀ f, ((max ((max (1 + 1) 1) + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 1 (S_next0) = ((SOutcome.ok rvAlloc S_st4)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_0 SFN_8 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 2))) 8 ([(SRV.sRead (P.mk (SRoot.loc 4) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 3 2 ((SVal.u size)) (s2_c1) ((SOutcome.ok rvAlloc S_st4)) (max ((max (1 + 1) 1) + 1) 1) (findSBlk_0_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp1_0, hp1_1]) (findSFn_8) (by rfl) (fun f' hf' => hc_c1 f' (by omega)) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, (((max ((max (1 + 1) 1) + 1) 1) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 0 (sInX) = ((SOutcome.ok rvAlloc S_st4)) :=
    schain_call_ext_ret_u cfg S_PROG SFN_0 SFN_7 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [] (STm.sCallFn 7 [] 2 1))) 7 ([]) ([]) 2 1 (rvShim) (s2_sh) ((SOutcome.ok rvAlloc S_st4)) ((max ((max (1 + 1) 1) + 1) 1) + 1) (findSBlk_0_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0]) (findSFn_7) (by rfl) hffi_sh (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st4), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem alloc_std_chain (cfg : SConfig) (s : SState)
    (size al : Nat)
    (rvShim rvAlloc : SVal)
    (hffi_shim : ∀ (s_in : SState), ∃ s_out, cfg.ffi 7 [] s_in = .cRet rvShim s_out ∧ s_out.mem = s_in.mem ∧ s_out.nextH = s_in.nextH ∧ s_out.calls = s_in.calls)
    (hffi_alloc : ∀ (s_in : SState), ∃ s_out, cfg.ffi 10 [SVal.u size, SVal.u al] s_in = .cRet rvAlloc s_out) :
    ∃ s_fin, (∀ f, (9) ≤ f → sevalFn cfg S_PROG f 0 s [(SVal.prod [SVal.u size, SVal.u al])] = ((SOutcome.ok rvAlloc s_fin))) ∧
      ((s_fin.calls = s.calls ++ [(7, []), (10, [SVal.u size, SVal.u al])])) := by
  obtain ⟨s_fin0, hB_top, hpost0⟩ := sfn_alloc_blocks (cfg := cfg) (hInX := s.nextH) (sInX := { s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [(SVal.prod [SVal.u size, SVal.u al])] }) (size := size) (al := al) (rvShim := rvShim) (rvAlloc := rvAlloc) (hh := (by simp (zetaDelta := true) <;> omega)) (hl1 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hffi_shim := hffi_shim) (hffi_alloc := hffi_alloc)
  refine ⟨s_fin0, ?_, ?_⟩
  · intro f hf
    have hblk : sevalBlocks cfg S_PROG f SFN_0 s.nextH 0 ({ s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [(SVal.prod [SVal.u size, SVal.u al])] }) = ((SOutcome.ok rvAlloc s_fin0)) := hB_top f (by omega)
    exact sevalFn_eq_of_blocks cfg S_PROG SFN_0 0 f s [(SVal.prod [SVal.u size, SVal.u al])] ((SOutcome.ok rvAlloc s_fin0)) findSFn_0 hblk
  · exact hpost0


end StdChain
end MirAlloc
