import MirAllocStdChainBase

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain

theorem locKey_eq_iff (h a b : Nat) : locKey h a = locKey h b ↔ a = b := by
  unfold locKey
  omega

theorem locKey_ne_iff {h1 h2 a b : Nat} (ha : a < 256) (hb : b < 256) :
    (locKey h1 a ≠ locKey h2 b) ↔ (h1 ≠ h2 ∨ a ≠ b) := by
  unfold locKey
  omega

theorem locKey_zero_add (h x : Nat) : locKey h 0 + x = locKey h x := by
  unfold locKey
  omega

theorem locKey_cross_ne {h1 h2 a b : Nat} (hh : h1 ≠ h2) (ha : a < 256) (hb : b < 256) :
    locKey h1 a ≠ locKey h2 b := by
  unfold locKey
  omega

theorem slookup_initSArgs_outside (m : List (Nat × SVal)) (base i : Nat) (vals : List SVal) (k : Nat)
    (hnot : ∀ j, i ≤ j → j - i < vals.length → k ≠ base + j) :
    slookup (initSArgs m base i vals) k = slookup m k := by
  induction vals generalizing i with
  | nil => rfl
  | cons v rest ih =>
      have hhead : k ≠ base + i := hnot i (by omega) (by simp)
      rw [show initSArgs m base i (v :: rest) = sset (initSArgs m base (i + 1) rest) (base + i) v from rfl]
      rw [slookup_sset_ne _ _ _ _ (Ne.symm hhead)]
      apply ih (i + 1)
      intro j hj1 hj2
      exact hnot j (by omega) (by simp only [List.length_cons] at *; omega)

theorem bs_step_size_0 (layoutAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.ptr (layoutAddr))))
    (hm0 : slookup s.mem (layoutAddr) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 0) ≠ (locKey h 1)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 0)])))] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 1) = some ((SVal.ptr (layoutAddr))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 0) (SVal.u (size))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 0)])) = some (SVal.u (size)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hm0, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 0)])))] s = some (({ s with mem := (sset s.mem (locKey h 0) (SVal.u (size))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 0)])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 0) (SVal.u (size))) })) :=
      sevalStmts_cons_assign cfg h 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 0)])) ([]) (s) (SVal.u (size)) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 0) (SVal.u (size))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 0) (SVal.u (size))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hm0, hside0]


theorem sfn_size_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (layoutAddr size al : Nat)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.ptr layoutAddr)) (hmL : slookup sInX.mem layoutAddr = some (SVal.prod [SVal.u size, SVal.u al])) :
    ∃ s_fin, (∀ f, (1) ≤ f → sevalBlocks cfg S_PROG f SFN_8 hInX 0 (sInX) = ((SOutcome.ok (SVal.u size) s_fin))) ∧
      ((s_fin = ({ sInX with mem := (sset sInX.mem (locKey hInX 0) (SVal.u (size))) }))) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_size_0 (cfg := cfg) (h := hInX) (s := sInX) (layoutAddr := layoutAddr) (size := size) (al := al) (hl1 := hl1) (hm0 := hmL) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2⟩ := hP0
  have hch_0 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_8 hInX 0 (sInX) = ((SOutcome.ok (SVal.u size) S_st0)) :=
    schain_ret_u cfg S_PROG SFN_8 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 0)])))] STm.sRet)) (SVal.u size) (findSBlk_8_0) hs0 (by rfl) hp0_0
  refine ⟨(S_st0), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp (zetaDelta := true) [slookup_sset_self, slookup_sset_ne, locKey, hp0_2]


theorem bs_step_alignment_0 (layoutAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.ptr (layoutAddr))))
    (hm0 : slookup s.mem (layoutAddr) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 0) ≠ (locKey h 1)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.u (al))) ∧
      slookup s1.mem (locKey h 1) = some ((SVal.ptr (layoutAddr))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 0) (SVal.u (al))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])) = some (SVal.u (al)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hm0, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] s = some (({ s with mem := (sset s.mem (locKey h 0) (SVal.u (al))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 0) (SVal.u (al))) })) :=
      sevalStmts_cons_assign cfg h 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])) ([]) (s) (SVal.u (al)) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 0) (SVal.u (al))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 0) (SVal.u (al))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hm0, hside0]


theorem sfn_alignment_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (layoutAddr size al : Nat)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.ptr layoutAddr)) (hmL : slookup sInX.mem layoutAddr = some (SVal.prod [SVal.u size, SVal.u al])) :
    ∃ s_fin, (∀ f, (1) ≤ f → sevalBlocks cfg S_PROG f SFN_9 hInX 0 (sInX) = ((SOutcome.ok (SVal.u al) s_fin))) ∧
      ((s_fin = ({ sInX with mem := (sset sInX.mem (locKey hInX 0) (SVal.u (al))) }))) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_alignment_0 (cfg := cfg) (h := hInX) (s := sInX) (layoutAddr := layoutAddr) (size := size) (al := al) (hl1 := hl1) (hm0 := hmL) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2⟩ := hP0
  have hch_0 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_9 hInX 0 (sInX) = ((SOutcome.ok (SVal.u al) S_st0)) :=
    schain_ret_u cfg S_PROG SFN_9 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] STm.sRet)) (SVal.u al) (findSBlk_9_0) hs0 (by rfl) hp0_0
  refine ⟨(S_st0), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp (zetaDelta := true) [slookup_sset_self, slookup_sset_ne, locKey, hp0_2]


theorem bs_step_align_0 (layoutAddr : Nat) (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.ptr (layoutAddr))))
    (hm0 : slookup s.mem (layoutAddr) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 2) ≠ (locKey h 1)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 2 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.ptr (layoutAddr))) ∧
      slookup s1.mem (locKey h 2) = some ((SVal.u (al))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 2) (SVal.u (al))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])) = some (SVal.u (al)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hm0, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 2 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] s = some (({ s with mem := (sset s.mem (locKey h 2) (SVal.u (al))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 2 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 2) (SVal.u (al))) })) :=
      sevalStmts_cons_assign cfg h 2 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])) ([]) (s) (SVal.u (al)) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 2) (SVal.u (al))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 2) (SVal.u (al))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hm0, hside0]


