import MirAllocDualStmtsB2

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def outcomeState (o : Outcome) : MState :=
  match o with
  | .ok _ s => s
  | .panicked _ _ _ s => s
  | .ub _ s => s
  | .terminated _ s => s
  | .outOfBudget s => s

def dualEvalBlocks (prog : List Func) (fuel : Nat) (fn : Func)
    (locs : List (Nat × MVal)) (s : MState) (cur : Nat) (uw : UwState) (acc : SAcc) : Outcome × SAcc :=
  match fuel with
  | 0 => (.outOfBudget s, acc)
  | k + 1 =>
      match findMBlock cur fn.blocks with
      | none => (.ub UB_BADVAL s, acc)
      | some blk =>
          match dualEvalStmts blk.stmts locs s uw acc with
          | (sr, accS) =>
              match sr with
              | .sUb c s' => (.ub c s', accS)
              | .sOk l1 s1 uw1 =>
                  match blk.term with
                  | .ret =>
                      match lookupL l1 0 with
                      | some v => (.ok v s1, accS)
                      | none => (.ub UB_BADVAL s1, accS)
                  | .goto t => dualEvalBlocks prog k fn l1 s1 t uw1 accS
                  | .unreachable => (.ub UB_UNREACH s1, accS)
                  | .resume => (.panicked uw1.code uw1.cblocks uw1.drops s1, accS)
                  | .switchInt e cases oth =>
                      match evalR s1 l1 e with
                      | some v =>
                          match switchTagOf v with
                          | some tg => dualEvalBlocks prog k fn l1 s1 (switchTarget tg cases oth) uw1 accS
                          | none => (.ub UB_BADVAL s1, accS)
                      | none => (.ub UB_BADVAL s1, accS)
                  | .assertTerm e succ uwT =>
                      match evalR s1 l1 e with
                      | some (.b true) => dualEvalBlocks prog k fn l1 s1 succ uw1 accS
                      | some (.b false) =>
                          let pc := PC_ASSERT_BASE + cur
                          match uwT with
                          | .uContinue => (.panicked pc uw1.cblocks uw1.drops s1, accS)
                          | .uUnreachable => (.ub (UB_UNWIND_UNREACH_BASE + pc) s1, accS)
                          | .uTerminate => (.terminated (PC_TERM_BASE + pc) s1, accS)
                          | .uBlock lbl =>
                              dualEvalBlocks prog k fn l1 s1 lbl
                                { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } accS
                      | _ => (.ub UB_BADVAL s1, accS)
                  | .dropT dk p target _uwT =>
                      match doDrop s1 l1 dk p with
                      | .dOk l' s' =>
                          dualEvalBlocks prog k fn l' s' target { uw1 with drops := uw1.drops ++ [p.slot] } (dualDoDrop s1 l1 dk p accS).2
                      | .dUb c s' => (.ub c s', (dualDoDrop s1 l1 dk p accS).2)
                  | .callA ck args dest targetOpt uwT =>
                      match evalRList s1 l1 args with
                      | none => (.ub UB_BADVAL s1, accS)
                      | some vals =>
                          match ck with
                          | .ctFuncA cfid =>
                              match findMFunc cfid prog with
                              | none => (.ub UB_BADVAL s1, accS)
                              | some cfn =>
                                  match initLocals cfn vals with
                                  | none => (.ub UB_BADVAL s1, accS)
                                  | some clocs =>
                                      match dualEvalBlocks prog k cfn clocs s1 cfn.entry initUw accS with
                                      | (cOut, accC) =>
                                          match cOut with
                                          | .ok rv s2 =>
                                              match targetOpt with
                                              | some t => dualEvalBlocks prog k fn (setLocal l1 dest rv) s2 t uw1 accC
                                              | none => (.ub UB_BADVAL s2, accC)
                                          | .ub c s2 => (.ub c s2, accC)
                                          | .outOfBudget s2 => (.outOfBudget s2, accC)
                                          | .terminated c s2 => (.terminated c s2, accC)
                                          | .panicked pc cb ds s2 =>
                                              match uwT with
                                              | .uContinue => (.panicked pc cb ds s2, accC)
                                              | .uUnreachable => (.ub (UB_UNWIND_UNREACH_BASE + pc) s2, accC)
                                              | .uTerminate => (.terminated (PC_TERM_BASE + pc) s2, accC)
                                              | .uBlock lbl =>
                                                  dualEvalBlocks prog k fn l1 s2 lbl
                                                    { code := pc, cblocks := cb ++ [lbl], drops := ds } accC
                          | _ =>
                              match evalNonFnCall ck vals l1 s1 with
                              | .cOk rv locs2 s2 =>
                                  match targetOpt with
                                  | some t => dualEvalBlocks prog k fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall ck vals l1 s1 accS).2
                                  | none => (.ub UB_BADVAL s2, (dualEvalNonFnCall ck vals l1 s1 accS).2)
                              | .cUb c s2 => (.ub c s2, (dualEvalNonFnCall ck vals l1 s1 accS).2)
                              | .cTerm c s2 => (.terminated c s2, (dualEvalNonFnCall ck vals l1 s1 accS).2)
                              | .cPan pc cbs drops s2 =>
                                  match uwT with
                                  | .uContinue => (.panicked pc cbs drops s2, (dualEvalNonFnCall ck vals l1 s1 accS).2)
                                  | .uUnreachable => (.ub (UB_UNWIND_UNREACH_BASE + pc) s2, (dualEvalNonFnCall ck vals l1 s1 accS).2)
                                  | .uTerminate => (.terminated (PC_TERM_BASE + pc) s2, (dualEvalNonFnCall ck vals l1 s1 accS).2)
                                  | .uBlock lbl =>
                                      dualEvalBlocks prog k fn l1 s2 lbl
                                        { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall ck vals l1 s1 accS).2

