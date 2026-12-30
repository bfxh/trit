import MirAllocStdChainPm

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain
theorem bs_ex_al_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))]))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1]


theorem bs_ex_al_1 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_ex_al_2 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_ex_al_3 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_ex_al_4 (b_ex3 : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.ptr b_ex3))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.ptr b_ex3)) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_alloc_ex_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat)
    (hh : hInX < sInX.nextH)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.prod [SVal.u size, SVal.u al]))
    (hffi_shim : ∀ (s_in : SState), ∃ s_out, cfg.ffi 7 [] s_in = .cRet (SVal.u 1) s_out ∧ s_out.mem = s_in.mem ∧ s_out.nextH = s_in.nextH ∧ s_out.calls = s_in.calls)
    (hffi_alloc : ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 10 [SVal.u size, SVal.u al] s_in = .cRet (SVal.ptr b) s_out) :
    ∃ bOut, ∃ s_fin, (∀ f, ((((max ((max (1 + 1) 1) + 1) 1) + 1) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr bOut) s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(7, []), (10, [SVal.u size, SVal.u al])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_ex_al_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1)
  obtain ⟨hp0_0, hp0_1⟩ := hP0
  obtain ⟨s2_sh, hffi_sh, hmem_sh, hnh_sh, hcalls_sh⟩ := hffi_shim ({ S_st0 with calls := (S_st0).calls ++ [(7, [])] })
  let S_next0 : SState := { s2_sh with calls := (S_st0).calls ++ [(7, [])], mem := sset (s2_sh).mem (locKey hInX 2) (SVal.u 1) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_ex_al_1 (cfg := cfg) (h := hInX) (s := S_next0) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hh, hmem_sh, hnh_sh, hp0_1, S_next0])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  obtain ⟨s2_c1, hB_c1⟩ := sfn_size_blocks (cfg := cfg) (hInX := (S_st1).nextH) (sInX := { S_st1 with nextH := (S_st1).nextH + 1, mem := initSArgs (S_st1).mem (locKey (S_st1).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hh, hmem_sh, hnh_sh, hp0_1, hp1_2, S_next0])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hh, hmem_sh, hnh_sh, hp0_1, hp1_2, S_next0]))
  have hc_c1 := (hB_c1).1
  have heq_c1 := (hB_c1).2
  let S_next1 : SState := { s2_c1 with mem := sset (s2_c1).mem (locKey hInX 3) (SVal.u size) }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_ex_al_2 (cfg := cfg) (h := hInX) (s := S_next1) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hh, hmem_sh, hnh_sh, heq_c1, hp0_1, hp1_2, S_next0, S_next1])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp2_0, hp2_1, hp2_2⟩ := hP2
  obtain ⟨s2_c2, hB_c2⟩ := sfn_alignment_blocks (cfg := cfg) (hInX := (S_st2).nextH) (sInX := { S_st2 with nextH := (S_st2).nextH + 1, mem := initSArgs (S_st2).mem (locKey (S_st2).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hp2_0, hp2_1, hh, hmem_sh, hnh_sh, heq_c1, hp0_1, hp1_2, hp2_2, S_next0, S_next1])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hp2_0, hp2_1, hh, hmem_sh, hnh_sh, heq_c1, hp0_1, hp1_2, hp2_2, S_next0, S_next1]))
  have hc_c2 := (hB_c2).1
  have heq_c2 := (hB_c2).2
  let S_next2 : SState := { s2_c2 with mem := sset (s2_c2).mem (locKey hInX 5) (SVal.u al) }
  obtain ⟨S_st3, hs3, hP3⟩ := bs_ex_al_3 (cfg := cfg) (h := hInX) (s := S_next2) (size := size) (al := al) (hl3 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp1_0, hp1_1, hp2_0, hp2_1, hh, hmem_sh, hnh_sh, heq_c1, heq_c2, hp0_1, hp1_2, hp2_2, S_next0, S_next1, S_next2])) (hl5 := (by simp (zetaDelta := true) [S_next2, slookup_sset_self]))
  obtain ⟨hp3_0, hp3_1, hp3_2⟩ := hP3
  obtain ⟨b_ex3, s2_a10, hffi_a10⟩ := hffi_alloc ({ S_st3 with calls := (S_st3).calls ++ [(10, [((SVal.u (size))), ((SVal.u (al)))])] })
  let S_next3 : SState := { s2_a10 with calls := (S_st3).calls ++ [(10, [((SVal.u (size))), ((SVal.u (al)))])], mem := sset (s2_a10).mem (locKey hInX 0) (SVal.ptr b_ex3) }
  obtain ⟨S_st4, hs4, hP4⟩ := bs_ex_al_4 (cfg := cfg) (h := hInX) (s := S_next3) (b_ex3 := b_ex3) (hl0 := (by simp (zetaDelta := true) [S_next3, slookup_sset_self]))
  obtain ⟨hp4_0, hp4_1⟩ := hP4
  have hch_4 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 4 (S_next3) = ((SOutcome.ok (SVal.ptr b_ex3) S_st4)) :=
    schain_ret_u cfg S_PROG SFN_0 hInX (S_next3) 4 (S_st4) ((Blk.mk 4 [] STm.sRet)) (SVal.ptr b_ex3) (findSBlk_0_4) hs4 (by rfl) hp4_0
  have hch_3 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 3 (S_next2) = ((SOutcome.ok (SVal.ptr b_ex3) S_st4)) :=
    schain_call_ext_ret_u cfg S_PROG SFN_0 SFN_10 hInX (S_next2) 3 (S_st3) ((Blk.mk 3 [] (STm.sCallFn 10 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 0 4))) 10 ([(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))]) ([((SVal.u (size))), ((SVal.u (al)))]) 0 4 ((SVal.ptr b_ex3)) (s2_a10) ((SOutcome.ok (SVal.ptr b_ex3) S_st4)) 1 (findSBlk_0_3) hs3 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1]) (findSFn_10) (by rfl) hffi_a10 (fun f' hf' => hch_4 f' (by omega))
  have hch_2 : ∀ f, ((max (1 + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 2 (S_next1) = ((SOutcome.ok (SVal.ptr b_ex3) S_st4)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_0 SFN_9 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 9 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 5 3))) 9 ([(SRV.sRead (P.mk (SRoot.loc 6) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 5 3 ((SVal.u al)) (s2_c2) ((SOutcome.ok (SVal.ptr b_ex3) S_st4)) (max (1 + 1) 1) (findSBlk_0_2) hs2 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp1_0, hp1_1, hp2_0, hp2_1]) (findSFn_9) (by rfl) (fun f' hf' => hc_c2 f' (by omega)) (fun f' hf' => hch_3 f' (by omega))
  have hch_1 : ∀ f, ((max ((max (1 + 1) 1) + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 1 (S_next0) = ((SOutcome.ok (SVal.ptr b_ex3) S_st4)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_0 SFN_8 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 2))) 8 ([(SRV.sRead (P.mk (SRoot.loc 4) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 3 2 ((SVal.u size)) (s2_c1) ((SOutcome.ok (SVal.ptr b_ex3) S_st4)) (max ((max (1 + 1) 1) + 1) 1) (findSBlk_0_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp1_0, hp1_1]) (findSFn_8) (by rfl) (fun f' hf' => hc_c1 f' (by omega)) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, (((max ((max (1 + 1) 1) + 1) 1) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_0 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr b_ex3) S_st4)) :=
    schain_call_ext_ret_u cfg S_PROG SFN_0 SFN_7 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [] (STm.sCallFn 7 [] 2 1))) 7 ([]) ([]) 2 1 ((SVal.u 1)) (s2_sh) ((SOutcome.ok (SVal.ptr b_ex3) S_st4)) ((max ((max (1 + 1) 1) + 1) 1) + 1) (findSBlk_0_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0]) (findSFn_7) (by rfl) hffi_sh (fun f' hf' => hch_1 f' (by omega))
  refine ⟨b_ex3, (S_st4), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem alloc_ex_std_chain (cfg : SConfig) (s : SState)
    (size al : Nat)
    (hffi_shim : ∀ (s_in : SState), ∃ s_out, cfg.ffi 7 [] s_in = .cRet (SVal.u 1) s_out ∧ s_out.mem = s_in.mem ∧ s_out.nextH = s_in.nextH ∧ s_out.calls = s_in.calls)
    (hffi_alloc : ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 10 [SVal.u size, SVal.u al] s_in = .cRet (SVal.ptr b) s_out) :
    ∃ bOut s_fin, (∀ f, (9) ≤ f → sevalFn cfg S_PROG f 0 s [(SVal.prod [SVal.u size, SVal.u al])] = ((SOutcome.ok (SVal.ptr bOut) s_fin))) ∧
      ((s_fin.calls = s.calls ++ [(7, []), (10, [SVal.u size, SVal.u al])])) := by
  obtain ⟨bOut0, s_fin0, hB_top, hpost0⟩ := sfn_alloc_ex_blocks (cfg := cfg) (hInX := s.nextH) (sInX := { s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [(SVal.prod [SVal.u size, SVal.u al])] }) (size := size) (al := al) (hh := (by simp (zetaDelta := true) <;> omega)) (hl1 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hffi_shim := hffi_shim) (hffi_alloc := hffi_alloc)
  refine ⟨bOut0, s_fin0, ?_, ?_⟩
  · intro f hf
    have hblk : sevalBlocks cfg S_PROG f SFN_0 s.nextH 0 ({ s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [(SVal.prod [SVal.u size, SVal.u al])] }) = ((SOutcome.ok (SVal.ptr bOut0) s_fin0)) := hB_top f (by omega)
    exact sevalFn_eq_of_blocks cfg S_PROG SFN_0 0 f s [(SVal.prod [SVal.u size, SVal.u al])] ((SOutcome.ok (SVal.ptr bOut0) s_fin0)) findSFn_0 hblk
  · exact hpost0


theorem bs_ex_um_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_ex_um_1 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.u (al))))
    (hside0 : (((locKey h 2) ≠ (locKey h 1))))
    (hl90 : al ≤ cfg.minAlign) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 2) = some ((SVal.b true)) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 2) (SVal.b ((decide (al ≤ cfg.minAlign))))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))) = some (SVal.b ((decide (al ≤ cfg.minAlign)))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl3, hside0, hl90]
  have hEval : sevalStmts cfg h [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] s = some (({ s with mem := (sset s.mem (locKey h 2) (SVal.b ((decide (al ≤ cfg.minAlign))))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 2) (SVal.b ((decide (al ≤ cfg.minAlign))))) })) :=
      sevalStmts_cons_assign cfg h 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))) ([]) (s) (SVal.b ((decide (al ≤ cfg.minAlign)))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 2) (SVal.b ((decide (al ≤ cfg.minAlign))))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 2) (SVal.b ((decide (al ≤ cfg.minAlign))))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl3, hside0, hl90, hl90]


