import MirAllocUStepChain
import MirAllocHeapLemmas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem heapWordInLive_of_mem (live : List (Nat × Nat)) (b sz a : Nat)
    (hmem : (b, sz) ∈ live) (hlo : b ≤ a) (hhi : a + 8 ≤ b + sz) :
    heapWordInLive live a = true := by
  induction live with
  | nil => simp at hmem
  | cons hd rest ih =>
      obtain ⟨b0, sz0⟩ := hd
      have hcases : ((b0 ≤ a) && (a + 8 ≤ b0 + sz0)) = true ∨
          ((b0 ≤ a) && (a + 8 ≤ b0 + sz0)) = false := by
        cases ((b0 ≤ a) && (a + 8 ≤ b0 + sz0)) with
        | true => exact Or.inl rfl
        | false => exact Or.inr rfl
      cases hcases with
      | inl ht =>
          simp [heapWordInLive, ht]
      | inr hf =>
          have hmem' : (b, sz) ∈ rest := by
            have hm : (b, sz) = (b0, sz0) ∨ (b, sz) ∈ rest := by simpa using hmem
            cases hm with
            | inl heq =>
                have h1 : b = b0 := congrArg Prod.fst heq
                have h2 : sz = sz0 := congrArg Prod.snd heq
                have hlt1 : b0 ≤ a := by omega
                have hlt2 : a + 8 ≤ b0 + sz0 := by omega
                have ht2 : ((b0 ≤ a) && (a + 8 ≤ b0 + sz0)) = true := by simp [hlt1, hlt2]
                rw [hf] at ht2
                simp at ht2
            | inr ht => exact ht
          have hrec := ih hmem'
          simp [heapWordInLive, hf, hrec]

theorem heapAddrOk_of_lt (live : List (Nat × Nat)) (a : Nat) (h : a < HEAP_LO) :
    heapAddrOk live a = true := by
  unfold heapAddrOk
  rw [ite_eq_left h]

theorem heapAddrOk_of_live_word (live : List (Nat × Nat)) (b sz a : Nat)
    (hmem : (b, sz) ∈ live) (hlo : b ≤ a) (hhi : a + 8 ≤ b + sz) :
    heapAddrOk live a = true := by
  unfold heapAddrOk
  by_cases h : a < HEAP_LO
  · rw [ite_eq_left h]
  · rw [ite_eq_right h]
    exact heapWordInLive_of_mem live b sz a hmem hlo hhi

end MirAlloc