theorem dualEvalBlocks_sr (prog : List Func) (fuel : Nat) :
    ∀ (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat) (uw : UwState) (acc : SAcc),
      (dualEvalBlocks prog fuel fn locs s cur uw acc).1 = evalBlocks prog fuel fn locs s cur uw := by
  induction fuel with
  | zero => intro fn locs s cur uw acc; rfl
  | succ k ih =>
      intro fn locs s cur uw acc
      cases hblk : findMBlock cur fn.blocks with
      | none => simp [dualEvalBlocks, evalBlocks, hblk]
      | some blk =>
          cases hds : dualEvalStmts blk.stmts locs s uw acc with
          | mk sr accS =>
              have hsr : evalStmts blk.stmts locs s uw = sr := by
                have h1 := dualEvalStmts_sr blk.stmts locs s uw acc
                rw [hds] at h1
                exact h1.symm
              cases sr with
              | sUb c s1 =>
                  simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr]
              | sOk l1 s1 uw1 =>
                  cases ht : blk.term with
                  | ret =>
                      cases hlk : lookupL l1 0 with
                      | some v => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, hlk]
                      | none => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, hlk]
                  | goto t =>
                      have hI := ih fn l1 s1 t uw1 accS
                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, hI]
                  | unreachable => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht]
                  | resume => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht]
                  | switchInt e cases oth =>
                      cases her : evalR s1 l1 e with
                      | none => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, her]
                      | some v =>
                          cases htg : switchTagOf v with
                          | none => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, her, htg]
                          | some tg =>
                              have hI := ih fn l1 s1 (switchTarget tg cases oth) uw1 accS
                              simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, her, htg, hI]
                  | assertTerm e succ uwT =>
                      cases her : evalR s1 l1 e with
                      | none => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, her]
                      | some v =>
                          cases v with
                          | b bv =>
                              cases bv with
                              | true =>
                                  have hI := ih fn l1 s1 succ uw1 accS
                                  simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, her, hI]
                              | false =>
                                  cases uwT with
                                  | uContinue => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, her]
                                  | uUnreachable => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, her]
                                  | uTerminate => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, her]
                                  | uBlock lbl =>
                                      have hI := ih fn l1 s1 lbl { code := PC_ASSERT_BASE + cur, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } accS
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, her, hI]
                          | _ => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, her]
                  | dropT dk p target uwT =>
                      cases hdd : doDrop s1 l1 dk p with
                      | dOk l' s' =>
                          have hI := ih fn l' s' target { uw1 with drops := uw1.drops ++ [p.slot] } (dualDoDrop s1 l1 dk p accS).2
                          simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, hdd, hI]
                      | dUb c s' => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, hdd]
                  | callA ck args dest targetOpt uwT =>
                      cases har : evalRList s1 l1 args with
                      | none => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har]
                      | some vals =>
                          cases ck with
                          | ctFuncA cfid =>
                              cases hfm : findMFunc cfid prog with
                              | none => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm]
                              | some cfn =>
                                  cases hil : initLocals cfn vals with
                                  | none => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm, hil]
                                  | some clocs =>
                                      cases hinner : dualEvalBlocks prog k cfn clocs s1 cfn.entry initUw accS with
                                      | mk cOut accC =>
                                          have hIc := ih cfn clocs s1 cfn.entry initUw accS
                                          rw [hinner] at hIc
                                          have hIc' : cOut = evalBlocks prog k cfn clocs s1 cfn.entry initUw := hIc
                                          rw [hIc'] at hIc
                                          cases cOut with
                                          | ok rv s2 =>
                                              have hIc2 : evalBlocks prog k cfn clocs s1 cfn.entry initUw = .ok rv s2 := hIc'.symm
                                              cases hto : targetOpt with
                                              | some t =>
                                                  have hIt := ih fn (setLocal l1 dest rv) s2 t uw1 accC
                                                  simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm, hil, hinner, hIc2, hto, hIt]
                                              | none => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm, hil, hinner, hIc2, hto]
                                          | ub c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm, hil, hinner, hIc'.symm]
                                          | outOfBudget s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm, hil, hinner, hIc'.symm]
                                          | terminated c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm, hil, hinner, hIc'.symm]
                                          | panicked pc cb ds s2 =>
                                              have hIc2 : evalBlocks prog k cfn clocs s1 cfn.entry initUw = .panicked pc cb ds s2 := hIc'.symm
                                              cases uwT with
                                              | uContinue => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm, hil, hinner, hIc2]
                                              | uUnreachable => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm, hil, hinner, hIc2]
                                              | uTerminate => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm, hil, hinner, hIc2]
                                              | uBlock lbl =>
                                                  have hIt := ih fn l1 s2 lbl { code := pc, cblocks := cb ++ [lbl], drops := ds } accC
                                                  simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hfm, hil, hinner, hIc2, hIt]
                          | ctRustAlloc =>
                              cases hcr : evalNonFnCall CallKindA.ctRustAlloc vals l1 s1 with
                              | cOk rv locs2 s2 =>
                                  cases hto : targetOpt with
                                  | some t =>
                                      have hIt := ih fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall CallKindA.ctRustAlloc vals l1 s1 accS).2
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hto, hIt]
                                  | none =>
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hto]
                              | cUb c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                              | cTerm c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                              | cPan pc cbs drops s2 =>
                                  cases uwT with
                                  | uContinue => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uUnreachable => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uTerminate => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uBlock lbl =>
                                      have hIt := ih fn l1 s2 lbl { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall CallKindA.ctRustAlloc vals l1 s1 accS).2
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hIt]
                          | ctNoAllocShim =>
                              cases hcr : evalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 with
                              | cOk rv locs2 s2 =>
                                  cases hto : targetOpt with
                                  | some t =>
                                      have hIt := ih fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 accS).2
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hto, hIt]
                                  | none =>
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hto]
                              | cUb c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                              | cTerm c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                              | cPan pc cbs drops s2 =>
                                  cases uwT with
                                  | uContinue => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uUnreachable => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uTerminate => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uBlock lbl =>
                                      have hIt := ih fn l1 s2 lbl { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 accS).2
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hIt]
                          | ctGrowOne =>
                              cases hcr : evalNonFnCall CallKindA.ctGrowOne vals l1 s1 with
                              | cOk rv locs2 s2 =>
                                  cases hto : targetOpt with
                                  | some t =>
                                      have hIt := ih fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall CallKindA.ctGrowOne vals l1 s1 accS).2
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hto, hIt]
                                  | none =>
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hto]
                              | cUb c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                              | cTerm c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                              | cPan pc cbs drops s2 =>
                                  cases uwT with
                                  | uContinue => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uUnreachable => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uTerminate => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uBlock lbl =>
                                      have hIt := ih fn l1 s2 lbl { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall CallKindA.ctGrowOne vals l1 s1 accS).2
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hIt]
                          | ctHandleError =>
                              cases hcr : evalNonFnCall CallKindA.ctHandleError vals l1 s1 with
                              | cOk rv locs2 s2 =>
                                  cases hto : targetOpt with
                                  | some t =>
                                      have hIt := ih fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall CallKindA.ctHandleError vals l1 s1 accS).2
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hto, hIt]
                                  | none =>
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hto]
                              | cUb c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                              | cTerm c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                              | cPan pc cbs drops s2 =>
                                  cases uwT with
                                  | uContinue => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uUnreachable => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uTerminate => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uBlock lbl =>
                                      have hIt := ih fn l1 s2 lbl { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall CallKindA.ctHandleError vals l1 s1 accS).2
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hIt]
                          | ctColdPath =>
                              cases hcr : evalNonFnCall CallKindA.ctColdPath vals l1 s1 with
                              | cOk rv locs2 s2 =>
                                  cases hto : targetOpt with
                                  | some t =>
                                      have hIt := ih fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall CallKindA.ctColdPath vals l1 s1 accS).2
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hto, hIt]
                                  | none =>
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hto]
                              | cUb c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                              | cTerm c s2 => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                              | cPan pc cbs drops s2 =>
                                  cases uwT with
                                  | uContinue => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uUnreachable => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uTerminate => simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr]
                                  | uBlock lbl =>
                                      have hIt := ih fn l1 s2 lbl { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall CallKindA.ctColdPath vals l1 s1 accS).2
                                      simp [dualEvalBlocks, evalBlocks, hblk, hds, hsr, ht, har, hcr, hIt]
