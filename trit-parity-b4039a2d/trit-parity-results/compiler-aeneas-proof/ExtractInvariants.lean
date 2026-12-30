import ExtractLenProof
import TritFormal.TriPlaneHeapAssignDispatch
import TritFormal.TriPlaneHeapTail
import TritFormal.TriPlaneHeapNot
import TritFormal.TriPlaneBinary
import TritFormal.TriPlaneHeapAssignKBridge
import TritFormal.TriPlaneSetBridge
import TritFormal.TriPlaneHeapReplaceUnknowns

namespace ExtractInvariants

open Aeneas Aeneas.Std Result ControlFlow Error
open ExtractLocalProof ExtractPackedProof ExtractLenProof
open TriPlane
open TriPlane.HeapVec

section WordCountArith

theorem wordCount_mul_ge (len : Nat) : len ≤ wordCount len * 64 := by
  unfold wordCount
  have h := Nat.div_add_mod (len + 63) 64
  have hmod : (len + 63) % 64 < 64 := Nat.mod_lt _ (by decide)
  omega

theorem wordCount_pred_mul_lt {len : Nat} (hpos : 0 < len) :
    (wordCount len - 1) * 64 < len := by
  unfold wordCount
  have h := Nat.div_add_mod (len + 63) 64
  have hmod : (len + 63) % 64 < 64 := Nat.mod_lt _ (by decide)
  omega

theorem lastWord_of_ge {len i : Nat} (hge : len ≤ i)
    (hwlt : i / 64 < wordCount len) : i / 64 + 1 = wordCount len := by
  have hmod : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdiv := Nat.div_add_mod i 64
  by_cases hzero : len = 0
  · subst hzero
    simp [wordCount] at hwlt
  · have hpos : 0 < len := Nat.pos_of_ne_zero hzero
    have hpred := wordCount_pred_mul_lt hpos
    by_contra hne
    have hlt : i / 64 + 1 < wordCount len := by omega
    have hle : i / 64 + 1 ≤ wordCount len - 1 := by omega
    have hmul : (i / 64 + 1) * 64 ≤ (wordCount len - 1) * 64 :=
      Nat.mul_le_mul_right 64 hle
    have hi : i < (i / 64 + 1) * 64 := by omega
    omega

theorem last_word_maskWidth_eq (len w : Nat) (h : w + 1 = wordCount len) :
    w * 64 + maskWidth len = len := by
  unfold wordCount at h
  unfold maskWidth
  have hdiv := Nat.div_add_mod len 64
  have hmod : len % 64 < 64 := Nat.mod_lt _ (by decide)
  by_cases hr : len % 64 = 0
  · simp only [hr, ite_true] at h ⊢
    rw [hr] at hdiv
    omega
  · simp only [hr, ite_false] at h ⊢
    omega

theorem maskWidth_le_mod_of_ge {len i : Nat} (hge : len ≤ i)
    (hwlt : i / 64 < wordCount len) : maskWidth len ≤ i % 64 := by
  have hlast := lastWord_of_ge hge hwlt
  have hwidth := last_word_maskWidth_eq len (i / 64) hlast
  have hmod : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hdiv := Nat.div_add_mod i 64
  omega

end WordCountArith

section Constructors

/-- Apply Rust `last_mask(len)` to the last word of `wordCount len` words. -/
def truncateAndMask (ones : WordVec) (len : Nat) : WordVec :=
  List.ofFn (fun w : Fin (wordCount len) =>
    let x := ones.getD w.val 0
    if w.val + 1 = wordCount len then x &&& lastMask len else x)

theorem truncateAndMask_length (ones : WordVec) (len : Nat) :
    (truncateAndMask ones len).length = wordCount len := by
  simp [truncateAndMask]

theorem truncateAndMask_tailZero (ones : WordVec) (len : Nat) :
    ∀ i, len ≤ i → heapBitAt (truncateAndMask ones len) i = false := by
  intro i hi
  by_cases hw : i / 64 < (truncateAndMask ones len).length
  · have hw' : i / 64 < wordCount len := by
      simpa [truncateAndMask_length] using hw
    have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
    have hbit := heapBitAt_mul_add (truncateAndMask ones len) (i / 64) (i % 64) hw hj
    rw [Nat.div_add_mod] at hbit
    rw [hbit]
    have hlast := lastWord_of_ge hi hw'
    have hget : (truncateAndMask ones len)[i / 64] =
        (ones.getD (i / 64) 0 &&& lastMask len) := by
      simp [truncateAndMask, hlast]
    rw [hget]
    rw [lastMask_and_getLsbD _ _ _ hj]
    have hmw := maskWidth_le_mod_of_ge hi hw'
    simp [Nat.not_lt_of_ge hmw]
  · unfold heapBitAt
    rw [List.getElem?_eq_none (Nat.le_of_not_lt hw)]

/-- HeapVec model of `TriVec::try_from_binary`. -/
def heapTryFromBinary (ones : WordVec) (len : Nat) :
    Except TriVecError HeapVec :=
  if h : wordCount len ≤ ones.length then
    .ok { len := len, ones := truncateAndMask ones len, unknowns := none }
  else
    .error (.planeTooSmall len (wordCount len) ones.length)

theorem heapTryFromBinary_wellFormed (ones : WordVec) (len : Nat) (h : HeapVec)
    (hr : heapTryFromBinary ones len = .ok h) : h.WellFormed := by
  unfold heapTryFromBinary at hr
  split at hr
  · simp only [Except.ok.injEq] at hr
    subst hr
    constructor
    · simp [HeapVec.WellFormed, truncateAndMask_length]
    · intro p hp
      simp at hp
  · simp at hr

theorem heapTryFromBinary_tailZero (ones : WordVec) (len : Nat) (h : HeapVec)
    (hr : heapTryFromBinary ones len = .ok h) : h.TailZero := by
  unfold heapTryFromBinary at hr
  split at hr
  · simp only [Except.ok.injEq] at hr
    subst hr
    constructor
    · intro i hi
      simpa [HeapVec.onesBit] using truncateAndMask_tailZero ones len i hi
    · intro i hi
      simp [HeapVec.unknownBit, HeapVec.optionBit]
  · simp at hr

/-- HeapVec model of `TriVec::from_bools`. -/
def boolWord (bits : List Bool) (w : Nat) : Word64 :=
  pack (fun j : Fin 64 =>
    if h : w * 64 + j.val < bits.length then bits[w * 64 + j.val] else false)

def heapFromBools (bits : List Bool) : HeapVec :=
  { len := bits.length,
    ones := List.ofFn (fun w : Fin (wordCount bits.length) => boolWord bits w.val),
    unknowns := none }

theorem heapFromBools_wellFormed (bits : List Bool) : (heapFromBools bits).WellFormed := by
  constructor
  · simp [heapFromBools, HeapVec.WellFormed]
  · intro p hp
    simp [heapFromBools] at hp

