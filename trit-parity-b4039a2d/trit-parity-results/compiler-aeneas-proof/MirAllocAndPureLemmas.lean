import MirAllocUCallChain

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def setW (ws : List W) (i : Nat) (v : W) : List W :=
  match ws, i with
  | [], _ => []
  | _ :: rest, 0 => v :: rest
  | x :: rest, j + 1 => x :: setW rest j v

theorem setW_length (ws : List W) (i : Nat) (v : W) : (setW ws i v).length = ws.length := by
  induction ws generalizing i with
  | nil => rfl
  | cons x rest ih =>
      cases i with
      | zero => rfl
      | succ j => simp [setW, ih]

theorem nthW_setW_eq (ws : List W) (i : Nat) (v : W) (h : i < ws.length) :
    nthW (setW ws i v) i = v := by
  induction ws generalizing i with
  | nil => simp at h
  | cons x rest ih =>
      cases i with
      | zero => simp [setW, nthW]
      | succ j =>
          have hj : j < rest.length := by simpa using h
          have ihj := ih j hj
          simp only [setW, nthW, List.getElem?_cons_succ] at ihj ⊢
          exact ihj

theorem nthW_setW_ne (ws : List W) (i j : Nat) (v : W) (hne : i ≠ j) :
    nthW (setW ws i v) j = nthW ws j := by
  induction ws generalizing i j with
  | nil => rfl
  | cons x rest ih =>
      cases i with
      | zero =>
          cases j with
          | zero => exact absurd rfl hne
          | succ k => rfl
      | succ m =>
          cases j with
          | zero => rfl
          | succ k =>
              simp only [setW, nthW, List.getElem?_cons_succ]
              have ihm := ih m k (by omega)
              exact ihm

theorem list_eq_of_nthW (ws1 ws2 : List W) (hlen : ws1.length = ws2.length)
    (hnth : ∀ i, i < ws1.length → nthW ws1 i = nthW ws2 i) : ws1 = ws2 := by
  induction ws1 generalizing ws2 with
  | nil =>
      cases ws2 with
      | nil => rfl
      | cons b bs => simp at hlen
  | cons a rest ih =>
      cases ws2 with
      | nil => simp at hlen
      | cons b bs =>
          have hlen' : rest.length = bs.length := by simpa using hlen
          have hhead : a = b := by
            have h0 := hnth 0 (by simp)
            simpa [nthW] using h0
          have htail : rest = bs := by
            apply ih (ws2 := bs) hlen'
            intro i hi
            have h := hnth (i + 1) (by simp; omega)
            simpa [nthW] using h
          subst hhead
          subst htail
          rfl

theorem lookupL_app_some_a {l1 l2 : List (Nat × MVal)} {a : Nat} {v : MVal}
    (h : lookupL l1 a = some v) : lookupL (l1 ++ l2) a = some v := by
  induction l1 with
  | nil => simp [lookupL] at h
  | cons hd rest ih =>
      obtain ⟨j, w⟩ := hd
      by_cases hj : j = a
      · subst j
        simp [lookupL] at h ⊢
        exact h
      · simp only [List.cons_append, lookupL, hj, ↓reduceIte] at h ⊢
        exact ih h

def MemWordsAt (mem : List (Nat × MVal)) (base : Nat) (ws : List W) : Prop :=
  ∀ i, i < ws.length → lookupL mem (base + 8 * i) = some (.u (nthW ws i))

theorem memWordsAt_of_wordsAt (ws : List W) (base : Nat) :
    MemWordsAt (wordsAt base ws) base ws := by
  intro i hi
  exact lookupL_wordsAt_self ws base i hi

theorem memWordsAt_append_left {l1 l2 : List (Nat × MVal)} {base : Nat} {ws : List W}
    (h : MemWordsAt l1 base ws) : MemWordsAt (l1 ++ l2) base ws := by
  intro i hi
  exact lookupL_app_some_a (h i hi)