theorem bs_step_align_1 (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.u (al)))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.u (al))) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_align_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (layoutAddr size al : Nat)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.ptr layoutAddr)) (hmL : slookup sInX.mem layoutAddr = some (SVal.prod [SVal.u size, SVal.u al])) :
    ∃ s_fin, (∀ f, ((1 + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_21 hInX 0 (sInX) = ((SOutcome.ok (SVal.u al) s_fin))) ∧
      ((s_fin = ({ sInX with mem := (sset (sset sInX.mem (locKey hInX 2) (SVal.u (al))) (locKey hInX 0) (SVal.u al)) }))) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_align_0 (cfg := cfg) (h := hInX) (s := sInX) (layoutAddr := layoutAddr) (size := size) (al := al) (hl1 := hl1) (hm0 := hmL) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2⟩ := hP0
  let S_next0 : SState := { S_st0 with mem := sset (S_st0).mem (locKey hInX 0) (SVal.u al) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_step_align_1 (cfg := cfg) (h := hInX) (s := S_next0) (al := al) (hl0 := (by simp [S_next0, slookup_sset_self]))
  obtain ⟨hp1_0, hp1_1⟩ := hP1
  have hch_1 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_21 hInX 1 (S_next0) = ((SOutcome.ok (SVal.u al) S_st1)) :=
    schain_ret_u cfg S_PROG SFN_21 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [] STm.sRet)) (SVal.u al) (findSBlk_21_1) hs1 (by rfl) hp1_0
  have hch_0 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_21 hInX 0 (sInX) = ((SOutcome.ok (SVal.u al) S_st1)) :=
    schain_call_pure_ok_u cfg S_PROG SFN_21 SFN_35 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 2 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] (STm.sCallFn 35 [(SRV.sRead (P.mk (SRoot.loc 2) []))] 0 1))) 35 ([(SRV.sRead (P.mk (SRoot.loc 2) []))]) ([((SVal.u (al)))]) 0 1 ((SVal.u al)) (S_st0) ((SOutcome.ok (SVal.u al) S_st1)) 1 (findSBlk_21_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hmL, hp0_0, hp0_1]) (findSFn_35) (by rfl) (pureLeaf_35 (SVal.u al) S_st0) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st1), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp (zetaDelta := true) [slookup_sset_self, slookup_sset_ne, locKey, hp0_2, hp1_1]


theorem bs_step_sizeof_0 (cfg : SConfig) (h : Nat) (s : SState) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.glob 9) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.u cfg.sizeOfUsize)) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 0) (SVal.u (cfg.sizeOfUsize))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.glob 9) [])) = some (SVal.u (cfg.sizeOfUsize)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne]
  have hEval : sevalStmts cfg h [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.glob 9) [])))] s = some (({ s with mem := (sset s.mem (locKey h 0) (SVal.u (cfg.sizeOfUsize))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.glob 9) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 0) (SVal.u (cfg.sizeOfUsize))) })) :=
      sevalStmts_cons_assign cfg h 0 (SRV.sRead (P.mk (SRoot.glob 9) [])) ([]) (s) (SVal.u (cfg.sizeOfUsize)) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 0) (SVal.u (cfg.sizeOfUsize))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 0) (SVal.u (cfg.sizeOfUsize))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, sglobConst]


theorem sfn_size_of_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState) :
    ∃ s_fin, (∀ f, (1) ≤ f → sevalBlocks cfg S_PROG f SFN_42 hInX 0 (sInX) = ((SOutcome.ok (SVal.u cfg.sizeOfUsize) s_fin))) ∧
      ((s_fin = ({ sInX with mem := (sset sInX.mem (locKey hInX 0) (SVal.u (cfg.sizeOfUsize))) }))) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_sizeof_0 (cfg := cfg) (h := hInX) (s := sInX)
  obtain ⟨hp0_0, hp0_1⟩ := hP0
  have hch_0 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_42 hInX 0 (sInX) = ((SOutcome.ok (SVal.u cfg.sizeOfUsize) S_st0)) :=
    schain_ret_u cfg S_PROG SFN_42 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.glob 9) [])))] STm.sRet)) (SVal.u cfg.sizeOfUsize) (findSBlk_42_0) hs0 (by rfl) hp0_0
  refine ⟨(S_st0), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp (zetaDelta := true) [slookup_sset_self, slookup_sset_ne, locKey, hp0_1]


theorem bs_step_null_0 (cfg : SConfig) (h : Nat) (s : SState) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs]


theorem bs_step_null_1 (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.ptr (0))))
    (hside0 : (((locKey h 2) ≠ (locKey h 1)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 2 (SRV.sAgg []))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.ptr (0))) ∧
      slookup s1.mem (locKey h 2) = some ((SVal.prod [])) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 2) (SVal.prod [])) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sAgg []) = some (SVal.prod []) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0]
  have hEval : sevalStmts cfg h [(SSt.sAssign 2 (SRV.sAgg []))] s = some (({ s with mem := (sset s.mem (locKey h 2) (SVal.prod [])) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 2 (SRV.sAgg []))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 2) (SVal.prod [])) })) :=
      sevalStmts_cons_assign cfg h 2 (SRV.sAgg []) ([]) (s) (SVal.prod []) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 2) (SVal.prod [])) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 2) (SVal.prod [])) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hside0]