theorem dualEvalBlocks_inv (prog : List Func) (fuel : Nat) :
    ∀ (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat) (uw : UwState) (acc : SAcc) (c0 : List (Nat × List StdChain.SVal)),
      accInv acc s c0 → accInv (dualEvalBlocks prog fuel fn locs s cur uw acc).2 (outcomeState (dualEvalBlocks prog fuel fn locs s cur uw acc).1) c0 := by
  induction fuel with
  | zero => intro fn locs s cur uw acc c0 hinv; exact hinv
  | succ k ih =>
      intro fn locs s cur uw acc c0 hinv
      cases hblk : findMBlock cur fn.blocks with
      | none =>
          simpa [dualEvalBlocks, outcomeState, hblk] using hinv
      | some blk =>
          have hdiS := dualEvalStmts_inv (stmts := blk.stmts) (locs := locs) (s := s) (uw := uw) (acc := acc) (c0 := c0) hinv
          cases hds : dualEvalStmts blk.stmts locs s uw acc with
          | mk sr accS =>
              have hinvS : accInv accS (stResState sr) c0 := by
                simpa [hds] using hdiS
              have hsr : evalStmts blk.stmts locs s uw = sr := by
                have h1 := dualEvalStmts_sr blk.stmts locs s uw acc
                rw [hds] at h1
                exact h1.symm
              cases sr with
              | sUb c s1 =>
                  have hinvS' : accInv accS s1 c0 := hinvS
                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr] using hinvS'
              | sOk l1 s1 uw1 =>
                  have hinvS' : accInv accS s1 c0 := hinvS
                  cases ht : blk.term with
                  | ret =>
                      cases hlk : lookupL l1 0 with
                      | some v => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, hlk] using hinvS'
                      | none => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, hlk] using hinvS'
                  | goto t =>
                      have hI := ih fn l1 s1 t uw1 accS c0 hinvS'
                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, hI] using hI
                  | unreachable => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht] using hinvS'
                  | resume => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht] using hinvS'
                  | switchInt e cases oth =>
                      cases her : evalR s1 l1 e with
                      | none => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, her] using hinvS'
                      | some v =>
                          cases htg : switchTagOf v with
                          | none => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, her, htg] using hinvS'
                          | some tg =>
                              have hI := ih fn l1 s1 (switchTarget tg cases oth) uw1 accS c0 hinvS'
                              simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, her, htg] using hI
                  | assertTerm e succ uwT =>
                      cases her : evalR s1 l1 e with
                      | none => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, her] using hinvS'
                      | some v =>
                          cases v with
                          | b bv =>
                              cases bv with
                              | true =>
                                  have hI := ih fn l1 s1 succ uw1 accS c0 hinvS'
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, her] using hI
                              | false =>
                                  cases uwT with
                                  | uContinue => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, her] using hinvS'
                                  | uUnreachable => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, her] using hinvS'
                                  | uTerminate => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, her] using hinvS'
                                  | uBlock lbl =>
                                      have hI := ih fn l1 s1 lbl { code := PC_ASSERT_BASE + cur, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } accS c0 hinvS'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, her] using hI
                          | _ => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, her] using hinvS'
                  | dropT dk p target uwT =>
                      have hdi := dualDoDrop_inv (s := s1) (locs := l1) (dk := dk) (p := p) (acc := accS) (c0 := c0) hinvS'
                      have hdi' : accInv (dualDoDrop s1 l1 dk p accS).2 (dropResState (doDrop s1 l1 dk p)) c0 := hdi
                      cases hdd : doDrop s1 l1 dk p with
                      | dOk l' s' =>
                          rw [hdd] at hdi'
                          have hdi'' : accInv (dualDoDrop s1 l1 dk p accS).2 s' c0 := hdi'
                          have hI := ih fn l' s' target { uw1 with drops := uw1.drops ++ [p.slot] } (dualDoDrop s1 l1 dk p accS).2 c0 hdi''
                          simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, hdd] using hI
                      | dUb c s' =>
                          rw [hdd] at hdi'
                          have hdi'' : accInv (dualDoDrop s1 l1 dk p accS).2 s' c0 := hdi'
                          simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, hdd] using hdi''
                  | callA ck args dest targetOpt uwT =>
                      cases har : evalRList s1 l1 args with
                      | none => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har] using hinvS'
                      | some vals =>
                          cases ck with
                          | ctFuncA cfid =>
                              cases hfm : findMFunc cfid prog with
                              | none => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm] using hinvS'
                              | some cfn =>
                                  cases hil : initLocals cfn vals with
                                  | none => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm, hil] using hinvS'
                                  | some clocs =>
                                      have hii0 := ih cfn clocs s1 cfn.entry initUw accS c0 hinvS'
                                      cases hinner : dualEvalBlocks prog k cfn clocs s1 cfn.entry initUw accS with
                                      | mk cOut accC =>
                                          have hii : accInv accC (outcomeState cOut) c0 := by
                                            simpa [hinner] using hii0
                                          cases cOut with
                                          | ok rv s2 =>
                                              have hinvC : accInv accC s2 c0 := hii
                                              cases hto : targetOpt with
                                              | some t =>
                                                  have hIt := ih fn (setLocal l1 dest rv) s2 t uw1 accC c0 hinvC
                                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm, hil, hinner, hto] using hIt
                                              | none =>
                                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm, hil, hinner, hto] using hinvC
                                          | ub c s2 =>
                                              have hinvC : accInv accC s2 c0 := hii
                                              simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm, hil, hinner] using hinvC
                                          | outOfBudget s2 =>
                                              have hinvC : accInv accC s2 c0 := hii
                                              simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm, hil, hinner] using hinvC
                                          | terminated c s2 =>
                                              have hinvC : accInv accC s2 c0 := hii
                                              simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm, hil, hinner] using hinvC
                                          | panicked pc cb ds s2 =>
                                              have hinvC : accInv accC s2 c0 := hii
                                              cases uwT with
                                              | uContinue => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm, hil, hinner] using hinvC
                                              | uUnreachable => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm, hil, hinner] using hinvC
                                              | uTerminate => simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm, hil, hinner] using hinvC
                                              | uBlock lbl =>
                                                  have hIt := ih fn l1 s2 lbl { code := pc, cblocks := cb ++ [lbl], drops := ds } accC c0 hinvC
                                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hfm, hil, hinner] using hIt
                          | ctRustAlloc =>
                              have hnc0 := dualEvalNonFnCall_inv (ck := CallKindA.ctRustAlloc) (vals := vals) (locs := l1) (s := s1) (acc := accS) (c0 := c0) hinvS'
                              have hnc : accInv (dualEvalNonFnCall CallKindA.ctRustAlloc vals l1 s1 accS).2 (callResState (evalNonFnCall CallKindA.ctRustAlloc vals l1 s1)) c0 := hnc0
                              cases hcr : evalNonFnCall CallKindA.ctRustAlloc vals l1 s1 with
                              | cOk rv locs2 s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctRustAlloc vals l1 s1 accS).2 s2 c0 := hnc
                                  cases hto : targetOpt with
                                  | some t =>
                                      have hIt := ih fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall CallKindA.ctRustAlloc vals l1 s1 accS).2 c0 hnc'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hto] using hIt
                                  | none =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hto] using hnc'
                              | cUb c s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctRustAlloc vals l1 s1 accS).2 s2 c0 := hnc
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                              | cTerm c s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctRustAlloc vals l1 s1 accS).2 s2 c0 := hnc
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                              | cPan pc cbs drops s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctRustAlloc vals l1 s1 accS).2 s2 c0 := hnc
                                  cases uwT with
                                  | uContinue =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uUnreachable =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uTerminate =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uBlock lbl =>
                                      have hIt := ih fn l1 s2 lbl { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall CallKindA.ctRustAlloc vals l1 s1 accS).2 c0 hnc'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hIt] using hIt
                          | ctNoAllocShim =>
                              have hnc0 := dualEvalNonFnCall_inv (ck := CallKindA.ctNoAllocShim) (vals := vals) (locs := l1) (s := s1) (acc := accS) (c0 := c0) hinvS'
                              have hnc : accInv (dualEvalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 accS).2 (callResState (evalNonFnCall CallKindA.ctNoAllocShim vals l1 s1)) c0 := hnc0
                              cases hcr : evalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 with
                              | cOk rv locs2 s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 accS).2 s2 c0 := hnc
                                  cases hto : targetOpt with
                                  | some t =>
                                      have hIt := ih fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 accS).2 c0 hnc'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hto] using hIt
                                  | none =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hto] using hnc'
                              | cUb c s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 accS).2 s2 c0 := hnc
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                              | cTerm c s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 accS).2 s2 c0 := hnc
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                              | cPan pc cbs drops s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 accS).2 s2 c0 := hnc
                                  cases uwT with
                                  | uContinue =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uUnreachable =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uTerminate =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uBlock lbl =>
                                      have hIt := ih fn l1 s2 lbl { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall CallKindA.ctNoAllocShim vals l1 s1 accS).2 c0 hnc'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hIt] using hIt
                          | ctGrowOne =>
                              have hnc0 := dualEvalNonFnCall_inv (ck := CallKindA.ctGrowOne) (vals := vals) (locs := l1) (s := s1) (acc := accS) (c0 := c0) hinvS'
                              have hnc : accInv (dualEvalNonFnCall CallKindA.ctGrowOne vals l1 s1 accS).2 (callResState (evalNonFnCall CallKindA.ctGrowOne vals l1 s1)) c0 := hnc0
                              cases hcr : evalNonFnCall CallKindA.ctGrowOne vals l1 s1 with
                              | cOk rv locs2 s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctGrowOne vals l1 s1 accS).2 s2 c0 := hnc
                                  cases hto : targetOpt with
                                  | some t =>
                                      have hIt := ih fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall CallKindA.ctGrowOne vals l1 s1 accS).2 c0 hnc'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hto] using hIt
                                  | none =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hto] using hnc'
                              | cUb c s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctGrowOne vals l1 s1 accS).2 s2 c0 := hnc
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                              | cTerm c s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctGrowOne vals l1 s1 accS).2 s2 c0 := hnc
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                              | cPan pc cbs drops s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctGrowOne vals l1 s1 accS).2 s2 c0 := hnc
                                  cases uwT with
                                  | uContinue =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uUnreachable =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uTerminate =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uBlock lbl =>
                                      have hIt := ih fn l1 s2 lbl { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall CallKindA.ctGrowOne vals l1 s1 accS).2 c0 hnc'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hIt] using hIt
                          | ctHandleError =>
                              have hnc0 := dualEvalNonFnCall_inv (ck := CallKindA.ctHandleError) (vals := vals) (locs := l1) (s := s1) (acc := accS) (c0 := c0) hinvS'
                              have hnc : accInv (dualEvalNonFnCall CallKindA.ctHandleError vals l1 s1 accS).2 (callResState (evalNonFnCall CallKindA.ctHandleError vals l1 s1)) c0 := hnc0
                              cases hcr : evalNonFnCall CallKindA.ctHandleError vals l1 s1 with
                              | cOk rv locs2 s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctHandleError vals l1 s1 accS).2 s2 c0 := hnc
                                  cases hto : targetOpt with
                                  | some t =>
                                      have hIt := ih fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall CallKindA.ctHandleError vals l1 s1 accS).2 c0 hnc'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hto] using hIt
                                  | none =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hto] using hnc'
                              | cUb c s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctHandleError vals l1 s1 accS).2 s2 c0 := hnc
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                              | cTerm c s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctHandleError vals l1 s1 accS).2 s2 c0 := hnc
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                              | cPan pc cbs drops s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctHandleError vals l1 s1 accS).2 s2 c0 := hnc
                                  cases uwT with
                                  | uContinue =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uUnreachable =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uTerminate =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uBlock lbl =>
                                      have hIt := ih fn l1 s2 lbl { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall CallKindA.ctHandleError vals l1 s1 accS).2 c0 hnc'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hIt] using hIt
                          | ctColdPath =>
                              have hnc0 := dualEvalNonFnCall_inv (ck := CallKindA.ctColdPath) (vals := vals) (locs := l1) (s := s1) (acc := accS) (c0 := c0) hinvS'
                              have hnc : accInv (dualEvalNonFnCall CallKindA.ctColdPath vals l1 s1 accS).2 (callResState (evalNonFnCall CallKindA.ctColdPath vals l1 s1)) c0 := hnc0
                              cases hcr : evalNonFnCall CallKindA.ctColdPath vals l1 s1 with
                              | cOk rv locs2 s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctColdPath vals l1 s1 accS).2 s2 c0 := hnc
                                  cases hto : targetOpt with
                                  | some t =>
                                      have hIt := ih fn (setLocal locs2 dest rv) s2 t uw1 (dualEvalNonFnCall CallKindA.ctColdPath vals l1 s1 accS).2 c0 hnc'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hto] using hIt
                                  | none =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hto] using hnc'
                              | cUb c s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctColdPath vals l1 s1 accS).2 s2 c0 := hnc
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                              | cTerm c s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctColdPath vals l1 s1 accS).2 s2 c0 := hnc
                                  simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                              | cPan pc cbs drops s2 =>
                                  rw [hcr] at hnc
                                  have hnc' : accInv (dualEvalNonFnCall CallKindA.ctColdPath vals l1 s1 accS).2 s2 c0 := hnc
                                  cases uwT with
                                  | uContinue =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uUnreachable =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uTerminate =>
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr] using hnc'
                                  | uBlock lbl =>
                                      have hIt := ih fn l1 s2 lbl { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops } (dualEvalNonFnCall CallKindA.ctColdPath vals l1 s1 accS).2 c0 hnc'
                                      simpa [dualEvalBlocks, outcomeState, hblk, hds, hsr, ht, har, hcr, hIt] using hIt

