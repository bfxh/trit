import MirAllocStringBridge
import MirAllocMono

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem stRes_of_match_a {P : List (Nat × MVal) → MState → Prop}
    {locs : List (Nat × MVal)} {s : MState} {stmts : List St} {uw : UwState}
    (h : (match evalStmts stmts locs s uw with
          | .sOk l1 s1 uw1 => uw1 = uw ∧ P l1 s1
          | .sUb _ _ => False)) :
    ∃ l1 s1, evalStmts stmts locs s uw = .sOk l1 s1 uw ∧ P l1 s1 := by
  cases hs : evalStmts stmts locs s uw with
  | sUb c sc => simp only [hs] at h
  | sOk l1 s1 uw1 =>
      simp only [hs] at h
      obtain ⟨huw, hp⟩ := h
      subst huw
      exact ⟨l1, s1, rfl, hp⟩

theorem evalR_readP_of_lookup_a (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (v : MVal)
    (h : lookupL locs slot = some v) :
    evalR s locs (.readP ⟨slot, []⟩) = some v := by
  simp [evalR, readPlace, goPlace, h]

def shapeTri (lenW : W) : MVal :=
  .prod [.u lenW, vecValA DO_SELF 0 0, .opt none]

/-- Clean initial memory with `TriVec` headers at the front of `mem`; all other `MState` fields arbitrary. -/
def shapeInitS (lenW1 lenW2 : W) (extraMem : List (Nat × MVal)) (live : List (Nat × Nat)) (nextPtr : Nat)
    (al fl : List (Nat × Nat)) : MState :=
  { mem := (T_SELF, shapeTri lenW1) :: (T_OTHER, shapeTri lenW2) :: extraMem
    live := live, nextPtr := nextPtr, allocLog := al, freeLog := fl }

theorem hts_lt : T_SELF < HEAP_LO := by decide
theorem hto_lt : T_OTHER < HEAP_LO := by decide

theorem shape_lookup_self (lenW1 lenW2 : W) (extraMem : List (Nat × MVal)) (live : List (Nat × Nat))
    (nextPtr : Nat) (al fl : List (Nat × Nat)) :
    lookupL (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl).mem T_SELF = some (shapeTri lenW1) := by
  simp [shapeInitS, shapeTri, lookupL, T_SELF, T_OTHER]

theorem shape_lookup_other (lenW1 lenW2 : W) (extraMem : List (Nat × MVal)) (live : List (Nat × Nat))
    (nextPtr : Nat) (al fl : List (Nat × Nat)) :
    lookupL (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl).mem T_OTHER = some (shapeTri lenW2) := by
  simp [shapeInitS, shapeTri, lookupL, T_SELF, T_OTHER]

def SH_BB0_STMTS : List St := [(St.assignP (PPlace.mk 58 []) (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)]))), (St.assignP (PPlace.mk 59 []) (RV.readP (PPlace.mk 2 [PStep.deref, (PStep.field 0)]))), (St.assignP (PPlace.mk 57 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 58 [])) (RV.readP (PPlace.mk 59 []))))]
def SH_BB25_STMTS : List St := [(St.assignP (PPlace.mk 61 []) (RV.readP (PPlace.mk 1 [PStep.deref, (PStep.field 0)]))), (St.assignP (PPlace.mk 62 []) (RV.readP (PPlace.mk 2 [PStep.deref, (PStep.field 0)]))), (St.assignP (PPlace.mk 60 []) (RV.prod2 (RV.readP (PPlace.mk 61 [])) (RV.readP (PPlace.mk 62 [])))), (St.assignP (PPlace.mk 5 []) (RV.en1 1 (RV.readP (PPlace.mk 60 [])))), (St.assignP (PPlace.mk 63 []) (RV.readP (PPlace.mk 5 [(PStep.variant 1), (PStep.field 0)]))), (St.assignP (PPlace.mk 64 []) (RV.en1 1 (RV.readP (PPlace.mk 63 [])))), (St.assignP (PPlace.mk 4 []) (RV.en1 1 (RV.readP (PPlace.mk 64 [])))), (St.assignP (PPlace.mk 6 []) (RV.readP (PPlace.mk 4 [(PStep.variant 1), (PStep.field 0)]))), (St.assignP (PPlace.mk 67 []) (RV.disc (PPlace.mk 6 []))), (St.assignP (PPlace.mk 69 []) (RV.bin BOp.eq (RV.readP (PPlace.mk 67 [])) (RV.constN 1))), (St.assume (RV.readP (PPlace.mk 69 []))), (St.assignP (PPlace.mk 68 []) (RV.readP (PPlace.mk 6 [(PStep.variant 1), (PStep.field 0)]))), (St.assignP (PPlace.mk 0 []) (RV.en1 1 (RV.readP (PPlace.mk 68 []))))]
def SH_BLK0 : Blk := Blk.mk 0 false SH_BB0_STMTS (Tm.switchInt (RV.readP (PPlace.mk 57 [])) [(0, 25)] 24)
def SH_BLK25 : Blk := Blk.mk 25 false SH_BB25_STMTS (Tm.goto 19)
def SH_BLK19 : Blk := Blk.mk 19 false [] Tm.ret