theorem bs_step_null_2 (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.ptr (0)))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.ptr (0))) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_null_mut_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState) :
    ∃ s_fin, (∀ f, (((1 + 1) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_41 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr 0) s_fin))) ∧
      ((s_fin = ({ sInX with mem := (sset (sset (sset sInX.mem (locKey hInX 1) (SVal.ptr 0)) (locKey hInX 2) (SVal.prod [])) (locKey hInX 0) (SVal.ptr 0)) }))) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_null_0 (cfg := cfg) (h := hInX) (s := sInX)
  have hp0_0 := hP0
  let S_next0 : SState := { S_st0 with mem := sset (S_st0).mem (locKey hInX 1) (SVal.ptr 0) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_step_null_1 (cfg := cfg) (h := hInX) (s := S_next0) (hl1 := (by simp [S_next0, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp1_0, hp1_1, hp1_2⟩ := hP1
  let S_next1 : SState := { S_st1 with mem := sset (S_st1).mem (locKey hInX 0) ((SVal.ptr (0))) }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_step_null_2 (cfg := cfg) (h := hInX) (s := S_next1) (hl0 := (by simp [S_next1, slookup_sset_self]))
  obtain ⟨hp2_0, hp2_1⟩ := hP2
  have hch_2 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_41 hInX 2 (S_next1) = ((SOutcome.ok (SVal.ptr 0) S_st2)) :=
    schain_ret_u cfg S_PROG SFN_41 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [] STm.sRet)) (SVal.ptr 0) (findSBlk_41_2) hs2 (by rfl) hp2_0
  have hch_1 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_41 hInX 1 (S_next0) = ((SOutcome.ok (SVal.ptr 0) S_st2)) :=
    schain_call_pure_ok_u cfg S_PROG SFN_41 SFN_55 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 2 (SRV.sAgg []))] (STm.sCallFn 55 [(SRV.sRead (P.mk (SRoot.loc 1) [])), (SRV.sRead (P.mk (SRoot.loc 2) []))] 0 2))) 55 ([(SRV.sRead (P.mk (SRoot.loc 1) [])), (SRV.sRead (P.mk (SRoot.loc 2) []))]) ([((SVal.ptr (0))), ((SVal.prod []))]) 0 2 (((SVal.ptr (0)))) (S_st1) ((SOutcome.ok (SVal.ptr 0) S_st2)) 1 (findSBlk_41_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hp1_0, hp1_1]) (findSFn_55) (by rfl) (pureLeaf_55 ((SVal.ptr (0))) ((SVal.prod [])) S_st1) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((1 + 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_41 hInX 0 (sInX) = ((SOutcome.ok (SVal.ptr 0) S_st2)) :=
    schain_call_pure_ok_u cfg S_PROG SFN_41 SFN_54 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [] (STm.sCallFn 54 [(SRV.sConst (SConst.cU 0))] 1 1))) 54 ([(SRV.sConst (SConst.cU 0))]) ([(SVal.u (0))]) 1 1 ((SVal.ptr 0)) (S_st0) ((SOutcome.ok (SVal.ptr 0) S_st2)) (1 + 1) (findSBlk_41_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt]) (findSFn_54) (by rfl) (pureLeaf_54 0 S_st0) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st2), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp (zetaDelta := true) [slookup_sset_self, slookup_sset_ne, locKey, hp0_0, hp1_2, hp2_1]


