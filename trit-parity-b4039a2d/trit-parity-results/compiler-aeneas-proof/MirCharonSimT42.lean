import MirCharonSimT40

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem match_fat_ne_deref {v : MVal} {r : PRef} (hnf : ∀ sb ln, v ≠ MVal.fat sb ln) :
    (match v with | MVal.fat _ _ => some v | _ => some (MVal.ptr r)) = some (MVal.ptr r) := by
  cases v with
  | fat sb ln => exact absurd rfl (hnf sb ln)
  | undef => rfl
  | u x => rfl
  | u32 x => rfl
  | b x => rfl
  | ptr x => rfl
  | prod x => rfl
  | opt x => rfl
  | en a b => rfl

theorem match_some_id (o : Option MVal) : (match o with | some bv => some bv | none => none) = o := by
  cases o <;> rfl

theorem addrOfPlace_deref' (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (r : PRef) (v : MVal)
    (h : lookupL locs slot = some (MVal.ptr r)) (hr : readAtRef s locs r = some v)
    (hnf : ∀ sb ln, v ≠ MVal.fat sb ln) :
    addrOfPlace s locs (PPlace.mk slot [PStep.deref]) = some (MVal.ptr r) := by
  unfold addrOfPlace
  rw [h]
  simp only [goPlace, hr]

theorem readAtRef_field1_of_self {s : MState} {locs : List (Nat × MVal)} {a b c : MVal}
    (h : readAtRef s locs (PRef.mk T_SELF [] false) = some (MVal.prod [a, b, c])) :
    readAtRef s locs (PRef.mk T_SELF [PStep.field 1] false) = some b := by
  have hm : lookupL s.mem 65536 = some (MVal.prod [a, b, c]) := by
    unfold readAtRef at h
    simp only [PRef.localRoot, PRef.baseAddr, PRef.path, Bool.false_eq_true, reduceIte,
      heapAddrOk, HEAP_LO, T_SELF, Nat.reduceLT, Bool.not_true, readPurePath] at h
    cases hq : lookupL s.mem 65536 with
    | none => rw [hq] at h; simp at h
    | some bv =>
        rw [hq] at h
        exact h
  simp [readAtRef, heapAddrOk, HEAP_LO, T_SELF, readPurePath, getField, nthOpt, hm]

theorem readAtRef_deref_v1f0 {s : MState} {locs : List (Nat × MVal)} {slot : Nat} {r : PRef} {x : MVal}
    (hl : lookupL locs slot = some (MVal.ptr r))
    (hr : readAtRef s locs r = some (MVal.opt (some x)))
    (hnf : ∀ sb ln, x ≠ MVal.fat sb ln) :
    addrOfPlace s locs (PPlace.mk slot [PStep.deref, PStep.variant 1, PStep.field 0]) =
      some (MVal.ptr { r with path := r.path ++ [PStep.variant 1] ++ [PStep.field 0] }) := by
  unfold addrOfPlace
  rw [hl]
  simp only []
  have hg : goPlace s locs (some (PRef.mk slot [] true)) none (MVal.ptr r)
      [PStep.deref, PStep.variant 1, PStep.field 0] =
      some (some { r with path := r.path ++ [PStep.variant 1] ++ [PStep.field 0] }, x) := by
    simp [goPlace, hr, projVariant, getField, nthOpt, addPath]
  rw [hg]
  simp only []

end MirAlloc