theorem memWordsAt_cons {l : List (Nat × MVal)} {base : Nat} {ws : List W}
    (h : MemWordsAt l base ws) (x : Nat × MVal)
    (hne : ∀ i, i < ws.length → x.1 ≠ base + 8 * i) :
    MemWordsAt (x :: l) base ws := by
  intro i hi
  have hx : x.1 ≠ base + 8 * i := hne i hi
  simp only [lookupL, hx, ↓reduceIte]
  exact h i hi

theorem memWordsAt_set_same {mem : List (Nat × MVal)} {base : Nat} {ws : List W}
    (h : MemWordsAt mem base ws) (i : Nat) (v : W) (hi : i < ws.length) :
    MemWordsAt (setLocal mem (base + 8 * i) (MVal.u v)) base (setW ws i v) := by
  intro j hj
  rw [setW_length] at hj
  by_cases hji : j = i
  · subst j
    rw [nthW_setW_eq ws i v hi]
    exact lookupL_set_self mem (base + 8 * i) (MVal.u v)
  · rw [nthW_setW_ne ws i j v (Ne.symm hji)]
    have hne : base + 8 * i ≠ base + 8 * j := by omega
    have hset : lookupL (setLocal mem (base + 8 * i) (MVal.u v)) (base + 8 * j) =
        lookupL mem (base + 8 * j) := lookupL_set_ne mem (base + 8 * i) (base + 8 * j) (MVal.u v) hne
    rw [hset]
    exact h j hj

theorem memWordsAt_set_other {mem : List (Nat × MVal)} {base : Nat} {ws : List W}
    (h : MemWordsAt mem base ws) (key : Nat) (val : MVal)
    (hne : ∀ i, i < ws.length → key ≠ base + 8 * i) :
    MemWordsAt (setLocal mem key val) base ws := by
  intro i hi
  have hk := hne i hi
  rw [lookupL_set_ne mem key (base + 8 * i) val hk]
  exact h i hi

theorem wordsWList_of_memWordsAt {mem : List (Nat × MVal)} {base : Nat} {ws : List W}
    (h : MemWordsAt mem base ws) : wordsWList mem base ws.length = some ws :=
  wordsWList_eq_of_lookup mem base ws h

theorem wordsWList_to_memWordsAt {mem : List (Nat × MVal)} (base : Nat) (ws : List W)
    (h : wordsWList mem base ws.length = some ws) : MemWordsAt mem base ws := by
  induction ws generalizing base with
  | nil => intro i hi; simp at hi
  | cons w rest ih =>
      cases hlb : lookupL mem base with
      | none => simp [wordsWList, hlb] at h
      | some mv =>
          cases mv with
          | u w' =>
              cases hr : wordsWList mem (base + 8) rest.length with
              | none => simp [wordsWList, hlb, hr] at h
              | some ws' =>
                  have hh : some (w' :: ws') = some (w :: rest) := by
                    simpa [wordsWList, hlb, hr] using h
                  simp only [Option.some.injEq, List.cons.injEq] at hh
                  obtain ⟨hx, htl⟩ := hh
                  subst w'
                  subst ws'
                  intro i hi
                  cases i with
                  | zero =>
                      have h0 : lookupL mem (base + 8 * 0) = some (.u w) := by
                        simpa using hlb
                      simpa [nthW] using h0
                  | succ j =>
                      have ihj := ih (base := base + 8) (i := j) hr (by simpa using hi)
                      have heq : (base + 8) + 8 * j = base + 8 * (j + 1) := by omega
                      rw [heq] at ihj
                      simpa [nthW] using ihj
          | _ => simp [wordsWList, hlb] at h