theorem bs_ex_um_2 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 7) ≠ (locKey h 1)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 7) = some ((SVal.ptr ((locKey h 1)))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 7) (SVal.ptr ((locKey h 1)))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRef (P.mk (SRoot.loc 1) [])) = some (SVal.ptr ((locKey h 1))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some (({ s with mem := (sset s.mem (locKey h 7) (SVal.ptr ((locKey h 1)))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 7) (SVal.ptr ((locKey h 1)))) })) :=
      sevalStmts_cons_assign cfg h 7 (SRV.sRef (P.mk (SRoot.loc 1) [])) ([]) (s) (SVal.ptr ((locKey h 1))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 7) (SVal.ptr ((locKey h 1)))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 7) (SVal.ptr ((locKey h 1)))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hside0]


theorem bs_ex_um_3 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 9) ≠ (locKey h 1)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 9) = some ((SVal.ptr ((locKey h 1)))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 1)))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRef (P.mk (SRoot.loc 1) [])) = some (SVal.ptr ((locKey h 1))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some (({ s with mem := (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 1)))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 1)))) })) :=
      sevalStmts_cons_assign cfg h 9 (SRV.sRef (P.mk (SRoot.loc 1) [])) ([]) (s) (SVal.ptr ((locKey h 1))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 1)))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 1)))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hside0]


theorem bs_ex_um_4 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hl6 : slookup s.mem (locKey h 6) = some ((SVal.u (al))))
    (hl8 : slookup s.mem (locKey h 8) = some ((SVal.u (size))))
    (hside0 : (((locKey h 5) ≠ (locKey h 1))))
    (hl91 : al ≤ size) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 5 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 6) [])) (SRV.sRead (P.mk (SRoot.loc 8) []))))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 5) = some ((SVal.b true)) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 5) (SVal.b ((decide (al ≤ size))))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 6) [])) (SRV.sRead (P.mk (SRoot.loc 8) []))) = some (SVal.b ((decide (al ≤ size)))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl6, hl8, hside0, hl91]
  have hEval : sevalStmts cfg h [(SSt.sAssign 5 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 6) [])) (SRV.sRead (P.mk (SRoot.loc 8) []))))] s = some (({ s with mem := (sset s.mem (locKey h 5) (SVal.b ((decide (al ≤ size))))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 5 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 6) [])) (SRV.sRead (P.mk (SRoot.loc 8) []))))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 5) (SVal.b ((decide (al ≤ size))))) })) :=
      sevalStmts_cons_assign cfg h 5 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 6) [])) (SRV.sRead (P.mk (SRoot.loc 8) []))) ([]) (s) (SVal.b ((decide (al ≤ size)))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 5) (SVal.b ((decide (al ≤ size))))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 5) (SVal.b ((decide (al ≤ size))))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl6, hl8, hside0, hl91, hl91]


theorem bs_ex_um_5 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 12) ≠ (locKey h 1)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 12) = some ((SVal.ptr ((locKey h 1)))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 12) (SVal.ptr ((locKey h 1)))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRef (P.mk (SRoot.loc 1) [])) = some (SVal.ptr ((locKey h 1))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some (({ s with mem := (sset s.mem (locKey h 12) (SVal.ptr ((locKey h 1)))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 12) (SVal.ptr ((locKey h 1)))) })) :=
      sevalStmts_cons_assign cfg h 12 (SRV.sRef (P.mk (SRoot.loc 1) [])) ([]) (s) (SVal.ptr ((locKey h 1))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 12) (SVal.ptr ((locKey h 1)))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 12) (SVal.ptr ((locKey h 1)))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hside0]


theorem bs_ex_um_6 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl11 : slookup s.mem (locKey h 11) = some ((SVal.u (size)))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 11) = some ((SVal.u (size))) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl11]


theorem bs_ex_um_7 (b_ex6 : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl10 : slookup s.mem (locKey h 10) = some ((SVal.ptr b_ex6)))
    (hside0 : (((locKey h 0) ≠ (locKey h 10)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.ptr b_ex6)) ∧
      slookup s1.mem (locKey h 10) = some ((SVal.ptr b_ex6)) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 0) (SVal.ptr b_ex6)) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))) = some (SVal.ptr b_ex6) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl10, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] s = some (({ s with mem := (sset s.mem (locKey h 0) (SVal.ptr b_ex6)) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 0) (SVal.ptr b_ex6)) })) :=
      sevalStmts_cons_assign cfg h 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))) ([]) (s) (SVal.ptr b_ex6) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 0) (SVal.ptr b_ex6)) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 0) (SVal.ptr b_ex6)) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl10, hside0]


