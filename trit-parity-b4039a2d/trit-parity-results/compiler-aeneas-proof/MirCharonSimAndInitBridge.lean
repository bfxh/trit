import MirCharonSimAndPreTotal
import MirAllocInitStateSpecC

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

-- ============================================================
-- did12 pre-loop: bridge from r34 InitStateSpec to the r35
-- arm-level total theorems (bounded-hsep versions).
--
-- Shape (none, none): bb arm.
-- ============================================================

theorem init_bb_total (s : MState) (algTag bitLen : Nat) (ones1 ones2 : List W)
    (hspec : InitStateSpec s bitLen bitLen ones1 none ones2 none)
    (hfit : InitFitOk ones1.length 0 ones2.length 0)
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length) :
    (if bitLen % 64 = 0 then
      ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
        cEvalBody F charonAst_did12 s (makeArgs algTag) =
          Outcome.ok (MVal.en 0 [MVal.prod []])
            (andFState bitLen algTag DO_SELF ones1.length ones1.length ones1 ones2 [] [] 0 ones1.length s)
    else
      ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
        cEvalBody F charonAst_did12 s (makeArgs algTag) =
          Outcome.ok (MVal.en 0 [MVal.prod []])
            (andFState bitLen algTag DO_SELF ones1.length ones1.length ones1 ones2 [] [] 0 ones1.length s)) := by
  obtain ⟨_, _, hmemT, hmemO, hmw1, hmw2, _, _, _, _, _, _, _, _, _⟩ := hspec
  have hDS : DO_SELF = 1048576 := rfl
  have hUS : DU_SELF = 4194304 := rfl
  have hDO : DO_OTHER = 7340032 := rfl
  have hUO : DU_OTHER = 10485760 := rfl
  have hHL : HEAP_LO = 4294967296 := rfl
  have hTS : T_SELF = 65536 := rfl
  have hTO : T_OTHER = 131072 := rfl
  have hfit1 : DO_SELF + 8 * ones1.length ≤ DU_SELF := hfit.bO1
  have hfit1b : DU_SELF + 8 * 0 ≤ DO_OTHER := hfit.bU1
  have hfit2 : DO_OTHER + 8 * ones2.length ≤ DU_OTHER := hfit.bO2
  have hfit2b : DU_OTHER + 8 * 0 ≤ HEAP_LO := hfit.bU2
  have hmlt : bitLen % 64 < 18446744073709551616 := by omega
  have hoc : ones1.length < 18446744073709551616 := by omega
  have hol : ones1.length < 18446744073709551616 := hoc
  have hoc2 : ones2.length < 18446744073709551616 := by omega
  have hol2 : ones2.length < 18446744073709551616 := hoc2
  have hmemT' : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA DO_SELF ones1.length ones1.length, MVal.opt none]) := by
    simpa [triHdrSpec, uoTriSpec, triValA] using hmemT
  have hmemO' : lookupL s.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen), vecValA DO_OTHER ones2.length ones2.length, MVal.opt none]) := by
    simpa [triHdrSpec, uoTriSpec, triValA] using hmemO
  have hones : ∀ i, i < ones1.length → lookupL s.mem (DO_SELF + 8 * i) = some (MVal.u (nthW ones1 i)) :=
    fun i hi => hmw1 i hi
  have hother : ∀ i, i < ones1.length → lookupL s.mem (DO_OTHER + 8 * i) = some (MVal.u (nthW ones2 i)) :=
    fun i hi => hmw2 i (lt_of_lt_of_le hi hleO2)
  have hokOnes : ∀ i, i < ones1.length → heapAddrOk s.live (DO_SELF + 8 * i) = true := by
    intro i hi
    apply heapAddrOk_of_lt
    omega
  have hokOther : ∀ i, i < ones1.length → heapAddrOk s.live (DO_OTHER + 8 * i) = true := by
    intro i hi
    apply heapAddrOk_of_lt
    omega
  have hsepT0 : ∀ i, i < ones1.length → T_SELF ≠ DO_SELF + 8 * i := by
    intro i hi
    omega
  have hsepO0 : ∀ i, i < ones1.length → T_OTHER ≠ DO_SELF + 8 * i := by
    intro i hi
    omega
  have hsepO2a : ∀ i j, i < ones1.length → j < ones1.length → DO_OTHER + 8 * i ≠ DO_SELF + 8 * j := by
    intro i j hi hj
    omega
  exact and_total_bb s algTag bitLen ones1.length ones1.length DO_OTHER ones2.length ones2.length
    ones1 ones2 [] [] 0 hbl hmlt hoc hol hoc2 hol2 halg3 hleO2 hmemT' hmemO'
    hones hother hokOnes hokOther hsepT0 hsepO0 hsepO2a

end MirAlloc