theorem bs_step_f15_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.u (size))))
    (hl2 : slookup s.mem (locKey h 2) = some ((SVal.u (al))))
    (hside0 : (((locKey h 10) ≠ (locKey h 1))))
    (hside1 : (((locKey h 3) ≠ (locKey h 1))))
    (hside2 : (((locKey h 10) ≠ (locKey h 2))))
    (hside3 : (((locKey h 3) ≠ (locKey h 2))))
    (hside4 : (((locKey h 10) ≠ (locKey h 3))))
    (hub : cfg.ubChecks = false) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 10 SRV.sUbChecks), (SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 10) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 2) = some ((SVal.u (al))) ∧
      slookup s1.mem (locKey h 3) = some ((SVal.b false)) ∧
      s1 = ({ s with mem := (sset (sset s.mem (locKey h 10) (SVal.b (cfg.ubChecks))) (locKey h 3) (SVal.b (cfg.ubChecks))) })) := by
  have he0 : sevalRV cfg (s) h SRV.sUbChecks = some (SVal.b (cfg.ubChecks)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hub]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 10) (SVal.b (cfg.ubChecks))) })) h (SRV.sRead (P.mk (SRoot.loc 10) [])) = some (SVal.b (cfg.ubChecks)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hub]
  have hEval : sevalStmts cfg h [(SSt.sAssign 10 SRV.sUbChecks), (SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 10) [])))] s = some (({ s with mem := (sset (sset s.mem (locKey h 10) (SVal.b (cfg.ubChecks))) (locKey h 3) (SVal.b (cfg.ubChecks))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 10 SRV.sUbChecks), (SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 10) [])))] s = sevalStmts cfg h [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 10) [])))] (({ s with mem := (sset s.mem (locKey h 10) (SVal.b (cfg.ubChecks))) })) :=
      sevalStmts_cons_assign cfg h 10 SRV.sUbChecks ([(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 10) [])))]) (s) (SVal.b (cfg.ubChecks)) he0
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset s.mem (locKey h 10) (SVal.b (cfg.ubChecks))) (locKey h 3) (SVal.b (cfg.ubChecks))) })) :=
        sevalStmts_cons_assign cfg h 3 (SRV.sRead (P.mk (SRoot.loc 10) [])) ([]) (({ s with mem := (sset s.mem (locKey h 10) (SVal.b (cfg.ubChecks))) })) (SVal.b (cfg.ubChecks)) he1
      _ = some (({ s with mem := (sset (sset s.mem (locKey h 10) (SVal.b (cfg.ubChecks))) (locKey h 3) (SVal.b (cfg.ubChecks))) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset s.mem (locKey h 10) (SVal.b (cfg.ubChecks))) (locKey h 3) (SVal.b (cfg.ubChecks))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hub, hub]


theorem bs_step_f15_4 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.u (size))))
    (hl2 : slookup s.mem (locKey h 2) = some ((SVal.u (al))))
    (hside0 : (((locKey h 7) ≠ (locKey h 2))))
    (hside1 : (((locKey h 8) ≠ (locKey h 7))))
    (hside2 : (((locKey h 9) ≠ (locKey h 7))))
    (hside3 : (((locKey h 7) ≠ (locKey h 0))))
    (hside4 : (((locKey h 9) ≠ (locKey h 0))))
    (hside5 : (((locKey h 8) ≠ (locKey h 0))))
    (hside6 : (((locKey h 7) ≠ (locKey h 1))))
    (hside7 : (((locKey h 9) ≠ (locKey h 1))))
    (hside8 : (((locKey h 8) ≠ (locKey h 1))))
    (hside9 : (((locKey h 0) ≠ (locKey h 1))))
    (hside10 : (((locKey h 9) ≠ (locKey h 2))))
    (hside11 : (((locKey h 8) ≠ (locKey h 2))))
    (hside12 : (((locKey h 0) ≠ (locKey h 2)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 9 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) [])))), (SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 1) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 2) = some ((SVal.u (al))) ∧
      s1 = ({ s with mem := (sset (sset (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) (locKey h 8) (SVal.u (al))) (locKey h 0) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [])) = some (SVal.u (size)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11, hside12]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 7) (SVal.u (size))) })) h (SRV.sRead (P.mk (SRoot.loc 2) [])) = some (SVal.u (al)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11, hside12]
  have he2 : sevalRV cfg (({ s with mem := (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) })) h (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) []))) = some (SVal.u (al)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11, hside12]
  have he3 : sevalRV cfg (({ s with mem := (sset (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) (locKey h 8) (SVal.u (al))) })) h (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]) = some (SVal.prod [(SVal.u (size)), (SVal.u (al))]) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11, hside12]
  have hEval : sevalStmts cfg h [(SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 9 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) [])))), (SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))] s = some (({ s with mem := (sset (sset (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) (locKey h 8) (SVal.u (al))) (locKey h 0) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 9 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) [])))), (SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))] s = sevalStmts cfg h [(SSt.sAssign 9 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) [])))), (SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))] (({ s with mem := (sset s.mem (locKey h 7) (SVal.u (size))) })) :=
      sevalStmts_cons_assign cfg h 7 (SRV.sRead (P.mk (SRoot.loc 1) [])) ([(SSt.sAssign 9 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) [])))), (SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))]) (s) (SVal.u (size)) he0
      _ = sevalStmts cfg h [(SSt.sAssign 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) [])))), (SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))] (({ s with mem := (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) })) :=
        sevalStmts_cons_assign cfg h 9 (SRV.sRead (P.mk (SRoot.loc 2) [])) ([(SSt.sAssign 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) [])))), (SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))]) (({ s with mem := (sset s.mem (locKey h 7) (SVal.u (size))) })) (SVal.u (al)) he1
      _ = sevalStmts cfg h [(SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))] (({ s with mem := (sset (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) (locKey h 8) (SVal.u (al))) })) :=
        sevalStmts_cons_assign cfg h 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) []))) ([(SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))]) (({ s with mem := (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) })) (SVal.u (al)) he2
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) (locKey h 8) (SVal.u (al))) (locKey h 0) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) :=
        sevalStmts_cons_assign cfg h 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]) ([]) (({ s with mem := (sset (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) (locKey h 8) (SVal.u (al))) })) (SVal.prod [(SVal.u (size)), (SVal.u (al))]) he3
      _ = some (({ s with mem := (sset (sset (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) (locKey h 8) (SVal.u (al))) (locKey h 0) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset (sset (sset s.mem (locKey h 7) (SVal.u (size))) (locKey h 9) (SVal.u (al))) (locKey h 8) (SVal.u (al))) (locKey h 0) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl2, hside0, hside1, hside2, hside3, hside4, hside5, hside6, hside7, hside8, hside9, hside10, hside11, hside12]


theorem sfn_f15_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.u size)) (hl2 : slookup sInX.mem (locKey hInX 2) = some (SVal.u al)) (hub : cfg.ubChecks = false) :
    ∃ s_fin, (∀ f, ((1 + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_15 hInX 0 (sInX) = ((SOutcome.ok (SVal.prod [SVal.u size, SVal.u al]) s_fin))) ∧
      ((s_fin = ({ sInX with mem := (sset (sset (sset (sset (sset (sset sInX.mem (locKey hInX 10) (SVal.b (cfg.ubChecks))) (locKey hInX 3) (SVal.b (cfg.ubChecks))) (locKey hInX 7) (SVal.u (size))) (locKey hInX 9) (SVal.u (al))) (locKey hInX 8) (SVal.u (al))) (locKey hInX 0) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) }))) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_f15_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1) (hl2 := hl2) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega)) (hside3 := (by simp [locKey] <;> omega)) (hside4 := (by simp [locKey] <;> omega)) (hub := hub)
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3⟩ := hP0
  obtain ⟨S_st1, hs1, hP1⟩ := bs_step_f15_4 (cfg := cfg) (h := hInX) (s := S_st0) (size := size) (al := al) (hl1 := hp0_0) (hl2 := hp0_1) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega)) (hside3 := (by simp [locKey] <;> omega)) (hside4 := (by simp [locKey] <;> omega)) (hside5 := (by simp [locKey] <;> omega)) (hside6 := (by simp [locKey] <;> omega)) (hside7 := (by simp [locKey] <;> omega)) (hside8 := (by simp [locKey] <;> omega)) (hside9 := (by simp [locKey] <;> omega)) (hside10 := (by simp [locKey] <;> omega)) (hside11 := (by simp [locKey] <;> omega)) (hside12 := (by simp [locKey] <;> omega))
  obtain ⟨hp1_0, hp1_1, hp1_2, hp1_3⟩ := hP1
  have hch_1 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_15 hInX 4 (S_st0) = ((SOutcome.ok (SVal.prod [SVal.u size, SVal.u al]) S_st1)) :=
    schain_ret_u cfg S_PROG SFN_15 hInX (S_st0) 4 (S_st1) ((Blk.mk 4 [(SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 9 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) [])))), (SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))] STm.sRet)) (SVal.prod [SVal.u size, SVal.u al]) (findSBlk_15_4) hs1 (by rfl) hp1_0
  have hch_0 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_15 hInX 0 (sInX) = ((SOutcome.ok (SVal.prod [SVal.u size, SVal.u al]) S_st1)) :=
    schain_switch_u cfg S_PROG SFN_15 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 10 SRV.sUbChecks), (SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 10) [])))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 3) [])) [(0, 4)] 1))) ((SRV.sRead (P.mk (SRoot.loc 3) []))) ([(0, 4)]) 1 (SVal.b false) 0 4 ((SOutcome.ok (SVal.prod [SVal.u size, SVal.u al]) S_st1)) 1 (findSBlk_15_0) hs0 (by rfl) (by simp [sevalRV, sreadPlace, hp0_2]) (by decide) (by decide) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st1), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp (zetaDelta := true) [slookup_sset_self, slookup_sset_ne, locKey, hp0_3, hp1_3]


