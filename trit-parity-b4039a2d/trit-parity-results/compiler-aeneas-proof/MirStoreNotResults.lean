import MirStoreLoop

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirStore

theorem notWord_eq_unfold (mask0 : W) (bitLen i : Nat) (ow xw : W) :
    notWord mask0 bitLen ow xw i =
      BitVec.and (BitVec.not (BitVec.or ow xw))
        (if i + 1 = cdNat bitLen then mask0 else BitVec.ofNat 64 18446744073709551615) := by
  rfl

/-- Named corollary of `not_fn_mem_post`: in addition to returning unit `.prod []`, the `TriVec` struct
header at `T` and every `unknowns` slice word (and every other non-`ones` memory address) are unchanged. -/
theorem not_fn_header_and_unknowns_preserved (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W))
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (hbit : bitLen < 18446744073709551616) (honesBound : ones.length < 18446744073709551616)
    (uLenBound : ∀ uxs, uopt = some uxs → uxs.length < 18446744073709551616)
    (uLenGe : ∀ uxs, uopt = some uxs → ones.length ≤ uxs.length)
    (fuel : Nat) (hf : 200 * (ones.length + 1) + 5000 ≤ fuel) :
    ∃ memFin,
      evalFn fuel NOT_FN (initMemNot T Dones DU bitLen ones uopt) [.ptr ⟨T, []⟩] = .ok (.prod []) memFin ∧
      lookupL memFin T = some (triValS bitLen Dones DU ones.length uopt) ∧
      (∀ uxs j w, uopt = some uxs → j < uxs.length → nthOpt uxs j = some w →
        lookupL memFin (DU + 8 * j) = some (.u w)) := by
  obtain ⟨memFin, hev, _, hfr⟩ := not_fn_mem_post T Dones DU bitLen ones uopt hTD hDOU hbit honesBound uLenBound uLenGe fuel hf
  refine ⟨memFin, hev, ?_, ?_⟩
  · have hta : T ≠ Dones + 8 * (0 : Nat) := by omega
    have hTframe : lookupL memFin T = lookupL (initMemNot T Dones DU bitLen ones uopt) T := by
      apply hfr
      intro k hk hcon
      omega
    rw [hTframe]
    exact memInit_not_tri T Dones DU bitLen ones uopt
  · intro uxs j w hu hj hn
    have hUframe : lookupL memFin (DU + 8 * j) = lookupL (initMemNot T Dones DU bitLen ones uopt) (DU + 8 * j) := by
      apply hfr
      intro k hk hcon
      omega
    rw [hUframe]
    exact memInit_not_unk_word T Dones DU bitLen ones uopt hTD hDOU uxs hu j w hn

