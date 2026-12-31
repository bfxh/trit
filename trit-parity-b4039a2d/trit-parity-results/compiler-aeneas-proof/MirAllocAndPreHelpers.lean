import MirAllocHeapAcct
import MirAllocAndTopPure
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
theorem specLastMask_shift_pre (bitLen : Nat) (hne : bitLen % 64 ≠ 0) :
    1#64 <<< (bitLen % 64) - 1#64 = specLastMask bitLen := by
  have hmod : (bitLen % 64) = (BitVec.ofNat 64 (bitLen % 64)).toNat := by
    rw [BitVec.toNat_ofNat]
    omega
  rw [hmod]
  exact specLastMask_shift bitLen hne

theorem memWordsAt_frame_of (m_src m_dst : List (Nat × MVal)) (ws : List W) (base b sz : Nat)
    (hMW : MemWordsAt m_src base ws)
    (hivl : ∀ i, i < ws.length → ∀ j, j < sz / 8 → base + 8 * i ≠ b + 8 * j)
    (hfr : ∀ a, (∀ j, j < sz / 8 → a ≠ b + 8 * j) → lookupL m_dst a = lookupL m_src a) :
    MemWordsAt m_dst base ws := by
  intro i hi
  rw [hfr (base + 8 * i) (hivl i hi)]
  exact hMW i hi

theorem preInit_live_bounds (bitLen : Nat) (ones1 ones2 : List W) (u1 u2 : Option (List W)) (q : Nat × Nat)
    (hq : q ∈ (makeInitS bitLen ones1 u1 bitLen ones2 u2).live) :
    q.1 < HEAP_LO ∧ (∀ i : Nat, T_SELF ≠ q.1 + 8 * i) := by
  rcases (makeInitS_live_four bitLen ones1 u1 bitLen ones2 u2 q hq) with h | h | h | h
  · have h1 := congrArg Prod.fst h.1
    dsimp only at h1
    simp only [cDO_SELF, cT_SELF, cHEAP_LO] at h1 ⊢
    refine ⟨?_, ?_⟩
    · omega
    · intro i
      omega
  · have h1 := congrArg Prod.fst h.1
    dsimp only at h1
    simp only [cDU_SELF, cT_SELF, cHEAP_LO] at h1 ⊢
    refine ⟨?_, ?_⟩
    · omega
    · intro i
      omega
  · have h1 := congrArg Prod.fst h.1
    dsimp only at h1
    simp only [cDO_OTHER, cT_SELF, cHEAP_LO] at h1 ⊢
    refine ⟨?_, ?_⟩
    · omega
    · intro i
      omega
  · have h1 := congrArg Prod.fst h.1
    dsimp only at h1
    simp only [cDU_OTHER, cT_SELF, cHEAP_LO] at h1 ⊢
    refine ⟨?_, ?_⟩
    · omega
    · intro i
      omega


end MirAlloc
