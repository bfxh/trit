import MirAllocSymShape
import MirAllocCheck
import MirAllocAndInitLemmas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem step_sh_bb0_gen2 (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (bitLen1 bitLen2 n1 n2 : Nat) (uo1 uo2 : Option (Nat × Nat × Nat))
    (hneM : bitLen1 % 18446744073709551616 ≠ bitLen2 % 18446744073709551616)
    (h1 : lookupL locs 1 = some (MVal.ptr ⟨T_SELF, [], false⟩))
    (h2 : lookupL locs 2 = some (MVal.ptr ⟨T_OTHER, [], false⟩))
    (hmem1 : lookupL s.mem T_SELF = some (triValA bitLen1 DO_SELF n1 n1 uo1))
    (hmem2 : lookupL s.mem T_OTHER = some (triValA bitLen2 DO_OTHER n2 n2 uo2)) :
    ∃ l1, evalStmts SH_BB0_STMTS locs s uw = .sOk l1 s uw ∧
      lookupL l1 57 = some (.b false) ∧
      lookupL l1 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) ∧
      lookupL l1 2 = some (MVal.ptr ⟨T_OTHER, [], false⟩) := by
  have hm : (match evalStmts SH_BB0_STMTS locs s uw with
             | .sOk l1 s1 uw1 =>
                 uw1 = uw ∧ (s1 = s ∧ lookupL l1 57 = some (.b false) ∧
                   lookupL l1 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) ∧
                   lookupL l1 2 = some (MVal.ptr ⟨T_OTHER, [], false⟩))
             | .sUb _ _ => False) := by
    cases uo1 <;> cases uo2 <;>
      simp [evalStmts, evalR, evalBin, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth,
        readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath,
        lookupL, setLocal, triValA, vecValA, shapeErrResVal, heapAddrOk, hts_lt, hto_lt, SH_BB0_STMTS, h1, h2, hmem1, hmem2, hneM]
  have hres := stRes_of_match_a
    (P := fun l1 s1 => s1 = s ∧ lookupL l1 57 = some (.b false) ∧
      lookupL l1 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) ∧ lookupL l1 2 = some (MVal.ptr ⟨T_OTHER, [], false⟩)) hm
  obtain ⟨l1, s1, hst, ⟨hs1, h57, h1', h2'⟩⟩ := hres
  subst s1
  exact ⟨l1, hst, h57, h1', h2'⟩

theorem step_sh_bb25_gen2 (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (bitLen1 bitLen2 n1 n2 : Nat) (uo1 uo2 : Option (Nat × Nat × Nat))
    (h1 : lookupL locs 1 = some (MVal.ptr ⟨T_SELF, [], false⟩))
    (h2 : lookupL locs 2 = some (MVal.ptr ⟨T_OTHER, [], false⟩))
    (hmem1 : lookupL s.mem T_SELF = some (triValA bitLen1 DO_SELF n1 n1 uo1))
    (hmem2 : lookupL s.mem T_OTHER = some (triValA bitLen2 DO_OTHER n2 n2 uo2)) :
    ∃ l1, evalStmts SH_BB25_STMTS locs s uw = .sOk l1 s uw ∧
      lookupL l1 0 = some (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) := by
  have hm : (match evalStmts SH_BB25_STMTS locs s uw with
             | .sOk l1 s1 uw1 =>
                 uw1 = uw ∧ (s1 = s ∧ lookupL l1 0 = some (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)))
             | .sUb _ _ => False) := by
    cases uo1 <;> cases uo2 <;>
      simp [evalStmts, evalR, evalBin, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth,
        readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath,
        lookupL, setLocal, triValA, vecValA, shapeErrResVal, heapAddrOk, hts_lt, hto_lt, SH_BB25_STMTS, h1, h2, hmem1, hmem2]
  have hres := stRes_of_match_a
    (P := fun l1 s1 => s1 = s ∧ lookupL l1 0 = some (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2))) hm
  obtain ⟨l1, s1, hst, ⟨hs1, h0⟩⟩ := hres
  subst s1
  exact ⟨l1, hst, h0⟩