def evalFnDual (prog : List Func) (fuel : Nat) (fid : Nat) (s : MState) (args : List MVal) (acc : SAcc) : Outcome × SAcc :=
  match findMFunc fid prog with
  | none => (.ub UB_BADVAL s, acc)
  | some fn =>
      match initLocals fn args with
      | some l0 => dualEvalBlocks prog fuel fn l0 s fn.entry initUw acc
      | none => (.ub UB_BADVAL s, acc)

theorem evalFnDual_sr (prog : List Func) (fuel : Nat) (fid : Nat) (s : MState) (args : List MVal) (acc : SAcc) :
    (evalFnDual prog fuel fid s args acc).1 = evalFn prog fuel fid s args := by
  cases hfm : findMFunc fid prog with
  | none => simp [evalFnDual, evalFn, hfm]
  | some fn =>
      cases hil : initLocals fn args with
      | none => simp [evalFnDual, evalFn, hfm, hil]
      | some l0 =>
          have hI := dualEvalBlocks_sr prog fuel fn l0 s fn.entry initUw acc
          simpa [evalFnDual, evalFn, hfm, hil] using hI

theorem evalFnDual_inv (prog : List Func) (fuel : Nat) (fid : Nat) (s : MState) (args : List MVal) (acc : SAcc)
    (c0 : List (Nat × List StdChain.SVal)) (hinv : accInv acc s c0) :
    accInv (evalFnDual prog fuel fid s args acc).2 (outcomeState (evalFnDual prog fuel fid s args acc).1) c0 := by
  cases hfm : findMFunc fid prog with
  | none => simpa [evalFnDual, outcomeState, hfm] using hinv
  | some fn =>
      cases hil : initLocals fn args with
      | none => simpa [evalFnDual, outcomeState, hfm, hil] using hinv
      | some l0 =>
          have hI := dualEvalBlocks_inv prog fuel fn l0 s fn.entry initUw acc c0 hinv
          simpa [evalFnDual, hfm, hil] using hI

end MirAlloc