theorem bs_ex_um_16 (b_ex6 : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.ptr b_ex6))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.ptr b_ex6)) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_unix_alloc_malloc_ex_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat)
    (hh : hInX < sInX.nextH)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.prod [SVal.u size, SVal.u al]))
    (hl90 : al ≤ cfg.minAlign)
    (hl91 : al ≤ size)
    (hffi_malloc : ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 25 [SVal.u size] s_in = .cRet (SVal.ptr b) s_out) :
    ∃ bOut, ∃ s_fin, (∀ f, (((max (((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) + 1) 2) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr bOut) s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(25, [SVal.u size])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_ex_um_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2⟩ := hP0
  obtain ⟨s2_c0, hB_c0⟩ := sfn_align_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl90, hl91, hp0_2])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl90, hl91, hp0_2]))
  have hc_c0 := (hB_c0).1
  have heq_c0 := (hB_c0).2
  let S_next0 : SState := { s2_c0 with mem := sset (s2_c0).mem (locKey hInX 3) (SVal.u al) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_ex_um_1 (cfg := cfg) (h := hInX) (s := S_next0) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl90, hl91, heq_c0, hp0_2, S_next0])) (hl3 := (by simp (zetaDelta := true) [S_next0, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega)) (hl90 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl90, hl91, heq_c0, hp0_2, S_next0]))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  obtain ⟨S_st2, hs2, hP2⟩ := bs_ex_um_2 (cfg := cfg) (h := hInX) (s := S_st1) (size := size) (al := al) (hl1 := hp1_0) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp2_0, hp2_1, hp2_2⟩ := hP2
  obtain ⟨s2_c2, hB_c2⟩ := sfn_align_blocks (cfg := cfg) (hInX := (S_st2).nextH) (sInX := { S_st2 with nextH := (S_st2).nextH + 1, mem := initSArgs (S_st2).mem (locKey (S_st2).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hh, hl90, hl91, heq_c0, hp0_2, hp1_2, hp2_2, S_next0])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hh, hl90, hl91, heq_c0, hp0_2, hp1_2, hp2_2, S_next0]))
  have hc_c2 := (hB_c2).1
  have heq_c2 := (hB_c2).2
  let S_next2 : SState := { s2_c2 with mem := sset (s2_c2).mem (locKey hInX 6) (SVal.u al) }
  obtain ⟨S_st3, hs3, hP3⟩ := bs_ex_um_3 (cfg := cfg) (h := hInX) (s := S_next2) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hh, hl90, hl91, heq_c0, heq_c2, hp0_2, hp1_2, hp2_2, S_next0, S_next2])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp3_0, hp3_1, hp3_2⟩ := hP3
  obtain ⟨s2_c3, hB_c3⟩ := sfn_size_blocks (cfg := cfg) (hInX := (S_st3).nextH) (sInX := { S_st3 with nextH := (S_st3).nextH + 1, mem := initSArgs (S_st3).mem (locKey (S_st3).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hh, hl90, hl91, heq_c0, heq_c2, hp0_2, hp1_2, hp2_2, hp3_2, S_next0, S_next2])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hh, hl90, hl91, heq_c0, heq_c2, hp0_2, hp1_2, hp2_2, hp3_2, S_next0, S_next2]))
  have hc_c3 := (hB_c3).1
  have heq_c3 := (hB_c3).2
  let S_next3 : SState := { s2_c3 with mem := sset (s2_c3).mem (locKey hInX 8) (SVal.u size) }
  obtain ⟨S_st4, hs4, hP4⟩ := bs_ex_um_4 (cfg := cfg) (h := hInX) (s := S_next3) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hh, hl90, hl91, heq_c0, heq_c2, heq_c3, hp0_2, hp1_2, hp2_2, hp3_2, S_next0, S_next2, S_next3])) (hl6 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hh, hl90, hl91, heq_c0, heq_c2, heq_c3, hp0_2, hp1_2, hp2_2, hp3_2, S_next0, S_next2, S_next3])) (hl8 := (by simp (zetaDelta := true) [S_next3, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega)) (hl91 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hh, hl90, hl91, heq_c0, heq_c2, heq_c3, hp0_2, hp1_2, hp2_2, hp3_2, S_next0, S_next2, S_next3]))
  obtain ⟨hp4_0, hp4_1, hp4_2⟩ := hP4
  obtain ⟨S_st5, hs5, hP5⟩ := bs_ex_um_5 (cfg := cfg) (h := hInX) (s := S_st4) (size := size) (al := al) (hl1 := hp4_0) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp5_0, hp5_1, hp5_2⟩ := hP5
  obtain ⟨s2_c5, hB_c5⟩ := sfn_size_blocks (cfg := cfg) (hInX := (S_st5).nextH) (sInX := { S_st5 with nextH := (S_st5).nextH + 1, mem := initSArgs (S_st5).mem (locKey (S_st5).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hp4_0, hp4_1, hp5_0, hp5_1, hh, hl90, hl91, heq_c0, heq_c2, heq_c3, hp0_2, hp1_2, hp2_2, hp3_2, hp4_2, hp5_2, S_next0, S_next2, S_next3])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hp4_0, hp4_1, hp5_0, hp5_1, hh, hl90, hl91, heq_c0, heq_c2, heq_c3, hp0_2, hp1_2, hp2_2, hp3_2, hp4_2, hp5_2, S_next0, S_next2, S_next3]))
  have hc_c5 := (hB_c5).1
  have heq_c5 := (hB_c5).2
  let S_next5 : SState := { s2_c5 with mem := sset (s2_c5).mem (locKey hInX 11) (SVal.u size) }
  obtain ⟨S_st6, hs6, hP6⟩ := bs_ex_um_6 (cfg := cfg) (h := hInX) (s := S_next5) (size := size) (al := al) (hl11 := (by simp (zetaDelta := true) [S_next5, slookup_sset_self]))
  obtain ⟨hp6_0, hp6_1⟩ := hP6
  obtain ⟨b_ex6, s2_m25, hffi_m25⟩ := hffi_malloc ({ S_st6 with calls := (S_st6).calls ++ [(25, [((SVal.u (size)))])] })
  let S_next6 : SState := { s2_m25 with calls := (S_st6).calls ++ [(25, [((SVal.u (size)))])], mem := sset (s2_m25).mem (locKey hInX 10) (SVal.ptr b_ex6) }
  obtain ⟨S_st7, hs7, hP7⟩ := bs_ex_um_7 (cfg := cfg) (h := hInX) (s := S_next6) (b_ex6 := b_ex6) (hl10 := (by simp (zetaDelta := true) [S_next6, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp7_0, hp7_1, hp7_2⟩ := hP7
  obtain ⟨S_st8, hs8, hP8⟩ := bs_ex_um_16 (cfg := cfg) (h := hInX) (s := S_st7) (b_ex6 := b_ex6) (hl0 := hp7_0)
  obtain ⟨hp8_0, hp8_1⟩ := hP8
  have hch_8 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 16 (S_st7) = ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) :=
    schain_ret_u cfg S_PROG SFN_16 hInX (S_st7) 16 (S_st8) ((Blk.mk 16 [] STm.sRet)) (SVal.ptr b_ex6) (findSBlk_16_16) hs8 (by rfl) hp8_0
  have hch_7 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 7 (S_next6) = ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) :=
    schain_goto_u cfg S_PROG SFN_16 hInX (S_next6) 7 (S_st7) ((Blk.mk 7 [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] (STm.sGoto 16))) 16 ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) 1 (findSBlk_16_7) hs7 (by rfl) (fun f' hf' => hch_8 f' (by omega))
  have hch_6 : ∀ f, ((1 + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 6 (S_next5) = ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) :=
    schain_call_ext_ret_u cfg S_PROG SFN_16 SFN_25 hInX (S_next5) 6 (S_st6) ((Blk.mk 6 [] (STm.sCallFn 25 [(SRV.sRead (P.mk (SRoot.loc 11) []))] 10 7))) 25 ([(SRV.sRead (P.mk (SRoot.loc 11) []))]) ([((SVal.u (size)))]) 10 7 ((SVal.ptr b_ex6)) (s2_m25) ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) (1 + 1) (findSBlk_16_6) hs6 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hp4_0, hp4_1, hp5_0, hp5_1, hp6_0]) (findSFn_25) (by rfl) hffi_m25 (fun f' hf' => hch_7 f' (by omega))
  have hch_5 : ∀ f, ((max ((1 + 1) + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 5 (S_st4) = ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_16 SFN_8 hInX (S_st4) 5 (S_st5) ((Blk.mk 5 [(SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 12) []))] 11 6))) 8 ([(SRV.sRead (P.mk (SRoot.loc 12) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 11 6 ((SVal.u size)) (s2_c5) ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) (max ((1 + 1) + 1) 1) (findSBlk_16_5) hs5 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hp4_0, hp4_1, hp5_0, hp5_1]) (findSFn_8) (by rfl) (fun f' hf' => hc_c5 f' (by omega)) (fun f' hf' => hch_6 f' (by omega))
  have hch_4 : ∀ f, (((max ((1 + 1) + 1) 1) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 4 (S_next3) = ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) :=
    schain_switch_u cfg S_PROG SFN_16 hInX (S_next3) 4 (S_st4) ((Blk.mk 4 [(SSt.sAssign 5 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 6) [])) (SRV.sRead (P.mk (SRoot.loc 8) []))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 5) [])) [(0, 10)] 5))) ((SRV.sRead (P.mk (SRoot.loc 5) []))) ([(0, 10)]) 5 (SVal.b true) 1 5 ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) ((max ((1 + 1) + 1) 1) + 1) (findSBlk_16_4) hs4 (by rfl) (by simp [sevalRV, sreadPlace, hp4_1]) (by decide) (by decide) (fun f' hf' => hch_5 f' (by omega))
  have hch_3 : ∀ f, ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 3 (S_next2) = ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_16 SFN_8 hInX (S_next2) 3 (S_st3) ((Blk.mk 3 [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 9) []))] 8 4))) 8 ([(SRV.sRead (P.mk (SRoot.loc 9) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 8 4 ((SVal.u size)) (s2_c3) ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) (max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) (findSBlk_16_3) hs3 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1]) (findSFn_8) (by rfl) (fun f' hf' => hc_c3 f' (by omega)) (fun f' hf' => hch_4 f' (by omega))
  have hch_2 : ∀ f, ((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 2 (S_st1) = ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_16 SFN_21 hInX (S_st1) 2 (S_st2) ((Blk.mk 2 [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 7) []))] 6 3))) 21 ([(SRV.sRead (P.mk (SRoot.loc 7) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 6 3 ((SVal.u al)) (s2_c2) ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) (max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) (findSBlk_16_2) hs2 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1]) (findSFn_21) (by rfl) (fun f' hf' => hc_c2 f' (by omega)) (fun f' hf' => hch_3 f' (by omega))
  have hch_1 : ∀ f, (((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 1 (S_next0) = ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) :=
    schain_switch_u cfg S_PROG SFN_16 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 2) [])) [(0, 13)] 2))) ((SRV.sRead (P.mk (SRoot.loc 2) []))) ([(0, 13)]) 2 (SVal.b true) 1 2 ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) ((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) (findSBlk_16_1) hs1 (by rfl) (by simp [sevalRV, sreadPlace, hp1_1]) (by decide) (by decide) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((max (((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) + 1) 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_16 SFN_21 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1))) 21 ([(SRV.sRead (P.mk (SRoot.loc 4) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 3 1 ((SVal.u al)) (s2_c0) ((SOutcome.ok (SVal.ptr b_ex6) S_st8)) (max (((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) + 1) 2) (findSBlk_16_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1]) (findSFn_21) (by rfl) (fun f' hf' => hc_c0 f' (by omega)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨b_ex6, (S_st8), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem bs_ex_rm_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.u (size))))
    (hl2 : slookup s.mem (locKey h 2) = some ((SVal.u (al))))
    (hside0 : (((locKey h 4) ≠ (locKey h 2))))
    (hside1 : (((locKey h 4) ≠ (locKey h 1))))
    (hside2 : (((locKey h 5) ≠ (locKey h 1))))
    (hside3 : (((locKey h 5) ≠ (locKey h 4))))
    (hside4 : (((locKey h 4) ≠ (locKey h 5)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 4) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 5) = some ((SVal.u (al))) ∧
      s1 = ({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.u (size))) (locKey h 5) (SVal.u (al))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [])) = some (SVal.u (size)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 4) (SVal.u (size))) })) h (SRV.sRead (P.mk (SRoot.loc 2) [])) = some (SVal.u (al)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4]
  have hEval : sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] s = some (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.u (size))) (locKey h 5) (SVal.u (al))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] s = sevalStmts cfg h [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (({ s with mem := (sset s.mem (locKey h 4) (SVal.u (size))) })) :=
      sevalStmts_cons_assign cfg h 4 (SRV.sRead (P.mk (SRoot.loc 1) [])) ([(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))]) (s) (SVal.u (size)) he0
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.u (size))) (locKey h 5) (SVal.u (al))) })) :=
        sevalStmts_cons_assign cfg h 5 (SRV.sRead (P.mk (SRoot.loc 2) [])) ([]) (({ s with mem := (sset s.mem (locKey h 4) (SVal.u (size))) })) (SVal.u (al)) he1
      _ = some (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.u (size))) (locKey h 5) (SVal.u (al))) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.u (size))) (locKey h 5) (SVal.u (al))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl2, hside0, hside1, hside2, hside3, hside4]


theorem bs_ex_rm_1 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 6) ≠ (locKey h 3)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 3) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 6) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 6) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 3) [])) = some (SVal.prod [(SVal.u (size)), (SVal.u (al))]) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl3, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] s = some (({ s with mem := (sset s.mem (locKey h 6) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 6) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) :=
      sevalStmts_cons_assign cfg h 6 (SRV.sRead (P.mk (SRoot.loc 3) [])) ([]) (s) (SVal.prod [(SVal.u (size)), (SVal.u (al))]) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 6) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 6) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl3, hside0]