theorem shape_err_evalFn_makeInitS (fid : Nat) (fn : Func) (bitLen1 bitLen2 : Nat) (ones1 ones2 : List W)
    (u1 u2 : Option (List W)) (algTag fuel : Nat)
    (hne : bitLen1 ≠ bitLen2) (hbl1 : bitLen1 < 18446744073709551616) (hbl2 : bitLen2 < 18446744073709551616)
    (hfm : findMFunc fid PROG = some fn) (hl0 : initLocals fn (makeArgs algTag) = some [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])]) (hentry : fn.entry = 0)
    (hb0 : findMBlock 0 fn.blocks = some SH_BLK0)
    (hb25 : findMBlock 25 fn.blocks = some SH_BLK25)
    (hb19 : findMBlock 19 fn.blocks = some SH_BLK19) (hf : 3 ≤ fuel) :
    evalFn PROG fuel fid (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) (makeArgs algTag) =
      .ok (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) := by
  have hneM : bitLen1 % 18446744073709551616 ≠ bitLen2 % 18446744073709551616 := by
    omega
  have h1 : lookupL [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) := by
    simp [lookupL]
  have h2 : lookupL [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] 2 = some (MVal.ptr ⟨T_OTHER, [], false⟩) := by
    simp [lookupL]
  have hmem1 : lookupL (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).mem T_SELF = some (triValA bitLen1 DO_SELF ones1.length ones1.length (uoTriOf DU_SELF (unkCapOf u1) u1)) :=
    makeInitS_lookup_self bitLen1 ones1 u1 bitLen2 ones2 u2
  have hmem2 : lookupL (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2).mem T_OTHER = some (triValA bitLen2 DO_OTHER ones2.length ones2.length (uoTriOf DU_OTHER (unkCapOf u2) u2)) :=
    makeInitS_lookup_other bitLen1 ones1 u1 bitLen2 ones2 u2
  obtain ⟨lA, hsA, h57, h1A, h2A⟩ := step_sh_bb0_gen2 _ _ initUw bitLen1 bitLen2 ones1.length ones2.length _ _ hneM h1 h2 hmem1 hmem2
  obtain ⟨lB, hsB, h0B⟩ := step_sh_bb25_gen2 _ lA initUw bitLen1 bitLen2 ones1.length ones2.length _ _ h1A h2A hmem1 hmem2
  have hretB : ∀ f, 1 ≤ f → evalBlocks PROG f fn lB (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) 19 initUw =
      .ok (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) :=
    blk_ret_a PROG fn lB (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) 19 initUw SH_BLK19 lB (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) initUw (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) hb19 rfl rfl h0B
  have hgo25 : ∀ f, 2 ≤ f → evalBlocks PROG f fn lA (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) 25 initUw =
      .ok (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) := by
    have hg := blk_goto_a PROG fn lA (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) 25 initUw lB (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) initUw SH_BLK25 19
      (.ok (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2)) 1 hb25 hsB rfl (nonOOB_ok _ _) (hretB 1 (by omega))
    intro f hf2
    exact hg f (by omega)
  have heR : evalR (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) lA (RV.readP (PPlace.mk 57 [])) = some (.b false) :=
    evalR_readP_of_lookup_a (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) lA 57 (.b false) h57
  have hsw0 := blk_switch_a PROG fn [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) 0 initUw lA (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) initUw SH_BLK0
    (RV.readP (PPlace.mk 57 [])) [(0, 25)] 24 (.b false) 0 25
    (.ok (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2)) 2 hb0 hsA rfl heR rfl (by decide) (nonOOB_ok _ _) (hgo25 2 (by omega))
  have hef : evalFn PROG fuel fid (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) (makeArgs algTag) =
      evalBlocks PROG fuel fn [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] (makeInitS bitLen1 ones1 u1 bitLen2 ones2 u2) 0 initUw := by
    simp only [evalFn, hfm, hl0, hentry]
  exact hef.trans (hsw0 fuel (by omega))

