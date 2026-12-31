import MirAllocShapeS0
import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem shape_err_evalFn_general_s (fid : Nat) (fn : Func) (s : MState)
    (bitLen1 bitLen2 n1 n2 : Nat) (uo1 uo2 : Option (Nat × Nat × Nat)) (algTag fuel : Nat)
    (hne : bitLen1 ≠ bitLen2) (hbl1 : bitLen1 < 18446744073709551616) (hbl2 : bitLen2 < 18446744073709551616)
    (hfm : findMFunc fid PROG = some fn)
    (hl0 : initLocals fn (makeArgs algTag) = some [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])])
    (hentry : fn.entry = 0)
    (hb0 : findMBlock 0 fn.blocks = some SH_BLK0)
    (hb25 : findMBlock 25 fn.blocks = some SH_BLK25)
    (hb19 : findMBlock 19 fn.blocks = some SH_BLK19)
    (hmem1 : lookupL s.mem T_SELF = some (triValA bitLen1 DO_SELF n1 n1 uo1))
    (hmem2 : lookupL s.mem T_OTHER = some (triValA bitLen2 DO_OTHER n2 n2 uo2))
    (hf : 3 ≤ fuel) :
    evalFn PROG fuel fid s (makeArgs algTag) =
      .ok (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) s := by
  have hneM : bitLen1 % 18446744073709551616 ≠ bitLen2 % 18446744073709551616 := by
    omega
  have h1 : lookupL [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) := by
    simp [lookupL]
  have h2 : lookupL [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] 2 = some (MVal.ptr ⟨T_OTHER, [], false⟩) := by
    simp [lookupL]
  obtain ⟨lA, hsA, h57, h1A, h2A⟩ := step_sh_bb0_gen2 s [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] initUw bitLen1 bitLen2 n1 n2 uo1 uo2 hneM h1 h2 hmem1 hmem2
  obtain ⟨lB, hsB, h0B⟩ := step_sh_bb25_gen2 s lA initUw bitLen1 bitLen2 n1 n2 uo1 uo2 h1A h2A hmem1 hmem2
  have hretB : ∀ f, 1 ≤ f → evalBlocks PROG f fn lB s 19 initUw =
      .ok (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) s :=
    blk_ret_a PROG fn lB s 19 initUw SH_BLK19 lB s initUw (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) hb19 rfl rfl h0B
  have hgo25 : ∀ f, 2 ≤ f → evalBlocks PROG f fn lA s 25 initUw =
      .ok (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) s := by
    have hg := blk_goto_a PROG fn lA s 25 initUw lB s initUw SH_BLK25 19
      (.ok (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) s) 1 hb25 hsB rfl (nonOOB_ok _ _) (hretB 1 (by omega))
    intro f hf2
    exact hg f (by omega)
  have heR : evalR s lA (RV.readP (PPlace.mk 57 [])) = some (.b false) :=
    evalR_readP_of_lookup_a s lA 57 (.b false) h57
  have hsw0 := blk_switch_a PROG fn [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] s 0 initUw lA s initUw SH_BLK0
    (RV.readP (PPlace.mk 57 [])) [(0, 25)] 24 (.b false) 0 25
    (.ok (shapeErrResVal (BitVec.ofNat 64 bitLen1) (BitVec.ofNat 64 bitLen2)) s) 2 hb0 hsA rfl heR rfl (by decide) (nonOOB_ok _ _) (hgo25 2 (by omega))
  have hef : evalFn PROG fuel fid s (makeArgs algTag) =
      evalBlocks PROG fuel fn [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] s 0 initUw := by
    simp only [evalFn, hfm, hl0, hentry]
  exact hef.trans (hsw0 fuel (by omega))