theorem bs_ex_rm_2 (b_ex1 : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.ptr b_ex1))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.ptr b_ex1)) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_rdl_alloc_malloc_ex_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat)
    (hh : hInX < sInX.nextH)
    (hub : cfg.ubChecks = false)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.u size))
    (hl2 : slookup sInX.mem (locKey hInX 2) = some (SVal.u al))
    (hl90 : al ≤ cfg.minAlign)
    (hl91 : al ≤ size)
    (hffi_malloc : ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 25 [SVal.u size] s_in = .cRet (SVal.ptr b) s_out) :
    ∃ bOut, ∃ s_fin, (∀ f, (((max ((max 1 9) + 1) 2) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr bOut) s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(25, [SVal.u size])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_ex_rm_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1) (hl2 := hl2) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega)) (hside3 := (by simp [locKey] <;> omega)) (hside4 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3⟩ := hP0
  obtain ⟨s2_c0, hB_c0⟩ := sfn_f15_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [((SVal.u (size))), ((SVal.u (al)))] }) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hh, hub, hl90, hl91, hp0_3])) (hl2 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hh, hub, hl90, hl91, hp0_3])) (hub := hub)
  have hc_c0 := (hB_c0).1
  have heq_c0 := (hB_c0).2
  let S_next0 : SState := { s2_c0 with mem := sset (s2_c0).mem (locKey hInX 3) (SVal.prod [SVal.u size, SVal.u al]) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_ex_rm_1 (cfg := cfg) (h := hInX) (s := S_next0) (size := size) (al := al) (hl3 := (by simp (zetaDelta := true) [S_next0, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  obtain ⟨b_ex1, s2_c1, hB_c1⟩ := sfn_unix_alloc_malloc_ex_blocks (cfg := cfg) (hInX := (S_st1).nextH) (sInX := { S_st1 with nextH := (S_st1).nextH + 1, mem := initSArgs (S_st1).mem (locKey (S_st1).nextH 0) 1 [((SVal.prod [(SVal.u (size)), (SVal.u (al))]))] }) (size := size) (al := al) (hh := (by simp (zetaDelta := true) <;> omega)) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1, hh, hub, hl90, hl91, heq_c0, hp0_3, hp1_2, S_next0])) (hl90 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1, hh, hub, hl90, hl91, heq_c0, hp0_3, hp1_2, S_next0])) (hl91 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1, hh, hub, hl90, hl91, heq_c0, hp0_3, hp1_2, S_next0])) (hffi_malloc := hffi_malloc)
  have hc_c1 := (hB_c1).1
  have heq_c1 := (hB_c1).2
  let S_next1 : SState := { s2_c1 with mem := sset (s2_c1).mem (locKey hInX 0) (SVal.ptr b_ex1) }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_ex_rm_2 (cfg := cfg) (h := hInX) (s := S_next1) (b_ex1 := b_ex1) (hl0 := (by simp (zetaDelta := true) [S_next1, slookup_sset_self]))
  obtain ⟨hp2_0, hp2_1⟩ := hP2
  have hch_2 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 2 (S_next1) = ((SOutcome.ok (SVal.ptr b_ex1) S_st2)) :=
    schain_ret_u cfg S_PROG SFN_3 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [] STm.sRet)) (SVal.ptr b_ex1) (findSBlk_3_2) hs2 (by rfl) hp2_0
  have hch_1 : ∀ f, ((max 1 9) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 1 (S_next0) = ((SOutcome.ok (SVal.ptr b_ex1) S_st2)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_3 SFN_16 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 16 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 0 2))) 16 ([(SRV.sRead (P.mk (SRoot.loc 6) []))]) ([((SVal.prod [(SVal.u (size)), (SVal.u (al))]))]) 0 2 ((SVal.ptr b_ex1)) (s2_c1) ((SOutcome.ok (SVal.ptr b_ex1) S_st2)) (max 1 9) (findSBlk_3_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1]) (findSFn_16) (by rfl) (fun f' hf' => hc_c1 f' (by omega)) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((max ((max 1 9) + 1) 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr b_ex1) S_st2)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_3 SFN_15 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 15 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 3 1))) 15 ([(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))]) ([((SVal.u (size))), ((SVal.u (al)))]) 3 1 ((SVal.prod [SVal.u size, SVal.u al])) (s2_c0) ((SOutcome.ok (SVal.ptr b_ex1) S_st2)) (max ((max 1 9) + 1) 2) (findSBlk_3_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2]) (findSFn_15) (by rfl) (fun f' hf' => hc_c0 f' (by omega)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨b_ex1, (S_st2), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem rdl_alloc_malloc_ex_std_chain (cfg : SConfig) (s : SState)
    (size al : Nat)
    (hub : cfg.ubChecks = false)
    (hl90 : al ≤ cfg.minAlign)
    (hl91 : al ≤ size)
    (hffi_malloc : ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 25 [SVal.u size] s_in = .cRet (SVal.ptr b) s_out) :
    ∃ bOut s_fin, (∀ f, (15) ≤ f → sevalFn cfg S_PROG f 3 s [SVal.u size, SVal.u al] = ((SOutcome.ok (SVal.ptr bOut) s_fin))) ∧
      ((s_fin.calls = s.calls ++ [(25, [SVal.u size])])) := by
  obtain ⟨bOut0, s_fin0, hB_top, hpost0⟩ := sfn_rdl_alloc_malloc_ex_blocks (cfg := cfg) (hInX := s.nextH) (sInX := { s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.u size, SVal.u al] }) (size := size) (al := al) (hh := (by simp (zetaDelta := true) <;> omega)) (hub := hub) (hl1 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hl2 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hl90 := hl90) (hl91 := hl91) (hffi_malloc := hffi_malloc)
  refine ⟨bOut0, s_fin0, ?_, ?_⟩
  · intro f hf
    have hblk : sevalBlocks cfg S_PROG f SFN_3 s.nextH 0 ({ s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.u size, SVal.u al] }) = ((SOutcome.ok (SVal.ptr bOut0) s_fin0)) := hB_top f (by omega)
    exact sevalFn_eq_of_blocks cfg S_PROG SFN_3 3 f s [SVal.u size, SVal.u al] ((SOutcome.ok (SVal.ptr bOut0) s_fin0)) findSFn_3 hblk
  · exact hpost0


theorem bs_ex_am_0 (cfg : SConfig) (h : Nat) (s : SState) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs]


theorem bs_ex_am_1 (layoutAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.ptr (layoutAddr)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] s = some s1 ∧
      (slookup s1.mem (locKey h 5) = some ((SVal.ptr ((layoutAddr)))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 5) (SVal.ptr ((layoutAddr)))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])) = some (SVal.ptr ((layoutAddr))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1]
  have hEval : sevalStmts cfg h [(SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] s = some (({ s with mem := (sset s.mem (locKey h 5) (SVal.ptr ((layoutAddr)))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 5) (SVal.ptr ((layoutAddr)))) })) :=
      sevalStmts_cons_assign cfg h 5 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])) ([]) (s) (SVal.ptr ((layoutAddr))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 5) (SVal.ptr ((layoutAddr)))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 5) (SVal.ptr ((layoutAddr)))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1]


theorem bs_ex_am_2 (cfg : SConfig) (h : Nat) (s : SState) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs]


theorem bs_ex_am_3 (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl4 : slookup s.mem (locKey h 4) = some ((SVal.u (al))))
    (hl6 : slookup s.mem (locKey h 6) = some ((SVal.u cfg.sizeOfUsize))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 4) = some ((SVal.u (al))) ∧
      slookup s1.mem (locKey h 6) = some ((SVal.u cfg.sizeOfUsize)) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl4, hl6]


theorem bs_ex_am_4 (layoutAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.ptr (layoutAddr))))
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.u (Nat.max al cfg.sizeOfUsize))))
    (hside0 : (((locKey h 8) ≠ (locKey h 3))))
    (hside1 : (((locKey h 9) ≠ (locKey h 3))))
    (hside2 : (((locKey h 10) ≠ (locKey h 1))))
    (hside3 : (((locKey h 8) ≠ (locKey h 1))))
    (hside4 : (((locKey h 9) ≠ (locKey h 1))))
    (hside5 : (((locKey h 9) ≠ (locKey h 8))))
    (hside6 : (((locKey h 10) ≠ (locKey h 8))))
    (hside7 : (((locKey h 12) ≠ (locKey h 8))))
    (hside8 : (((locKey h 9) ≠ (locKey h 10))))
    (hside9 : (((locKey h 8) ≠ (locKey h 10))))
    (hside10 : (((locKey h 12) ≠ (locKey h 10))))
    (hside11 : (((locKey h 9) ≠ (locKey h 12))))
    (hside12 : (((locKey h 8) ≠ (locKey h 12))))
    (hside13 : (((locKey h 10) ≠ (locKey h 12)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sRaw (P.mk (SRoot.loc 9) [SStep.deref]))), (SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] s = some s1 ∧
      (slookup s1.mem (locKey h 8) = some ((SVal.ptr (((locKey h 2))))) ∧
      slookup s1.mem (locKey h 10) = some ((SVal.u (Nat.max al cfg.sizeOfUsize))) ∧
      slookup s1.mem (locKey h 12) = some ((SVal.ptr ((layoutAddr)))) ∧
      s1 = ({ s with mem := (sset (sset (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) (locKey h 10) (SVal.u (Nat.max al cfg.sizeOfUsize))) (locKey h 12) (SVal.ptr ((layoutAddr)))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRef (P.mk (SRoot.loc 2) [])) = some (SVal.ptr ((locKey h 2))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl3, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11, hside12, hside13]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) })) h (SRV.sRaw (P.mk (SRoot.loc 9) [SStep.deref])) = some (SVal.ptr (((locKey h 2)))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl3, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11, hside12, hside13]
  have he2 : sevalRV cfg (({ s with mem := (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) })) h (SRV.sRead (P.mk (SRoot.loc 3) [])) = some (SVal.u (Nat.max al cfg.sizeOfUsize)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl3, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11, hside12, hside13]
  have he3 : sevalRV cfg (({ s with mem := (sset (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) (locKey h 10) (SVal.u (Nat.max al cfg.sizeOfUsize))) })) h (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])) = some (SVal.ptr ((layoutAddr))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl3, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11, hside12, hside13]
  have hEval : sevalStmts cfg h [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sRaw (P.mk (SRoot.loc 9) [SStep.deref]))), (SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] s = some (({ s with mem := (sset (sset (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) (locKey h 10) (SVal.u (Nat.max al cfg.sizeOfUsize))) (locKey h 12) (SVal.ptr ((layoutAddr)))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sRaw (P.mk (SRoot.loc 9) [SStep.deref]))), (SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] s = sevalStmts cfg h [(SSt.sAssign 8 (SRV.sRaw (P.mk (SRoot.loc 9) [SStep.deref]))), (SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] (({ s with mem := (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) })) :=
      sevalStmts_cons_assign cfg h 9 (SRV.sRef (P.mk (SRoot.loc 2) [])) ([(SSt.sAssign 8 (SRV.sRaw (P.mk (SRoot.loc 9) [SStep.deref]))), (SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))]) (s) (SVal.ptr ((locKey h 2))) he0
      _ = sevalStmts cfg h [(SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] (({ s with mem := (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) })) :=
        sevalStmts_cons_assign cfg h 8 (SRV.sRaw (P.mk (SRoot.loc 9) [SStep.deref])) ([(SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))]) (({ s with mem := (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) })) (SVal.ptr (((locKey h 2)))) he1
      _ = sevalStmts cfg h [(SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] (({ s with mem := (sset (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) (locKey h 10) (SVal.u (Nat.max al cfg.sizeOfUsize))) })) :=
        sevalStmts_cons_assign cfg h 10 (SRV.sRead (P.mk (SRoot.loc 3) [])) ([(SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))]) (({ s with mem := (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) })) (SVal.u (Nat.max al cfg.sizeOfUsize)) he2
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) (locKey h 10) (SVal.u (Nat.max al cfg.sizeOfUsize))) (locKey h 12) (SVal.ptr ((layoutAddr)))) })) :=
        sevalStmts_cons_assign cfg h 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])) ([]) (({ s with mem := (sset (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) (locKey h 10) (SVal.u (Nat.max al cfg.sizeOfUsize))) })) (SVal.ptr ((layoutAddr))) he3
      _ = some (({ s with mem := (sset (sset (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) (locKey h 10) (SVal.u (Nat.max al cfg.sizeOfUsize))) (locKey h 12) (SVal.ptr ((layoutAddr)))) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset (sset (sset s.mem (locKey h 9) (SVal.ptr ((locKey h 2)))) (locKey h 8) (SVal.ptr (((locKey h 2))))) (locKey h 10) (SVal.u (Nat.max al cfg.sizeOfUsize))) (locKey h 12) (SVal.ptr ((layoutAddr)))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl3, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11, hside12, hside13]


theorem bs_ex_am_5 (layoutAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl8 : slookup s.mem (locKey h 8) = some ((SVal.ptr (locKey h 2))))
    (hl10 : slookup s.mem (locKey h 10) = some ((SVal.u (Nat.max al cfg.sizeOfUsize))))
    (hl11 : slookup s.mem (locKey h 11) = some ((SVal.u (size)))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 8) = some ((SVal.ptr (locKey h 2))) ∧
      slookup s1.mem (locKey h 10) = some ((SVal.u (Nat.max al cfg.sizeOfUsize))) ∧
      slookup s1.mem (locKey h 11) = some ((SVal.u (size))) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl8, hl10, hl11]