def shapeErrResVal (lenW1 lenW2 : W) : MVal :=
  .en 1 [.prod [.u lenW1, .u lenW2]]

theorem step_sh_bb0 (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (lenW1 lenW2 : W) (hne : lenW1.toNat ≠ lenW2.toNat)
    (h1 : lookupL locs 1 = some (.ptr ⟨T_SELF, [], false⟩))
    (h2 : lookupL locs 2 = some (.ptr ⟨T_OTHER, [], false⟩))
    (hmem1 : lookupL s.mem T_SELF = some (shapeTri lenW1))
    (hmem2 : lookupL s.mem T_OTHER = some (shapeTri lenW2)) :
    ∃ l1, evalStmts SH_BB0_STMTS locs s uw = .sOk l1 s uw ∧
      lookupL l1 57 = some (.b false) ∧
      lookupL l1 1 = some (.ptr ⟨T_SELF, [], false⟩) ∧
      lookupL l1 2 = some (.ptr ⟨T_OTHER, [], false⟩) := by
  have hm : (match evalStmts SH_BB0_STMTS locs s uw with
             | .sOk l1 s1 uw1 =>
                 uw1 = uw ∧ (s1 = s ∧ lookupL l1 57 = some (.b false) ∧
                   lookupL l1 1 = some (.ptr ⟨T_SELF, [], false⟩) ∧
                   lookupL l1 2 = some (.ptr ⟨T_OTHER, [], false⟩))
             | .sUb _ _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, shapeTri, vecValA, shapeErrResVal, heapAddrOk, hts_lt, hto_lt, SH_BB0_STMTS, h1, h2, hmem1, hmem2, hne]
  have hres := stRes_of_match_a
    (P := fun l1 s1 => s1 = s ∧ lookupL l1 57 = some (.b false) ∧
      lookupL l1 1 = some (.ptr ⟨T_SELF, [], false⟩) ∧ lookupL l1 2 = some (.ptr ⟨T_OTHER, [], false⟩)) hm
  obtain ⟨l1, s1, hst, ⟨hs1, h57, h1', h2'⟩⟩ := hres
  subst s1
  exact ⟨l1, hst, h57, h1', h2'⟩

theorem step_sh_bb25 (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (lenW1 lenW2 : W)
    (h1 : lookupL locs 1 = some (.ptr ⟨T_SELF, [], false⟩))
    (h2 : lookupL locs 2 = some (.ptr ⟨T_OTHER, [], false⟩))
    (hmem1 : lookupL s.mem T_SELF = some (shapeTri lenW1))
    (hmem2 : lookupL s.mem T_OTHER = some (shapeTri lenW2)) :
    ∃ l1, evalStmts SH_BB25_STMTS locs s uw = .sOk l1 s uw ∧
      lookupL l1 0 = some (shapeErrResVal lenW1 lenW2) := by
  have hm : (match evalStmts SH_BB25_STMTS locs s uw with
             | .sOk l1 s1 uw1 =>
                 uw1 = uw ∧ (s1 = s ∧ lookupL l1 0 = some (shapeErrResVal lenW1 lenW2))
             | .sUb _ _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, shapeTri, vecValA, shapeErrResVal, heapAddrOk, hts_lt, hto_lt, SH_BB25_STMTS, h1, h2, hmem1, hmem2]
  have hres := stRes_of_match_a
    (P := fun l1 s1 => s1 = s ∧ lookupL l1 0 = some (shapeErrResVal lenW1 lenW2)) hm
  obtain ⟨l1, s1, hst, ⟨hs1, h0⟩⟩ := hres
  subst s1
  exact ⟨l1, hst, h0⟩

theorem shape_err_blocks_gen (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState)
    (lenW1 lenW2 : W) (hne : lenW1.toNat ≠ lenW2.toNat)
    (h1 : lookupL locs 1 = some (.ptr ⟨T_SELF, [], false⟩))
    (h2 : lookupL locs 2 = some (.ptr ⟨T_OTHER, [], false⟩))
    (hmem1 : lookupL s.mem T_SELF = some (shapeTri lenW1))
    (hmem2 : lookupL s.mem T_OTHER = some (shapeTri lenW2))
    (hb0 : findMBlock 0 fn.blocks = some SH_BLK0)
    (hb25 : findMBlock 25 fn.blocks = some SH_BLK25)
    (hb19 : findMBlock 19 fn.blocks = some SH_BLK19) :
    ∀ f, 3 ≤ f → evalBlocks prog f fn locs s 0 initUw = .ok (shapeErrResVal lenW1 lenW2) s := by
  obtain ⟨lA, hsA, h57, h1A, h2A⟩ :=
    step_sh_bb0 s locs initUw lenW1 lenW2 hne h1 h2 hmem1 hmem2
  obtain ⟨lB, hsB, h0B⟩ :=
    step_sh_bb25 s lA initUw lenW1 lenW2 h1A h2A hmem1 hmem2
  have hretB : ∀ f, 1 ≤ f → evalBlocks prog f fn lB s 19 initUw = .ok (shapeErrResVal lenW1 lenW2) s :=
    blk_ret_a prog fn lB s 19 initUw SH_BLK19 lB s initUw (shapeErrResVal lenW1 lenW2) hb19 rfl rfl h0B
  have hgo25 : ∀ f, 2 ≤ f → evalBlocks prog f fn lA s 25 initUw = .ok (shapeErrResVal lenW1 lenW2) s := by
    have hg := blk_goto_a prog fn lA s 25 initUw lB s initUw SH_BLK25 19
      (.ok (shapeErrResVal lenW1 lenW2) s) 1 hb25 hsB rfl (nonOOB_ok _ _) (hretB 1 (by omega))
    intro f hf
    exact hg f (by omega)
  have heR : evalR s lA (RV.readP (PPlace.mk 57 [])) = some (.b false) :=
    evalR_readP_of_lookup_a s lA 57 (.b false) h57
  have hsw0 := blk_switch_a prog fn locs s 0 initUw lA s initUw SH_BLK0
    (RV.readP (PPlace.mk 57 [])) [(0, 25)] 24 (.b false) 0 25
    (.ok (shapeErrResVal lenW1 lenW2) s) 2 hb0 hsA rfl heR rfl (by decide) (nonOOB_ok _ _) (hgo25 2 (by omega))
  intro f hf
  exact hsw0 f (by omega)

theorem shape_err_evalFn_gen (prog : List Func) (fn : Func) (fid : Nat) (l0 : List (Nat × MVal))
    (s : MState) (args : List MVal) (lenW1 lenW2 : W) (hne : lenW1.toNat ≠ lenW2.toNat)
    (hfm : findMFunc fid prog = some fn)
    (hl0 : initLocals fn args = some l0)
    (hentry : fn.entry = 0)
    (h1 : lookupL l0 1 = some (.ptr ⟨T_SELF, [], false⟩))
    (h2 : lookupL l0 2 = some (.ptr ⟨T_OTHER, [], false⟩))
    (hmem1 : lookupL s.mem T_SELF = some (shapeTri lenW1))
    (hmem2 : lookupL s.mem T_OTHER = some (shapeTri lenW2))
    (hb0 : findMBlock 0 fn.blocks = some SH_BLK0)
    (hb25 : findMBlock 25 fn.blocks = some SH_BLK25)
    (hb19 : findMBlock 19 fn.blocks = some SH_BLK19)
    (fuel : Nat) (hf : 3 ≤ fuel) :
    evalFn prog fuel fid s args = .ok (shapeErrResVal lenW1 lenW2) s := by
  have hef : evalFn prog fuel fid s args = evalBlocks prog fuel fn l0 s 0 initUw := by
    simp only [evalFn, hfm, hl0, hentry]
  exact hef.trans (shape_err_blocks_gen prog fn l0 s lenW1 lenW2 hne h1 h2 hmem1 hmem2 hb0 hb25 hb19 fuel hf)

theorem and_shape_err_ast (lenW1 lenW2 : W) (hne : lenW1 ≠ lenW2)
    (extraMem : List (Nat × MVal)) (live : List (Nat × Nat)) (nextPtr : Nat) (al fl : List (Nat × Nat))
    (algTag : Nat) (fuel : Nat) (hf : 3 ≤ fuel) :
    evalFn PROG fuel FID_AND (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
      .ok (shapeErrResVal lenW1 lenW2) (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) := by
  have hneNat : lenW1.toNat ≠ lenW2.toNat := by
    intro he
    apply hne
    exact BitVec.toNat_inj.mp he
  exact shape_err_evalFn_gen PROG AND_FN FID_AND _ _ _ lenW1 lenW2 hneNat
    (by rfl) (by rfl) (by rfl) (by rfl) (by rfl)
    (shape_lookup_self lenW1 lenW2 extraMem live nextPtr al fl)
    (shape_lookup_other lenW1 lenW2 extraMem live nextPtr al fl)
    (by decide) (by decide) (by decide) fuel hf

theorem or_shape_err_ast (lenW1 lenW2 : W) (hne : lenW1 ≠ lenW2)
    (extraMem : List (Nat × MVal)) (live : List (Nat × Nat)) (nextPtr : Nat) (al fl : List (Nat × Nat))
    (algTag : Nat) (fuel : Nat) (hf : 3 ≤ fuel) :
    evalFn PROG fuel FID_OR (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
      .ok (shapeErrResVal lenW1 lenW2) (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) := by
  have hneNat : lenW1.toNat ≠ lenW2.toNat := by
    intro he
    apply hne
    exact BitVec.toNat_inj.mp he
  exact shape_err_evalFn_gen PROG OR_FN FID_OR _ _ _ lenW1 lenW2 hneNat
    (by rfl) (by rfl) (by rfl) (by rfl) (by rfl)
    (shape_lookup_self lenW1 lenW2 extraMem live nextPtr al fl)
    (shape_lookup_other lenW1 lenW2 extraMem live nextPtr al fl)
    (by decide) (by decide) (by decide) fuel hf

/-- Budgeted outcome of running the MIR function produced by `parseMirAllocWholeString`, placed at the head of `others`. -/
def runParsedMirAlloc (pf : Option Func) (others : List Func) (fuel fid : Nat) (s : MState) (args : List MVal) : Outcome :=
  match pf with
  | some fn => evalFn (fn :: others) fuel fid s args
  | none => .ub UB_BADVAL s

theorem parsed_and_shape_err_whole_string (lenW1 lenW2 : W) (hne : lenW1 ≠ lenW2)
    (extraMem : List (Nat × MVal)) (live : List (Nat × Nat)) (nextPtr : Nat) (al fl : List (Nat × Nat))
    (algTag : Nat) (fuel : Nat) (hf : 3 ≤ fuel) :
    runParsedMirAlloc (parseMirAllocWholeString FID_AND RAW_WHOLE_AND_STR) [OR_FN, REPL_FN] fuel FID_AND
      (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
        .ok (shapeErrResVal lenW1 lenW2) (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) := by
  have hcongr : runParsedMirAlloc (parseMirAllocWholeString FID_AND RAW_WHOLE_AND_STR) [OR_FN, REPL_FN] fuel FID_AND
        (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
      runParsedMirAlloc (some AND_FN) [OR_FN, REPL_FN] fuel FID_AND
        (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) :=
    congrArg (fun o => runParsedMirAlloc o [OR_FN, REPL_FN] fuel FID_AND
      (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag)) parse_mir_alloc_and_whole_string_ok
  exact hcongr.trans (and_shape_err_ast lenW1 lenW2 hne extraMem live nextPtr al fl algTag fuel hf)

theorem parsed_or_shape_err_whole_string (lenW1 lenW2 : W) (hne : lenW1 ≠ lenW2)
    (extraMem : List (Nat × MVal)) (live : List (Nat × Nat)) (nextPtr : Nat) (al fl : List (Nat × Nat))
    (algTag : Nat) (fuel : Nat) (hf : 3 ≤ fuel) :
    runParsedMirAlloc (parseMirAllocWholeString FID_OR RAW_WHOLE_OR_STR) [AND_FN, REPL_FN] fuel FID_OR
      (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
        .ok (shapeErrResVal lenW1 lenW2) (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) := by
  have hcongr : runParsedMirAlloc (parseMirAllocWholeString FID_OR RAW_WHOLE_OR_STR) [AND_FN, REPL_FN] fuel FID_OR
        (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
      runParsedMirAlloc (some OR_FN) [AND_FN, REPL_FN] fuel FID_OR
        (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) :=
    congrArg (fun o => runParsedMirAlloc o [AND_FN, REPL_FN] fuel FID_OR
      (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag)) parse_mir_alloc_or_whole_string_ok
  have hneNat : lenW1.toNat ≠ lenW2.toNat := by
    intro he
    apply hne
    exact BitVec.toNat_inj.mp he
  have hrhs : runParsedMirAlloc (some OR_FN) [AND_FN, REPL_FN] fuel FID_OR
        (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
      evalFn (OR_FN :: [AND_FN, REPL_FN]) fuel FID_OR
        (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) := rfl
  have heval : evalFn (OR_FN :: [AND_FN, REPL_FN]) fuel FID_OR
        (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) (makeArgs algTag) =
      .ok (shapeErrResVal lenW1 lenW2) (shapeInitS lenW1 lenW2 extraMem live nextPtr al fl) :=
    shape_err_evalFn_gen (OR_FN :: [AND_FN, REPL_FN]) OR_FN FID_OR _ _ _ lenW1 lenW2 hneNat
      (by rfl) (by rfl) (by rfl) (by rfl) (by rfl)
      (shape_lookup_self lenW1 lenW2 extraMem live nextPtr al fl)
      (shape_lookup_other lenW1 lenW2 extraMem live nextPtr al fl)
      (by decide) (by decide) (by decide) fuel hf
  exact hcongr.trans (hrhs.trans heval)

end MirAlloc
