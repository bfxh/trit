import MirAllocStdChainAllocG

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain
theorem bs_rdl_rd_0 (pAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.ptr (pAddr))))
    (hl2 : slookup s.mem (locKey h 2) = some ((SVal.u (size))))
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.u (al))))
    (hside0 : (((locKey h 4) ≠ (locKey h 2))))
    (hside1 : (((locKey h 6) ≠ (locKey h 3))))
    (hside2 : (((locKey h 4) ≠ (locKey h 3))))
    (hside3 : (((locKey h 4) ≠ (locKey h 1))))
    (hside4 : (((locKey h 6) ≠ (locKey h 1))))
    (hside5 : (((locKey h 7) ≠ (locKey h 1))))
    (hside6 : (((locKey h 6) ≠ (locKey h 4))))
    (hside7 : (((locKey h 7) ≠ (locKey h 4))))
    (hside8 : (((locKey h 4) ≠ (locKey h 6))))
    (hside9 : (((locKey h 7) ≠ (locKey h 6))))
    (hside10 : (((locKey h 4) ≠ (locKey h 7))))
    (hside11 : (((locKey h 6) ≠ (locKey h 7)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 3) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.ptr (pAddr))) ∧
      slookup s1.mem (locKey h 4) = some ((SVal.ptr (pAddr))) ∧
      slookup s1.mem (locKey h 6) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 7) = some ((SVal.u (al))) ∧
      s1 = ({ s with mem := (sset (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 6) (SVal.u (size))) (locKey h 7) (SVal.u (al))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [])) = some (SVal.ptr (pAddr)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hl3, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })) h (SRV.sRead (P.mk (SRoot.loc 2) [])) = some (SVal.u (size)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hl3, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11]
  have he2 : sevalRV cfg (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 6) (SVal.u (size))) })) h (SRV.sRead (P.mk (SRoot.loc 3) [])) = some (SVal.u (al)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hl3, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11]
  have hEval : sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 3) [])))] s = some (({ s with mem := (sset (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 6) (SVal.u (size))) (locKey h 7) (SVal.u (al))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 3) [])))] s = sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })) :=
      sevalStmts_cons_assign cfg h 4 (SRV.sRead (P.mk (SRoot.loc 1) [])) ([(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 3) [])))]) (s) (SVal.ptr (pAddr)) he0
      _ = sevalStmts cfg h [(SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 6) (SVal.u (size))) })) :=
        sevalStmts_cons_assign cfg h 6 (SRV.sRead (P.mk (SRoot.loc 2) [])) ([(SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 3) [])))]) (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })) (SVal.u (size)) he1
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 6) (SVal.u (size))) (locKey h 7) (SVal.u (al))) })) :=
        sevalStmts_cons_assign cfg h 7 (SRV.sRead (P.mk (SRoot.loc 3) [])) ([]) (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 6) (SVal.u (size))) })) (SVal.u (al)) he2
      _ = some (({ s with mem := (sset (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 6) (SVal.u (size))) (locKey h 7) (SVal.u (al))) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 6) (SVal.u (size))) (locKey h 7) (SVal.u (al))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl2, hl3, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11]


theorem bs_rdl_rd_1 (pAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl4 : slookup s.mem (locKey h 4) = some ((SVal.ptr (pAddr))))
    (hl5 : slookup s.mem (locKey h 5) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))]))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 4) = some ((SVal.ptr (pAddr))) ∧
      slookup s1.mem (locKey h 5) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl4, hl5]


