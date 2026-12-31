import MirAllocAndLoopPure

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def OnesMemAt (mem : List (Nat × MVal)) (base n w : Nat) (onesOut ones1 : List W) : Prop :=
  ∀ i, i < n → lookupL mem (base + 8 * i) = some (.u (if i < w then nthW onesOut i else nthW ones1 i))

def PlanesMemAt (mem : List (Nat × MVal)) (base w : Nat) (pushOut : List W) : Prop :=
  ∀ i, i < w → lookupL mem (base + 8 * i) = some (.u (nthW pushOut i))

def PlanesUndef (mem : List (Nat × MVal)) (base n w : Nat) : Prop :=
  ∀ i, w ≤ i → i < n → lookupL mem (base + 8 * i) = some .undef

theorem OnesMemAt_of_memWordsAt (mem : List (Nat × MVal)) (base n : Nat) (onesOut ones1 : List W)
    (hMW : MemWordsAt mem base ones1) (hn : ones1.length = n) :
    OnesMemAt mem base n 0 onesOut ones1 := by
  intro i hi
  have hi1 : i < ones1.length := by omega
  rw [ite_eq_right (by omega : ¬ i < 0)]
  exact hMW i hi1

theorem OnesMemAt_set_other {mem : List (Nat × MVal)} {base n w : Nat} {onesOut ones1 : List W}
    (hM : OnesMemAt mem base n w onesOut ones1) (key : Nat) (val : MVal)
    (hne : ∀ i, i < n → key ≠ base + 8 * i) :
    OnesMemAt (setLocal mem key val) base n w onesOut ones1 := by
  intro i hi
  rw [lookupL_set_ne mem key (base + 8 * i) val (hne i hi)]
  exact hM i hi

theorem OnesMemAt_step {mem : List (Nat × MVal)} {base n w : Nat} {onesOut ones1 : List W}
    (hM : OnesMemAt mem base n w onesOut ones1) (v : W) (hv : nthW onesOut w = v) (hkey : key = base + 8 * w)
    (hn : ones1.length = n) :
    OnesMemAt (setLocal mem key (MVal.u v)) base n (w + 1) onesOut ones1 := by
  intro i hi
  subst key
  by_cases h1 : i < w
  · have hne : base + 8 * w ≠ base + 8 * i := by omega
    rw [lookupL_set_ne mem (base + 8 * w) (base + 8 * i) _ hne]
    rw [ite_eq_left (by omega : i < w + 1)]
    have hm := hM i (by omega : i < n)
    rw [ite_eq_left h1] at hm
    exact hm
  · by_cases h2 : i = w
    · subst i
      rw [lookupL_set_self]
      rw [ite_eq_left (by omega : w < w + 1)]
      rw [← hv]
    · have hne : base + 8 * w ≠ base + 8 * i := by omega
      rw [lookupL_set_ne mem (base + 8 * w) (base + 8 * i) _ hne]
      rw [ite_eq_right (by omega : ¬ i < w + 1)]
      have hm := hM i hi
      rw [ite_eq_right h1] at hm
      exact hm

theorem PlanesMemAt_set_other {mem : List (Nat × MVal)} {base w : Nat} {pushOut : List W}
    (hP : PlanesMemAt mem base w pushOut) (key : Nat) (val : MVal)
    (hne : ∀ i, i < w → key ≠ base + 8 * i) :
    PlanesMemAt (setLocal mem key val) base w pushOut := by
  intro i hi
  rw [lookupL_set_ne mem key (base + 8 * i) val (hne i hi)]
  exact hP i hi

theorem PlanesMemAt_step {mem : List (Nat × MVal)} {base w : Nat} {pushOut : List W}
    (hP : PlanesMemAt mem base w pushOut) (v : W) (hv : nthW pushOut w = v) (hkey : key = base + 8 * w) :
    PlanesMemAt (setLocal mem key (MVal.u v)) base (w + 1) pushOut := by
  intro i hi
  subst key
  by_cases h1 : i < w
  · have hne : base + 8 * w ≠ base + 8 * i := by omega
    rw [lookupL_set_ne mem (base + 8 * w) (base + 8 * i) _ hne]
    exact hP i h1
  · have heq : i = w := by omega
    subst i
    rw [lookupL_set_self]
    rw [← hv]

theorem PlanesUndef_set_other {mem : List (Nat × MVal)} {base n w : Nat}
    (hU : PlanesUndef mem base n w) (key : Nat) (val : MVal)
    (hne : ∀ i, w ≤ i → i < n → key ≠ base + 8 * i) :
    PlanesUndef (setLocal mem key val) base n w := by
  intro i h1 hi
  rw [lookupL_set_ne mem key (base + 8 * i) val (hne i h1 hi)]
  exact hU i h1 hi

theorem PlanesUndef_step {mem : List (Nat × MVal)} {base n w : Nat}
    (hU : PlanesUndef mem base n w) (v : W) (hkey : key = base + 8 * w) :
    PlanesUndef (setLocal mem key (MVal.u v)) base n (w + 1) := by
  intro i h1 hi
  subst key
  have hne : base + 8 * w ≠ base + 8 * i := by omega
  rw [lookupL_set_ne mem (base + 8 * w) (base + 8 * i) _ hne]
  exact hU i (by omega) hi

end MirAlloc