theorem bs_ex_am_6 (cfg : SConfig) (h : Nat) (s : SState)
    (hl7 : slookup s.mem (locKey h 7) = some ((SVal.u (0))))
    (hside0 : (((locKey h 14) ≠ (locKey h 13)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 14 (SRV.sRead (P.mk (SRoot.loc 7) []))), (SSt.sAssign 13 (SRV.sBin SBin.sNe (SRV.sRead (P.mk (SRoot.loc 14) [])) (SRV.sConst (SConst.cU 0))))] s = some s1 ∧
      (slookup s1.mem (locKey h 13) = some ((SVal.b false)) ∧
      s1 = ({ s with mem := (sset (sset s.mem (locKey h 14) (SVal.u (0))) (locKey h 13) (SVal.b ((decide (0 ≠ 0))))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 7) [])) = some (SVal.u (0)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl7, hside0]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 14) (SVal.u (0))) })) h (SRV.sBin SBin.sNe (SRV.sRead (P.mk (SRoot.loc 14) [])) (SRV.sConst (SConst.cU 0))) = some (SVal.b ((decide (0 ≠ 0)))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl7, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 14 (SRV.sRead (P.mk (SRoot.loc 7) []))), (SSt.sAssign 13 (SRV.sBin SBin.sNe (SRV.sRead (P.mk (SRoot.loc 14) [])) (SRV.sConst (SConst.cU 0))))] s = some (({ s with mem := (sset (sset s.mem (locKey h 14) (SVal.u (0))) (locKey h 13) (SVal.b ((decide (0 ≠ 0))))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 14 (SRV.sRead (P.mk (SRoot.loc 7) []))), (SSt.sAssign 13 (SRV.sBin SBin.sNe (SRV.sRead (P.mk (SRoot.loc 14) [])) (SRV.sConst (SConst.cU 0))))] s = sevalStmts cfg h [(SSt.sAssign 13 (SRV.sBin SBin.sNe (SRV.sRead (P.mk (SRoot.loc 14) [])) (SRV.sConst (SConst.cU 0))))] (({ s with mem := (sset s.mem (locKey h 14) (SVal.u (0))) })) :=
      sevalStmts_cons_assign cfg h 14 (SRV.sRead (P.mk (SRoot.loc 7) [])) ([(SSt.sAssign 13 (SRV.sBin SBin.sNe (SRV.sRead (P.mk (SRoot.loc 14) [])) (SRV.sConst (SConst.cU 0))))]) (s) (SVal.u (0)) he0
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset s.mem (locKey h 14) (SVal.u (0))) (locKey h 13) (SVal.b ((decide (0 ≠ 0))))) })) :=
        sevalStmts_cons_assign cfg h 13 (SRV.sBin SBin.sNe (SRV.sRead (P.mk (SRoot.loc 14) [])) (SRV.sConst (SConst.cU 0))) ([]) (({ s with mem := (sset s.mem (locKey h 14) (SVal.u (0))) })) (SVal.b ((decide (0 ≠ 0)))) he1
      _ = some (({ s with mem := (sset (sset s.mem (locKey h 14) (SVal.u (0))) (locKey h 13) (SVal.b ((decide (0 ≠ 0))))) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset s.mem (locKey h 14) (SVal.u (0))) (locKey h 13) (SVal.b ((decide (0 ≠ 0))))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl7, hside0]


theorem bs_ex_am_9 (b_ex5 : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl2 : slookup s.mem (locKey h 2) = some ((SVal.ptr b_ex5)))
    (hside0 : (((locKey h 15) ≠ (locKey h 0)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 15 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 15) []))))] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.ptr b_ex5)) ∧
      s1 = ({ s with mem := (sset (sset s.mem (locKey h 15) (SVal.ptr b_ex5)) (locKey h 0) (SVal.ptr b_ex5)) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 2) [])) = some (SVal.ptr b_ex5) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl2, hside0]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 15) (SVal.ptr b_ex5)) })) h (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 15) []))) = some (SVal.ptr b_ex5) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl2, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 15 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 15) []))))] s = some (({ s with mem := (sset (sset s.mem (locKey h 15) (SVal.ptr b_ex5)) (locKey h 0) (SVal.ptr b_ex5)) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 15 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 15) []))))] s = sevalStmts cfg h [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 15) []))))] (({ s with mem := (sset s.mem (locKey h 15) (SVal.ptr b_ex5)) })) :=
      sevalStmts_cons_assign cfg h 15 (SRV.sRead (P.mk (SRoot.loc 2) [])) ([(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 15) []))))]) (s) (SVal.ptr b_ex5) he0
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset s.mem (locKey h 15) (SVal.ptr b_ex5)) (locKey h 0) (SVal.ptr b_ex5)) })) :=
        sevalStmts_cons_assign cfg h 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 15) []))) ([]) (({ s with mem := (sset s.mem (locKey h 15) (SVal.ptr b_ex5)) })) (SVal.ptr b_ex5) he1
      _ = some (({ s with mem := (sset (sset s.mem (locKey h 15) (SVal.ptr b_ex5)) (locKey h 0) (SVal.ptr b_ex5)) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset s.mem (locKey h 15) (SVal.ptr b_ex5)) (locKey h 0) (SVal.ptr b_ex5)) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl2, hside0]