theorem bs_rdl_rd_2 (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.prod []))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.prod [])) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_rdl_dealloc_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (pAddr size al : Nat)
    (hh : hInX < sInX.nextH)
    (hub : cfg.ubChecks = false)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.ptr pAddr))
    (hl2 : slookup sInX.mem (locKey hInX 2) = some (SVal.u size))
    (hl3 : slookup sInX.mem (locKey hInX 3) = some (SVal.u al))
    (hfree : ∀ (p : SVal) (s_in : SState), ∃ s_out, cfg.ffi 26 [p] s_in = .cRet (SVal.prod []) s_out) :
    ∃ s_fin, (∀ f, (((max ((max 1 2) + 1) 2) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_4 hInX 0 (sInX) = ((SOutcome.ok (SVal.prod []) s_fin))) ∧
      (True) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_rdl_rd_0 (cfg := cfg) (h := hInX) (s := sInX) (pAddr := pAddr) (size := size) (al := al) (hl1 := hl1) (hl2 := hl2) (hl3 := hl3) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega)) (hside3 := (by simp [locKey] <;> omega)) (hside4 := (by simp [locKey] <;> omega)) (hside5 := (by simp [locKey] <;> omega)) (hside6 := (by simp [locKey] <;> omega)) (hside7 := (by simp [locKey] <;> omega)) (hside8 := (by simp [locKey] <;> omega)) (hside9 := (by simp [locKey] <;> omega)) (hside10 := (by simp [locKey] <;> omega)) (hside11 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3, hp0_4⟩ := hP0
  obtain ⟨s2_c0, hB_c0⟩ := sfn_f15_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [((SVal.u (size))), ((SVal.u (al)))] }) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hl3, hp0_0, hp0_1, hp0_2, hp0_3, hh, hub, hp0_4])) (hl2 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hl3, hp0_0, hp0_1, hp0_2, hp0_3, hh, hub, hp0_4])) (hub := hub)
  have hc_c0 := (hB_c0).1
  have heq_c0 := (hB_c0).2
  let S_next0 : SState := { s2_c0 with mem := sset (s2_c0).mem (locKey hInX 5) (SVal.prod [SVal.u size, SVal.u al]) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_rdl_rd_1 (cfg := cfg) (h := hInX) (s := S_next0) (pAddr := pAddr) (size := size) (al := al) (hl4 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hl3, hp0_0, hp0_1, hp0_2, hp0_3, hh, hub, heq_c0, hp0_4, S_next0])) (hl5 := (by simp (zetaDelta := true) [S_next0, slookup_sset_self]))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  obtain ⟨s2_c1, hB_c1⟩ := sfn_f17_blocks (cfg := cfg) (hInX := (S_st1).nextH) (sInX := { S_st1 with nextH := (S_st1).nextH + 1, mem := initSArgs (S_st1).mem (locKey (S_st1).nextH 0) 1 [((SVal.ptr (pAddr))), ((SVal.prod [(SVal.u (size)), (SVal.u (al))]))] }) (pAddr := pAddr) (hfree := hfree) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hl3, hp0_0, hp0_1, hp0_2, hp0_3, hp1_0, hp1_1, hh, hub, heq_c0, hp0_4, hp1_2, S_next0]))
  have hc_c1 := (hB_c1).1
  let S_next1 : SState := { s2_c1 with mem := sset (s2_c1).mem (locKey hInX 0) (SVal.prod []) }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_rdl_rd_2 (cfg := cfg) (h := hInX) (s := S_next1) (hl0 := (by simp (zetaDelta := true) [S_next1, slookup_sset_self]))
  obtain ⟨hp2_0, hp2_1⟩ := hP2
  have hch_2 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_4 hInX 2 (S_next1) = ((SOutcome.ok (SVal.prod []) S_st2)) :=
    schain_ret_u cfg S_PROG SFN_4 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [] STm.sRet)) (SVal.prod []) (findSBlk_4_2) hs2 (by rfl) hp2_0
  have hch_1 : ∀ f, ((max 1 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_4 hInX 1 (S_next0) = ((SOutcome.ok (SVal.prod []) S_st2)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_4 SFN_17 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [] (STm.sCallFn 17 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 0 2))) 17 ([(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))]) ([((SVal.ptr (pAddr))), ((SVal.prod [(SVal.u (size)), (SVal.u (al))]))]) 0 2 ((SVal.prod [])) (s2_c1) ((SOutcome.ok (SVal.prod []) S_st2)) (max 1 2) (findSBlk_4_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hl3, hp0_0, hp0_1, hp0_2, hp0_3, hp1_0, hp1_1]) (findSFn_17) (by rfl) (fun f' hf' => hc_c1 f' (by omega)) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((max ((max 1 2) + 1) 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_4 hInX 0 (sInX) = ((SOutcome.ok (SVal.prod []) S_st2)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_4 SFN_15 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 15 [(SRV.sRead (P.mk (SRoot.loc 6) [])), (SRV.sRead (P.mk (SRoot.loc 7) []))] 5 1))) 15 ([(SRV.sRead (P.mk (SRoot.loc 6) [])), (SRV.sRead (P.mk (SRoot.loc 7) []))]) ([((SVal.u (size))), ((SVal.u (al)))]) 5 1 ((SVal.prod [SVal.u size, SVal.u al])) (s2_c0) ((SOutcome.ok (SVal.prod []) S_st2)) (max ((max 1 2) + 1) 2) (findSBlk_4_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hl3, hp0_0, hp0_1, hp0_2, hp0_3]) (findSFn_15) (by rfl) (fun f' hf' => hc_c0 f' (by omega)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st2), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · trivial


