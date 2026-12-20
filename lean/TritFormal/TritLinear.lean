/- Exact F3-linear separation on the legal trit alphabet.

A nonzero coordinate scaling is an involution on `Fin 3`.  It transports a
decision tree or a fixed XOR sketch between the plain mod-3 sum and any
F3-linear form with no zero coefficients, without changing query count. -/

import TritFormal.TritSketch
import Init.RCases
import Init.Omega
import Init.NotationExtra

namespace TritFormal.TritParity
namespace Linear

variable {n k : Nat}

/-- Coefficients in `F₃` that are invertible. -/
def Nonzero (a : D) : Prop := a = 1 ∨ a = 2

/-- Coordinatewise multiplication by a weight vector. -/
def scale (a : Row n) (x : Row n) : Row n := fun i => a i * x i

/-- General weighted mod-3 sum: `Σ aᵢ xᵢ (mod 3)`. -/
abbrev weighted (a : Row n) (x : Row n) : D := ternary a x

private theorem scale_involutive (a : D) (x : D) (h : Nonzero a) :
    a * (a * x) = x := by
  have one : ∀ y : D, (1 : D) * (1 * y) = y := by decide
  have two : ∀ y : D, (2 : D) * (2 * y) = y := by decide
  rcases h with h | h <;> rw [h] <;> first | exact one x | exact two x

theorem scale_scale {a : Row n} (ha : ∀ i, Nonzero (a i)) (x : Row n) :
    scale a (scale a x) = x := by
  funext i
  exact scale_involutive (a i) (x i) (ha i)

/-- Pull a one-bit local XOR query back through the scaling bijection. -/
def pullMask (a : Row n) (q : Mask n) : Mask n := fun i d => q i (a i * d)

theorem dot_pullMask {m : Nat} (a : Row m) (q : Mask m) (x : Row m) :
    dot (pullMask a q) x = dot q (scale a x) := by
  induction m with
  | zero => rfl
  | succ m ih =>
    simp only [dot, pullMask, scale]
    have hq : rest (pullMask a q) = pullMask (rest a) (rest q) := rfl
    have hx : rest (scale a x) = scale (rest a) (rest x) := rfl
    rw [hq, hx, ih]

/-- Transform every query in a decision tree by the same bijection. -/
def pullTree (a : Row n) : Tree n → Tree n
  | .leaf d => .leaf d
  | .ask q l r => .ask (pullMask a q) (pullTree a l) (pullTree a r)

theorem pullTree_run (a : Row n) (t : Tree n) (x : Row n) :
    (pullTree a t).run x = t.run (scale a x) := by
  induction t with
  | leaf d => rfl
  | ask q l r ihl ihr =>
    simp only [pullTree, Tree.run, dot_pullMask]
    rw [ihl, ihr]

theorem pullTree_depth (a : Row n) (t : Tree n) :
    (pullTree a t).depth = t.depth := by
  induction t with
  | leaf d => rfl
  | ask q l r ihl ihr =>
    simp only [pullTree, Tree.depth, ihl, ihr]

/-- Same F3-linear functional, same query budget, for any nonzero weights. -/
-- @proof-triple positive: weighted_adaptive_upper
theorem weighted_adaptive_upper (a : Row n) :
    ∃ t : Tree n, t.depth = n + 1 ∧ ∀ x, t.run x = weighted a x := by
  refine ⟨pullTree a (optimal n), ?_, ?_⟩
  · simp [pullTree_depth, optimal_depth]
  · intro x
    rw [pullTree_run, optimal_correct]
    rfl

theorem weighted_adaptive_lower (hn : 0 < n) {a : Row n}
    (ha : ∀ i, Nonzero (a i)) (t : Tree n)
    (ok : ∀ x, t.run x = weighted a x) : n + 1 ≤ t.depth := by
  have h : n + 1 ≤ (pullTree a t).depth := by
    refine adaptive_lower hn (pullTree a t) ?_
    intro y
    rw [pullTree_run, ok (scale a y)]
    simp only [weighted, ternary]
    apply congrArg total
    funext i
    exact scale_involutive (a i) (y i) (ha i)
  simpa [pullTree_depth] using h

