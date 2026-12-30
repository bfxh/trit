import MirFullRewriteSpec

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirFull

def natPopOpt (uo : Option (List W)) : Nat :=
  match uo with | none => 0 | some xs => natPopList xs

theorem nat_beq_self_eq (a : Nat) : (a == a) = true := by
  induction a with
  | zero => rfl
  | succ n ih => exact ih

theorem nat_beq_true_of_eq {a b : Nat} (h : a = b) : (a == b) = true := by
  subst h
  exact nat_beq_self_eq a

theorem nat_beq_false_of_ne {a b : Nat} (h : a ≠ b) : (a == b) = false := by
  induction a generalizing b with
  | zero =>
      cases b with
      | zero => exact absurd rfl h
      | succ m => rfl
  | succ n ih =>
      cases b with
      | zero => rfl
      | succ m =>
          exact ih (fun hcon => h (by rw [hcon]))

theorem fu_loop (T D : Nat) (hTD : T < D) (xs : List W)
    (hbound : xs.length ≤ 1152921504606846975)
    (hsum : natPopList xs < 18446744073709551616) (uw : UwState) :
    ∀ (s p : List W) (locs : List (Nat × MVal)) (acc i18 : W) (nFuel : Nat),
      xs = p ++ s →
      s ≠ [] →
      lookupL locs 13 = some (.ptr ⟨D, []⟩) →
      lookupL locs 19 = some (.u (BitVec.ofNat 64 xs.length)) →
      lookupL locs 0 = some (.u acc) →
      lookupL locs 18 = some (.u i18) →
      i18.toNat = p.length →
      acc.toNat = natPopList p →
      1000 * (s.length + 1) + 10000 ≤ nFuel →
      evalBlocks [FU] nFuel FU (initMem T D (some xs)) locs 8 uw =
        .ok (.u (foldPopSum acc s)) := by
  have hlenW : (BitVec.ofNat 64 xs.length).toNat = xs.length := by
    rw [BitVec.toNat_ofNat]
    apply Nat.mod_eq_of_lt
    have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
    omega
  intro s p locs acc i18 nFuel
  induction s generalizing p locs acc i18 nFuel with
  | nil =>
      intro hrem hsne h13 h19 h0 h18 hi18 hacc hF
      exact absurd rfl hsne
  | cons w ws ih =>
      intro hrem hsne h13 h19 h0 h18 hi18 hacc hF
      have hlenWxs : (BitVec.ofNat 64 xs.length).toNat = xs.length := hlenW
      have hlenW' := hlenW
      set locsB8 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal (setLocal locs 22 (.u i18)) 29 (.ptr ⟨D + 8 * i18.toNat, []⟩)) 21 (.ptr ⟨D + 8 * i18.toNat, []⟩)) 20 (.ptr ⟨D + 8 * i18.toNat, []⟩)) 32 (.u w)) with hLB8_def
      have hblk8 : findMBlock 8 FU.blocks = some (MBlock.mk 8 false [(.assign 22 (.readP ⟨18, []⟩)), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 20 (.cast .transmute (.readP ⟨21, []⟩))), (.assign 32 (.readP ⟨20, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨32, []⟩)] 31 12 .uUnreachable)) := by rfl
      have hremL : xs.length = p.length + (ws.length + 1) := by
        rw [hrem, List.length_append]
        simp only [List.length_cons]
      have hi18Lt : i18.toNat < xs.length := by
        rw [hi18]; omega
      have hiNextLt : i18.toNat + 1 < 18446744073709551616 := by omega
      have hiNextNat : (i18 + BitVec.ofNat 64 1).toNat = (p ++ [w]).length := by
        rw [add1_toNat i18 hiNextLt, hi18, List.length_append]; simp
      have hremNext : xs = (p ++ [w]) ++ ws := by
        rw [hrem]; simp [List.append_assoc]
      have hnth : nthOpt xs i18.toNat = some w := by
        rw [hi18, hrem]
        exact nthOpt_append_len p w ws
      have hmW : lookupL (initMem T D (some xs)) (D + 8 * i18.toNat) = some (.u w) :=
        lookupL_initMem_word T D hTD xs i18.toNat w hnth

      have hstm8 : evalStmts (initMem T D (some xs)) [(.assign 22 (.readP ⟨18, []⟩)), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 20 (.cast .transmute (.readP ⟨21, []⟩))), (.assign 32 (.readP ⟨20, [.deref]⟩))] locs uw = .sOk locsB8 uw := by
        rw [hLB8_def]
        simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal, h13, h18, hmW]
      have hargsCt : evalRList (initMem T D (some xs)) locsB8 [(.readP ⟨32, []⟩)] = some [.u w] := by
        rw [hLB8_def]
        simp [evalRList, evalR, readPlace, goPlace, lookupL, setLocal]
      have hp : (pc64 w).toNat = w.cpop.toNat := pc64_toNat w
      have hnat : natPopList xs = natPopList p + (w.cpop.toNat + natPopList ws) := by
        rw [hrem, natPopList_append]; simp [natPopList]
      have hovL : acc.toNat + (pc64 w).toNat < 18446744073709551616 := by
        have e1 : acc.toNat = natPopList p := hacc
        have e2 : (pc64 w).toNat = w.cpop.toNat := hp
        have e3 : natPopList p + w.cpop.toNat ≤ natPopList xs := by
          have hnn : natPopList ws ≥ 0 := Nat.zero_le _
          omega
        omega
      have hov' : ¬ (acc.toNat + (pc64 w).toNat ≥ 18446744073709551616) := by omega
      have hovLe : ¬ (18446744073709551616 ≤ acc.toNat + (pc64 w).toNat) := by omega
      have haccNext : (acc + pc64 w).toNat = natPopList (p ++ [w]) := by
        rw [BitVec.toNat_add, Nat.mod_eq_of_lt hovL, hacc, hp, natPopList_append]
        simp [natPopList]
      set locsB12 : List (Nat × MVal) := (setLocal (setLocal (setLocal locsB8 31 (.u32 (BitVec.setWidth 32 w.cpop))) 30 (.u (pc64 w))) 33 (.prod [.u (acc + pc64 w), .b false])) with hLB12_def
      have hblk12 : findMBlock 12 FU.blocks = some (MBlock.mk 12 false [(.assign 30 (.cast .intToInt (.readP ⟨31, []⟩))), (.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩)))] (.assertTerm (.notB (.readP ⟨33, [(.field 1)]⟩)) 13 .uContinue)) := by rfl
      have hstm12 : evalStmts (initMem T D (some xs)) [(.assign 30 (.cast .intToInt (.readP ⟨31, []⟩))), (.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩)))] (setLocal locsB8 31 (.u32 (BitVec.setWidth 32 w.cpop))) uw = .sOk locsB12 uw := by
        rw [hLB12_def, hLB8_def]
        simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal, pc64, h0, hovLe, hovL]
        omega
      have heAssert12 : evalR (initMem T D (some xs)) locsB12 (.notB (.readP ⟨33, [(.field 1)]⟩)) = some (.b true) := by
        rw [hLB12_def]
        simp [evalR, readPlace, goPlace, getField, nthOpt, lookupL, setLocal]
      cases ws with
      | nil =>
          simp only [List.length_cons, List.length_nil] at hF
          have hEqB : (BitVec.ofNat 64 xs.length).toNat = (i18 + BitVec.ofNat 64 1).toNat := by
            rw [hlenW', hiNextNat]
            have hxs : xs = p ++ [w] := by simpa using hrem
            rw [hxs]
          set locsB13 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal (setLocal locsB12 0 (.u (acc + pc64 w))) 23 (.u (i18 + BitVec.ofNat 64 1))) 18 (.u (i18 + BitVec.ofNat 64 1))) 25 (.u (i18 + BitVec.ofNat 64 1))) 24 (.b (BitVec.toNat (BitVec.ofNat 64 xs.length) == BitVec.toNat (i18 + BitVec.ofNat 64 1)))) with hLB13_def
          have hblk13 : findMBlock 13 FU.blocks = some (MBlock.mk 13 false [(.assign 0 (.readP ⟨33, [(.field 0)]⟩)), (.assign 23 (.bin .addUnchecked (.readP ⟨18, []⟩) (.constN 1))), (.assign 18 (.readP ⟨23, []⟩)), (.assign 25 (.readP ⟨18, []⟩)), (.assign 24 (.bin .eq (.readP ⟨19, []⟩) (.readP ⟨25, []⟩)))] (.switchInt (.readP ⟨24, []⟩) [(0, 10)] 9)) := by rfl
          have hstm13 : evalStmts (initMem T D (some xs)) [(.assign 0 (.readP ⟨33, [(.field 0)]⟩)), (.assign 23 (.bin .addUnchecked (.readP ⟨18, []⟩) (.constN 1))), (.assign 18 (.readP ⟨23, []⟩)), (.assign 25 (.readP ⟨18, []⟩)), (.assign 24 (.bin .eq (.readP ⟨19, []⟩) (.readP ⟨25, []⟩)))] locsB12 uw = .sOk locsB13 uw := by
            rw [hLB13_def, hLB12_def, hLB8_def]
            simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
                    getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal, h19, h18]
          have hl24 : lookupL locsB13 24 = some (.b (BitVec.toNat (BitVec.ofNat 64 xs.length) == BitVec.toNat (i18 + BitVec.ofNat 64 1))) := by
            rw [hLB13_def]; simp [lookupL, setLocal]
          have heqN : xs.length = p.length + 1 := by
            simp only [List.length_nil] at hremL
            omega
          have hEqToNat : (BitVec.ofNat 64 xs.length).toNat = (i18 + BitVec.ofNat 64 1).toNat := by
            rw [hlenW', hiNextNat, heqN, List.length_append, List.length_singleton]
          have hbRawT : (BitVec.toNat (BitVec.ofNat 64 xs.length) == BitVec.toNat (i18 + BitVec.ofNat 64 1)) = true := nat_beq_true_of_eq hEqToNat
          have hr24 : readPlace (initMem T D (some xs)) locsB13 ⟨24, []⟩ = some (.b (BitVec.toNat (BitVec.ofNat 64 xs.length) == BitVec.toNat (i18 + BitVec.ofNat 64 1))) := by
            simp only [readPlace, goPlace, hl24]
          have he24 : evalR (initMem T D (some xs)) locsB13 (.readP ⟨24, []⟩) = some (.b true) :=
            calc evalR (initMem T D (some xs)) locsB13 (.readP ⟨24, []⟩)
                = some (.b (BitVec.toNat (BitVec.ofNat 64 xs.length) == BitVec.toNat (i18 + BitVec.ofNat 64 1))) := by simp only [evalR, hr24]
              _ = some (.b true) := congrArg (fun x : Bool => some (MVal.b x)) hbRawT
          have hl0B13 : lookupL locsB13 0 = some (.u (acc + pc64 w)) := by
            rw [hLB13_def]; simp [lookupL, setLocal]
          have hblk4 : findMBlock 4 FU.blocks = some (MBlock.mk 4 false [] .ret) := by rfl
          have hblk5 : findMBlock 5 FU.blocks = some (MBlock.mk 5 false [] (.goto 4)) := by rfl
          have hblk9 : findMBlock 9 FU.blocks = some (MBlock.mk 9 false [] (.goto 5)) := by rfl
          have hret4 : evalBlocks [FU] 1 FU (initMem T D (some xs)) locsB13 4 uw = .ok (.u (acc + pc64 w)) := by
            exact (blk_ret (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB13) (l1 := locsB13) (cur := 4) (blk := (MBlock.mk 4 false [] .ret)) (v := (.u (acc + pc64 w) : MVal)) (hblk := hblk4) (hstm := (by simp [evalStmts])) (hterm := rfl) (hv := hl0B13)) (1) (by omega)
          have hg5 : evalBlocks [FU] 8 FU (initMem T D (some xs)) locsB13 5 uw = .ok (.u (acc + pc64 w)) := by
            exact (blk_goto (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB13) (l1 := locsB13) (cur := 5) (blk := (MBlock.mk 5 false [] (.goto 4))) (t := 4) (out := (.u (acc + pc64 w) : MVal)) (hblk := hblk5) (hstm := (by simp [evalStmts])) (hterm := rfl) (hnext := hret4)) (8) (by omega)
          have hg9 : evalBlocks [FU] 16 FU (initMem T D (some xs)) locsB13 9 uw = .ok (.u (acc + pc64 w)) := by
            exact (blk_goto (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB13) (l1 := locsB13) (cur := 9) (blk := (MBlock.mk 9 false [] (.goto 5))) (t := 5) (out := (.u (acc + pc64 w) : MVal)) (hblk := hblk9) (hstm := (by simp [evalStmts])) (hterm := rfl) (hnext := hg5)) (16) (by omega)
          have hsw13 : evalBlocks [FU] 32 FU (initMem T D (some xs)) locsB12 13 uw = .ok (.u (acc + pc64 w)) := by
            exact (blk_switch (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB12) (l1 := locsB13) (cur := 13) (blk := (MBlock.mk 13 false [(.assign 0 (.readP ⟨33, [(.field 0)]⟩)), (.assign 23 (.bin .addUnchecked (.readP ⟨18, []⟩) (.constN 1))), (.assign 18 (.readP ⟨23, []⟩)), (.assign 25 (.readP ⟨18, []⟩)), (.assign 24 (.bin .eq (.readP ⟨19, []⟩) (.readP ⟨25, []⟩)))] (.switchInt (.readP ⟨24, []⟩) [(0, 10)] 9))) (e := RVal.readP ⟨24, []⟩) (cases := [(0, 10)]) (oth := 9) (v1 := MVal.b true) (tg := 1) (target := 9) (out := (.u (acc + pc64 w) : MVal)) (hblk := hblk13) (hstm := hstm13) (hterm := rfl) (he := he24) (htg := by rfl) (htarget := by decide) (hnext := hg9)) (32) (by omega)
          have ha12 : evalBlocks [FU] 64 FU (initMem T D (some xs)) (setLocal locsB8 31 (.u32 (BitVec.setWidth 32 w.cpop))) 12 uw = .ok (.u (acc + pc64 w)) := by
            exact (blk_assert_true (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := (setLocal locsB8 31 (.u32 (BitVec.setWidth 32 w.cpop)))) (l1 := locsB12) (cur := 12) (blk := (MBlock.mk 12 false [(.assign 30 (.cast .intToInt (.readP ⟨31, []⟩))), (.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩)))] (.assertTerm (.notB (.readP ⟨33, [(.field 1)]⟩)) 13 .uContinue))) (e := RVal.notB (.readP ⟨33, [(.field 1)]⟩)) (succ := 13) (uwT := UTarget.uContinue) (out := (.u (acc + pc64 w) : MVal)) (hblk := hblk12) (hstm := hstm12) (hterm := rfl) (he := heAssert12) (hnext := hsw13)) (64) (by omega)
          have hc8 : evalBlocks [FU] nFuel FU (initMem T D (some xs)) locs 8 uw = .ok (.u (acc + pc64 w)) := by
            exact (blk_call_ctpop (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locs) (l1 := locsB8) (cur := 8) (blk := (MBlock.mk 8 false [(.assign 22 (.readP ⟨18, []⟩)), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 20 (.cast .transmute (.readP ⟨21, []⟩))), (.assign 32 (.readP ⟨20, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨32, []⟩)] 31 12 .uUnreachable))) (args := [RVal.readP ⟨32, []⟩]) (dest := 31) (target := 12) (uwT := UTarget.uUnreachable) (w := w) (out := (.u (acc + pc64 w) : MVal)) (hblk := hblk8) (hstm := hstm8) (hterm := rfl) (hargs := hargsCt) (hnext := ha12)) (nFuel) (by omega)
          simpa [foldPopSum] using hc8
      | cons w2 ws2 =>
          simp only [List.length_cons] at hremL
          simp only [List.length_cons] at hF
          have hnextEq : (i18 + BitVec.ofNat 64 1).toNat = p.length + 1 := by
            rw [hiNextNat, List.length_append]
            simp only [List.length_singleton]
          have hxsLen : xs.length = p.length + (ws2.length + 2) := by
            rw [hrem, List.length_append]
            simp only [List.length_cons, List.length_singleton]
          have hneB : (BitVec.ofNat 64 xs.length).toNat ≠ (i18 + BitVec.ofNat 64 1).toNat := by
            rw [hlenW', hnextEq]
            omega
          set locsB13 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal (setLocal locsB12 0 (.u (acc + pc64 w))) 23 (.u (i18 + BitVec.ofNat 64 1))) 18 (.u (i18 + BitVec.ofNat 64 1))) 25 (.u (i18 + BitVec.ofNat 64 1))) 24 (.b (BitVec.toNat (BitVec.ofNat 64 xs.length) == BitVec.toNat (i18 + BitVec.ofNat 64 1)))) with hLB13_def
          have hblk13 : findMBlock 13 FU.blocks = some (MBlock.mk 13 false [(.assign 0 (.readP ⟨33, [(.field 0)]⟩)), (.assign 23 (.bin .addUnchecked (.readP ⟨18, []⟩) (.constN 1))), (.assign 18 (.readP ⟨23, []⟩)), (.assign 25 (.readP ⟨18, []⟩)), (.assign 24 (.bin .eq (.readP ⟨19, []⟩) (.readP ⟨25, []⟩)))] (.switchInt (.readP ⟨24, []⟩) [(0, 10)] 9)) := by rfl
          have hstm13 : evalStmts (initMem T D (some xs)) [(.assign 0 (.readP ⟨33, [(.field 0)]⟩)), (.assign 23 (.bin .addUnchecked (.readP ⟨18, []⟩) (.constN 1))), (.assign 18 (.readP ⟨23, []⟩)), (.assign 25 (.readP ⟨18, []⟩)), (.assign 24 (.bin .eq (.readP ⟨19, []⟩) (.readP ⟨25, []⟩)))] locsB12 uw = .sOk locsB13 uw := by
            rw [hLB13_def, hLB12_def, hLB8_def]
            simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
                    getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal, h19, h18]
          have hl24 : lookupL locsB13 24 = some (.b (BitVec.toNat (BitVec.ofNat 64 xs.length) == BitVec.toNat (i18 + BitVec.ofNat 64 1))) := by
            rw [hLB13_def]; simp [lookupL, setLocal]
          have hneN : xs.length ≠ p.length + 1 := by omega
          have hneToNat : (BitVec.ofNat 64 xs.length).toNat ≠ (i18 + BitVec.ofNat 64 1).toNat := by
            rw [hlenW', hiNextNat, List.length_append, List.length_singleton]
            exact hneN
          have hbRawF : (BitVec.toNat (BitVec.ofNat 64 xs.length) == BitVec.toNat (i18 + BitVec.ofNat 64 1)) = false := nat_beq_false_of_ne hneToNat
          have hr24 : readPlace (initMem T D (some xs)) locsB13 ⟨24, []⟩ = some (.b (BitVec.toNat (BitVec.ofNat 64 xs.length) == BitVec.toNat (i18 + BitVec.ofNat 64 1))) := by
            simp only [readPlace, goPlace, hl24]
          have he24 : evalR (initMem T D (some xs)) locsB13 (.readP ⟨24, []⟩) = some (.b false) :=
            calc evalR (initMem T D (some xs)) locsB13 (.readP ⟨24, []⟩)
                = some (.b (BitVec.toNat (BitVec.ofNat 64 xs.length) == BitVec.toNat (i18 + BitVec.ofNat 64 1))) := by simp only [evalR, hr24]
              _ = some (.b false) := congrArg (fun x : Bool => some (MVal.b x)) hbRawF
          have hl13N : lookupL locsB13 13 = some (.ptr ⟨D, []⟩) := by
            rw [hLB13_def, hLB12_def, hLB8_def]
            simp [lookupL, setLocal, h13]
          have hl19N : lookupL locsB13 19 = some (.u (BitVec.ofNat 64 xs.length)) := by
            rw [hLB13_def, hLB12_def, hLB8_def]
            simp [lookupL, setLocal, h19]
          have hl0N : lookupL locsB13 0 = some (.u (acc + pc64 w)) := by
            rw [hLB13_def]; simp [lookupL, setLocal]
          have hl18N : lookupL locsB13 18 = some (.u (i18 + BitVec.ofNat 64 1)) := by
            rw [hLB13_def]; simp [lookupL, setLocal]
          have hIH := ih (p := p ++ [w]) (locs := locsB13) (acc := acc + pc64 w)
            (i18 := i18 + BitVec.ofNat 64 1) (nFuel := 1000 * (ws2.length + 2) + 10000)
            hremNext (by simp) hl13N hl19N hl0N hl18N hiNextNat haccNext (by simp only [List.length_cons]; omega)
          have hblk10 : findMBlock 10 FU.blocks = some (MBlock.mk 10 false [] (.goto 8)) := by rfl
          have hg10 : evalBlocks [FU] (1000 * (ws2.length + 2) + 10100) FU (initMem T D (some xs)) locsB13 10 uw = .ok (.u (foldPopSum (acc + pc64 w) (w2 :: ws2))) := by
            exact (blk_goto (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB13) (l1 := locsB13) (cur := 10) (blk := (MBlock.mk 10 false [] (.goto 8))) (t := 8) (out := (.u (foldPopSum (acc + pc64 w) (w2 :: ws2)) : MVal)) (hblk := hblk10) (hstm := (by simp [evalStmts])) (hterm := rfl) (hnext := hIH)) (1000 * (ws2.length + 2) + 10100) (by omega)
          have hsw13 : evalBlocks [FU] (1000 * (ws2.length + 2) + 10200) FU (initMem T D (some xs)) locsB12 13 uw = .ok (.u (foldPopSum (acc + pc64 w) (w2 :: ws2))) := by
            exact (blk_switch (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB12) (l1 := locsB13) (cur := 13) (blk := (MBlock.mk 13 false [(.assign 0 (.readP ⟨33, [(.field 0)]⟩)), (.assign 23 (.bin .addUnchecked (.readP ⟨18, []⟩) (.constN 1))), (.assign 18 (.readP ⟨23, []⟩)), (.assign 25 (.readP ⟨18, []⟩)), (.assign 24 (.bin .eq (.readP ⟨19, []⟩) (.readP ⟨25, []⟩)))] (.switchInt (.readP ⟨24, []⟩) [(0, 10)] 9))) (e := RVal.readP ⟨24, []⟩) (cases := [(0, 10)]) (oth := 9) (v1 := MVal.b false) (tg := 0) (target := 10) (out := (.u (foldPopSum (acc + pc64 w) (w2 :: ws2)) : MVal)) (hblk := hblk13) (hstm := hstm13) (hterm := rfl) (he := he24) (htg := by rfl) (htarget := by decide) (hnext := hg10)) (1000 * (ws2.length + 2) + 10200) (by omega)
          have ha12 : evalBlocks [FU] (1000 * (ws2.length + 2) + 10300) FU (initMem T D (some xs)) (setLocal locsB8 31 (.u32 (BitVec.setWidth 32 w.cpop))) 12 uw = .ok (.u (foldPopSum (acc + pc64 w) (w2 :: ws2))) := by
            exact (blk_assert_true (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := (setLocal locsB8 31 (.u32 (BitVec.setWidth 32 w.cpop)))) (l1 := locsB12) (cur := 12) (blk := (MBlock.mk 12 false [(.assign 30 (.cast .intToInt (.readP ⟨31, []⟩))), (.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩)))] (.assertTerm (.notB (.readP ⟨33, [(.field 1)]⟩)) 13 .uContinue))) (e := RVal.notB (.readP ⟨33, [(.field 1)]⟩)) (succ := 13) (uwT := UTarget.uContinue) (out := (.u (foldPopSum (acc + pc64 w) (w2 :: ws2)) : MVal)) (hblk := hblk12) (hstm := hstm12) (hterm := rfl) (he := heAssert12) (hnext := hsw13)) (1000 * (ws2.length + 2) + 10300) (by omega)
          have hc8 : evalBlocks [FU] nFuel FU (initMem T D (some xs)) locs 8 uw = .ok (.u (foldPopSum (acc + pc64 w) (w2 :: ws2))) := by
            exact (blk_call_ctpop (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locs) (l1 := locsB8) (cur := 8) (blk := (MBlock.mk 8 false [(.assign 22 (.readP ⟨18, []⟩)), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 20 (.cast .transmute (.readP ⟨21, []⟩))), (.assign 32 (.readP ⟨20, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨32, []⟩)] 31 12 .uUnreachable))) (args := [RVal.readP ⟨32, []⟩]) (dest := 31) (target := 12) (uwT := UTarget.uUnreachable) (w := w) (out := (.u (foldPopSum (acc + pc64 w) (w2 :: ws2)) : MVal)) (hblk := hblk8) (hstm := hstm8) (hterm := rfl) (hargs := hargsCt) (hnext := ha12)) (nFuel) (by omega)
          exact hc8