theorem heapFromBools_tailZero (bits : List Bool) : (heapFromBools bits).TailZero := by
  constructor
  · intro i hi
    unfold HeapVec.onesBit
    by_cases hw : i / 64 < (heapFromBools bits).ones.length
    · have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
      have hbit := heapBitAt_mul_add (heapFromBools bits).ones (i / 64) (i % 64)
        (by simpa [heapFromBools] using hw) hj
      rw [Nat.div_add_mod] at hbit
      rw [hbit]
      have hget : (heapFromBools bits).ones[i / 64] = boolWord bits (i / 64) := by
        simp [heapFromBools]
      rw [hget]
      unfold boolWord
      rw [pack_getLsbD _ _ hj]
      have hidx : i / 64 * 64 + i % 64 = i := by
        have h := Nat.div_add_mod i 64
        omega
      have hi' : bits.length ≤ i := by simpa [heapFromBools] using hi
      simp [hidx, Nat.not_lt_of_ge hi']
    · unfold heapBitAt
      rw [List.getElem?_eq_none (Nat.le_of_not_lt hw)]
  · intro i hi
    simp [HeapVec.unknownBit, HeapVec.optionBit, heapFromBools]

/-- HeapVec model of `TriVec::from_ternary`. -/
def ternaryOnesWord (values : List Ternary) (w : Nat) : Word64 :=
  pack (fun j : Fin 64 =>
    if h : w * 64 + j.val < values.length then
      decide (values[w * 64 + j.val] = .True)
    else
      false)

def ternaryUnknownWord (values : List Ternary) (w : Nat) : Word64 :=
  pack (fun j : Fin 64 =>
    if h : w * 64 + j.val < values.length then
      decide (values[w * 64 + j.val] = .Unknown)
    else
      false)

def heapFromTernary (values : List Ternary) : HeapVec :=
  let n := values.length
  { len := n,
    ones := List.ofFn (fun w : Fin (wordCount n) => ternaryOnesWord values w.val),
    unknowns :=
      if values.any (fun t => t == .Unknown) then
        some (List.ofFn (fun w : Fin (wordCount n) => ternaryUnknownWord values w.val))
      else none }

theorem heapFromTernary_wellFormed (values : List Ternary) :
    (heapFromTernary values).WellFormed := by
  constructor
  · simp [heapFromTernary]
  · intro p hp
    unfold heapFromTernary at hp
    split at hp
    · simp only [Option.some.injEq] at hp
      subst hp
      simp [heapFromTernary]
    · simp at hp

theorem pack_guard_getLsbD_false {α : Type} (values : List α) (pred : α → Bool)
    (w j : Nat) (hj : j < 64) (hge : values.length ≤ w * 64 + j) :
    (pack (fun k : Fin 64 =>
      if h : w * 64 + k.val < values.length then pred values[w * 64 + k.val]
      else false)).getLsbD j = false := by
  rw [pack_getLsbD _ _ hj]
  have hnot : ¬ w * 64 + j < values.length := Nat.not_lt_of_ge hge
  simp [hnot]

theorem ternaryOnesWord_tail (values : List Ternary) (i : Nat)
    (hi : values.length ≤ i) :
    (ternaryOnesWord values (i / 64)).getLsbD (i % 64) = false := by
  unfold ternaryOnesWord
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  apply pack_guard_getLsbD_false values (fun t => decide (t = .True)) (i / 64) (i % 64) hj
  have hidx : i / 64 * 64 + i % 64 = i := by
    have h := Nat.div_add_mod i 64
    omega
  omega

theorem ternaryUnknownWord_tail (values : List Ternary) (i : Nat)
    (hi : values.length ≤ i) :
    (ternaryUnknownWord values (i / 64)).getLsbD (i % 64) = false := by
  unfold ternaryUnknownWord
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  apply pack_guard_getLsbD_false values (fun t => decide (t = .Unknown)) (i / 64) (i % 64) hj
  have hidx : i / 64 * 64 + i % 64 = i := by
    have h := Nat.div_add_mod i 64
    omega
  omega

theorem heapFromTernary_tailZero (values : List Ternary) : (heapFromTernary values).TailZero := by
  constructor
  · intro i hi
    unfold HeapVec.onesBit
    have hi' : values.length ≤ i := by simpa [heapFromTernary] using hi
    by_cases hw : i / 64 < (heapFromTernary values).ones.length
    · have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
      have hbit := heapBitAt_mul_add (heapFromTernary values).ones (i / 64) (i % 64)
        (by simpa [heapFromTernary] using hw) hj
      rw [Nat.div_add_mod] at hbit
      rw [hbit]
      have hget : (heapFromTernary values).ones[i / 64] = ternaryOnesWord values (i / 64) := by
        simp [heapFromTernary]
      rw [hget]
      exact ternaryOnesWord_tail values i hi'
    · unfold heapBitAt
      rw [List.getElem?_eq_none (Nat.le_of_not_lt hw)]
  · intro i hi
    have hi' : values.length ≤ i := by simpa [heapFromTernary] using hi
    unfold HeapVec.unknownBit HeapVec.optionBit
    dsimp only [heapFromTernary]
    by_cases hany : (values.any fun t => t == Ternary.Unknown) = true
    · rw [if_pos hany]
      dsimp only
      unfold heapBitAt
      by_cases hw : i / 64 < (List.ofFn (fun w : Fin (wordCount values.length) =>
          ternaryUnknownWord values w.val)).length
      · rw [List.getElem?_eq_getElem hw]
        have hget : (List.ofFn (fun w : Fin (wordCount values.length) =>
            ternaryUnknownWord values w.val))[i / 64] =
            ternaryUnknownWord values (i / 64) := by
          simp
        rw [hget]
        exact ternaryUnknownWord_tail values i hi'
      · rw [List.getElem?_eq_none (Nat.le_of_not_lt hw)]
    · rw [if_neg hany]

end Constructors

section Modifiers

theorem andAssign_wellFormed (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssign a b alg hlen).WellFormed := by
  by_cases hboth : a.unknowns = none ∧ b.unknowns = none
  · rcases hboth with ⟨hna, hnb⟩
    rw [andAssign_binary a b alg hlen hna hnb]
    exact andAssignBinary_wellFormed a b hlen ha
  · cases alg with
    | Kleene =>
      rw [andAssign_Kleene_of_not_both a b hlen hboth]
      exact andAssignK_wellFormed a b hlen ha hb
    | Lukasiewicz =>
      rw [andAssign_Lukasiewicz_of_not_both a b hlen hboth]
      exact andAssignK_wellFormed a b hlen ha hb
    | Bochvar =>
      rw [andAssign_Bochvar_of_not_both a b hlen hboth]
      exact andAssignB_wellFormed a b hlen ha hb

theorem orAssign_wellFormed (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssign a b alg hlen).WellFormed := by
  by_cases hboth : a.unknowns = none ∧ b.unknowns = none
  · rcases hboth with ⟨hna, hnb⟩
    rw [orAssign_binary a b alg hlen hna hnb]
    exact orAssignBinary_wellFormed a b hlen ha
  · cases alg with
    | Kleene =>
      rw [orAssign_Kleene_of_not_both a b hlen hboth]
      exact orAssignK_wellFormed a b hlen ha hb
    | Lukasiewicz =>
      rw [orAssign_Lukasiewicz_of_not_both a b hlen hboth]
      exact orAssignK_wellFormed a b hlen ha hb
    | Bochvar =>
      rw [orAssign_Bochvar_of_not_both a b hlen hboth]
      exact orAssignB_wellFormed a b hlen ha hb

theorem andAssign_tailZero (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssign a b alg hlen).TailZero := by
  by_cases hboth : a.unknowns = none ∧ b.unknowns = none
  · rcases hboth with ⟨hna, hnb⟩
    rw [andAssign_binary a b alg hlen hna hnb]
    exact andAssignBinary_tailZero a b hlen ha hb
  · cases alg with
    | Kleene =>
      rw [andAssign_Kleene_of_not_both a b hlen hboth]
      exact andAssignK_tailZero a b hlen ha hb
    | Lukasiewicz =>
      rw [andAssign_Lukasiewicz_of_not_both a b hlen hboth]
      exact andAssignK_tailZero a b hlen ha hb
    | Bochvar =>
      rw [andAssign_Bochvar_of_not_both a b hlen hboth]
      exact andAssignB_tailZero a b hlen ha hb

theorem orAssign_tailZero (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssign a b alg hlen).TailZero := by
  by_cases hboth : a.unknowns = none ∧ b.unknowns = none
  · rcases hboth with ⟨hna, hnb⟩
    rw [orAssign_binary a b alg hlen hna hnb]
    exact orAssignBinary_tailZero a b hlen ha hb
  · cases alg with
    | Kleene =>
      rw [orAssign_Kleene_of_not_both a b hlen hboth]
      exact orAssignK_tailZero a b hlen ha hb
    | Lukasiewicz =>
      rw [orAssign_Lukasiewicz_of_not_both a b hlen hboth]
      exact orAssignK_tailZero a b hlen ha hb
    | Bochvar =>
      rw [orAssign_Bochvar_of_not_both a b hlen hboth]
      exact orAssignB_tailZero a b hlen ha hb

theorem setAt_preserves (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len) :
    (h.setAt i x).WellFormed ∧ (h.setAt i x).TailZero :=
  ⟨h.setAt_wellFormed i x hw, h.setAt_tailZero i x hw hi ht⟩

theorem trySet_preserves (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) :
    ∀ p, h.trySet i x = some p → p.WellFormed ∧ p.TailZero := by
  intro p hp
  exact ⟨h.trySet_wellFormed i x hw p hp, h.trySet_tailZero i x hw ht p hp⟩

theorem not_preserves (h : HeapVec) (hw : h.WellFormed) (ht : h.TailZero) :
    h.not.WellFormed ∧ h.not.TailZero :=
  ⟨h.not_wellFormed hw, h.not_tailZero hw ht⟩

theorem andAssign_preserves (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssign a b alg hlen).WellFormed ∧ (andAssign a b alg hlen).TailZero :=
  ⟨andAssign_wellFormed a b alg hlen ha hb, andAssign_tailZero a b alg hlen ha hb⟩

theorem orAssign_preserves (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssign a b alg hlen).WellFormed ∧ (orAssign a b alg hlen).TailZero :=
  ⟨orAssign_wellFormed a b alg hlen ha hb, orAssign_tailZero a b alg hlen ha hb⟩

end Modifiers

section RefinementInterface

/-- Map an Aeneas `Vec<u64>`/slice word list to the TritFormal `WordVec` (`BitVec 64`) layer. -/
def localWords (ws : List Std.U64) : WordVec :=
  ws.map (fun w => w.bv)

/-- Map the local Aeneas `TriVec` to the TritFormal `HeapVec` layout. -/
def localToHeapVec (x : extract_local.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords (alloc.vec.Vec.deref x.ones).val,
    unknowns :=
      match unknownsSlice x with
      | none => none
      | some bs => some (localWords bs.val) }

theorem heapBitAt_localWords (ws : List Std.U64) (i : Nat) :
    heapBitAt (localWords ws) i =
      match ws[i / 64]? with
      | some w => w.bv.getLsbD (i % 64)
      | none => false := by
  unfold heapBitAt localWords
  rw [List.getElem?_map]
  cases ws[i / 64]? <;> rfl

theorem sliceBit_eq_heapBitAt (s : Slice Std.U64) (i : Nat) :
    sliceBit s i = heapBitAt (localWords s.val) i := by
  rw [heapBitAt_localWords]
  unfold ExtractLenProof.sliceBit ExtractLenProof.wordBit ExtractPackedProof.wordAt
  by_cases hw : i / 64 < s.val.length
  · simp [hw]
  · have hnone : s.val[i / 64]? = none := List.getElem?_eq_none (Nat.le_of_not_lt hw)
    rw [hnone]
    simp [hw]

theorem unknownBit_eq_heapBitAt (b : Option (Slice Std.U64)) (i : Nat) :
    unknownBit b i =
      match b with
      | none => false
      | some bs => heapBitAt (localWords bs.val) i := by
  cases b with
  | none =>
      simp [ExtractLenProof.unknownBit, ExtractLenProof.wordBit, ExtractPackedProof.wordAt]
  | some bs => exact sliceBit_eq_heapBitAt bs i

/-- Explicit validity interface required to transport the local `packed` theorem to the heap layer. -/
structure PackedTriVecInterface (x : extract_local.TriVec) : Prop where
  words : x.ones.val.length = (x.len.val + 63) / 64
  unknownLen : match unknownsSlice x with
    | none => True
    | some bs => bs.val.length = x.ones.val.length
  disjoint : ∀ i (hi : i < x.ones.val.length),
    (x.ones.val[i] &&& ExtractPackedProof.wordAt (unknownsSlice x) i) = 0#u64
  tailOnes : ∀ p, x.len.val ≤ p →
    p < (alloc.vec.Vec.deref x.ones).val.length * 64 →
    sliceBit (alloc.vec.Vec.deref x.ones) p = false
  tailUnknowns : ∀ p, x.len.val ≤ p →
    p < (alloc.vec.Vec.deref x.ones).val.length * 64 →
    unknownBit (unknownsSlice x) p = false

theorem interface_length_le (x : extract_local.TriVec) (h : PackedTriVecInterface x) :
    x.len.val ≤ (alloc.vec.Vec.deref x.ones).val.length * 64 := by
  rw [vec_deref_val, h.words]
  exact len_le_div_mul_64 x.len.val

theorem interface_packed_correct (x : extract_local.TriVec) (h : PackedTriVecInterface x) :
    ∃ r : Usize, extract_local.packed x = ok r ∧
      r.val = logicalFold (alloc.vec.Vec.deref x.ones) (unknownsSlice x) x.len.val := by
  apply packed_correct_logical x h.words h.unknownLen h.disjoint h.tailOnes h.tailUnknowns

theorem interface_heap_wellFormed (x : extract_local.TriVec) (h : PackedTriVecInterface x) :
    (localToHeapVec x).WellFormed := by
  unfold HeapVec.WellFormed localToHeapVec
  dsimp only
  constructor
  · change (localWords (alloc.vec.Vec.deref x.ones).val).length = (x.len.val + 63) / 64
    simp [localWords, vec_deref_val, h.words]
  · intro p hp
    cases hu : unknownsSlice x with
    | none =>
        simp [hu] at hp
    | some bs =>
        simp [hu] at hp
        subst hp
        simp only [localWords, List.length_map, wordCount]
        have hh := h.unknownLen
        simp only [hu] at hh
        rw [← h.words]
        simpa [vec_deref_val] using hh

theorem interface_heap_tailZero (x : extract_local.TriVec) (h : PackedTriVecInterface x) :
    (localToHeapVec x).TailZero := by
  constructor
  · intro i hi
    unfold HeapVec.onesBit localToHeapVec
    change heapBitAt (localWords (alloc.vec.Vec.deref x.ones).val) i = false
    by_cases hlt : i < (alloc.vec.Vec.deref x.ones).val.length * 64
    · rw [← sliceBit_eq_heapBitAt]
      exact h.tailOnes i (by simpa [localToHeapVec] using hi) hlt
    · rw [heapBitAt_localWords]
      have hge : (alloc.vec.Vec.deref x.ones).val.length ≤ i / 64 := by
        have hword := Nat.div_add_mod i 64
        have hmod : i % 64 < 64 := Nat.mod_lt _ (by decide)
        omega
      rw [List.getElem?_eq_none hge]
  · intro i hi
    unfold HeapVec.unknownBit HeapVec.optionBit
    dsimp only [localToHeapVec]
    cases hu : unknownsSlice x with
    | none => rfl
    | some bs =>
        dsimp only
        rw [← sliceBit_eq_heapBitAt bs i]
        by_cases hlt : i < (alloc.vec.Vec.deref x.ones).val.length * 64
        · have hslice : sliceBit bs i = ExtractLenProof.unknownBit (some bs) i := rfl
          rw [hslice]
          have hilen : x.len.val ≤ i := by simpa [localToHeapVec] using hi
          have htu := h.tailUnknowns i hilen hlt
          rw [hu] at htu
          exact htu
        · have hge : (alloc.vec.Vec.deref x.ones).val.length ≤ i / 64 := by
            have hword := Nat.div_add_mod i 64
            have hmod : i % 64 < 64 := Nat.mod_lt _ (by decide)
            omega
          have hlenbs : bs.val.length = (alloc.vec.Vec.deref x.ones).val.length := by
            have hh := h.unknownLen
            simp only [hu] at hh
            simpa [vec_deref_val] using hh
          rw [sliceBit_eq_heapBitAt bs i, heapBitAt_localWords]
          rw [List.getElem?_eq_none (by omega : bs.val.length ≤ i / 64)]

end RefinementInterface

end ExtractInvariants

namespace TriPlane
namespace HeapVec

/-- 逐位互斥：任意全局位在 `ones` 与 `unknowns` 两条平面中不同时为 1。 -/
def Disjoint (h : HeapVec) : Prop :=
  ∀ i, (h.onesBit i && h.unknownBit i) = false

theorem toPacked_wellFormed_of_disjoint (h : HeapVec) (hd : h.Disjoint) :
    h.toPacked.WellFormed := by
  intro i
  by_cases hi : i < h.len
  · simpa [toPacked, Packed.WellFormed, hi] using hd i
  · simp [toPacked, Packed.WellFormed, hi]

theorem disjoint_of_toPacked_wellFormed (h : HeapVec) (hwf : h.toPacked.WellFormed)
    (ht : h.TailZero) : h.Disjoint := by
  intro i
  by_cases hi : i < h.len
  · have h := hwf i
    simpa [toPacked, Packed.WellFormed, hi] using h
  · have hge : h.len ≤ i := Nat.le_of_not_lt hi
    simp [ht.1 i hge, ht.2 i hge]

theorem setAt_disjoint (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hd : h.Disjoint) (hi : i < h.len) :
    (h.setAt i x).Disjoint := by
  have hwfp : h.toPacked.WellFormed := toPacked_wellFormed_of_disjoint h hd
  have hsetwf : (h.setAt i x).toPacked.WellFormed := by
    rw [toPacked_setAt h i x hw hi]
    exact Packed.wellFormed_set h.toPacked i (by simpa [toPacked_len] using hi) x hwfp
  exact disjoint_of_toPacked_wellFormed _ hsetwf (h.setAt_tailZero i x hw hi ht)

theorem trySet_disjoint (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hd : h.Disjoint) :
    ∀ p, h.trySet i x = some p → p.Disjoint := by
  intro p hp
  by_cases hi : i < h.len
  · simp [trySet, hi] at hp
    rw [← hp]
    exact h.setAt_disjoint i x hw ht hd hi
  · simp [trySet, hi] at hp

theorem not_disjoint (h : HeapVec) (hw : h.WellFormed) (ht : h.TailZero) :
    h.not.Disjoint := by
  have hwf : h.not.toPacked.WellFormed := by
    rw [not_toPacked h hw]
    exact Packed.wellFormed_not h.toPacked
  exact disjoint_of_toPacked_wellFormed _ hwf (not_tailZero h hw ht)

theorem andAssignBinary_disjoint (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    (andAssignBinary a b hlen).Disjoint := by
  have hwf : (andAssignBinary a b hlen).toPacked.WellFormed := by
    rw [andAssignBinary_toPacked a b hlen ha hb hna hnb]
    exact Packed.wellFormed_andK a.toPacked b.toPacked (by simpa [toPacked] using hlen)
  exact disjoint_of_toPacked_wellFormed _
    hwf (andAssignBinary_tailZero a b hlen ha hb)

theorem orAssignBinary_disjoint (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    (orAssignBinary a b hlen).Disjoint := by
  have hwf : (orAssignBinary a b hlen).toPacked.WellFormed := by
    rw [orAssignBinary_toPacked a b hlen ha hb hna hnb]
    exact Packed.wellFormed_orK a.toPacked b.toPacked (by simpa [toPacked] using hlen)
  exact disjoint_of_toPacked_wellFormed _
    hwf (orAssignBinary_tailZero a b hlen ha hb)

theorem andAssignK_disjoint (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssignK a b hlen).Disjoint := by
  have hwf : (andAssignK a b hlen).toPacked.WellFormed := by
    rw [andAssignK_toPacked a b hlen ha hb]
    exact Packed.wellFormed_andAssignRawK a.toPacked b.toPacked (by simpa [toPacked] using hlen)
  exact disjoint_of_toPacked_wellFormed _
    hwf (andAssignK_tailZero a b hlen ha hb)

theorem andAssignB_disjoint (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssignB a b hlen).Disjoint := by
  have hwf : (andAssignB a b hlen).toPacked.WellFormed := by
    rw [andAssignB_toPacked a b hlen ha hb]
    exact Packed.wellFormed_andAssignRawB a.toPacked b.toPacked (by simpa [toPacked] using hlen)
  exact disjoint_of_toPacked_wellFormed _
    hwf (andAssignB_tailZero a b hlen ha hb)

theorem orAssignK_disjoint (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssignK a b hlen).Disjoint := by
  have hwf : (orAssignK a b hlen).toPacked.WellFormed := by
    rw [orAssignK_toPacked a b hlen ha hb]
    exact Packed.wellFormed_orAssignRawK a.toPacked b.toPacked (by simpa [toPacked] using hlen)
  exact disjoint_of_toPacked_wellFormed _
    hwf (orAssignK_tailZero a b hlen ha hb)

theorem orAssignB_disjoint (a b : HeapVec) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssignB a b hlen).Disjoint := by
  have hwf : (orAssignB a b hlen).toPacked.WellFormed := by
    rw [orAssignB_toPacked a b hlen ha hb]
    exact Packed.wellFormed_orAssignRawB a.toPacked b.toPacked (by simpa [toPacked] using hlen)
  exact disjoint_of_toPacked_wellFormed _
    hwf (orAssignB_tailZero a b hlen ha hb)


theorem andAssign_disjoint (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssign a b alg hlen).Disjoint := by
  by_cases hboth : a.unknowns = none ∧ b.unknowns = none
  · rcases hboth with ⟨hna, hnb⟩
    rw [andAssign_binary a b alg hlen hna hnb]
    exact andAssignBinary_disjoint a b hlen ha hb hna hnb
  · cases alg with
    | Kleene =>
      rw [andAssign_Kleene_of_not_both a b hlen hboth]
      exact andAssignK_disjoint a b hlen ha hb
    | Lukasiewicz =>
      rw [andAssign_Lukasiewicz_of_not_both a b hlen hboth]
      exact andAssignK_disjoint a b hlen ha hb
    | Bochvar =>
      rw [andAssign_Bochvar_of_not_both a b hlen hboth]
      exact andAssignB_disjoint a b hlen ha hb

theorem orAssign_disjoint (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssign a b alg hlen).Disjoint := by
  by_cases hboth : a.unknowns = none ∧ b.unknowns = none
  · rcases hboth with ⟨hna, hnb⟩
    rw [orAssign_binary a b alg hlen hna hnb]
    exact orAssignBinary_disjoint a b hlen ha hb hna hnb
  · cases alg with
    | Kleene =>
      rw [orAssign_Kleene_of_not_both a b hlen hboth]
      exact orAssignK_disjoint a b hlen ha hb
    | Lukasiewicz =>
      rw [orAssign_Lukasiewicz_of_not_both a b hlen hboth]
      exact orAssignK_disjoint a b hlen ha hb
    | Bochvar =>
      rw [orAssign_Bochvar_of_not_both a b hlen hboth]
      exact orAssignB_disjoint a b hlen ha hb

theorem setAt_preserves_all (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hd : h.Disjoint) (hi : i < h.len) :
    (h.setAt i x).WellFormed ∧ (h.setAt i x).TailZero ∧ (h.setAt i x).Disjoint :=
  ⟨h.setAt_wellFormed i x hw, h.setAt_tailZero i x hw hi ht,
    h.setAt_disjoint i x hw ht hd hi⟩

theorem trySet_preserves_all (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hd : h.Disjoint) :
    ∀ p, h.trySet i x = some p → p.WellFormed ∧ p.TailZero ∧ p.Disjoint := by
  intro p hp
  exact ⟨h.trySet_wellFormed i x hw p hp, h.trySet_tailZero i x hw ht p hp,
    h.trySet_disjoint i x hw ht hd p hp⟩

theorem not_preserves_all (h : HeapVec) (hw : h.WellFormed) (ht : h.TailZero)
    (_hd : h.Disjoint) :
    h.not.WellFormed ∧ h.not.TailZero ∧ h.not.Disjoint :=
  ⟨h.not_wellFormed hw, h.not_tailZero hw ht, h.not_disjoint hw ht⟩

theorem andAssign_preserves_all (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (andAssign a b alg hlen).WellFormed ∧
      (andAssign a b alg hlen).TailZero ∧
      (andAssign a b alg hlen).Disjoint :=
  ⟨ExtractInvariants.andAssign_wellFormed a b alg hlen ha hb,
    ExtractInvariants.andAssign_tailZero a b alg hlen ha hb,
    andAssign_disjoint a b alg hlen ha hb⟩

theorem orAssign_preserves_all (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    (orAssign a b alg hlen).WellFormed ∧
      (orAssign a b alg hlen).TailZero ∧
      (orAssign a b alg hlen).Disjoint :=
  ⟨ExtractInvariants.orAssign_wellFormed a b alg hlen ha hb,
    ExtractInvariants.orAssign_tailZero a b alg hlen ha hb,
    orAssign_disjoint a b alg hlen ha hb⟩

/-- 独立建模 Rust `replace_unknowns(&mut self, planes)` 的写回结果：
    全零字列表折回 `none`，否则写入 `some planes`；`ones`/`len` 不变。 -/
def replaceUnknownsHeap (h : HeapVec) (planes : WordVec) : HeapVec :=
  { h with unknowns := replaceUnknowns (some planes) }

theorem replaceUnknownsHeap_unknownBit (h : HeapVec) (planes : WordVec) (i : Nat) :
    (replaceUnknownsHeap h planes).unknownBit i = heapBitAt planes i := by
  unfold HeapVec.unknownBit replaceUnknownsHeap
  dsimp only
  change HeapVec.optionBit (replaceUnknowns (some planes)) i = heapBitAt planes i
  rw [optionBit_replaceUnknowns]
  rfl

theorem replaceUnknownsHeap_wellFormed (h : HeapVec) (planes : WordVec)
    (hw : h.WellFormed) (hlen : planes.length = wordCount h.len) :
    (replaceUnknownsHeap h planes).WellFormed := by
  constructor
  · simpa [replaceUnknownsHeap] using hw.1
  · intro p hp
    unfold replaceUnknownsHeap at hp
    dsimp only at hp
    by_cases hall : planes.all (fun w => w == 0) = true
    · rw [replaceUnknowns_some_of_all planes hall] at hp
      simp at hp
    · have hfalse : planes.all (fun w => w == 0) = false := by
        cases h : planes.all (fun w => w == 0)
        · rfl
        · exact (hall h).elim
      rw [replaceUnknowns_some_of_not_all planes hfalse] at hp
      simp only [Option.some.injEq] at hp
      subst hp
      exact hlen

theorem replaceUnknownsHeap_tailZero (h : HeapVec) (planes : WordVec)
    (ht : h.TailZero)
    (hplanes : ∀ i, h.len ≤ i → heapBitAt planes i = false) :
    (replaceUnknownsHeap h planes).TailZero := by
  constructor
  · intro i hi
    simpa [replaceUnknownsHeap, HeapVec.onesBit] using ht.1 i hi
  · intro i hi
    rw [replaceUnknownsHeap_unknownBit]
    exact hplanes i hi

theorem replaceUnknownsHeap_disjoint (h : HeapVec) (planes : WordVec)
    (hdisj : ∀ i, (h.onesBit i && heapBitAt planes i) = false) :
    (replaceUnknownsHeap h planes).Disjoint := by
  intro i
  change (h.onesBit i && (replaceUnknownsHeap h planes).unknownBit i) = false
  rw [replaceUnknownsHeap_unknownBit]
  exact hdisj i

theorem replaceUnknownsHeap_preserves_all (h : HeapVec) (planes : WordVec)
    (hw : h.WellFormed) (ht : h.TailZero)
    (hlen : planes.length = wordCount h.len)
    (hplanesTail : ∀ i, h.len ≤ i → heapBitAt planes i = false)
    (hdisj : ∀ i, (h.onesBit i && heapBitAt planes i) = false) :
    (replaceUnknownsHeap h planes).WellFormed ∧
      (replaceUnknownsHeap h planes).TailZero ∧
      (replaceUnknownsHeap h planes).Disjoint :=
  ⟨replaceUnknownsHeap_wellFormed h planes hw hlen,
    replaceUnknownsHeap_tailZero h planes ht hplanesTail,
    replaceUnknownsHeap_disjoint h planes hdisj⟩

theorem replaceUnknownsHeap_idempotent (h : HeapVec) (planes : WordVec) :
    replaceUnknownsHeap (replaceUnknownsHeap h planes) planes =
      replaceUnknownsHeap h planes := by
  unfold replaceUnknownsHeap
  simp [replaceUnknowns_idempotent]

end HeapVec
end TriPlane

namespace ExtractInvariants

open Aeneas Aeneas.Std Result ControlFlow Error
open ExtractLocalProof ExtractPackedProof ExtractLenProof
open TriPlane
open TriPlane.HeapVec

theorem bit_and_eq_false_of_and_zero (a b : Std.U64) (h : (a &&& b) = 0#u64) (j : Nat) :
    (a.bv.getLsbD j && b.bv.getLsbD j) = false := by
  have hb : (a &&& b).bv.getLsbD j = false := by
    rw [h]
    exact BitVec.getLsbD_zero
  rw [show (a &&& b).bv = a.bv &&& b.bv from rfl, BitVec.getLsbD_and] at hb
  exact hb

theorem ternaryOnesWord_getLsbD_of_lt {values : List Ternary} {i : Nat}
    (hi : i < values.length) :
    (ternaryOnesWord values (i / 64)).getLsbD (i % 64) =
      decide (values[i]'hi = .True) := by
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  unfold ternaryOnesWord
  rw [pack_getLsbD _ _ hj]
  have hidx : i / 64 * 64 + i % 64 = i := by
    have h := Nat.div_add_mod i 64
    omega
  have hcond : i / 64 * 64 + (⟨i % 64, hj⟩ : Fin 64).val < values.length := by
    simp only [Fin.val_mk]
    omega
  have hget : values[i / 64 * 64 + (⟨i % 64, hj⟩ : Fin 64).val]'hcond =
      values[i]'hi := by
    congr 1
  simp only [dif_pos hcond, hget]

theorem ternaryUnknownWord_getLsbD_of_lt {values : List Ternary} {i : Nat}
    (hi : i < values.length) :
    (ternaryUnknownWord values (i / 64)).getLsbD (i % 64) =
      decide (values[i]'hi = .Unknown) := by
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  unfold ternaryUnknownWord
  rw [pack_getLsbD _ _ hj]
  have hidx : i / 64 * 64 + i % 64 = i := by
    have h := Nat.div_add_mod i 64
    omega
  have hcond : i / 64 * 64 + (⟨i % 64, hj⟩ : Fin 64).val < values.length := by
    simp only [Fin.val_mk]
    omega
  have hget : values[i / 64 * 64 + (⟨i % 64, hj⟩ : Fin 64).val]'hcond =
      values[i]'hi := by
    congr 1
  simp only [dif_pos hcond, hget]

theorem heapFromTernary_onesBit_of_lt (values : List Ternary) (i : Nat)
    (hi : i < values.length) :
    (heapFromTernary values).onesBit i = decide (values[i]'hi = .True) := by
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  have hw : i / 64 < (heapFromTernary values).ones.length := by
    simp [heapFromTernary, div64_lt_wordCount hi]
  have hbit := heapBitAt_mul_add (heapFromTernary values).ones (i / 64) (i % 64) hw hj
  rw [Nat.div_add_mod] at hbit
  unfold HeapVec.onesBit
  rw [hbit]
  have hget : (heapFromTernary values).ones[i / 64] = ternaryOnesWord values (i / 64) := by
    simp [heapFromTernary]
  rw [hget]
  exact ternaryOnesWord_getLsbD_of_lt hi

theorem heapFromTernary_unknownBit_of_lt (values : List Ternary) (i : Nat)
    (hi : i < values.length) :
    (heapFromTernary values).unknownBit i =
      if (values.any fun t => t == Ternary.Unknown) then
        decide (values[i]'hi = .Unknown)
      else false := by
  have hj : i % 64 < 64 := Nat.mod_lt _ (by decide)
  unfold HeapVec.unknownBit HeapVec.optionBit
  dsimp only [heapFromTernary]
  by_cases hany : (values.any fun t => t == Ternary.Unknown) = true
  · simp only [hany, ↓reduceIte]
    unfold heapBitAt
    have hw : i / 64 < (List.ofFn (fun w : Fin (wordCount values.length) =>
        ternaryUnknownWord values w.val)).length := by
      simp [div64_lt_wordCount hi]
    rw [List.getElem?_eq_getElem hw]
    have hget : (List.ofFn (fun w : Fin (wordCount values.length) =>
        ternaryUnknownWord values w.val))[i / 64] =
        ternaryUnknownWord values (i / 64) := by
      simp
    rw [hget]
    dsimp only
    exact ternaryUnknownWord_getLsbD_of_lt hi
  · simp only [hany, Bool.false_eq_true, ↓reduceIte]

theorem heapTryFromBinary_disjoint (ones : WordVec) (len : Nat) (h : HeapVec)
    (hr : heapTryFromBinary ones len = .ok h) : h.Disjoint := by
  unfold heapTryFromBinary at hr
  split at hr
  · simp only [Except.ok.injEq] at hr
    subst hr
    intro i
    unfold HeapVec.onesBit HeapVec.unknownBit HeapVec.optionBit
    simp
  · simp at hr

theorem heapFromBools_disjoint (bits : List Bool) : (heapFromBools bits).Disjoint := by
  intro i
  unfold HeapVec.onesBit HeapVec.unknownBit HeapVec.optionBit
  simp [heapFromBools]

theorem heapFromTernary_disjoint (values : List Ternary) : (heapFromTernary values).Disjoint := by
  intro i
  by_cases hi : i < values.length
  · rw [heapFromTernary_onesBit_of_lt values i hi,
        heapFromTernary_unknownBit_of_lt values i hi]
    by_cases hany : (values.any fun t => t == Ternary.Unknown) = true
    · simp only [if_pos hany]
      cases hval : values[i]'hi <;> simp [hval]
    · simp only [if_neg hany]
      simp
  · have hge : values.length ≤ i := Nat.le_of_not_lt hi
    have ht := heapFromTernary_tailZero values
    simp [ht.1 i hge, ht.2 i hge]

theorem localToHeapVec_onesBit (x : extract_local.TriVec) (i : Nat) :
    (localToHeapVec x).onesBit i =
      (ExtractPackedProof.wordAt (some (alloc.vec.Vec.deref x.ones)) (i / 64)).bv.getLsbD
        (i % 64) := by
  unfold HeapVec.onesBit localToHeapVec
  dsimp only
  rw [← sliceBit_eq_heapBitAt]
  unfold ExtractLenProof.sliceBit ExtractLenProof.wordBit
  rfl

theorem localToHeapVec_unknownBit (x : extract_local.TriVec) (i : Nat) :
    (localToHeapVec x).unknownBit i =
      (ExtractPackedProof.wordAt (unknownsSlice x) (i / 64)).bv.getLsbD (i % 64) := by
  unfold HeapVec.unknownBit HeapVec.optionBit localToHeapVec
  dsimp only
  cases hu : unknownsSlice x with
  | none =>
      simp [ExtractPackedProof.wordAt, BitVec.getLsbD_zero]
  | some bs =>
      dsimp only
      rw [heapBitAt_localWords]
      by_cases hw : i / 64 < bs.val.length
      · rw [List.getElem?_eq_getElem hw]
        have hword : ExtractPackedProof.wordAt (some bs) (i / 64) = bs.val[i / 64] :=
          ExtractPackedProof.wordAt_some_of_lt hw
        rw [hword]
      · rw [List.getElem?_eq_none (Nat.le_of_not_lt hw)]
        have hword : ExtractPackedProof.wordAt (some bs) (i / 64) = 0#u64 := by
          simp [ExtractPackedProof.wordAt, hw]
        rw [hword]
        change false = (0#64).getLsbD (i % 64)
        exact (BitVec.getLsbD_zero (w := 64)).symm

theorem interface_heap_disjoint (x : extract_local.TriVec) (h : PackedTriVecInterface x) :
    (localToHeapVec x).Disjoint := by
  intro i
  rw [localToHeapVec_onesBit, localToHeapVec_unknownBit]
  by_cases hw : i / 64 < x.ones.val.length
  · have hslice_val : (alloc.vec.Vec.deref x.ones).val = x.ones.val := vec_deref_val x.ones
    have hw_s : i / 64 < (alloc.vec.Vec.deref x.ones).val.length := by
      simpa [hslice_val] using hw
    have hone_word : ExtractPackedProof.wordAt (some (alloc.vec.Vec.deref x.ones)) (i / 64) =
        x.ones.val[i / 64]'hw := by
      rw [ExtractPackedProof.wordAt_some_of_lt hw_s]
      simp [hslice_val]
    have hdis := h.disjoint (i / 64) hw
    have hbit := bit_and_eq_false_of_and_zero (x.ones.val[i / 64]'hw)
      (ExtractPackedProof.wordAt (unknownsSlice x) (i / 64)) hdis (i % 64)
    rw [hone_word]
    exact hbit
  · have hw_s : ¬ i / 64 < (alloc.vec.Vec.deref x.ones).val.length := by
      rw [vec_deref_val]
      exact hw
    have hword0 : ExtractPackedProof.wordAt (some (alloc.vec.Vec.deref x.ones)) (i / 64) =
        0#u64 := by
      simp [ExtractPackedProof.wordAt, hw_s]
    rw [hword0]
    change ((0#64).getLsbD (i % 64) &&
      (ExtractPackedProof.wordAt (unknownsSlice x) (i / 64)).bv.getLsbD (i % 64)) = false
    rw [BitVec.getLsbD_zero]
    simp

theorem heapTryFromBinary_invariants (ones : WordVec) (len : Nat) (h : HeapVec)
    (hr : heapTryFromBinary ones len = .ok h) :
    h.WellFormed ∧ h.TailZero ∧ h.Disjoint :=
  ⟨heapTryFromBinary_wellFormed ones len h hr, heapTryFromBinary_tailZero ones len h hr,
    heapTryFromBinary_disjoint ones len h hr⟩

theorem heapFromBools_invariants (bits : List Bool) :
    (heapFromBools bits).WellFormed ∧ (heapFromBools bits).TailZero ∧
      (heapFromBools bits).Disjoint :=
  ⟨heapFromBools_wellFormed bits, heapFromBools_tailZero bits, heapFromBools_disjoint bits⟩

theorem heapFromTernary_invariants (values : List Ternary) :
    (heapFromTernary values).WellFormed ∧ (heapFromTernary values).TailZero ∧
      (heapFromTernary values).Disjoint :=
  ⟨heapFromTernary_wellFormed values, heapFromTernary_tailZero values,
    heapFromTernary_disjoint values⟩

theorem interface_heap_invariants (x : extract_local.TriVec) (h : PackedTriVecInterface x) :
    (localToHeapVec x).WellFormed ∧ (localToHeapVec x).TailZero ∧
      (localToHeapVec x).Disjoint :=
  ⟨interface_heap_wellFormed x h, interface_heap_tailZero x h, interface_heap_disjoint x h⟩

section PanicAndWriteBack

/-- Constructors panic wrapper result (abstract `.panicked`; actual Rust unwind/abort runtime is not modeled). -/
inductive ConstructOutcome (α : Type) where
  | returned (v : α)
  | panicked (e : TriVecError)

/-- `from_binary` panic wrapper around `try_from_binary`. -/
def heapFromBinary (ones : WordVec) (len : Nat) : ConstructOutcome HeapVec :=
  match heapTryFromBinary ones len with
  | .ok h => .returned h
  | .error e => .panicked e

theorem heapFromBinary_returned_iff (ones : WordVec) (len : Nat) (h : HeapVec) :
    heapFromBinary ones len = .returned h ↔ heapTryFromBinary ones len = .ok h := by
  unfold heapFromBinary
  cases ht : heapTryFromBinary ones len with
  | ok v =>
      simp only [ht]
      constructor
      · intro hh
        injection hh with hv
        subst hv
        rfl
      · intro hh
        injection hh with hv
        subst hv
        rfl
  | error e =>
      simp only [ht]
      constructor
      · intro hh; cases hh
      · intro hh; cases hh

theorem heapFromBinary_panicked_iff (ones : WordVec) (len : Nat) (e : TriVecError) :
    heapFromBinary ones len = .panicked e ↔
      ones.length < wordCount len ∧
        e = .planeTooSmall len (wordCount len) ones.length := by
  unfold heapFromBinary heapTryFromBinary
  by_cases hle : wordCount len ≤ ones.length
  · have hnot : ¬ ones.length < wordCount len := by omega
    simp [hle, hnot]
  · have hlt : ones.length < wordCount len := by omega
    simp [hle, hlt, eq_comm]

theorem heapFromBinary_returned_of_le (ones : WordVec) (len : Nat)
    (hle : wordCount len ≤ ones.length) :
    heapFromBinary ones len =
      .returned { len := len, ones := truncateAndMask ones len, unknowns := none } := by
  unfold heapFromBinary heapTryFromBinary
  simp [hle]

theorem heapFromBinary_panicked_of_lt (ones : WordVec) (len : Nat)
    (hlt : ones.length < wordCount len) :
    heapFromBinary ones len =
      .panicked (.planeTooSmall len (wordCount len) ones.length) := by
  unfold heapFromBinary heapTryFromBinary
  have hnot : ¬ wordCount len ≤ ones.length := by omega
  simp [hnot]

theorem heapFromBinary_invariants (ones : WordVec) (len : Nat) (h : HeapVec)
    (hr : heapFromBinary ones len = .returned h) :
    h.WellFormed ∧ h.TailZero ∧ h.Disjoint :=
  heapTryFromBinary_invariants ones len h ((heapFromBinary_returned_iff ones len h).mp hr)

/-- Outcome of a pure model of a `&mut self` TriVec method. -/
inductive MutOutcome where
  | ok (h : HeapVec)
  | fail (h : HeapVec)
  | panicked (h : HeapVec) (err : TriVecError)

abbrev HeapOp := HeapVec → MutOutcome

def InvHeap (h : HeapVec) : Prop :=
  h.WellFormed ∧ h.TailZero ∧ h.Disjoint

/-- An invariant-preserving `&mut` operation for all outcomes. Atomic failure/panic no-write facts are proved separately (`mutTrySet_fail`, `mutAndAssign_fail`, `mutSet_panicked`, ...). -/
def SafeOp (op : HeapOp) : Prop :=
  ∀ h, InvHeap h → match op h with
    | .ok h' => InvHeap h'
    | .fail h' => InvHeap h'
    | .panicked h' _ => InvHeap h' 

/-- `try_set`: bounds check first; only on success is the new state written back. -/
def mutTrySet (i : Nat) (x : Ternary) : HeapOp := fun h =>
  if hi : i < h.len then .ok (h.setAt i x) else .fail h

/-- `set`: same write-back as `try_set`, but out-of-range is an abstract panic. -/
def mutSet (i : Nat) (x : Ternary) : HeapOp := fun h =>
  if hi : i < h.len then .ok (h.setAt i x)
  else .panicked h (.indexOutOfRange i h.len)

/-- `not`: unconditional write-back of the masked value. -/
def mutNot : HeapOp := fun h => .ok h.not

/-- `and_assign`: shape check first; only matching lengths write back. -/
def mutAndAssign (b : HeapVec) (alg : Algebra) : HeapOp := fun h =>
  if hlen : h.len = b.len then .ok (andAssign h b alg hlen) else .fail h

/-- `or_assign`: shape check first; only matching lengths write back. -/
def mutOrAssign (b : HeapVec) (alg : Algebra) : HeapOp := fun h =>
  if hlen : h.len = b.len then .ok (orAssign h b alg hlen) else .fail h

/-- Sequential `&mut` composition: a failed/panicked step stops and preserves the state before it. -/
def seqOp (op1 op2 : HeapOp) : HeapOp := fun h =>
  match op1 h with
  | .ok h' => op2 h'
  | .fail h' => .fail h'
  | .panicked h' e => .panicked h' e

/-- Sequence of `&mut` operations. -/
def runOps : List HeapOp → HeapOp
  | [] => fun h => .ok h
  | op :: rest => seqOp op (runOps rest)

theorem seqOp_ok (op1 op2 : HeapOp) (h h' : HeapVec) (ho : op1 h = .ok h') :
    seqOp op1 op2 h = op2 h' := by
  simp [seqOp, ho]

theorem seqOp_fail (op1 op2 : HeapOp) (h h' : HeapVec) (ho : op1 h = .fail h') :
    seqOp op1 op2 h = .fail h' := by
  simp [seqOp, ho]

theorem seqOp_panicked (op1 op2 : HeapOp) (h h' : HeapVec) (e : TriVecError)
    (ho : op1 h = .panicked h' e) : seqOp op1 op2 h = .panicked h' e := by
  simp [seqOp, ho]

theorem runOps_nil (h : HeapVec) : runOps [] h = .ok h := rfl

theorem runOps_cons_ok (op : HeapOp) (ops : List HeapOp) (h h' : HeapVec)
    (ho : op h = .ok h') : runOps (op :: ops) h = runOps ops h' := by
  simp [runOps, seqOp, ho]

theorem runOps_cons_fail (op : HeapOp) (ops : List HeapOp) (h h' : HeapVec)
    (ho : op h = .fail h') : runOps (op :: ops) h = .fail h' := by
  simp [runOps, seqOp, ho]

theorem runOps_cons_panicked (op : HeapOp) (ops : List HeapOp) (h h' : HeapVec)
    (e : TriVecError) (ho : op h = .panicked h' e) :
    runOps (op :: ops) h = .panicked h' e := by
  simp [runOps, seqOp, ho]

theorem mutTrySet_ok (h : HeapVec) (i : Nat) (x : Ternary) (hi : i < h.len) :
    mutTrySet i x h = .ok (h.setAt i x) := by
  simp [mutTrySet, hi]

theorem mutTrySet_fail (h : HeapVec) (i : Nat) (x : Ternary) (hi : ¬ i < h.len) :
    mutTrySet i x h = .fail h := by
  simp [mutTrySet, hi]

theorem mutSet_ok (h : HeapVec) (i : Nat) (x : Ternary) (hi : i < h.len) :
    mutSet i x h = .ok (h.setAt i x) := by
  simp [mutSet, hi]

theorem mutSet_panicked (h : HeapVec) (i : Nat) (x : Ternary) (hi : ¬ i < h.len) :
    mutSet i x h = .panicked h (.indexOutOfRange i h.len) := by
  simp [mutSet, hi]

theorem mutAndAssign_ok (h b : HeapVec) (alg : Algebra) (hlen : h.len = b.len) :
    mutAndAssign b alg h = .ok (andAssign h b alg hlen) := by
  simp [mutAndAssign, hlen]

theorem mutAndAssign_fail (h b : HeapVec) (alg : Algebra) (hlen : h.len ≠ b.len) :
    mutAndAssign b alg h = .fail h := by
  simp [mutAndAssign, hlen]

theorem mutOrAssign_ok (h b : HeapVec) (alg : Algebra) (hlen : h.len = b.len) :
    mutOrAssign b alg h = .ok (orAssign h b alg hlen) := by
  simp [mutOrAssign, hlen]

theorem mutOrAssign_fail (h b : HeapVec) (alg : Algebra) (hlen : h.len ≠ b.len) :
    mutOrAssign b alg h = .fail h := by
  simp [mutOrAssign, hlen]

theorem mutNot_safe : SafeOp mutNot := by
  intro h hinv
  exact not_preserves_all h hinv.1 hinv.2.1 hinv.2.2

theorem mutTrySet_safe (i : Nat) (x : Ternary) : SafeOp (mutTrySet i x) := by
  intro h hinv
  unfold mutTrySet
  by_cases hi : i < h.len
  · rw [dif_pos hi]
    exact setAt_preserves_all h i x hinv.1 hinv.2.1 hinv.2.2 hi
  · rw [dif_neg hi]
    exact hinv

theorem mutSet_safe (i : Nat) (x : Ternary) : SafeOp (mutSet i x) := by
  intro h hinv
  unfold mutSet
  by_cases hi : i < h.len
  · rw [dif_pos hi]
    exact setAt_preserves_all h i x hinv.1 hinv.2.1 hinv.2.2 hi
  · rw [dif_neg hi]
    exact hinv

theorem mutAndAssign_safe (b : HeapVec) (hb : b.WellFormed) (alg : Algebra) :
    SafeOp (mutAndAssign b alg) := by
  intro h hinv
  unfold mutAndAssign
  by_cases hlen : h.len = b.len
  · rw [dif_pos hlen]
    exact andAssign_preserves_all h b alg hlen hinv.1 hb
  · rw [dif_neg hlen]
    exact hinv

theorem mutOrAssign_safe (b : HeapVec) (hb : b.WellFormed) (alg : Algebra) :
    SafeOp (mutOrAssign b alg) := by
  intro h hinv
  unfold mutOrAssign
  by_cases hlen : h.len = b.len
  · rw [dif_pos hlen]
    exact orAssign_preserves_all h b alg hlen hinv.1 hb
  · rw [dif_neg hlen]
    exact hinv

theorem safeOp_seq {op1 op2 : HeapOp} (h1 : SafeOp op1) (h2 : SafeOp op2) :
    SafeOp (seqOp op1 op2) := by
  intro h hinv
  unfold seqOp
  have hs := h1 h hinv
  cases ho : op1 h with
  | ok h' =>
      simp only [ho] at hs ⊢
      exact h2 h' hs
  | fail h' =>
      simp only [ho] at hs ⊢
      exact hs
  | panicked h' e =>
      simp only [ho] at hs ⊢
      exact hs

theorem safeOp_runOps (ops : List HeapOp) (hs : ∀ op ∈ ops, SafeOp op) :
    SafeOp (runOps ops) := by
  induction ops with
  | nil =>
      intro h hinv
      exact hinv
  | cons op rest ih =>
      have hhead : SafeOp op := hs op (by simp)
      have htail : SafeOp (runOps rest) :=
        ih (fun o ho => hs o (by simp [ho]))
      exact safeOp_seq hhead htail

theorem runOps_preserves (ops : List HeapOp) (h : HeapVec) (hinv : InvHeap h)
    (hs : ∀ op ∈ ops, SafeOp op) :
    match runOps ops h with
    | .ok h' => InvHeap h'
    | .fail h' => InvHeap h'
    | .panicked h' _ => InvHeap h' :=
  safeOp_runOps ops hs h hinv

end PanicAndWriteBack

end ExtractInvariants
