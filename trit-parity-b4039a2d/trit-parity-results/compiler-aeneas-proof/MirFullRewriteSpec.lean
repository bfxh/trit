import MirFullEquiv

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirFull

theorem nthOpt_append_len {α : Type _} (p : List α) (w : α) (ws : List α) :
    nthOpt (p ++ w :: ws) p.length = some w := by
  induction p with
  | nil => rfl
  | cons a xs ih => simpa [nthOpt] using ih

def uLenW (uo : Option (List W)) : Nat :=
  match uo with | none => 0 | some xs => xs.length

def uSumW (uo : Option (List W)) : W :=
  match uo with | none => 0#64 | some xs => foldPopSum 0#64 xs

def initUw : UwState := { code := 0, cblocks := [], drops := [] }

theorem fr_loop (T D : Nat) (hTD : T < D) (xs : List W) (hbound : xs.length ≤ 1152921504606846975)
    (uw : UwState) :
    ∀ (s p : List W) (locs : List (Nat × MVal)) (acc iW : W) (nFuel : Nat),
      xs = p ++ s →
      lookupL locs 3 = some (.ptr ⟨T, [.field 2, .variant, .field 0]⟩) →
      lookupL locs 0 = some (.u acc) →
      lookupL locs 4 = some (.u iW) →
      iW.toNat = p.length →
      500 * (s.length + 1) + 1000 ≤ nFuel →
      evalBlocks [FR] nFuel FR (initMem T D (some xs)) locs 1 uw =
        .ok (.u (foldPopSum acc s)) := by
  have hlenW : (BitVec.ofNat 64 xs.length).toNat = xs.length := by
    rw [BitVec.toNat_ofNat]
    apply Nat.mod_eq_of_lt
    have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
    omega
  have hmT : lookupL (initMem T D (some xs)) T = some (triMVal D (some xs)) :=
    lookupL_initMem_tri T D (some xs)
  intro s p locs acc iW nFuel
  induction s generalizing p locs acc iW nFuel with
  | nil =>
      intro hrem h3 h0 h4 hiW hF
      simp only [List.length_nil] at hF
      have hremP : xs = p := by simpa using hrem
      have hi_eq : iW.toNat = xs.length := by rw [hiW, hremP]
      set locsB1 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal locs 6 (.u iW)) 7 (.u (BitVec.ofNat 64 xs.length))) 15 (.b true)) 5 (.b false)) with hLB1_def
      have hblk1 : findMBlock 1 FR.blocks = some (MBlock.mk 1 false [(.assign 6 (.readP ⟨4, []⟩)), (.assign 7 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 15 (.bin .le (.readP ⟨7, []⟩) (.constN 1152921504606846975))), (.assume (.readP ⟨15, []⟩)), (.assign 5 (.bin .lt (.readP ⟨6, []⟩) (.readP ⟨7, []⟩)))] (.switchInt (.readP ⟨5, []⟩) [(0, 3)] 2)) := by rfl
      have hstm1 : evalStmts (initMem T D (some xs)) [(.assign 6 (.readP ⟨4, []⟩)), (.assign 7 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 15 (.bin .le (.readP ⟨7, []⟩) (.constN 1152921504606846975))), (.assume (.readP ⟨15, []⟩)), (.assign 5 (.bin .lt (.readP ⟨6, []⟩) (.readP ⟨7, []⟩)))] locs uw = .sOk locsB1 uw := by
        rw [hLB1_def]
        simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal,
          h3, hmT, hlenW, hbound, hi_eq, hiW, h0, h4]
      have hl5 : lookupL locsB1 5 = some (.b false) := by
        rw [hLB1_def]; simp [lookupL, setLocal]
      have hl0 : lookupL locsB1 0 = some (.u acc) := by
        rw [hLB1_def]; simp [lookupL, setLocal, h0]
      have hblk3 : findMBlock 3 FR.blocks = some (MBlock.mk 3 false [] (.goto 4)) := by rfl
      have hblk4 : findMBlock 4 FR.blocks = some (MBlock.mk 4 false [] .ret) := by rfl
      have hret4 : evalBlocks [FR] 1 FR (initMem T D (some xs)) locsB1 4 uw = .ok (.u acc) := by
        have hh := blk_ret (prog := [FR]) (fn := FR) (mem := initMem T D (some xs)) (uw := uw)
          (locs := locsB1) (l1 := locsB1) (cur := 4) (blk := (MBlock.mk 4 false [] .ret)) (v := (.u acc : MVal))
          (hblk := hblk4) (hstm := by simp [evalStmts]) (hterm := rfl) (hv := hl0)
        exact hh 1 (by omega)
      have hg3 : evalBlocks [FR] 8 FR (initMem T D (some xs)) locsB1 3 uw = .ok (.u acc) := by
        have hh := blk_goto (prog := [FR]) (fn := FR) (mem := initMem T D (some xs)) (uw := uw)
          (locs := locsB1) (l1 := locsB1) (cur := 3) (blk := (MBlock.mk 3 false [] (.goto 4))) (t := 4) (out := (.u acc : MVal))
          (fuelNext := 1) (hblk := hblk3) (hstm := by simp [evalStmts]) (hterm := rfl) (hnext := hret4)
        exact hh 8 (by omega)
      have hsw := blk_switch (prog := [FR]) (fn := FR) (mem := initMem T D (some xs)) (uw := uw)
        (locs := locs) (l1 := locsB1) (cur := 1) (blk := (MBlock.mk 1 false [(.assign 6 (.readP ⟨4, []⟩)), (.assign 7 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 15 (.bin .le (.readP ⟨7, []⟩) (.constN 1152921504606846975))), (.assume (.readP ⟨15, []⟩)), (.assign 5 (.bin .lt (.readP ⟨6, []⟩) (.readP ⟨7, []⟩)))] (.switchInt (.readP ⟨5, []⟩) [(0, 3)] 2)))
        (e := RVal.readP ⟨5, []⟩) (cases := [(0, 3)]) (oth := 2) (v1 := MVal.b false) (tg := 0) (target := 3)
        (out := (.u acc : MVal)) (fuelNext := 8) (hblk := hblk1) (hstm := hstm1) (hterm := rfl)
        (he := by simp [evalR, readPlace, goPlace, lookupL, hl5])
        (htg := by rfl) (htarget := by decide) (hnext := hg3)
      exact hsw nFuel (by omega)
  | cons w ws ih =>
      intro hrem h3 h0 h4 hiW hF
      simp only [List.length_cons] at hF
      have hremL : xs.length = p.length + (ws.length + 1) := by
        rw [hrem, List.length_append]; simp
      have hltNat : iW.toNat < xs.length := by rw [hiW]; omega
      have hiNextLt : iW.toNat + 1 < 18446744073709551616 := by omega
      have hiNextNat : (iW + BitVec.ofNat 64 1).toNat = (p ++ [w]).length := by
        rw [add1_toNat iW hiNextLt, hiW, List.length_append]; simp
      have hremNext : xs = (p ++ [w]) ++ ws := by
        rw [hrem]; simp [List.append_assoc]
      set locsB1 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal locs 6 (.u iW)) 7 (.u (BitVec.ofNat 64 xs.length))) 15 (.b true)) 5 (.b true)) with hLB1_def
      have hblk1 : findMBlock 1 FR.blocks = some (MBlock.mk 1 false [(.assign 6 (.readP ⟨4, []⟩)), (.assign 7 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 15 (.bin .le (.readP ⟨7, []⟩) (.constN 1152921504606846975))), (.assume (.readP ⟨15, []⟩)), (.assign 5 (.bin .lt (.readP ⟨6, []⟩) (.readP ⟨7, []⟩)))] (.switchInt (.readP ⟨5, []⟩) [(0, 3)] 2)) := by rfl
      have hstm1 : evalStmts (initMem T D (some xs)) [(.assign 6 (.readP ⟨4, []⟩)), (.assign 7 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 15 (.bin .le (.readP ⟨7, []⟩) (.constN 1152921504606846975))), (.assume (.readP ⟨15, []⟩)), (.assign 5 (.bin .lt (.readP ⟨6, []⟩) (.readP ⟨7, []⟩)))] locs uw = .sOk locsB1 uw := by
        rw [hLB1_def]
        simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal,
          h3, hmT, hlenW, hbound, hltNat, h0, h4]
      have hl5 : lookupL locsB1 5 = some (.b true) := by
        rw [hLB1_def]; simp [lookupL, setLocal]
      set locsB2 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal locsB1 12 (.u iW)) 19 (.ptr ⟨D, []⟩)) 17 (.ptr ⟨D, []⟩)) 18 (.u (BitVec.ofNat 64 xs.length))) 16 (.fat D (BitVec.ofNat 64 xs.length))) 20 (.b true)) with hLB2_def
      have hblk2 : findMBlock 2 FR.blocks = some (MBlock.mk 2 false [(.assign 12 (.readP ⟨4, []⟩)), (.assign 19 (.readP ⟨3, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 17 (.cast .transmute (.readP ⟨19, []⟩))), (.assign 18 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 16 (.rawSlice (.readP ⟨17, []⟩) (.readP ⟨18, []⟩))), (.assign 20 (.bin .lt (.readP ⟨12, []⟩) (.readP ⟨18, []⟩)))] (.assertTerm (.readP ⟨20, []⟩) 8 .uContinue)) := by rfl
      have hstm2 : evalStmts (initMem T D (some xs)) [(.assign 12 (.readP ⟨4, []⟩)), (.assign 19 (.readP ⟨3, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 17 (.cast .transmute (.readP ⟨19, []⟩))), (.assign 18 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 16 (.rawSlice (.readP ⟨17, []⟩) (.readP ⟨18, []⟩))), (.assign 20 (.bin .lt (.readP ⟨12, []⟩) (.readP ⟨18, []⟩)))] locsB1 uw = .sOk locsB2 uw := by
        rw [hLB2_def, hLB1_def]
        simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal,
          h3, h4, hmT, hlenW, hltNat]
      have he20 : evalR (initMem T D (some xs)) locsB2 (.readP ⟨20, []⟩) = some (.b true) := by
        rw [hLB2_def]
        simp [evalR, readPlace, goPlace, lookupL, setLocal]
      have hnth : nthOpt xs iW.toNat = some w := by
        rw [hiW, hrem]
        exact nthOpt_append_len p w ws
      have hmW : lookupL (initMem T D (some xs)) (D + 8 * iW.toNat) = some (.u w) :=
        lookupL_initMem_word T D hTD xs iW.toNat w hnth
      set locsB8 : List (Nat × MVal) := (setLocal (setLocal locsB2 11 (.ptr ⟨D + 8 * iW.toNat, []⟩)) 10 (.u w)) with hLB8_def
      have hblk8 : findMBlock 8 FR.blocks = some (MBlock.mk 8 false [(.assign 11 (.addrP ⟨16, [.deref, (.indexLocal 12)]⟩)), (.assign 10 (.readP ⟨11, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨10, []⟩)] 9 9 .uUnreachable)) := by rfl
      have hstm8 : evalStmts (initMem T D (some xs)) [(.assign 11 (.addrP ⟨16, [.deref, (.indexLocal 12)]⟩)), (.assign 10 (.readP ⟨11, [.deref]⟩))] locsB2 uw = .sOk locsB8 uw := by
        rw [hLB8_def, hLB2_def]
        simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, projVariant, addPath, lookupL, setLocal, hmW]
      have hargsCt : evalRList (initMem T D (some xs)) locsB8 [(.readP ⟨10, []⟩)] = some [.u w] := by
        rw [hLB8_def]
        simp [evalRList, evalR, readPlace, goPlace, lookupL, setLocal]
      set locsB9 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal locsB8 9 (.u32 (BitVec.setWidth 32 w.cpop))) 8 (.u (pc64 w))) 0 (.u (acc + pc64 w))) 4 (.u (iW + BitVec.ofNat 64 1))) with hLB9_def
      have hblk9 : findMBlock 9 FR.blocks = some (MBlock.mk 9 false [(.assign 8 (.cast .intToInt (.readP ⟨9, []⟩))), (.assign 0 (.bin .add (.readP ⟨0, []⟩) (.readP ⟨8, []⟩))), (.assign 4 (.bin .add (.readP ⟨4, []⟩) (.constN 1)))] (.goto 1)) := by rfl
      have hstm9 : evalStmts (initMem T D (some xs)) [(.assign 8 (.cast .intToInt (.readP ⟨9, []⟩))), (.assign 0 (.bin .add (.readP ⟨0, []⟩) (.readP ⟨8, []⟩))), (.assign 4 (.bin .add (.readP ⟨4, []⟩) (.constN 1)))] (setLocal locsB8 9 (.u32 (BitVec.setWidth 32 w.cpop))) uw = .sOk locsB9 uw := by
        rw [hLB9_def, hLB8_def, hLB2_def, hLB1_def]
        simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, projVariant, addPath, lookupL, setLocal, pc64, h0, h4]
      have hl3N : lookupL locsB9 3 = some (.ptr ⟨T, [.field 2, .variant, .field 0]⟩) := by
        rw [hLB9_def, hLB8_def, hLB2_def, hLB1_def]
        simp [lookupL, setLocal, h3]
      have hl0N : lookupL locsB9 0 = some (.u (acc + pc64 w)) := by
        rw [hLB9_def]; simp [lookupL, setLocal]
      have hl4N : lookupL locsB9 4 = some (.u (iW + BitVec.ofNat 64 1)) := by
        rw [hLB9_def]; simp [lookupL, setLocal]
      have hIH := ih (p := p ++ [w]) (locs := locsB9) (acc := acc + pc64 w)
        (iW := iW + BitVec.ofNat 64 1) (nFuel := 500 * (ws.length + 1) + 1000)
        hremNext hl3N hl0N hl4N hiNextNat (by omega)
      have hg9 : evalBlocks [FR] (500 * (ws.length + 1) + 1100) FR (initMem T D (some xs)) (setLocal locsB8 9 (.u32 (BitVec.setWidth 32 w.cpop))) 9 uw =
          .ok (.u (foldPopSum (acc + pc64 w) ws)) := by
        have hh := blk_goto (prog := [FR]) (fn := FR) (mem := initMem T D (some xs)) (uw := uw)
          (locs := (setLocal locsB8 9 (.u32 (BitVec.setWidth 32 w.cpop)))) (l1 := locsB9) (cur := 9) (blk := (MBlock.mk 9 false [(.assign 8 (.cast .intToInt (.readP ⟨9, []⟩))), (.assign 0 (.bin .add (.readP ⟨0, []⟩) (.readP ⟨8, []⟩))), (.assign 4 (.bin .add (.readP ⟨4, []⟩) (.constN 1)))] (.goto 1))) (t := 1)
          (out := (.u (foldPopSum (acc + pc64 w) ws) : MVal)) (fuelNext := 500 * (ws.length + 1) + 1000)
          (hblk := hblk9) (hstm := hstm9) (hterm := rfl) (hnext := hIH)
        exact hh (500 * (ws.length + 1) + 1100) (by omega)
      have hc8 : evalBlocks [FR] (500 * (ws.length + 1) + 1200) FR (initMem T D (some xs)) locsB2 8 uw =
          .ok (.u (foldPopSum (acc + pc64 w) ws)) := by
        have hh := blk_call_ctpop (prog := [FR]) (fn := FR) (mem := initMem T D (some xs)) (uw := uw)
          (locs := locsB2) (l1 := locsB8) (cur := 8) (blk := (MBlock.mk 8 false [(.assign 11 (.addrP ⟨16, [.deref, (.indexLocal 12)]⟩)), (.assign 10 (.readP ⟨11, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨10, []⟩)] 9 9 .uUnreachable)))
          (args := [RVal.readP ⟨10, []⟩]) (dest := 9) (target := 9) (uwT := UTarget.uUnreachable)
          (w := w) (out := (.u (foldPopSum (acc + pc64 w) ws) : MVal)) (fuelNext := 500 * (ws.length + 1) + 1100)
          (hblk := hblk8) (hstm := hstm8) (hterm := rfl) (hargs := hargsCt) (hnext := hg9)
        exact hh (500 * (ws.length + 1) + 1200) (by omega)
      have ha2 : evalBlocks [FR] (500 * (ws.length + 1) + 1300) FR (initMem T D (some xs)) locsB1 2 uw =
          .ok (.u (foldPopSum (acc + pc64 w) ws)) := by
        have hh := blk_assert_true (prog := [FR]) (fn := FR) (mem := initMem T D (some xs)) (uw := uw)
          (locs := locsB1) (l1 := locsB2) (cur := 2) (blk := (MBlock.mk 2 false [(.assign 12 (.readP ⟨4, []⟩)), (.assign 19 (.readP ⟨3, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 17 (.cast .transmute (.readP ⟨19, []⟩))), (.assign 18 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 16 (.rawSlice (.readP ⟨17, []⟩) (.readP ⟨18, []⟩))), (.assign 20 (.bin .lt (.readP ⟨12, []⟩) (.readP ⟨18, []⟩)))] (.assertTerm (.readP ⟨20, []⟩) 8 .uContinue)))
          (e := RVal.readP ⟨20, []⟩) (succ := 8) (uwT := UTarget.uContinue)
          (out := (.u (foldPopSum (acc + pc64 w) ws) : MVal)) (fuelNext := 500 * (ws.length + 1) + 1200)
          (hblk := hblk2) (hstm := hstm2) (hterm := rfl) (he := he20) (hnext := hc8)
        exact hh (500 * (ws.length + 1) + 1300) (by omega)
      have hsw := blk_switch (prog := [FR]) (fn := FR) (mem := initMem T D (some xs)) (uw := uw)
        (locs := locs) (l1 := locsB1) (cur := 1) (blk := (MBlock.mk 1 false [(.assign 6 (.readP ⟨4, []⟩)), (.assign 7 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 15 (.bin .le (.readP ⟨7, []⟩) (.constN 1152921504606846975))), (.assume (.readP ⟨15, []⟩)), (.assign 5 (.bin .lt (.readP ⟨6, []⟩) (.readP ⟨7, []⟩)))] (.switchInt (.readP ⟨5, []⟩) [(0, 3)] 2)))
        (e := RVal.readP ⟨5, []⟩) (cases := [(0, 3)]) (oth := 2) (v1 := MVal.b true) (tg := 1) (target := 2)
        (out := (.u (foldPopSum (acc + pc64 w) ws) : MVal)) (fuelNext := 500 * (ws.length + 1) + 1300)
        (hblk := hblk1) (hstm := hstm1) (hterm := rfl)
        (he := by simp [evalR, readPlace, goPlace, lookupL, hl5])
        (htg := by rfl) (htarget := by decide) (hnext := ha2)
      exact hsw nFuel (by omega)

theorem spec_fr (T D : Nat) (hTD : T < D) (uo : Option (List W))
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (fuel : Nat) (hf : 500 * (uLenW uo + 1) + 3000 ≤ fuel) :
    evalFn [FR] fuel 2000 (initMem T D uo) [.ptr ⟨T, []⟩] = .ok (.u (uSumW uo)) := by
  rw [evalFn]
  have hfn : findMFunc 2000 [FR] = some FR := by rfl
  have hloc : initLocals FR [.ptr ⟨T, []⟩] = some [(1, .ptr ⟨T, []⟩)] := by rfl
  simp only [hfn, hloc]
  have hentry : FR.entry = 0 := by rfl
  rw [hentry]
  cases uo with
  | none =>
      have hmT : lookupL (initMem T D none) T = some (triMVal D none) :=
        lookupL_initMem_tri T D none
      set locsB0 : List (Nat × MVal) := setLocal [(1, .ptr ⟨T, []⟩)] 13 (.u 0#64) with hLB0_def
      have hblk0 : findMBlock 0 FR.blocks = some (MBlock.mk 0 false [(.assign 13 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨13, []⟩) [(0, 6), (1, 7)] 5)) := by rfl
      have hstm0 : evalStmts (initMem T D none) [(.assign 13 (.disc ⟨1, [.deref, (.field 2)]⟩))] [(1, .ptr ⟨T, []⟩)] initUw = .sOk locsB0 initUw := by
        rw [hLB0_def]
        simp [evalStmts, evalR, readPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, lookupL, setLocal, triMVal, hmT]
      have hl13 : lookupL locsB0 13 = some (.u 0#64) := by
        rw [hLB0_def]; simp [lookupL, setLocal]
      have hblk6 : findMBlock 6 FR.blocks = some (MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 4)) := by rfl
      have hblk4 : findMBlock 4 FR.blocks = some (MBlock.mk 4 false [] .ret) := by rfl
      set locsB6 : List (Nat × MVal) := setLocal locsB0 0 (.u 0#64) with hLB6_def
      have hstm6 : evalStmts (initMem T D none) [(.assign 0 (.constN 0))] locsB0 initUw = .sOk locsB6 initUw := by
        rw [hLB6_def]
        simp [evalStmts, evalR, lookupL, setLocal]
      have hl0B6 : lookupL locsB6 0 = some (.u 0#64) := by
        rw [hLB6_def]; simp [lookupL, setLocal]
      have hret4 : evalBlocks [FR] 1 FR (initMem T D none) locsB6 4 initUw = .ok (.u (0#64 : W)) := by
        have hh := blk_ret (prog := [FR]) (fn := FR) (mem := initMem T D none) (uw := initUw)
          (locs := locsB6) (l1 := locsB6) (cur := 4) (blk := (MBlock.mk 4 false [] .ret)) (v := (.u (0#64) : MVal))
          (hblk := hblk4) (hstm := by simp [evalStmts]) (hterm := rfl) (hv := hl0B6)
        exact hh 1 (by omega)
      have hg6 : evalBlocks [FR] 8 FR (initMem T D none) locsB0 6 initUw = .ok (.u (0#64 : W)) := by
        have hh := blk_goto (prog := [FR]) (fn := FR) (mem := initMem T D none) (uw := initUw)
          (locs := locsB0) (l1 := locsB6) (cur := 6) (blk := (MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 4))) (t := 4) (out := (.u (0#64) : MVal))
          (fuelNext := 1) (hblk := hblk6) (hstm := hstm6) (hterm := rfl) (hnext := hret4)
        exact hh 8 (by omega)
      have hsw := blk_switch (prog := [FR]) (fn := FR) (mem := initMem T D none) (uw := initUw)
        (locs := [(1, .ptr ⟨T, []⟩)]) (l1 := locsB0) (cur := 0) (blk := (MBlock.mk 0 false [(.assign 13 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨13, []⟩) [(0, 6), (1, 7)] 5)))
        (e := RVal.readP ⟨13, []⟩) (cases := [(0, 6), (1, 7)]) (oth := 5) (v1 := MVal.u (0#64)) (tg := 0) (target := 6)
        (out := (.u (0#64) : MVal)) (fuelNext := 8) (hblk := hblk0) (hstm := hstm0) (hterm := rfl)
        (he := by simp [evalR, readPlace, goPlace, lookupL, hl13])
        (htg := by rfl) (htarget := by decide) (hnext := hg6)
      have hfin := hsw fuel (by simp only [uLenW, List.length_nil, Nat.zero_add, Nat.mul_one] at hf; omega)
      simpa [uSumW, initUw] using hfin
  | some xs =>
      have hbx : xs.length ≤ 1152921504606846975 := hbound xs rfl
      have hmT : lookupL (initMem T D (some xs)) T = some (triMVal D (some xs)) :=
        lookupL_initMem_tri T D (some xs)
      set locsB0 : List (Nat × MVal) := setLocal [(1, .ptr ⟨T, []⟩)] 13 (.u 1#64) with hLB0_def
      have hblk0 : findMBlock 0 FR.blocks = some (MBlock.mk 0 false [(.assign 13 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨13, []⟩) [(0, 6), (1, 7)] 5)) := by rfl
      have hstm0 : evalStmts (initMem T D (some xs)) [(.assign 13 (.disc ⟨1, [.deref, (.field 2)]⟩))] [(1, .ptr ⟨T, []⟩)] initUw = .sOk locsB0 initUw := by
        rw [hLB0_def]
        simp [evalStmts, evalR, readPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, lookupL, setLocal, triMVal, hmT]
      have hl13 : lookupL locsB0 13 = some (.u 1#64) := by
        rw [hLB0_def]; simp [lookupL, setLocal]
      set locsB7 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal (setLocal locsB0 14 (.ptr ⟨T, [.field 2, .variant, .field 0]⟩)) 2 (.opt (some (.ptr ⟨T, [.field 2, .variant, .field 0]⟩)))) 3 (.ptr ⟨T, [.field 2, .variant, .field 0]⟩)) 0 (.u 0#64)) 4 (.u 0#64)) with hLB7_def
      have hblk7 : findMBlock 7 FR.blocks = some (MBlock.mk 7 false [(.assign 14 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨14, []⟩))), (.assign 3 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 0 (.constN 0)), (.assign 4 (.constN 0))] (.goto 1)) := by rfl
      have hstm7 : evalStmts (initMem T D (some xs)) [(.assign 14 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨14, []⟩))), (.assign 3 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 0 (.constN 0)), (.assign 4 (.constN 0))] locsB0 initUw = .sOk locsB7 initUw := by
        rw [hLB7_def, hLB0_def]
        simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal, hmT]
      have hl3B7 : lookupL locsB7 3 = some (.ptr ⟨T, [.field 2, .variant, .field 0]⟩) := by
        rw [hLB7_def]; simp [lookupL, setLocal]
      have hl0B7 : lookupL locsB7 0 = some (.u (0#64 : W)) := by
        rw [hLB7_def]; simp [lookupL, setLocal]
      have hl4B7 : lookupL locsB7 4 = some (.u (0#64 : W)) := by
        rw [hLB7_def]; simp [lookupL, setLocal]
      have hloop := fr_loop T D hTD xs hbx initUw xs [] locsB7 0#64 0#64
        (500 * (xs.length + 1) + 1000) (by simp) hl3B7 hl0B7 hl4B7 (by rfl) (by omega)
      have hg7 : evalBlocks [FR] (500 * (xs.length + 1) + 1100) FR (initMem T D (some xs)) locsB0 7 initUw =
          .ok (.u (foldPopSum 0#64 xs)) := by
        have hh := blk_goto (prog := [FR]) (fn := FR) (mem := initMem T D (some xs)) (uw := initUw)
          (locs := locsB0) (l1 := locsB7) (cur := 7) (blk := (MBlock.mk 7 false [(.assign 14 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨14, []⟩))), (.assign 3 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 0 (.constN 0)), (.assign 4 (.constN 0))] (.goto 1))) (t := 1)
          (out := (.u (foldPopSum 0#64 xs) : MVal)) (fuelNext := 500 * (xs.length + 1) + 1000)
          (hblk := hblk7) (hstm := hstm7) (hterm := rfl) (hnext := hloop)
        exact hh (500 * (xs.length + 1) + 1100) (by omega)
      have hsw := blk_switch (prog := [FR]) (fn := FR) (mem := initMem T D (some xs)) (uw := initUw)
        (locs := [(1, .ptr ⟨T, []⟩)]) (l1 := locsB0) (cur := 0) (blk := (MBlock.mk 0 false [(.assign 13 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨13, []⟩) [(0, 6), (1, 7)] 5)))
        (e := RVal.readP ⟨13, []⟩) (cases := [(0, 6), (1, 7)]) (oth := 5) (v1 := MVal.u (1#64)) (tg := 1) (target := 7)
        (out := (.u (foldPopSum 0#64 xs) : MVal)) (fuelNext := 500 * (xs.length + 1) + 1100)
        (hblk := hblk0) (hstm := hstm0) (hterm := rfl)
        (he := by simp [evalR, readPlace, goPlace, lookupL, hl13])
        (htg := by rfl) (htarget := by decide) (hnext := hg7)
      have hfin := hsw fuel (by simp only [uLenW] at hf; omega)
      simpa [uSumW, initUw] using hfin

end MirFull