theorem spec_fu_some (T D : Nat) (hTD : T < D) (xs : List W)
    (hbound : xs.length ≤ 1152921504606846975) (hsum : natPopList xs < 18446744073709551616)
    (fuel : Nat) (hf : 1000 * (xs.length + 1) + 20000 ≤ fuel) :
    evalBlocks [FU] fuel FU (initMem T D (some xs)) [(1, .ptr ⟨T, []⟩)] 0 initUw =
      .ok (.u (foldPopSum 0#64 xs)) := by
  have hlenW : (BitVec.ofNat 64 xs.length).toNat = xs.length := by
    rw [BitVec.toNat_ofNat]
    apply Nat.mod_eq_of_lt
    have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
    omega
  have hmT : lookupL (initMem T D (some xs)) T = some (triMVal D (some xs)) :=
    lookupL_initMem_tri T D (some xs)
  have hblk0 : findMBlock 0 FU.blocks = some (MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)) := by rfl
  set locsB0 : List (Nat × MVal) := setLocal [(1, .ptr ⟨T, []⟩)] 3 (.u 1#64) with hLB0_def
  have hstm0 : evalStmts (initMem T D (some xs)) [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] [(1, .ptr ⟨T, []⟩)] initUw = .sOk locsB0 initUw := by
    rw [hLB0_def]
    simp [evalStmts, evalR, readPlace, goPlace, readAtRef, readPurePath,
      getField, nthOpt, lookupL, setLocal, triMVal, hmT]
  have hl3B0 : lookupL locsB0 3 = some (.u 1#64) := by
    rw [hLB0_def]; simp [lookupL, setLocal]
  rcases Nat.eq_zero_or_pos xs.length with hlen0 | hpos
  ·
    set locsB3 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal locsB0 4 (.ptr ⟨T, [.field 2, .variant, .field 0]⟩)) 2 (.opt (some (.ptr ⟨T, [.field 2, .variant, .field 0]⟩)))) 5 (.ptr ⟨T, [.field 2, .variant, .field 0]⟩)) 9 (.ptr ⟨D, []⟩)) 7 (.ptr ⟨D, []⟩)) 8 (.u (BitVec.ofNat 64 xs.length))) 6 (.fat D (BitVec.ofNat 64 xs.length))) 11 (.fat D (BitVec.ofNat 64 xs.length))) 15 (.fat D (BitVec.ofNat 64 xs.length))) 14 (.ptr ⟨D, []⟩)) 10 (.ptr ⟨D, []⟩)) 13 (.ptr ⟨D, []⟩)) 12 (.ptr ⟨D + 8 * xs.length, []⟩)) 17 (.ptr ⟨D + 8 * xs.length, []⟩)) 26 (.ptr ⟨D + 8 * xs.length, []⟩)) 16 (.b true)) with hLB3_def
    have hblk3 : findMBlock 3 FU.blocks = some (MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6)) := by rfl
    have hAddrEq : D + 8 * xs.length = D := by omega
    have hstm3 : evalStmts (initMem T D (some xs)) [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] locsB0 initUw = .sOk locsB3 initUw := by
      rw [hLB3_def, hLB0_def]
      simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
              getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal, hmT, hlenW, hAddrEq]
    have hl16 : lookupL locsB3 16 = some (.b true) := by
      rw [hLB3_def]; simp [lookupL, setLocal]
    have hblk6 : findMBlock 6 FU.blocks = some (MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 5)) := by rfl
    have hblk5 : findMBlock 5 FU.blocks = some (MBlock.mk 5 false [] (.goto 4)) := by rfl
    have hblk4 : findMBlock 4 FU.blocks = some (MBlock.mk 4 false [] .ret) := by rfl
    set locsB6 : List (Nat × MVal) := setLocal locsB3 0 (.u 0#64) with hLB6_def
    have hstm6 : evalStmts (initMem T D (some xs)) [(.assign 0 (.constN 0))] locsB3 initUw = .sOk locsB6 initUw := by
      rw [hLB6_def]
      simp [evalStmts, evalR, lookupL, setLocal]
    have hl0B6 : lookupL locsB6 0 = some (.u (0#64 : W)) := by
      rw [hLB6_def]; simp [lookupL, setLocal]
    have hret4 : evalBlocks [FU] 1 FU (initMem T D (some xs)) locsB6 4 initUw = .ok (.u (0#64 : W)) := by
      exact (blk_ret (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB6) (l1 := locsB6) (cur := 4) (blk := (MBlock.mk 4 false [] .ret)) (v := (.u (0#64) : MVal)) (hblk := hblk4) (hstm := (by simp [evalStmts])) (hterm := rfl) (hv := hl0B6)) (1) (by omega)
    have hg5 : evalBlocks [FU] 8 FU (initMem T D (some xs)) locsB6 5 initUw = .ok (.u (0#64 : W)) := by
      exact (blk_goto (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB6) (l1 := locsB6) (cur := 5) (blk := (MBlock.mk 5 false [] (.goto 4))) (t := 4) (out := (.u (0#64) : MVal)) (hblk := hblk5) (hstm := (by simp [evalStmts])) (hterm := rfl) (hnext := hret4)) (8) (by omega)
    have hg6 : evalBlocks [FU] 16 FU (initMem T D (some xs)) locsB3 6 initUw = .ok (.u (0#64 : W)) := by
      exact (blk_goto (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB3) (l1 := locsB6) (cur := 6) (blk := (MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 5))) (t := 5) (out := (.u (0#64) : MVal)) (hblk := hblk6) (hstm := hstm6) (hterm := rfl) (hnext := hg5)) (16) (by omega)
    have hsw3 : evalBlocks [FU] 32 FU (initMem T D (some xs)) locsB0 3 initUw = .ok (.u (0#64 : W)) := by
      exact (blk_switch (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB0) (l1 := locsB3) (cur := 3) (blk := (MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6))) (e := RVal.readP ⟨16, []⟩) (cases := [(0, 7)]) (oth := 6) (v1 := MVal.b true) (tg := 1) (target := 6) (out := (.u (0#64) : MVal)) (hblk := hblk3) (hstm := hstm3) (hterm := rfl) (he := (by simp [evalR, readPlace, goPlace, lookupL, hl16])) (htg := by rfl) (htarget := by decide) (hnext := hg6)) (32) (by omega)
    have hsw0 : evalBlocks [FU] fuel FU (initMem T D (some xs)) [(1, .ptr ⟨T, []⟩)] 0 initUw = .ok (.u (0#64 : W)) := by
      exact (blk_switch (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := [(1, .ptr ⟨T, []⟩)]) (l1 := locsB0) (cur := 0) (blk := (MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1))) (e := RVal.readP ⟨3, []⟩) (cases := [(0, 2), (1, 3)]) (oth := 1) (v1 := MVal.u 1#64) (tg := 1) (target := 3) (out := (.u (0#64) : MVal)) (hblk := hblk0) (hstm := hstm0) (hterm := rfl) (he := (by simp [evalR, readPlace, goPlace, lookupL, hl3B0])) (htg := by rfl) (htarget := by decide) (hnext := hsw3)) (fuel) (by omega)
    have hxsNil : xs = [] := by
      cases xs with
      | nil => rfl
      | cons a b => simp at hlen0
    simpa [foldPopSum, hxsNil] using hsw0
  ·
    set locsB3 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal locsB0 4 (.ptr ⟨T, [.field 2, .variant, .field 0]⟩)) 2 (.opt (some (.ptr ⟨T, [.field 2, .variant, .field 0]⟩)))) 5 (.ptr ⟨T, [.field 2, .variant, .field 0]⟩)) 9 (.ptr ⟨D, []⟩)) 7 (.ptr ⟨D, []⟩)) 8 (.u (BitVec.ofNat 64 xs.length))) 6 (.fat D (BitVec.ofNat 64 xs.length))) 11 (.fat D (BitVec.ofNat 64 xs.length))) 15 (.fat D (BitVec.ofNat 64 xs.length))) 14 (.ptr ⟨D, []⟩)) 10 (.ptr ⟨D, []⟩)) 13 (.ptr ⟨D, []⟩)) 12 (.ptr ⟨D + 8 * xs.length, []⟩)) 17 (.ptr ⟨D + 8 * xs.length, []⟩)) 26 (.ptr ⟨D + 8 * xs.length, []⟩)) 16 (.b false)) with hLB3_def
    have hblk3 : findMBlock 3 FU.blocks = some (MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6)) := by rfl
    have hneAddr : D ≠ D + 8 * xs.length := by omega
    have hneP : (⟨D, []⟩ : PRef) ≠ ⟨D + 8 * xs.length, []⟩ := by
      intro hcon
      exact hneAddr (congrArg PRef.baseAddr hcon)
    have hstm3 : evalStmts (initMem T D (some xs)) [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] locsB0 initUw = .sOk locsB3 initUw := by
      rw [hLB3_def, hLB0_def]
      simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
              getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal, hmT, hlenW, hneP, hneAddr]
    have hl16 : lookupL locsB3 16 = some (.b false) := by
      rw [hLB3_def]; simp [lookupL, setLocal]
    have hblk7 : findMBlock 7 FU.blocks = some (MBlock.mk 7 false [(.assign 0 (.constN 0)), (.assign 18 (.constN 0)), (.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 28 (.cast .transmute (.readP ⟨17, []⟩)))] (.call .ctPtrOffset [(.readP ⟨28, []⟩), (.readP ⟨27, []⟩)] 19 11 .uUnreachable)) := by rfl
    set locsB7 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal locsB3 0 (.u (0#64 : W))) 18 (.u (0#64 : W))) 27 (.ptr ⟨D, []⟩)) 28 (.ptr ⟨D + 8 * xs.length, []⟩)) with hLB7_def
    have hstm7 : evalStmts (initMem T D (some xs)) [(.assign 0 (.constN 0)), (.assign 18 (.constN 0)), (.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 28 (.cast .transmute (.readP ⟨17, []⟩)))] locsB3 initUw = .sOk locsB7 initUw := by
      rw [hLB7_def, hLB3_def]
      simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
              getField, nthOpt, projVariant, addPath, lookupL, setLocal, triMVal, vecMVal]
    have hargsPt : evalRList (initMem T D (some xs)) locsB7 [(.readP ⟨28, []⟩), (.readP ⟨27, []⟩)] =
        some [.ptr ⟨D + 8 * xs.length, []⟩, .ptr ⟨D, []⟩] := by
      rw [hLB7_def]
      simp [evalRList, evalR, readPlace, goPlace, lookupL, setLocal, hLB3_def]
    have hdiv : ((D + 8 * xs.length) - D) / 8 = xs.length := by omega
    have hl19Pt : lookupL (setLocal locsB7 19 (.u (BitVec.ofNat 64 (((D + 8 * xs.length) - D) / 8)))) 19 = some (.u (BitVec.ofNat 64 xs.length)) := by
      simp [lookupL, setLocal, hdiv]
    have hl13Pt : lookupL (setLocal locsB7 19 (.u (BitVec.ofNat 64 (((D + 8 * xs.length) - D) / 8)))) 13 = some (.ptr ⟨D, []⟩) := by
      rw [hLB7_def, hLB3_def]
      simp [lookupL, setLocal]
    have hl0Pt : lookupL (setLocal locsB7 19 (.u (BitVec.ofNat 64 (((D + 8 * xs.length) - D) / 8)))) 0 = some (.u (0#64 : W)) := by
      rw [hLB7_def]
      simp [lookupL, setLocal]
    have hl18Pt : lookupL (setLocal locsB7 19 (.u (BitVec.ofNat 64 (((D + 8 * xs.length) - D) / 8)))) 18 = some (.u (0#64 : W)) := by
      rw [hLB7_def]
      simp [lookupL, setLocal]
    have hloop := fu_loop T D hTD xs hbound hsum initUw xs [] (setLocal locsB7 19 (.u (BitVec.ofNat 64 (((D + 8 * xs.length) - D) / 8)))) 0#64 0#64
      (1000 * (xs.length + 1) + 10000) (by simp) (by intro hcon; rw [hcon] at hpos; simp at hpos) hl13Pt hl19Pt hl0Pt hl18Pt (by decide) (by decide) (by omega)
    have hblk11 : findMBlock 11 FU.blocks = some (MBlock.mk 11 false [] (.goto 8)) := by rfl
    have hg11 : evalBlocks [FU] (1000 * (xs.length + 1) + 10100) FU (initMem T D (some xs)) (setLocal locsB7 19 (.u (BitVec.ofNat 64 (((D + 8 * xs.length) - D) / 8)))) 11 initUw = .ok (.u (foldPopSum 0#64 xs)) := by
      exact (blk_goto (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := (setLocal locsB7 19 (.u (BitVec.ofNat 64 (((D + 8 * xs.length) - D) / 8))))) (l1 := (setLocal locsB7 19 (.u (BitVec.ofNat 64 (((D + 8 * xs.length) - D) / 8))))) (cur := 11) (blk := (MBlock.mk 11 false [] (.goto 8))) (t := 8) (out := (.u (foldPopSum 0#64 xs) : MVal)) (hblk := hblk11) (hstm := (by simp [evalStmts])) (hterm := rfl) (hnext := hloop)) (1000 * (xs.length + 1) + 10100) (by omega)
    have hc7 : evalBlocks [FU] (1000 * (xs.length + 1) + 10200) FU (initMem T D (some xs)) locsB3 7 initUw = .ok (.u (foldPopSum 0#64 xs)) := by
      exact (blk_call_ptroff (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB3) (l1 := locsB7) (cur := 7) (blk := (MBlock.mk 7 false [(.assign 0 (.constN 0)), (.assign 18 (.constN 0)), (.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 28 (.cast .transmute (.readP ⟨17, []⟩)))] (.call .ctPtrOffset [(.readP ⟨28, []⟩), (.readP ⟨27, []⟩)] 19 11 .uUnreachable))) (args := [RVal.readP ⟨28, []⟩, RVal.readP ⟨27, []⟩]) (dest := 19) (target := 11) (uwT := UTarget.uUnreachable) (ra := ⟨D + 8 * xs.length, []⟩) (rb := ⟨D, []⟩) (out := (.u (foldPopSum 0#64 xs) : MVal)) (hblk := hblk7) (hstm := hstm7) (hterm := rfl) (hargs := hargsPt) (hle := by simp) (hnext := hg11)) (1000 * (xs.length + 1) + 10200) (by omega)
    have hsw3 : evalBlocks [FU] (1000 * (xs.length + 1) + 10300) FU (initMem T D (some xs)) locsB0 3 initUw = .ok (.u (foldPopSum 0#64 xs)) := by
      exact (blk_switch (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := locsB0) (l1 := locsB3) (cur := 3) (blk := (MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6))) (e := RVal.readP ⟨16, []⟩) (cases := [(0, 7)]) (oth := 6) (v1 := MVal.b false) (tg := 0) (target := 7) (out := (.u (foldPopSum 0#64 xs) : MVal)) (hblk := hblk3) (hstm := hstm3) (hterm := rfl) (he := (by simp [evalR, readPlace, goPlace, lookupL, hl16])) (htg := by rfl) (htarget := by decide) (hnext := hc7)) (1000 * (xs.length + 1) + 10300) (by omega)
    have hsw0 : evalBlocks [FU] fuel FU (initMem T D (some xs)) [(1, .ptr ⟨T, []⟩)] 0 initUw = .ok (.u (foldPopSum 0#64 xs)) := by
      exact (blk_switch (prog := [FU]) (fn := FU) (mem := (initMem T D (some xs))) (locs := [(1, .ptr ⟨T, []⟩)]) (l1 := locsB0) (cur := 0) (blk := (MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1))) (e := RVal.readP ⟨3, []⟩) (cases := [(0, 2), (1, 3)]) (oth := 1) (v1 := MVal.u 1#64) (tg := 1) (target := 3) (out := (.u (foldPopSum 0#64 xs) : MVal)) (hblk := hblk0) (hstm := hstm0) (hterm := rfl) (he := (by simp [evalR, readPlace, goPlace, lookupL, hl3B0])) (htg := by rfl) (htarget := by decide) (hnext := hsw3)) (fuel) (by omega)
    exact hsw0

theorem spec_fu (T D : Nat) (hTD : T < D) (uo : Option (List W))
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (hsum : natPopOpt uo < 18446744073709551616)
    (fuel : Nat) (hf : 1000 * (uLenW uo + 1) + 20000 ≤ fuel) :
    evalFn [FU] fuel 1000 (initMem T D uo) [.ptr ⟨T, []⟩] = .ok (.u (uSumW uo)) := by
  rw [evalFn]
  have hfn : findMFunc 1000 [FU] = some FU := by rfl
  have hloc : initLocals FU [.ptr ⟨T, []⟩] = some [(1, .ptr ⟨T, []⟩)] := by rfl
  simp only [hfn, hloc]
  have hentry : FU.entry = 0 := by rfl
  rw [hentry]
  cases uo with
  | none =>
      have hmT : lookupL (initMem T D none) T = some (triMVal D none) :=
        lookupL_initMem_tri T D none
      have hblk0 : findMBlock 0 FU.blocks = some (MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1)) := by rfl
      set locsB0 : List (Nat × MVal) := setLocal [(1, .ptr ⟨T, []⟩)] 3 (.u 0#64) with hLB0_def
      have hstm0 : evalStmts (initMem T D none) [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] [(1, .ptr ⟨T, []⟩)] initUw = .sOk locsB0 initUw := by
        rw [hLB0_def]
        simp [evalStmts, evalR, readPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, lookupL, setLocal, triMVal, hmT]
      have hl3B0 : lookupL locsB0 3 = some (.u 0#64) := by
        rw [hLB0_def]; simp [lookupL, setLocal]
      have hblk2 : findMBlock 2 FU.blocks = some (MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4)) := by rfl
      have hblk4 : findMBlock 4 FU.blocks = some (MBlock.mk 4 false [] .ret) := by rfl
      set locsB2 : List (Nat × MVal) := setLocal locsB0 0 (.u 0#64) with hLB2_def
      have hstm2 : evalStmts (initMem T D none) [(.assign 0 (.constN 0))] locsB0 initUw = .sOk locsB2 initUw := by
        rw [hLB2_def]
        simp [evalStmts, evalR, lookupL, setLocal]
      have hl0B2 : lookupL locsB2 0 = some (.u (0#64 : W)) := by
        rw [hLB2_def]; simp [lookupL, setLocal]
      have hret4 : evalBlocks [FU] 1 FU (initMem T D none) locsB2 4 initUw = .ok (.u (0#64 : W)) := by
        exact (blk_ret (prog := [FU]) (fn := FU) (mem := initMem T D none) (locs := locsB2) (l1 := locsB2) (cur := 4) (blk := (MBlock.mk 4 false [] .ret)) (v := (.u (0#64) : MVal)) (hblk := hblk4) (hstm := (by simp [evalStmts])) (hterm := rfl) (hv := hl0B2)) (1) (by omega)
      have hg2 : evalBlocks [FU] 8 FU (initMem T D none) locsB0 2 initUw = .ok (.u (0#64 : W)) := by
        exact (blk_goto (prog := [FU]) (fn := FU) (mem := initMem T D none) (locs := locsB0) (l1 := locsB2) (cur := 2) (blk := (MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4))) (t := 4) (out := (.u (0#64) : MVal)) (hblk := hblk2) (hstm := hstm2) (hterm := rfl) (hnext := hret4)) (8) (by omega)
      have hsw0 : evalBlocks [FU] fuel FU (initMem T D none) [(1, .ptr ⟨T, []⟩)] 0 initUw = .ok (.u (0#64 : W)) := by
        exact (blk_switch (prog := [FU]) (fn := FU) (mem := initMem T D none) (locs := [(1, .ptr ⟨T, []⟩)]) (l1 := locsB0) (cur := 0) (blk := (MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1))) (e := RVal.readP ⟨3, []⟩) (cases := [(0, 2), (1, 3)]) (oth := 1) (v1 := MVal.u 0#64) (tg := 0) (target := 2) (out := (.u (0#64) : MVal)) (hblk := hblk0) (hstm := hstm0) (hterm := rfl) (he := (by simp [evalR, readPlace, goPlace, lookupL, hl3B0])) (htg := by rfl) (htarget := by decide) (hnext := hg2)) (fuel) (by omega)
      simpa [uSumW, initUw] using hsw0
  | some xs =>
      have hbx : xs.length ≤ 1152921504606846975 := hbound xs rfl
      have hsumX : natPopList xs < 18446744073709551616 := by simpa [natPopOpt] using hsum
      have hfs := spec_fu_some T D hTD xs hbx hsumX fuel (by simp only [uLenW] at hf; omega)
      simpa [uSumW, initUw] using hfs

end MirFull
