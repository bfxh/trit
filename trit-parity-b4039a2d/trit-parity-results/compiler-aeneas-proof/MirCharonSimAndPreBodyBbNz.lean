import MirCharonSimAndPreCallerBbNz

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.deprecated false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

-- ============================================================
-- bb arm: whole-function cEvalBody result.
-- ============================================================

theorem and_body_bbnz  (callerEnv : CEnv) (algTag sBitLen oCap oLen o2Base o2Cap o2Len : Nat)
    (ones1 ones2 ws1 ws2 : List W) (uBase : Nat)
    (hnf : callerEnv.nextFrame = 1)
    (hbl : sBitLen < 18446744073709551616) (hmlt : sBitLen % 64 < 18446744073709551616) (hrm : sBitLen % 64 ≠ 0)
    (hoc : oCap < 18446744073709551616) (hol : oLen < 18446744073709551616)
    (hoc2 : o2Cap < 18446744073709551616) (hol2 : o2Len < 18446744073709551616)
    (halg3 : algTag < 3) (hleO2 : oLen ≤ o2Len)
    (hmemT : lookupL callerEnv.st.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA DO_SELF oCap oLen, MVal.opt none]))
    (hmemO : lookupL callerEnv.st.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]))
    (hones : ∀ i, i < oLen → lookupL callerEnv.st.mem (DO_SELF + 8 * i) = some (MVal.u (nthW ones1 i)))
    (hother : ∀ i, i < oLen → lookupL callerEnv.st.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i)))
    (hokOnes : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (DO_SELF + 8 * i) = true)
    (hokOther : ∀ i, i < oLen → heapAddrOk callerEnv.st.live (o2Base + 8 * i) = true)
    (hsepT0 : ∀ i, i < oLen → T_SELF ≠ DO_SELF + 8 * i)
    (hsepO0 : ∀ i, i < oLen → T_OTHER ≠ DO_SELF + 8 * i)
    (hsepO2a : ∀ i j, i < oLen → j < oLen → o2Base + 8 * i ≠ DO_SELF + 8 * j)
    (hlocs : callerEnv.locs = ([] : List (Nat × MVal))) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      cEvalBody F charonAst_did12 callerEnv.st (makeArgs algTag) =
        Outcome.ok (MVal.en 0 [MVal.prod []]) (andFState sBitLen algTag DO_SELF oCap oLen ones1 ones2 ws1 ws2 uBase oLen callerEnv.st) := by
  obtain ⟨f0, hf0⟩ := andL_pre_bbnz_tail_of_caller callerEnv algTag sBitLen oCap oLen o2Base o2Cap o2Len ones1 ones2 ws1 ws2 uBase hnf hbl hmlt hrm hoc hol hoc2 hol2 halg3 hleO2 hmemT hmemO hones hother hokOnes hokOther hsepT0 hsepO0 hsepO2a
  refine ⟨f0, ?_⟩
  intro F hF
  have hbody : cEvalBody F charonAst_did12 callerEnv.st (makeArgs algTag) = cOutcomeOfFrame 1 (CRes.cRet (CEnv.mk (andFLocs callerEnv.st algTag sBitLen oLen 4 ones1 ones2 oCap oLen o2Base o2Cap o2Len (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid25nzEnv (CEnv.mk (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).locs (encSlot callerEnv.nextFrame 5) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 5) MVal.undef) (encSlot callerEnv.nextFrame 4) (MVal.en 0 [(MVal.prod [])])) (encSlot callerEnv.nextFrame 10) (MVal.prod [])) (encSlot callerEnv.nextFrame 12) (MVal.u ((BitVec.ofNat 64 sBitLen)))) (encSlot callerEnv.nextFrame 12) MVal.undef) ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).st initUw callerEnv.nextFrame ((andPreDid23Env (CEnv.mk (setLocal (setLocal (setLocal (setLocal (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) (encSlot callerEnv.nextFrame 6) (MVal.ptr (PRef.mk (T_SELF) [] (false)))) (encSlot callerEnv.nextFrame 7) (MVal.ptr (PRef.mk (T_OTHER) [] (false)))) (encSlot callerEnv.nextFrame 6) MVal.undef) (encSlot callerEnv.nextFrame 7) MVal.undef) callerEnv.st initUw callerEnv.nextFrame (callerEnv.nextFrame + 1)) sBitLen)).nextFrame) sBitLen)).locs (encSlot callerEnv.nextFrame 11) (MVal.u ((specLastMask sBitLen)))) (encSlot callerEnv.nextFrame 15) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 15) MVal.undef) (encSlot callerEnv.nextFrame 14) (MVal.b (true))) (encSlot callerEnv.nextFrame 16) (MVal.ptr (PRef.mk (T_OTHER) [(PStep.field 2)] (false)))) (encSlot callerEnv.nextFrame 16) MVal.undef) (encSlot callerEnv.nextFrame 13) (MVal.b (true))) (encSlot callerEnv.nextFrame 18) (MVal.b (true))) (encSlot callerEnv.nextFrame 17) (MVal.opt none)) (encSlot callerEnv.nextFrame 25) (MVal.ptr (PRef.mk (T_SELF) [(PStep.field 1)] (false)))) (encSlot callerEnv.nextFrame 25) MVal.undef) (encSlot callerEnv.nextFrame 24) (MVal.u ((BitVec.ofNat 64 oLen)))) (encSlot callerEnv.nextFrame 24) MVal.undef) (encSlot callerEnv.nextFrame 23) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 23) MVal.undef) (encSlot callerEnv.nextFrame 22) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])) (encSlot callerEnv.nextFrame 22) MVal.undef) (encSlot callerEnv.nextFrame 26) (MVal.prod [(MVal.u ((BitVec.ofNat 64 0))), (MVal.u ((BitVec.ofNat 64 oLen)))])))
        (andFState sBitLen algTag DO_SELF oCap oLen ones1 ones2 ws1 ws2 uBase oLen callerEnv.st) initUw 1 (4 + oLen))) := by
    apply cEvalBody_at_fuel_of_evalSpec (body := charonAst_did12) (by rfl) _ hF
    intro f hf
    have hbeq : (charonAst_did12).blk.stmts = [CAS_0, CAS_8, CAS_9, CAS_10, CAS_11, CAS_12, CAS_13, CAS_24, CAS_25, CAS_26, CAS_37, CAS_38, CAS_70, CAS_71, CAS_72, CAS_74, CAS_75, CAS_77, CAS_78, CAS_79, CAS_90, CAS_91, CAS_92, CAS_93, CAS_94, CAS_95, CAS_96, CAS_107, CAS_127, CAS_128, CAS_129, CAS_130, CAS_131, CAS_132, CAS_177, CAS_178, CAS_179, CAS_181, CAS_182, CAS_183, CAS_184, CAS_185, CAS_207, CAS_208, CAS_209, CAS_210, CAS_232, CAS_233, CAS_234, CAS_235, CAS_714, CAS_716, CAS_717, CAS_719, CAS_720, CAS_722, CAS_862, CAS_863, CAS_864, CAS_865, CAS_866, CAS_867, CAS_878, CAS_879, CAS_880, CAS_881, CAS_888, CAS_889, CAS_890, CAS_891] := by rfl
    rw [hbeq]
    have henv : ({ locs := cBindSlotsFrom 1 1 (makeArgs algTag) ([] : List (Nat × MVal)), st := callerEnv.st, uw := initUw, frameId := 1, nextFrame := 2 } : CEnv) = CEnv.mk (cBindSlotsFrom callerEnv.nextFrame 1 [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] callerEnv.locs) callerEnv.st MirAlloc.initUw callerEnv.nextFrame (callerEnv.nextFrame + 1) := by
      rw [hnf, hlocs]
      rfl
    rw [henv]
    rw [hnf, hlocs]
    have h := hf0 f hf
    rw [hnf, hlocs] at h
    exact h
  rw [hbody]
  simp [cOutcomeOfFrame, andFLocs, lookupL_set_self]

end MirAlloc
