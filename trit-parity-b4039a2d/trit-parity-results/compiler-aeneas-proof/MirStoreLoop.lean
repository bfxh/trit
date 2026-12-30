import MirStoreBlocks

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirStore

/-- Threshold-style `blk_goto` wrapper for clean linear budget composition. -/
theorem chain_goto (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (uw : UwState)
    (l1 : List (Nat × MVal)) (m1 : List (Nat × MVal)) (cur : Nat) (blk : Blk) (t : Nat) (r : Outcome) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem locs blk.stmts uw = .sOk l1 m1 uw)
    (hterm : blk.term = .goto t)
    (hr : r ≠ .outOfBudget)
    (hnext : ∀ f, K ≤ f → evalBlocks f fn l1 m1 t uw = r) :
    ∀ (f : Nat), (K + 1) ≤ f → evalBlocks f fn locs mem cur uw = r := by
  intro f hf
  exact blk_goto_gen fn locs mem uw l1 m1 cur blk t r K hblk hstm hterm hr (hnext K (by omega)) f hf

theorem chain_switch (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (uw : UwState)
    (l1 : List (Nat × MVal)) (m1 : List (Nat × MVal)) (cur : Nat) (blk : Blk) (e : RV)
    (cases : List (Nat × Nat)) (oth : Nat) (v1 : MVal) (tg target : Nat) (r : Outcome) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem locs blk.stmts uw = .sOk l1 m1 uw)
    (hterm : blk.term = .switchInt e cases oth)
    (he : evalR m1 l1 e = some v1)
    (htg : switchTagOf v1 = some tg)
    (htarget : switchTarget tg cases oth = target)
    (hr : r ≠ .outOfBudget)
    (hnext : ∀ f, K ≤ f → evalBlocks f fn l1 m1 target uw = r) :
    ∀ (f : Nat), (K + 1) ≤ f → evalBlocks f fn locs mem cur uw = r := by
  intro f hf
  exact blk_switch_gen fn locs mem uw l1 m1 cur blk e cases oth v1 tg target r K hblk hstm hterm he htg htarget hr (hnext K (by omega)) f hf

theorem chain_assert_true (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (uw : UwState)
    (l1 : List (Nat × MVal)) (m1 : List (Nat × MVal)) (cur : Nat) (blk : Blk) (e : RV) (succ : Nat) (uwT : UTarget)
    (r : Outcome) (K : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts mem locs blk.stmts uw = .sOk l1 m1 uw)
    (hterm : blk.term = .assertTerm e succ uwT)
    (he : evalR m1 l1 e = some (.b true))
    (hr : r ≠ .outOfBudget)
    (hnext : ∀ f, K ≤ f → evalBlocks f fn l1 m1 succ uw = r) :
    ∀ (f : Nat), (K + 1) ≤ f → evalBlocks f fn locs mem cur uw = r := by
  intro f hf
  exact blk_assert_true_gen fn locs mem uw l1 m1 cur blk e succ uwT r K hblk hstm hterm he hr (hnext K (by omega)) f hf

theorem nthOpt_some_of_lt (xs : List W) (i : Nat) (h : i < xs.length) : ∃ w, nthOpt xs i = some w := by
  induction xs generalizing i with
  | nil => simp at h
  | cons a rest ih =>
      cases i with
      | zero => exact ⟨a, rfl⟩
      | succ j =>
          have hj : j < rest.length := by simpa using h
          obtain ⟨w, hw⟩ := ih j hj
          exact ⟨w, by simpa [nthOpt] using hw⟩

theorem bit_add1_toNat_of_lt (w : W) (h : w.toNat + 1 < 18446744073709551616) :
    (w + BitVec.ofNat 64 1).toNat = w.toNat + 1 := by
  rw [BitVec.toNat_add]
  have h1 : (BitVec.ofNat 64 1).toNat = 1 := by decide
  rw [h1]
  exact Nat.mod_eq_of_lt h

theorem rem64_toNat (bitLen : Nat) : (BitVec.ofNat 64 (bitLen % 64)).toNat = bitLen % 64 := by
  apply toNat_ofNat_lt_m
  have h := Nat.mod_lt bitLen (by decide : (64 : Nat) > 0)
  have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
  omega

/-- Loop-header exit: from `bb1` with `curAddr = endAddr`, runs `bb1 -> bb7` and returns unit with `mem` unchanged. -/
theorem not_header_to_ret (curAddr endAddr : Nat) (cntW : W) (locs : List (Nat × MVal)) (mem : List (Nat × MVal))
    (uw : UwState) (h4 : lookupL locs 4 = some (iterVal curAddr endAddr cntW)) (heqCA : curAddr = endAddr) :
    ∀ f, 2 ≤ f → evalBlocks f NOT_FN locs mem 1 uw = .ok (.prod []) mem := by
  obtain ⟨L1, m1, hs1, hp1⟩ := step_bb1_7 (mem := mem) (locs := locs) (uw := uw) (h4 := h4) (heq := heqCA)
  obtain ⟨hl37, hm1⟩ := hp1
  subst m1
  obtain ⟨L7, m7, hs7, hp7⟩ := step_bb7 (mem := mem) (locs := L1) (uw := uw)
  obtain ⟨hl0, hm7⟩ := hp7
  subst m7
  have hret7 : ∀ f, 1 ≤ f → evalBlocks f NOT_FN L1 mem 7 uw = .ok (.prod []) mem :=
    blk_ret_m NOT_FN L1 mem uw L7 mem 7 (Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret) (.prod [])
      (by decide) hs7 rfl hl0
  have hr_ne : (.ok (.prod []) mem : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
  have hsw1 : ∀ f, 2 ≤ f → evalBlocks f NOT_FN locs mem 1 uw = .ok (.prod []) mem :=
    chain_switch (fn := NOT_FN) (locs := locs) (mem := mem) (uw := uw) (l1 := L1) (m1 := mem)
      (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7)))
      (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := .b true) (tg := 1) (target := 7)
      (r := .ok (.prod []) mem) (K := 1) (by decide) hs1 rfl
      (evalR_readP_of_lookup mem L1 37 (.b true) hl37) (by decide) (by decide) hr_ne hret7
  exact hsw1