theorem bs_ex_am_10 (b_ex5 : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.ptr b_ex5))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.ptr b_ex5)) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_aligned_malloc_ex_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (layoutAddr size al : Nat)
    (hh : hInX < sInX.nextH)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.ptr layoutAddr))
    (hmL : slookup sInX.mem layoutAddr = some (SVal.prod [SVal.u size, SVal.u al]))
    (hl90 : layoutAddr < hInX * 256)
    (hffi_pm : ∀ (outA : Nat) (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 44 [SVal.ptr outA, SVal.u (Nat.max al cfg.sizeOfUsize), SVal.u size] s_in = .cRet (SVal.u 0) s_out ∧ slookup s_out.mem outA = some (SVal.ptr b)) :
    ∃ bOut, ∃ s_fin, (∀ f, (((max ((max ((max (((max (((1 + 1) + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) 3) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_24 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr bOut) s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(44, [((SVal.ptr (locKey hInX 2))), ((SVal.u (Nat.max al cfg.sizeOfUsize))), ((SVal.u (size)))])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_ex_am_0 (cfg := cfg) (h := hInX) (s := sInX)
  have hp0_0 := hP0
  obtain ⟨s2_c0, hB_c0⟩ := sfn_null_mut_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [] })
  have hc_c0 := (hB_c0).1
  have heq_c0 := (hB_c0).2
  let S_next0 : SState := { s2_c0 with mem := sset (s2_c0).mem (locKey hInX 2) (SVal.ptr 0) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_ex_am_1 (cfg := cfg) (h := hInX) (s := S_next0) (layoutAddr := layoutAddr) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hh, hmL, hl90, heq_c0, hp0_0, S_next0]))
  obtain ⟨hp1_0, hp1_1⟩ := hP1
  obtain ⟨s2_c1, hB_c1⟩ := sfn_align_blocks (cfg := cfg) (hInX := (S_st1).nextH) (sInX := { S_st1 with nextH := (S_st1).nextH + 1, mem := initSArgs (S_st1).mem (locKey (S_st1).nextH 0) 1 [((SVal.ptr ((layoutAddr))))] }) (layoutAddr := (layoutAddr)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp1_0, hh, hmL, hl90, heq_c0, hp0_0, hp1_1, S_next0])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp1_0, hh, hmL, hl90, heq_c0, hp0_0, hp1_1, S_next0]))
  have hc_c1 := (hB_c1).1
  have heq_c1 := (hB_c1).2
  let S_next1 : SState := { s2_c1 with mem := sset (s2_c1).mem (locKey hInX 4) (SVal.u al) }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_ex_am_2 (cfg := cfg) (h := hInX) (s := S_next1)
  have hp2_0 := hP2
  obtain ⟨s2_c2, hB_c2⟩ := sfn_size_of_blocks (cfg := cfg) (hInX := (S_st2).nextH) (sInX := { S_st2 with nextH := (S_st2).nextH + 1, mem := initSArgs (S_st2).mem (locKey (S_st2).nextH 0) 1 [] })
  have hc_c2 := (hB_c2).1
  have heq_c2 := (hB_c2).2
  let S_next2 : SState := { s2_c2 with mem := sset (s2_c2).mem (locKey hInX 6) (SVal.u cfg.sizeOfUsize) }
  obtain ⟨S_st3, hs3, hP3⟩ := bs_ex_am_3 (cfg := cfg) (h := hInX) (s := S_next2) (al := al) (hl4 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp1_0, hh, hmL, hl90, heq_c0, heq_c1, heq_c2, hp0_0, hp1_1, hp2_0, S_next0, S_next1, S_next2])) (hl6 := (by simp (zetaDelta := true) [S_next2, slookup_sset_self]))
  obtain ⟨hp3_0, hp3_1, hp3_2⟩ := hP3
  let S_next3 : SState := { S_st3 with mem := sset (S_st3).mem (locKey hInX 3) (SVal.u (Nat.max al cfg.sizeOfUsize)) }
  obtain ⟨S_st4, hs4, hP4⟩ := bs_ex_am_4 (cfg := cfg) (h := hInX) (s := S_next3) (layoutAddr := layoutAddr) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp1_0, hp3_0, hp3_1, hh, hmL, hl90, heq_c0, heq_c1, heq_c2, hp0_0, hp1_1, hp2_0, hp3_2, S_next0, S_next1, S_next2, S_next3])) (hl3 := (by simp (zetaDelta := true) [S_next3, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega)) (hside3 := (by simp [locKey] <;> omega)) (hside4 := (by simp [locKey] <;> omega)) (hside5 := (by simp [locKey] <;> omega)) (hside6 := (by simp [locKey] <;> omega)) (hside7 := (by simp [locKey] <;> omega)) (hside8 := (by simp [locKey] <;> omega)) (hside9 := (by simp [locKey] <;> omega)) (hside10 := (by simp [locKey] <;> omega)) (hside11 := (by simp [locKey] <;> omega)) (hside12 := (by simp [locKey] <;> omega)) (hside13 := (by simp [locKey] <;> omega))
  obtain ⟨hp4_0, hp4_1, hp4_2, hp4_3⟩ := hP4
  obtain ⟨s2_c4, hB_c4⟩ := sfn_size_blocks (cfg := cfg) (hInX := (S_st4).nextH) (sInX := { S_st4 with nextH := (S_st4).nextH + 1, mem := initSArgs (S_st4).mem (locKey (S_st4).nextH 0) 1 [((SVal.ptr ((layoutAddr))))] }) (layoutAddr := (layoutAddr)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp1_0, hp3_0, hp3_1, hp4_0, hp4_1, hp4_2, hh, hmL, hl90, heq_c0, heq_c1, heq_c2, hp0_0, hp1_1, hp2_0, hp3_2, hp4_3, S_next0, S_next1, S_next2, S_next3])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp1_0, hp3_0, hp3_1, hp4_0, hp4_1, hp4_2, hh, hmL, hl90, heq_c0, heq_c1, heq_c2, hp0_0, hp1_1, hp2_0, hp3_2, hp4_3, S_next0, S_next1, S_next2, S_next3]))
  have hc_c4 := (hB_c4).1
  have heq_c4 := (hB_c4).2
  let S_next4 : SState := { s2_c4 with mem := sset (s2_c4).mem (locKey hInX 11) (SVal.u size) }
  obtain ⟨S_st5, hs5, hP5⟩ := bs_ex_am_5 (cfg := cfg) (h := hInX) (s := S_next4) (layoutAddr := layoutAddr) (size := size) (al := al) (hl8 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp1_0, hp3_0, hp3_1, hp4_0, hp4_1, hp4_2, hh, hmL, hl90, heq_c0, heq_c1, heq_c2, heq_c4, hp0_0, hp1_1, hp2_0, hp3_2, hp4_3, S_next0, S_next1, S_next2, S_next3, S_next4])) (hl10 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp1_0, hp3_0, hp3_1, hp4_0, hp4_1, hp4_2, hh, hmL, hl90, heq_c0, heq_c1, heq_c2, heq_c4, hp0_0, hp1_1, hp2_0, hp3_2, hp4_3, S_next0, S_next1, S_next2, S_next3, S_next4])) (hl11 := (by simp (zetaDelta := true) [S_next4, slookup_sset_self]))
  obtain ⟨hp5_0, hp5_1, hp5_2, hp5_3⟩ := hP5
  obtain ⟨b_ex5, s2_pm, hffi_pm_eq, hm_out⟩ := hffi_pm (locKey hInX 2) ({ S_st5 with calls := (S_st5).calls ++ [(44, [((SVal.ptr (locKey hInX 2))), ((SVal.u (Nat.max al cfg.sizeOfUsize))), ((SVal.u (size)))])] })
  let S_next5 : SState := { s2_pm with calls := (S_st5).calls ++ [(44, [((SVal.ptr (locKey hInX 2))), ((SVal.u (Nat.max al cfg.sizeOfUsize))), ((SVal.u (size)))])], mem := sset (s2_pm).mem (locKey hInX 7) (SVal.u 0) }
  obtain ⟨S_st6, hs6, hP6⟩ := bs_ex_am_6 (cfg := cfg) (h := hInX) (s := S_next5) (hl7 := (by simp (zetaDelta := true) [S_next5, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp6_0, hp6_1⟩ := hP6
  obtain ⟨S_st7, hs7, hP7⟩ := bs_ex_am_9 (cfg := cfg) (h := hInX) (s := S_st6) (b_ex5 := b_ex5) (hl2 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp1_0, hp3_0, hp3_1, hp4_0, hp4_1, hp4_2, hp5_0, hp5_1, hp5_2, hp6_0, hh, hmL, hl90, heq_c0, heq_c1, heq_c2, heq_c4, hm_out, hp0_0, hp1_1, hp2_0, hp3_2, hp4_3, hp5_3, hp6_1, S_next0, S_next1, S_next2, S_next3, S_next4, S_next5])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp7_0, hp7_1⟩ := hP7
  obtain ⟨S_st8, hs8, hP8⟩ := bs_ex_am_10 (cfg := cfg) (h := hInX) (s := S_st7) (b_ex5 := b_ex5) (hl0 := hp7_0)
  obtain ⟨hp8_0, hp8_1⟩ := hP8
  have hch_8 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_24 hInX 10 (S_st7) = ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) :=
    schain_ret_u cfg S_PROG SFN_24 hInX (S_st7) 10 (S_st8) ((Blk.mk 10 [] STm.sRet)) (SVal.ptr b_ex5) (findSBlk_24_10) hs8 (by rfl) hp8_0
  have hch_7 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_24 hInX 9 (S_st6) = ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) :=
    schain_goto_u cfg S_PROG SFN_24 hInX (S_st6) 9 (S_st7) ((Blk.mk 9 [(SSt.sAssign 15 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 15) []))))] (STm.sGoto 10))) 10 ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) 1 (findSBlk_24_9) hs7 (by rfl) (fun f' hf' => hch_8 f' (by omega))
  have hch_6 : ∀ f, ((1 + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_24 hInX 6 (S_next5) = ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) :=
    schain_switch_u cfg S_PROG SFN_24 hInX (S_next5) 6 (S_st6) ((Blk.mk 6 [(SSt.sAssign 14 (SRV.sRead (P.mk (SRoot.loc 7) []))), (SSt.sAssign 13 (SRV.sBin SBin.sNe (SRV.sRead (P.mk (SRoot.loc 14) [])) (SRV.sConst (SConst.cU 0))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 13) [])) [(0, 9)] 7))) ((SRV.sRead (P.mk (SRoot.loc 13) []))) ([(0, 9)]) 7 (SVal.b false) 0 9 ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) (1 + 1) (findSBlk_24_6) hs6 (by rfl) (by simp [sevalRV, sreadPlace, hp6_0]) (by decide) (by decide) (fun f' hf' => hch_7 f' (by omega))
  have hch_5 : ∀ f, (((1 + 1) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_24 hInX 5 (S_next4) = ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) :=
    schain_call_ext_ret_u cfg S_PROG SFN_24 SFN_44 hInX (S_next4) 5 (S_st5) ((Blk.mk 5 [] (STm.sCallFn 44 [(SRV.sRead (P.mk (SRoot.loc 8) [])), (SRV.sRead (P.mk (SRoot.loc 10) [])), (SRV.sRead (P.mk (SRoot.loc 11) []))] 7 6))) 44 ([(SRV.sRead (P.mk (SRoot.loc 8) [])), (SRV.sRead (P.mk (SRoot.loc 10) [])), (SRV.sRead (P.mk (SRoot.loc 11) []))]) ([((SVal.ptr (locKey hInX 2))), ((SVal.u (Nat.max al cfg.sizeOfUsize))), ((SVal.u (size)))]) 7 6 ((SVal.u 0)) (s2_pm) ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) ((1 + 1) + 1) (findSBlk_24_5) hs5 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp1_0, hp3_0, hp3_1, hp4_0, hp4_1, hp4_2, hp5_0, hp5_1, hp5_2]) (findSFn_44) (by rfl) hffi_pm_eq (fun f' hf' => hch_6 f' (by omega))
  have hch_4 : ∀ f, ((max (((1 + 1) + 1) + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_24 hInX 4 (S_next3) = ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_24 SFN_8 hInX (S_next3) 4 (S_st4) ((Blk.mk 4 [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sRaw (P.mk (SRoot.loc 9) [SStep.deref]))), (SSt.sAssign 10 (SRV.sRead (P.mk (SRoot.loc 3) []))), (SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 12) []))] 11 5))) 8 ([(SRV.sRead (P.mk (SRoot.loc 12) []))]) ([((SVal.ptr ((layoutAddr))))]) 11 5 ((SVal.u size)) (s2_c4) ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) (max (((1 + 1) + 1) + 1) 1) (findSBlk_24_4) hs4 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp1_0, hp3_0, hp3_1, hp4_0, hp4_1, hp4_2]) (findSFn_8) (by rfl) (fun f' hf' => hc_c4 f' (by omega)) (fun f' hf' => hch_5 f' (by omega))
  have hch_3 : ∀ f, (((max (((1 + 1) + 1) + 1) 1) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_24 hInX 3 (S_next2) = ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) :=
    schain_call_pure_ok_u cfg S_PROG SFN_24 SFN_43 hInX (S_next2) 3 (S_st3) ((Blk.mk 3 [] (STm.sCallFn 43 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))] 3 4))) 43 ([(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))]) ([((SVal.u (al))), ((SVal.u cfg.sizeOfUsize))]) 3 4 ((SVal.u (Nat.max al cfg.sizeOfUsize))) (S_st3) ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) ((max (((1 + 1) + 1) + 1) 1) + 1) (findSBlk_24_3) hs3 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp1_0, hp3_0, hp3_1]) (findSFn_43) (by rfl) (pureLeaf_43 al cfg.sizeOfUsize S_st3) (fun f' hf' => hch_4 f' (by omega))
  have hch_2 : ∀ f, ((max (((max (((1 + 1) + 1) + 1) 1) + 1) + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_24 hInX 2 (S_next1) = ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_24 SFN_42 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [] (STm.sCallFn 42 [] 6 3))) 42 ([]) ([]) 6 3 ((SVal.u cfg.sizeOfUsize)) (s2_c2) ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) (max (((max (((1 + 1) + 1) + 1) 1) + 1) + 1) 1) (findSBlk_24_2) hs2 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp1_0]) (findSFn_42) (by rfl) (fun f' hf' => hc_c2 f' (by omega)) (fun f' hf' => hch_3 f' (by omega))
  have hch_1 : ∀ f, ((max ((max (((max (((1 + 1) + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_24 hInX 1 (S_next0) = ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_24 SFN_21 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 1) [SStep.deref])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 5) []))] 4 2))) 21 ([(SRV.sRead (P.mk (SRoot.loc 5) []))]) ([((SVal.ptr ((layoutAddr))))]) 4 2 ((SVal.u al)) (s2_c1) ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) (max ((max (((max (((1 + 1) + 1) + 1) 1) + 1) + 1) 1) + 1) 2) (findSBlk_24_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp1_0]) (findSFn_21) (by rfl) (fun f' hf' => hc_c1 f' (by omega)) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((max ((max ((max (((max (((1 + 1) + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) 3) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_24 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_24 SFN_41 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [] (STm.sCallFn 41 [] 2 1))) 41 ([]) ([]) 2 1 ((SVal.ptr 0)) (s2_c0) ((SOutcome.ok (SVal.ptr b_ex5) S_st8)) (max ((max ((max (((max (((1 + 1) + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) 3) (findSBlk_24_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1]) (findSFn_41) (by rfl) (fun f' hf' => hc_c0 f' (by omega)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨b_ex5, (S_st8), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem bs_ex_us_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_ex_us_1 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.u (al))))
    (hside0 : (((locKey h 2) ≠ (locKey h 1))))
    (hl92 : ¬ (al ≤ cfg.minAlign)) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 2) = some ((SVal.b false)) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 2) (SVal.b ((decide (al ≤ cfg.minAlign))))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))) = some (SVal.b ((decide (al ≤ cfg.minAlign)))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl3, hside0, hl92]
  have hEval : sevalStmts cfg h [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] s = some (({ s with mem := (sset s.mem (locKey h 2) (SVal.b ((decide (al ≤ cfg.minAlign))))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 2) (SVal.b ((decide (al ≤ cfg.minAlign))))) })) :=
      sevalStmts_cons_assign cfg h 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))) ([]) (s) (SVal.b ((decide (al ≤ cfg.minAlign)))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 2) (SVal.b ((decide (al ≤ cfg.minAlign))))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 2) (SVal.b ((decide (al ≤ cfg.minAlign))))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl3, hside0, hl92, hl92]