theorem rdl_dealloc_std_chain (cfg : SConfig) (s : SState)
    (pAddr size al : Nat)
    (hub : cfg.ubChecks = false)
    (hfree : ∀ (p : SVal) (s_in : SState), ∃ s_out, cfg.ffi 26 [p] s_in = .cRet (SVal.prod []) s_out) :
    ∃ s_fin, (∀ f, (8) ≤ f → sevalFn cfg S_PROG f 4 s [SVal.ptr pAddr, SVal.u size, SVal.u al] = ((SOutcome.ok (SVal.prod []) s_fin))) ∧
      (True) := by
  obtain ⟨s_fin0, hB_top, hpost0⟩ := sfn_rdl_dealloc_blocks (cfg := cfg) (hInX := s.nextH) (sInX := { s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.ptr pAddr, SVal.u size, SVal.u al] }) (pAddr := pAddr) (size := size) (al := al) (hh := (by simp (zetaDelta := true) <;> omega)) (hub := hub) (hl1 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hl2 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hl3 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hfree := hfree)
  refine ⟨s_fin0, ?_, ?_⟩
  · intro f hf
    have hblk : sevalBlocks cfg S_PROG f SFN_4 s.nextH 0 ({ s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.ptr pAddr, SVal.u size, SVal.u al] }) = ((SOutcome.ok (SVal.prod []) s_fin0)) := hB_top f (by omega)
    exact sevalFn_eq_of_blocks cfg S_PROG SFN_4 4 f s [SVal.ptr pAddr, SVal.u size, SVal.u al] ((SOutcome.ok (SVal.prod []) s_fin0)) findSFn_4 hblk
  · exact hpost0


theorem bs_rdl_ua_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_rdl_ua_1 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_rdl_ua_2 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_rdl_ua_3 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_rdl_ua_4 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_rdl_ua_5 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_rdl_ua_6 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl11 : slookup s.mem (locKey h 11) = some ((SVal.u (size)))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 11) = some ((SVal.u (size))) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl11]


theorem bs_rdl_ua_7 (rvMalloc : SVal) (cfg : SConfig) (h : Nat) (s : SState)
    (hl10 : slookup s.mem (locKey h 10) = some (rvMalloc))
    (hside0 : (((locKey h 0) ≠ (locKey h 10)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some (rvMalloc) ∧
      slookup s1.mem (locKey h 10) = some (rvMalloc) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 0) rvMalloc) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))) = some rvMalloc := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl10, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] s = some (({ s with mem := (sset s.mem (locKey h 0) rvMalloc) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 0) rvMalloc) })) :=
      sevalStmts_cons_assign cfg h 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))) ([]) (s) rvMalloc he0
      _ = some (({ s with mem := (sset s.mem (locKey h 0) rvMalloc) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 0) rvMalloc) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl10, hside0]