/-- Bounds-check enforcement on real `not` MIR with writable `mem`: if `unknowns` is `Some` of length `0`
while `ones` is nonempty (`i = 0` word exists in `ones`), `bb10` `Lt` index check fails and execution
panics at `PC_ASSERT_BASE + 10` (rather than reading out of bounds or silently returning `.ok`). -/
theorem not_fn_panics_when_unknowns_empty (T Dones DU bitLen : Nat) (ones : List W)
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (hbit : bitLen < 18446744073709551616) (honesBound : ones.length < 18446744073709551616)
    (hne : ones ≠ []) (fuel : Nat) (hf : 5000 ≤ fuel) :
    evalFn fuel NOT_FN (initMemNot T Dones DU bitLen ones (some [])) [.ptr ⟨T, []⟩] =
      .panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops := by
  have hef (f : Nat) : evalFn f NOT_FN (initMemNot T Dones DU bitLen ones (some [])) [.ptr ⟨T, []⟩] =
      evalBlocks f NOT_FN [(1, .ptr ⟨T, []⟩)] (initMemNot T Dones DU bitLen ones (some [])) 0 initUw := by
    rfl
  by_cases hmod : bitLen % 64 = 0
  · have honesPos : 0 < ones.length := by cases ones with | nil => exact absurd rfl hne | cons x xs => simp
    obtain ⟨ow0, how0⟩ := nthOpt_some_of_lt ones 0 honesPos
    have hbm_0 : lookupL (initMemNot T Dones DU bitLen ones (some [])) Dones = some (.u ow0) := by
      have h := memInit_not_ones_word T Dones DU bitLen ones (some []) hTD 0 ow0 how0
      simpa using h
    have hlenO : (BitVec.ofNat 64 ones.length).toNat = ones.length := toNat_ofNat_lt_m ones.length honesBound
    have h1_0 : lookupL [(1, .ptr ⟨T, []⟩)] 1 = some (.ptr ⟨T, []⟩) := by simp [lookupL]
    have hmemT0 : lookupL (initMemNot T Dones DU bitLen ones (some [])) T = some (triValS bitLen Dones DU ones.length (some [])) := memInit_not_tri T Dones DU bitLen ones (some [])
    obtain ⟨L_P1b0, m_P1b0, hs_P1b0, hp_P1b0⟩ := step_bb0 (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := [(1, .ptr ⟨T, []⟩)]) (uw := initUw) (h1 := h1_0) (hmemT := hmemT0)
    obtain ⟨p_P1b0_0, p_P1b0_1, p_P1b0_2⟩ := hp_P1b0
    subst m_P1b0
    obtain ⟨L_P1bM, m_P1bM, hs_P1bM, hp_P1bM⟩ := step_bb4 (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := L_P1b0) (uw := initUw) (h1 := p_P1b0_0) (hmod := hmod)
    obtain ⟨p_P1bM_0, p_P1bM_1, p_P1bM_2⟩ := hp_P1bM
    subst m_P1bM
    obtain ⟨L_P1b5, m_P1b5, hs_P1b5, hp_P1b5⟩ := step_bb5 (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := L_P1bM) (uw := initUw) (h1 := p_P1bM_1) (h2 := p_P1bM_0) (hmemT := hmemT0) (hlenW := hlenO)
    obtain ⟨p_P1b5_0, p_P1b5_1, p_P1b5_2, p_P1b5_3⟩ := hp_P1b5
    subst m_P1b5
    have hneCA0 : Dones ≠ Dones + 8 * ones.length := by omega
    obtain ⟨L_P1b1, m_P1b1, hs_P1b1, hp_P1b1⟩ := step_bb1_8 (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := L_P1b5) (uw := initUw) (h1 := p_P1b5_1) (h2 := p_P1b5_2) (h4 := p_P1b5_0) (hne := hneCA0)
    obtain ⟨p_P1b1_0, p_P1b1_1, p_P1b1_2, p_P1b1_3, p_P1b1_4, p_P1b1_5⟩ := hp_P1b1
    subst m_P1b1
    have hov0 : ¬ ((0#64 : W).toNat + 1 ≥ 18446744073709551616) := by decide
    obtain ⟨L_P1b8, m_P1b8, hs_P1b8, hp_P1b8⟩ := step_bb8 (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := L_P1b1) (uw := initUw) (h1 := p_P1b1_0) (h2 := p_P1b1_1) (h4 := p_P1b1_2) (h41 := p_P1b1_3) (hbm := hbm_0) (hov := hov0)
    obtain ⟨p_P1b8_0, p_P1b8_1, p_P1b8_2, p_P1b8_3, p_P1b8_4, p_P1b8_5, p_P1b8_6, p_P1b8_7⟩ := hp_P1b8
    subst m_P1b8
    obtain ⟨L_P1b6, m_P1b6, hs_P1b6, hp_P1b6⟩ := step_bb6_some (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := L_P1b8) (uw := initUw) (h1 := p_P1b8_0) (h2 := p_P1b8_1) (h4 := p_P1b8_2) (h32 := p_P1b8_3) (h31 := p_P1b8_4) (h34 := p_P1b8_5) (hmemT := hmemT0)
    obtain ⟨p_P1b6_0, p_P1b6_1, p_P1b6_2, p_P1b6_3, p_P1b6_4, p_P1b6_5, p_P1b6_6⟩ := hp_P1b6
    subst m_P1b6
    have hm10 : (match evalStmts (initMemNot T Dones DU bitLen ones (some [])) L_P1b6 [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] initUw with
                   | .sOk l1 m1 uw1 => uw1 = initUw ∧ (lookupL l1 52 = some (.b false) ∧ m1 = (initMemNot T Dones DU bitLen ones (some [])))
                   | .sUb _ => False) := by
      simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
        setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
        projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, p_P1b6_0, p_P1b6_3, hmemT0]
    obtain ⟨L10, m10, hs10, hp10⟩ := stRes_of_match hm10
    obtain ⟨hl52, hm10eq⟩ := hp10
    subst m10
    have he52 : evalR (initMemNot T Dones DU bitLen ones (some [])) L10 (.readP ⟨52, []⟩) = some (.b false) := evalR_readP_of_lookup (initMemNot T Dones DU bitLen ones (some [])) L10 52 (.b false) hl52
    have hr_ok : ((.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
    have hpan10 : ∀ f, 1 ≤ f → evalBlocks f NOT_FN L_P1b6 (initMemNot T Dones DU bitLen ones (some [])) 10 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) :=
      blk_assert_false_continue_m NOT_FN L_P1b6 (initMemNot T Dones DU bitLen ones (some [])) initUw L10 (initMemNot T Dones DU bitLen ones (some [])) 10 ((Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue))) (.readP ⟨52, []⟩) 12 (by decide) hs10 rfl he52
    have hch_P1_cb6 : ∀ f, (1 + 1) ≤ f → evalBlocks f NOT_FN L_P1b8 (initMemNot T Dones DU bitLen ones (some [])) 6 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_switch (fn := NOT_FN) (locs := L_P1b8) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P1b6) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 6) (blk := (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2))) (K := 1) (hblk := by decide) (hstm := hs_P1b6) (hterm := rfl) (e := (.readP ⟨44, []⟩)) (cases := [(0, 9), (1, 10)]) (oth := 2) (v1 := (.u 1#64)) (tg := 1) (target := 10) (he := (evalR_readP_of_lookup (initMemNot T Dones DU bitLen ones (some [])) L_P1b6 44 (.u 1#64) p_P1b6_5)) (htg := by decide) (htarget := by decide) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hpan10 f' (by omega)))
    have hch_P1_cb8 : ∀ f, ((1 + 1) + 1) ≤ f → evalBlocks f NOT_FN L_P1b1 (initMemNot T Dones DU bitLen ones (some [])) 8 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_assert_true (fn := NOT_FN) (locs := L_P1b1) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P1b8) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 8) (blk := (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue))) (K := (1 + 1)) (hblk := by decide) (hstm := hs_P1b8) (hterm := rfl) (e := (.notBool (.readP ⟨32, [(.field 1)]⟩))) (succ := 6) (uwT := .uContinue) (he := p_P1b8_7) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hch_P1_cb6 f' (by omega)))
    have hch_P1_cb1 : ∀ f, ((1 + 2) + 1) ≤ f → evalBlocks f NOT_FN L_P1b5 (initMemNot T Dones DU bitLen ones (some [])) 1 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_switch (fn := NOT_FN) (locs := L_P1b5) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P1b1) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7))) (K := (1 + 2)) (hblk := by decide) (hstm := hs_P1b1) (hterm := rfl) (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := (.b false)) (tg := 0) (target := 8) (he := (evalR_readP_of_lookup (initMemNot T Dones DU bitLen ones (some [])) L_P1b1 37 (.b false) p_P1b1_4)) (htg := by decide) (htarget := by decide) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hch_P1_cb8 f' (by omega)))
    have hch_P1_cb5 : ∀ f, ((1 + 3) + 1) ≤ f → evalBlocks f NOT_FN L_P1bM (initMemNot T Dones DU bitLen ones (some [])) 5 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_goto (fn := NOT_FN) (locs := L_P1bM) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P1b5) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 5) (blk := (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1))) (K := (1 + 3)) (hblk := by decide) (hstm := hs_P1b5) (hterm := rfl) (t := 1) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hch_P1_cb1 f' (by omega)))
    have hch_P1_cbM : ∀ f, ((1 + 4) + 1) ≤ f → evalBlocks f NOT_FN L_P1b0 (initMemNot T Dones DU bitLen ones (some [])) 4 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_goto (fn := NOT_FN) (locs := L_P1b0) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P1bM) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 4) (blk := (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5))) (K := (1 + 4)) (hblk := by decide) (hstm := hs_P1bM) (hterm := rfl) (t := 5) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hch_P1_cb5 f' (by omega)))
    have hch_P1_cb0 : ∀ f, ((1 + 5) + 1) ≤ f → evalBlocks f NOT_FN [(1, .ptr ⟨T, []⟩)] (initMemNot T Dones DU bitLen ones (some [])) 0 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_switch (fn := NOT_FN) (locs := [(1, .ptr ⟨T, []⟩)]) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P1b0) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 0) (blk := (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))) (K := (1 + 5)) (hblk := by decide) (hstm := hs_P1b0) (hterm := rfl) (e := (.readP ⟨17, []⟩)) (cases := [(0, 4)]) (oth := 3) (v1 := (.u (BitVec.ofNat 64 (bitLen % 64)))) (tg := 0) (target := 4) (he := (evalR_readP_of_lookup (initMemNot T Dones DU bitLen ones (some [])) L_P1b0 17 (.u (BitVec.ofNat 64 (bitLen % 64))) p_P1b0_1)) (htg := (by simp [switchTagOf, hmod] : switchTagOf (.u (BitVec.ofNat 64 (bitLen % 64))) = some 0)) (htarget := (by decide : switchTarget 0 [(0, 4)] 3 = 4)) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hch_P1_cbM f' (by omega)))
    have hevEval : evalBlocks fuel NOT_FN [(1, .ptr ⟨T, []⟩)] (initMemNot T Dones DU bitLen ones (some [])) 0 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := (hch_P1_cb0) fuel (by omega)
    rw [hef]
    exact hevEval
  · have honesPos : 0 < ones.length := by cases ones with | nil => exact absurd rfl hne | cons x xs => simp
    obtain ⟨ow0, how0⟩ := nthOpt_some_of_lt ones 0 honesPos
    have hbm_0 : lookupL (initMemNot T Dones DU bitLen ones (some [])) Dones = some (.u ow0) := by
      have h := memInit_not_ones_word T Dones DU bitLen ones (some []) hTD 0 ow0 how0
      simpa using h
    have hlenO : (BitVec.ofNat 64 ones.length).toNat = ones.length := toNat_ofNat_lt_m ones.length honesBound
    have h1_0 : lookupL [(1, .ptr ⟨T, []⟩)] 1 = some (.ptr ⟨T, []⟩) := by simp [lookupL]
    have hmemT0 : lookupL (initMemNot T Dones DU bitLen ones (some [])) T = some (triValS bitLen Dones DU ones.length (some [])) := memInit_not_tri T Dones DU bitLen ones (some [])
    obtain ⟨L_P2b0, m_P2b0, hs_P2b0, hp_P2b0⟩ := step_bb0 (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := [(1, .ptr ⟨T, []⟩)]) (uw := initUw) (h1 := h1_0) (hmemT := hmemT0)
    obtain ⟨p_P2b0_0, p_P2b0_1, p_P2b0_2⟩ := hp_P2b0
    subst m_P2b0
    obtain ⟨L_P2bM, m_P2bM, hs_P2bM, hp_P2bM⟩ := step_bb3 (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := L_P2b0) (uw := initUw) (h1 := p_P2b0_0) (h17 := p_P2b0_1) (hne := (by omega : bitLen % 64 ≠ 0))
    obtain ⟨p_P2bM_0, p_P2bM_1, p_P2bM_2⟩ := hp_P2bM
    subst m_P2bM
    obtain ⟨L_P2b5, m_P2b5, hs_P2b5, hp_P2b5⟩ := step_bb5 (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := L_P2bM) (uw := initUw) (h1 := p_P2bM_1) (h2 := p_P2bM_0) (hmemT := hmemT0) (hlenW := hlenO)
    obtain ⟨p_P2b5_0, p_P2b5_1, p_P2b5_2, p_P2b5_3⟩ := hp_P2b5
    subst m_P2b5
    have hneCA0 : Dones ≠ Dones + 8 * ones.length := by omega
    obtain ⟨L_P2b1, m_P2b1, hs_P2b1, hp_P2b1⟩ := step_bb1_8 (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := L_P2b5) (uw := initUw) (h1 := p_P2b5_1) (h2 := p_P2b5_2) (h4 := p_P2b5_0) (hne := hneCA0)
    obtain ⟨p_P2b1_0, p_P2b1_1, p_P2b1_2, p_P2b1_3, p_P2b1_4, p_P2b1_5⟩ := hp_P2b1
    subst m_P2b1
    have hov0 : ¬ ((0#64 : W).toNat + 1 ≥ 18446744073709551616) := by decide
    obtain ⟨L_P2b8, m_P2b8, hs_P2b8, hp_P2b8⟩ := step_bb8 (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := L_P2b1) (uw := initUw) (h1 := p_P2b1_0) (h2 := p_P2b1_1) (h4 := p_P2b1_2) (h41 := p_P2b1_3) (hbm := hbm_0) (hov := hov0)
    obtain ⟨p_P2b8_0, p_P2b8_1, p_P2b8_2, p_P2b8_3, p_P2b8_4, p_P2b8_5, p_P2b8_6, p_P2b8_7⟩ := hp_P2b8
    subst m_P2b8
    obtain ⟨L_P2b6, m_P2b6, hs_P2b6, hp_P2b6⟩ := step_bb6_some (mem := (initMemNot T Dones DU bitLen ones (some []))) (locs := L_P2b8) (uw := initUw) (h1 := p_P2b8_0) (h2 := p_P2b8_1) (h4 := p_P2b8_2) (h32 := p_P2b8_3) (h31 := p_P2b8_4) (h34 := p_P2b8_5) (hmemT := hmemT0)
    obtain ⟨p_P2b6_0, p_P2b6_1, p_P2b6_2, p_P2b6_3, p_P2b6_4, p_P2b6_5, p_P2b6_6⟩ := hp_P2b6
    subst m_P2b6
    have hm10 : (match evalStmts (initMemNot T Dones DU bitLen ones (some [])) L_P2b6 [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] initUw with
                   | .sOk l1 m1 uw1 => uw1 = initUw ∧ (lookupL l1 52 = some (.b false) ∧ m1 = (initMemNot T Dones DU bitLen ones (some [])))
                   | .sUb _ => False) := by
      simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
        setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
        projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, p_P2b6_0, p_P2b6_3, hmemT0]
    obtain ⟨L10, m10, hs10, hp10⟩ := stRes_of_match hm10
    obtain ⟨hl52, hm10eq⟩ := hp10
    subst m10
    have he52 : evalR (initMemNot T Dones DU bitLen ones (some [])) L10 (.readP ⟨52, []⟩) = some (.b false) := evalR_readP_of_lookup (initMemNot T Dones DU bitLen ones (some [])) L10 52 (.b false) hl52
    have hr_ok : ((.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
    have hpan10 : ∀ f, 1 ≤ f → evalBlocks f NOT_FN L_P2b6 (initMemNot T Dones DU bitLen ones (some [])) 10 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) :=
      blk_assert_false_continue_m NOT_FN L_P2b6 (initMemNot T Dones DU bitLen ones (some [])) initUw L10 (initMemNot T Dones DU bitLen ones (some [])) 10 ((Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue))) (.readP ⟨52, []⟩) 12 (by decide) hs10 rfl he52
    have hch_P2_cb6 : ∀ f, (1 + 1) ≤ f → evalBlocks f NOT_FN L_P2b8 (initMemNot T Dones DU bitLen ones (some [])) 6 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_switch (fn := NOT_FN) (locs := L_P2b8) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P2b6) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 6) (blk := (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2))) (K := 1) (hblk := by decide) (hstm := hs_P2b6) (hterm := rfl) (e := (.readP ⟨44, []⟩)) (cases := [(0, 9), (1, 10)]) (oth := 2) (v1 := (.u 1#64)) (tg := 1) (target := 10) (he := (evalR_readP_of_lookup (initMemNot T Dones DU bitLen ones (some [])) L_P2b6 44 (.u 1#64) p_P2b6_5)) (htg := by decide) (htarget := by decide) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hpan10 f' (by omega)))
    have hch_P2_cb8 : ∀ f, ((1 + 1) + 1) ≤ f → evalBlocks f NOT_FN L_P2b1 (initMemNot T Dones DU bitLen ones (some [])) 8 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_assert_true (fn := NOT_FN) (locs := L_P2b1) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P2b8) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 8) (blk := (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue))) (K := (1 + 1)) (hblk := by decide) (hstm := hs_P2b8) (hterm := rfl) (e := (.notBool (.readP ⟨32, [(.field 1)]⟩))) (succ := 6) (uwT := .uContinue) (he := p_P2b8_7) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hch_P2_cb6 f' (by omega)))
    have hch_P2_cb1 : ∀ f, ((1 + 2) + 1) ≤ f → evalBlocks f NOT_FN L_P2b5 (initMemNot T Dones DU bitLen ones (some [])) 1 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_switch (fn := NOT_FN) (locs := L_P2b5) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P2b1) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7))) (K := (1 + 2)) (hblk := by decide) (hstm := hs_P2b1) (hterm := rfl) (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := (.b false)) (tg := 0) (target := 8) (he := (evalR_readP_of_lookup (initMemNot T Dones DU bitLen ones (some [])) L_P2b1 37 (.b false) p_P2b1_4)) (htg := by decide) (htarget := by decide) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hch_P2_cb8 f' (by omega)))
    have hch_P2_cb5 : ∀ f, ((1 + 3) + 1) ≤ f → evalBlocks f NOT_FN L_P2bM (initMemNot T Dones DU bitLen ones (some [])) 5 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_goto (fn := NOT_FN) (locs := L_P2bM) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P2b5) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 5) (blk := (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1))) (K := (1 + 3)) (hblk := by decide) (hstm := hs_P2b5) (hterm := rfl) (t := 1) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hch_P2_cb1 f' (by omega)))
    have hch_P2_cbM : ∀ f, ((1 + 4) + 1) ≤ f → evalBlocks f NOT_FN L_P2b0 (initMemNot T Dones DU bitLen ones (some [])) 3 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_goto (fn := NOT_FN) (locs := L_P2b0) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P2bM) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 3) (blk := (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5))) (K := (1 + 4)) (hblk := by decide) (hstm := hs_P2bM) (hterm := rfl) (t := 5) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hch_P2_cb5 f' (by omega)))
    have hch_P2_cb0 : ∀ f, ((1 + 5) + 1) ≤ f → evalBlocks f NOT_FN [(1, .ptr ⟨T, []⟩)] (initMemNot T Dones DU bitLen ones (some [])) 0 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := by
      exact chain_switch (fn := NOT_FN) (locs := [(1, .ptr ⟨T, []⟩)]) (mem := (initMemNot T Dones DU bitLen ones (some []))) (uw := initUw) (l1 := L_P2b0) (m1 := (initMemNot T Dones DU bitLen ones (some []))) (cur := 0) (blk := (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))) (K := (1 + 5)) (hblk := by decide) (hstm := hs_P2b0) (hterm := rfl) (e := (.readP ⟨17, []⟩)) (cases := [(0, 4)]) (oth := 3) (v1 := (.u (BitVec.ofNat 64 (bitLen % 64)))) (tg := ((BitVec.ofNat 64 (bitLen % 64)).toNat)) (target := 3) (he := (evalR_readP_of_lookup (initMemNot T Dones DU bitLen ones (some [])) L_P2b0 17 (.u (BitVec.ofNat 64 (bitLen % 64))) p_P2b0_1)) (htg := (by rfl : switchTagOf (.u (BitVec.ofNat 64 (bitLen % 64))) = some ((BitVec.ofNat 64 (bitLen % 64)).toNat))) (htarget := (by simp [switchTarget, rem64_toNat, hmod] <;> omega : switchTarget ((BitVec.ofNat 64 (bitLen % 64)).toNat) [(0, 4)] 3 = 3)) (r := (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops)) (hr := hr_ok) (hnext := (fun f' hf' => hch_P2_cbM f' (by omega)))
    have hevEval : evalBlocks fuel NOT_FN [(1, .ptr ⟨T, []⟩)] (initMemNot T Dones DU bitLen ones (some [])) 0 initUw = (.panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops) := (hch_P2_cb0) fuel (by omega)
    rw [hef]
    exact hevEval

/-- Evaluates an `Option Func` parse result on `MirStore.evalFn` (`none` maps to `.ub UB_BADVAL` for total type). -/
def runParsedS (pf : Option Func) (fuel : Nat) (mem : List (Nat × MVal)) (args : List MVal) : Outcome :=
  match pf with
  | none => .ub UB_BADVAL
  | some fn => evalFn fuel fn mem args

theorem runParsedS_of_lines_eq :
    runParsedS (parseMirStoreLines 5000 ALL_LINES_NOT) =
      runParsedS (some NOT_FN) := by
  rw [parse_mir_store_not_lines_ok]

theorem runParsedS_of_str_eq :
    runParsedS (parseMirStoreStringLines 5000 ALL_STR_FULL_NOT) =
      runParsedS (some NOT_FN) := by
  rw [parse_mir_store_not_string_ok]

theorem runParsedS_of_whole_str_eq :
    runParsedS (parseMirStoreWholeString 5000 RAW_WHOLE_NOT_STR) =
      runParsedS (some NOT_FN) := by
  rw [parse_mir_store_not_whole_string_ok]

/-- End-to-end from kernel-parsed ASCII code lines (`ALL_LINES_NOT`) to writable-`mem` postcondition. -/
theorem parsed_not_lines_mem_post (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W))
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (hbit : bitLen < 18446744073709551616) (honesBound : ones.length < 18446744073709551616)
    (uLenBound : ∀ uxs, uopt = some uxs → uxs.length < 18446744073709551616)
    (uLenGe : ∀ uxs, uopt = some uxs → ones.length ≤ uxs.length)
    (fuel : Nat) (hf : 200 * (ones.length + 1) + 5000 ≤ fuel) :
    ∃ memFin,
      runParsedS (parseMirStoreLines 5000 ALL_LINES_NOT) fuel
          (initMemNot T Dones DU bitLen ones uopt) [.ptr ⟨T, []⟩] = .ok (.prod []) memFin ∧
      (∀ j w, j < ones.length → nthOpt ones j = some w →
        lookupL memFin (Dones + 8 * j) = some (.u (notWord (maskInitW bitLen) bitLen w (unkAt uopt j) j))) ∧
      (∀ a, (∀ k, k < ones.length → a ≠ Dones + 8 * k) →
        lookupL memFin a = lookupL (initMemNot T Dones DU bitLen ones uopt) a) := by
  rw [runParsedS_of_lines_eq]
  exact not_fn_mem_post T Dones DU bitLen ones uopt hTD hDOU hbit honesBound uLenBound uLenGe fuel hf

/-- End-to-end from kernel-parsed `List String` lines (`ALL_STR_FULL_NOT`) to writable-`mem` postcondition. -/
theorem parsed_not_string_lines_mem_post (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W))
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (hbit : bitLen < 18446744073709551616) (honesBound : ones.length < 18446744073709551616)
    (uLenBound : ∀ uxs, uopt = some uxs → uxs.length < 18446744073709551616)
    (uLenGe : ∀ uxs, uopt = some uxs → ones.length ≤ uxs.length)
    (fuel : Nat) (hf : 200 * (ones.length + 1) + 5000 ≤ fuel) :
    ∃ memFin,
      runParsedS (parseMirStoreStringLines 5000 ALL_STR_FULL_NOT) fuel
          (initMemNot T Dones DU bitLen ones uopt) [.ptr ⟨T, []⟩] = .ok (.prod []) memFin ∧
      (∀ j w, j < ones.length → nthOpt ones j = some w →
        lookupL memFin (Dones + 8 * j) = some (.u (notWord (maskInitW bitLen) bitLen w (unkAt uopt j) j))) ∧
      (∀ a, (∀ k, k < ones.length → a ≠ Dones + 8 * k) →
        lookupL memFin a = lookupL (initMemNot T Dones DU bitLen ones uopt) a) := by
  rw [runParsedS_of_str_eq]
  exact not_fn_mem_post T Dones DU bitLen ones uopt hTD hDOU hbit honesBound uLenBound uLenGe fuel hf