theorem and_shape_err_exact_evalFn_s (s : MState) (bitLen1 bitLen2 n1 n2 : Nat)
    (uo1 uo2 : Option (Nat × Nat × Nat)) (algTag fuel : Nat)
    (hne : bitLen1 ≠ bitLen2) (hbl1 : bitLen1 < 18446744073709551616) (hbl2 : bitLen2 < 18446744073709551616)
    (hmem1 : lookupL s.mem T_SELF = some (triValA bitLen1 DO_SELF n1 n1 uo1))
    (hmem2 : lookupL s.mem T_OTHER = some (triValA bitLen2 DO_OTHER n2 n2 uo2))
    (hf : 3 ≤ fuel) :
    evalFn PROG fuel FID_AND s (makeArgs algTag) =
      .ok (MVal.en 1 [.prod [.u (BitVec.ofNat 64 bitLen1), .u (BitVec.ofNat 64 bitLen2)]]) s := by
  have h := shape_err_evalFn_general_s FID_AND AND_FN s bitLen1 bitLen2 n1 n2 uo1 uo2 algTag fuel hne hbl1 hbl2
    (by rfl) (by rfl) (by rfl) (by rfl) (by rfl) (by rfl) hmem1 hmem2 hf
  simpa only [shapeErrResVal] using h

theorem or_shape_err_exact_evalFn_s (s : MState) (bitLen1 bitLen2 n1 n2 : Nat)
    (uo1 uo2 : Option (Nat × Nat × Nat)) (algTag fuel : Nat)
    (hne : bitLen1 ≠ bitLen2) (hbl1 : bitLen1 < 18446744073709551616) (hbl2 : bitLen2 < 18446744073709551616)
    (hmem1 : lookupL s.mem T_SELF = some (triValA bitLen1 DO_SELF n1 n1 uo1))
    (hmem2 : lookupL s.mem T_OTHER = some (triValA bitLen2 DO_OTHER n2 n2 uo2))
    (hf : 3 ≤ fuel) :
    evalFn PROG fuel FID_OR s (makeArgs algTag) =
      .ok (MVal.en 1 [.prod [.u (BitVec.ofNat 64 bitLen1), .u (BitVec.ofNat 64 bitLen2)]]) s := by
  have h := shape_err_evalFn_general_s FID_OR OR_FN s bitLen1 bitLen2 n1 n2 uo1 uo2 algTag fuel hne hbl1 hbl2
    (by rfl) (by rfl) (by rfl) (by rfl) (by rfl) (by rfl) hmem1 hmem2 hf
  simpa only [shapeErrResVal] using h

theorem and_shape_err_exact_evalFn_s0 (c : CaseInput)
    (hne : c.bitLen1 ≠ c.bitLen2) (hbl1 : c.bitLen1 < 18446744073709551616) (hbl2 : c.bitLen2 < 18446744073709551616)
    {fuel : Nat} (hf : 3 ≤ fuel) :
    evalFn PROG fuel FID_AND (s0Of c) (makeArgs c.algTag) =
      .ok (MVal.en 1 [.prod [.u (BitVec.ofNat 64 c.bitLen1), .u (BitVec.ofNat 64 c.bitLen2)]]) (s0Of c) := by
  apply and_shape_err_exact_evalFn_s (s0Of c) c.bitLen1 c.bitLen2 c.ones1.length c.ones2.length
    (uoTriOf DU_SELF (unkCapOf c.unk1) c.unk1) (uoTriOf DU_OTHER (unkCapOf c.unk2) c.unk2) c.algTag fuel hne hbl1 hbl2
  · exact makeInitS_lookup_self c.bitLen1 c.ones1 c.unk1 c.bitLen2 c.ones2 c.unk2
  · exact makeInitS_lookup_other c.bitLen1 c.ones1 c.unk1 c.bitLen2 c.ones2 c.unk2
  · exact hf

theorem or_shape_err_exact_evalFn_s0 (c : CaseInput)
    (hne : c.bitLen1 ≠ c.bitLen2) (hbl1 : c.bitLen1 < 18446744073709551616) (hbl2 : c.bitLen2 < 18446744073709551616)
    {fuel : Nat} (hf : 3 ≤ fuel) :
    evalFn PROG fuel FID_OR (s0Of c) (makeArgs c.algTag) =
      .ok (MVal.en 1 [.prod [.u (BitVec.ofNat 64 c.bitLen1), .u (BitVec.ofNat 64 c.bitLen2)]]) (s0Of c) := by
  apply or_shape_err_exact_evalFn_s (s0Of c) c.bitLen1 c.bitLen2 c.ones1.length c.ones2.length
    (uoTriOf DU_SELF (unkCapOf c.unk1) c.unk1) (uoTriOf DU_OTHER (unkCapOf c.unk2) c.unk2) c.algTag fuel hne hbl1 hbl2
  · exact makeInitS_lookup_self c.bitLen1 c.ones1 c.unk1 c.bitLen2 c.ones2 c.unk2
  · exact makeInitS_lookup_other c.bitLen1 c.ones1 c.unk1 c.bitLen2 c.ones2 c.unk2
  · exact hf