theorem sideEntries_ones_memWordsAt (bitLen triAddr onesBase : Nat) (onesWs : List W) (onesCap : Nat)
    (unkBase : Nat) (unkWs : Option (List W)) (unkCap : Nat)
    (hcap : onesCap = onesWs.length) (htri : ∀ i, i < onesWs.length → triAddr ≠ onesBase + 8 * i) :
    MemWordsAt (sideEntries bitLen triAddr onesBase onesWs onesCap unkBase unkWs unkCap).2 onesBase onesWs := by
  by_cases h0 : onesCap = 0
  · have hws0 : onesWs = [] := by
      apply List.eq_nil_of_length_eq_zero
      omega
    subst hws0
    intro i hi
    simp at hi
  · have hm : (sideEntries bitLen triAddr onesBase onesWs onesCap unkBase unkWs unkCap).2 =
        (triAddr, triValA bitLen onesBase onesCap onesWs.length
          (match unkWs with | none => none | some ws => some (unkBase, unkCap, ws.length))) ::
          ((wordsAt onesBase onesWs ++ undefWordsRange onesBase onesWs.length onesCap) ++
            (match unkWs with
             | none => []
             | some ws => if unkCap = 0 then [] else wordsAt unkBase ws ++ undefWordsRange unkBase ws.length unkCap)) := by
      simp only [sideEntries, h0, ↓reduceIte] <;> rfl
    rw [hm]
    apply memWordsAt_cons
    · apply memWordsAt_append_left
      exact memWordsAt_append_left (memWordsAt_of_wordsAt onesWs onesBase)
    · intro i hi
      have ht := htri i hi
      exact ht


theorem bv64_toNat_ofNat_lt (x : Nat) (hx : x < 18446744073709551616) :
    (BitVec.ofNat 64 x).toNat = x := by
  rw [BitVec.toNat_ofNat]
  exact Nat.mod_eq_of_lt hx

theorem specLastMask_shift (bitLen : Nat) (hne : bitLen % 64 ≠ 0) :
    BitVec.shiftLeft (BitVec.ofNat 64 1) ((BitVec.ofNat 64 (bitLen % 64)).toNat) - BitVec.ofNat 64 1 =
      specLastMask bitLen := by
  have hmod : (BitVec.ofNat 64 (bitLen % 64)).toNat = bitLen % 64 := by
    rw [BitVec.toNat_ofNat]
    omega
  rw [hmod]
  unfold specLastMask
  rw [ite_eq_right hne]
  apply BitVec.toNat_inj.mp
  rw [BitVec.shiftLeft_eq, BitVec.toNat_sub, BitVec.toNat_shiftLeft]
  simp only [BitVec.toNat_ofNat]
  have hlt : bitLen % 64 < 64 := Nat.mod_lt _ (by decide)
  have hpow : (2:Nat) ^ (bitLen % 64) ≤ (2:Nat) ^ 63 := Nat.pow_le_pow_right (by decide) (by omega)
  have hc_pos : 0 < (2:Nat) ^ (bitLen % 64) := Nat.pow_pos (by decide)
  have hshift : (1:Nat) <<< (bitLen % 64) = 2 ^ (bitLen % 64) := by
    rw [Nat.shiftLeft_eq]
    simp
  rw [hshift]
  have hc_lt : (2:Nat) ^ (bitLen % 64) < 18446744073709551616 := by omega
  have h2mod := Nat.mod_eq_of_lt hc_lt
  have h1mod : (1:Nat) % 18446744073709551616 = 1 := by omega
  rw [h2mod, h1mod]
  omega

theorem specLastMask_zero_mod (bitLen : Nat) (h : bitLen % 64 = 0) :
    specLastMask bitLen = BitVec.ofNat 64 18446744073709551615 := by
  unfold specLastMask
  rw [ite_eq_left h]

theorem ceil64_div_eq (bitLen : Nat) :
    (if bitLen % 64 = 0 then bitLen / 64 else bitLen / 64 + 1) = (bitLen + 63) / 64 := by
  by_cases h : bitLen % 64 = 0
  · simp [h]
    omega
  · simp [h]
    omega

theorem words_div64_eq (bitLen : Nat) :
    (if (bitLen % 64) > 0 then bitLen / 64 + 1 else bitLen / 64) = (bitLen + 63) / 64 := by
  have hdiv := Nat.div_add_mod bitLen 64
  have hlt : bitLen % 64 < 64 := Nat.mod_lt _ (by decide)
  by_cases h : bitLen % 64 = 0
  · simp [h]
    omega
  · rw [ite_eq_left (by omega : bitLen % 64 > 0)]
    omega

end MirAlloc