/-- End-to-end from ONE whole `String` (`RAW_WHOLE_NOT_STR`), split internally by `MirFull.splitCodesNL`
inside `parseMirStoreWholeString` with kernel-proven line splitting, then executed on writable `mem`:
returns unit `.prod []`, updates `ones` words to exact `(!(ow | x)) & mask`, preserves all other memory. -/
theorem parsed_not_whole_string_mem_post (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W))
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (hbit : bitLen < 18446744073709551616) (honesBound : ones.length < 18446744073709551616)
    (uLenBound : ∀ uxs, uopt = some uxs → uxs.length < 18446744073709551616)
    (uLenGe : ∀ uxs, uopt = some uxs → ones.length ≤ uxs.length)
    (fuel : Nat) (hf : 200 * (ones.length + 1) + 5000 ≤ fuel) :
    ∃ memFin,
      runParsedS (parseMirStoreWholeString 5000 RAW_WHOLE_NOT_STR) fuel
          (initMemNot T Dones DU bitLen ones uopt) [.ptr ⟨T, []⟩] = .ok (.prod []) memFin ∧
      (∀ j w, j < ones.length → nthOpt ones j = some w →
        lookupL memFin (Dones + 8 * j) = some (.u (notWord (maskInitW bitLen) bitLen w (unkAt uopt j) j))) ∧
      (∀ a, (∀ k, k < ones.length → a ≠ Dones + 8 * k) →
        lookupL memFin a = lookupL (initMemNot T Dones DU bitLen ones uopt) a) := by
  rw [runParsedS_of_whole_str_eq]
  exact not_fn_mem_post T Dones DU bitLen ones uopt hTD hDOU hbit honesBound uLenBound uLenGe fuel hf