theorem and_shape_err_exact_parsed (c : CaseInput)
    (hne : c.bitLen1 ≠ c.bitLen2) (hbl1 : c.bitLen1 < 18446744073709551616) (hbl2 : c.bitLen2 < 18446744073709551616)
    (hf : 3 ≤ c.fuel) :
    evalParsedFromWhole c.fuel FID_AND (s0Of c) (makeArgs c.algTag) =
      .ok (MVal.en 1 [.prod [.u (BitVec.ofNat 64 c.bitLen1), .u (BitVec.ofNat 64 c.bitLen2)]]) (s0Of c) := by
  rw [evalParsedFromWhole_eq]
  exact and_shape_err_exact_evalFn_s0 c hne hbl1 hbl2 hf

theorem or_shape_err_exact_parsed (c : CaseInput)
    (hne : c.bitLen1 ≠ c.bitLen2) (hbl1 : c.bitLen1 < 18446744073709551616) (hbl2 : c.bitLen2 < 18446744073709551616)
    (hf : 3 ≤ c.fuel) :
    evalParsedFromWhole c.fuel FID_OR (s0Of c) (makeArgs c.algTag) =
      .ok (MVal.en 1 [.prod [.u (BitVec.ofNat 64 c.bitLen1), .u (BitVec.ofNat 64 c.bitLen2)]]) (s0Of c) := by
  rw [evalParsedFromWhole_eq]
  exact or_shape_err_exact_evalFn_s0 c hne hbl1 hbl2 hf

theorem and_fuel_zero_exact (s : MState) (algTag : Nat) :
    evalFn PROG 0 FID_AND s (makeArgs algTag) = .outOfBudget s := by
  have hfm : findMFunc FID_AND PROG = some AND_FN := rfl
  have hl0 : initLocals AND_FN (makeArgs algTag) = some [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] := rfl
  have hentry : AND_FN.entry = 0 := rfl
  simp only [evalFn, hfm, hl0, hentry]
  rfl

theorem or_fuel_zero_exact (s : MState) (algTag : Nat) :
    evalFn PROG 0 FID_OR s (makeArgs algTag) = .outOfBudget s := by
  have hfm : findMFunc FID_OR PROG = some OR_FN := rfl
  have hl0 : initLocals OR_FN (makeArgs algTag) = some [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, MVal.ptr ⟨T_OTHER, [], false⟩), (3, MVal.en algTag [])] := rfl
  have hentry : OR_FN.entry = 0 := rfl
  simp only [evalFn, hfm, hl0, hentry]
  rfl

theorem and_shape_err_runGoodOn_min (c : CaseInput)
    (hne : c.bitLen1 ≠ c.bitLen2) (hbl1 : c.bitLen1 < 18446744073709551616) (hbl2 : c.bitLen2 < 18446744073709551616)
    (hf : 3 ≤ c.fuel) :
    RunGoodOn c (evalParsedFromWhole c.fuel FID_AND (s0Of c) (makeArgs c.algTag)) := by
  rw [and_shape_err_exact_parsed c hne hbl1 hbl2 hf]
  exact runGoodOn_of_shape_err_fields c _ (s0Of c) hne rfl rfl rfl rfl rfl rfl rfl

theorem or_shape_err_runGoodOn_min (c : CaseInput)
    (hne : c.bitLen1 ≠ c.bitLen2) (hbl1 : c.bitLen1 < 18446744073709551616) (hbl2 : c.bitLen2 < 18446744073709551616)
    (hf : 3 ≤ c.fuel) :
    RunGoodOn c (evalParsedFromWhole c.fuel FID_OR (s0Of c) (makeArgs c.algTag)) := by
  rw [or_shape_err_exact_parsed c hne hbl1 hbl2 hf]
  exact runGoodOn_of_shape_err_fields c _ (s0Of c) hne rfl rfl rfl rfl rfl rfl rfl

end MirAlloc