theorem runGoodOn_of_shape_err_fields (c : CaseInput) (rv : MVal) (sFin : MState)
    (hne : c.bitLen1 ≠ c.bitLen2)
    (hrv : rv = .en 1 [.prod [.u (BitVec.ofNat 64 c.bitLen1), .u (BitVec.ofNat 64 c.bitLen2)]])
    (hlive : sFin.live = (s0Of c).live) (hal : sFin.allocLog = (s0Of c).allocLog) (hfl : sFin.freeLog = (s0Of c).freeLog)
    (hnp : sFin.nextPtr = (s0Of c).nextPtr)
    (htm : triFlat sFin.mem T_SELF = triFlat (s0Of c).mem T_SELF) (hto : triFlat sFin.mem T_OTHER = triFlat (s0Of c).mem T_OTHER) :
    RunGoodOn c (.ok rv sFin) := by
  unfold RunGoodOn
  have hrs : refAssignSpec c.isOr c.ones1 c.unk1 c.ones2 c.unk2 c.bitLen1 c.bitLen2 c.algTag = .shapeErr c.bitLen1 c.bitLen2 := by
    simp [refAssignSpec, hne]
  rw [hrs]
  exact ⟨hrv, hlive, hal, hfl, hnp, htm, hto⟩

theorem and_shape_err_runGoodOn_s0Of (bitLen1 bitLen2 : Nat) (ones1 ones2 : List W) (u1 u2 : Option (List W))
    (algTag fuel : Nat) (hne : bitLen1 ≠ bitLen2) (hbl1 : bitLen1 < 18446744073709551616) (hbl2 : bitLen2 < 18446744073709551616) (hf : 3 ≤ fuel) :
    RunGoodOn (CaseInput.mk false bitLen1 ones1 u1 bitLen2 ones2 u2 algTag fuel)
      (evalFn PROG fuel FID_AND (s0Of (CaseInput.mk false bitLen1 ones1 u1 bitLen2 ones2 u2 algTag fuel)) (makeArgs algTag)) := by
  have he := shape_err_evalFn_makeInitS FID_AND AND_FN bitLen1 bitLen2 ones1 ones2 u1 u2 algTag fuel hne hbl1 hbl2 (by rfl) (by rfl) (by rfl) (by rfl) (by rfl) (by rfl) hf
  simp only [s0Of]
  rw [he]
  apply runGoodOn_of_shape_err_fields _ _ _ hne rfl <;> simp [s0Of]

theorem or_shape_err_runGoodOn_s0Of (bitLen1 bitLen2 : Nat) (ones1 ones2 : List W) (u1 u2 : Option (List W))
    (algTag fuel : Nat) (hne : bitLen1 ≠ bitLen2) (hbl1 : bitLen1 < 18446744073709551616) (hbl2 : bitLen2 < 18446744073709551616) (hf : 3 ≤ fuel) :
    RunGoodOn (CaseInput.mk true bitLen1 ones1 u1 bitLen2 ones2 u2 algTag fuel)
      (evalFn PROG fuel FID_OR (s0Of (CaseInput.mk true bitLen1 ones1 u1 bitLen2 ones2 u2 algTag fuel)) (makeArgs algTag)) := by
  have he := shape_err_evalFn_makeInitS FID_OR OR_FN bitLen1 bitLen2 ones1 ones2 u1 u2 algTag fuel hne hbl1 hbl2 (by rfl) (by rfl) (by rfl) (by rfl) (by rfl) (by rfl) hf
  simp only [s0Of]
  rw [he]
  apply runGoodOn_of_shape_err_fields _ _ _ hne rfl <;> simp [s0Of]

end MirAlloc