theorem bs_step_f17_0 (pAddr : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.ptr (pAddr))))
    (hside0 : (((locKey h 4) ≠ (locKey h 1))))
    (hside1 : (((locKey h 3) ≠ (locKey h 1))))
    (hside2 : (((locKey h 4) ≠ (locKey h 3)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 4) []))))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.ptr (pAddr))) ∧
      slookup s1.mem (locKey h 3) = some ((SVal.ptr (pAddr))) ∧
      s1 = ({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 3) (SVal.ptr (pAddr))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [])) = some (SVal.ptr (pAddr)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0, hside1, hside2]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })) h (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 4) []))) = some (SVal.ptr (pAddr)) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0, hside1, hside2]
  have hEval : sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 4) []))))] s = some (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 3) (SVal.ptr (pAddr))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 4) []))))] s = sevalStmts cfg h [(SSt.sAssign 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 4) []))))] (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })) :=
      sevalStmts_cons_assign cfg h 4 (SRV.sRead (P.mk (SRoot.loc 1) [])) ([(SSt.sAssign 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 4) []))))]) (s) (SVal.ptr (pAddr)) he0
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 3) (SVal.ptr (pAddr))) })) :=
        sevalStmts_cons_assign cfg h 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 4) []))) ([]) (({ s with mem := (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) })) (SVal.ptr (pAddr)) he1
      _ = some (({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 3) (SVal.ptr (pAddr))) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset s.mem (locKey h 4) (SVal.ptr (pAddr))) (locKey h 3) (SVal.ptr (pAddr))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hside0, hside1, hside2]


theorem bs_step_f17_1 (cfg : SConfig) (h : Nat) (s : SState)
    (hl0 : slookup s.mem (locKey h 0) = some ((SVal.prod []))) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (slookup s1.mem (locKey h 0) = some ((SVal.prod [])) ∧
      s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl0]


