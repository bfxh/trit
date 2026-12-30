import ExtractPackedProof

namespace ExtractLenProof

open Aeneas Aeneas.Std Result ControlFlow Error
open ExtractLocalProof ExtractPackedProof

section ListHelpers

theorem sum_map_ite (p : Nat → Bool) (l : List Nat) :
    (l.map (fun i => if p i then 1 else 0)).sum = l.countP p := by
  induction l with
  | nil => rfl
  | cons a t ih =>
    simp only [List.map_cons, List.sum_cons, List.countP_cons, ih]
    cases p a <;> simp [Nat.add_comm]

theorem sum_map_add_two (l : List Nat) (a b : Nat → Nat) :
    (l.map (fun j => a j + 2 * b j)).sum = (l.map a).sum + 2 * (l.map b).sum := by
  induction l with
  | nil => rfl
  | cons x t ih =>
    simp only [List.map_cons, List.sum_cons, ih]
    omega

theorem foldl_mod3_eq (l : List Nat) (f : Nat → Nat) (acc : Nat) (hacc : acc < 3) :
    l.foldl (fun a x => (a + f x) % 3) acc = (acc + (l.map f).sum) % 3 := by
  induction l generalizing acc with
  | nil =>
    simp only [List.foldl_nil, List.map_nil, List.sum_nil, Nat.add_zero]
    exact (Nat.mod_eq_of_lt hacc).symm
  | cons a t ih =>
    rw [List.foldl_cons]
    have hacc' : (acc + f a) % 3 < 3 := Nat.mod_lt _ (by decide)
    rw [ih _ hacc']
    simp only [List.map_cons, List.sum_cons]
    have h1 : (((acc + f a) % 3) + (t.map f).sum) % 3 =
        ((acc + f a) + (t.map f).sum) % 3 := by
      rw [Nat.add_mod, Nat.mod_mod]
      rw [← Nat.add_mod]
    rw [h1]
    congr 1
    omega

theorem sum_eq_zero_of_forall (l : List Nat) (h : ∀ x ∈ l, x = 0) : l.sum = 0 := by
  induction l with
  | nil => rfl
  | cons a t ih =>
    simp only [List.sum_cons, h a (by simp), ih (fun x hx => h x (by simp [hx]))]

theorem sum_map_range_succ (g : Nat → Nat) (n : Nat) :
    ((List.range (n + 1)).map g).sum = ((List.range n).map g).sum + g n := by
  rw [show n + 1 = n.succ from rfl, List.range_succ, List.map_append, List.sum_append]
  simp

theorem sum_map_range_mul_64 (n : Nat) (f : Nat → Nat) :
    ((List.range (n * 64)).map f).sum =
      ((List.range n).map (fun w => ((List.range 64).map (fun j => f (w * 64 + j))).sum)).sum := by
  induction n with
  | zero => simp
  | succ n ih =>
    rw [Nat.succ_mul, List.range_add]
    rw [List.map_append, List.sum_append, ih]
    have htail : (List.map f (List.map (fun x => n * 64 + x) (List.range 64))).sum =
        ((List.range 64).map (fun j => f (n * 64 + j))).sum := by
      rw [List.map_map]
      rfl
    rw [htail]
    rw [sum_map_range_succ (fun w => ((List.range 64).map (fun j => f (w * 64 + j))).sum) n]

theorem sum_map_range_eq_of_padded (f : Nat → Nat) {m n : Nat} (hmn : m ≤ n)
    (hpad : ∀ i, m ≤ i → i < n → f i = 0) :
    ((List.range n).map f).sum = ((List.range m).map f).sum := by
  rw [← Nat.add_sub_of_le hmn, List.range_add, List.map_append, List.sum_append]
  have hzero : (List.map f (List.map (fun x => m + x) (List.range (n - m)))).sum = 0 := by
    rw [List.map_map]
    apply sum_eq_zero_of_forall
    intro x hx
    rw [List.mem_map] at hx
    obtain ⟨k, hk, rfl⟩ := hx
    have hklt : k < n - m := List.mem_range.mp hk
    have h1 : m ≤ m + k := Nat.le_add_right m k
    have h2 : m + k < n := by omega
    exact hpad (m + k) h1 h2
  rw [hzero, Nat.add_zero]

end ListHelpers

section BitHelpers

theorem mul64_add_div (w j : Nat) (hj : j < 64) : (w * 64 + j) / 64 = w := by
  omega

theorem mul64_add_mod (w j : Nat) (hj : j < 64) : (w * 64 + j) % 64 = j := by
  omega

def wordBit (b : Option (Slice Std.U64)) (p : Nat) : Bool :=
  (wordAt b (p / 64)).bv.getLsbD (p % 64)

def sliceBit (s : Slice Std.U64) (p : Nat) : Bool := wordBit (some s) p

def unknownBit (b : Option (Slice Std.U64)) (p : Nat) : Bool := wordBit b p

def bitWeight (s : Slice Std.U64) (b : Option (Slice Std.U64)) (p : Nat) : Nat :=
  (if sliceBit s p then 1 else 0) + 2 * (if unknownBit b p then 1 else 0)

def logicalFold (s : Slice Std.U64) (b : Option (Slice Std.U64)) (len : Nat) : Nat :=
  (List.range len).foldl (fun acc p => (acc + bitWeight s b p) % 3) 0

theorem wordBit_word (b : Option (Slice Std.U64)) (w j : Nat) (hj : j < 64) :
    wordBit b (w * 64 + j) = (wordAt b w).bv.getLsbD j := by
  unfold wordBit
  rw [mul64_add_div w j hj, mul64_add_mod w j hj]

theorem sliceBit_word {s : Slice Std.U64} {w j : Nat}
    (hw : w < s.val.length) (hj : j < 64) :
    sliceBit s (w * 64 + j) = (s.val[w]).bv.getLsbD j := by
  unfold sliceBit
  rw [wordBit_word _ w j hj]
  have hword : wordAt (some s) w = s.val[w] := wordAt_some_of_lt hw
  rw [hword]

theorem unknownBit_word (b : Option (Slice Std.U64)) (w j : Nat) (hj : j < 64) :
    unknownBit b (w * 64 + j) = (wordAt b w).bv.getLsbD j := by
  exact wordBit_word b w j hj

theorem word_bit_sum_eq (w u : Std.U64) :
    extract_local.popcount64 w + 2 * extract_local.popcount64 u =
      ((List.range 64).map (fun j =>
        (if w.bv.getLsbD j then 1 else 0) + 2 * (if u.bv.getLsbD j then 1 else 0))).sum := by
  unfold extract_local.popcount64
  have hw : (List.range 64).countP (fun j => w.bv.getLsbD j) =
      ((List.range 64).map (fun j => if w.bv.getLsbD j then 1 else 0)).sum :=
    (sum_map_ite (fun j => w.bv.getLsbD j) (List.range 64)).symm
  have hu : (List.range 64).countP (fun j => u.bv.getLsbD j) =
      ((List.range 64).map (fun j => if u.bv.getLsbD j then 1 else 0)).sum :=
    (sum_map_ite (fun j => u.bv.getLsbD j) (List.range 64)).symm
  rw [hw, hu, sum_map_add_two]

end BitHelpers

section FoldHelpers

theorem packedFold_eq_range_foldl (s : Slice Std.U64) (b : Option (Slice Std.U64))
    (i acc : Nat) (hi : i ≤ s.val.length) :
    packedFold s b i acc =
      (List.range (s.val.length - i)).foldl
        (fun a k => (a + extract_local.popcount64 (wordAt (some s) (i + k)) +
          2 * extract_local.popcount64 (wordAt b (i + k))) % 3) acc := by
  have aux : ∀ rem i acc, i + rem = s.val.length →
      packedFold s b i acc =
        (List.range rem).foldl
          (fun a k => (a + extract_local.popcount64 (wordAt (some s) (i + k)) +
            2 * extract_local.popcount64 (wordAt b (i + k))) % 3) acc := by
    intro rem
    induction rem with
    | zero =>
      intro i acc h
      have hnot : ¬ i < s.val.length := by omega
      rw [packedFold_stop s b i acc hnot]
      rfl
    | succ rem ih =>
      intro i acc h
      have hlt : i < s.val.length := by omega
      rw [packedFold_step s b i acc hlt]
      have h' : (i + 1) + rem = s.val.length := by omega
      rw [ih (i + 1)
        ((acc + extract_local.popcount64 s.val[i] +
          2 * extract_local.popcount64 (wordAt b i)) % 3) h']
      rw [List.range_succ_eq_map]
      rw [List.foldl_cons]
      have hword0 : wordAt (some s) (i + 0) = s.val[i] := by
        rw [Nat.add_zero, wordAt_some_of_lt hlt]
      rw [hword0]
      rw [List.foldl_map]
      apply congrArg (fun x => List.foldl x _ _)
      funext a k
      have hidx : i + (k + 1) = (i + 1) + k := by omega
      rw [hidx]
  exact aux (s.val.length - i) i acc (by omega)

end FoldHelpers

section LogicalBridge

theorem wordSum_eq_bits (s : Slice Std.U64) (b : Option (Slice Std.U64))
    (w : Nat) (hw : w < s.val.length) :
    extract_local.popcount64 (wordAt (some s) w) +
        2 * extract_local.popcount64 (wordAt b w) =
      ((List.range 64).map (fun j => bitWeight s b (w * 64 + j))).sum := by
  rw [wordAt_some_of_lt hw]
  rw [word_bit_sum_eq]
  congr 1
  apply List.map_congr_left
  intro j hj
  have hjlt : j < 64 := List.mem_range.mp hj
  simp only [bitWeight, sliceBit_word hw hjlt, unknownBit_word b w j hjlt]

theorem sum_words_eq_flat (s : Slice Std.U64) (b : Option (Slice Std.U64)) :
    ((List.range s.val.length).map (fun w =>
        extract_local.popcount64 (wordAt (some s) w) +
          2 * extract_local.popcount64 (wordAt b w))).sum =
      ((List.range (s.val.length * 64)).map (fun p => bitWeight s b p)).sum := by
  rw [sum_map_range_mul_64]
  apply congrArg List.sum
  apply List.map_congr_left
  intro w hw
  exact wordSum_eq_bits s b w (List.mem_range.mp hw)

theorem logicalFold_eq_sum (s : Slice Std.U64) (b : Option (Slice Std.U64)) (len : Nat) :
    logicalFold s b len = ((List.range len).map (fun p => bitWeight s b p)).sum % 3 := by
  unfold logicalFold
  rw [foldl_mod3_eq (List.range len) (fun p => bitWeight s b p) 0 (by decide)]
  rw [Nat.zero_add]

theorem packedFold_eq_logicalFold
    (s : Slice Std.U64) (b : Option (Slice Std.U64)) (len : Nat)
    (hlen : len ≤ s.val.length * 64)
    (htailO : ∀ p, len ≤ p → p < s.val.length * 64 → sliceBit s p = false)
    (htailU : ∀ p, len ≤ p → p < s.val.length * 64 → unknownBit b p = false) :
    packedFold s b 0 0 = logicalFold s b len := by
  -- word-level fold to sum of word contributions
  have hrange := packedFold_eq_range_foldl s b 0 0 (Nat.zero_le _)
  rw [hrange]
  have hfold : ∀ (wsum : Nat → Nat),
      (wsum = fun k => extract_local.popcount64 (wordAt (some s) k) +
          2 * extract_local.popcount64 (wordAt b k)) →
      (List.range (s.val.length - 0)).foldl
        (fun a k => (a + extract_local.popcount64 (wordAt (some s) (0 + k)) +
          2 * extract_local.popcount64 (wordAt b (0 + k))) % 3) 0 =
      ((List.range s.val.length).map wsum).sum % 3 := by
    intro wsum hwsum
    subst hwsum
    simp only [Nat.sub_zero, Nat.zero_add, Nat.add_assoc]
    rw [foldl_mod3_eq (List.range s.val.length)
      (fun k => extract_local.popcount64 (wordAt (some s) k) +
        2 * extract_local.popcount64 (wordAt b k)) 0 (by decide)]
    rw [Nat.zero_add]
  rw [hfold _ rfl]
  rw [sum_words_eq_flat s b]
  have hpad : ∀ p, len ≤ p → p < s.val.length * 64 → bitWeight s b p = 0 := by
    intro p h1 h2
    simp [bitWeight, htailO p h1 h2, htailU p h1 h2]
  rw [sum_map_range_eq_of_padded (fun p => bitWeight s b p) hlen hpad]
  rw [logicalFold_eq_sum]

end LogicalBridge

section PackedLogical

theorem len_le_div_mul_64 (len : Nat) : len ≤ ((len + 63) / 64) * 64 := by
  have h := Nat.div_add_mod (len + 63) 64
  have hmod : (len + 63) % 64 < 64 := Nat.mod_lt _ (by decide)
  omega

theorem vec_deref_val (v : alloc.vec.Vec Std.U64) :
    (alloc.vec.Vec.deref v).val = v.val := by
  simp [alloc.vec.Vec.deref, Slice.from, alloc.vec.Vec.val, Slice.val,
    Data.ListN.ListN.from_to_inverse]

theorem packed_correct_logical (x : extract_local.TriVec)
    (hwords : x.ones.val.length = (x.len.val + 63) / 64)
    (hlen : match unknownsSlice x with
      | none => True
      | some bs => bs.val.length = x.ones.val.length)
    (hdisj : ∀ i (hi : i < x.ones.val.length),
      (x.ones.val[i] &&& wordAt (unknownsSlice x) i) = 0#u64)
    (htailO : ∀ p, x.len.val ≤ p →
      p < (alloc.vec.Vec.deref x.ones).val.length * 64 →
      sliceBit (alloc.vec.Vec.deref x.ones) p = false)
    (htailU : ∀ p, x.len.val ≤ p →
      p < (alloc.vec.Vec.deref x.ones).val.length * 64 →
      unknownBit (unknownsSlice x) p = false) :
    ∃ r : Usize, extract_local.packed x = ok r ∧
      r.val = logicalFold (alloc.vec.Vec.deref x.ones) (unknownsSlice x) x.len.val := by
  have hlen_pc : match unknownsSlice x with
      | none => True
      | some bs => bs.val.length = (alloc.vec.Vec.deref x.ones).val.length := by
    cases h : unknownsSlice x with
    | none => trivial
    | some bs =>
      have hb := hlen
      rw [h] at hb
      simp only at hb
      rw [vec_deref_val x.ones]
      exact hb
  have hdisj_pc : ∀ i (hi : i < (alloc.vec.Vec.deref x.ones).val.length),
      ((alloc.vec.Vec.deref x.ones).val[i] &&& wordAt (unknownsSlice x) i) = 0#u64 := by
    intro i hi
    have hi' : i < x.ones.val.length := by simpa [vec_deref_val] using hi
    have h := hdisj i hi'
    simpa [vec_deref_val] using h
  have hlen_le : x.len.val ≤ (alloc.vec.Vec.deref x.ones).val.length * 64 := by
    rw [vec_deref_val, hwords]
    exact len_le_div_mul_64 x.len.val
  obtain ⟨r, hpacked, hval⟩ := packed_correct x hlen_pc hdisj_pc
  refine ⟨r, hpacked, ?_⟩
  rw [hval]
  rw [packedFold_eq_logicalFold (alloc.vec.Vec.deref x.ones) (unknownsSlice x) x.len.val
    hlen_le htailO htailU]

end PackedLogical

end ExtractLenProof