/-- Whole-`String` parsed `not` preserves `TriVec` header and `unknowns` words explicitly. -/
theorem parsed_not_whole_string_header_unk_preserved (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W))
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (hbit : bitLen < 18446744073709551616) (honesBound : ones.length < 18446744073709551616)
    (uLenBound : ∀ uxs, uopt = some uxs → uxs.length < 18446744073709551616)
    (uLenGe : ∀ uxs, uopt = some uxs → ones.length ≤ uxs.length)
    (fuel : Nat) (hf : 200 * (ones.length + 1) + 5000 ≤ fuel) :
    ∃ memFin,
      runParsedS (parseMirStoreWholeString 5000 RAW_WHOLE_NOT_STR) fuel
          (initMemNot T Dones DU bitLen ones uopt) [.ptr ⟨T, []⟩] = .ok (.prod []) memFin ∧
      lookupL memFin T = some (triValS bitLen Dones DU ones.length uopt) ∧
      (∀ uxs j w, uopt = some uxs → j < uxs.length → nthOpt uxs j = some w →
        lookupL memFin (DU + 8 * j) = some (.u w)) := by
  rw [runParsedS_of_whole_str_eq]
  exact not_fn_header_and_unknowns_preserved T Dones DU bitLen ones uopt hTD hDOU hbit honesBound uLenBound uLenGe fuel hf

/-- Whole-`String` parsed `not` still panics on bounds-violating `unknowns` (real bounds check on parsed AST). -/
theorem parsed_not_whole_string_oob_panics (T Dones DU bitLen : Nat) (ones : List W)
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (hbit : bitLen < 18446744073709551616) (honesBound : ones.length < 18446744073709551616)
    (hne : ones ≠ []) (fuel : Nat) (hf : 5000 ≤ fuel) :
    runParsedS (parseMirStoreWholeString 5000 RAW_WHOLE_NOT_STR) fuel
        (initMemNot T Dones DU bitLen ones (some [])) [.ptr ⟨T, []⟩] =
      .panicked (PC_ASSERT_BASE + 10) initUw.cblocks initUw.drops := by
  rw [runParsedS_of_whole_str_eq]
  exact not_fn_panics_when_unknowns_empty T Dones DU bitLen ones hTD hDOU hbit honesBound hne fuel hf

end MirStore