theorem sfn_f17_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (pAddr : Nat)
    (hfree : ∀ (p : SVal) (s_in : SState), ∃ s_out, cfg.ffi 26 [p] s_in = .cRet (SVal.prod []) s_out)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.ptr pAddr)) :
    ∃ s_fin, (∀ f, ((1 + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_17 hInX 0 (sInX) = ((SOutcome.ok (SVal.prod []) s_fin))) ∧
      (True) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_f17_0 (cfg := cfg) (h := hInX) (s := sInX) (pAddr := pAddr) (hl1 := hl1) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2⟩ := hP0
  obtain ⟨s2_f17, hffi_f17⟩ := hfree (((SVal.ptr (pAddr)))) ({ S_st0 with calls := (S_st0).calls ++ [(26, [((SVal.ptr (pAddr)))])] })
  let S_next0 : SState := { s2_f17 with calls := (S_st0).calls ++ [(26, [((SVal.ptr (pAddr)))])], mem := sset (s2_f17).mem (locKey hInX 0) (SVal.prod []) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_step_f17_1 (cfg := cfg) (h := hInX) (s := S_next0) (hl0 := (by simp [S_next0, slookup_sset_self]))
  obtain ⟨hp1_0, hp1_1⟩ := hP1
  have hch_1 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_17 hInX 1 (S_next0) = ((SOutcome.ok (SVal.prod []) S_st1)) :=
    schain_ret_u cfg S_PROG SFN_17 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [] STm.sRet)) (SVal.prod []) (findSBlk_17_1) hs1 (by rfl) hp1_0
  have hch_0 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_17 hInX 0 (sInX) = ((SOutcome.ok (SVal.prod []) S_st1)) :=
    schain_call_ext_ret_u cfg S_PROG SFN_17 SFN_26 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 3 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 4) []))))] (STm.sCallFn 26 [(SRV.sRead (P.mk (SRoot.loc 3) []))] 0 1))) 26 ([(SRV.sRead (P.mk (SRoot.loc 3) []))]) ([((SVal.ptr (pAddr)))]) 0 1 ((SVal.prod [])) (s2_f17) ((SOutcome.ok (SVal.prod []) S_st1)) 1 (findSBlk_17_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1]) (findSFn_26) (by rfl) hffi_f17 (fun f' hf' => hch_1 f' (by omega))
  refine ⟨(S_st1), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · trivial


theorem bs_step_rt_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem bs_step_rt_1 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hl3 : slookup s.mem (locKey h 3) = some ((SVal.u (size))))
    (hside0 : (((locKey h 6) ≠ (locKey h 1))))
    (hside1 : (((locKey h 6) ≠ (locKey h 3)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 3) = some ((SVal.u (size))) ∧
      slookup s1.mem (locKey h 6) = some ((SVal.ptr ((locKey h 1)))) ∧
      s1 = ({ s with mem := (sset s.mem (locKey h 6) (SVal.ptr ((locKey h 1)))) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRef (P.mk (SRoot.loc 1) [])) = some (SVal.ptr ((locKey h 1))) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hl3, hside0, hside1]
  have hEval : sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = some (({ s with mem := (sset s.mem (locKey h 6) (SVal.ptr ((locKey h 1)))) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] s = sevalStmts cfg h [] (({ s with mem := (sset s.mem (locKey h 6) (SVal.ptr ((locKey h 1)))) })) :=
      sevalStmts_cons_assign cfg h 6 (SRV.sRef (P.mk (SRoot.loc 1) [])) ([]) (s) (SVal.ptr ((locKey h 1))) he0
      _ = some (({ s with mem := (sset s.mem (locKey h 6) (SVal.ptr ((locKey h 1)))) })) := by rfl
  refine ⟨(({ s with mem := (sset s.mem (locKey h 6) (SVal.ptr ((locKey h 1)))) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hl3, hside0, hside1]


theorem bs_step_rt_2 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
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


theorem sfn_rt_error_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat)
    (hh : hInX < sInX.nextH)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.prod [SVal.u size, SVal.u al]))
    (hdiv22 : ∀ (args : List SVal) (s_in : SState), ∃ sD, cfg.ffi 22 args s_in = .cDiv sD) :
    ∃ s_fin, (∀ f, (((max ((max 1 2) + 1) 1) + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_13 hInX 0 (sInX) = ((SOutcome.extDiv 22 [((SVal.u (size))), ((SVal.u (al)))] s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(22, [((SVal.u (size))), ((SVal.u (al)))])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_rt_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1) (hside0 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2⟩ := hP0
  obtain ⟨s2_c0, hB_c0⟩ := sfn_size_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne])) (hmL := (by rw [slookup_initSArgs_outside _ _ _ _ _ (by intro j hj1 hj2; simp_all (zetaDelta := true) [locKey, List.length_cons, List.length_nil] <;> omega)]; simp (zetaDelta := true) [slookup_sset_self, slookup_sset_ne, locKey_zero_add, locKey_eq_iff, locKey_ne_iff, hl1, hp0_0, hp0_1]))
  have hc_c0 := (hB_c0).1
  have heq_c0 := (hB_c0).2
  let S_next0 : SState := { s2_c0 with mem := sset (s2_c0).mem (locKey hInX 3) (SVal.u size) }
  obtain ⟨S_st1, hs1, hP1⟩ := bs_step_rt_1 (cfg := cfg) (h := hInX) (s := S_next0) (size := size) (al := al) (hl1 := (by simp (zetaDelta := true) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, ne_of_lt, ne_of_gt, hl1, hp0_0, hp0_1, hh, heq_c0, hp0_2] <;> (try omega))) (hl3 := (by simp [S_next0, slookup_sset_self])) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega))
  obtain ⟨hp1_0, hp1_1, hp1_2, hp1_3⟩ := hP1
  obtain ⟨s2_c1, hB_c1⟩ := sfn_align_blocks (cfg := cfg) (hInX := (S_st1).nextH) (sInX := { S_st1 with nextH := (S_st1).nextH + 1, mem := initSArgs (S_st1).mem (locKey (S_st1).nextH 0) 1 [((SVal.ptr ((locKey hInX 1))))] }) (layoutAddr := (locKey hInX 1)) (size := size) (al := al) (hl1 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne])) (hmL := (by rw [slookup_initSArgs_outside _ _ _ _ _ (by intro j hj1 hj2; simp_all (zetaDelta := true) [locKey, List.length_cons, List.length_nil] <;> omega)]; simp (zetaDelta := true) [slookup_sset_self, slookup_sset_ne, locKey_zero_add, locKey_eq_iff, locKey_ne_iff, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp1_2]))
  have hc_c1 := (hB_c1).1
  have heq_c1 := (hB_c1).2
  let S_next1 : SState := { s2_c1 with mem := sset (s2_c1).mem (locKey hInX 5) (SVal.u al) }
  obtain ⟨S_st2, hs2, hP2⟩ := bs_step_rt_2 (cfg := cfg) (h := hInX) (s := S_next1) (size := size) (al := al) (hl3 := (by simp (zetaDelta := true) [slookup_sset_self, slookup_sset_ne, initSArgs, locKey_eq_iff, locKey_ne_iff, locKey_zero_add, ne_of_lt, ne_of_gt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp1_2, hh, heq_c0, heq_c1, hp0_2, hp1_3] <;> (try omega))) (hl5 := (by simp [S_next1, slookup_sset_self]))
  obtain ⟨hp2_0, hp2_1, hp2_2⟩ := hP2
  obtain ⟨sD_rt, hffi_rt⟩ := hdiv22 [((SVal.u (size))), ((SVal.u (al)))] ({ S_st2 with calls := (S_st2).calls ++ [(22, [((SVal.u (size))), ((SVal.u (al)))])] })
  have hch_2 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_13 hInX 2 (S_next1) = ((SOutcome.extDiv 22 [((SVal.u (size))), ((SVal.u (al)))] { sD_rt with calls := (S_st2).calls ++ [(22, [((SVal.u (size))), ((SVal.u (al)))])] })) :=
    schain_call_ext_div_u cfg S_PROG SFN_13 SFN_22 hInX (S_next1) 2 (S_st2) ((Blk.mk 2 [] (STm.sCallFn 22 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 2 3))) 22 ([(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))]) ([((SVal.u (size))), ((SVal.u (al)))]) 2 3 (sD_rt) (findSBlk_13_2) hs2 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp1_2, hp2_0, hp2_1]) (findSFn_22) (by rfl) hffi_rt
  have hch_1 : ∀ f, ((max 1 2) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_13 hInX 1 (S_next0) = ((SOutcome.extDiv 22 [((SVal.u (size))), ((SVal.u (al)))] { sD_rt with calls := (S_st2).calls ++ [(22, [((SVal.u (size))), ((SVal.u (al)))])] })) :=
    schain_call_fn_ok_u cfg S_PROG SFN_13 SFN_21 hInX (S_next0) 1 (S_st1) ((Blk.mk 1 [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 5 2))) 21 ([(SRV.sRead (P.mk (SRoot.loc 6) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 5 2 ((SVal.u al)) (s2_c1) ((SOutcome.extDiv 22 [((SVal.u (size))), ((SVal.u (al)))] { sD_rt with calls := (S_st2).calls ++ [(22, [((SVal.u (size))), ((SVal.u (al)))])] })) (max 1 2) (findSBlk_13_1) hs1 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp1_0, hp1_1, hp1_2]) (findSFn_21) (by rfl) (fun f' hf' => hc_c1 f' (by omega)) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((max ((max 1 2) + 1) 1) + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_13 hInX 0 (sInX) = ((SOutcome.extDiv 22 [((SVal.u (size))), ((SVal.u (al)))] { sD_rt with calls := (S_st2).calls ++ [(22, [((SVal.u (size))), ((SVal.u (al)))])] })) :=
    schain_call_fn_ok_u cfg S_PROG SFN_13 SFN_8 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1))) 8 ([(SRV.sRead (P.mk (SRoot.loc 4) []))]) ([((SVal.ptr ((locKey hInX 1))))]) 3 1 ((SVal.u size)) (s2_c0) ((SOutcome.extDiv 22 [((SVal.u (size))), ((SVal.u (al)))] { sD_rt with calls := (S_st2).calls ++ [(22, [((SVal.u (size))), ((SVal.u (al)))])] })) (max ((max 1 2) + 1) 1) (findSBlk_13_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1]) (findSFn_8) (by rfl) (fun f' hf' => hc_c0 f' (by omega)) (fun f' hf' => hch_1 f' (by omega))
  refine ⟨({ sD_rt with calls := (S_st2).calls ++ [(22, [((SVal.u (size))), ((SVal.u (al)))])] }), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem bs_step_hae_0 (size : Nat) (al : Nat) (cfg : SConfig) (h : Nat) (s : SState)
    (hl1 : slookup s.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])))
    (hside0 : (((locKey h 3) ≠ (locKey h 1))))
    (hside1 : (((locKey h 2) ≠ (locKey h 1))))
    (hside2 : (((locKey h 2) ≠ (locKey h 3))))
    (hside3 : (((locKey h 3) ≠ (locKey h 2)))) :
    ∃ s1, sevalStmts cfg h [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 2 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 3) []))]))] s = some s1 ∧
      (slookup s1.mem (locKey h 1) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 3) = some ((SVal.prod [(SVal.u (size)), (SVal.u (al))])) ∧
      slookup s1.mem (locKey h 2) = some ((SVal.prod [(SVal.prod [(SVal.u (size)), (SVal.u (al))])])) ∧
      s1 = ({ s with mem := (sset (sset s.mem (locKey h 3) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) (locKey h 2) (SVal.prod [(SVal.prod [(SVal.u (size)), (SVal.u (al))])])) })) := by
  have he0 : sevalRV cfg (s) h (SRV.sRead (P.mk (SRoot.loc 1) [])) = some (SVal.prod [(SVal.u (size)), (SVal.u (al))]) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0, hside1, hside2, hside3]
  have he1 : sevalRV cfg (({ s with mem := (sset s.mem (locKey h 3) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) h (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 3) []))]) = some (SVal.prod [(SVal.prod [(SVal.u (size)), (SVal.u (al))])]) := by
    simp [sevalRV, sevalRVList, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, slookup_sset_self, slookup_sset_ne, hl1, hside0, hside1, hside2, hside3]
  have hEval : sevalStmts cfg h [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 2 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 3) []))]))] s = some (({ s with mem := (sset (sset s.mem (locKey h 3) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) (locKey h 2) (SVal.prod [(SVal.prod [(SVal.u (size)), (SVal.u (al))])])) })) := by
    calc sevalStmts cfg h [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 2 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 3) []))]))] s = sevalStmts cfg h [(SSt.sAssign 2 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 3) []))]))] (({ s with mem := (sset s.mem (locKey h 3) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) :=
      sevalStmts_cons_assign cfg h 3 (SRV.sRead (P.mk (SRoot.loc 1) [])) ([(SSt.sAssign 2 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 3) []))]))]) (s) (SVal.prod [(SVal.u (size)), (SVal.u (al))]) he0
      _ = sevalStmts cfg h [] (({ s with mem := (sset (sset s.mem (locKey h 3) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) (locKey h 2) (SVal.prod [(SVal.prod [(SVal.u (size)), (SVal.u (al))])])) })) :=
        sevalStmts_cons_assign cfg h 2 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 3) []))]) ([]) (({ s with mem := (sset s.mem (locKey h 3) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) })) (SVal.prod [(SVal.prod [(SVal.u (size)), (SVal.u (al))])]) he1
      _ = some (({ s with mem := (sset (sset s.mem (locKey h 3) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) (locKey h 2) (SVal.prod [(SVal.prod [(SVal.u (size)), (SVal.u (al))])])) })) := by rfl
  refine ⟨(({ s with mem := (sset (sset s.mem (locKey h 3) (SVal.prod [(SVal.u (size)), (SVal.u (al))])) (locKey h 2) (SVal.prod [(SVal.prod [(SVal.u (size)), (SVal.u (al))])])) })), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs, hl1, hside0, hside1, hside2, hside3]