/-- Loop from `bb1` to return (`bb7`) for `not`: starting with processed prefix count `i`, iterator `curAddr`,
count `cntW.toNat = i` and memory invariant `NotMemInv i`, execution returns unit `.prod []` and reaches
`NotMemInv ones.length` (all `ones` words updated, every other address unchanged). -/
theorem not_loop (T Dones DU bitLen : Nat) (mask0 : W) (ones : List W) (uopt : Option (List W))
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (hbit : bitLen < 18446744073709551616) (honesBound : ones.length < 18446744073709551616)
    (hlenW : (BitVec.ofNat 64 bitLen).toNat = bitLen)
    (hremW : (BitVec.ofNat 64 (bitLen % 64)).toNat = bitLen % 64)
    (uLenBound : ∀ uxs, uopt = some uxs → uxs.length < 18446744073709551616)
    (uLenGe : ∀ uxs, uopt = some uxs → ones.length ≤ uxs.length)
    (uw : UwState) :
    ∀ (n i : Nat) (curAddr endAddr : Nat) (cntW : W) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (f : Nat),
      n = ones.length - i →
      i ≤ ones.length →
      curAddr = Dones + 8 * i →
      endAddr = Dones + 8 * ones.length →
      cntW.toNat = i →
      lookupL locs 1 = some (.ptr ⟨T, []⟩) →
      lookupL locs 2 = some (.u mask0) →
      lookupL locs 4 = some (iterVal curAddr endAddr cntW) →
      NotMemInv T Dones DU bitLen mask0 ones uopt i mem →
      200 * (n + 1) + 2500 ≤ f →
      ∃ memFin, evalBlocks f NOT_FN locs mem 1 uw = .ok (.prod []) memFin ∧
        NotMemInv T Dones DU bitLen mask0 ones uopt ones.length memFin := by
  intro n
  induction n with
  | zero =>
      intro i curAddr endAddr cntW locs mem f hn hiLe hcur hend hcnt h1 h2 h4 hmem hf
      have hiEq : i = ones.length := by omega
      have hce : curAddr = endAddr := by omega
      have hev := not_header_to_ret curAddr endAddr cntW locs mem uw h4 hce f (by omega)
      refine ⟨mem, hev, ?_⟩
      rw [← hiEq]
      exact hmem
  | succ n ih =>
      intro i curAddr endAddr cntW locs mem f hn hiLe hcur hend hcnt h1 h2 h4 hmem hf
      by_cases hiEq : i = ones.length
      · have hce : curAddr = endAddr := by omega
        have hev := not_header_to_ret curAddr endAddr cntW locs mem uw h4 hce f (by omega)
        refine ⟨mem, hev, ?_⟩
        rw [← hiEq]
        exact hmem
      · have hiLt : i < ones.length := by omega
        cases uopt with
        | none =>
            by_cases hmod : bitLen % 64 = 0
            · by_cases hLastArg : i + 1 = cdNat bitLen
              · have hneCA : curAddr ≠ endAddr := by omega
                obtain ⟨ow, how⟩ := nthOpt_some_of_lt ones i hiLt
                have hbm_cur : lookupL mem curAddr = some (.u ow) := by rw [hcur]; exact hmem.hRest i ow (by omega) how
                have hov8 : ¬ (cntW.toNat + 1 ≥ 18446744073709551616) := by omega
                obtain ⟨L_L011b1, m_L011b1, hs_L011b1, hp_L011b1⟩ := step_bb1_8 (mem := mem) (locs := locs) (uw := uw) (h1 := h1) (h2 := h2) (h4 := h4) (hne := hneCA)
                obtain ⟨p_L011b1_0, p_L011b1_1, p_L011b1_2, p_L011b1_3, p_L011b1_4, p_L011b1_5⟩ := hp_L011b1
                subst m_L011b1
                obtain ⟨L_L011b8, m_L011b8, hs_L011b8, hp_L011b8⟩ := step_bb8 (mem := mem) (locs := L_L011b1) (uw := uw) (h1 := p_L011b1_0) (h2 := p_L011b1_1) (h4 := p_L011b1_2) (h41 := p_L011b1_3) (hbm := hbm_cur) (hov := hov8)
                obtain ⟨p_L011b8_0, p_L011b8_1, p_L011b8_2, p_L011b8_3, p_L011b8_4, p_L011b8_5, p_L011b8_6, p_L011b8_7⟩ := hp_L011b8
                subst m_L011b8
                obtain ⟨L_L011b6, m_L011b6, hs_L011b6, hp_L011b6⟩ := step_bb6_none (mem := mem) (locs := L_L011b8) (uw := uw) (h1 := p_L011b8_0) (h2 := p_L011b8_1) (h4 := p_L011b8_2) (h32 := p_L011b8_3) (h31 := p_L011b8_4) (h34 := p_L011b8_5) (hmemT := hmem.hTri)
                obtain ⟨p_L011b6_0, p_L011b6_1, p_L011b6_2, p_L011b6_3, p_L011b6_4, p_L011b6_5, p_L011b6_6⟩ := hp_L011b6
                subst m_L011b6
                obtain ⟨L_L011b9, m_L011b9, hs_L011b9, hp_L011b9⟩ := step_bb9 (mem := mem) (locs := L_L011b6) (uw := uw) (h1 := p_L011b6_0) (h2 := p_L011b6_1) (h4 := p_L011b6_2) (h8 := p_L011b6_3) (h9 := p_L011b6_4)
                obtain ⟨p_L011b9_0, p_L011b9_1, p_L011b9_2, p_L011b9_3, p_L011b9_4, p_L011b9_5, p_L011b9_6⟩ := hp_L011b9
                subst m_L011b9
                obtain ⟨L_L011b11, m_L011b11, hs_L011b11, hp_L011b11⟩ := step_bb11_rem0 (mem := mem) (locs := L_L011b9) (uw := uw) (h1 := p_L011b9_0) (h2 := p_L011b9_1) (h4 := p_L011b9_2) (h9 := p_L011b9_5) (h10 := p_L011b9_3) (hbm := hbm_cur) (h8 := p_L011b9_4) (hmemT := hmem.hTri) (hlenW := hlenW) (hremW := hremW) (hmod := hmod)
                obtain ⟨p_L011b11_0, p_L011b11_1, p_L011b11_2, p_L011b11_3, p_L011b11_4, p_L011b11_5, p_L011b11_6, p_L011b11_7, p_L011b11_8, p_L011b11_9⟩ := hp_L011b11
                subst m_L011b11
                obtain ⟨L_L011bdiv, m_L011bdiv, hs_L011bdiv, hp_L011bdiv⟩ := step_bb17 (mem := mem) (locs := L_L011b11) (uw := uw) (h1 := p_L011b11_4) (h2 := p_L011b11_5) (h56 := p_L011b11_2) (h4 := p_L011b11_6) (h8 := p_L011b11_7) (h9 := p_L011b11_8) (h12 := p_L011b11_0) (h16 := p_L011b11_1)
                obtain ⟨p_L011bdiv_0, p_L011bdiv_1, p_L011bdiv_2, p_L011bdiv_3, p_L011bdiv_4, p_L011bdiv_5, p_L011bdiv_6, p_L011bdiv_7, p_L011bdiv_8⟩ := hp_L011bdiv
                subst m_L011bdiv
                have hdivT : (div64W bitLen).toNat = bitLen / 64 := div64W_toNat_m bitLen hbit
                have hadd1T : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hcdT : ((div64W bitLen)).toNat = cdNat bitLen := by simp [cdNat, hmod, hdivT]
                have heq18 : ((div64W bitLen)).toNat = (cntW + BitVec.ofNat 64 1).toNat := by rw [hcdT, hadd1T]; omega
                obtain ⟨L_L011b18, m_L011b18, hs_L011b18, hp_L011b18⟩ := step_bb18_13 (mem := mem) (locs := L_L011bdiv) (uw := uw) (h1 := p_L011bdiv_0) (h2 := p_L011bdiv_1) (h8 := p_L011bdiv_3) (h53 := p_L011bdiv_7) (h4 := p_L011bdiv_2) (h9 := p_L011bdiv_4) (h12 := p_L011bdiv_5) (h16 := p_L011bdiv_6) (heq := heq18)
                obtain ⟨p_L011b18_0, p_L011b18_1, p_L011b18_2, p_L011b18_3, p_L011b18_4, p_L011b18_5, p_L011b18_6, p_L011b18_7⟩ := hp_L011b18
                subst m_L011b18
                obtain ⟨L_L011btail, m_L011btail, hs_L011btail, hp_L011btail⟩ := step_bb13 (mem := mem) (locs := L_L011b18) (uw := uw) (h1 := p_L011b18_0) (h2 := p_L011b18_1) (h4 := p_L011b18_2) (h9 := p_L011b18_3) (h12 := p_L011b18_4) (h16 := p_L011b18_5)
                obtain ⟨p_L011btail_0, p_L011btail_1, p_L011btail_2, p_L011btail_3, p_L011btail_4, p_L011btail_5, p_L011btail_6⟩ := hp_L011btail
                subst m_L011btail
                obtain ⟨L_L011b15, m_L011b15, hs_L011b15, hp_L011b15⟩ := step_bb15 (mem := mem) (locs := L_L011btail) (uw := uw) (h1 := p_L011btail_0) (h2 := p_L011btail_1) (h4 := p_L011btail_2) (h9 := p_L011btail_3) (h12 := p_L011btail_4) (h16 := p_L011btail_5) (hbm := hbm_cur)
                obtain ⟨p_L011b15_0, p_L011b15_1, p_L011b15_2, p_L011b15_3, p_L011b15_4⟩ := hp_L011b15
                subst m_L011b15
                have hword_eq : (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0) = notWord mask0 bitLen ow (BitVec.ofNat 64 0) i := by simp [notWord, maskFor, hLastArg]
                have htail_eq : (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow (BitVec.ofNat 64 0) i))) = (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0))) := by rw [← hcur, ← hword_eq]
                have hcur_di : lookupL mem (Dones + 8 * i) = some (.u ow) := by rw [← hcur]; exact hbm_cur
                have hmemStore := notMemInv_store T Dones DU bitLen mask0 ones none i mem ow (BitVec.ofNat 64 0) hTD hmem hiLt hcur_di (by simp [unkAt] : unkAt none i = (BitVec.ofNat 64 0))
                have hmemNext : NotMemInv T Dones DU bitLen mask0 ones none (i + 1) (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0))) := by
                  rw [htail_eq] at hmemStore
                  exact hmemStore
                have hnextCur : curAddr + 8 = Dones + 8 * (i + 1) := by omega
                have hnextCnt : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hnNext : n = ones.length - (i + 1) := by omega
                have hiLeNext : i + 1 ≤ ones.length := by omega
                obtain ⟨memFin, hevalFin, hmemFin⟩ := ih (i + 1) (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1) L_L011b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0))) (200 * (n + 1) + 2500) hnNext hiLeNext hnextCur hend hnextCnt p_L011b15_0 p_L011b15_1 p_L011b15_2 hmemNext (by omega)
                have hr_ok : ((.ok (.prod []) memFin) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
                have hnext_ih : ∀ f, (200 * (n + 1) + 2500) ≤ f → evalBlocks f NOT_FN L_L011b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0))) 1 uw = (.ok (.prod []) memFin) := by
                  intro f hf'
                  exact evalBlocks_mono_m (200 * (n + 1) + 2500) NOT_FN L_L011b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0))) 1 uw _ hevalFin hr_ok f hf'
                have hch_L011_c15 : ∀ f, ((200 * (n + 1) + 2500) + 1) ≤ f → evalBlocks f NOT_FN L_L011btail mem 15 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L011btail) (mem := mem) (uw := uw) (l1 := L_L011b15) (m1 := (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0)))) (cur := 15) (blk := (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1))) (K := (200 * (n + 1) + 2500)) (hblk := by decide) (hstm := hs_L011b15) (hterm := rfl) (t := 1) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hnext_ih f' (by omega)))
                have hch_L011_ctail : ∀ f, (((200 * (n + 1) + 2500) + 1) + 1) ≤ f → evalBlocks f NOT_FN L_L011b18 mem 13 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L011b18) (mem := mem) (uw := uw) (l1 := L_L011btail) (m1 := mem) (cur := 13) (blk := (Blk.mk 13 false [] (.goto 15))) (K := ((200 * (n + 1) + 2500) + 1)) (hblk := by decide) (hstm := hs_L011btail) (hterm := rfl) (t := 15) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L011_c15 f' (by omega)))
                have hch_L011_cb18 : ∀ f, (((200 * (n + 1) + 2500) + 2) + 1) ≤ f → evalBlocks f NOT_FN L_L011bdiv mem 18 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L011bdiv) (mem := mem) (uw := uw) (l1 := L_L011b18) (m1 := mem) (cur := 18) (blk := (Blk.mk 18 false [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] (.switchInt (.readP ⟨54, []⟩) [(0, 14)] 13))) (K := ((200 * (n + 1) + 2500) + 2)) (hblk := by decide) (hstm := hs_L011b18) (hterm := rfl) (e := (.readP ⟨54, []⟩)) (cases := [(0, 14)]) (oth := 13) (v1 := (.b true)) (tg := 1) (target := 13) (he := (evalR_readP_of_lookup mem L_L011b18 54 (.b true) p_L011b18_6)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L011_ctail f' (by omega)))
                have hch_L011_cdiv : ∀ f, (((200 * (n + 1) + 2500) + 3) + 1) ≤ f → evalBlocks f NOT_FN L_L011b11 mem 17 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L011b11) (mem := mem) (uw := uw) (l1 := L_L011bdiv) (m1 := mem) (cur := 17) (blk := (Blk.mk 17 false [(.assignP ⟨53, []⟩ (.readP ⟨56, []⟩))] (.goto 18))) (K := ((200 * (n + 1) + 2500) + 3)) (hblk := by decide) (hstm := hs_L011bdiv) (hterm := rfl) (t := 18) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L011_cb18 f' (by omega)))
                have hch_L011_cb11 : ∀ f, (((200 * (n + 1) + 2500) + 4) + 1) ≤ f → evalBlocks f NOT_FN L_L011b9 mem 11 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L011b9) (mem := mem) (uw := uw) (l1 := L_L011b11) (m1 := mem) (cur := 11) (blk := (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16))) (K := ((200 * (n + 1) + 2500) + 4)) (hblk := by decide) (hstm := hs_L011b11) (hterm := rfl) (e := (.readP ⟨58, []⟩)) (cases := [(0, 17)]) (oth := 16) (v1 := (.b false)) (tg := 0) (target := 17) (he := (evalR_readP_of_lookup mem L_L011b11 58 (.b false) p_L011b11_3)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L011_cdiv f' (by omega)))
                have hch_L011_cb9 : ∀ f, (((200 * (n + 1) + 2500) + 5) + 1) ≤ f → evalBlocks f NOT_FN L_L011b6 mem 9 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L011b6) (mem := mem) (uw := uw) (l1 := L_L011b9) (m1 := mem) (cur := 9) (blk := (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11))) (K := ((200 * (n + 1) + 2500) + 5)) (hblk := by decide) (hstm := hs_L011b9) (hterm := rfl) (t := 11) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L011_cb11 f' (by omega)))
                have hch_L011_cb6 : ∀ f, (((200 * (n + 1) + 2500) + 6) + 1) ≤ f → evalBlocks f NOT_FN L_L011b8 mem 6 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L011b8) (mem := mem) (uw := uw) (l1 := L_L011b6) (m1 := mem) (cur := 6) (blk := (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2))) (K := ((200 * (n + 1) + 2500) + 6)) (hblk := by decide) (hstm := hs_L011b6) (hterm := rfl) (e := (.readP ⟨44, []⟩)) (cases := [(0, 9), (1, 10)]) (oth := 2) (v1 := (.u 0#64)) (tg := 0) (target := 9) (he := (evalR_readP_of_lookup mem L_L011b6 44 (.u 0#64) p_L011b6_5)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L011_cb9 f' (by omega)))
                have hch_L011_cb8 : ∀ f, (((200 * (n + 1) + 2500) + 7) + 1) ≤ f → evalBlocks f NOT_FN L_L011b1 mem 8 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L011b1) (mem := mem) (uw := uw) (l1 := L_L011b8) (m1 := mem) (cur := 8) (blk := (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue))) (K := ((200 * (n + 1) + 2500) + 7)) (hblk := by decide) (hstm := hs_L011b8) (hterm := rfl) (e := (.notBool (.readP ⟨32, [(.field 1)]⟩))) (succ := 6) (uwT := .uContinue) (he := p_L011b8_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L011_cb6 f' (by omega)))
                have hch_L011_cb1 : ∀ f, (((200 * (n + 1) + 2500) + 8) + 1) ≤ f → evalBlocks f NOT_FN locs mem 1 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := locs) (mem := mem) (uw := uw) (l1 := L_L011b1) (m1 := mem) (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7))) (K := ((200 * (n + 1) + 2500) + 8)) (hblk := by decide) (hstm := hs_L011b1) (hterm := rfl) (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := (.b false)) (tg := 0) (target := 8) (he := (evalR_readP_of_lookup mem L_L011b1 37 (.b false) p_L011b1_4)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L011_cb8 f' (by omega)))
                refine ⟨memFin, ?_, hmemFin⟩
                exact (hch_L011_cb1) f (by omega)
              · have hneCA : curAddr ≠ endAddr := by omega
                obtain ⟨ow, how⟩ := nthOpt_some_of_lt ones i hiLt
                have hbm_cur : lookupL mem curAddr = some (.u ow) := by rw [hcur]; exact hmem.hRest i ow (by omega) how
                have hov8 : ¬ (cntW.toNat + 1 ≥ 18446744073709551616) := by omega
                obtain ⟨L_L010b1, m_L010b1, hs_L010b1, hp_L010b1⟩ := step_bb1_8 (mem := mem) (locs := locs) (uw := uw) (h1 := h1) (h2 := h2) (h4 := h4) (hne := hneCA)
                obtain ⟨p_L010b1_0, p_L010b1_1, p_L010b1_2, p_L010b1_3, p_L010b1_4, p_L010b1_5⟩ := hp_L010b1
                subst m_L010b1
                obtain ⟨L_L010b8, m_L010b8, hs_L010b8, hp_L010b8⟩ := step_bb8 (mem := mem) (locs := L_L010b1) (uw := uw) (h1 := p_L010b1_0) (h2 := p_L010b1_1) (h4 := p_L010b1_2) (h41 := p_L010b1_3) (hbm := hbm_cur) (hov := hov8)
                obtain ⟨p_L010b8_0, p_L010b8_1, p_L010b8_2, p_L010b8_3, p_L010b8_4, p_L010b8_5, p_L010b8_6, p_L010b8_7⟩ := hp_L010b8
                subst m_L010b8
                obtain ⟨L_L010b6, m_L010b6, hs_L010b6, hp_L010b6⟩ := step_bb6_none (mem := mem) (locs := L_L010b8) (uw := uw) (h1 := p_L010b8_0) (h2 := p_L010b8_1) (h4 := p_L010b8_2) (h32 := p_L010b8_3) (h31 := p_L010b8_4) (h34 := p_L010b8_5) (hmemT := hmem.hTri)
                obtain ⟨p_L010b6_0, p_L010b6_1, p_L010b6_2, p_L010b6_3, p_L010b6_4, p_L010b6_5, p_L010b6_6⟩ := hp_L010b6
                subst m_L010b6
                obtain ⟨L_L010b9, m_L010b9, hs_L010b9, hp_L010b9⟩ := step_bb9 (mem := mem) (locs := L_L010b6) (uw := uw) (h1 := p_L010b6_0) (h2 := p_L010b6_1) (h4 := p_L010b6_2) (h8 := p_L010b6_3) (h9 := p_L010b6_4)
                obtain ⟨p_L010b9_0, p_L010b9_1, p_L010b9_2, p_L010b9_3, p_L010b9_4, p_L010b9_5, p_L010b9_6⟩ := hp_L010b9
                subst m_L010b9
                obtain ⟨L_L010b11, m_L010b11, hs_L010b11, hp_L010b11⟩ := step_bb11_rem0 (mem := mem) (locs := L_L010b9) (uw := uw) (h1 := p_L010b9_0) (h2 := p_L010b9_1) (h4 := p_L010b9_2) (h9 := p_L010b9_5) (h10 := p_L010b9_3) (hbm := hbm_cur) (h8 := p_L010b9_4) (hmemT := hmem.hTri) (hlenW := hlenW) (hremW := hremW) (hmod := hmod)
                obtain ⟨p_L010b11_0, p_L010b11_1, p_L010b11_2, p_L010b11_3, p_L010b11_4, p_L010b11_5, p_L010b11_6, p_L010b11_7, p_L010b11_8, p_L010b11_9⟩ := hp_L010b11
                subst m_L010b11
                obtain ⟨L_L010bdiv, m_L010bdiv, hs_L010bdiv, hp_L010bdiv⟩ := step_bb17 (mem := mem) (locs := L_L010b11) (uw := uw) (h1 := p_L010b11_4) (h2 := p_L010b11_5) (h56 := p_L010b11_2) (h4 := p_L010b11_6) (h8 := p_L010b11_7) (h9 := p_L010b11_8) (h12 := p_L010b11_0) (h16 := p_L010b11_1)
                obtain ⟨p_L010bdiv_0, p_L010bdiv_1, p_L010bdiv_2, p_L010bdiv_3, p_L010bdiv_4, p_L010bdiv_5, p_L010bdiv_6, p_L010bdiv_7, p_L010bdiv_8⟩ := hp_L010bdiv
                subst m_L010bdiv
                have hdivT : (div64W bitLen).toNat = bitLen / 64 := div64W_toNat_m bitLen hbit
                have hadd1T : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hcdT : ((div64W bitLen)).toNat = cdNat bitLen := by simp [cdNat, hmod, hdivT]
                have hne18 : ((div64W bitLen)).toNat ≠ (cntW + BitVec.ofNat 64 1).toNat := by rw [hcdT, hadd1T]; omega
                obtain ⟨L_L010b18, m_L010b18, hs_L010b18, hp_L010b18⟩ := step_bb18_14 (mem := mem) (locs := L_L010bdiv) (uw := uw) (h1 := p_L010bdiv_0) (h2 := p_L010bdiv_1) (h8 := p_L010bdiv_3) (h53 := p_L010bdiv_7) (h4 := p_L010bdiv_2) (h9 := p_L010bdiv_4) (h12 := p_L010bdiv_5) (h16 := p_L010bdiv_6) (hne := hne18)
                obtain ⟨p_L010b18_0, p_L010b18_1, p_L010b18_2, p_L010b18_3, p_L010b18_4, p_L010b18_5, p_L010b18_6, p_L010b18_7⟩ := hp_L010b18
                subst m_L010b18
                obtain ⟨L_L010btail, m_L010btail, hs_L010btail, hp_L010btail⟩ := step_bb14 (mem := mem) (locs := L_L010b18) (uw := uw) (h1 := p_L010b18_0) (h2 := p_L010b18_1) (h4 := p_L010b18_2) (h9 := p_L010b18_3) (h12 := p_L010b18_4)
                obtain ⟨p_L010btail_0, p_L010btail_1, p_L010btail_2, p_L010btail_3, p_L010btail_4, p_L010btail_5, p_L010btail_6⟩ := hp_L010btail
                subst m_L010btail
                obtain ⟨L_L010b15, m_L010b15, hs_L010b15, hp_L010b15⟩ := step_bb15 (mem := mem) (locs := L_L010btail) (uw := uw) (h1 := p_L010btail_0) (h2 := p_L010btail_1) (h4 := p_L010btail_2) (h9 := p_L010btail_3) (h12 := p_L010btail_4) (h16 := p_L010btail_5) (hbm := hbm_cur)
                obtain ⟨p_L010b15_0, p_L010b15_1, p_L010b15_2, p_L010b15_3, p_L010b15_4⟩ := hp_L010b15
                subst m_L010b15
                have hword_eq : (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)) = notWord mask0 bitLen ow (BitVec.ofNat 64 0) i := by simp [notWord, maskFor, hLastArg]
                have htail_eq : (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow (BitVec.ofNat 64 0) i))) = (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)))) := by rw [← hcur, ← hword_eq]
                have hcur_di : lookupL mem (Dones + 8 * i) = some (.u ow) := by rw [← hcur]; exact hbm_cur
                have hmemStore := notMemInv_store T Dones DU bitLen mask0 ones none i mem ow (BitVec.ofNat 64 0) hTD hmem hiLt hcur_di (by simp [unkAt] : unkAt none i = (BitVec.ofNat 64 0))
                have hmemNext : NotMemInv T Dones DU bitLen mask0 ones none (i + 1) (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)))) := by
                  rw [htail_eq] at hmemStore
                  exact hmemStore
                have hnextCur : curAddr + 8 = Dones + 8 * (i + 1) := by omega
                have hnextCnt : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hnNext : n = ones.length - (i + 1) := by omega
                have hiLeNext : i + 1 ≤ ones.length := by omega
                obtain ⟨memFin, hevalFin, hmemFin⟩ := ih (i + 1) (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1) L_L010b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)))) (200 * (n + 1) + 2500) hnNext hiLeNext hnextCur hend hnextCnt p_L010b15_0 p_L010b15_1 p_L010b15_2 hmemNext (by omega)
                have hr_ok : ((.ok (.prod []) memFin) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
                have hnext_ih : ∀ f, (200 * (n + 1) + 2500) ≤ f → evalBlocks f NOT_FN L_L010b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)))) 1 uw = (.ok (.prod []) memFin) := by
                  intro f hf'
                  exact evalBlocks_mono_m (200 * (n + 1) + 2500) NOT_FN L_L010b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)))) 1 uw _ hevalFin hr_ok f hf'
                have hch_L010_c15 : ∀ f, ((200 * (n + 1) + 2500) + 1) ≤ f → evalBlocks f NOT_FN L_L010btail mem 15 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L010btail) (mem := mem) (uw := uw) (l1 := L_L010b15) (m1 := (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615))))) (cur := 15) (blk := (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1))) (K := (200 * (n + 1) + 2500)) (hblk := by decide) (hstm := hs_L010b15) (hterm := rfl) (t := 1) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hnext_ih f' (by omega)))
                have hch_L010_ctail : ∀ f, (((200 * (n + 1) + 2500) + 1) + 1) ≤ f → evalBlocks f NOT_FN L_L010b18 mem 14 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L010b18) (mem := mem) (uw := uw) (l1 := L_L010btail) (m1 := mem) (cur := 14) (blk := (Blk.mk 14 false [(.assignP ⟨16, []⟩ .constMax)] (.goto 15))) (K := ((200 * (n + 1) + 2500) + 1)) (hblk := by decide) (hstm := hs_L010btail) (hterm := rfl) (t := 15) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L010_c15 f' (by omega)))
                have hch_L010_cb18 : ∀ f, (((200 * (n + 1) + 2500) + 2) + 1) ≤ f → evalBlocks f NOT_FN L_L010bdiv mem 18 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L010bdiv) (mem := mem) (uw := uw) (l1 := L_L010b18) (m1 := mem) (cur := 18) (blk := (Blk.mk 18 false [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] (.switchInt (.readP ⟨54, []⟩) [(0, 14)] 13))) (K := ((200 * (n + 1) + 2500) + 2)) (hblk := by decide) (hstm := hs_L010b18) (hterm := rfl) (e := (.readP ⟨54, []⟩)) (cases := [(0, 14)]) (oth := 13) (v1 := (.b false)) (tg := 0) (target := 14) (he := (evalR_readP_of_lookup mem L_L010b18 54 (.b false) p_L010b18_6)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L010_ctail f' (by omega)))
                have hch_L010_cdiv : ∀ f, (((200 * (n + 1) + 2500) + 3) + 1) ≤ f → evalBlocks f NOT_FN L_L010b11 mem 17 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L010b11) (mem := mem) (uw := uw) (l1 := L_L010bdiv) (m1 := mem) (cur := 17) (blk := (Blk.mk 17 false [(.assignP ⟨53, []⟩ (.readP ⟨56, []⟩))] (.goto 18))) (K := ((200 * (n + 1) + 2500) + 3)) (hblk := by decide) (hstm := hs_L010bdiv) (hterm := rfl) (t := 18) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L010_cb18 f' (by omega)))
                have hch_L010_cb11 : ∀ f, (((200 * (n + 1) + 2500) + 4) + 1) ≤ f → evalBlocks f NOT_FN L_L010b9 mem 11 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L010b9) (mem := mem) (uw := uw) (l1 := L_L010b11) (m1 := mem) (cur := 11) (blk := (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16))) (K := ((200 * (n + 1) + 2500) + 4)) (hblk := by decide) (hstm := hs_L010b11) (hterm := rfl) (e := (.readP ⟨58, []⟩)) (cases := [(0, 17)]) (oth := 16) (v1 := (.b false)) (tg := 0) (target := 17) (he := (evalR_readP_of_lookup mem L_L010b11 58 (.b false) p_L010b11_3)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L010_cdiv f' (by omega)))
                have hch_L010_cb9 : ∀ f, (((200 * (n + 1) + 2500) + 5) + 1) ≤ f → evalBlocks f NOT_FN L_L010b6 mem 9 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L010b6) (mem := mem) (uw := uw) (l1 := L_L010b9) (m1 := mem) (cur := 9) (blk := (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11))) (K := ((200 * (n + 1) + 2500) + 5)) (hblk := by decide) (hstm := hs_L010b9) (hterm := rfl) (t := 11) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L010_cb11 f' (by omega)))
                have hch_L010_cb6 : ∀ f, (((200 * (n + 1) + 2500) + 6) + 1) ≤ f → evalBlocks f NOT_FN L_L010b8 mem 6 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L010b8) (mem := mem) (uw := uw) (l1 := L_L010b6) (m1 := mem) (cur := 6) (blk := (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2))) (K := ((200 * (n + 1) + 2500) + 6)) (hblk := by decide) (hstm := hs_L010b6) (hterm := rfl) (e := (.readP ⟨44, []⟩)) (cases := [(0, 9), (1, 10)]) (oth := 2) (v1 := (.u 0#64)) (tg := 0) (target := 9) (he := (evalR_readP_of_lookup mem L_L010b6 44 (.u 0#64) p_L010b6_5)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L010_cb9 f' (by omega)))
                have hch_L010_cb8 : ∀ f, (((200 * (n + 1) + 2500) + 7) + 1) ≤ f → evalBlocks f NOT_FN L_L010b1 mem 8 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L010b1) (mem := mem) (uw := uw) (l1 := L_L010b8) (m1 := mem) (cur := 8) (blk := (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue))) (K := ((200 * (n + 1) + 2500) + 7)) (hblk := by decide) (hstm := hs_L010b8) (hterm := rfl) (e := (.notBool (.readP ⟨32, [(.field 1)]⟩))) (succ := 6) (uwT := .uContinue) (he := p_L010b8_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L010_cb6 f' (by omega)))
                have hch_L010_cb1 : ∀ f, (((200 * (n + 1) + 2500) + 8) + 1) ≤ f → evalBlocks f NOT_FN locs mem 1 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := locs) (mem := mem) (uw := uw) (l1 := L_L010b1) (m1 := mem) (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7))) (K := ((200 * (n + 1) + 2500) + 8)) (hblk := by decide) (hstm := hs_L010b1) (hterm := rfl) (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := (.b false)) (tg := 0) (target := 8) (he := (evalR_readP_of_lookup mem L_L010b1 37 (.b false) p_L010b1_4)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L010_cb8 f' (by omega)))
                refine ⟨memFin, ?_, hmemFin⟩
                exact (hch_L010_cb1) f (by omega)
            · by_cases hLastArg : i + 1 = cdNat bitLen
              · have hneCA : curAddr ≠ endAddr := by omega
                obtain ⟨ow, how⟩ := nthOpt_some_of_lt ones i hiLt
                have hbm_cur : lookupL mem curAddr = some (.u ow) := by rw [hcur]; exact hmem.hRest i ow (by omega) how
                have hov8 : ¬ (cntW.toNat + 1 ≥ 18446744073709551616) := by omega
                obtain ⟨L_L001b1, m_L001b1, hs_L001b1, hp_L001b1⟩ := step_bb1_8 (mem := mem) (locs := locs) (uw := uw) (h1 := h1) (h2 := h2) (h4 := h4) (hne := hneCA)
                obtain ⟨p_L001b1_0, p_L001b1_1, p_L001b1_2, p_L001b1_3, p_L001b1_4, p_L001b1_5⟩ := hp_L001b1
                subst m_L001b1
                obtain ⟨L_L001b8, m_L001b8, hs_L001b8, hp_L001b8⟩ := step_bb8 (mem := mem) (locs := L_L001b1) (uw := uw) (h1 := p_L001b1_0) (h2 := p_L001b1_1) (h4 := p_L001b1_2) (h41 := p_L001b1_3) (hbm := hbm_cur) (hov := hov8)
                obtain ⟨p_L001b8_0, p_L001b8_1, p_L001b8_2, p_L001b8_3, p_L001b8_4, p_L001b8_5, p_L001b8_6, p_L001b8_7⟩ := hp_L001b8
                subst m_L001b8
                obtain ⟨L_L001b6, m_L001b6, hs_L001b6, hp_L001b6⟩ := step_bb6_none (mem := mem) (locs := L_L001b8) (uw := uw) (h1 := p_L001b8_0) (h2 := p_L001b8_1) (h4 := p_L001b8_2) (h32 := p_L001b8_3) (h31 := p_L001b8_4) (h34 := p_L001b8_5) (hmemT := hmem.hTri)
                obtain ⟨p_L001b6_0, p_L001b6_1, p_L001b6_2, p_L001b6_3, p_L001b6_4, p_L001b6_5, p_L001b6_6⟩ := hp_L001b6
                subst m_L001b6
                obtain ⟨L_L001b9, m_L001b9, hs_L001b9, hp_L001b9⟩ := step_bb9 (mem := mem) (locs := L_L001b6) (uw := uw) (h1 := p_L001b6_0) (h2 := p_L001b6_1) (h4 := p_L001b6_2) (h8 := p_L001b6_3) (h9 := p_L001b6_4)
                obtain ⟨p_L001b9_0, p_L001b9_1, p_L001b9_2, p_L001b9_3, p_L001b9_4, p_L001b9_5, p_L001b9_6⟩ := hp_L001b9
                subst m_L001b9
                obtain ⟨L_L001b11, m_L001b11, hs_L001b11, hp_L001b11⟩ := step_bb11_remNe (mem := mem) (locs := L_L001b9) (uw := uw) (h1 := p_L001b9_0) (h2 := p_L001b9_1) (h4 := p_L001b9_2) (h9 := p_L001b9_5) (h10 := p_L001b9_3) (hbm := hbm_cur) (h8 := p_L001b9_4) (hmemT := hmem.hTri) (hlenW := hlenW) (hremW := hremW) (hmod := (by omega : bitLen % 64 ≠ 0))
                obtain ⟨p_L001b11_0, p_L001b11_1, p_L001b11_2, p_L001b11_3, p_L001b11_4, p_L001b11_5, p_L001b11_6, p_L001b11_7, p_L001b11_8, p_L001b11_9⟩ := hp_L001b11
                subst m_L001b11
                obtain ⟨L_L001bdiv, m_L001bdiv, hs_L001bdiv, hp_L001bdiv⟩ := step_bb16 (mem := mem) (locs := L_L001b11) (uw := uw) (h1 := p_L001b11_4) (h2 := p_L001b11_5) (h56 := p_L001b11_2) (h4 := p_L001b11_6) (h8 := p_L001b11_7) (h9 := p_L001b11_8) (h12 := p_L001b11_0) (h16 := p_L001b11_1)
                obtain ⟨p_L001bdiv_0, p_L001bdiv_1, p_L001bdiv_2, p_L001bdiv_3, p_L001bdiv_4, p_L001bdiv_5, p_L001bdiv_6, p_L001bdiv_7, p_L001bdiv_8⟩ := hp_L001bdiv
                subst m_L001bdiv
                have hdivT : (div64W bitLen).toNat = bitLen / 64 := div64W_toNat_m bitLen hbit
                have hadd1T : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hadd2 : ((div64W bitLen) + BitVec.ofNat 64 1).toNat = (div64W bitLen).toNat + 1 := bit_add1_toNat_of_lt _ (by rw [hdivT]; omega)
                have hcdT : (((div64W bitLen) + BitVec.ofNat 64 1)).toNat = cdNat bitLen := by simp [cdNat, hmod, hdivT, hadd2]
                have heq18 : (((div64W bitLen) + BitVec.ofNat 64 1)).toNat = (cntW + BitVec.ofNat 64 1).toNat := by rw [hcdT, hadd1T]; omega
                obtain ⟨L_L001b18, m_L001b18, hs_L001b18, hp_L001b18⟩ := step_bb18_13 (mem := mem) (locs := L_L001bdiv) (uw := uw) (h1 := p_L001bdiv_0) (h2 := p_L001bdiv_1) (h8 := p_L001bdiv_3) (h53 := p_L001bdiv_7) (h4 := p_L001bdiv_2) (h9 := p_L001bdiv_4) (h12 := p_L001bdiv_5) (h16 := p_L001bdiv_6) (heq := heq18)
                obtain ⟨p_L001b18_0, p_L001b18_1, p_L001b18_2, p_L001b18_3, p_L001b18_4, p_L001b18_5, p_L001b18_6, p_L001b18_7⟩ := hp_L001b18
                subst m_L001b18
                obtain ⟨L_L001btail, m_L001btail, hs_L001btail, hp_L001btail⟩ := step_bb13 (mem := mem) (locs := L_L001b18) (uw := uw) (h1 := p_L001b18_0) (h2 := p_L001b18_1) (h4 := p_L001b18_2) (h9 := p_L001b18_3) (h12 := p_L001b18_4) (h16 := p_L001b18_5)
                obtain ⟨p_L001btail_0, p_L001btail_1, p_L001btail_2, p_L001btail_3, p_L001btail_4, p_L001btail_5, p_L001btail_6⟩ := hp_L001btail
                subst m_L001btail
                obtain ⟨L_L001b15, m_L001b15, hs_L001b15, hp_L001b15⟩ := step_bb15 (mem := mem) (locs := L_L001btail) (uw := uw) (h1 := p_L001btail_0) (h2 := p_L001btail_1) (h4 := p_L001btail_2) (h9 := p_L001btail_3) (h12 := p_L001btail_4) (h16 := p_L001btail_5) (hbm := hbm_cur)
                obtain ⟨p_L001b15_0, p_L001b15_1, p_L001b15_2, p_L001b15_3, p_L001b15_4⟩ := hp_L001b15
                subst m_L001b15
                have hword_eq : (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0) = notWord mask0 bitLen ow (BitVec.ofNat 64 0) i := by simp [notWord, maskFor, hLastArg]
                have htail_eq : (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow (BitVec.ofNat 64 0) i))) = (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0))) := by rw [← hcur, ← hword_eq]
                have hcur_di : lookupL mem (Dones + 8 * i) = some (.u ow) := by rw [← hcur]; exact hbm_cur
                have hmemStore := notMemInv_store T Dones DU bitLen mask0 ones none i mem ow (BitVec.ofNat 64 0) hTD hmem hiLt hcur_di (by simp [unkAt] : unkAt none i = (BitVec.ofNat 64 0))
                have hmemNext : NotMemInv T Dones DU bitLen mask0 ones none (i + 1) (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0))) := by
                  rw [htail_eq] at hmemStore
                  exact hmemStore
                have hnextCur : curAddr + 8 = Dones + 8 * (i + 1) := by omega
                have hnextCnt : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hnNext : n = ones.length - (i + 1) := by omega
                have hiLeNext : i + 1 ≤ ones.length := by omega
                obtain ⟨memFin, hevalFin, hmemFin⟩ := ih (i + 1) (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1) L_L001b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0))) (200 * (n + 1) + 2500) hnNext hiLeNext hnextCur hend hnextCnt p_L001b15_0 p_L001b15_1 p_L001b15_2 hmemNext (by omega)
                have hr_ok : ((.ok (.prod []) memFin) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
                have hnext_ih : ∀ f, (200 * (n + 1) + 2500) ≤ f → evalBlocks f NOT_FN L_L001b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0))) 1 uw = (.ok (.prod []) memFin) := by
                  intro f hf'
                  exact evalBlocks_mono_m (200 * (n + 1) + 2500) NOT_FN L_L001b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0))) 1 uw _ hevalFin hr_ok f hf'
                have hch_L001_c15 : ∀ f, ((200 * (n + 1) + 2500) + 1) ≤ f → evalBlocks f NOT_FN L_L001btail mem 15 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L001btail) (mem := mem) (uw := uw) (l1 := L_L001b15) (m1 := (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) mask0)))) (cur := 15) (blk := (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1))) (K := (200 * (n + 1) + 2500)) (hblk := by decide) (hstm := hs_L001b15) (hterm := rfl) (t := 1) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hnext_ih f' (by omega)))
                have hch_L001_ctail : ∀ f, (((200 * (n + 1) + 2500) + 1) + 1) ≤ f → evalBlocks f NOT_FN L_L001b18 mem 13 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L001b18) (mem := mem) (uw := uw) (l1 := L_L001btail) (m1 := mem) (cur := 13) (blk := (Blk.mk 13 false [] (.goto 15))) (K := ((200 * (n + 1) + 2500) + 1)) (hblk := by decide) (hstm := hs_L001btail) (hterm := rfl) (t := 15) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L001_c15 f' (by omega)))
                have hch_L001_cb18 : ∀ f, (((200 * (n + 1) + 2500) + 2) + 1) ≤ f → evalBlocks f NOT_FN L_L001bdiv mem 18 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L001bdiv) (mem := mem) (uw := uw) (l1 := L_L001b18) (m1 := mem) (cur := 18) (blk := (Blk.mk 18 false [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] (.switchInt (.readP ⟨54, []⟩) [(0, 14)] 13))) (K := ((200 * (n + 1) + 2500) + 2)) (hblk := by decide) (hstm := hs_L001b18) (hterm := rfl) (e := (.readP ⟨54, []⟩)) (cases := [(0, 14)]) (oth := 13) (v1 := (.b true)) (tg := 1) (target := 13) (he := (evalR_readP_of_lookup mem L_L001b18 54 (.b true) p_L001b18_6)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L001_ctail f' (by omega)))
                have hch_L001_cdiv : ∀ f, (((200 * (n + 1) + 2500) + 3) + 1) ≤ f → evalBlocks f NOT_FN L_L001b11 mem 16 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L001b11) (mem := mem) (uw := uw) (l1 := L_L001bdiv) (m1 := mem) (cur := 16) (blk := (Blk.mk 16 false [(.assignP ⟨53, []⟩ (.bin .add (.readP ⟨56, []⟩) (.constN 1)))] (.goto 18))) (K := ((200 * (n + 1) + 2500) + 3)) (hblk := by decide) (hstm := hs_L001bdiv) (hterm := rfl) (t := 18) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L001_cb18 f' (by omega)))
                have hch_L001_cb11 : ∀ f, (((200 * (n + 1) + 2500) + 4) + 1) ≤ f → evalBlocks f NOT_FN L_L001b9 mem 11 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L001b9) (mem := mem) (uw := uw) (l1 := L_L001b11) (m1 := mem) (cur := 11) (blk := (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16))) (K := ((200 * (n + 1) + 2500) + 4)) (hblk := by decide) (hstm := hs_L001b11) (hterm := rfl) (e := (.readP ⟨58, []⟩)) (cases := [(0, 17)]) (oth := 16) (v1 := (.b true)) (tg := 1) (target := 16) (he := (evalR_readP_of_lookup mem L_L001b11 58 (.b true) p_L001b11_3)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L001_cdiv f' (by omega)))
                have hch_L001_cb9 : ∀ f, (((200 * (n + 1) + 2500) + 5) + 1) ≤ f → evalBlocks f NOT_FN L_L001b6 mem 9 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L001b6) (mem := mem) (uw := uw) (l1 := L_L001b9) (m1 := mem) (cur := 9) (blk := (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11))) (K := ((200 * (n + 1) + 2500) + 5)) (hblk := by decide) (hstm := hs_L001b9) (hterm := rfl) (t := 11) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L001_cb11 f' (by omega)))
                have hch_L001_cb6 : ∀ f, (((200 * (n + 1) + 2500) + 6) + 1) ≤ f → evalBlocks f NOT_FN L_L001b8 mem 6 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L001b8) (mem := mem) (uw := uw) (l1 := L_L001b6) (m1 := mem) (cur := 6) (blk := (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2))) (K := ((200 * (n + 1) + 2500) + 6)) (hblk := by decide) (hstm := hs_L001b6) (hterm := rfl) (e := (.readP ⟨44, []⟩)) (cases := [(0, 9), (1, 10)]) (oth := 2) (v1 := (.u 0#64)) (tg := 0) (target := 9) (he := (evalR_readP_of_lookup mem L_L001b6 44 (.u 0#64) p_L001b6_5)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L001_cb9 f' (by omega)))
                have hch_L001_cb8 : ∀ f, (((200 * (n + 1) + 2500) + 7) + 1) ≤ f → evalBlocks f NOT_FN L_L001b1 mem 8 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L001b1) (mem := mem) (uw := uw) (l1 := L_L001b8) (m1 := mem) (cur := 8) (blk := (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue))) (K := ((200 * (n + 1) + 2500) + 7)) (hblk := by decide) (hstm := hs_L001b8) (hterm := rfl) (e := (.notBool (.readP ⟨32, [(.field 1)]⟩))) (succ := 6) (uwT := .uContinue) (he := p_L001b8_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L001_cb6 f' (by omega)))
                have hch_L001_cb1 : ∀ f, (((200 * (n + 1) + 2500) + 8) + 1) ≤ f → evalBlocks f NOT_FN locs mem 1 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := locs) (mem := mem) (uw := uw) (l1 := L_L001b1) (m1 := mem) (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7))) (K := ((200 * (n + 1) + 2500) + 8)) (hblk := by decide) (hstm := hs_L001b1) (hterm := rfl) (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := (.b false)) (tg := 0) (target := 8) (he := (evalR_readP_of_lookup mem L_L001b1 37 (.b false) p_L001b1_4)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L001_cb8 f' (by omega)))
                refine ⟨memFin, ?_, hmemFin⟩
                exact (hch_L001_cb1) f (by omega)
              · have hneCA : curAddr ≠ endAddr := by omega
                obtain ⟨ow, how⟩ := nthOpt_some_of_lt ones i hiLt
                have hbm_cur : lookupL mem curAddr = some (.u ow) := by rw [hcur]; exact hmem.hRest i ow (by omega) how
                have hov8 : ¬ (cntW.toNat + 1 ≥ 18446744073709551616) := by omega
                obtain ⟨L_L000b1, m_L000b1, hs_L000b1, hp_L000b1⟩ := step_bb1_8 (mem := mem) (locs := locs) (uw := uw) (h1 := h1) (h2 := h2) (h4 := h4) (hne := hneCA)
                obtain ⟨p_L000b1_0, p_L000b1_1, p_L000b1_2, p_L000b1_3, p_L000b1_4, p_L000b1_5⟩ := hp_L000b1
                subst m_L000b1
                obtain ⟨L_L000b8, m_L000b8, hs_L000b8, hp_L000b8⟩ := step_bb8 (mem := mem) (locs := L_L000b1) (uw := uw) (h1 := p_L000b1_0) (h2 := p_L000b1_1) (h4 := p_L000b1_2) (h41 := p_L000b1_3) (hbm := hbm_cur) (hov := hov8)
                obtain ⟨p_L000b8_0, p_L000b8_1, p_L000b8_2, p_L000b8_3, p_L000b8_4, p_L000b8_5, p_L000b8_6, p_L000b8_7⟩ := hp_L000b8
                subst m_L000b8
                obtain ⟨L_L000b6, m_L000b6, hs_L000b6, hp_L000b6⟩ := step_bb6_none (mem := mem) (locs := L_L000b8) (uw := uw) (h1 := p_L000b8_0) (h2 := p_L000b8_1) (h4 := p_L000b8_2) (h32 := p_L000b8_3) (h31 := p_L000b8_4) (h34 := p_L000b8_5) (hmemT := hmem.hTri)
                obtain ⟨p_L000b6_0, p_L000b6_1, p_L000b6_2, p_L000b6_3, p_L000b6_4, p_L000b6_5, p_L000b6_6⟩ := hp_L000b6
                subst m_L000b6
                obtain ⟨L_L000b9, m_L000b9, hs_L000b9, hp_L000b9⟩ := step_bb9 (mem := mem) (locs := L_L000b6) (uw := uw) (h1 := p_L000b6_0) (h2 := p_L000b6_1) (h4 := p_L000b6_2) (h8 := p_L000b6_3) (h9 := p_L000b6_4)
                obtain ⟨p_L000b9_0, p_L000b9_1, p_L000b9_2, p_L000b9_3, p_L000b9_4, p_L000b9_5, p_L000b9_6⟩ := hp_L000b9
                subst m_L000b9
                obtain ⟨L_L000b11, m_L000b11, hs_L000b11, hp_L000b11⟩ := step_bb11_remNe (mem := mem) (locs := L_L000b9) (uw := uw) (h1 := p_L000b9_0) (h2 := p_L000b9_1) (h4 := p_L000b9_2) (h9 := p_L000b9_5) (h10 := p_L000b9_3) (hbm := hbm_cur) (h8 := p_L000b9_4) (hmemT := hmem.hTri) (hlenW := hlenW) (hremW := hremW) (hmod := (by omega : bitLen % 64 ≠ 0))
                obtain ⟨p_L000b11_0, p_L000b11_1, p_L000b11_2, p_L000b11_3, p_L000b11_4, p_L000b11_5, p_L000b11_6, p_L000b11_7, p_L000b11_8, p_L000b11_9⟩ := hp_L000b11
                subst m_L000b11
                obtain ⟨L_L000bdiv, m_L000bdiv, hs_L000bdiv, hp_L000bdiv⟩ := step_bb16 (mem := mem) (locs := L_L000b11) (uw := uw) (h1 := p_L000b11_4) (h2 := p_L000b11_5) (h56 := p_L000b11_2) (h4 := p_L000b11_6) (h8 := p_L000b11_7) (h9 := p_L000b11_8) (h12 := p_L000b11_0) (h16 := p_L000b11_1)
                obtain ⟨p_L000bdiv_0, p_L000bdiv_1, p_L000bdiv_2, p_L000bdiv_3, p_L000bdiv_4, p_L000bdiv_5, p_L000bdiv_6, p_L000bdiv_7, p_L000bdiv_8⟩ := hp_L000bdiv
                subst m_L000bdiv
                have hdivT : (div64W bitLen).toNat = bitLen / 64 := div64W_toNat_m bitLen hbit
                have hadd1T : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hadd2 : ((div64W bitLen) + BitVec.ofNat 64 1).toNat = (div64W bitLen).toNat + 1 := bit_add1_toNat_of_lt _ (by rw [hdivT]; omega)
                have hcdT : (((div64W bitLen) + BitVec.ofNat 64 1)).toNat = cdNat bitLen := by simp [cdNat, hmod, hdivT, hadd2]
                have hne18 : (((div64W bitLen) + BitVec.ofNat 64 1)).toNat ≠ (cntW + BitVec.ofNat 64 1).toNat := by rw [hcdT, hadd1T]; omega
                obtain ⟨L_L000b18, m_L000b18, hs_L000b18, hp_L000b18⟩ := step_bb18_14 (mem := mem) (locs := L_L000bdiv) (uw := uw) (h1 := p_L000bdiv_0) (h2 := p_L000bdiv_1) (h8 := p_L000bdiv_3) (h53 := p_L000bdiv_7) (h4 := p_L000bdiv_2) (h9 := p_L000bdiv_4) (h12 := p_L000bdiv_5) (h16 := p_L000bdiv_6) (hne := hne18)
                obtain ⟨p_L000b18_0, p_L000b18_1, p_L000b18_2, p_L000b18_3, p_L000b18_4, p_L000b18_5, p_L000b18_6, p_L000b18_7⟩ := hp_L000b18
                subst m_L000b18
                obtain ⟨L_L000btail, m_L000btail, hs_L000btail, hp_L000btail⟩ := step_bb14 (mem := mem) (locs := L_L000b18) (uw := uw) (h1 := p_L000b18_0) (h2 := p_L000b18_1) (h4 := p_L000b18_2) (h9 := p_L000b18_3) (h12 := p_L000b18_4)
                obtain ⟨p_L000btail_0, p_L000btail_1, p_L000btail_2, p_L000btail_3, p_L000btail_4, p_L000btail_5, p_L000btail_6⟩ := hp_L000btail
                subst m_L000btail
                obtain ⟨L_L000b15, m_L000b15, hs_L000b15, hp_L000b15⟩ := step_bb15 (mem := mem) (locs := L_L000btail) (uw := uw) (h1 := p_L000btail_0) (h2 := p_L000btail_1) (h4 := p_L000btail_2) (h9 := p_L000btail_3) (h12 := p_L000btail_4) (h16 := p_L000btail_5) (hbm := hbm_cur)
                obtain ⟨p_L000b15_0, p_L000b15_1, p_L000b15_2, p_L000b15_3, p_L000b15_4⟩ := hp_L000b15
                subst m_L000b15
                have hword_eq : (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)) = notWord mask0 bitLen ow (BitVec.ofNat 64 0) i := by simp [notWord, maskFor, hLastArg]
                have htail_eq : (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow (BitVec.ofNat 64 0) i))) = (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)))) := by rw [← hcur, ← hword_eq]
                have hcur_di : lookupL mem (Dones + 8 * i) = some (.u ow) := by rw [← hcur]; exact hbm_cur
                have hmemStore := notMemInv_store T Dones DU bitLen mask0 ones none i mem ow (BitVec.ofNat 64 0) hTD hmem hiLt hcur_di (by simp [unkAt] : unkAt none i = (BitVec.ofNat 64 0))
                have hmemNext : NotMemInv T Dones DU bitLen mask0 ones none (i + 1) (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)))) := by
                  rw [htail_eq] at hmemStore
                  exact hmemStore
                have hnextCur : curAddr + 8 = Dones + 8 * (i + 1) := by omega
                have hnextCnt : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hnNext : n = ones.length - (i + 1) := by omega
                have hiLeNext : i + 1 ≤ ones.length := by omega
                obtain ⟨memFin, hevalFin, hmemFin⟩ := ih (i + 1) (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1) L_L000b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)))) (200 * (n + 1) + 2500) hnNext hiLeNext hnextCur hend hnextCnt p_L000b15_0 p_L000b15_1 p_L000b15_2 hmemNext (by omega)
                have hr_ok : ((.ok (.prod []) memFin) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
                have hnext_ih : ∀ f, (200 * (n + 1) + 2500) ≤ f → evalBlocks f NOT_FN L_L000b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)))) 1 uw = (.ok (.prod []) memFin) := by
                  intro f hf'
                  exact evalBlocks_mono_m (200 * (n + 1) + 2500) NOT_FN L_L000b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615)))) 1 uw _ hevalFin hr_ok f hf'
                have hch_L000_c15 : ∀ f, ((200 * (n + 1) + 2500) + 1) ≤ f → evalBlocks f NOT_FN L_L000btail mem 15 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L000btail) (mem := mem) (uw := uw) (l1 := L_L000b15) (m1 := (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow (BitVec.ofNat 64 0))) (BitVec.ofNat 64 18446744073709551615))))) (cur := 15) (blk := (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1))) (K := (200 * (n + 1) + 2500)) (hblk := by decide) (hstm := hs_L000b15) (hterm := rfl) (t := 1) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hnext_ih f' (by omega)))
                have hch_L000_ctail : ∀ f, (((200 * (n + 1) + 2500) + 1) + 1) ≤ f → evalBlocks f NOT_FN L_L000b18 mem 14 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L000b18) (mem := mem) (uw := uw) (l1 := L_L000btail) (m1 := mem) (cur := 14) (blk := (Blk.mk 14 false [(.assignP ⟨16, []⟩ .constMax)] (.goto 15))) (K := ((200 * (n + 1) + 2500) + 1)) (hblk := by decide) (hstm := hs_L000btail) (hterm := rfl) (t := 15) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L000_c15 f' (by omega)))
                have hch_L000_cb18 : ∀ f, (((200 * (n + 1) + 2500) + 2) + 1) ≤ f → evalBlocks f NOT_FN L_L000bdiv mem 18 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L000bdiv) (mem := mem) (uw := uw) (l1 := L_L000b18) (m1 := mem) (cur := 18) (blk := (Blk.mk 18 false [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] (.switchInt (.readP ⟨54, []⟩) [(0, 14)] 13))) (K := ((200 * (n + 1) + 2500) + 2)) (hblk := by decide) (hstm := hs_L000b18) (hterm := rfl) (e := (.readP ⟨54, []⟩)) (cases := [(0, 14)]) (oth := 13) (v1 := (.b false)) (tg := 0) (target := 14) (he := (evalR_readP_of_lookup mem L_L000b18 54 (.b false) p_L000b18_6)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L000_ctail f' (by omega)))
                have hch_L000_cdiv : ∀ f, (((200 * (n + 1) + 2500) + 3) + 1) ≤ f → evalBlocks f NOT_FN L_L000b11 mem 16 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L000b11) (mem := mem) (uw := uw) (l1 := L_L000bdiv) (m1 := mem) (cur := 16) (blk := (Blk.mk 16 false [(.assignP ⟨53, []⟩ (.bin .add (.readP ⟨56, []⟩) (.constN 1)))] (.goto 18))) (K := ((200 * (n + 1) + 2500) + 3)) (hblk := by decide) (hstm := hs_L000bdiv) (hterm := rfl) (t := 18) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L000_cb18 f' (by omega)))
                have hch_L000_cb11 : ∀ f, (((200 * (n + 1) + 2500) + 4) + 1) ≤ f → evalBlocks f NOT_FN L_L000b9 mem 11 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L000b9) (mem := mem) (uw := uw) (l1 := L_L000b11) (m1 := mem) (cur := 11) (blk := (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16))) (K := ((200 * (n + 1) + 2500) + 4)) (hblk := by decide) (hstm := hs_L000b11) (hterm := rfl) (e := (.readP ⟨58, []⟩)) (cases := [(0, 17)]) (oth := 16) (v1 := (.b true)) (tg := 1) (target := 16) (he := (evalR_readP_of_lookup mem L_L000b11 58 (.b true) p_L000b11_3)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L000_cdiv f' (by omega)))
                have hch_L000_cb9 : ∀ f, (((200 * (n + 1) + 2500) + 5) + 1) ≤ f → evalBlocks f NOT_FN L_L000b6 mem 9 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L000b6) (mem := mem) (uw := uw) (l1 := L_L000b9) (m1 := mem) (cur := 9) (blk := (Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11))) (K := ((200 * (n + 1) + 2500) + 5)) (hblk := by decide) (hstm := hs_L000b9) (hterm := rfl) (t := 11) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L000_cb11 f' (by omega)))
                have hch_L000_cb6 : ∀ f, (((200 * (n + 1) + 2500) + 6) + 1) ≤ f → evalBlocks f NOT_FN L_L000b8 mem 6 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L000b8) (mem := mem) (uw := uw) (l1 := L_L000b6) (m1 := mem) (cur := 6) (blk := (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2))) (K := ((200 * (n + 1) + 2500) + 6)) (hblk := by decide) (hstm := hs_L000b6) (hterm := rfl) (e := (.readP ⟨44, []⟩)) (cases := [(0, 9), (1, 10)]) (oth := 2) (v1 := (.u 0#64)) (tg := 0) (target := 9) (he := (evalR_readP_of_lookup mem L_L000b6 44 (.u 0#64) p_L000b6_5)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L000_cb9 f' (by omega)))
                have hch_L000_cb8 : ∀ f, (((200 * (n + 1) + 2500) + 7) + 1) ≤ f → evalBlocks f NOT_FN L_L000b1 mem 8 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L000b1) (mem := mem) (uw := uw) (l1 := L_L000b8) (m1 := mem) (cur := 8) (blk := (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue))) (K := ((200 * (n + 1) + 2500) + 7)) (hblk := by decide) (hstm := hs_L000b8) (hterm := rfl) (e := (.notBool (.readP ⟨32, [(.field 1)]⟩))) (succ := 6) (uwT := .uContinue) (he := p_L000b8_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L000_cb6 f' (by omega)))
                have hch_L000_cb1 : ∀ f, (((200 * (n + 1) + 2500) + 8) + 1) ≤ f → evalBlocks f NOT_FN locs mem 1 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := locs) (mem := mem) (uw := uw) (l1 := L_L000b1) (m1 := mem) (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7))) (K := ((200 * (n + 1) + 2500) + 8)) (hblk := by decide) (hstm := hs_L000b1) (hterm := rfl) (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := (.b false)) (tg := 0) (target := 8) (he := (evalR_readP_of_lookup mem L_L000b1 37 (.b false) p_L000b1_4)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L000_cb8 f' (by omega)))
                refine ⟨memFin, ?_, hmemFin⟩
                exact (hch_L000_cb1) f (by omega)
        | some uxs =>
            by_cases hmod : bitLen % 64 = 0
            · by_cases hLastArg : i + 1 = cdNat bitLen
              · have hneCA : curAddr ≠ endAddr := by omega
                obtain ⟨ow, how⟩ := nthOpt_some_of_lt ones i hiLt
                have hbm_cur : lookupL mem curAddr = some (.u ow) := by rw [hcur]; exact hmem.hRest i ow (by omega) how
                have hov8 : ¬ (cntW.toNat + 1 ≥ 18446744073709551616) := by omega
                obtain ⟨L_L111b1, m_L111b1, hs_L111b1, hp_L111b1⟩ := step_bb1_8 (mem := mem) (locs := locs) (uw := uw) (h1 := h1) (h2 := h2) (h4 := h4) (hne := hneCA)
                obtain ⟨p_L111b1_0, p_L111b1_1, p_L111b1_2, p_L111b1_3, p_L111b1_4, p_L111b1_5⟩ := hp_L111b1
                subst m_L111b1
                obtain ⟨L_L111b8, m_L111b8, hs_L111b8, hp_L111b8⟩ := step_bb8 (mem := mem) (locs := L_L111b1) (uw := uw) (h1 := p_L111b1_0) (h2 := p_L111b1_1) (h4 := p_L111b1_2) (h41 := p_L111b1_3) (hbm := hbm_cur) (hov := hov8)
                obtain ⟨p_L111b8_0, p_L111b8_1, p_L111b8_2, p_L111b8_3, p_L111b8_4, p_L111b8_5, p_L111b8_6, p_L111b8_7⟩ := hp_L111b8
                subst m_L111b8
                obtain ⟨L_L111b6, m_L111b6, hs_L111b6, hp_L111b6⟩ := step_bb6_some (mem := mem) (locs := L_L111b8) (uw := uw) (h1 := p_L111b8_0) (h2 := p_L111b8_1) (h4 := p_L111b8_2) (h32 := p_L111b8_3) (h31 := p_L111b8_4) (h34 := p_L111b8_5) (hmemT := hmem.hTri)
                obtain ⟨p_L111b6_0, p_L111b6_1, p_L111b6_2, p_L111b6_3, p_L111b6_4, p_L111b6_5, p_L111b6_6⟩ := hp_L111b6
                subst m_L111b6
                have hiU : i < uxs.length := by have hge := uLenGe uxs rfl; omega
                have hlt : cntW.toNat < uxs.length := by omega
                have hulenMod : uxs.length % 18446744073709551616 = uxs.length := Nat.mod_eq_of_lt (uLenBound uxs rfl)
                obtain ⟨L_L111b10, m_L111b10, hs_L111b10, hp_L111b10⟩ := step_bb10 (mem := mem) (locs := L_L111b6) (uw := uw) (h1 := p_L111b6_0) (h2 := p_L111b6_1) (h4 := p_L111b6_2) (h8 := p_L111b6_3) (h9 := p_L111b6_4) (hmemT := hmem.hTri) (hlt := hlt) (hulenMod := hulenMod)
                obtain ⟨p_L111b10_0, p_L111b10_1, p_L111b10_2, p_L111b10_3, p_L111b10_4, p_L111b10_5, p_L111b10_6, p_L111b10_7⟩ := hp_L111b10
                subst m_L111b10
                obtain ⟨xw, hnxw⟩ := nthOpt_some_of_lt uxs i hiU
                have hbu : lookupL mem (DU + 8 * i) = some (.u xw) := notMemInv_unk_word T Dones DU bitLen mask0 ones (some uxs) i mem hTD hDOU hmem uxs rfl i xw hnxw
                obtain ⟨L_L111b12, m_L111b12, hs_L111b12, hp_L111b12⟩ := step_bb12 (mem := mem) (locs := L_L111b10) (uw := uw) (h1 := p_L111b10_0) (h2 := p_L111b10_1) (h4 := p_L111b10_2) (h8 := p_L111b10_3) (h9 := p_L111b10_4) (h48 := p_L111b10_5) (hcnt := hcnt) (hbu := hbu)
                obtain ⟨p_L111b12_0, p_L111b12_1, p_L111b12_2, p_L111b12_3, p_L111b12_4, p_L111b12_5, p_L111b12_6⟩ := hp_L111b12
                subst m_L111b12
                obtain ⟨L_L111b11, m_L111b11, hs_L111b11, hp_L111b11⟩ := step_bb11_rem0 (mem := mem) (locs := L_L111b12) (uw := uw) (h1 := p_L111b12_0) (h2 := p_L111b12_1) (h4 := p_L111b12_2) (h9 := p_L111b12_3) (h10 := p_L111b12_5) (hbm := hbm_cur) (h8 := p_L111b12_4) (hmemT := hmem.hTri) (hlenW := hlenW) (hremW := hremW) (hmod := hmod)
                obtain ⟨p_L111b11_0, p_L111b11_1, p_L111b11_2, p_L111b11_3, p_L111b11_4, p_L111b11_5, p_L111b11_6, p_L111b11_7, p_L111b11_8, p_L111b11_9⟩ := hp_L111b11
                subst m_L111b11
                obtain ⟨L_L111bdiv, m_L111bdiv, hs_L111bdiv, hp_L111bdiv⟩ := step_bb17 (mem := mem) (locs := L_L111b11) (uw := uw) (h1 := p_L111b11_4) (h2 := p_L111b11_5) (h56 := p_L111b11_2) (h4 := p_L111b11_6) (h8 := p_L111b11_7) (h9 := p_L111b11_8) (h12 := p_L111b11_0) (h16 := p_L111b11_1)
                obtain ⟨p_L111bdiv_0, p_L111bdiv_1, p_L111bdiv_2, p_L111bdiv_3, p_L111bdiv_4, p_L111bdiv_5, p_L111bdiv_6, p_L111bdiv_7, p_L111bdiv_8⟩ := hp_L111bdiv
                subst m_L111bdiv
                have hdivT : (div64W bitLen).toNat = bitLen / 64 := div64W_toNat_m bitLen hbit
                have hadd1T : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hcdT : ((div64W bitLen)).toNat = cdNat bitLen := by simp [cdNat, hmod, hdivT]
                have heq18 : ((div64W bitLen)).toNat = (cntW + BitVec.ofNat 64 1).toNat := by rw [hcdT, hadd1T]; omega
                obtain ⟨L_L111b18, m_L111b18, hs_L111b18, hp_L111b18⟩ := step_bb18_13 (mem := mem) (locs := L_L111bdiv) (uw := uw) (h1 := p_L111bdiv_0) (h2 := p_L111bdiv_1) (h8 := p_L111bdiv_3) (h53 := p_L111bdiv_7) (h4 := p_L111bdiv_2) (h9 := p_L111bdiv_4) (h12 := p_L111bdiv_5) (h16 := p_L111bdiv_6) (heq := heq18)
                obtain ⟨p_L111b18_0, p_L111b18_1, p_L111b18_2, p_L111b18_3, p_L111b18_4, p_L111b18_5, p_L111b18_6, p_L111b18_7⟩ := hp_L111b18
                subst m_L111b18
                obtain ⟨L_L111btail, m_L111btail, hs_L111btail, hp_L111btail⟩ := step_bb13 (mem := mem) (locs := L_L111b18) (uw := uw) (h1 := p_L111b18_0) (h2 := p_L111b18_1) (h4 := p_L111b18_2) (h9 := p_L111b18_3) (h12 := p_L111b18_4) (h16 := p_L111b18_5)
                obtain ⟨p_L111btail_0, p_L111btail_1, p_L111btail_2, p_L111btail_3, p_L111btail_4, p_L111btail_5, p_L111btail_6⟩ := hp_L111btail
                subst m_L111btail
                obtain ⟨L_L111b15, m_L111b15, hs_L111b15, hp_L111b15⟩ := step_bb15 (mem := mem) (locs := L_L111btail) (uw := uw) (h1 := p_L111btail_0) (h2 := p_L111btail_1) (h4 := p_L111btail_2) (h9 := p_L111btail_3) (h12 := p_L111btail_4) (h16 := p_L111btail_5) (hbm := hbm_cur)
                obtain ⟨p_L111b15_0, p_L111b15_1, p_L111b15_2, p_L111b15_3, p_L111b15_4⟩ := hp_L111b15
                subst m_L111b15
                have hword_eq : (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0) = notWord mask0 bitLen ow xw i := by simp [notWord, maskFor, hLastArg]
                have htail_eq : (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow xw i))) = (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0))) := by rw [← hcur, ← hword_eq]
                have hcur_di : lookupL mem (Dones + 8 * i) = some (.u ow) := by rw [← hcur]; exact hbm_cur
                have hmemStore := notMemInv_store T Dones DU bitLen mask0 ones (some uxs) i mem ow xw hTD hmem hiLt hcur_di (by simp [unkAt, nthOptW, hnxw] : unkAt (some uxs) i = xw)
                have hmemNext : NotMemInv T Dones DU bitLen mask0 ones (some uxs) (i + 1) (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0))) := by
                  rw [htail_eq] at hmemStore
                  exact hmemStore
                have hnextCur : curAddr + 8 = Dones + 8 * (i + 1) := by omega
                have hnextCnt : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hnNext : n = ones.length - (i + 1) := by omega
                have hiLeNext : i + 1 ≤ ones.length := by omega
                obtain ⟨memFin, hevalFin, hmemFin⟩ := ih (i + 1) (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1) L_L111b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0))) (200 * (n + 1) + 2500) hnNext hiLeNext hnextCur hend hnextCnt p_L111b15_0 p_L111b15_1 p_L111b15_2 hmemNext (by omega)
                have hr_ok : ((.ok (.prod []) memFin) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
                have hnext_ih : ∀ f, (200 * (n + 1) + 2500) ≤ f → evalBlocks f NOT_FN L_L111b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0))) 1 uw = (.ok (.prod []) memFin) := by
                  intro f hf'
                  exact evalBlocks_mono_m (200 * (n + 1) + 2500) NOT_FN L_L111b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0))) 1 uw _ hevalFin hr_ok f hf'
                have hch_L111_c15 : ∀ f, ((200 * (n + 1) + 2500) + 1) ≤ f → evalBlocks f NOT_FN L_L111btail mem 15 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L111btail) (mem := mem) (uw := uw) (l1 := L_L111b15) (m1 := (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0)))) (cur := 15) (blk := (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1))) (K := (200 * (n + 1) + 2500)) (hblk := by decide) (hstm := hs_L111b15) (hterm := rfl) (t := 1) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hnext_ih f' (by omega)))
                have hch_L111_ctail : ∀ f, (((200 * (n + 1) + 2500) + 1) + 1) ≤ f → evalBlocks f NOT_FN L_L111b18 mem 13 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L111b18) (mem := mem) (uw := uw) (l1 := L_L111btail) (m1 := mem) (cur := 13) (blk := (Blk.mk 13 false [] (.goto 15))) (K := ((200 * (n + 1) + 2500) + 1)) (hblk := by decide) (hstm := hs_L111btail) (hterm := rfl) (t := 15) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L111_c15 f' (by omega)))
                have hch_L111_cb18 : ∀ f, (((200 * (n + 1) + 2500) + 2) + 1) ≤ f → evalBlocks f NOT_FN L_L111bdiv mem 18 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L111bdiv) (mem := mem) (uw := uw) (l1 := L_L111b18) (m1 := mem) (cur := 18) (blk := (Blk.mk 18 false [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] (.switchInt (.readP ⟨54, []⟩) [(0, 14)] 13))) (K := ((200 * (n + 1) + 2500) + 2)) (hblk := by decide) (hstm := hs_L111b18) (hterm := rfl) (e := (.readP ⟨54, []⟩)) (cases := [(0, 14)]) (oth := 13) (v1 := (.b true)) (tg := 1) (target := 13) (he := (evalR_readP_of_lookup mem L_L111b18 54 (.b true) p_L111b18_6)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L111_ctail f' (by omega)))
                have hch_L111_cdiv : ∀ f, (((200 * (n + 1) + 2500) + 3) + 1) ≤ f → evalBlocks f NOT_FN L_L111b11 mem 17 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L111b11) (mem := mem) (uw := uw) (l1 := L_L111bdiv) (m1 := mem) (cur := 17) (blk := (Blk.mk 17 false [(.assignP ⟨53, []⟩ (.readP ⟨56, []⟩))] (.goto 18))) (K := ((200 * (n + 1) + 2500) + 3)) (hblk := by decide) (hstm := hs_L111bdiv) (hterm := rfl) (t := 18) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L111_cb18 f' (by omega)))
                have hch_L111_cb11 : ∀ f, (((200 * (n + 1) + 2500) + 4) + 1) ≤ f → evalBlocks f NOT_FN L_L111b12 mem 11 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L111b12) (mem := mem) (uw := uw) (l1 := L_L111b11) (m1 := mem) (cur := 11) (blk := (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16))) (K := ((200 * (n + 1) + 2500) + 4)) (hblk := by decide) (hstm := hs_L111b11) (hterm := rfl) (e := (.readP ⟨58, []⟩)) (cases := [(0, 17)]) (oth := 16) (v1 := (.b false)) (tg := 0) (target := 17) (he := (evalR_readP_of_lookup mem L_L111b11 58 (.b false) p_L111b11_3)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L111_cdiv f' (by omega)))
                have hch_L111_cb12 : ∀ f, (((200 * (n + 1) + 2500) + 5) + 1) ≤ f → evalBlocks f NOT_FN L_L111b10 mem 12 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L111b10) (mem := mem) (uw := uw) (l1 := L_L111b12) (m1 := mem) (cur := 12) (blk := (Blk.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] (.goto 11))) (K := ((200 * (n + 1) + 2500) + 5)) (hblk := by decide) (hstm := hs_L111b12) (hterm := rfl) (t := 11) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L111_cb11 f' (by omega)))
                have hch_L111_cb10 : ∀ f, (((200 * (n + 1) + 2500) + 6) + 1) ≤ f → evalBlocks f NOT_FN L_L111b6 mem 10 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L111b6) (mem := mem) (uw := uw) (l1 := L_L111b10) (m1 := mem) (cur := 10) (blk := (Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue))) (K := ((200 * (n + 1) + 2500) + 6)) (hblk := by decide) (hstm := hs_L111b10) (hterm := rfl) (e := (.readP ⟨52, []⟩)) (succ := 12) (uwT := .uContinue) (he := p_L111b10_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L111_cb12 f' (by omega)))
                have hch_L111_cb6 : ∀ f, (((200 * (n + 1) + 2500) + 7) + 1) ≤ f → evalBlocks f NOT_FN L_L111b8 mem 6 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L111b8) (mem := mem) (uw := uw) (l1 := L_L111b6) (m1 := mem) (cur := 6) (blk := (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2))) (K := ((200 * (n + 1) + 2500) + 7)) (hblk := by decide) (hstm := hs_L111b6) (hterm := rfl) (e := (.readP ⟨44, []⟩)) (cases := [(0, 9), (1, 10)]) (oth := 2) (v1 := (.u 1#64)) (tg := 1) (target := 10) (he := (evalR_readP_of_lookup mem L_L111b6 44 (.u 1#64) p_L111b6_5)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L111_cb10 f' (by omega)))
                have hch_L111_cb8 : ∀ f, (((200 * (n + 1) + 2500) + 8) + 1) ≤ f → evalBlocks f NOT_FN L_L111b1 mem 8 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L111b1) (mem := mem) (uw := uw) (l1 := L_L111b8) (m1 := mem) (cur := 8) (blk := (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue))) (K := ((200 * (n + 1) + 2500) + 8)) (hblk := by decide) (hstm := hs_L111b8) (hterm := rfl) (e := (.notBool (.readP ⟨32, [(.field 1)]⟩))) (succ := 6) (uwT := .uContinue) (he := p_L111b8_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L111_cb6 f' (by omega)))
                have hch_L111_cb1 : ∀ f, (((200 * (n + 1) + 2500) + 9) + 1) ≤ f → evalBlocks f NOT_FN locs mem 1 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := locs) (mem := mem) (uw := uw) (l1 := L_L111b1) (m1 := mem) (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7))) (K := ((200 * (n + 1) + 2500) + 9)) (hblk := by decide) (hstm := hs_L111b1) (hterm := rfl) (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := (.b false)) (tg := 0) (target := 8) (he := (evalR_readP_of_lookup mem L_L111b1 37 (.b false) p_L111b1_4)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L111_cb8 f' (by omega)))
                refine ⟨memFin, ?_, hmemFin⟩
                exact (hch_L111_cb1) f (by omega)
              · have hneCA : curAddr ≠ endAddr := by omega
                obtain ⟨ow, how⟩ := nthOpt_some_of_lt ones i hiLt
                have hbm_cur : lookupL mem curAddr = some (.u ow) := by rw [hcur]; exact hmem.hRest i ow (by omega) how
                have hov8 : ¬ (cntW.toNat + 1 ≥ 18446744073709551616) := by omega
                obtain ⟨L_L110b1, m_L110b1, hs_L110b1, hp_L110b1⟩ := step_bb1_8 (mem := mem) (locs := locs) (uw := uw) (h1 := h1) (h2 := h2) (h4 := h4) (hne := hneCA)
                obtain ⟨p_L110b1_0, p_L110b1_1, p_L110b1_2, p_L110b1_3, p_L110b1_4, p_L110b1_5⟩ := hp_L110b1
                subst m_L110b1
                obtain ⟨L_L110b8, m_L110b8, hs_L110b8, hp_L110b8⟩ := step_bb8 (mem := mem) (locs := L_L110b1) (uw := uw) (h1 := p_L110b1_0) (h2 := p_L110b1_1) (h4 := p_L110b1_2) (h41 := p_L110b1_3) (hbm := hbm_cur) (hov := hov8)
                obtain ⟨p_L110b8_0, p_L110b8_1, p_L110b8_2, p_L110b8_3, p_L110b8_4, p_L110b8_5, p_L110b8_6, p_L110b8_7⟩ := hp_L110b8
                subst m_L110b8
                obtain ⟨L_L110b6, m_L110b6, hs_L110b6, hp_L110b6⟩ := step_bb6_some (mem := mem) (locs := L_L110b8) (uw := uw) (h1 := p_L110b8_0) (h2 := p_L110b8_1) (h4 := p_L110b8_2) (h32 := p_L110b8_3) (h31 := p_L110b8_4) (h34 := p_L110b8_5) (hmemT := hmem.hTri)
                obtain ⟨p_L110b6_0, p_L110b6_1, p_L110b6_2, p_L110b6_3, p_L110b6_4, p_L110b6_5, p_L110b6_6⟩ := hp_L110b6
                subst m_L110b6
                have hiU : i < uxs.length := by have hge := uLenGe uxs rfl; omega
                have hlt : cntW.toNat < uxs.length := by omega
                have hulenMod : uxs.length % 18446744073709551616 = uxs.length := Nat.mod_eq_of_lt (uLenBound uxs rfl)
                obtain ⟨L_L110b10, m_L110b10, hs_L110b10, hp_L110b10⟩ := step_bb10 (mem := mem) (locs := L_L110b6) (uw := uw) (h1 := p_L110b6_0) (h2 := p_L110b6_1) (h4 := p_L110b6_2) (h8 := p_L110b6_3) (h9 := p_L110b6_4) (hmemT := hmem.hTri) (hlt := hlt) (hulenMod := hulenMod)
                obtain ⟨p_L110b10_0, p_L110b10_1, p_L110b10_2, p_L110b10_3, p_L110b10_4, p_L110b10_5, p_L110b10_6, p_L110b10_7⟩ := hp_L110b10
                subst m_L110b10
                obtain ⟨xw, hnxw⟩ := nthOpt_some_of_lt uxs i hiU
                have hbu : lookupL mem (DU + 8 * i) = some (.u xw) := notMemInv_unk_word T Dones DU bitLen mask0 ones (some uxs) i mem hTD hDOU hmem uxs rfl i xw hnxw
                obtain ⟨L_L110b12, m_L110b12, hs_L110b12, hp_L110b12⟩ := step_bb12 (mem := mem) (locs := L_L110b10) (uw := uw) (h1 := p_L110b10_0) (h2 := p_L110b10_1) (h4 := p_L110b10_2) (h8 := p_L110b10_3) (h9 := p_L110b10_4) (h48 := p_L110b10_5) (hcnt := hcnt) (hbu := hbu)
                obtain ⟨p_L110b12_0, p_L110b12_1, p_L110b12_2, p_L110b12_3, p_L110b12_4, p_L110b12_5, p_L110b12_6⟩ := hp_L110b12
                subst m_L110b12
                obtain ⟨L_L110b11, m_L110b11, hs_L110b11, hp_L110b11⟩ := step_bb11_rem0 (mem := mem) (locs := L_L110b12) (uw := uw) (h1 := p_L110b12_0) (h2 := p_L110b12_1) (h4 := p_L110b12_2) (h9 := p_L110b12_3) (h10 := p_L110b12_5) (hbm := hbm_cur) (h8 := p_L110b12_4) (hmemT := hmem.hTri) (hlenW := hlenW) (hremW := hremW) (hmod := hmod)
                obtain ⟨p_L110b11_0, p_L110b11_1, p_L110b11_2, p_L110b11_3, p_L110b11_4, p_L110b11_5, p_L110b11_6, p_L110b11_7, p_L110b11_8, p_L110b11_9⟩ := hp_L110b11
                subst m_L110b11
                obtain ⟨L_L110bdiv, m_L110bdiv, hs_L110bdiv, hp_L110bdiv⟩ := step_bb17 (mem := mem) (locs := L_L110b11) (uw := uw) (h1 := p_L110b11_4) (h2 := p_L110b11_5) (h56 := p_L110b11_2) (h4 := p_L110b11_6) (h8 := p_L110b11_7) (h9 := p_L110b11_8) (h12 := p_L110b11_0) (h16 := p_L110b11_1)
                obtain ⟨p_L110bdiv_0, p_L110bdiv_1, p_L110bdiv_2, p_L110bdiv_3, p_L110bdiv_4, p_L110bdiv_5, p_L110bdiv_6, p_L110bdiv_7, p_L110bdiv_8⟩ := hp_L110bdiv
                subst m_L110bdiv
                have hdivT : (div64W bitLen).toNat = bitLen / 64 := div64W_toNat_m bitLen hbit
                have hadd1T : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hcdT : ((div64W bitLen)).toNat = cdNat bitLen := by simp [cdNat, hmod, hdivT]
                have hne18 : ((div64W bitLen)).toNat ≠ (cntW + BitVec.ofNat 64 1).toNat := by rw [hcdT, hadd1T]; omega
                obtain ⟨L_L110b18, m_L110b18, hs_L110b18, hp_L110b18⟩ := step_bb18_14 (mem := mem) (locs := L_L110bdiv) (uw := uw) (h1 := p_L110bdiv_0) (h2 := p_L110bdiv_1) (h8 := p_L110bdiv_3) (h53 := p_L110bdiv_7) (h4 := p_L110bdiv_2) (h9 := p_L110bdiv_4) (h12 := p_L110bdiv_5) (h16 := p_L110bdiv_6) (hne := hne18)
                obtain ⟨p_L110b18_0, p_L110b18_1, p_L110b18_2, p_L110b18_3, p_L110b18_4, p_L110b18_5, p_L110b18_6, p_L110b18_7⟩ := hp_L110b18
                subst m_L110b18
                obtain ⟨L_L110btail, m_L110btail, hs_L110btail, hp_L110btail⟩ := step_bb14 (mem := mem) (locs := L_L110b18) (uw := uw) (h1 := p_L110b18_0) (h2 := p_L110b18_1) (h4 := p_L110b18_2) (h9 := p_L110b18_3) (h12 := p_L110b18_4)
                obtain ⟨p_L110btail_0, p_L110btail_1, p_L110btail_2, p_L110btail_3, p_L110btail_4, p_L110btail_5, p_L110btail_6⟩ := hp_L110btail
                subst m_L110btail
                obtain ⟨L_L110b15, m_L110b15, hs_L110b15, hp_L110b15⟩ := step_bb15 (mem := mem) (locs := L_L110btail) (uw := uw) (h1 := p_L110btail_0) (h2 := p_L110btail_1) (h4 := p_L110btail_2) (h9 := p_L110btail_3) (h12 := p_L110btail_4) (h16 := p_L110btail_5) (hbm := hbm_cur)
                obtain ⟨p_L110b15_0, p_L110b15_1, p_L110b15_2, p_L110b15_3, p_L110b15_4⟩ := hp_L110b15
                subst m_L110b15
                have hword_eq : (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)) = notWord mask0 bitLen ow xw i := by simp [notWord, maskFor, hLastArg]
                have htail_eq : (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow xw i))) = (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)))) := by rw [← hcur, ← hword_eq]
                have hcur_di : lookupL mem (Dones + 8 * i) = some (.u ow) := by rw [← hcur]; exact hbm_cur
                have hmemStore := notMemInv_store T Dones DU bitLen mask0 ones (some uxs) i mem ow xw hTD hmem hiLt hcur_di (by simp [unkAt, nthOptW, hnxw] : unkAt (some uxs) i = xw)
                have hmemNext : NotMemInv T Dones DU bitLen mask0 ones (some uxs) (i + 1) (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)))) := by
                  rw [htail_eq] at hmemStore
                  exact hmemStore
                have hnextCur : curAddr + 8 = Dones + 8 * (i + 1) := by omega
                have hnextCnt : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hnNext : n = ones.length - (i + 1) := by omega
                have hiLeNext : i + 1 ≤ ones.length := by omega
                obtain ⟨memFin, hevalFin, hmemFin⟩ := ih (i + 1) (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1) L_L110b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)))) (200 * (n + 1) + 2500) hnNext hiLeNext hnextCur hend hnextCnt p_L110b15_0 p_L110b15_1 p_L110b15_2 hmemNext (by omega)
                have hr_ok : ((.ok (.prod []) memFin) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
                have hnext_ih : ∀ f, (200 * (n + 1) + 2500) ≤ f → evalBlocks f NOT_FN L_L110b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)))) 1 uw = (.ok (.prod []) memFin) := by
                  intro f hf'
                  exact evalBlocks_mono_m (200 * (n + 1) + 2500) NOT_FN L_L110b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)))) 1 uw _ hevalFin hr_ok f hf'
                have hch_L110_c15 : ∀ f, ((200 * (n + 1) + 2500) + 1) ≤ f → evalBlocks f NOT_FN L_L110btail mem 15 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L110btail) (mem := mem) (uw := uw) (l1 := L_L110b15) (m1 := (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615))))) (cur := 15) (blk := (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1))) (K := (200 * (n + 1) + 2500)) (hblk := by decide) (hstm := hs_L110b15) (hterm := rfl) (t := 1) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hnext_ih f' (by omega)))
                have hch_L110_ctail : ∀ f, (((200 * (n + 1) + 2500) + 1) + 1) ≤ f → evalBlocks f NOT_FN L_L110b18 mem 14 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L110b18) (mem := mem) (uw := uw) (l1 := L_L110btail) (m1 := mem) (cur := 14) (blk := (Blk.mk 14 false [(.assignP ⟨16, []⟩ .constMax)] (.goto 15))) (K := ((200 * (n + 1) + 2500) + 1)) (hblk := by decide) (hstm := hs_L110btail) (hterm := rfl) (t := 15) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L110_c15 f' (by omega)))
                have hch_L110_cb18 : ∀ f, (((200 * (n + 1) + 2500) + 2) + 1) ≤ f → evalBlocks f NOT_FN L_L110bdiv mem 18 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L110bdiv) (mem := mem) (uw := uw) (l1 := L_L110b18) (m1 := mem) (cur := 18) (blk := (Blk.mk 18 false [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] (.switchInt (.readP ⟨54, []⟩) [(0, 14)] 13))) (K := ((200 * (n + 1) + 2500) + 2)) (hblk := by decide) (hstm := hs_L110b18) (hterm := rfl) (e := (.readP ⟨54, []⟩)) (cases := [(0, 14)]) (oth := 13) (v1 := (.b false)) (tg := 0) (target := 14) (he := (evalR_readP_of_lookup mem L_L110b18 54 (.b false) p_L110b18_6)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L110_ctail f' (by omega)))
                have hch_L110_cdiv : ∀ f, (((200 * (n + 1) + 2500) + 3) + 1) ≤ f → evalBlocks f NOT_FN L_L110b11 mem 17 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L110b11) (mem := mem) (uw := uw) (l1 := L_L110bdiv) (m1 := mem) (cur := 17) (blk := (Blk.mk 17 false [(.assignP ⟨53, []⟩ (.readP ⟨56, []⟩))] (.goto 18))) (K := ((200 * (n + 1) + 2500) + 3)) (hblk := by decide) (hstm := hs_L110bdiv) (hterm := rfl) (t := 18) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L110_cb18 f' (by omega)))
                have hch_L110_cb11 : ∀ f, (((200 * (n + 1) + 2500) + 4) + 1) ≤ f → evalBlocks f NOT_FN L_L110b12 mem 11 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L110b12) (mem := mem) (uw := uw) (l1 := L_L110b11) (m1 := mem) (cur := 11) (blk := (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16))) (K := ((200 * (n + 1) + 2500) + 4)) (hblk := by decide) (hstm := hs_L110b11) (hterm := rfl) (e := (.readP ⟨58, []⟩)) (cases := [(0, 17)]) (oth := 16) (v1 := (.b false)) (tg := 0) (target := 17) (he := (evalR_readP_of_lookup mem L_L110b11 58 (.b false) p_L110b11_3)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L110_cdiv f' (by omega)))
                have hch_L110_cb12 : ∀ f, (((200 * (n + 1) + 2500) + 5) + 1) ≤ f → evalBlocks f NOT_FN L_L110b10 mem 12 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L110b10) (mem := mem) (uw := uw) (l1 := L_L110b12) (m1 := mem) (cur := 12) (blk := (Blk.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] (.goto 11))) (K := ((200 * (n + 1) + 2500) + 5)) (hblk := by decide) (hstm := hs_L110b12) (hterm := rfl) (t := 11) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L110_cb11 f' (by omega)))
                have hch_L110_cb10 : ∀ f, (((200 * (n + 1) + 2500) + 6) + 1) ≤ f → evalBlocks f NOT_FN L_L110b6 mem 10 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L110b6) (mem := mem) (uw := uw) (l1 := L_L110b10) (m1 := mem) (cur := 10) (blk := (Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue))) (K := ((200 * (n + 1) + 2500) + 6)) (hblk := by decide) (hstm := hs_L110b10) (hterm := rfl) (e := (.readP ⟨52, []⟩)) (succ := 12) (uwT := .uContinue) (he := p_L110b10_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L110_cb12 f' (by omega)))
                have hch_L110_cb6 : ∀ f, (((200 * (n + 1) + 2500) + 7) + 1) ≤ f → evalBlocks f NOT_FN L_L110b8 mem 6 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L110b8) (mem := mem) (uw := uw) (l1 := L_L110b6) (m1 := mem) (cur := 6) (blk := (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2))) (K := ((200 * (n + 1) + 2500) + 7)) (hblk := by decide) (hstm := hs_L110b6) (hterm := rfl) (e := (.readP ⟨44, []⟩)) (cases := [(0, 9), (1, 10)]) (oth := 2) (v1 := (.u 1#64)) (tg := 1) (target := 10) (he := (evalR_readP_of_lookup mem L_L110b6 44 (.u 1#64) p_L110b6_5)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L110_cb10 f' (by omega)))
                have hch_L110_cb8 : ∀ f, (((200 * (n + 1) + 2500) + 8) + 1) ≤ f → evalBlocks f NOT_FN L_L110b1 mem 8 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L110b1) (mem := mem) (uw := uw) (l1 := L_L110b8) (m1 := mem) (cur := 8) (blk := (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue))) (K := ((200 * (n + 1) + 2500) + 8)) (hblk := by decide) (hstm := hs_L110b8) (hterm := rfl) (e := (.notBool (.readP ⟨32, [(.field 1)]⟩))) (succ := 6) (uwT := .uContinue) (he := p_L110b8_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L110_cb6 f' (by omega)))
                have hch_L110_cb1 : ∀ f, (((200 * (n + 1) + 2500) + 9) + 1) ≤ f → evalBlocks f NOT_FN locs mem 1 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := locs) (mem := mem) (uw := uw) (l1 := L_L110b1) (m1 := mem) (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7))) (K := ((200 * (n + 1) + 2500) + 9)) (hblk := by decide) (hstm := hs_L110b1) (hterm := rfl) (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := (.b false)) (tg := 0) (target := 8) (he := (evalR_readP_of_lookup mem L_L110b1 37 (.b false) p_L110b1_4)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L110_cb8 f' (by omega)))
                refine ⟨memFin, ?_, hmemFin⟩
                exact (hch_L110_cb1) f (by omega)
            · by_cases hLastArg : i + 1 = cdNat bitLen
              · have hneCA : curAddr ≠ endAddr := by omega
                obtain ⟨ow, how⟩ := nthOpt_some_of_lt ones i hiLt
                have hbm_cur : lookupL mem curAddr = some (.u ow) := by rw [hcur]; exact hmem.hRest i ow (by omega) how
                have hov8 : ¬ (cntW.toNat + 1 ≥ 18446744073709551616) := by omega
                obtain ⟨L_L101b1, m_L101b1, hs_L101b1, hp_L101b1⟩ := step_bb1_8 (mem := mem) (locs := locs) (uw := uw) (h1 := h1) (h2 := h2) (h4 := h4) (hne := hneCA)
                obtain ⟨p_L101b1_0, p_L101b1_1, p_L101b1_2, p_L101b1_3, p_L101b1_4, p_L101b1_5⟩ := hp_L101b1
                subst m_L101b1
                obtain ⟨L_L101b8, m_L101b8, hs_L101b8, hp_L101b8⟩ := step_bb8 (mem := mem) (locs := L_L101b1) (uw := uw) (h1 := p_L101b1_0) (h2 := p_L101b1_1) (h4 := p_L101b1_2) (h41 := p_L101b1_3) (hbm := hbm_cur) (hov := hov8)
                obtain ⟨p_L101b8_0, p_L101b8_1, p_L101b8_2, p_L101b8_3, p_L101b8_4, p_L101b8_5, p_L101b8_6, p_L101b8_7⟩ := hp_L101b8
                subst m_L101b8
                obtain ⟨L_L101b6, m_L101b6, hs_L101b6, hp_L101b6⟩ := step_bb6_some (mem := mem) (locs := L_L101b8) (uw := uw) (h1 := p_L101b8_0) (h2 := p_L101b8_1) (h4 := p_L101b8_2) (h32 := p_L101b8_3) (h31 := p_L101b8_4) (h34 := p_L101b8_5) (hmemT := hmem.hTri)
                obtain ⟨p_L101b6_0, p_L101b6_1, p_L101b6_2, p_L101b6_3, p_L101b6_4, p_L101b6_5, p_L101b6_6⟩ := hp_L101b6
                subst m_L101b6
                have hiU : i < uxs.length := by have hge := uLenGe uxs rfl; omega
                have hlt : cntW.toNat < uxs.length := by omega
                have hulenMod : uxs.length % 18446744073709551616 = uxs.length := Nat.mod_eq_of_lt (uLenBound uxs rfl)
                obtain ⟨L_L101b10, m_L101b10, hs_L101b10, hp_L101b10⟩ := step_bb10 (mem := mem) (locs := L_L101b6) (uw := uw) (h1 := p_L101b6_0) (h2 := p_L101b6_1) (h4 := p_L101b6_2) (h8 := p_L101b6_3) (h9 := p_L101b6_4) (hmemT := hmem.hTri) (hlt := hlt) (hulenMod := hulenMod)
                obtain ⟨p_L101b10_0, p_L101b10_1, p_L101b10_2, p_L101b10_3, p_L101b10_4, p_L101b10_5, p_L101b10_6, p_L101b10_7⟩ := hp_L101b10
                subst m_L101b10
                obtain ⟨xw, hnxw⟩ := nthOpt_some_of_lt uxs i hiU
                have hbu : lookupL mem (DU + 8 * i) = some (.u xw) := notMemInv_unk_word T Dones DU bitLen mask0 ones (some uxs) i mem hTD hDOU hmem uxs rfl i xw hnxw
                obtain ⟨L_L101b12, m_L101b12, hs_L101b12, hp_L101b12⟩ := step_bb12 (mem := mem) (locs := L_L101b10) (uw := uw) (h1 := p_L101b10_0) (h2 := p_L101b10_1) (h4 := p_L101b10_2) (h8 := p_L101b10_3) (h9 := p_L101b10_4) (h48 := p_L101b10_5) (hcnt := hcnt) (hbu := hbu)
                obtain ⟨p_L101b12_0, p_L101b12_1, p_L101b12_2, p_L101b12_3, p_L101b12_4, p_L101b12_5, p_L101b12_6⟩ := hp_L101b12
                subst m_L101b12
                obtain ⟨L_L101b11, m_L101b11, hs_L101b11, hp_L101b11⟩ := step_bb11_remNe (mem := mem) (locs := L_L101b12) (uw := uw) (h1 := p_L101b12_0) (h2 := p_L101b12_1) (h4 := p_L101b12_2) (h9 := p_L101b12_3) (h10 := p_L101b12_5) (hbm := hbm_cur) (h8 := p_L101b12_4) (hmemT := hmem.hTri) (hlenW := hlenW) (hremW := hremW) (hmod := (by omega : bitLen % 64 ≠ 0))
                obtain ⟨p_L101b11_0, p_L101b11_1, p_L101b11_2, p_L101b11_3, p_L101b11_4, p_L101b11_5, p_L101b11_6, p_L101b11_7, p_L101b11_8, p_L101b11_9⟩ := hp_L101b11
                subst m_L101b11
                obtain ⟨L_L101bdiv, m_L101bdiv, hs_L101bdiv, hp_L101bdiv⟩ := step_bb16 (mem := mem) (locs := L_L101b11) (uw := uw) (h1 := p_L101b11_4) (h2 := p_L101b11_5) (h56 := p_L101b11_2) (h4 := p_L101b11_6) (h8 := p_L101b11_7) (h9 := p_L101b11_8) (h12 := p_L101b11_0) (h16 := p_L101b11_1)
                obtain ⟨p_L101bdiv_0, p_L101bdiv_1, p_L101bdiv_2, p_L101bdiv_3, p_L101bdiv_4, p_L101bdiv_5, p_L101bdiv_6, p_L101bdiv_7, p_L101bdiv_8⟩ := hp_L101bdiv
                subst m_L101bdiv
                have hdivT : (div64W bitLen).toNat = bitLen / 64 := div64W_toNat_m bitLen hbit
                have hadd1T : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hadd2 : ((div64W bitLen) + BitVec.ofNat 64 1).toNat = (div64W bitLen).toNat + 1 := bit_add1_toNat_of_lt _ (by rw [hdivT]; omega)
                have hcdT : (((div64W bitLen) + BitVec.ofNat 64 1)).toNat = cdNat bitLen := by simp [cdNat, hmod, hdivT, hadd2]
                have heq18 : (((div64W bitLen) + BitVec.ofNat 64 1)).toNat = (cntW + BitVec.ofNat 64 1).toNat := by rw [hcdT, hadd1T]; omega
                obtain ⟨L_L101b18, m_L101b18, hs_L101b18, hp_L101b18⟩ := step_bb18_13 (mem := mem) (locs := L_L101bdiv) (uw := uw) (h1 := p_L101bdiv_0) (h2 := p_L101bdiv_1) (h8 := p_L101bdiv_3) (h53 := p_L101bdiv_7) (h4 := p_L101bdiv_2) (h9 := p_L101bdiv_4) (h12 := p_L101bdiv_5) (h16 := p_L101bdiv_6) (heq := heq18)
                obtain ⟨p_L101b18_0, p_L101b18_1, p_L101b18_2, p_L101b18_3, p_L101b18_4, p_L101b18_5, p_L101b18_6, p_L101b18_7⟩ := hp_L101b18
                subst m_L101b18
                obtain ⟨L_L101btail, m_L101btail, hs_L101btail, hp_L101btail⟩ := step_bb13 (mem := mem) (locs := L_L101b18) (uw := uw) (h1 := p_L101b18_0) (h2 := p_L101b18_1) (h4 := p_L101b18_2) (h9 := p_L101b18_3) (h12 := p_L101b18_4) (h16 := p_L101b18_5)
                obtain ⟨p_L101btail_0, p_L101btail_1, p_L101btail_2, p_L101btail_3, p_L101btail_4, p_L101btail_5, p_L101btail_6⟩ := hp_L101btail
                subst m_L101btail
                obtain ⟨L_L101b15, m_L101b15, hs_L101b15, hp_L101b15⟩ := step_bb15 (mem := mem) (locs := L_L101btail) (uw := uw) (h1 := p_L101btail_0) (h2 := p_L101btail_1) (h4 := p_L101btail_2) (h9 := p_L101btail_3) (h12 := p_L101btail_4) (h16 := p_L101btail_5) (hbm := hbm_cur)
                obtain ⟨p_L101b15_0, p_L101b15_1, p_L101b15_2, p_L101b15_3, p_L101b15_4⟩ := hp_L101b15
                subst m_L101b15
                have hword_eq : (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0) = notWord mask0 bitLen ow xw i := by simp [notWord, maskFor, hLastArg]
                have htail_eq : (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow xw i))) = (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0))) := by rw [← hcur, ← hword_eq]
                have hcur_di : lookupL mem (Dones + 8 * i) = some (.u ow) := by rw [← hcur]; exact hbm_cur
                have hmemStore := notMemInv_store T Dones DU bitLen mask0 ones (some uxs) i mem ow xw hTD hmem hiLt hcur_di (by simp [unkAt, nthOptW, hnxw] : unkAt (some uxs) i = xw)
                have hmemNext : NotMemInv T Dones DU bitLen mask0 ones (some uxs) (i + 1) (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0))) := by
                  rw [htail_eq] at hmemStore
                  exact hmemStore
                have hnextCur : curAddr + 8 = Dones + 8 * (i + 1) := by omega
                have hnextCnt : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hnNext : n = ones.length - (i + 1) := by omega
                have hiLeNext : i + 1 ≤ ones.length := by omega
                obtain ⟨memFin, hevalFin, hmemFin⟩ := ih (i + 1) (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1) L_L101b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0))) (200 * (n + 1) + 2500) hnNext hiLeNext hnextCur hend hnextCnt p_L101b15_0 p_L101b15_1 p_L101b15_2 hmemNext (by omega)
                have hr_ok : ((.ok (.prod []) memFin) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
                have hnext_ih : ∀ f, (200 * (n + 1) + 2500) ≤ f → evalBlocks f NOT_FN L_L101b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0))) 1 uw = (.ok (.prod []) memFin) := by
                  intro f hf'
                  exact evalBlocks_mono_m (200 * (n + 1) + 2500) NOT_FN L_L101b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0))) 1 uw _ hevalFin hr_ok f hf'
                have hch_L101_c15 : ∀ f, ((200 * (n + 1) + 2500) + 1) ≤ f → evalBlocks f NOT_FN L_L101btail mem 15 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L101btail) (mem := mem) (uw := uw) (l1 := L_L101b15) (m1 := (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) mask0)))) (cur := 15) (blk := (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1))) (K := (200 * (n + 1) + 2500)) (hblk := by decide) (hstm := hs_L101b15) (hterm := rfl) (t := 1) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hnext_ih f' (by omega)))
                have hch_L101_ctail : ∀ f, (((200 * (n + 1) + 2500) + 1) + 1) ≤ f → evalBlocks f NOT_FN L_L101b18 mem 13 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L101b18) (mem := mem) (uw := uw) (l1 := L_L101btail) (m1 := mem) (cur := 13) (blk := (Blk.mk 13 false [] (.goto 15))) (K := ((200 * (n + 1) + 2500) + 1)) (hblk := by decide) (hstm := hs_L101btail) (hterm := rfl) (t := 15) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L101_c15 f' (by omega)))
                have hch_L101_cb18 : ∀ f, (((200 * (n + 1) + 2500) + 2) + 1) ≤ f → evalBlocks f NOT_FN L_L101bdiv mem 18 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L101bdiv) (mem := mem) (uw := uw) (l1 := L_L101b18) (m1 := mem) (cur := 18) (blk := (Blk.mk 18 false [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] (.switchInt (.readP ⟨54, []⟩) [(0, 14)] 13))) (K := ((200 * (n + 1) + 2500) + 2)) (hblk := by decide) (hstm := hs_L101b18) (hterm := rfl) (e := (.readP ⟨54, []⟩)) (cases := [(0, 14)]) (oth := 13) (v1 := (.b true)) (tg := 1) (target := 13) (he := (evalR_readP_of_lookup mem L_L101b18 54 (.b true) p_L101b18_6)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L101_ctail f' (by omega)))
                have hch_L101_cdiv : ∀ f, (((200 * (n + 1) + 2500) + 3) + 1) ≤ f → evalBlocks f NOT_FN L_L101b11 mem 16 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L101b11) (mem := mem) (uw := uw) (l1 := L_L101bdiv) (m1 := mem) (cur := 16) (blk := (Blk.mk 16 false [(.assignP ⟨53, []⟩ (.bin .add (.readP ⟨56, []⟩) (.constN 1)))] (.goto 18))) (K := ((200 * (n + 1) + 2500) + 3)) (hblk := by decide) (hstm := hs_L101bdiv) (hterm := rfl) (t := 18) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L101_cb18 f' (by omega)))
                have hch_L101_cb11 : ∀ f, (((200 * (n + 1) + 2500) + 4) + 1) ≤ f → evalBlocks f NOT_FN L_L101b12 mem 11 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L101b12) (mem := mem) (uw := uw) (l1 := L_L101b11) (m1 := mem) (cur := 11) (blk := (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16))) (K := ((200 * (n + 1) + 2500) + 4)) (hblk := by decide) (hstm := hs_L101b11) (hterm := rfl) (e := (.readP ⟨58, []⟩)) (cases := [(0, 17)]) (oth := 16) (v1 := (.b true)) (tg := 1) (target := 16) (he := (evalR_readP_of_lookup mem L_L101b11 58 (.b true) p_L101b11_3)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L101_cdiv f' (by omega)))
                have hch_L101_cb12 : ∀ f, (((200 * (n + 1) + 2500) + 5) + 1) ≤ f → evalBlocks f NOT_FN L_L101b10 mem 12 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L101b10) (mem := mem) (uw := uw) (l1 := L_L101b12) (m1 := mem) (cur := 12) (blk := (Blk.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] (.goto 11))) (K := ((200 * (n + 1) + 2500) + 5)) (hblk := by decide) (hstm := hs_L101b12) (hterm := rfl) (t := 11) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L101_cb11 f' (by omega)))
                have hch_L101_cb10 : ∀ f, (((200 * (n + 1) + 2500) + 6) + 1) ≤ f → evalBlocks f NOT_FN L_L101b6 mem 10 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L101b6) (mem := mem) (uw := uw) (l1 := L_L101b10) (m1 := mem) (cur := 10) (blk := (Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue))) (K := ((200 * (n + 1) + 2500) + 6)) (hblk := by decide) (hstm := hs_L101b10) (hterm := rfl) (e := (.readP ⟨52, []⟩)) (succ := 12) (uwT := .uContinue) (he := p_L101b10_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L101_cb12 f' (by omega)))
                have hch_L101_cb6 : ∀ f, (((200 * (n + 1) + 2500) + 7) + 1) ≤ f → evalBlocks f NOT_FN L_L101b8 mem 6 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L101b8) (mem := mem) (uw := uw) (l1 := L_L101b6) (m1 := mem) (cur := 6) (blk := (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2))) (K := ((200 * (n + 1) + 2500) + 7)) (hblk := by decide) (hstm := hs_L101b6) (hterm := rfl) (e := (.readP ⟨44, []⟩)) (cases := [(0, 9), (1, 10)]) (oth := 2) (v1 := (.u 1#64)) (tg := 1) (target := 10) (he := (evalR_readP_of_lookup mem L_L101b6 44 (.u 1#64) p_L101b6_5)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L101_cb10 f' (by omega)))
                have hch_L101_cb8 : ∀ f, (((200 * (n + 1) + 2500) + 8) + 1) ≤ f → evalBlocks f NOT_FN L_L101b1 mem 8 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L101b1) (mem := mem) (uw := uw) (l1 := L_L101b8) (m1 := mem) (cur := 8) (blk := (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue))) (K := ((200 * (n + 1) + 2500) + 8)) (hblk := by decide) (hstm := hs_L101b8) (hterm := rfl) (e := (.notBool (.readP ⟨32, [(.field 1)]⟩))) (succ := 6) (uwT := .uContinue) (he := p_L101b8_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L101_cb6 f' (by omega)))
                have hch_L101_cb1 : ∀ f, (((200 * (n + 1) + 2500) + 9) + 1) ≤ f → evalBlocks f NOT_FN locs mem 1 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := locs) (mem := mem) (uw := uw) (l1 := L_L101b1) (m1 := mem) (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7))) (K := ((200 * (n + 1) + 2500) + 9)) (hblk := by decide) (hstm := hs_L101b1) (hterm := rfl) (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := (.b false)) (tg := 0) (target := 8) (he := (evalR_readP_of_lookup mem L_L101b1 37 (.b false) p_L101b1_4)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L101_cb8 f' (by omega)))
                refine ⟨memFin, ?_, hmemFin⟩
                exact (hch_L101_cb1) f (by omega)
              · have hneCA : curAddr ≠ endAddr := by omega
                obtain ⟨ow, how⟩ := nthOpt_some_of_lt ones i hiLt
                have hbm_cur : lookupL mem curAddr = some (.u ow) := by rw [hcur]; exact hmem.hRest i ow (by omega) how
                have hov8 : ¬ (cntW.toNat + 1 ≥ 18446744073709551616) := by omega
                obtain ⟨L_L100b1, m_L100b1, hs_L100b1, hp_L100b1⟩ := step_bb1_8 (mem := mem) (locs := locs) (uw := uw) (h1 := h1) (h2 := h2) (h4 := h4) (hne := hneCA)
                obtain ⟨p_L100b1_0, p_L100b1_1, p_L100b1_2, p_L100b1_3, p_L100b1_4, p_L100b1_5⟩ := hp_L100b1
                subst m_L100b1
                obtain ⟨L_L100b8, m_L100b8, hs_L100b8, hp_L100b8⟩ := step_bb8 (mem := mem) (locs := L_L100b1) (uw := uw) (h1 := p_L100b1_0) (h2 := p_L100b1_1) (h4 := p_L100b1_2) (h41 := p_L100b1_3) (hbm := hbm_cur) (hov := hov8)
                obtain ⟨p_L100b8_0, p_L100b8_1, p_L100b8_2, p_L100b8_3, p_L100b8_4, p_L100b8_5, p_L100b8_6, p_L100b8_7⟩ := hp_L100b8
                subst m_L100b8
                obtain ⟨L_L100b6, m_L100b6, hs_L100b6, hp_L100b6⟩ := step_bb6_some (mem := mem) (locs := L_L100b8) (uw := uw) (h1 := p_L100b8_0) (h2 := p_L100b8_1) (h4 := p_L100b8_2) (h32 := p_L100b8_3) (h31 := p_L100b8_4) (h34 := p_L100b8_5) (hmemT := hmem.hTri)
                obtain ⟨p_L100b6_0, p_L100b6_1, p_L100b6_2, p_L100b6_3, p_L100b6_4, p_L100b6_5, p_L100b6_6⟩ := hp_L100b6
                subst m_L100b6
                have hiU : i < uxs.length := by have hge := uLenGe uxs rfl; omega
                have hlt : cntW.toNat < uxs.length := by omega
                have hulenMod : uxs.length % 18446744073709551616 = uxs.length := Nat.mod_eq_of_lt (uLenBound uxs rfl)
                obtain ⟨L_L100b10, m_L100b10, hs_L100b10, hp_L100b10⟩ := step_bb10 (mem := mem) (locs := L_L100b6) (uw := uw) (h1 := p_L100b6_0) (h2 := p_L100b6_1) (h4 := p_L100b6_2) (h8 := p_L100b6_3) (h9 := p_L100b6_4) (hmemT := hmem.hTri) (hlt := hlt) (hulenMod := hulenMod)
                obtain ⟨p_L100b10_0, p_L100b10_1, p_L100b10_2, p_L100b10_3, p_L100b10_4, p_L100b10_5, p_L100b10_6, p_L100b10_7⟩ := hp_L100b10
                subst m_L100b10
                obtain ⟨xw, hnxw⟩ := nthOpt_some_of_lt uxs i hiU
                have hbu : lookupL mem (DU + 8 * i) = some (.u xw) := notMemInv_unk_word T Dones DU bitLen mask0 ones (some uxs) i mem hTD hDOU hmem uxs rfl i xw hnxw
                obtain ⟨L_L100b12, m_L100b12, hs_L100b12, hp_L100b12⟩ := step_bb12 (mem := mem) (locs := L_L100b10) (uw := uw) (h1 := p_L100b10_0) (h2 := p_L100b10_1) (h4 := p_L100b10_2) (h8 := p_L100b10_3) (h9 := p_L100b10_4) (h48 := p_L100b10_5) (hcnt := hcnt) (hbu := hbu)
                obtain ⟨p_L100b12_0, p_L100b12_1, p_L100b12_2, p_L100b12_3, p_L100b12_4, p_L100b12_5, p_L100b12_6⟩ := hp_L100b12
                subst m_L100b12
                obtain ⟨L_L100b11, m_L100b11, hs_L100b11, hp_L100b11⟩ := step_bb11_remNe (mem := mem) (locs := L_L100b12) (uw := uw) (h1 := p_L100b12_0) (h2 := p_L100b12_1) (h4 := p_L100b12_2) (h9 := p_L100b12_3) (h10 := p_L100b12_5) (hbm := hbm_cur) (h8 := p_L100b12_4) (hmemT := hmem.hTri) (hlenW := hlenW) (hremW := hremW) (hmod := (by omega : bitLen % 64 ≠ 0))
                obtain ⟨p_L100b11_0, p_L100b11_1, p_L100b11_2, p_L100b11_3, p_L100b11_4, p_L100b11_5, p_L100b11_6, p_L100b11_7, p_L100b11_8, p_L100b11_9⟩ := hp_L100b11
                subst m_L100b11
                obtain ⟨L_L100bdiv, m_L100bdiv, hs_L100bdiv, hp_L100bdiv⟩ := step_bb16 (mem := mem) (locs := L_L100b11) (uw := uw) (h1 := p_L100b11_4) (h2 := p_L100b11_5) (h56 := p_L100b11_2) (h4 := p_L100b11_6) (h8 := p_L100b11_7) (h9 := p_L100b11_8) (h12 := p_L100b11_0) (h16 := p_L100b11_1)
                obtain ⟨p_L100bdiv_0, p_L100bdiv_1, p_L100bdiv_2, p_L100bdiv_3, p_L100bdiv_4, p_L100bdiv_5, p_L100bdiv_6, p_L100bdiv_7, p_L100bdiv_8⟩ := hp_L100bdiv
                subst m_L100bdiv
                have hdivT : (div64W bitLen).toNat = bitLen / 64 := div64W_toNat_m bitLen hbit
                have hadd1T : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hadd2 : ((div64W bitLen) + BitVec.ofNat 64 1).toNat = (div64W bitLen).toNat + 1 := bit_add1_toNat_of_lt _ (by rw [hdivT]; omega)
                have hcdT : (((div64W bitLen) + BitVec.ofNat 64 1)).toNat = cdNat bitLen := by simp [cdNat, hmod, hdivT, hadd2]
                have hne18 : (((div64W bitLen) + BitVec.ofNat 64 1)).toNat ≠ (cntW + BitVec.ofNat 64 1).toNat := by rw [hcdT, hadd1T]; omega
                obtain ⟨L_L100b18, m_L100b18, hs_L100b18, hp_L100b18⟩ := step_bb18_14 (mem := mem) (locs := L_L100bdiv) (uw := uw) (h1 := p_L100bdiv_0) (h2 := p_L100bdiv_1) (h8 := p_L100bdiv_3) (h53 := p_L100bdiv_7) (h4 := p_L100bdiv_2) (h9 := p_L100bdiv_4) (h12 := p_L100bdiv_5) (h16 := p_L100bdiv_6) (hne := hne18)
                obtain ⟨p_L100b18_0, p_L100b18_1, p_L100b18_2, p_L100b18_3, p_L100b18_4, p_L100b18_5, p_L100b18_6, p_L100b18_7⟩ := hp_L100b18
                subst m_L100b18
                obtain ⟨L_L100btail, m_L100btail, hs_L100btail, hp_L100btail⟩ := step_bb14 (mem := mem) (locs := L_L100b18) (uw := uw) (h1 := p_L100b18_0) (h2 := p_L100b18_1) (h4 := p_L100b18_2) (h9 := p_L100b18_3) (h12 := p_L100b18_4)
                obtain ⟨p_L100btail_0, p_L100btail_1, p_L100btail_2, p_L100btail_3, p_L100btail_4, p_L100btail_5, p_L100btail_6⟩ := hp_L100btail
                subst m_L100btail
                obtain ⟨L_L100b15, m_L100b15, hs_L100b15, hp_L100b15⟩ := step_bb15 (mem := mem) (locs := L_L100btail) (uw := uw) (h1 := p_L100btail_0) (h2 := p_L100btail_1) (h4 := p_L100btail_2) (h9 := p_L100btail_3) (h12 := p_L100btail_4) (h16 := p_L100btail_5) (hbm := hbm_cur)
                obtain ⟨p_L100b15_0, p_L100b15_1, p_L100b15_2, p_L100b15_3, p_L100b15_4⟩ := hp_L100b15
                subst m_L100b15
                have hword_eq : (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)) = notWord mask0 bitLen ow xw i := by simp [notWord, maskFor, hLastArg]
                have htail_eq : (setLocal mem (Dones + 8 * i) (.u (notWord mask0 bitLen ow xw i))) = (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)))) := by rw [← hcur, ← hword_eq]
                have hcur_di : lookupL mem (Dones + 8 * i) = some (.u ow) := by rw [← hcur]; exact hbm_cur
                have hmemStore := notMemInv_store T Dones DU bitLen mask0 ones (some uxs) i mem ow xw hTD hmem hiLt hcur_di (by simp [unkAt, nthOptW, hnxw] : unkAt (some uxs) i = xw)
                have hmemNext : NotMemInv T Dones DU bitLen mask0 ones (some uxs) (i + 1) (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)))) := by
                  rw [htail_eq] at hmemStore
                  exact hmemStore
                have hnextCur : curAddr + 8 = Dones + 8 * (i + 1) := by omega
                have hnextCnt : (cntW + BitVec.ofNat 64 1).toNat = i + 1 := by rw [bit_add1_toNat_of_lt cntW (by omega), hcnt]
                have hnNext : n = ones.length - (i + 1) := by omega
                have hiLeNext : i + 1 ≤ ones.length := by omega
                obtain ⟨memFin, hevalFin, hmemFin⟩ := ih (i + 1) (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1) L_L100b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)))) (200 * (n + 1) + 2500) hnNext hiLeNext hnextCur hend hnextCnt p_L100b15_0 p_L100b15_1 p_L100b15_2 hmemNext (by omega)
                have hr_ok : ((.ok (.prod []) memFin) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
                have hnext_ih : ∀ f, (200 * (n + 1) + 2500) ≤ f → evalBlocks f NOT_FN L_L100b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)))) 1 uw = (.ok (.prod []) memFin) := by
                  intro f hf'
                  exact evalBlocks_mono_m (200 * (n + 1) + 2500) NOT_FN L_L100b15 (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615)))) 1 uw _ hevalFin hr_ok f hf'
                have hch_L100_c15 : ∀ f, ((200 * (n + 1) + 2500) + 1) ≤ f → evalBlocks f NOT_FN L_L100btail mem 15 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L100btail) (mem := mem) (uw := uw) (l1 := L_L100b15) (m1 := (setLocal mem curAddr (.u (BitVec.and (BitVec.not (BitVec.or ow xw)) (BitVec.ofNat 64 18446744073709551615))))) (cur := 15) (blk := (Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1))) (K := (200 * (n + 1) + 2500)) (hblk := by decide) (hstm := hs_L100b15) (hterm := rfl) (t := 1) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hnext_ih f' (by omega)))
                have hch_L100_ctail : ∀ f, (((200 * (n + 1) + 2500) + 1) + 1) ≤ f → evalBlocks f NOT_FN L_L100b18 mem 14 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L100b18) (mem := mem) (uw := uw) (l1 := L_L100btail) (m1 := mem) (cur := 14) (blk := (Blk.mk 14 false [(.assignP ⟨16, []⟩ .constMax)] (.goto 15))) (K := ((200 * (n + 1) + 2500) + 1)) (hblk := by decide) (hstm := hs_L100btail) (hterm := rfl) (t := 15) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L100_c15 f' (by omega)))
                have hch_L100_cb18 : ∀ f, (((200 * (n + 1) + 2500) + 2) + 1) ≤ f → evalBlocks f NOT_FN L_L100bdiv mem 18 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L100bdiv) (mem := mem) (uw := uw) (l1 := L_L100b18) (m1 := mem) (cur := 18) (blk := (Blk.mk 18 false [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] (.switchInt (.readP ⟨54, []⟩) [(0, 14)] 13))) (K := ((200 * (n + 1) + 2500) + 2)) (hblk := by decide) (hstm := hs_L100b18) (hterm := rfl) (e := (.readP ⟨54, []⟩)) (cases := [(0, 14)]) (oth := 13) (v1 := (.b false)) (tg := 0) (target := 14) (he := (evalR_readP_of_lookup mem L_L100b18 54 (.b false) p_L100b18_6)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L100_ctail f' (by omega)))
                have hch_L100_cdiv : ∀ f, (((200 * (n + 1) + 2500) + 3) + 1) ≤ f → evalBlocks f NOT_FN L_L100b11 mem 16 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L100b11) (mem := mem) (uw := uw) (l1 := L_L100bdiv) (m1 := mem) (cur := 16) (blk := (Blk.mk 16 false [(.assignP ⟨53, []⟩ (.bin .add (.readP ⟨56, []⟩) (.constN 1)))] (.goto 18))) (K := ((200 * (n + 1) + 2500) + 3)) (hblk := by decide) (hstm := hs_L100bdiv) (hterm := rfl) (t := 18) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L100_cb18 f' (by omega)))
                have hch_L100_cb11 : ∀ f, (((200 * (n + 1) + 2500) + 4) + 1) ≤ f → evalBlocks f NOT_FN L_L100b12 mem 11 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L100b12) (mem := mem) (uw := uw) (l1 := L_L100b11) (m1 := mem) (cur := 11) (blk := (Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16))) (K := ((200 * (n + 1) + 2500) + 4)) (hblk := by decide) (hstm := hs_L100b11) (hterm := rfl) (e := (.readP ⟨58, []⟩)) (cases := [(0, 17)]) (oth := 16) (v1 := (.b true)) (tg := 1) (target := 16) (he := (evalR_readP_of_lookup mem L_L100b11 58 (.b true) p_L100b11_3)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L100_cdiv f' (by omega)))
                have hch_L100_cb12 : ∀ f, (((200 * (n + 1) + 2500) + 5) + 1) ≤ f → evalBlocks f NOT_FN L_L100b10 mem 12 uw = (.ok (.prod []) memFin) := by
                  exact chain_goto (fn := NOT_FN) (locs := L_L100b10) (mem := mem) (uw := uw) (l1 := L_L100b12) (m1 := mem) (cur := 12) (blk := (Blk.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] (.goto 11))) (K := ((200 * (n + 1) + 2500) + 5)) (hblk := by decide) (hstm := hs_L100b12) (hterm := rfl) (t := 11) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L100_cb11 f' (by omega)))
                have hch_L100_cb10 : ∀ f, (((200 * (n + 1) + 2500) + 6) + 1) ≤ f → evalBlocks f NOT_FN L_L100b6 mem 10 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L100b6) (mem := mem) (uw := uw) (l1 := L_L100b10) (m1 := mem) (cur := 10) (blk := (Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue))) (K := ((200 * (n + 1) + 2500) + 6)) (hblk := by decide) (hstm := hs_L100b10) (hterm := rfl) (e := (.readP ⟨52, []⟩)) (succ := 12) (uwT := .uContinue) (he := p_L100b10_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L100_cb12 f' (by omega)))
                have hch_L100_cb6 : ∀ f, (((200 * (n + 1) + 2500) + 7) + 1) ≤ f → evalBlocks f NOT_FN L_L100b8 mem 6 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := L_L100b8) (mem := mem) (uw := uw) (l1 := L_L100b6) (m1 := mem) (cur := 6) (blk := (Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2))) (K := ((200 * (n + 1) + 2500) + 7)) (hblk := by decide) (hstm := hs_L100b6) (hterm := rfl) (e := (.readP ⟨44, []⟩)) (cases := [(0, 9), (1, 10)]) (oth := 2) (v1 := (.u 1#64)) (tg := 1) (target := 10) (he := (evalR_readP_of_lookup mem L_L100b6 44 (.u 1#64) p_L100b6_5)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L100_cb10 f' (by omega)))
                have hch_L100_cb8 : ∀ f, (((200 * (n + 1) + 2500) + 8) + 1) ≤ f → evalBlocks f NOT_FN L_L100b1 mem 8 uw = (.ok (.prod []) memFin) := by
                  exact chain_assert_true (fn := NOT_FN) (locs := L_L100b1) (mem := mem) (uw := uw) (l1 := L_L100b8) (m1 := mem) (cur := 8) (blk := (Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue))) (K := ((200 * (n + 1) + 2500) + 8)) (hblk := by decide) (hstm := hs_L100b8) (hterm := rfl) (e := (.notBool (.readP ⟨32, [(.field 1)]⟩))) (succ := 6) (uwT := .uContinue) (he := p_L100b8_7) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L100_cb6 f' (by omega)))
                have hch_L100_cb1 : ∀ f, (((200 * (n + 1) + 2500) + 9) + 1) ≤ f → evalBlocks f NOT_FN locs mem 1 uw = (.ok (.prod []) memFin) := by
                  exact chain_switch (fn := NOT_FN) (locs := locs) (mem := mem) (uw := uw) (l1 := L_L100b1) (m1 := mem) (cur := 1) (blk := (Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7))) (K := ((200 * (n + 1) + 2500) + 9)) (hblk := by decide) (hstm := hs_L100b1) (hterm := rfl) (e := (.readP ⟨37, []⟩)) (cases := [(0, 8)]) (oth := 7) (v1 := (.b false)) (tg := 0) (target := 8) (he := (evalR_readP_of_lookup mem L_L100b1 37 (.b false) p_L100b1_4)) (htg := by decide) (htarget := by decide) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_L100_cb8 f' (by omega)))
                refine ⟨memFin, ?_, hmemFin⟩
                exact (hch_L100_cb1) f (by omega)


