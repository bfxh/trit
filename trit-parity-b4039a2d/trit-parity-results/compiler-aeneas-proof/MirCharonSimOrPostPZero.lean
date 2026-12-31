import MirCharonSimOrPostP
import MirCharonSimOrReplZeroSomeFull

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem orL_post_p_zero_all0
    (locs0 : List (Nat × MVal)) (s0 : MState) (nf0 : Nat)
    (f0v f1v : MVal) (r1B l2B l2C l2L w0B w0C w0L : Nat)
    (h1 : lookupL locs0 (encSlot 1 1) = some (MVal.ptr (PRef.mk r1B [] false)))
    (h17 : lookupL locs0 (encSlot 1 17) = some (MVal.opt (some (vecValA l2B l2C l2L))))
    (hmem1 : lookupL s0.mem r1B = some (MVal.prod [f0v, f1v, MVal.opt (some (vecValA w0B w0C w0L))]))
    (hokT : heapAddrOk s0.live r1B = true)
    (hnf0 : 2 ≤ nf0)
    (hl2C_lt : l2C < 18446744073709551616) (hl2L_lt : l2L < 18446744073709551616) (hl2B_lt : l2B < 18446744073709551616)
    (hw0C_lt : w0C < 18446744073709551616) (hw0L_lt : w0L < 18446744073709551616)
    (hw0C0 : w0C ≠ 0)
    (hpilw : pairInLive s0.live w0B (w0C * 8) = true)
    (hr1_disjW : r1B < w0B ∨ w0B + 8 * w0C ≤ r1B)
    (hha1 : heapAddrOk (s0.live.filter (fun q => !(q.1 == w0B))) r1B = true)
    (halign : (BitVec.ofNat 64 l2B).toNat + 8 * l2L = (BitVec.ofNat 64 (l2B + 8 * (BitVec.ofNat 64 (BitVec.ofNat 64 l2L).toNat).toNat)).toNat)
    (hwords0 : ∀ k : Nat, k < l2L → (∃ ew : W, lookupL s0.mem ((BitVec.ofNat 64 l2B).toNat + 8 * k) = some (MVal.u ew) ∧ ew.toNat = 0 ∧ heapAddrOk s0.live ((BitVec.ofNat 64 l2B).toNat + 8 * k) = true))
    (hl2C0 : l2C = 0)
   
  : ∃ eR : CEnv, eR.st = (((((MState.mk (setLocal ((MState.mk (setLocal (uninitWordsFrom (w0B) ((w0C) * 8 / 8) ++ ((s0)).mem) (r1B) (MVal.prod [(f0v), (f1v), MVal.undef])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)]))).mem (r1B) (MVal.prod [(f0v), (f1v), (MVal.opt none)])) ((((s0)).live).filter (fun q => !(q.1 == (w0B)))) ((s0)).nextPtr ((s0)).allocLog (((s0)).freeLog ++ [((w0B), (w0C) * 8)])))))) ∧ eR.uw = initUw ∧ eR.frameId = 1 ∧ eR.nextFrame = nf0 + 1 + 2 * l2L ∧
      (∀ sl : Nat, sl < 1048576 → lookupL eR.locs (encSlot 1 sl) = lookupL (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 107) (vecValA l2B l2C l2L)) (encSlot 1 108) (MVal.ptr (PRef.mk r1B [] false))) (encSlot 1 107) MVal.undef) (encSlot 1 109) (vecValA l2B l2C l2L)) (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 sl)) ∧
      EvalSpec
        (.inStmts [CAS_1608, CAS_1609, CAS_1611, CAS_1612, CAS_1614, CAS_1754, CAS_1755, CAS_1756, CAS_1757,
         CAS_1758, CAS_1759, CAS_1770, CAS_1771, CAS_1772, CAS_1773, CAS_1780, CAS_1781, CAS_1782, CAS_1783]
          (CEnv.mk locs0 s0 initUw 1 nf0))
        (.cRet (CEnv.mk (setLocal (setLocal (setLocal (setLocal eR.locs (encSlot 1 106) (MVal.prod [])) (encSlot 1 111) (MVal.prod [])) (encSlot 1 111) MVal.undef) (encSlot 1 0) (MVal.en 0 [MVal.prod []])) eR.st initUw 1 eR.nextFrame)) := by
  let V : MVal := vecValA l2B l2C l2L
  let P : MVal := MVal.ptr (PRef.mk r1B [] false)
  let l0' : List (Nat × MVal) := setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))
  let lA : List (Nat × MVal) := setLocal l0' (encSlot 1 107) V
  let lB : List (Nat × MVal) := setLocal lA (encSlot 1 108) P
  let lB' : List (Nat × MVal) := setLocal lB (encSlot 1 107) MVal.undef
  let lC : List (Nat × MVal) := setLocal lB' (encSlot 1 109) V
  let lD : List (Nat × MVal) := setLocal (setLocal lC (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef
  let cE : CEnv := CEnv.mk lD s0 initUw 1 nf0
  obtain ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, hru⟩ :=
    ru_all0_some_lift_zero_user_full cE hnf0 f0v f1v r1B l2B l2C l2L w0B w0C w0L hl2C_lt hl2L_lt hl2B_lt hw0C_lt hw0L_lt hmem1 hokT hw0C0 hpilw hr1_disjW hha1 halign hwords0 hl2C0
  have hD17 : lookupL lD (encSlot 1 17) = some (MVal.opt (some MVal.undef)) := by
    show lookupL (setLocal (setLocal lC (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 17) = _
    rw [lookupL_set_ne _ (encSlot 1 109) (encSlot 1 17) MVal.undef (by decide)]
    rw [lookupL_set_ne _ (encSlot 1 108) (encSlot 1 17) MVal.undef (by decide)]
    show lookupL (setLocal lB' (encSlot 1 109) V) (encSlot 1 17) = _
    rw [lookupL_set_ne lB' (encSlot 1 109) (encSlot 1 17) V (by decide)]
    show lookupL (setLocal lB (encSlot 1 107) MVal.undef) (encSlot 1 17) = _
    rw [lookupL_set_ne lB (encSlot 1 107) (encSlot 1 17) MVal.undef (by decide)]
    show lookupL (setLocal lA (encSlot 1 108) P) (encSlot 1 17) = _
    rw [lookupL_set_ne lA (encSlot 1 108) (encSlot 1 17) P (by decide)]
    show lookupL (setLocal l0' (encSlot 1 107) V) (encSlot 1 17) = _
    rw [lookupL_set_ne l0' (encSlot 1 107) (encSlot 1 17) V (by decide)]
    show lookupL (setLocal locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))) (encSlot 1 17) = _
    exact lookupL_set_self locs0 (encSlot 1 17) (MVal.opt (some MVal.undef))
  have hD107 : lookupL lD (encSlot 1 107) = some MVal.undef := by
    show lookupL (setLocal (setLocal lC (encSlot 1 108) MVal.undef) (encSlot 1 109) MVal.undef) (encSlot 1 107) = _
    rw [lookupL_set_ne _ (encSlot 1 109) (encSlot 1 107) MVal.undef (by decide)]
    rw [lookupL_set_ne _ (encSlot 1 108) (encSlot 1 107) MVal.undef (by decide)]
    show lookupL (setLocal lB' (encSlot 1 109) V) (encSlot 1 107) = _
    rw [lookupL_set_ne lB' (encSlot 1 109) (encSlot 1 107) V (by decide)]
    show lookupL (setLocal lB (encSlot 1 107) MVal.undef) (encSlot 1 107) = _
    exact lookupL_set_self lB (encSlot 1 107) MVal.undef
  have heR_17 : lookupL eR.locs (encSlot 1 17) = some (MVal.opt (some MVal.undef)) := by
    rw [heR_locs 17 (by decide)]
    exact hD17
  have heR_107 : lookupL eR.locs (encSlot 1 107) = some MVal.undef := by
    rw [heR_locs 107 (by decide)]
    exact hD107
  have heval := orL_post_p_core locs0 s0 nf0 f0v f1v r1B l2B l2C l2L w0B w0C w0L h1 h17 hmem1 hokT
    eR heR_17 heR_107 hru
  exact ⟨eR, heR_st, heR_uw, heR_fid, heR_nf, heR_locs, heval⟩

end MirAlloc