theorem sfn_handle_alloc_error_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (size al : Nat)
    (hl1 : slookup sInX.mem (locKey hInX 1) = some (SVal.prod [SVal.u size, SVal.u al]))
    (hdiv22 : ∀ (args : List SVal) (s_in : SState), ∃ sD, cfg.ffi 22 args s_in = .cDiv sD) :
    ∃ s_fin, (∀ f, ((4 + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_2 hInX 0 (sInX) = ((SOutcome.extDiv 22 [((SVal.u (size))), ((SVal.u (al)))] s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(22, [((SVal.u (size))), ((SVal.u (al)))])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_hae_0 (cfg := cfg) (h := hInX) (s := sInX) (size := size) (al := al) (hl1 := hl1) (hside0 := (by simp [locKey] <;> omega)) (hside1 := (by simp [locKey] <;> omega)) (hside2 := (by simp [locKey] <;> omega)) (hside3 := (by simp [locKey] <;> omega))
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3⟩ := hP0
  obtain ⟨sD_hae, hB_hae⟩ := sfn_rt_error_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [((SVal.prod [(SVal.u (size)), (SVal.u (al))]))] }) (size := size) (al := al) (hh := (by simp <;> omega)) (hl1 := (by simp [initSArgs, locKey, slookup_sset_self, slookup_sset_ne])) (hdiv22 := hdiv22)
  have hc_hae := (hB_hae).1
  have hch_0 : ∀ f, (4 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_2 hInX 0 (sInX) = ((SOutcome.extDiv 22 [((SVal.u (size))), ((SVal.u (al)))] sD_hae)) :=
    schain_call_fn_ext_div_u cfg S_PROG SFN_2 SFN_13 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 2 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 3) []))]))] (STm.sCallFn 13 [(SRV.sRead (P.mk (SRoot.loc 2) [(SStep.field 0)]))] 0 1))) 13 ([(SRV.sRead (P.mk (SRoot.loc 2) [(SStep.field 0)]))]) ([((SVal.prod [(SVal.u (size)), (SVal.u (al))]))]) 0 1 22 ([((SVal.u (size))), ((SVal.u (al)))]) (sD_hae) 4 (findSBlk_2_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt, hl1, hp0_0, hp0_1, hp0_2]) (findSFn_13) (by rfl) hc_hae
  refine ⟨(sD_hae), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem bs_step_ai_0 (cfg : SConfig) (h : Nat) (s : SState) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs]


theorem bs_step_pa_0 (cfg : SConfig) (h : Nat) (s : SState) :
    ∃ s1, sevalStmts cfg h [] s = some s1 ∧
      (s1 = s) := by
  have hEval : sevalStmts cfg h [] s = some (s) := by
    rfl
  refine ⟨(s), hEval, ?_⟩
  simp [slookup_sset_self, slookup_sset_ne, initSArgs]


