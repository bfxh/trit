import MirCharonSimReplaceUnknowns

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 400000000
set_option maxRecDepth 100000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

theorem ru_exact_total (s : MState) (f0v f1v : MVal) (r1B l2B l2C l2L : Nat) (hl2C_lt : l2C < 18446744073709551616) (hl2L_lt : l2L < 18446744073709551616) (hl2B_lt : l2B < 18446744073709551616) (hmem1 : lookupL s.mem r1B = some ((MVal.prod [(f0v), (f1v), (MVal.opt none)]))) (hr1_ha : heapAddrOk s.live r1B = true) (halign0 : ((BitVec.ofNat 64 ((l2B)))).toNat + 8 * l2L = ((BitVec.ofNat 64 ((l2B) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 l2L)).toNat))).toNat))).toNat) (hwords : ∀ k : Nat, k < l2L → (∃ ew : W, lookupL s.mem (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * k) = some (MVal.u ew) ∧ heapAddrOk s.live (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * k) = true)) (hl2C0 : l2C ≠ 0) (hpil2 : pairInLive s.live l2B (l2C * 8) = true) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F → cEvalBody F (charonAst_did34) s (([(MVal.ptr (PRef.mk (r1B) [] (false))), (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (l2B) [] (false))), (MVal.u ((BitVec.ofNat 64 l2C))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 l2L)))])])) =
      (if (∀ k : Nat, k < l2L → (∃ ew : W, lookupL s.mem (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0)) then (Outcome.ok (MVal.prod []) (MState.mk (uninitWordsFrom (l2B) ((l2C) * 8 / 8) ++ ((((MState.mk (setLocal s.mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) s.live s.nextPtr s.allocLog s.freeLog)))).mem) ((((((MState.mk (setLocal s.mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) s.live s.nextPtr s.allocLog s.freeLog)))).live).filter (fun q => !(q.1 == (l2B)))) ((((MState.mk (setLocal s.mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) s.live s.nextPtr s.allocLog s.freeLog)))).nextPtr ((((MState.mk (setLocal s.mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) s.live s.nextPtr s.allocLog s.freeLog)))).allocLog (((((MState.mk (setLocal s.mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) s.live s.nextPtr s.allocLog s.freeLog)))).freeLog ++ [((l2B), (l2C) * 8)]))) else (Outcome.ok (MVal.prod []) (MState.mk (setLocal s.mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (l2B) [] (false))), (MVal.u ((BitVec.ofNat 64 l2C))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 l2L)))])))])) s.live s.nextPtr s.allocLog s.freeLog))) := by
  classical
  by_cases hz : (∀ k : Nat, k < l2L → (∃ ew : W, lookupL s.mem (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0))
  · rw [ite_eq_left hz]
    apply ru_all0_exact s f0v f1v r1B l2B l2C l2L hl2C_lt hl2L_lt hl2B_lt hmem1 hr1_ha halign0 ?_ hl2C0 hpil2
    intro k hk
    obtain ⟨ew, hlu, h0⟩ := hz k hk
    obtain ⟨ew2, hlu2, ha2⟩ := hwords k hk
    rw [hlu] at hlu2
    have he : ew = ew2 := by
      have hv : MVal.u ew = MVal.u ew2 := Option.some.inj hlu2
      cases hv
      rfl
    subst he
    exact ⟨ew, hlu, h0, ha2⟩
  · rw [ite_eq_right hz]
    have hex : ∃ j : Nat, j < l2L ∧ (∃ ew : W, lookupL s.mem (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * j) = some (MVal.u ew) ∧ ew.toNat ≠ 0) := by
      by_contra hno
      apply hz
      intro k hk
      obtain ⟨ew, hlu, ha⟩ := hwords k hk
      refine ⟨ew, hlu, ?_⟩
      by_contra hn
      exact hno ⟨k, hk, ew, hlu, hn⟩
    let j := Nat.find hex
    have hspec := Nat.find_spec hex
    have hmin : ∀ k : Nat, k < j → ¬ (k < l2L ∧ (∃ ew : W, lookupL s.mem (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat ≠ 0)) := by
      intro k hk
      exact Nat.find_min hex hk
    have hpre0 : ∀ k : Nat, k < j → (∃ ew : W, lookupL s.mem (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s.live (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * k) = true) := by
      intro k hk
      obtain ⟨ew, hlu, ha⟩ := hwords k (by omega)
      have hnz : ¬ (∃ ew : W, lookupL s.mem (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat ≠ 0) := fun hc => hmin k hk ⟨by omega, hc⟩
      refine ⟨ew, hlu, ?_, ha⟩
      by_contra hne
      exact hnz ⟨ew, hlu, hne⟩
    have hltj : ((BitVec.ofNat 64 ((l2B)))).toNat + 8 * j < ((BitVec.ofNat 64 ((l2B) + 8 * ((BitVec.ofNat 64 (((BitVec.ofNat 64 l2L)).toNat))).toNat))).toNat := by
      have hL : (BitVec.ofNat 64 l2L).toNat = l2L := by simp [BitVec.toNat_ofNat, Nat.mod_eq_of_lt hl2L_lt]
      have hB : (BitVec.ofNat 64 l2B).toNat = l2B := by simp [BitVec.toNat_ofNat, Nat.mod_eq_of_lt hl2B_lt]
      simp only [hL, hB] at halign0
      simp only [hL, hB]
      have hlt2 : l2B + 8 * l2L < 18446744073709551616 := by
        rw [halign0]
        exact (BitVec.ofNat 64 (l2B + 8 * l2L)).isLt
      have hb : (BitVec.ofNat 64 (l2B + 8 * l2L)).toNat = l2B + 8 * l2L := by
        rw [BitVec.toNat_ofNat]
        exact Nat.mod_eq_of_lt hlt2
      rw [hb]
      omega
    have hj0 : ∃ ew : W, lookupL s.mem (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * j) = some (MVal.u ew) ∧ ew.toNat ≠ 0 ∧ heapAddrOk s.live (((BitVec.ofNat 64 ((l2B)))).toNat + 8 * j) = true := by
      obtain ⟨ew, hlu, hnz⟩ := hspec.2
      obtain ⟨ew2, hlu2, ha⟩ := hwords j hspec.1
      rw [hlu] at hlu2
      have hv : MVal.u ew = MVal.u ew2 := Option.some.inj hlu2
      cases hv
      exact ⟨ew, hlu, hnz, ha⟩
    obtain ⟨f0, hf0⟩ := ru_hasnz_exact s f0v f1v r1B l2B l2C l2L hl2C_lt hl2L_lt hl2B_lt hmem1 hr1_ha j hltj hpre0 hj0
    exact ⟨f0, hf0⟩

end MirAlloc