/-- Headline theorem on `NOT_FN` (`MirStore.evalFn` with writable `mem`): executing the real inlined
`TriVec::not` MIR on initial memory `initMemNot` returns unit `.prod []` and produces a final memory `memFin`
where every `ones` word `j` holds `(!(ow | x)) & mask` and every address outside the `ones` word slice
(including the `TriVec` struct at `T` and all `unknowns` words) keeps its exact initial `lookupL` value. -/
theorem not_fn_mem_post (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W))
    (hTD : T < Dones) (hDOU : Dones + 8 * ones.length ≤ DU)
    (hbit : bitLen < 18446744073709551616) (honesBound : ones.length < 18446744073709551616)
    (uLenBound : ∀ uxs, uopt = some uxs → uxs.length < 18446744073709551616)
    (uLenGe : ∀ uxs, uopt = some uxs → ones.length ≤ uxs.length)
    (fuel : Nat) (hf : 200 * (ones.length + 1) + 5000 ≤ fuel) :
    ∃ memFin,
      evalFn fuel NOT_FN (initMemNot T Dones DU bitLen ones uopt) [.ptr ⟨T, []⟩] = .ok (.prod []) memFin ∧
      (∀ j w, j < ones.length → nthOpt ones j = some w →
        lookupL memFin (Dones + 8 * j) = some (.u (notWord (maskInitW bitLen) bitLen w (unkAt uopt j) j))) ∧
      (∀ a, (∀ k, k < ones.length → a ≠ Dones + 8 * k) →
        lookupL memFin a = lookupL (initMemNot T Dones DU bitLen ones uopt) a) := by
  have hlenW : (BitVec.ofNat 64 bitLen).toNat = bitLen := toNat_ofNat_lt_m bitLen hbit
  have hremW : (BitVec.ofNat 64 (bitLen % 64)).toNat = bitLen % 64 := rem64_toNat bitLen
  have hef (f : Nat) : evalFn f NOT_FN (initMemNot T Dones DU bitLen ones uopt) [.ptr ⟨T, []⟩] =
      evalBlocks f NOT_FN [(1, .ptr ⟨T, []⟩)] (initMemNot T Dones DU bitLen ones uopt) 0 initUw := by
    rfl
  have h1_0 : lookupL [(1, .ptr ⟨T, []⟩)] 1 = some (.ptr ⟨T, []⟩) := by simp [lookupL]
  have hmemT0 : lookupL (initMemNot T Dones DU bitLen ones uopt) T = some (triValS bitLen Dones DU ones.length uopt) :=
    memInit_not_tri T Dones DU bitLen ones uopt
  by_cases hmod : bitLen % 64 = 0
  · obtain ⟨L_E1b0, m_E1b0, hs_E1b0, hp_E1b0⟩ := step_bb0 (mem := (initMemNot T Dones DU bitLen ones uopt)) (locs := [(1, .ptr ⟨T, []⟩)]) (uw := initUw) (h1 := h1_0) (hmemT := hmemT0)
    obtain ⟨p_E1b0_0, p_E1b0_1, p_E1b0_2⟩ := hp_E1b0
    subst m_E1b0
    obtain ⟨L_E1bM, m_E1bM, hs_E1bM, hp_E1bM⟩ := step_bb4 (mem := (initMemNot T Dones DU bitLen ones uopt)) (locs := L_E1b0) (uw := initUw) (h1 := p_E1b0_0) (hmod := hmod)
    obtain ⟨p_E1bM_0, p_E1bM_1, p_E1bM_2⟩ := hp_E1bM
    subst m_E1bM
    have hlenO_E1 : (BitVec.ofNat 64 ones.length).toNat = ones.length := toNat_ofNat_lt_m ones.length honesBound
    obtain ⟨L_E1b5, m_E1b5, hs_E1b5, hp_E1b5⟩ := step_bb5 (mem := (initMemNot T Dones DU bitLen ones uopt)) (locs := L_E1bM) (uw := initUw) (h1 := p_E1bM_1) (h2 := p_E1bM_0) (hmemT := hmemT0) (hlenW := hlenO_E1)
    obtain ⟨p_E1b5_0, p_E1b5_1, p_E1b5_2, p_E1b5_3⟩ := hp_E1b5
    subst m_E1b5
    have hmemInitInv : NotMemInv T Dones DU bitLen (maskInitW bitLen) ones uopt 0 (initMemNot T Dones DU bitLen ones uopt) := notMemInv_init T Dones DU bitLen (maskInitW bitLen) ones uopt hTD
    have hcnt0 : (0#64 : W).toNat = 0 := rfl
    have hnext_nl : ∀ f, (200 * (ones.length + 1) + 2500) ≤ f → ∃ memFin, evalBlocks f NOT_FN L_E1b5 (initMemNot T Dones DU bitLen ones uopt) 1 initUw = .ok (.prod []) memFin ∧ NotMemInv T Dones DU bitLen (maskInitW bitLen) ones uopt ones.length memFin := by
      intro f' hf'
      exact (fun f' hf' => (not_loop T Dones DU bitLen (maskInitW bitLen) ones uopt hTD hDOU hbit honesBound hlenW hremW uLenBound uLenGe initUw ones.length 0 Dones (Dones + 8 * ones.length) (0#64) L_E1b5 (initMemNot T Dones DU bitLen ones uopt) f' (by omega) (by omega) (by omega) (by omega) hcnt0 p_E1b5_1 p_E1b5_2 p_E1b5_0 hmemInitInv hf')) f' hf'
    obtain ⟨memFin, hevalFin, hmemFin⟩ := (fun f' hf' => (not_loop T Dones DU bitLen (maskInitW bitLen) ones uopt hTD hDOU hbit honesBound hlenW hremW uLenBound uLenGe initUw ones.length 0 Dones (Dones + 8 * ones.length) (0#64) L_E1b5 (initMemNot T Dones DU bitLen ones uopt) f' (by omega) (by omega) (by omega) (by omega) hcnt0 p_E1b5_1 p_E1b5_2 p_E1b5_0 hmemInitInv hf')) (200 * (ones.length + 1) + 2500) (by omega)
    have hr_ok : ((.ok (.prod []) memFin) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
    have hnext_nl_eq : ∀ f, (200 * (ones.length + 1) + 2500) ≤ f → evalBlocks f NOT_FN L_E1b5 (initMemNot T Dones DU bitLen ones uopt) 1 initUw = (.ok (.prod []) memFin) := by
      intro f' hf'
      exact evalBlocks_mono_m (200 * (ones.length + 1) + 2500) NOT_FN L_E1b5 (initMemNot T Dones DU bitLen ones uopt) 1 initUw _ hevalFin hr_ok f' hf'
    have hch_E1_b5 : ∀ f, ((200 * (ones.length + 1) + 2500) + 1) ≤ f → evalBlocks f NOT_FN L_E1bM (initMemNot T Dones DU bitLen ones uopt) 5 initUw = (.ok (.prod []) memFin) := by
      exact chain_goto (fn := NOT_FN) (locs := L_E1bM) (mem := (initMemNot T Dones DU bitLen ones uopt)) (uw := initUw) (l1 := L_E1b5) (m1 := (initMemNot T Dones DU bitLen ones uopt)) (cur := 5) (blk := (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1))) (K := (200 * (ones.length + 1) + 2500)) (hblk := by decide) (hstm := hs_E1b5) (hterm := rfl) (t := 1) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hnext_nl_eq f' (by omega)))
    have hch_E1_bM : ∀ f, (((200 * (ones.length + 1) + 2500) + 1) + 1) ≤ f → evalBlocks f NOT_FN L_E1b0 (initMemNot T Dones DU bitLen ones uopt) 4 initUw = (.ok (.prod []) memFin) := by
      exact chain_goto (fn := NOT_FN) (locs := L_E1b0) (mem := (initMemNot T Dones DU bitLen ones uopt)) (uw := initUw) (l1 := L_E1bM) (m1 := (initMemNot T Dones DU bitLen ones uopt)) (cur := 4) (blk := (Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5))) (K := ((200 * (ones.length + 1) + 2500) + 1)) (hblk := by decide) (hstm := hs_E1bM) (hterm := rfl) (t := 5) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_E1_b5 f' (by omega)))
    have hch_E1_b0 : ∀ f, (((200 * (ones.length + 1) + 2500) + 2) + 1) ≤ f → evalBlocks f NOT_FN [(1, .ptr ⟨T, []⟩)] (initMemNot T Dones DU bitLen ones uopt) 0 initUw = (.ok (.prod []) memFin) := by
      exact chain_switch (fn := NOT_FN) (locs := [(1, .ptr ⟨T, []⟩)]) (mem := (initMemNot T Dones DU bitLen ones uopt)) (uw := initUw) (l1 := L_E1b0) (m1 := (initMemNot T Dones DU bitLen ones uopt)) (cur := 0) (blk := (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))) (K := ((200 * (ones.length + 1) + 2500) + 2)) (hblk := by decide) (hstm := hs_E1b0) (hterm := rfl) (e := (.readP ⟨17, []⟩)) (cases := [(0, 4)]) (oth := 3) (v1 := (.u (BitVec.ofNat 64 (bitLen % 64)))) (tg := 0) (target := 4) (he := (evalR_readP_of_lookup (initMemNot T Dones DU bitLen ones uopt) L_E1b0 17 (.u (BitVec.ofNat 64 (bitLen % 64))) p_E1b0_1)) (htg := (by simp [switchTagOf, hmod] : switchTagOf (.u (BitVec.ofNat 64 (bitLen % 64))) = some 0)) (htarget := (by decide : switchTarget 0 [(0, 4)] 3 = 4)) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_E1_bM f' (by omega)))
    have hevEval : evalBlocks fuel NOT_FN [(1, .ptr ⟨T, []⟩)] (initMemNot T Dones DU bitLen ones uopt) 0 initUw = .ok (.prod []) memFin := (hch_E1_b0) fuel (by omega)
    refine ⟨memFin, ?_, hmemFin.hDone, hmemFin.hFrame⟩
    · rw [hef]
      exact hevEval
  · obtain ⟨L_E2b0, m_E2b0, hs_E2b0, hp_E2b0⟩ := step_bb0 (mem := (initMemNot T Dones DU bitLen ones uopt)) (locs := [(1, .ptr ⟨T, []⟩)]) (uw := initUw) (h1 := h1_0) (hmemT := hmemT0)
    obtain ⟨p_E2b0_0, p_E2b0_1, p_E2b0_2⟩ := hp_E2b0
    subst m_E2b0
    obtain ⟨L_E2bM, m_E2bM, hs_E2bM, hp_E2bM⟩ := step_bb3 (mem := (initMemNot T Dones DU bitLen ones uopt)) (locs := L_E2b0) (uw := initUw) (h1 := p_E2b0_0) (h17 := p_E2b0_1) (hne := (by omega : bitLen % 64 ≠ 0))
    obtain ⟨p_E2bM_0, p_E2bM_1, p_E2bM_2⟩ := hp_E2bM
    subst m_E2bM
    have hlenO_E2 : (BitVec.ofNat 64 ones.length).toNat = ones.length := toNat_ofNat_lt_m ones.length honesBound
    obtain ⟨L_E2b5, m_E2b5, hs_E2b5, hp_E2b5⟩ := step_bb5 (mem := (initMemNot T Dones DU bitLen ones uopt)) (locs := L_E2bM) (uw := initUw) (h1 := p_E2bM_1) (h2 := p_E2bM_0) (hmemT := hmemT0) (hlenW := hlenO_E2)
    obtain ⟨p_E2b5_0, p_E2b5_1, p_E2b5_2, p_E2b5_3⟩ := hp_E2b5
    subst m_E2b5
    have hmemInitInv : NotMemInv T Dones DU bitLen (maskInitW bitLen) ones uopt 0 (initMemNot T Dones DU bitLen ones uopt) := notMemInv_init T Dones DU bitLen (maskInitW bitLen) ones uopt hTD
    have hcnt0 : (0#64 : W).toNat = 0 := rfl
    have hnext_nl : ∀ f, (200 * (ones.length + 1) + 2500) ≤ f → ∃ memFin, evalBlocks f NOT_FN L_E2b5 (initMemNot T Dones DU bitLen ones uopt) 1 initUw = .ok (.prod []) memFin ∧ NotMemInv T Dones DU bitLen (maskInitW bitLen) ones uopt ones.length memFin := by
      intro f' hf'
      exact (fun f' hf' => (not_loop T Dones DU bitLen (maskInitW bitLen) ones uopt hTD hDOU hbit honesBound hlenW hremW uLenBound uLenGe initUw ones.length 0 Dones (Dones + 8 * ones.length) (0#64) L_E2b5 (initMemNot T Dones DU bitLen ones uopt) f' (by omega) (by omega) (by omega) (by omega) hcnt0 p_E2b5_1 p_E2b5_2 p_E2b5_0 hmemInitInv hf')) f' hf'
    obtain ⟨memFin, hevalFin, hmemFin⟩ := (fun f' hf' => (not_loop T Dones DU bitLen (maskInitW bitLen) ones uopt hTD hDOU hbit honesBound hlenW hremW uLenBound uLenGe initUw ones.length 0 Dones (Dones + 8 * ones.length) (0#64) L_E2b5 (initMemNot T Dones DU bitLen ones uopt) f' (by omega) (by omega) (by omega) (by omega) hcnt0 p_E2b5_1 p_E2b5_2 p_E2b5_0 hmemInitInv hf')) (200 * (ones.length + 1) + 2500) (by omega)
    have hr_ok : ((.ok (.prod []) memFin) : Outcome) ≠ .outOfBudget := by intro hcon; cases hcon
    have hnext_nl_eq : ∀ f, (200 * (ones.length + 1) + 2500) ≤ f → evalBlocks f NOT_FN L_E2b5 (initMemNot T Dones DU bitLen ones uopt) 1 initUw = (.ok (.prod []) memFin) := by
      intro f' hf'
      exact evalBlocks_mono_m (200 * (ones.length + 1) + 2500) NOT_FN L_E2b5 (initMemNot T Dones DU bitLen ones uopt) 1 initUw _ hevalFin hr_ok f' hf'
    have hch_E2_b5 : ∀ f, ((200 * (ones.length + 1) + 2500) + 1) ≤ f → evalBlocks f NOT_FN L_E2bM (initMemNot T Dones DU bitLen ones uopt) 5 initUw = (.ok (.prod []) memFin) := by
      exact chain_goto (fn := NOT_FN) (locs := L_E2bM) (mem := (initMemNot T Dones DU bitLen ones uopt)) (uw := initUw) (l1 := L_E2b5) (m1 := (initMemNot T Dones DU bitLen ones uopt)) (cur := 5) (blk := (Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1))) (K := (200 * (ones.length + 1) + 2500)) (hblk := by decide) (hstm := hs_E2b5) (hterm := rfl) (t := 1) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hnext_nl_eq f' (by omega)))
    have hch_E2_bM : ∀ f, (((200 * (ones.length + 1) + 2500) + 1) + 1) ≤ f → evalBlocks f NOT_FN L_E2b0 (initMemNot T Dones DU bitLen ones uopt) 3 initUw = (.ok (.prod []) memFin) := by
      exact chain_goto (fn := NOT_FN) (locs := L_E2b0) (mem := (initMemNot T Dones DU bitLen ones uopt)) (uw := initUw) (l1 := L_E2bM) (m1 := (initMemNot T Dones DU bitLen ones uopt)) (cur := 3) (blk := (Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5))) (K := ((200 * (ones.length + 1) + 2500) + 1)) (hblk := by decide) (hstm := hs_E2bM) (hterm := rfl) (t := 5) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_E2_b5 f' (by omega)))
    have hch_E2_b0 : ∀ f, (((200 * (ones.length + 1) + 2500) + 2) + 1) ≤ f → evalBlocks f NOT_FN [(1, .ptr ⟨T, []⟩)] (initMemNot T Dones DU bitLen ones uopt) 0 initUw = (.ok (.prod []) memFin) := by
      exact chain_switch (fn := NOT_FN) (locs := [(1, .ptr ⟨T, []⟩)]) (mem := (initMemNot T Dones DU bitLen ones uopt)) (uw := initUw) (l1 := L_E2b0) (m1 := (initMemNot T Dones DU bitLen ones uopt)) (cur := 0) (blk := (Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3))) (K := ((200 * (ones.length + 1) + 2500) + 2)) (hblk := by decide) (hstm := hs_E2b0) (hterm := rfl) (e := (.readP ⟨17, []⟩)) (cases := [(0, 4)]) (oth := 3) (v1 := (.u (BitVec.ofNat 64 (bitLen % 64)))) (tg := ((BitVec.ofNat 64 (bitLen % 64)).toNat)) (target := 3) (he := (evalR_readP_of_lookup (initMemNot T Dones DU bitLen ones uopt) L_E2b0 17 (.u (BitVec.ofNat 64 (bitLen % 64))) p_E2b0_1)) (htg := (by rfl : switchTagOf (.u (BitVec.ofNat 64 (bitLen % 64))) = some ((BitVec.ofNat 64 (bitLen % 64)).toNat))) (htarget := (by simp [switchTarget, rem64_toNat, hmod] <;> omega : switchTarget ((BitVec.ofNat 64 (bitLen % 64)).toNat) [(0, 4)] 3 = 3)) (r := (.ok (.prod []) memFin)) (hr := hr_ok) (hnext := (fun f' hf' => hch_E2_bM f' (by omega)))
    have hevEval : evalBlocks fuel NOT_FN [(1, .ptr ⟨T, []⟩)] (initMemNot T Dones DU bitLen ones uopt) 0 initUw = .ok (.prod []) memFin := (hch_E2_b0) fuel (by omega)
    refine ⟨memFin, ?_, hmemFin.hDone, hmemFin.hFrame⟩
    · rw [hef]
      exact hevEval

end MirStore