theorem sfn_abort_internal_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (hdiv31 : ∀ (args : List SVal) (s_in : SState), ∃ sD, cfg.ffi 31 args s_in = .cDiv sD) :
    ∃ s_fin, (∀ f, (1) ≤ f → sevalBlocks cfg S_PROG f SFN_19 hInX 0 (sInX) = ((SOutcome.extDiv 31 [] s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(31, [])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_ai_0 (cfg := cfg) (h := hInX) (s := sInX)
  have hp0_0 := hP0
  obtain ⟨sD_ai, hffi_ai⟩ := hdiv31 [] ({ S_st0 with calls := (S_st0).calls ++ [(31, [])] })
  have hch_0 : ∀ f, 1 ≤ f → sevalBlocks cfg S_PROG f SFN_19 hInX 0 (sInX) = ((SOutcome.extDiv 31 [] { sD_ai with calls := (S_st0).calls ++ [(31, [])] })) :=
    schain_call_ext_div_u cfg S_PROG SFN_19 SFN_31 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [] (STm.sCallFn 31 [] 0 1))) 31 ([]) ([]) 0 1 (sD_ai) (findSBlk_19_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt]) (findSFn_31) (by rfl) hffi_ai
  refine ⟨({ sD_ai with calls := (S_st0).calls ++ [(31, [])] }), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem sfn_process_abort_blocks (cfg : SConfig) (hInX : Nat) (sInX : SState)
    (hdiv31 : ∀ (args : List SVal) (s_in : SState), ∃ sD, cfg.ffi 31 args s_in = .cDiv sD) :
    ∃ s_fin, (∀ f, ((1 + 1)) ≤ f → sevalBlocks cfg S_PROG f SFN_6 hInX 0 (sInX) = ((SOutcome.extDiv 31 [] s_fin))) ∧
      ((s_fin.calls = sInX.calls ++ [(31, [])])) := by
  obtain ⟨S_st0, hs0, hP0⟩ := bs_step_pa_0 (cfg := cfg) (h := hInX) (s := sInX)
  have hp0_0 := hP0
  obtain ⟨sD_pa, hB_pa⟩ := sfn_abort_internal_blocks (cfg := cfg) (hInX := (S_st0).nextH) (sInX := { S_st0 with nextH := (S_st0).nextH + 1, mem := initSArgs (S_st0).mem (locKey (S_st0).nextH 0) 1 [] }) (hdiv31 := hdiv31)
  have hc_pa := (hB_pa).1
  have hch_0 : ∀ f, (1 + 1) ≤ f → sevalBlocks cfg S_PROG f SFN_6 hInX 0 (sInX) = ((SOutcome.extDiv 31 [] sD_pa)) :=
    schain_call_fn_ext_div_u cfg S_PROG SFN_6 SFN_19 hInX (sInX) 0 (S_st0) ((Blk.mk 0 [] (STm.sCallFn 19 [] 0 1))) 19 ([]) ([]) 0 1 31 ([]) (sD_pa) 1 (findSBlk_6_0) hs0 (by rfl) (by simp [sevalRVList, sevalRV, sreadPlace, saddrOfPlace, sreadPurePath, sgetField, sglobConst, sevalBin, sevalConst, sdiscOf, nthOpt]) (findSFn_19) (by rfl) hc_pa
  refine ⟨(sD_pa), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · simp_all (zetaDelta := true) [List.append_assoc]


theorem handle_alloc_error_std_chain (cfg : SConfig) (s : SState) (size al : Nat)
    (hdiv22 : ∀ (args : List SVal) (s_in : SState), ∃ sD, cfg.ffi 22 args s_in = .cDiv sD) :
    ∃ s_fin, (∀ f, 9 ≤ f → sevalFn cfg S_PROG f 2 s [SVal.prod [SVal.u size, SVal.u al]] = .extDiv 22 [SVal.u size, SVal.u al] s_fin) ∧
      (s_fin.calls = s.calls ++ [(22, [SVal.u size, SVal.u al])]) := by
  have hl1_e : slookup ({ s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.prod [SVal.u size, SVal.u al]] } : SState).mem (locKey s.nextH 1) = some (SVal.prod [SVal.u size, SVal.u al]) := by
    simp [initSArgs, locKey, slookup_sset_self]
  obtain ⟨s_fin0, hB_top⟩ := sfn_handle_alloc_error_blocks cfg s.nextH
    { s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.prod [SVal.u size, SVal.u al]] }
    size al hl1_e hdiv22
  have hc0 := (hB_top).1
  have hcalls0 := (hB_top).2
  refine ⟨s_fin0, ?_, ?_⟩
  · intro f hf
    have hblk : sevalBlocks cfg S_PROG f SFN_2 s.nextH 0
        ({ s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [SVal.prod [SVal.u size, SVal.u al]] }) =
        .extDiv 22 [SVal.u size, SVal.u al] s_fin0 := hc0 f (by omega)
    exact sevalFn_eq_of_blocks cfg S_PROG SFN_2 2 f s [SVal.prod [SVal.u size, SVal.u al]] (.extDiv 22 [SVal.u size, SVal.u al] s_fin0) findSFn_2 hblk
  · exact hcalls0

theorem process_abort_std_chain (cfg : SConfig) (s : SState)
    (hdiv31 : ∀ (args : List SVal) (s_in : SState), ∃ sD, cfg.ffi 31 args s_in = .cDiv sD) :
    ∃ s_fin, (∀ f, 6 ≤ f → sevalFn cfg S_PROG f 6 s [] = .extDiv 31 [] s_fin) ∧
      (s_fin.calls = s.calls ++ [(31, [])]) := by
  obtain ⟨s_fin0, hB_top2⟩ := sfn_process_abort_blocks cfg s.nextH
    { s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [] } hdiv31
  have hc0 := (hB_top2).1
  have hcalls0 := (hB_top2).2
  refine ⟨s_fin0, ?_, ?_⟩
  · intro f hf
    have hblk : sevalBlocks cfg S_PROG f SFN_6 s.nextH 0
        ({ s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 [] }) = .extDiv 31 [] s_fin0 :=
      hc0 f (by omega)
    exact sevalFn_eq_of_blocks cfg S_PROG SFN_6 6 f s [] (.extDiv 31 [] s_fin0) findSFn_6 hblk
  · exact hcalls0

end StdChain
end MirAlloc