def pullQuery (a : Row n) (qs : Sketch.Query n k) : Sketch.Query n k :=
  fun i => pullMask a (qs i)

theorem answers_pullQuery (a : Row n) (qs : Sketch.Query n k) (x : Row n) :
    Sketch.answers (pullQuery a qs) x = Sketch.answers qs (scale a x) := by
  funext i
  exact dot_pullMask a (qs i) x

def decodeScaled (a : Row n) (z : Sketch.Bits (n + n)) : D :=
  total (fun i => a i *
    (if z ⟨i.val, by omega⟩ then 1 else if z ⟨n + i.val, by omega⟩ then 2 else 0))

theorem read_all_scaled (a : Row n) (x : Row n) :
    decodeScaled a (Sketch.answers (Sketch.readAll n) x) = weighted a x := by
  simp only [weighted, ternary, decodeScaled, Sketch.answers, Sketch.readAll]
  apply congrArg (total (m := n))
  funext i
  simp only [dite_eq_left i.isLt,
    dite_eq_right (Nat.not_lt.mpr (Nat.le_add_right n i.val)),
    read_wire, Nat.add_sub_cancel_left]
  have h := (by decide : ∀ a b : D,
    a * (if b == 1 then (1 : D) else if b == 2 then 2 else 0) = a * b) (a i) (x i)
  exact h

theorem weighted_fixed_lower {a : Row n} (ha : ∀ i, Nonzero (a i))
    (qs : Sketch.Query n k) (g : Sketch.Bits k → D)
    (ok : ∀ x, g (Sketch.answers qs x) = weighted a x) : n + n ≤ k := by
  refine Sketch.fixed_lower (pullQuery a qs) g ?_
  intro y
  rw [answers_pullQuery, ok (scale a y)]
  simp only [weighted, ternary]
  apply congrArg total
  funext i
  exact scale_involutive (a i) (y i) (ha i)

-- @proof-triple negative: weighted_fixed_fails
theorem weighted_fixed_fails {a : Row n} (ha : ∀ i, Nonzero (a i))
    (h : k < n + n) (qs : Sketch.Query n k) (g : Sketch.Bits k → D) :
    ∃ x, g (Sketch.answers qs x) ≠ weighted a x := by
  apply Classical.byContradiction
  intro bad
  have ok : ∀ x, g (Sketch.answers qs x) = weighted a x := by
    intro x
    exact Classical.byContradiction (fun ne => bad ⟨x, ne⟩)
  have := weighted_fixed_lower ha qs g ok
  omega

/-- Exact query complexity of every full-support F3-linear form:
adaptive `n+1`, fixed `2n`, while one F3-linear probe returns `weighted a x`. -/
-- @proof-triple hardened: weighted_separation
theorem weighted_separation (hn : 0 < n) {a : Row n}
    (ha : ∀ i, Nonzero (a i)) :
    (∃ t : Tree n, t.depth = n + 1 ∧ ∀ x, t.run x = weighted a x) ∧
    (∀ t : Tree n, (∀ x, t.run x = weighted a x) → n + 1 ≤ t.depth) ∧
    (∀ x, decodeScaled a (Sketch.answers (Sketch.readAll n) x) = weighted a x) ∧
    (∀ m (qs : Sketch.Query n m) (g : Sketch.Bits m → D),
      (∀ x, g (Sketch.answers qs x) = weighted a x) → n + n ≤ m) := by
  exact ⟨weighted_adaptive_upper a,
    fun t ok => weighted_adaptive_lower hn ha t ok,
    read_all_scaled a,
    fun _ qs g ok => weighted_fixed_lower ha qs g ok⟩

end Linear
end TritFormal.TritParity