theorem bs_rdl_ua_16 (rvMalloc : SVal) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some (rvMalloc)) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some (rvMalloc) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_unix_alloc_fast_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat) (rvMalloc : SVal)
    (hh : hInX < sInX.nextH)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.prod [SVal.u size, SVal.u al]))
    (hl90 : al ≤ cfg.minAlign)
    (hl91 : al ≤ size)
    (hffi_malloc : ∀ (s_in : SState), ∃ s_out, cfg.ffi 25 [SVal.u size] s_in = .cRet rvMalloc s_out) :
    ∃ s_fin, (∀ f, (((max (((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) + 1) 2) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 0 (sInX) = ((SOutcome.ok rvMalloc s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(25, [SVal.u size])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_rdl_ua_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2⟩ := hP0
  obtain ⟨s2_c0, hB_c0⟩ := sfn_align_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl90, hl91, hp0_2])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl90, hl91, hp0_2]))
  have hc_c0 := (hB_c0).1
  have heq_c0 := (hB_c0).2
  let S_next0 : SState := { s2_c0 with mem := sset (s2_c0).mem (locKey hInX 3) (SVal.u al) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_rdl_ua_1 (cfg := cfg) (h := hInX) (s := S_next0) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl90, hl91, heq_c0, hp0_2, S_next0])) (hl3 := (by simp (zetaDelta := true) [S_next0, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega)) (hl90 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hh, hl90, hl91, heq_c0, hp0_2, S_next0]))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  obtain ⟨S_st2, hs2, hP2⟩ := bs_rdl_ua_2 (cfg := cfg) (h := hInX) (s := S_st1) (size := size) (al := al) (hl1 := hp1_0) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp2_0, hp2_1, hp2_2⟩ := hP2
  obtain ⟨s2_c2, hB_c2⟩ := sfn_align_blocks (cfg := cfg) (hInX := (S_st2).nextH) (sInX := { S_st2 with nextH := (S_st2).nextH + 1, mem := initSArgs (S_st2).mem (locKey (S_st2).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hh, hl90, hl91, heq_c0, hp0_2, hp1_2, hp2_2, S_next0])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hh, hl90, hl91, heq_c0, hp0_2, hp1_2, hp2_2, S_next0]))
  have hc_c2 := (hB_c2).1
  have heq_c2 := (hB_c2).2
  let S_next2 : SState := { s2_c2 with mem := sset (s2_c2).mem (locKey hInX 6) (SVal.u al) }
  obtain ⟨S_st3, hs3, hP3⟩ := bs_rdl_ua_3 (cfg := cfg) (h := hInX) (s := S_next2) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hh, hl90, hl91, heq_c0, heq_c2, hp0_2, hp1_2, hp2_2, S_next0, S_next2])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp3_0, hp3_1, hp3_2⟩ := hP3
  obtain ⟨s2_c3, hB_c3⟩ := sfn_size_blocks (cfg := cfg) (hInX := (S_st3).nextH) (sInX := { S_st3 with nextH := (S_st3).nextH + 1, mem := initSArgs (S_st3).mem (locKey (S_st3).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hh, hl90, hl91, heq_c0, heq_c2, hp0_2, hp1_2, hp2_2, hp3_2, S_next0, S_next2])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hh, hl90, hl91, heq_c0, heq_c2, hp0_2, hp1_2, hp2_2, hp3_2, S_next0, S_next2]))
  have hc_c3 := (hB_c3).1
  have heq_c3 := (hB_c3).2
  let S_next3 : SState := { s2_c3 with mem := sset (s2_c3).mem (locKey hInX 8) (SVal.u size) }
  obtain ⟨S_st4, hs4, hP4⟩ := bs_rdl_ua_4 (cfg := cfg) (h := hInX) (s := S_next3) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hh, hl90, hl91, heq_c0, heq_c2, heq_c3, hp0_2, hp1_2, hp2_2, hp3_2, S_next0, S_next2, S_next3])) (hl6 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hh, hl90, hl91, heq_c0, heq_c2, heq_c3, hp0_2, hp1_2, hp2_2, hp3_2, S_next0, S_next2, S_next3])) (hl8 := (by simp (zetaDelta := true) [S_next3, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega)) (hl91 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hh, hl90, hl91, heq_c0, heq_c2, heq_c3, hp0_2, hp1_2, hp2_2, hp3_2, S_next0, S_next2, S_next3]))
  obtain ⟨hp4_0, hp4_1, hp4_2⟩ := hP4
  obtain ⟨S_st5, hs5, hP5⟩ := bs_rdl_ua_5 (cfg := cfg) (h := hInX) (s := S_st4) (size := size) (al := al) (hl1 := hp4_0) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp5_0, hp5_1, hp5_2⟩ := hP5
  obtain ⟨s2_c5, hB_c5⟩ := sfn_size_blocks (cfg := cfg) (hInX := (S_st5).nextH) (sInX := { S_st5 with nextH := (S_st5).nextH + 1, mem := initSArgs (S_st5).mem (locKey (S_st5).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hp4_0, hp4_1, hp5_0, hp5_1, hh, hl90, hl91, heq_c0, heq_c2, heq_c3, hp0_2, hp1_2, hp2_2, hp3_2, hp4_2, hp5_2, S_next0, S_next2, S_next3])) (hmL := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hp4_0, hp4_1, hp5_0, hp5_1, hh, hl90, hl91, heq_c0, heq_c2, heq_c3, hp0_2, hp1_2, hp2_2, hp3_2, hp4_2, hp5_2, S_next0, S_next2, S_next3]))
  have hc_c5 := (hB_c5).1
  have heq_c5 := (hB_c5).2
  let S_next5 : SState := { s2_c5 with mem := sset (s2_c5).mem (locKey hInX 11) (SVal.u size) }
  obtain ⟨S_st6, hs6, hP6⟩ := bs_rdl_ua_6 (cfg := cfg) (h := hInX) (s := S_next5) (size := size) (al := al) (hl11 := (by simp (zetaDelta := true) [S_next5, slookup_sset_self]))
  obtain ⟨hp6_0, hp6_1⟩ := hP6
  obtain ⟨s2_m25, hffi_m25⟩ := hffi_malloc ({ S_st6 with calls := (S_st6).calls ++ [(25, [((SVal.u (size)))])] })
  let S_next6 : SState := { s2_m25 with calls := (S_st6).calls ++ [(25, [((SVal.u (size)))])], mem := sset (s2_m25).mem (locKey hInX 10) rvMalloc }
  obtain ⟨S_st7, hs7, hP7⟩ := bs_rdl_ua_7 (cfg := cfg) (h := hInX) (s := S_next6) (rvMalloc := rvMalloc) (hl10 := (by simp (zetaDelta := true) [S_next6, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp7_0, hp7_1, hp7_2⟩ := hP7
  obtain ⟨S_st8, hs8, hP8⟩ := bs_rdl_ua_16 (cfg := cfg) (h := hInX) (s := S_st7) (rvMalloc := rvMalloc) (hl0 := hp7_0)
  obtain ⟨hp8_0, hp8_1⟩ := hP8
  have hch_8 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 16 (S_st7) = ((SOutcome.ok rvMalloc S_st8)) :=
    schain_ret_u cfg S_PROG SFN_16 hInX (S_st7) 16 (S_st8) ((Blk.mk 16 [] STm.sRet)) rvMalloc (findSBlk_16_16) hs8 (by rfl) hp8_0
  have hch_7 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 7 (S_next6) = ((SOutcome.ok rvMalloc S_st8)) :=
    schain_goto_u cfg S_PROG SFN_16 hInX (S_next6) 7 (S_st7) ((Blk.mk 7 [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] (STm.sGoto 16))) 16 ((SOutcome.ok rvMalloc S_st8)) 1 (findSBlk_16_7) hs7 (by rfl) (fun f' hf' => hch_8 f' (by omega))
  have hch_6 : ∀ f, ((1 + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 6 (S_next5) = ((SOutcome.ok rvMalloc S_st8)) :=
    schain_call_ext_ret_u cfg S_PROG SFN_16 SFN_25 hInX (S_next5) 6 (S_st6) ((Blk.mk 6 [] (STm.sCallFn 25 [(SRV.sRead (P.mk (SRoot.loc 11) []))] 10 7))) 25 ([(SRV.sRead (P.mk (SRoot.loc 11) []))]) ([((SVal.u (size)))]) 10 7 (rvMalloc) (s2_m25) ((SOutcome.ok rvMalloc S_st8)) (1 + 1) (findSBlk_16_6) hs6 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hp4_0, hp4_1, hp5_0, hp5_1, hp6_0]) (findSFn_25) (by rfl) hffi_m25 (fun f' hf' => hch_7 f' (by omega))
  have hch_5 : ∀ f, ((max ((1 + 1) + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 5 (S_st4) = ((SOutcome.ok rvMalloc S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_16 SFN_8 hInX (S_st4) 5 (S_st5) ((Blk.mk 5 [(SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 12) []))] 11 6))) 8 ([(SRV.sRead (P.mk (SRoot.loc 12) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 11 6 ((SVal.u size)) (s2_c5) ((SOutcome.ok rvMalloc S_st8)) (max ((1 + 1) + 1) 1) (findSBlk_16_5) hs5 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1, hp4_0, hp4_1, hp5_0, hp5_1]) (findSFn_8) (by rfl) (fun f' hf' => hc_c5 f' (by omega)) (fun f' hf' => hch_6 f' (by omega))
  have hch_4 : ∀ f, (((max ((1 + 1) + 1) 1) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 4 (S_next3) = ((SOutcome.ok rvMalloc S_st8)) :=
    schain_switch_u cfg S_PROG SFN_16 hInX (S_next3) 4 (S_st4) ((Blk.mk 4 [(SSt.sAssign 5 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 6) [])) (SRV.sRead (P.mk (SRoot.loc 8) []))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 5) [])) [(0, 10)] 5))) ((SRV.sRead (P.mk (SRoot.loc 5) []))) ([(0, 10)]) 5 (SVal.b true) 1 5 ((SOutcome.ok rvMalloc S_st8)) ((max ((1 + 1) + 1) 1) + 1) (findSBlk_16_4) hs4 (by rfl) (by simp [sevalRV, sreadPlace, hp4_1]) (by decide) (by decide) (fun f' hf' => hch_5 f' (by omega))
  have hch_3 : ∀ f, ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 3 (S_next2) = ((SOutcome.ok rvMalloc S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_16 SFN_8 hInX (S_next2) 3 (S_st3) ((Blk.mk 3 [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 9) []))] 8 4))) 8 ([(SRV.sRead (P.mk (SRoot.loc 9) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 8 4 ((SVal.u size)) (s2_c3) ((SOutcome.ok rvMalloc S_st8)) (max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) (findSBlk_16_3) hs3 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1, hp3_0, hp3_1]) (findSFn_8) (by rfl) (fun f' hf' => hc_c3 f' (by omega)) (fun f' hf' => hch_4 f' (by omega))
  have hch_2 : ∀ f, ((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 2 (S_st1) = ((SOutcome.ok rvMalloc S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_16 SFN_21 hInX (S_st1) 2 (S_st2) ((Blk.mk 2 [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 7) []))] 6 3))) 21 ([(SRV.sRead (P.mk (SRoot.loc 7) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 6 3 ((SVal.u al)) (s2_c2) ((SOutcome.ok rvMalloc S_st8)) (max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) (findSBlk_16_2) hs2 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp2_0, hp2_1]) (findSFn_21) (by rfl) (fun f' hf' => hc_c2 f' (by omega)) (fun f' hf' => hch_3 f' (by omega))
  have hch_1 : ∀ f, (((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 1 (S_next0) = ((SOutcome.ok rvMalloc S_st8)) :=
    schain_switch_u cfg S_PROG SFN_16 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 2) [])) [(0, 13)] 2))) ((SRV.sRead (P.mk (SRoot.loc 2) []))) ([(0, 13)]) 2 (SVal.b true) 1 2 ((SOutcome.ok rvMalloc S_st8)) ((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) (findSBlk_16_1) hs1 (by rfl) (by simp [sevalRV, sreadPlace, hp1_1]) (by decide) (by decide) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((max (((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) + 1) 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_16 hInX 0 (sInX) = ((SOutcome.ok rvMalloc S_st8)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_16 SFN_21 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1))) 21 ([(SRV.sRead (P.mk (SRoot.loc 4) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 3 1 ((SVal.u al)) (s2_c0) ((SOutcome.ok rvMalloc S_st8)) (max (((max ((max (((max ((1 + 1) + 1) 1) + 1) + 1) 1) + 1) 2) + 1) + 1) 2) (findSBlk_16_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1]) (findSFn_21) (by rfl) (fun f' hf' => hc_c0 f' (by omega)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st8), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem bs_rdl_ra_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_rdl_ra_1 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_rdl_ra_2 (rvMalloc : SVal) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some (rvMalloc)) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some (rvMalloc) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_rdl_alloc_fast_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat) (rvMalloc : SVal)
    (hh : hInX < sInX.nextH)
    (hub : cfg.ubChecks = false)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.u size))
    (hl2 : slookup sInX.mem (locKey hInX 2) = some (SVal.u al))
    (hl90 : al ≤ cfg.minAlign)
    (hl91 : al ≤ size)
    (hffi_malloc : ∀ (s_in : SState), ∃ s_out, cfg.ffi 25 [SVal.u size] s_in = .cRet rvMalloc s_out) :
    ∃ s_fin, (∀ f, (((max ((max 1 9) + 1) 2) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 0 (sInX) = ((SOutcome.ok rvMalloc s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(25, [SVal.u size])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_rdl_ra_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1) (hl2 := hl2) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega)) (hside3 := (by simp [locKey] <;> omega)) (hside4 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3⟩ := hP0
  obtain ⟨s2_c0, hB_c0⟩ := sfn_f15_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [((SVal.u (size))), ((SVal.u (al)))] }) (size := size) (al := al) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hh, hub, hl90, hl91, hp0_3])) (hl2 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hh, hub, hl90, hl91, hp0_3])) (hub := hub)
  have hc_c0 := (hB_c0).1
  have heq_c0 := (hB_c0).2
  let S_next0 : SState := { s2_c0 with mem := sset (s2_c0).mem (locKey hInX 3) (SVal.prod [SVal.u size, SVal.u al]) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_rdl_ra_1 (cfg := cfg) (h := hInX) (s := S_next0) (size := size) (al := al) (hl3 := (by simp (zetaDelta := true) [S_next0, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  obtain ⟨s2_c1, hB_c1⟩ := sfn_unix_alloc_fast_blocks (cfg := cfg) (hInX := (S_st1).nextH) (sInX := { S_st1 with nextH := (S_st1).nextH + 1, mem := initSArgs (S_st1).mem (locKey (S_st1).nextH 0) 1 [((SVal.prod [(SVal.u (size)), (SVal.u (al))]))] }) (size := size) (al := al) (rvMalloc := rvMalloc) (hh := (by simp (zetaDelta := true) <;> omega)) (hl1 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1, hh, hub, hl90, hl91, heq_c0, hp0_3, hp1_2, S_next0])) (hl90 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1, hh, hub, hl90, hl91, heq_c0, hp0_3, hp1_2, S_next0])) (hl91 := (by simp (discharger := simp only [locKey] <;> omega) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1, hh, hub, hl90, hl91, heq_c0, hp0_3, hp1_2, S_next0])) (hffi_malloc := hffi_malloc)
  have hc_c1 := (hB_c1).1
  have heq_c1 := (hB_c1).2
  let S_next1 : SState := { s2_c1 with mem := sset (s2_c1).mem (locKey hInX 0) rvMalloc }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_rdl_ra_2 (cfg := cfg) (h := hInX) (s := S_next1) (rvMalloc := rvMalloc) (hl0 := (by simp (zetaDelta := true) [S_next1, slookup_sset_self]))
  obtain ⟨hp2_0, hp2_1⟩ := hP2
  have hch_2 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 2 (S_next1) = ((SOutcome.ok rvMalloc S_st2)) :=
    schain_ret_u cfg S_PROG SFN_3 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [] STm.sRet)) rvMalloc (findSBlk_3_2) hs2 (by rfl) hp2_0
  have hch_1 : ∀ f, ((max 1 9) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 1 (S_next0) = ((SOutcome.ok rvMalloc S_st2)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_3 SFN_16 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 16 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 0 2))) 16 ([(SRV.sRead (P.mk (SRoot.loc 6) []))]) ([((SVal.prod [(SVal.u (size)), (SVal.u (al))]))]) 0 2 (rvMalloc) (s2_c1) ((SOutcome.ok rvMalloc S_st2)) (max 1 9) (findSBlk_3_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2, hp1_0, hp1_1]) (findSFn_16) (by rfl) (fun f' hf' => hc_c1 f' (by omega)) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((max ((max 1 9) + 1) 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_3 hInX 0 (sInX) = ((SOutcome.ok rvMalloc S_st2)) :=
    schain_call_fn_ok_u cfg S_PROG SFN_3 SFN_15 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 15 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 3 1))) 15 ([(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))]) ([((SVal.u (size))), ((SVal.u (al)))]) 3 1 ((SVal.prod [SVal.u size, SVal.u al])) (s2_c0) ((SOutcome.ok rvMalloc S_st2)) (max ((max 1 9) + 1) 2) (findSBlk_3_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hl2, hp0_0, hp0_1, hp0_2]) (findSFn_15) (by rfl) (fun f' hf' => hc_c0 f' (by omega)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st2), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem rdl_alloc_malloc_std_chain (cfg : SConfig) (s : SState)
    (size al : Nat)
    (rvMalloc : SVal)
    (hub : cfg.ubChecks = false)
    (hl90 : al ≤ cfg.minAlign)
    (hl91 : al ≤ size)
    (hffi_malloc : ∀ (s_in : SState), ∃ s_out, cfg.ffi 25 [SVal.u size] s_in = .cRet rvMalloc s_out) :
    ∃ s_fin, (∀ f, (15) ≤ f → sevalFn cfg S_PROG f 3 s [SVal.u size, SVal.u al] = ((SOutcome.ok rvMalloc s_fin))) ∧
      ((s_fin.calls = s.calls ++ [(25, [SVal.u size])])) := by
  obtain ⟨s_fin0, hB_top, hpost0⟩ := sfn_rdl_alloc_fast_blocks (cfg := cfg) (hInX := s.nextH) (sInX := { s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.u size, SVal.u al] }) (size := size) (al := al) (rvMalloc := rvMalloc) (hh := (by simp (zetaDelta := true) <;> omega)) (hub := hub) (hl1 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hl2 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne] <;> omega)) (hl90 := hl90) (hl91 := hl91) (hffi_malloc := hffi_malloc)
  refine ⟨s_fin0, ?_, ?_⟩
  · intro f hf
    have hblk : sevalBlocks cfg S_PROG f SFN_3 s.nextH 0 ({ s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.u size, SVal.u al] }) = ((SOutcome.ok rvMalloc s_fin0)) := hB_top f (by omega)
    exact sevalFn_eq_of_blocks cfg S_PROG SFN_3 3 f s [SVal.u size, SVal.u al] ((SOutcome.ok rvMalloc s_fin0)) findSFn_3 hblk
  · exact hpost0


end StdChain
end MirAlloc
