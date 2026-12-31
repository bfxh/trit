/- trit-ui/src/ui/layout.rs 中 grow 的像素守恒与优先级。
   比较键是余数降序、兄弟下标升序。排序实现只依赖该全序。 -/
import Init.Data.List.Sort
import Init.Data.List.Nat.Sum
import Init.Data.List.Nat.TakeDrop
import Init.Data.List.Impl
import Init.Data.Nat.Div.Lemmas
import Init.Omega
import Init.RCases

namespace UiFlex

def floors (free total : Nat) (ws : List Nat) :=
  (ws.map fun w => free * w / total).sum

def residues (free total : Nat) (ws : List Nat) :=
  (ws.map fun w => free * w % total).sum

def positive (ws : List Nat) := (ws.filter fun w => w != 0).length

-- @proof-triple positive: division_balance
theorem division_balance (free total : Nat) (ws : List Nat) :
    total * floors free total ws + residues free total ws = free * ws.sum := by
  induction ws with
  | nil => simp [floors, residues]
  | cons w ws ih =>
    have h := Nat.div_add_mod (free * w) total
    simp only [floors, residues, List.map_cons, List.sum_cons, Nat.mul_add] at *
    omega

theorem residue_budget (free total : Nat) (ws : List Nat) (ht : 0 < total) :
    residues free total ws + positive ws ≤ total * positive ws := by
  induction ws with
  | nil => simp [residues, positive]
  | cons w ws ih =>
    by_cases hw : w = 0
    · subst w
      simpa [residues, positive] using ih
    · have h := Nat.mod_lt (free * w) ht
      simp [residues, positive, hw, Nat.mul_add] at *
      omega

theorem floors_fit (free : Nat) (ws : List Nat) (ht : 0 < ws.sum) :
    floors free ws.sum ws ≤ free := by
  have h := division_balance free ws.sum ws
  rw [Nat.mul_comm free ws.sum] at h
  exact Nat.le_of_mul_le_mul_left (by omega) ht

theorem enough_candidates (free : Nat) (ws : List Nat) (ht : 0 < ws.sum) :
    free - floors free ws.sum ws ≤ positive ws := by
  have a := division_balance free ws.sum ws
  have b := residue_budget free ws.sum ws ht
  rw [Nat.mul_comm free ws.sum] at a
  apply Nat.le_of_mul_le_mul_left _ ht
  rw [Nat.mul_sub]
  omega

abbrev Candidate := Nat × Nat

def candidates (free total : Nat) : List Nat → Nat → List Candidate
  | [], _ => []
  | w :: ws, i =>
    if w = 0 then candidates free total ws (i + 1)
    else (free * w % total, i) :: candidates free total ws (i + 1)

def precedes (x y : Candidate) : Bool :=
  decide (x.1 > y.1 ∨ (x.1 = y.1 ∧ x.2 ≤ y.2))

def ranked (free : Nat) (ws : List Nat) :=
  (candidates free ws.sum ws 0).mergeSort precedes

theorem candidate_count (free total : Nat) (ws : List Nat) (i : Nat) :
    (candidates free total ws i).length = positive ws := by
  induction ws generalizing i with
  | nil => rfl
  | cons w ws ih =>
    simp only [positive] at ih ⊢
    by_cases hw : w = 0 <;> simp [candidates, hw, ih]

-- 无论从何处截断，都没有落选者优先于入选者。
theorem priority (free : Nat) (ws : List Nat) (cut : Nat)
    (a b : Candidate) (ha : a ∈ (ranked free ws).take cut)
    (hb : b ∈ (ranked free ws).drop cut) :
    a.1 > b.1 ∨ (a.1 = b.1 ∧ a.2 ≤ b.2) := by
  have sorted : (ranked free ws).Pairwise (fun x y => precedes x y = true) := by
    apply List.pairwise_mergeSort (le := precedes)
    · intro x y z
      simp only [precedes, decide_eq_true_eq]
      omega
    · intro x y
      simp [precedes]
      omega
  rw [← List.take_append_drop cut (ranked free ws), List.pairwise_append] at sorted
  exact of_decide_eq_true (sorted.2.2 a ha b hb)

def awards (free : Nat) (ws : List Nat) :=
  (ranked free ws).take (free - floors free ws.sum ws)

-- @proof-triple negative: floors_lose_pixels
theorem floors_lose_pixels : floors 11 3 [1,1,1,0] ≠ 11 := by
  decide

-- @proof-triple hardened: grow_conserves_pixels
theorem grow_conserves_pixels (free : Nat) (ws : List Nat) (ht : 0 < ws.sum) :
    floors free ws.sum ws + (awards free ws).length = free := by
  rw [awards, ranked, List.length_take, List.length_mergeSort, candidate_count,
      Nat.min_eq_left (enough_candidates free ws ht)]
  have h := floors_fit free ws ht
  omega

-- 对应 hamilton_ties_are_stable_and_weights_are_not_rounded_early。
theorem equal_weight_fixture :
    floors 11 3 [1,1,1,0] = 9 ∧ awards 11 [1,1,1,0] = [(2,0),(2,1)] := by
  rw [awards, ranked, List.mergeSort_of_pairwise]
  · decide
  · simp [candidates, precedes]

end UiFlex