theorem bs_ex_us_13 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))]))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1]


theorem bs_ex_us_14 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 14) ≠ (locKey h 1))))
    (hside1 : (((locKey h 13) ≠ (locKey h 1))))
    (hside2 : (((locKey h 14) ≠ (locKey h 13))))
    (hside3 : (((locKey h 13) ≠ (locKey h 14)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 14 (SRV.sRef (P.mk (SRoot.loc 1) []))), (SSt.sAssign 13 (SRV.sRef (P.mk (SRoot.loc 14) [SStep.deref])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 13) = some ((SVal.ptr (((locKey h 1))))) ∧
      slookup s1.mem (locKey h 14) = some ((SVal.ptr ((locKey h 1)))) ∧
      s1 = ({ s with mem := (sset (sset s.mem (locKey h 14) (SVal.ptr ((locKey h 1)))) (locKey h 13) (SVal.ptr (((locKey h 1))))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRef (P.mk (SRoot.loc 1) [])) = some (SVal.ptr ((locKey h 1))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0, hside1, hside2, hside3]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 14) (SVal.ptr ((locKey h 1)))) })) h (SRV.sRef (P.mk (SRoot.loc 14) [SStep.deref])) = some (SVal.ptr (((locKey h 1)))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0, hside1, hside2, hside3]
  have hEval : sevalStmts cfg h [(SSt.sAssign 14 (SRV.sRef (P.mk (SRoot.loc 1) []))), (SSt.sAssign 13 (SRV.sRef (P.mk (SRoot.loc 14) [SStep.deref])))] s = some (({ s with mem := (sset (sset s.mem (locKey h 14) (SVal.ptr ((locKey h 1)))) (locKey h 13) (SVal.ptr (((locKey h 1))))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 14 (SRV.sRef (P.mk (SRoot.loc 1) []))), (SSt.sAssign 13 (SRV.sRef (P.mk (SRoot.loc 14) [SStep.deref])))] s = sevalStmts cfg h [(SSt.sAssign 13 (SRV.sRef (P.mk (SRoot.loc 14) [SStep.deref])))] (({ s with mem := (sset s.mem (locKey h 14) (SVal.ptr ((locKey h 1)))) })) :=
      sevalStmts_cons_assign cfg h 14 (SRV.sRef (P.mk (SRoot.loc 1) [])) ([(SSt.sAssign 13 (SRV.sRef (P.mk (SRoot.loc 14) [SStep.deref])))]) (s) (SVal.ptr ((locKey h 1))) he0
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset s.mem (locKey h 14) (SVal.ptr ((locKey h 1)))) (locKey h 13) (SVal.ptr (((locKey h 1))))) })) :=
        sevalStmts_cons_assign cfg h 13 (SRV.sRef (P.mk (SRoot.loc 14) [SStep.deref])) ([]) (({ s with mem := (sset s.mem (locKey h 14) (SVal.ptr ((locKey h 1)))) })) (SVal.ptr (((locKey h 1)))) he1
      _ = some (({ s with mem := (sset (sset s.mem (locKey h 14) (SVal.ptr ((locKey h 1)))) (locKey h 13) (SVal.ptr (((locKey h 1))))) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset s.mem (locKey h 14) (SVal.ptr ((locKey h 1)))) (locKey h 13) (SVal.ptr (((locKey h 1))))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hside0, hside1, hside2, hside3]


theorem bs_ex_us_15 (b_ex3 : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.ptr b_ex3))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.ptr b_ex3)) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem bs_ex_us_16 (b_ex3 : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.ptr b_ex3))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.ptr b_ex3)) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_unix_alloc_pm_ex_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat)
    (hh : hInX < sInX.nextH)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.prod [SVal.u size, SVal.u al]))
    (hl92 : ¬ (al ≤ cfg.minAlign))
    (hffi_pm : ∀ (outA : Nat) (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 44 [SVal.ptr outA, SVal.u (Nat.max al cfg.sizeOfUsize), SVal.u size] s_in = .cRet (SVal.u 0) s_out ∧ slookup s_out.mem outA = some (SVal.ptr b)) :
    ∃ bOut, ∃ s_fin, (∀ f, (((max ((((max (1 + 1) 9) + 1) + 1) + 1) 2) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr bOut) s_fin))) ∧
      (True) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_ex_us_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2⟩ := hP0
  obtain ⟨s2_c0, hB_c0⟩ := sfn_align_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl92, hp0_2])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl92, hp0_2]))
  have hc_c0 := (hB_c0).1
  have heq_c0 := (hB_c0).2
  let S_next0 : SState := { s2_c0 with mem := sset (s2_c0).mem (locKey hInX 3) (SVal.u al) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_ex_us_1 (cfg := cfg) (h := hInX) (s := S_next0) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl92, heq_c0, hp0_2, S_next0])) (hl3 := (by simp (zetaDelta := true) [S_next0, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega)) (hl92 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl92, heq_c0, hp0_2, S_next0]))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  obtain ⟨S_st2, hs2, hP2⟩ := bs_ex_us_13 (cfg := cfg) (h := hInX) (s := S_st1) (size := size) (al := al) (hl1 := hp1_0)
  obtain ⟨hp2_0, hp2_1⟩ := hP2
  obtain ⟨S_st3, hs3, hP3⟩ := bs_ex_us_14 (cfg := cfg) (h := hInX) (s := S_st2) (size := size) (al := al) (hl1 := hp2_0) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega)) (hside3 := (by simp [locKey] <;> omega))
  obtain ⟨hp3_0, hp3_1, hp3_2, hp3_3⟩ := hP3
  obtain ⟨b_ex3, s2_c3, hB_c3⟩ := sfn_aligned_malloc_ex_blocks (cfg := cfg) (hInX := (S_st3).nextH) (sInX := { S_st3 with nextH := (S_st3).nextH + 1, mem := initSArgs (S_st3).mem (locKey (S_st3).nextH 0) 1 [((SVal.ptr (((locKey hInX 1)))))] }) (layoutAddr := ((locKey hInX 1))) (size := size) (al := al) (hh := (by simp (zetaDelta := true) <;> omega)) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp3_0, hp3_1, hp3_2, hh, hl92, heq_c0, hp0_2, hp1_2, hp2_1, hp3_3, S_next0])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp3_0, hp3_1, hp3_2, hh, hl92, heq_c0, hp0_2, hp1_2, hp2_1, hp3_3, S_next0])) (hl90 := (by simp (discharger := simp only [locKey] <;> omega) [locKey, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp3_0, hp3_1, hp3_2, hh, hl92, heq_c0, hp0_2, hp1_2, hp2_1, hp3_3, S_next0] <;> omega)) (hffi_pm := hffi_pm)
  have hc_c3 := (hB_c3).1
  have heq_c3 := (hB_c3).2
  let S_next3 : SState := { s2_c3 with mem := sset (s2_c3).mem (locKey hInX 0) (SVal.ptr b_ex3) }
  obtain ⟨S_st4, hs4, hP4⟩ := bs_ex_us_15 (cfg := cfg) (h := hInX) (s := S_next3) (b_ex3 := b_ex3) (hl0 := (by simp (zetaDelta := true) [S_next3, slookup_sset_self]))
  obtain ⟨hp4_0, hp4_1⟩ := hP4
  obtain ⟨S_st5, hs5, hP5⟩ := bs_ex_us_16 (cfg := cfg) (h := hInX) (s := S_st4) (b_ex3 := b_ex3) (hl0 := hp4_0)
  obtain ⟨hp5_0, hp5_1⟩ := hP5
  have hch_5 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 16 (S_st4) = ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) :=
    schain_ret_u cfg S_PROG SFN_16 hInX (S_st4) 16 (S_st5) ((Blk.mk 16 [] STm.sRet)) (SVal.ptr b_ex3) (findSBlk_16_16) hs5 (by rfl) hp5_0
  have hch_4 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 15 (S_next3) = ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) :=
    schain_goto_u cfg S_PROG SFN_16 hInX (S_next3) 15 (S_st4) ((Blk.mk 15 [] (STm.sGoto 16))) 16 ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) 1 (findSBlk_16_15) hs4 (by rfl) (fun f' hf' => hch_5 f' (by omega))
  have hch_3 : ∀ f, ((max (1 + 1) 9) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 14 (S_st2) = ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_16 SFN_24 hInX (S_st2) 14 (S_st3) ((Blk.mk 14 [(SSt.sAssign 14 (SRV.sRef (P.mk (SRoot.loc 1) []))), (SSt.sAssign 13 (SRV.sRef (P.mk (SRoot.loc 14) [SStep.deref])))] (STm.sCallFn 24 [(SRV.sRead (P.mk (SRoot.loc 13) []))] 0 15))) 24 ([(SRV.sRead (P.mk (SRoot.loc 13) []))]) ([((SVal.ptr (((locKey hInX 1)))))]) 0 15 ((SVal.ptr b_ex3)) (s2_c3) ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) (max (1 + 1) 9) (findSBlk_16_14) hs3 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp3_0, hp3_1, hp3_2]) (findSFn_24) (by rfl) (fun f' hf' => hc_c3 f' (by omega)) (fun f' hf' => hch_4 f' (by omega))
  have hch_2 : ∀ f, (((max (1 + 1) 9) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 13 (S_st1) = ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) :=
    schain_goto_u cfg S_PROG SFN_16 hInX (S_st1) 13 (S_st2) ((Blk.mk 13 [] (STm.sGoto 14))) 14 ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) ((max (1 + 1) 9) + 1) (findSBlk_16_13) hs2 (by rfl) (fun f' hf' => hch_3 f' (by omega))
  have hch_1 : ∀ f, ((((max (1 + 1) 9) + 1) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 1 (S_next0) = ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) :=
    schain_switch_u cfg S_PROG SFN_16 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 2) [])) [(0, 13)] 2))) ((SRV.sRead (P.mk (SRoot.loc 2) []))) ([(0, 13)]) 2 (SVal.b false) 0 13 ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) (((max (1 + 1) 9) + 1) + 1) (findSBlk_16_1) hs1 (by rfl) (by simp [sevalRV, sreadPlace, hp1_1]) (by decide) (by decide) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((max ((((max (1 + 1) 9) + 1) + 1) + 1) 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_16 SFN_21 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1))) 21 ([(SRV.sRead (P.mk (SRoot.loc 4) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 3 1 ((SVal.u al)) (s2_c0) ((SOutcome.ok (SVal.ptr b_ex3) S_st5)) (max ((((max (1 + 1) 9) + 1) + 1) + 1) 2) (findSBlk_16_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1]) (findSFn_21) (by rfl) (fun f' hf' => hc_c0 f' (by omega)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨b_ex3, (S_st5), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · trivial


theorem bs_ex_rp_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.u (size))))
    (hl2 : slookup s.mem (locKey h 2) = some ((SVal.u (al))))
    (hside0 : (((locKey h 4) ≠ (locKey h 2))))
    (hside1 : (((locKey h 4) ≠ (locKey h 1))))
    (hside2 : (((locKey h 5) ≠ (locKey h 1))))
    (hside3 : (((locKey h 5) ≠ (locKey h 4))))
    (hside4 : (((locKey h 4) ≠ (locKey h 5)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 4) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 5) = some ((SVal.u (al))) ∧
      s1 = ({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.u (size))) (locKey h 5) (SVal.u (al))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [])) = some (SVal.u (size)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 4) (SVal.u (size))) })) h (SRV.sRead (P.mk (SRoot.loc 2) [])) = some (SVal.u (al)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4]
  have hEval : sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] s = some (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.u (size))) (locKey h 5) (SVal.u (al))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] s = sevalStmts cfg h [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (({ s with mem := (sset s.mem (locKey h 4) (SVal.u (size))) })) :=
      sevalStmts_cons_assign cfg h 4 (SRV.sRead (P.mk (SRoot.loc 1) [])) ([(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))]) (s) (SVal.u (size)) he0
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.u (size))) (locKey h 5) (SVal.u (al))) })) :=
        sevalStmts_cons_assign cfg h 5 (SRV.sRead (P.mk (SRoot.loc 2) [])) ([]) (({ s with mem := (sset s.mem (locKey h 4) (SVal.u (size))) })) (SVal.u (al)) he1
      _ = some (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.u (size))) (locKey h 5) (SVal.u (al))) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.u (size))) (locKey h 5) (SVal.u (al))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl2, hside0, hside1, hside2, hside3, hside4]


theorem bs_ex_rp_1 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 6) ≠ (locKey h 3)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 3) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 6) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 6) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 3) [])) = some (SVal.prod [(SVal.u (size)), (SVal.u (al))]) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl3, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] s = some (({ s with mem := (sset s.mem (locKey h 6) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 6) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) :=
      sevalStmts_cons_assign cfg h 6 (SRV.sRead (P.mk (SRoot.loc 3) [])) ([]) (s) (SVal.prod [(SVal.u (size)), (SVal.u (al))]) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 6) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 6) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl3, hside0]


theorem bs_ex_rp_2 (b_ex1 : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.ptr b_ex1))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.ptr b_ex1)) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_rdl_alloc_pm_ex_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat)
    (hh : hInX < sInX.nextH)
    (hub : cfg.ubChecks = false)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.u size))
    (hl2 : slookup sInX.mem (locKey hInX 2) = some (SVal.u al))
    (hl92 : ¬ (al ≤ cfg.minAlign))
    (hffi_pm : ∀ (outA : Nat) (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 44 [SVal.ptr outA, SVal.u (Nat.max al cfg.sizeOfUsize), SVal.u size] s_in = .cRet (SVal.u 0) s_out ∧ slookup s_out.mem outA = some (SVal.ptr b)) :
    ∃ bOut, ∃ s_fin, (∀ f, (((max ((max 1 13) + 1) 2) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr bOut) s_fin))) ∧
      (True) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_ex_rp_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1) (hl2 := hl2) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega)) (hside3 := (by simp [locKey] <;> omega)) (hside4 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3⟩ := hP0
  obtain ⟨s2_c0, hB_c0⟩ := sfn_f15_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [((SVal.u (size))), ((SVal.u (al)))] }) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hh, hub, hl92, hp0_3])) (hl2 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hh, hub, hl92, hp0_3])) (hub := hub)
  have hc_c0 := (hB_c0).1
  have heq_c0 := (hB_c0).2
  let S_next0 : SState := { s2_c0 with mem := sset (s2_c0).mem (locKey hInX 3) (SVal.prod [SVal.u size, SVal.u al]) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_ex_rp_1 (cfg := cfg) (h := hInX) (s := S_next0) (size := size) (al := al) (hl3 := (by simp (zetaDelta := true) [S_next0, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  obtain ⟨b_ex1, s2_c1, hB_c1⟩ := sfn_unix_alloc_pm_ex_blocks (cfg := cfg) (hInX := (S_st1).nextH) (sInX := { S_st1 with nextH := (S_st1).nextH + 1, mem := initSArgs (S_st1).mem (locKey (S_st1).nextH 0) 1 [((SVal.prod [(SVal.u (size)), (SVal.u (al))]))] }) (size := size) (al := al) (hh := (by simp (zetaDelta := true) <;> omega)) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1, hh, hub, hl92, heq_c0, hp0_3, hp1_2, S_next0])) (hl92 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1, hh, hub, hl92, heq_c0, hp0_3, hp1_2, S_next0])) (hffi_pm := hffi_pm)
  have hc_c1 := (hB_c1).1
  have heq_c1 := (hB_c1).2
  let S_next1 : SState := { s2_c1 with mem := sset (s2_c1).mem (locKey hInX 0) (SVal.ptr b_ex1) }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_ex_rp_2 (cfg := cfg) (h := hInX) (s := S_next1) (b_ex1 := b_ex1) (hl0 := (by simp (zetaDelta := true) [S_next1, slookup_sset_self]))
  obtain ⟨hp2_0, hp2_1⟩ := hP2
  have hch_2 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 2 (S_next1) = ((SOutcome.ok (SVal.ptr b_ex1) S_st2)) :=
    schain_ret_u cfg S_PROG SFN_3 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [] STm.sRet)) (SVal.ptr b_ex1) (findSBlk_3_2) hs2 (by rfl) hp2_0
  have hch_1 : ∀ f, ((max 1 13) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 1 (S_next0) = ((SOutcome.ok (SVal.ptr b_ex1) S_st2)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_3 SFN_16 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 16 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 0 2))) 16 ([(SRV.sRead (P.mk (SRoot.loc 6) []))]) ([((SVal.prod [(SVal.u (size)), (SVal.u (al))]))]) 0 2 ((SVal.ptr b_ex1)) (s2_c1) ((SOutcome.ok (SVal.ptr b_ex1) S_st2)) (max 1 13) (findSBlk_3_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1]) (findSFn_16) (by rfl) (fun f' hf' => hc_c1 f' (by omega)) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((max ((max 1 13) + 1) 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr b_ex1) S_st2)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_3 SFN_15 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 15 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 3 1))) 15 ([(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))]) ([((SVal.u (size))), ((SVal.u (al)))]) 3 1 ((SVal.prod [SVal.u size, SVal.u al])) (s2_c0) ((SOutcome.ok (SVal.ptr b_ex1) S_st2)) (max ((max 1 13) + 1) 2) (findSBlk_3_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2]) (findSFn_15) (by rfl) (fun f' hf' => hc_c0 f' (by omega)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨b_ex1, (S_st2), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · trivial


theorem rdl_alloc_posix_memalign_ex_std_chain (cfg : SConfig) (s : SState)
    (size al : Nat)
    (hub : cfg.ubChecks = false)
    (hl92 : ¬ (al ≤ cfg.minAlign))
    (hffi_pm : ∀ (outA : Nat) (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 44 [SVal.ptr outA, SVal.u (Nat.max al cfg.sizeOfUsize), SVal.u size] s_in = .cRet (SVal.u 0) s_out ∧ slookup s_out.mem outA = some (SVal.ptr b)) :
    ∃ bOut s_fin, (∀ f, (19) ≤ f → sevalFn cfg S_PROG f 3 s [SVal.u size, SVal.u al] = ((SOutcome.ok (SVal.ptr bOut) s_fin))) ∧
      (True) := by
  obtain ⟨bOut0, s_fin0, hB_top, hpost0⟩ := sfn_rdl_alloc_pm_ex_blocks (cfg := cfg) (hInX := s.nextH) (sInX := { s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.u size, SVal.u al] }) (size := size) (al := al) (hh := (by simp (zetaDelta := true) <;> omega)) (hub := hub) (hl1 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hl2 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hl92 := hl92) (hffi_pm := hffi_pm)
  refine ⟨bOut0, s_fin0, ?_, ?_⟩
  · intro f hf
    have hblk : sevalBlocks cfg S_PROG f SFN_3 s.nextH 0 ({ s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.u size, SVal.u al] }) = ((SOutcome.ok (SVal.ptr bOut0) s_fin0)) := hB_top f (by omega)
    exact sevalFn_eq_of_blocks cfg S_PROG SFN_3 3 f s [SVal.u size, SVal.u al] ((SOutcome.ok (SVal.ptr bOut0) s_fin0)) findSFn_3 hblk
  · exact hpost0


end StdChain
end MirAlloc
